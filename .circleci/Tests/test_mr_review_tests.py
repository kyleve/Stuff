import importlib.util
from pathlib import Path
import tempfile
import unittest


SCRIPT = Path(__file__).parents[1] / "mr_review_tests.py"
SPEC = importlib.util.spec_from_file_location("mr_review_tests", SCRIPT)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class FocusedCoverageTests(unittest.TestCase):
    def test_new_consumers_or_unclassified_inputs_require_wider_validation(self):
        graph = MODULE.Graph(
            roots={"API": ["Apple/Apps/MrReview/API"]},
            dependencies={"AppTests": {"API"}},
            bundles={"MrReviewTests": "AppTests", "OtherTests": "OtherTests"},
            host_tests={"HostTests": "HostTests"},
        )
        allowed = {"MrReviewTests"}
        paths = ["Apple/Apps/MrReview/API/Shared.swift"]
        MODULE.validate_selection(graph.select(paths), allowed)
        for dependent in ("OtherTests", "HostTests"):
            graph.dependencies[dependent] = {"API"}
            with self.assertRaisesRegex(ValueError, dependent):
                MODULE.validate_selection(graph.select(paths), allowed)
            del graph.dependencies[dependent]
        for paths in ([], ["unknown.txt"]):
            with self.assertRaisesRegex(ValueError, "Widen"):
                MODULE.validate_selection(graph.select(paths), allowed)

    def test_execution_requires_every_bundle_and_the_exact_snapshot_suites(self):
        bundles = {"MrReviewTests", "MrReviewUISnapshotTests"}
        snapshots = {"MrReviewUISnapshotTests/Reader"}
        app = '<testcase file="MrReviewTests/Links"/>'
        reader = '<testcase file="MrReviewUISnapshotTests/Reader"/>'
        with tempfile.TemporaryDirectory() as directory:
            junit = Path(directory) / "results.xml"
            junit.write_text(f"<testsuites>{app}{reader}</testsuites>")
            MODULE.verify(junit, bundles, snapshots)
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
                        MODULE.verify(junit, bundles, snapshots)
