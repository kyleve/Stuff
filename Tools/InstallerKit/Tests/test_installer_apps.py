from copy import deepcopy
import json
from pathlib import Path
import plistlib
import struct
import tempfile
import unittest
import zipfile

from Tools.InstallerKit.installer_apps import (
    load_app,
    load_apps,
    REGISTRY,
    validate_app_id,
)
from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.installer_site_data import prepared_sites, registered_branding
from Tools.InstallerKit.ipa import open_for_run
from Tools.InstallerKit.Examples.releases import FEED_URL, REPO
from Tools.png import validate_png
from Tools.repository import repository_root


class InstallerAppsTests(unittest.TestCase):
    def test_every_registration_can_supply_its_artwork_before_its_first_release(self):
        # The renderer only opens images for apps in the supplied catalog.
        apps = load_apps()
        catalog = {
            "schemaVersion": 3,
            "apps": [{**app.metadata, "channels": []} for app in apps.values()],
        }
        with prepared_sites(
            [catalog], REPO, FEED_URL, branding=registered_branding()
        ) as (site,):
            data = json.loads((site.web / "site.json").read_bytes())
            self.assertCountEqual([row["id"] for row in data["apps"]], apps)
            for row in data["apps"]:
                expected = apps[row["id"]].presentation
                actual = row["presentation"]
                self.assertEqual(actual["subtitle"], expected.subtitle)
                for key, path in (
                    ("icon", expected.icon),
                    ("darkIcon", expected.dark_icon),
                ):
                    with self.subTest(app=row["id"], field=key):
                        if path is None:
                            self.assertIsNone(actual[key])
                            continue
                        source = repository_root(__file__) / path
                        contents = source.read_bytes()
                        # The IHDR supplies each product's own dimensions. Even a
                        # byte-perfect copy may have incomplete image data.
                        validate_png(source, *struct.unpack_from(">II", contents, 16))
                        url = actual[key]
                        self.assertTrue(url.startswith(data["basePath"]))
                        asset = site.web / "public" / url.removeprefix(data["basePath"])
                        self.assertEqual(asset.read_bytes(), contents)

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
            "bundleIdentifier": "com.example.development",
            "bundlePath": "Payload/Example.app",
            "signedExtensions": [],
            "requiredInfo": {"ExampleAudience": "development"},
        }
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            registry = root / "apps.json"
            registry.write_text(json.dumps([value]))
            app = load_app("example", registry)
            sha = "a" * 40
            info = {
                "CFBundleIdentifier": app.bundle_identifier,
                "InstallerAppID": app.id,
                "InstallerGitSHA": sha,
                "InstallerGitStatus": "clean",
                "InstallerRepositoryURL": "https://github.com/fixture/Stuff",
                "InstallerChannel": "main",
                "InstallerRun": "12",
                "InstallerAttempt": "1",
                "InstallerFeedURL": "https://fixture.github.io/Stuff/updates.json",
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

            def check(app):
                with open_for_run(
                    ipa,
                    app,
                    Publication(sha, None),
                    repository="fixture/Stuff",
                    run="12",
                    attempt="1",
                    feed_url="https://fixture.github.io/Stuff/updates.json",
                ) as inspection:
                    inspection.check_product()

            check(app)
            with self.assertRaises((ValueError, KeyError)):
                check(load_app("where"))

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
        from Tools.InstallerKit.installer_apps import archive_product, enabled_apps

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
        self.assertEqual(archive_product("throw").name, "Throw")
        with tempfile.TemporaryDirectory() as temporary:
            signing = Path(temporary) / "signing.json"
            for product in ("Where", "../Throw", "Throw\n"):
                signing.write_text(json.dumps({"throw": {"product": product}}))
                with self.subTest(product=product), self.assertRaises(ValueError):
                    archive_product("throw", signing_path=signing)

    def test_malformed_signing_environment_cannot_disable_the_entitlement_check(self):
        from Tools.InstallerKit.installer_apps import archive_product

        with tempfile.TemporaryDirectory() as temporary:
            signing = Path(temporary) / "signing.json"
            for invalid in (None, "", False, "Developmnt"):
                with self.subTest(value=invalid):
                    signing.write_text(
                        json.dumps(
                            {
                                "where": {
                                    "product": "Where",
                                    "icloud_environment": invalid,
                                }
                            }
                        )
                    )
                    with self.assertRaisesRegex(ValueError, "iCloud environment"):
                        archive_product("where", signing_path=signing)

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
                    "Tools.InstallerKit.installer_apps",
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
