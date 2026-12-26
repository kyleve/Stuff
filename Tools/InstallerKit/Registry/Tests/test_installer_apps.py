from copy import deepcopy
import json
from pathlib import Path
import plistlib
import tempfile
import unittest
import zipfile

from Tools.InstallerKit.Registry.Sources.installer_apps import (
    enabled_apps,
    load_app,
    load_site_apps,
    REGISTRY,
    validate_app_id,
)
from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
    Publication,
    source_available,
    validate_ipa,
)
from Tools.Tests.Fixtures.installer_source_fixtures import source_trees
from Tools.InstallerKit.Distribution.Sources.installer_requests import requested
from Tools.InstallerKit.Website.Sources.installer_site_data import prepare_site
from Tools.InstallerKit.Website.Fixtures.installer_update_fixtures import (
    catalog,
    FEED_URL,
    REPO,
)


class InstallerAppsTests(unittest.TestCase):
    def test_signed_bundle_paths_are_derived_from_one_app_path(self):
        self.assertEqual(
            load_app("where").signed_bundles,
            (
                "Payload/Where.app",
                "Payload/Where.app/PlugIns/WhereWidgets.appex",
                "Payload/Where.app/PlugIns/WhereShareExtension.appex",
            ),
        )
        self.assertEqual(load_app("throw").signed_bundles, ("Payload/Throw.app",))

    def test_another_app_needs_no_where_metadata_or_extensions(self):
        value = {
            "id": "example",
            "name": "Example Dev",
            "bundleIdentifier": "com.stuff.example.development",
            "signing": {
                "host": {
                    "name": "Example",
                    "environment_key": "TUIST_EXAMPLE_ADHOC_APP_PROFILE",
                }
            },
            "requiredInfo": {"ExampleAudience": "development"},
        }
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            registry = root / "apps.json"
            registry.write_text(json.dumps([*json.loads(REGISTRY.read_text()), value]))
            app = load_app("example", registry)
            self.assertEqual(app.source_directory, "Apple/Apps/Example/App")
            self.assertFalse(app.optional_source)
            self.assertEqual(app.signing["scheme"], "Example")
            self.assertEqual(app.signing["configuration"], "Debug")
            self.assertEqual(app.signed_bundles, ("Payload/Example.app",))
            self.assertEqual(
                enabled_apps({"EXAMPLE_DISTRIBUTION_ENABLED": "true"}, registry),
                ["example"],
            )
            self.assertTrue(requested({"installable:example"}, app.id))
            self.assertFalse(requested({"installable:where"}, app.id))
            site = prepare_site(
                catalog(app.id, app.name, app.bundle_identifier),
                REPO,
                FEED_URL,
                load_site_apps(registry),
            )
            self.assertEqual(site.data["apps"][0]["id"], app.id)
            sha = "a" * 40
            trees = source_trees(sha, "Apple/Apps/Example/Tools")

            def fetch(path):
                return trees[path.rsplit("/", 1)[1]]

            with self.assertRaisesRegex(ValueError, "Missing required app source"):
                source_available(app, Publication(sha, 42), REPO, fetch)
            registry.write_text(json.dumps([{**value, "optionalSource": True}]))
            optional = load_app("example", registry)
            self.assertFalse(
                source_available(optional, Publication(sha, 42), REPO, fetch)
            )
            trees = source_trees(sha, app.source_directory)
            self.assertTrue(
                source_available(optional, Publication(sha, 42), REPO, fetch)
            )
            info = {
                "CFBundleIdentifier": app.bundle_identifier,
                "InstallerAppID": app.id,
                "InstallerGitSHA": sha,
                "InstallerGitStatus": "clean",
                "ExampleAudience": "development",
            }
            ipa = root / "Example.ipa"
            with zipfile.ZipFile(ipa, "w") as archive:
                archive.writestr(f"{app.bundle_path}/Info.plist", plistlib.dumps(info))
                for resource in (
                    "embedded.mobileprovision",
                    "_CodeSignature/CodeResources",
                ):
                    archive.writestr(f"{app.bundle_path}/{resource}", b"signed fixture")
            validate_ipa(ipa, Publication(sha, None), app)
            with self.assertRaises((ValueError, KeyError)):
                validate_ipa(ipa, Publication(sha, None), load_app("where"))

    def test_registry_rejects_duplicate_apps_bundles_and_unsafe_paths(self):
        original = json.loads(REGISTRY.read_text())
        invalid = [original + original]
        for changes in (
            {"id": "../escape"},
            *(
                {"sourceDirectory": path}
                for path in (
                    "",
                    "/App",
                    "Apple/../Where",
                    "Apple//Where",
                    "Apple/",
                    "App\n",
                    3,
                )
            ),
            {"optionalSource": "true"},
            {"signing": None},
            {
                "signing": {
                    "host": {"name": "Where", "environment_key": "MATCH_PASSWORD"}
                }
            },
            *(
                {"signing": {**original[0]["signing"], **override}}
                for override in (
                    {"scheme": "../name"},
                    {"configuration": ""},
                    {"icloud_environment": "invalid"},
                    {"required_settings": {"ENV": 123}},
                    {"extensions": [original[0]["signing"]["host"]]},
                    {
                        "extensions": [
                            {
                                "name": "Extension",
                                "environment_key": original[0]["signing"]["host"][
                                    "environment_key"
                                ],
                            }
                        ]
                    },
                )
            ),
            {"bundlePath": "../../outside.app"},
            {"signedExtensions": ["../../outside"]},
            {"signedExtensions": ["WhereWidgets", "WhereWidgets"]},
            {"signedExtensions": [123]},
            {"site": {"subtitle": "App", "icon": "../outside.png"}},
            {"site": {"subtitle": "App", "icon": "/tmp/outside.png"}},
            {"site": {"subtitle": "App", "icon": "https://example.org/icon.svg"}},
            {"site": {"subtitle": "App", "darkIcon": "icon.png"}},
            {"site": {"subtitle": ""}},
            {"site": None},
            {"name": ""},
            {"bundleIdentifier": "invalid"},
        ):
            invalid.append([{**original[0], **changes}])
        duplicate_bundle = deepcopy(original)
        duplicate_bundle.append({**original[0], "id": "another"})
        invalid.append(duplicate_bundle)
        with tempfile.TemporaryDirectory() as temporary:
            registry = Path(temporary) / "apps.json"
            for values in invalid:
                registry.write_text(json.dumps(values))
                with self.subTest(values=values), self.assertRaises(ValueError):
                    load_app("where", registry)
            original[0]["sourceDirectory"] = "Apple/Apps/Where"
            registry.write_text(json.dumps(original))
            self.assertEqual(
                load_app("where", registry).source_directory, "Apple/Apps/Where"
            )
            with self.assertRaisesRegex(ValueError, "Unregistered"):
                load_app("missing", registry)

    def test_site_artwork_is_optional_and_does_not_enter_the_update_catalog(self):
        original = json.loads(REGISTRY.read_text())[0]
        with tempfile.TemporaryDirectory() as temporary:
            registry = Path(temporary) / "apps.json"
            registry.write_text(json.dumps([original]))
            app = load_app("where", registry)
            self.assertEqual(app.presentation.icon, original["site"]["icon"])
            self.assertEqual(app.presentation.dark_icon, original["site"]["darkIcon"])
            self.assertNotIn("site", app.metadata)
            del original["site"]
            registry.write_text(json.dumps([original]))
            app = load_app("where", registry)
            self.assertIsNone(app.presentation.icon)
            self.assertIsNone(app.presentation.dark_icon)

    def test_app_id_is_one_bounded_path_component(self):
        for value in ("", "../where", "Where", "where/main", "where\n", "a" * 65):
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_app_id(value)
        self.assertEqual(validate_app_id("sample-app2"), "sample-app2")

    def test_enabled_apps_are_explicit_and_export_names_come_from_signing(self):
        self.assertEqual(enabled_apps({}), [])
        self.assertEqual(
            enabled_apps({"WHERE_DISTRIBUTION_ENABLED": "true"}), ["where"]
        )
        self.assertEqual(
            enabled_apps(
                {
                    "WHERE_DISTRIBUTION_ENABLED": "true",
                    "THROW_DISTRIBUTION_ENABLED": "true",
                }
            ),
            ["where", "throw"],
        )
        self.assertEqual(enabled_apps({"THROW_DISTRIBUTION_ENABLED": "false"}), [])
        self.assertEqual(load_app("throw").product, "Throw")
        with tempfile.TemporaryDirectory() as temporary:
            registry = Path(temporary) / "apps.json"
            for product in ("Where", "../Throw", "Throw\n"):
                values = json.loads(REGISTRY.read_text())
                next(value for value in values if value["id"] == "throw")["signing"][
                    "host"
                ]["name"] = product
                registry.write_text(json.dumps(values))
                with self.subTest(product=product), self.assertRaises(ValueError):
                    load_app("throw", registry)

    def test_historical_artwork_does_not_require_current_signing_authority(self):
        value = json.loads(REGISTRY.read_text())[0]
        del value["signing"]
        value["bundlePath"] = "Payload/Where.app"
        with tempfile.TemporaryDirectory() as temporary:
            registry = Path(temporary) / "apps.json"
            registry.write_text(json.dumps([value]))
            site = load_site_apps(registry)["where"]
            self.assertEqual(site.presentation.icon, value["site"]["icon"])
            self.assertEqual(site.metadata, load_app("where").metadata)
            with self.assertRaises(ValueError):
                load_app("where", registry)

    def test_selection_command_outputs_multiple_apps_without_credentials(self):
        import subprocess
        import sys
        from Tools.repository import repository_root

        with tempfile.TemporaryDirectory(prefix="apps ü ") as temporary:
            output = Path(temporary) / "output"
            result = subprocess.run(
                [
                    sys.executable,
                    "-m",
                    "Tools.InstallerKit.Registry.Sources.installer_apps",
                    "--output",
                    str(output),
                ],
                cwd=temporary,
                capture_output=True,
                text=True,
                env={
                    "PATH": "/usr/bin:/bin",
                    "PYTHONPATH": str(repository_root(__file__)),
                    "INSTALLER_VARIABLES": json.dumps(
                        {
                            "WHERE_DISTRIBUTION_ENABLED": "true",
                            "THROW_DISTRIBUTION_ENABLED": "true",
                            "MRREVIEW_DISTRIBUTION_ENABLED": "true",
                        }
                    ),
                },
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, "")
            self.assertEqual(result.stdout, 'apps=["where","throw","mrreview"]\n')
            self.assertEqual(output.read_text(), result.stdout)
