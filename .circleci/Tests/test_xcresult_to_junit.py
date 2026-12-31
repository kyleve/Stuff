#!/usr/bin/env python3
"""Tests for the CircleCI JUnit converter."""

import importlib.util
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import xml.etree.ElementTree as ET


SCRIPT = pathlib.Path(__file__).parents[1] / "xcresult_to_junit.py"
SPEC = importlib.util.spec_from_file_location("xcresult_to_junit", SCRIPT)
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class JUnitTests(unittest.TestCase):
    def test_cli_rejects_malformed_results_but_accepts_an_empty_tree(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / "input" / "result.xcresult").mkdir(parents=True)
            command = root / "xcrun"
            command.write_text(
                f"#!{sys.executable}\nimport os\nprint(os.environ['XCODE_TEST_JSON'])\n"
            )
            command.chmod(0o755)
            output = root / "results.xml"
            for document in (
                [],
                {"testNodes": [42]},
                {"testNodes": [{"children": [42]}]},
            ):
                with self.subTest(document=document):
                    completed = subprocess.run(
                        [sys.executable, str(SCRIPT), str(root / "input"), str(output)],
                        env={
                            **os.environ,
                            "PATH": str(root) + os.pathsep + os.environ["PATH"],
                            "XCODE_TEST_JSON": json.dumps(document),
                        },
                        capture_output=True,
                        text=True,
                        check=False,
                    )
                    self.assertNotEqual(completed.returncode, 0)
                    self.assertFalse(output.exists())
                    self.assertIn("AttributeError", completed.stderr)
            completed = subprocess.run(
                [sys.executable, str(SCRIPT), str(root / "input"), str(output)],
                env={
                    **os.environ,
                    "PATH": str(root) + os.pathsep + os.environ["PATH"],
                    "XCODE_TEST_JSON": '{"testNodes": []}',
                },
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(completed.returncode, 0, completed.stderr)
            self.assertEqual(ET.parse(output).findall("./testsuite/testcase"), [])

    def test_converter_preserves_precision_and_sums_parameterized_executions(self):
        document = {
            "testNodes": [
                {
                    "nodeType": "Unit test bundle",
                    "name": "CoreTests",
                    "children": [
                        {
                            "nodeType": "Test Suite",
                            "name": "ValuesTests",
                            "children": [
                                {
                                    "nodeType": "Test Case",
                                    "name": "values(_:)",
                                    "result": "Passed",
                                    "duration": "8s",
                                    "durationInSeconds": 8.503,
                                    "children": [
                                        {
                                            "nodeType": "Arguments",
                                            "duration": "0.22s",
                                            "durationInSeconds": 0.221,
                                        },
                                        {
                                            "nodeType": "Arguments",
                                            "duration": "16s",
                                            "durationInSeconds": 16.785,
                                        },
                                    ],
                                }
                            ],
                        }
                    ],
                }
            ]
        }
        with patch.object(MODULE.subprocess, "run") as run:
            run.return_value.returncode = 0
            run.return_value.stdout = json.dumps(document)
            cases = MODULE.test_cases_in(pathlib.Path("result.xcresult"), None)

        with tempfile.TemporaryDirectory() as directory:
            output = pathlib.Path(directory) / "results.xml"
            MODULE.write_junit(cases, output)
            records = ET.parse(output).findall("./testsuite/testcase")
            self.assertEqual(len(records), 1)
            self.assertEqual(records[0].get("time"), "17.006")
            self.assertEqual(records[0].get("file"), "CoreTests/ValuesTests")

    def test_cli_attributes_grouped_cases_to_the_original_module(self):
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            (root / "one.xcresult").mkdir()
            command = root / "xcrun"
            command.write_text(
                f"#!{sys.executable}\nimport os\nprint(os.environ['XCODE_TEST_JSON'])\n"
            )
            command.chmod(0o755)
            manifest = root / "manifest.json"
            manifest.write_text(
                json.dumps({"groupedSuiteOwners": {"Feature": "CoreTests"}})
            )
            leaf = {
                "nodeType": "Test Case",
                "nodeIdentifier": "Feature/Nested/example()",
                "name": "Case label",
                "result": "Failed",
            }
            suite = {
                "nodeType": "Test Suite",
                "name": "Nested label",
                "children": [leaf],
            }
            physical = {
                "nodeType": "Unit test bundle",
                "name": "GroupedLibraryTests",
                "children": [suite],
            }
            output = root / "results.xml"
            subprocess.run(
                [
                    sys.executable,
                    str(SCRIPT),
                    str(root),
                    str(output),
                    "--test-artifact-manifest",
                    str(manifest),
                ],
                env={
                    **os.environ,
                    "PATH": str(root) + os.pathsep + os.environ["PATH"],
                    "XCODE_TEST_JSON": json.dumps({"testNodes": [physical]}),
                },
                check=True,
                capture_output=True,
            )
            case = ET.parse(output).find("./testsuite/testcase")
            self.assertEqual(case.get("classname"), "CoreTests.Nested label")
            self.assertEqual(case.get("file"), "CoreTests/Nested label")
            self.assertEqual(case.get("name"), "Case label")
            self.assertIsNotNone(case.find("failure"))

    def test_duration_reads_xcode_compound_units(self):
        self.assertEqual(MODULE.duration({"duration": "1m 12s"}), 72.0)
        self.assertEqual(MODULE.duration({"duration": "1h 2m 3.5s"}), 3723.5)
        self.assertEqual(MODULE.duration({"duration": "320ms"}), 0.32)

    def test_duration_rejects_unknown_formats(self):
        self.assertIsNone(MODULE.duration({"duration": "not a duration"}))
        self.assertIsNone(
            MODULE.duration({"duration": "1s", "children": [{"nodeType": "Arguments"}]})
        )
        self.assertEqual(MODULE.duration({"durationInSeconds": 0}), 0.0)

    def test_case_uses_bundle_and_suite_as_timing_file(self):
        with tempfile.TemporaryDirectory() as directory:
            output = pathlib.Path(directory) / "results.xml"
            MODULE.write_junit(
                [
                    MODULE.Case(
                        "WhereUISnapshotTests",
                        "CalendarTests",
                        "calendar",
                        "Passed",
                        1.25,
                    )
                ],
                output,
            )

            test_case = ET.parse(output).find("./testsuite/testcase")
            self.assertEqual(
                test_case.get("file"), "WhereUISnapshotTests/CalendarTests"
            )
            self.assertEqual(test_case.get("time"), "1.250")


class StrictJUnitTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = pathlib.Path(temporary.name)
        self.output = self.root / "junit.xml"
        self.manifest = self.root / "manifest.json"
        command = self.root / "xcrun"
        command.write_text(
            f"#!{sys.executable}\n"
            "import pathlib, sys\n"
            "assert sys.argv[1:4] == ['xcresulttool', 'get', 'test-results']\n"
            "print((pathlib.Path(sys.argv[-1]) / sys.argv[4]).read_text())\n"
        )
        command.chmod(0o755)
        self.case = {
            "nodeType": "Test Case",
            "nodeIdentifier": "Outer/Nested/test()",
            "name": "Example",
            "result": "Passed",
        }
        self.summary = {
            "result": "Passed",
            "startTime": 1.1,
            "finishTime": 2.2,
            "totalTestCount": 1,
            "passedTests": 1,
            "expectedFailures": 0,
            "failedTests": 0,
            "skippedTests": 0,
            "testFailures": [],
        }

    def result(self, scheme, bundle, cases=None, **overrides):
        path = self.root / f"{scheme}.xcresult"
        path.mkdir(exist_ok=True)
        summary = {**self.summary, **overrides}
        node = {
            "nodeType": "Test Suite",
            "name": "Nested label",
            "result": summary["result"],
            "children": [self.case] if cases is None else cases,
        }
        for kind, name in (("Unit test bundle", bundle), ("Test Plan", scheme)):
            node = {
                "nodeType": kind,
                "name": name,
                "result": summary["result"],
                "children": [node],
            }
        (path / "tests").write_text(json.dumps({"testNodes": [node]}))
        (path / "summary").write_text(json.dumps(summary))
        return path

    def export(self, *schemes, error=None):
        args = [sys.executable, SCRIPT, self.root, self.output]
        for scheme in schemes:
            args.extend(["--require-scheme", scheme])
        if self.manifest.exists():
            args.extend(["--test-artifact-manifest", self.manifest])
        completed = subprocess.run(
            args,
            env={
                **os.environ,
                "PATH": str(self.root) + os.pathsep + os.environ["PATH"],
            },
            capture_output=True,
            text=True,
        )
        if error:
            self.assertNotEqual(0, completed.returncode)
            self.assertIn(error, completed.stderr)
        else:
            self.assertEqual(0, completed.returncode, completed.stderr)

    def test_missing_extra_or_unreadable_results_cannot_hide_behind_a_pass(self):
        self.result("A", "CoreTests")
        self.export("A", "B", error="expected exactly")
        sibling = self.result("B", "UITests")
        self.export("A", error="expected exactly")
        for report in ("summary", "tests"):
            (sibling / report).unlink()
            self.export("A", "B", error=f"could not read {report}")
            self.assertFalse(self.output.exists())

    def test_rejects_incomplete_actions_and_inconsistent_counts(self):
        for fields, reason in (
            ({"finishTime": None}, "incomplete test action"),
            ({"finishTime": 0}, "incomplete test action"),
            ({"result": "Cancelled"}, "unknown outcome"),
            ({"result": "Failed"}, "inconsistent test results"),
            ({"testFailures": [{"testName": "Unexpected"}]}, "inconsistent"),
            ({"totalTestCount": 2}, "totalTestCount"),
            ({"passedTests": True}, "passedTests"),
            ({"skippedTests": 1}, "skippedTests"),
            ({"failedTests": 1}, "failedTests"),
            ({"expectedFailures": 1}, "expectedFailures"),
        ):
            with self.subTest(fields=fields):
                self.result("A", "CoreTests", **fields)
                self.export("A", error=reason)
                self.assertFalse(self.output.exists())

    def test_unknown_or_duplicate_cases_in_a_passing_bundle_reject_conversion(self):
        for fields, reason in (
            ({"nodeIdentifier": ""}, "missing test identity"),
            ({"result": "unknown"}, "unknown outcome"),
            ({"result": "Failed"}, "unreported failure"),
            (
                {"children": [{"name": "input", "nodeType": "Arguments"}]},
                "unknown outcome",
            ),
            ({}, "duplicate test identifier"),
        ):
            with self.subTest(fields=fields):
                self.result(
                    "A",
                    "CoreTests",
                    [self.case, {**self.case, **fields}],
                    passedTests=2,
                    totalTestCount=2,
                )
                self.export("A", error=reason)
                self.assertFalse(self.output.exists())

    def test_grouped_results_require_the_artifact_owner(self):
        self.result("Stuff-iOS-FullTests", "GroupedLibraryTests")
        self.export("Stuff-iOS-FullTests", error="groupedSuiteOwners")
        self.manifest.write_text("{}")
        self.export("Stuff-iOS-FullTests", error="groupedSuiteOwners")
        self.manifest.write_text('{"groupedSuiteOwners": {"Other":"CoreTests"}}')
        self.export("Stuff-iOS-FullTests", error="no logical test module")
        self.assertFalse(self.output.exists())
        self.manifest.write_text('{"groupedSuiteOwners": {"Outer":"CoreTests"}}')
        self.export("Stuff-iOS-FullTests")
        case = ET.parse(self.output).find(".//testcase")
        self.assertEqual("CoreTests/Outer/Nested/test()", case.get("id"))

    def test_nested_snapshot_arguments_and_known_issues_keep_one_logical_case(self):
        argument = {
            "nodeType": "Arguments",
            "name": "value",
            "result": "Expected Failure",
        }
        cases = [
            self.case,
            {
                **self.case,
                "nodeIdentifier": "Outer.Nested/more(_:)",
                "result": "Expected Failure",
                "children": [argument, argument],
            },
            {**self.case, "nodeIdentifier": "Outer/later()", "result": "Skipped"},
        ]
        self.result(
            "Images",
            "UISnapshotTests",
            cases,
            expectedFailures=1,
            skippedTests=1,
            totalTestCount=3,
        )
        self.export("Images")
        junit = ET.parse(self.output)
        self.assertEqual(3, len(junit.findall(".//testcase")))
        self.assertEqual(
            {"UISnapshotTests/Outer"},
            {case.get("file") for case in junit.iter("testcase")},
        )
        self.assertEqual(
            1, len(junit.findall(".//testcase[@status='Expected Failure']"))
        )
        self.assertEqual(1, len(junit.findall(".//skipped")))
        self.assertFalse(junit.findall(".//failure"))

    def test_snapshot_suite_can_have_the_same_name_as_its_bundle(self):
        name = "FeatureSnapshotTests"
        cases = [
            {**self.case, "nodeIdentifier": f"{name}/first()"},
            {**self.case, "nodeIdentifier": f"{name}/{name}/second()"},
        ]
        self.result("Images", name, cases, passedTests=2, totalTestCount=2)
        self.export("Images")
        self.assertEqual(
            {case.get("file") for case in ET.parse(self.output).iter("testcase")},
            {f"{name}/{name}"},
        )

    def test_failed_case_is_visible_in_junit_and_fails_the_command(self):
        self.case["result"] = "Failed"
        self.result("A", "CoreTests", result="Failed", passedTests=0, failedTests=1)
        self.export("A", error="test failures recorded")
        self.assertIsNotNone(ET.parse(self.output).find(".//testcase/failure"))


if __name__ == "__main__":
    unittest.main()
