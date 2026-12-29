import json
from pathlib import Path
import plistlib
import struct
import tempfile
import unittest
import zipfile

from Tools.InstallerKit.installer_apps import (
    load_app,
    archive_product,
    enabled_apps,
    validate_app_id,
)
from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.installer_site_data import prepared_sites, registered_branding
from Tools.InstallerKit.ipa import open_for_run
from Tools.InstallerKit.Examples.releases import FEED_URL, REPO
from Tools.png import validate_png
from Tools.InstallerKit.Tests.Support.registrations import (
    ROOT,
    ENROLLMENT,
    copy_settings,
    settings,
    write_json,
)


class InstallerAppsTests(unittest.TestCase):
    def test_every_registration_can_supply_its_artwork_before_its_first_release(self):
        # The renderer only opens images for apps in the supplied catalog.
        apps = {}
        catalog = {"schemaVersion": 3, "apps": []}
        for product in json.loads((ROOT / ENROLLMENT).read_bytes()):
            folder = ROOT / settings(product)
            app = json.loads((folder / "app.json").read_bytes())
            apps[app["id"]] = (folder.parent, app.get("site", {}))
            identity = {key: app[key] for key in ("id", "name", "bundleIdentifier")}
            catalog["apps"].append({**identity, "channels": []})
        with prepared_sites(
            [catalog], REPO, FEED_URL, branding=registered_branding()
        ) as (site,):
            data = json.loads((site.web / "site.json").read_bytes())
            self.assertCountEqual([row["id"] for row in data["apps"]], apps)
            for row in data["apps"]:
                directory, expected = apps[row["id"]]
                actual = row["presentation"]
                self.assertEqual(
                    actual["subtitle"], expected.get("subtitle", "Development build")
                )
                for key in ("icon", "darkIcon"):
                    path = expected.get(key)
                    with self.subTest(app=row["id"], field=key):
                        if path is None:
                            self.assertIsNone(actual[key])
                            continue
                        source = directory / path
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
            write_json(root / ENROLLMENT, ["Example"])
            write_json(root / settings("Example") / "app.json", value)
            app = load_app("example", root)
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

    def test_enrollment_requires_unambiguous_immediate_children_with_records(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copy_settings(root, "Where", "Throw")
            (root / settings("Throw") / "app.json").unlink()
            # A broken unlisted app cannot affect a valid registration.
            write_json(root / ENROLLMENT, ["Where"])
            self.assertEqual(load_app("where", root).name, "Where Dev")
            with self.assertRaisesRegex(ValueError, "Unregistered"):
                load_app("throw", root)
            for products, reason in (
                ([], "nonempty product list"),
                ("Where", "nonempty product list"),
                (["Where", "Where"], "Duplicate product"),
                (["Where", "where"], "Duplicate product"),
                (["where"], "where/.installerkit/app.json"),
                ([".."], "Invalid product"),
                (["Where/App"], "Invalid product"),
                (["Where?"], "Invalid product"),
                (["Where#"], "Invalid product"),
                (["Where", "Throw"], "Throw/.installerkit/app.json"),
            ):
                write_json(root / ENROLLMENT, products)
                with (
                    self.subTest(products=products),
                    self.assertRaisesRegex(ValueError, reason),
                ):
                    load_app("where", root)

    def test_linked_directories_settings_and_artwork_are_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copy_settings(root, "Throw")
            folder = root / settings("Throw")
            path = folder / "app.json"
            app = json.loads(path.read_text())
            write_json(path, {**app, "site": {"subtitle": "Test", "icon": "logo.png"}})
            (folder.parent / "logo.png").symlink_to(path)
            with self.assertRaisesRegex(ValueError, "logo.png"):
                registered_branding(root)
            for linked in (root / ENROLLMENT, folder, path, folder / "signing.json"):
                with self.subTest(link=linked):
                    original = linked.rename(root / "original")
                    linked.symlink_to(original)
                    with self.assertRaisesRegex(ValueError, "links"):
                        archive_product("throw", root)
                    linked.unlink()
                    original.rename(linked)

    def test_registry_rejects_duplicate_apps_bundles_and_unsafe_paths(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copy_settings(root, "Throw", "Where")
            record = root / settings("Where") / "app.json"
            original = json.loads(record.read_text())
            for changes in (
                {"id": "throw"},
                {"bundleIdentifier": "com.stuff.throw"},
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
                        "Apple",
                        "Apple/Apps",
                        "Apple/Apps/Where",
                        "apple/apps/WHERE",
                        "Apple/Apps/Throw",
                    )
                ),
                {
                    "site": {"subtitle": "Dev", "icon": "App/Artwork/art.png"},
                    "sourceDirectory": "Apple/Apps/Where/App",
                },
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
                write_json(record, {**original, **changes})
                with (
                    self.subTest(changes=changes),
                    self.assertRaisesRegex(ValueError, "Apple/Apps/Where"),
                ):
                    load_app("throw", root)
            source = "Apple/Apps/Where/App"
            # An optional app may ship its artwork before the source arrives.
            write_json(
                record,
                {
                    **original,
                    "site": {"subtitle": "Dev", "icon": ".installerkit/art.png"},
                    "sourceDirectory": source,
                },
            )
            self.assertEqual(load_app("where", root).source_directory, source)

    def test_site_artwork_is_optional_and_does_not_enter_the_update_catalog(self):
        self.assertNotIn("site", load_app("where").metadata)
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copy_settings(root, "Where")
            record = root / settings("Where") / "app.json"
            original = json.loads(record.read_text())
            del original["site"]
            write_json(record, original)
            self.assertEqual(
                registered_branding(root).registrations,
                [load_app("where", root).metadata],
            )

    def test_app_id_is_one_bounded_path_component(self):
        for value in ("", "../where", "Where", "where/main", "where\n", "a" * 65):
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_app_id(value)
        self.assertEqual(validate_app_id("sample-app2"), "sample-app2")

    def test_enabled_apps_are_explicit_and_export_names_come_from_signing(self):
        self.assertEqual(enabled_apps({}), [])
        self.assertEqual(
            enabled_apps({"WHERE_DISTRIBUTION_ENABLED": "true"}), [load_app("where")]
        )
        self.assertEqual(
            enabled_apps(
                {
                    "WHERE_DISTRIBUTION_ENABLED": "true",
                    "THROW_DISTRIBUTION_ENABLED": "true",
                }
            ),
            [load_app("where"), load_app("throw")],
        )
        self.assertEqual(enabled_apps({"THROW_DISTRIBUTION_ENABLED": "false"}), [])
        self.assertEqual(archive_product("throw").name, "Throw")
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copy_settings(root, "Throw")
            signing = root / settings("Throw") / "signing.json"
            for product in ("Where", "../Throw", "Throw\n"):
                write_json(signing, {"product": product})
                with self.subTest(product=product), self.assertRaises(ValueError):
                    archive_product("throw", root)

    def test_malformed_signing_environment_cannot_disable_the_entitlement_check(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            copy_settings(root, "Where")
            signing = root / settings("Where") / "signing.json"
            for invalid in (None, "", False, "Developmnt"):
                with self.subTest(value=invalid):
                    write_json(
                        signing, {"product": "Where", "icloud_environment": invalid}
                    )
                    with self.assertRaisesRegex(ValueError, "iCloud environment"):
                        archive_product("where", root)

    def test_selection_command_outputs_multiple_apps_without_credentials(self):
        import subprocess
        import sys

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
                    "PYTHONPATH": str(ROOT),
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
