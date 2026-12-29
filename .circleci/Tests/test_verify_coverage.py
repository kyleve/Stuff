"""Confirm the full inventory and the verifier's release gate on Linux."""

import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET
from uuid import uuid4

from Tools.CI import ios, ios_coverage, ios_handoff, ios_scope, validation


class VerificationTests(unittest.TestCase):
    def test_both_projects_and_the_intake_are_in_full_validation(self):
        # This is the production inventory contract. A new unit target must
        # enter the verifier even before it has historical test results.
        source = ios_scope.resolve(ios.ROOT, {"mode": "full"}, "sharded")
        workers = source.assignments(ios.ROOT, "sharded")
        self.assertEqual(
            workers.keys(),
            {"units", "snapshots-0", "snapshots-1", "snapshots-2", "snapshots-3"},
        )
        self.assertTrue(
            {"WhereTests", "BroadwayCatalogTests", "CreditKitTests"} <= workers["units"]
        )
        self.assertFalse(
            {"StuffTestHost", "Where", "WhereUISnapshotTests"} & workers["units"]
        )
        app, tests = [
            ios_scope.declarations((ios.ROOT / path).read_text())
            for path in ios_scope.PROJECT_MANIFESTS
        ]
        with patch.object(
            ios_scope,
            "declarations",
            side_effect=[
                dict(app, AppChecks=".target(product: .unitTests)"),
                dict(tests, HelperChecks="unitTests()"),
            ],
        ):
            self.assertEqual(
                ios_scope.inventory(ios.ROOT).units,
                source.units | {"Apps/AppChecks", "Tests/HelperChecks"},
            )

    def test_the_final_gate_never_accepts_an_empty_list_of_jobs(self):
        env = {
            "CIRCLE_WORKFLOW_ID": str(uuid4()),
            "CIRCLE_WORKFLOW_JOB_ID": str(uuid4()),
            "IOS_LAYOUT": "none",
        }
        request = {"merge": "tested", "config": "cfg", "event": "pull_request"}
        with (
            patch.object(ios_handoff, "load", return_value=(request, {})),
            patch.object(validation, "jobs", return_value=[]),
            self.assertRaisesRegex(ValueError, "Missing CircleCI jobs"),
        ):
            ios_handoff.verify(ios.ROOT, env)

    def test_failed_duplicate_and_unexpected_tests_invalidate_a_passing_bundle(self):
        for error in ("failure", "error", "duplicate", "extra"):
            with self.subTest(error=error):
                report = ET.Element("testsuites")
                ET.SubElement(
                    report,
                    "testcase",
                    file="FruitTests/Views",
                    id="FruitTests/Views/first",
                )
                case = ET.SubElement(
                    report,
                    "testcase",
                    file="FruitTests/Views",
                    id="FruitTests/Views/second",
                )
                if error == "duplicate":
                    report.append(case)
                elif error == "extra":
                    case.set("file", "ExtraTests/Views")
                else:
                    ET.SubElement(case, error)
                with self.assertRaises(ValueError):
                    ios_coverage.check_cases(report, "units", {"FruitTests"})

    def test_units_need_a_pass_per_bundle_and_snapshots_per_suite(self):
        report = ET.Element("testsuites")
        skipped = ET.SubElement(
            report, "testcase", file="FruitTests/Views", id="FruitTests/Views/first"
        )
        ET.SubElement(skipped, "skipped")
        with self.assertRaisesRegex(ValueError, "FruitTests"):
            ios_coverage.check_cases(report, "units", {"FruitTests"})
        ET.SubElement(
            report, "testcase", file="FruitTests/Models", id="FruitTests/Models/first"
        )
        self.assertEqual(
            len(ios_coverage.check_cases(report, "units", {"FruitTests"})), 2
        )
        suites = {"FruitTests/Views", "FruitTests/Models"}
        with self.assertRaisesRegex(ValueError, "FruitTests/Views"):
            ios_coverage.check_cases(report, "snapshots-0", suites)
        ET.SubElement(
            report, "testcase", file="FruitTests/Views", id="FruitTests/Views/second"
        )
        self.assertEqual(
            len(ios_coverage.check_cases(report, "snapshots-0", suites)), 3
        )
