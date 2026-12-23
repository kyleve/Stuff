"""Exercise cross-worker coverage without starting a simulator."""

from contextlib import redirect_stdout
import io
import json
from pathlib import Path
from unittest.mock import patch
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import verify_coverage as coverage


class VerificationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.build = Path(temp.name)
        self.root = coverage.test_artifacts.REPOSITORY
        self.workers = coverage.expected_workers(self.root)
        self.manifest = self.build / "manifest.json"
        self.manifest.write_text(
            json.dumps(
                {
                    "formatVersion": coverage.test_artifacts.FORMAT_VERSION,
                    "commit": "test-build",
                    "workflow": "workflow",
                    "schemes": {
                        "Stuff-iOS-FullTests": "unit",
                        "StuffSnapshotTests": "snap",
                    },
                    "groupedSuiteOwners": {
                        "GroupedSuite": next(iter(self.workers["units"]))
                    },
                }
            )
        )
        self.results = self.build / "results"
        for worker, items in self.workers.items():
            junit = None
            if items:
                report = ET.Element("testsuites")
                for name in items:
                    suite = name + "/ValueTests" if worker == "units" else name
                    ET.SubElement(report, "testcase", file=suite, id="readsValue()")
                junit = self.build / "results.xml"
                ET.ElementTree(report).write(junit)
            coverage.stage(
                self.build,
                worker,
                junit,
                "units-job" if worker == "units" else "snapshot-job",
            )

    def verify(self, commit="test-build", workflow="workflow"):
        with redirect_stdout(io.StringIO()):
            coverage.verify(self.root, self.build, commit, workflow)

    def test_native_inventory_tracks_declared_test_products_in_both_projects(self):
        units = self.workers["units"]
        self.assertTrue(
            {"WhereTests", "BroadwayCatalogTests", "CreditKitTests"} <= units
        )
        self.assertFalse({"StuffTestHost", "Where", "WhereUISnapshotTests"} & units)
        extra = """
            unitTests(name: "HelperChecks", sources: .paths(["//Helper/Tests/**"])),
            .target(name: "AppChecks", product: .unitTests),
        """
        projects = coverage.read_projects(self.root)
        with patch.object(coverage, "read_projects", return_value=[*projects, extra]):
            self.assertEqual(
                coverage.expected_workers(self.root)["units"],
                units | {"HelperChecks", "AppChecks"},
            )

    def test_full_inventory_including_intake_must_report_exactly_once(self):
        self.verify()
        extra = self.results / "unexpected.xml"
        extra.write_text("<testsuites/>")
        with self.assertRaisesRegex(ValueError, "unexpected worker"):
            self.verify()
        extra.unlink()
        (self.results / f"snapshots-{len(self.workers) - 2}.xml").unlink()
        with self.assertRaisesRegex(ValueError, "Missing"):
            self.verify()

    def test_rejects_a_different_build_workflow_or_checkout(self):
        with self.assertRaisesRegex(ValueError, "Wrong build"):
            self.verify(commit="other")
        with self.assertRaisesRegex(ValueError, "Wrong build"):
            self.verify(workflow="other")
        self.manifest.write_text(self.manifest.read_text() + "\n")
        with self.assertRaisesRegex(ValueError, "Stale"):
            self.verify()

    def test_unit_and_parallel_snapshot_results_require_distinct_jobs(self):
        for worker, job in (
            ("units", ""),
            ("units", "snapshot-job"),
            ("snapshots-1", "another-attempt"),
            ("snapshots-1", ""),
        ):
            file = self.results / f"{worker}.xml"
            original = file.read_bytes()
            report = ET.parse(file)
            report.getroot().set("job", job)
            report.write(file)
            with (
                self.subTest(worker=worker, job=job),
                self.assertRaisesRegex(ValueError, "job"),
            ):
                self.verify()
            file.write_bytes(original)

    def test_moved_results_and_incomplete_grouping_fail(self):
        unit = self.results / "units.xml"
        unit.write_bytes((self.results / "snapshots-0.xml").read_bytes())
        with self.assertRaisesRegex(ValueError, "misplaced"):
            self.verify()
        manifest = json.loads(self.manifest.read_text())
        manifest.pop("groupedSuiteOwners")
        self.manifest.write_text(json.dumps(manifest))
        with self.assertRaisesRegex(ValueError, "groupedSuiteOwners"):
            self.verify()

    def test_failed_duplicate_missing_extra_and_all_skipped_groups_are_rejected(self):
        for worker, name in (("units", "FooTests"), ("snapshots-0", "FooTests/Views")):
            for error in (
                "failure",
                "error",
                "skipped",
                "duplicate",
                "missing",
                "extra",
            ):
                with (
                    self.subTest(worker=worker, error=error),
                    self.assertRaises(ValueError),
                ):
                    report = ET.Element("testsuites")
                    case = ET.SubElement(
                        report, "testcase", file="FooTests/Views", id="first"
                    )
                    if error == "duplicate":
                        report.append(case)
                    elif error == "missing":
                        report.remove(case)
                    elif error == "extra":
                        ET.SubElement(
                            report, "testcase", file="ExtraTests/Views", id="first"
                        )
                    else:
                        ET.SubElement(case, error)
                    coverage.check_cases(report, worker, {name})

    def test_only_empty_intake_can_omit_junit(self):
        with self.assertRaises(ValueError):
            coverage.stage(self.build, "units", None, "unit-job")
        empty = ET.Element("testsuites")
        self.assertEqual(coverage.check_cases(empty, "snapshots-3", set()), 0)
        with self.assertRaisesRegex(ValueError, "missing"):
            coverage.check_cases(empty, "snapshots-3", {"NewSnapshotTests/Example"})
        ET.SubElement(empty, "testcase", file="ExtraTests/Example", id="first")
        with self.assertRaisesRegex(ValueError, "unexpected"):
            coverage.check_cases(empty, "snapshots-3", set())
