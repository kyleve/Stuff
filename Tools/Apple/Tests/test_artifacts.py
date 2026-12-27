#!/usr/bin/env python3
"""Tests for the iOS test-build manifest and suite parser."""

import json
import pathlib
import tempfile
import unittest
from unittest import mock

from Tools.Apple import artifacts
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

    def test_manifest_resolves_all_paths_after_one_validation(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)

            with mock.patch.object(
                artifacts,
                "load_and_validate",
                wraps=artifacts.load_and_validate,
            ) as validate:
                products = artifacts.resolve(
                    root, (Scheme("StuffSnapshotTests"),), METADATA
                )

            self.assertEqual(
                products[0].path,
                root
                / "DerivedData/Build/Products/StuffSnapshotTests_iphonesimulator27.0-arm64.xctestrun",
            )
            validate.assert_called_once_with(root, METADATA)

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
            for name in unit_schemes:
                (products / f"{name}_iphone.xctestrun").touch()
            for preferred, alternative in (unit_schemes, unit_schemes[::-1]):
                with self.subTest(preferred=preferred):
                    artifacts.create_manifest(root, [alternative], METADATA)
                    request = (Scheme(preferred),)
                    (product,) = artifacts.resolve(root, request, METADATA)
                    self.assertEqual(alternative, product.scheme.name)

                    artifacts.create_manifest(root, unit_schemes, METADATA)
                    (product,) = artifacts.resolve(root, request, METADATA)
                    self.assertEqual(preferred, product.scheme.name)

            artifacts.create_manifest(root, [focused], METADATA)
            mixed = Scheme(full, ("GroupedLibraryTests", "WhereCoreTests"))
            with self.assertRaisesRegex(ValueError, f"no scheme named {full}"):
                artifacts.resolve(root, (mixed,), METADATA)

            artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            with self.assertRaisesRegex(ValueError, f"no scheme named {full}"):
                artifacts.resolve(root, (Scheme(full),), METADATA)

    def test_manifest_rejects_more_than_one_test_run_for_a_scheme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            products = root / "DerivedData" / "Build" / "Products"
            (products / "StuffSnapshotTests_second.xctestrun").touch()

            with self.assertRaisesRegex(ValueError, "expected one .xctestrun"):
                artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)

    def test_manifest_rejects_a_path_outside_the_artifact_root(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            manifest = artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            manifest["builtProducts"] = "../Products"
            (root / "manifest.json").write_text(json.dumps(manifest))

            with self.assertRaisesRegex(ValueError, "leaves the artifact root"):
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
