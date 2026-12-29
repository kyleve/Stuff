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


class WorkerReports(unittest.TestCase):
    def stage_reports(self, workers):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.build = Path(temp.name) / "ci-test-build"
        self.build.mkdir()
        self.manifest = self.build / "manifest.json"
        self.manifest.write_text(
            json.dumps(
                {
                    "formatVersion": coverage.artifacts.FORMAT_VERSION,
                    "commit": "test-build",
                    "workflow": "workflow",
                    "schemes": {
                        "Stuff-iOS-FullTests": "unit",
                        "StuffSnapshotTests": "snap",
                    },
                    "groupedSuiteOwners": {"GroupedSuite": min(workers["units"])},
                }
            )
        )
        self.results = self.build / "results"
        for worker, items in workers.items():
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


class NativeInventoryTests(WorkerReports):
    def test_native_inventory_tracks_declared_test_products_in_both_projects(self):
        root = coverage.repository_root(__file__)
        units = coverage.expected_workers(root)["units"]
        self.assertTrue(
            {"WhereTests", "BroadwayCatalogTests", "CreditKitTests"} <= units
        )
        self.assertFalse({"StuffTestHost", "Where", "WhereUISnapshotTests"} & units)
        # Stage the actual assignments, including the final intake even when empty.
        plan = coverage.load_plan(root / ".circleci/snapshot-shards.json")
        _, shards = coverage.execution_partition(plan, root)
        self.stage_reports(
            {
                "units": units,
                **{f"snapshots-{i}": shard for i, shard in enumerate(shards)},
            }
        )
        with redirect_stdout(io.StringIO()):
            jobs = coverage.verify(root, self.build, "test-build", "workflow")
        self.assertEqual(jobs, {"units": "units-job", "snapshots": "snapshot-job"})

        extra = """
            unitTests(name: "HelperChecks", sources: .paths(["//Helper/Tests/**"])),
            .target(name: "AppChecks", product: .unitTests),
        """
        projects = coverage.read_projects(root)
        with patch.object(coverage, "read_projects", return_value=[*projects, extra]):
            self.assertEqual(
                coverage.expected_workers(root)["units"],
                units | {"HelperChecks", "AppChecks"},
            )


class VerificationCommandTests(unittest.TestCase):
    def test_full_command_rejects_an_empty_provider_list_after_native_success(self):
        with (
            patch.object(sys, "argv", ["verify_coverage.py", "verify"]),
            patch.object(
                coverage.subprocess, "check_output", return_value="test-build\n"
            ),
            patch.dict(
                coverage.os.environ,
                CIRCLE_WORKFLOW_ID="workflow",
                CIRCLE_WORKFLOW_JOB_ID="verifier",
                VALIDATION_CONFIG_SHA="config",
                VALIDATION_EVENT="pull_request",
            ),
            patch.object(
                coverage,
                "verify",
                return_value={"units": "units", "snapshots": "snapshots"},
            ),
            patch.object(coverage.validation, "jobs", return_value=[]),
            self.assertRaisesRegex(ValueError, "Missing CircleCI jobs"),
        ):
            coverage.main()


class VerificationTests(WorkerReports):
    def setUp(self):
        self.workers = {
            "units": {"ExampleTests"},
            "snapshots-0": {"ExampleSnapshotTests/Library"},
            "snapshots-1": {"ExampleSnapshotTests/Reader"},
            "snapshots-2": set(),
        }
        self.stage_reports(self.workers)

    def verify(self, commit="test-build", workflow="workflow"):
        with (
            patch.object(coverage, "expected_workers", return_value=self.workers),
            redirect_stdout(io.StringIO()),
        ):
            coverage.verify(self.build.parent, self.build, commit, workflow)

    def test_full_inventory_including_intake_must_report_exactly_once(self):
        self.verify()
        extra = self.results / "unexpected.xml"
        extra.write_text("<testsuites/>")
        with self.assertRaisesRegex(ValueError, "unexpected worker"):
            self.verify()
        extra.unlink()
        (self.results / "snapshots-2.xml").unlink()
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
        # A worker can run another worker's suite and still label its own report correctly.
        snapshot = self.results / "snapshots-0.xml"
        original = snapshot.read_bytes()
        report = ET.parse(snapshot)
        report.find("testcase").set("file", "ExampleSnapshotTests/Reader")
        report.write(snapshot)
        with self.assertRaisesRegex(ValueError, "unexpected test"):
            self.verify()
        snapshot.write_bytes(original)

        unit = self.results / "units.xml"
        original_unit = unit.read_bytes()
        unit.write_bytes(original)
        with self.assertRaisesRegex(ValueError, "misplaced"):
            self.verify()
        unit.write_bytes(original_unit)

        manifest = json.loads(self.manifest.read_text())
        manifest.pop("groupedSuiteOwners")
        self.manifest.write_text(json.dumps(manifest))
        with self.assertRaisesRegex(ValueError, "groupedSuiteOwners"):
            self.verify()


class CaseCoverageTests(unittest.TestCase):
    def test_failed_duplicate_and_unexpected_tests_invalidate_a_passing_bundle(self):
        for error in ("failure", "error", "duplicate", "extra"):
            with self.subTest(error=error):
                report = ET.Element("testsuites")
                ET.SubElement(report, "testcase", file="FooTests/Views", id="first")
                case = ET.SubElement(
                    report, "testcase", file="FooTests/Views", id="second"
                )
                if error == "duplicate":
                    report.append(case)
                elif error == "extra":
                    case.set("file", "ExtraTests/Views")
                else:
                    ET.SubElement(case, error)
                with self.assertRaises(ValueError):
                    coverage.check_cases(report, "units", {"FooTests"})

    def test_units_need_a_pass_per_bundle_but_snapshots_need_one_per_suite(self):
        report = ET.Element("testsuites")
        skipped = ET.SubElement(report, "testcase", file="FooTests/Views", id="first")
        ET.SubElement(skipped, "skipped")
        with self.assertRaisesRegex(ValueError, "FooTests"):
            coverage.check_cases(report, "units", {"FooTests"})

        ET.SubElement(report, "testcase", file="FooTests/Models", id="first")
        self.assertEqual(coverage.check_cases(report, "units", {"FooTests"}), 2)
        suites = {"FooTests/Views", "FooTests/Models"}
        with self.assertRaisesRegex(ValueError, "FooTests/Views"):
            coverage.check_cases(report, "snapshots-0", suites)
        ET.SubElement(report, "testcase", file="FooTests/Views", id="second")
        self.assertEqual(coverage.check_cases(report, "snapshots-0", suites), 3)

    def test_only_empty_intake_can_omit_junit(self):
        with (
            tempfile.TemporaryDirectory() as build,
            self.assertRaisesRegex(ValueError, "require a JUnit"),
        ):
            coverage.stage(Path(build), "units", None, "unit-job")
        empty = ET.Element("testsuites")
        self.assertEqual(coverage.check_cases(empty, "snapshots-3", set()), 0)
        with self.assertRaisesRegex(ValueError, "missing"):
            coverage.check_cases(empty, "snapshots-3", {"NewSnapshotTests/Example"})
        ET.SubElement(empty, "testcase", file="ExtraTests/Example", id="first")
        with self.assertRaisesRegex(ValueError, "unexpected"):
            coverage.check_cases(empty, "snapshots-3", set())
