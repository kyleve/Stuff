from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.repository import repository_root
from Tools.Testing.Sources import mr_review_tests


class FocusedCoverageTests(unittest.TestCase):
    def test_runner_forwards_declared_bundles_and_all_test_options(self):
        names = {"LibraryTests", "ReaderSnapshotTests"}
        options = ["--shared", "--os", "27.2", "--record", "never", "--skip-host-tests"]
        with (
            patch.object(mr_review_tests, "bundles", return_value=names),
            patch.object(mr_review_tests, "verified_schemes") as schemes,
            patch.object(
                mr_review_tests.os, "execv", side_effect=SystemExit
            ) as execute,
            self.assertRaises(SystemExit),
        ):
            mr_review_tests.main(["run", "--", *options])
        self.assertEqual(names, schemes.call_args[0][1])
        execute.assert_called_once_with(
            repository_root(__file__) / "test", ["./test", *sorted(names), *options]
        )

    def test_snapshot_coverage_follows_the_declared_bundle_not_a_prefix(self):
        inventory = {"ReaderSnapshotTests/Icons", "MrReviewOtherSnapshotTests/Icons"}
        with (
            patch.object(
                mr_review_tests, "bundles", return_value={"ReaderSnapshotTests"}
            ),
            patch.object(mr_review_tests, "load_plan"),
            patch.object(
                mr_review_tests, "execution_partition", return_value=(inventory, None)
            ),
        ):
            self.assertEqual(
                mr_review_tests.snapshot_suites(Path.cwd()),
                {"ReaderSnapshotTests/Icons"},
            )

    def test_new_consumers_or_unclassified_inputs_require_wider_validation(self):
        graph = mr_review_tests.Graph(
            roots={"API": ["Apple/Apps/MrReview/API"]},
            dependencies={"AppTests": {"API"}},
            bundles={"MrReviewTests": "AppTests", "OtherTests": "OtherTests"},
            host_tests={"HostTests": "HostTests"},
        )
        allowed = {"MrReviewTests"}
        paths = ["Apple/Apps/MrReview/API/Shared.swift"]
        mr_review_tests.validate_selection(graph.select(paths), allowed)
        for dependent in ("OtherTests", "HostTests"):
            graph.dependencies[dependent] = {"API"}
            with self.assertRaisesRegex(ValueError, dependent):
                mr_review_tests.validate_selection(graph.select(paths), allowed)
            del graph.dependencies[dependent]
        for paths in ([], ["unknown.txt"]):
            with self.assertRaisesRegex(ValueError, "Widen"):
                mr_review_tests.validate_selection(graph.select(paths), allowed)

    def test_execution_requires_every_bundle_and_the_exact_snapshot_suites(self):
        bundles = {"MrReviewTests", "MrReviewUISnapshotTests"}
        snapshots = {"MrReviewUISnapshotTests/Reader"}
        app = '<testcase file="MrReviewTests/Links"/>'
        reader = '<testcase file="MrReviewUISnapshotTests/Reader"/>'
        with tempfile.TemporaryDirectory() as directory:
            junit = Path(directory) / "results.xml"
            junit.write_text(f"<testsuites>{app}{reader}</testsuites>")
            mr_review_tests.verify(junit, bundles, snapshots)
            for cases in (
                "",
                reader,
                app,
                app + reader.replace("/Reader", "/Other"),
                app + reader + '<testcase file="OtherTests/Suite"/>',
                app + reader.replace("/>", "><skipped/></testcase>"),
            ):
                with self.subTest(cases=cases):
                    junit.write_text(f"<testsuites>{cases}</testsuites>")
                    with self.assertRaises(ValueError):
                        mr_review_tests.verify(junit, bundles, snapshots)
