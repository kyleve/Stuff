#!/usr/bin/env python3
"""Tests for the iOS test-build manifest and suite parser."""

import json
import pathlib
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

if __name__ == "__main__":
    sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2]))

from Tools.repository import repository_root
from Tools.Testing.Sources import test_artifacts


XCODE_BUILD = "27B48"

METADATA = {
    "checkout": "/Users/distiller/project",
    "commit": "abc123",
    "xcodeBuild": XCODE_BUILD,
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
            test_artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)

            with mock.patch.object(
                test_artifacts,
                "load_and_validate",
                wraps=test_artifacts.load_and_validate,
            ) as validate:
                paths = test_artifacts.resolved_paths(
                    root, ["StuffSnapshotTests"], METADATA
                )

            self.assertEqual(
                paths["StuffSnapshotTests"],
                str(
                    root
                    / "DerivedData"
                    / "Build"
                    / "Products"
                    / "StuffSnapshotTests_iphonesimulator27.0-arm64.xctestrun"
                ),
            )
            validate.assert_called_once_with(root, METADATA)

    def test_manifest_rejects_a_different_commit(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            test_artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            different = {**METADATA, "commit": "def456"}

            with self.assertRaisesRegex(ValueError, "test artifact commit"):
                test_artifacts.load_and_validate(root, different)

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
                    test_artifacts.create_manifest(root, [alternative], METADATA)
                    paths = test_artifacts.resolved_paths(
                        root, [preferred], METADATA, unit_schemes
                    )
                    self.assertEqual([alternative], list(paths))

                    test_artifacts.create_manifest(root, unit_schemes, METADATA)
                    paths = test_artifacts.resolved_paths(
                        root, [preferred], METADATA, unit_schemes
                    )
                    self.assertEqual([preferred], list(paths))

            test_artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)
            with self.assertRaisesRegex(ValueError, f"no scheme named {full}"):
                test_artifacts.resolved_paths(root, [full], METADATA, unit_schemes)

    def test_manifest_rejects_more_than_one_test_run_for_a_scheme(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            products = root / "DerivedData" / "Build" / "Products"
            (products / "StuffSnapshotTests_second.xctestrun").touch()

            with self.assertRaisesRegex(ValueError, "expected one .xctestrun"):
                test_artifacts.create_manifest(root, ["StuffSnapshotTests"], METADATA)

    def test_manifest_rejects_a_path_outside_the_artifact_root(self):
        with tempfile.TemporaryDirectory() as directory:
            root = self.make_artifacts(directory)
            manifest = test_artifacts.create_manifest(
                root, ["StuffSnapshotTests"], METADATA
            )
            manifest["builtProducts"] = "../Products"
            (root / "manifest.json").write_text(json.dumps(manifest))

            with self.assertRaisesRegex(ValueError, "leaves the artifact root"):
                test_artifacts.load_and_validate(root, METADATA)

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
            test_artifacts.suite_identifiers(enumeration),
            ["WhereUISnapshotTests/CalendarSnapshotTests"],
        )

    def test_suite_parser_rejects_empty_input_in_the_cli_contract(self):
        self.assertEqual(test_artifacts.suite_identifiers(json.loads("{}")), [])
        with tempfile.TemporaryDirectory(prefix="Empty suites ü ") as directory:
            root = pathlib.Path(directory)
            (root / "tests.json").write_text("{}")
            result = subprocess.run(
                [
                    sys.executable,
                    repository_root(__file__) / ".circleci" / "test_artifacts.py",
                    "suites",
                    "--input",
                    "tests.json",
                    "--output",
                    "suites.txt",
                ],
                cwd=root,
                env={"PATH": "/usr/bin:/bin"},
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 1)
            self.assertEqual(result.stdout, "")
            self.assertIn("test enumeration contained no suites", result.stderr)
            self.assertFalse((root / "suites.txt").exists())


if __name__ == "__main__":
    unittest.main()
