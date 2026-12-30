#!/usr/bin/env python3
"""Tests for the iOS test-build manifest and suite parser."""

import json
import pathlib
import plistlib
import tempfile
import unittest
from unittest.mock import patch

from Tools.Apple import artifacts, ios_products
from Tools.Apple.xcode import Scheme

METADATA = {
    "checkout": "/Users/distiller/project",
    "commit": "abc123",
    "xcodeBuild": "27B48",
    "sdkBuild": "24A123",
    "architecture": "arm64",
    "configuration": "Debug",
}


class ArtifactTests(unittest.TestCase):
    def make_artifacts(self, directory):
        root = pathlib.Path(directory).resolve()
        products = root / "DerivedData" / "Build" / "Products"
        (products / "Debug-iphonesimulator").mkdir(parents=True)
        (products / "StuffSnapshotTests_iphonesimulator27.0-arm64.xctestrun").touch()
        return root

    def test_restoring_a_filtered_run_file_changes_the_product_fingerprint(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            expected = ios_products.fingerprint(root)
            [file] = (root / artifacts.PRODUCTS).glob("*.xctestrun")
            file.write_text("OnlyTestIdentifiers = [OneMethod]")
            self.assertNotEqual(ios_products.fingerprint(root), expected)

    def test_a_complete_build_can_embed_an_extension_in_the_wrong_app(self):
        objects = {
            "embed": dict(
                isa="PBXCopyFilesBuildPhase", dstSubfolderSpec="13", files=["copy"]
            ),
            "copy": dict(isa="PBXBuildFile", fileRef="Widget.appex"),
        }
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            project = root / "Apps/Apps.xcodeproj"
            project.mkdir(parents=True)
            (project / "project.pbxproj").touch()
            required = set()
            for path in ("First.app", "Other.app", "Other.app/PlugIns/Widget.appex"):
                folder = root / artifacts.BUILT_PRODUCTS / path
                folder.mkdir(parents=True)
                name = folder.stem
                required.add("Apps/" + name)
                (folder / name).touch()
                info = dict(CFBundleIdentifier=name, CFBundleExecutable=name)
                (folder / "Info.plist").write_bytes(plistlib.dumps(info))
                objects[name] = dict(
                    isa="PBXNativeTarget",
                    name=name,
                    productReference=folder.name,
                    buildPhases=["embed"] if name == "First" else [],
                    buildConfigurationList=name + "List",
                )
                objects[folder.name] = dict(isa="PBXFileReference", path=folder.name)
                objects[name + "List"] = dict(
                    isa="XCConfigurationList", buildConfigurations=[name + "Debug"]
                )
                objects[name + "Debug"] = dict(
                    isa="XCBuildConfiguration",
                    name="Debug",
                    buildSettings=dict(PRODUCT_BUNDLE_IDENTIFIER=name),
                )
            with (
                patch(
                    "subprocess.check_output",
                    return_value=json.dumps({"objects": objects}),
                ),
                self.assertRaisesRegex(ValueError, "Wrong host for Apps/Widget"),
            ):
                ios_products.inspect(
                    root, root, required=required, schemes={}, commit="a" * 40
                )

    def test_where_must_identify_its_clean_checkout_even_if_the_stamp_phase_is_missing(
        self,
    ):
        required = {
            "Apps/Where": dict(bundleId="example", productName="Example", product="app")
        }
        with (
            tempfile.TemporaryDirectory() as directory,
            patch.object(
                ios_products, "declared_products", return_value=(required, {})
            ),
        ):
            root = self.make_artifacts(directory)
            app = root / artifacts.BUILT_PRODUCTS / "Example.app"
            app.mkdir()
            (app / "Example").touch()
            info = dict(CFBundleIdentifier="example", CFBundleExecutable="Example")
            (app / "Info.plist").write_bytes(plistlib.dumps(info))
            with self.assertRaisesRegex(ValueError, "revision in Apps/Where"):
                ios_products.inspect(
                    root, root, required=set(required), schemes={}, commit="a" * 40
                )

    def test_manifest_resolves_verified_paths_without_rereading_the_file(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)

            build = artifacts.load_and_validate(root, METADATA)
            (root / "manifest.json").unlink()
            self.assertEqual(
                build.resolve(Scheme("StuffSnapshotTests")).path,
                root
                / "DerivedData/Build/Products/StuffSnapshotTests_iphonesimulator27.0-arm64.xctestrun",
            )

    def test_manifest_rejects_a_different_commit(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            different = {**METADATA, "commit": "def456"}

            with self.assertRaisesRegex(ValueError, "test artifact commit"):
                artifacts.load_and_validate(root, different)

    def test_unit_scheme_fallback_requires_an_available_compatible_scheme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            products = root / "DerivedData" / "Build" / "Products"
            focused, full = "Stuff-iOS-Tests", "Stuff-iOS-FullTests"
            unit_schemes = (focused, full)
            owners = {"ValueTests": "CoreTests"}
            for name in unit_schemes:
                (products / f"{name}_iphone.xctestrun").touch()
            for preferred, alternative in (unit_schemes, unit_schemes[::-1]):
                with self.subTest(preferred=preferred):
                    artifacts.create_manifest(
                        root,
                        [alternative],
                        METADATA,
                        owners if alternative == full else None,
                    )
                    request = Scheme(preferred)
                    product = artifacts.load_and_validate(root, METADATA).resolve(
                        request
                    )
                    self.assertEqual(alternative, product.scheme.name)

                    artifacts.create_manifest(root, unit_schemes, METADATA, owners)
                    product = artifacts.load_and_validate(root, METADATA).resolve(
                        request
                    )
                    self.assertEqual(preferred, product.scheme.name)

            artifacts.create_manifest(root, [focused], METADATA)
            mixed = Scheme(full, ("GroupedLibraryTests", "WhereCoreTests"))
            with self.assertRaisesRegex(ValueError, f"no scheme named {full}"):
                artifacts.load_and_validate(root, METADATA).resolve(mixed)

            artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            with self.assertRaisesRegex(ValueError, f"no scheme named {full}"):
                artifacts.load_and_validate(root, METADATA).resolve(Scheme(full))

    def test_manifest_rejects_more_than_one_test_run_for_a_scheme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            products = root / "DerivedData" / "Build" / "Products"
            (products / "StuffSnapshotTests_second.xctestrun").touch()

            with self.assertRaisesRegex(ValueError, "expected one .xctestrun"):
                artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)

    def test_manifest_rejects_products_outside_the_artifact_root(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            manifest = artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            manifest["builtProducts"] = "../Products"
            (root / "manifest.json").write_text(json.dumps(manifest))

            with self.assertRaisesRegex(ValueError, "unexpected test product layout"):
                artifacts.load_and_validate(root, METADATA)

    def test_two_schemes_cannot_share_one_run_file(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            manifest = artifacts.create_manifest(root, [artifacts.SNAPSHOTS], METADATA)
            manifest["schemes"][artifacts.UNIT] = manifest["schemes"][
                artifacts.SNAPSHOTS
            ]
            (root / "manifest.json").write_text(json.dumps(manifest))

            with self.assertRaisesRegex(ValueError, artifacts.UNIT):
                artifacts.load_and_validate(root, METADATA)

    def test_suite_parser_collapses_tests_to_bundle_and_suite(self):
        enumeration = {
            "values": [
                {
                    "kind": "target",
                    "name": "WhereUISnapshotTests",
                    "children": [
                        {
                            "kind": "class",
                            "name": "CalendarSnapshotTests",
                            "children": [
                                {"kind": "test", "name": "calendarContent()"},
                                {"kind": "test", "name": "calendarDark()"},
                            ],
                        }
                    ],
                }
            ]
        }

        self.assertEqual(
            artifacts.suite_identifiers(enumeration),
            ["WhereUISnapshotTests/CalendarSnapshotTests"],
        )

    def test_suite_parser_rejects_empty_input_in_the_cli_contract(self):
        self.assertEqual(artifacts.suite_identifiers(json.loads("{}")), [])


if __name__ == "__main__":
    unittest.main()
