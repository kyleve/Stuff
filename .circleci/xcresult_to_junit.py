#!/usr/bin/env python3
"""Convert Xcode 27 test result bundles into CircleCI-compatible JUnit XML."""

import argparse
from collections import Counter
from functools import cache
import json
import math
import pathlib
import subprocess
import sys
from typing import NamedTuple
import xml.etree.ElementTree as ET


sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))

from Tools.Testing.Sources.grouped_tests import GROUPED_BUNDLE, GroupedTestSuites
from Tools.repository import repository_root
from Tools.Testing.Sources.xcode_results import test_duration


OUTCOMES = {
    "Passed": "passedTests",
    "Failed": "failedTests",
    "Skipped": "skippedTests",
    "Expected Failure": "expectedFailures",
}
EXECUTION_NODES = {
    "Test Plan",
    "Unit test bundle",
    "Test Suite",
    "Test Case",
    "Arguments",
    "Repetition",
    "Test Case Run",
}


class Case(NamedTuple):
    bundle: str
    suite: str
    name: str
    result: str
    elapsed: float
    identifier: str = ""


def duration(node):
    return test_duration(node)


def read_result(result, report, strict):
    completed = subprocess.run(
        ["xcrun", "xcresulttool", "get", "test-results", report, "--path", str(result)],
        capture_output=True,
        check=False,
        text=True,
    )
    if completed.returncode != 0:
        message = f"could not read {report} from {result}: {completed.stderr.strip()}"
        if strict:
            raise ValueError(message)
        print(f"warning: {message}", file=sys.stderr)
        return {}
    document = json.loads(completed.stdout)
    if strict and not isinstance(document, dict):
        raise ValueError(f"malformed {report} for {result}")
    return document


def verify_summary(result, plan, cases):
    summary = read_result(result, "summary", strict=True)
    start, finish = summary.get("startTime"), summary.get("finishTime")
    if (
        not all(
            type(value) in (int, float) and math.isfinite(value)
            for value in (start, finish)
        )
        or finish < start
    ):
        raise ValueError(f"incomplete test action in {result}")

    # Xcode counts a parameterized function once, even when multiple argument
    # nodes record known issues. Compare case outcomes, not the console totals.
    counts = Counter(case.result for case in cases)
    expected = {key: counts[outcome] for outcome, key in OUTCOMES.items()}
    expected["totalTestCount"] = len(cases)
    for key, value in expected.items():
        if type(summary.get(key)) is not int or summary[key] != value:
            raise ValueError(f"{result}: {key} does not match the parsed test cases")
    status = "Failed" if counts["Failed"] else "Passed"
    if (
        not cases
        or summary.get("result") != status
        or plan.get("result") != status
        or (status == "Passed" and summary.get("testFailures"))
    ):
        raise ValueError(f"incomplete or inconsistent test results in {result}")


def test_cases_in(result, grouped_suites, *, strict=False):
    document = read_result(result, "tests", strict)
    roots = document.get("testNodes", [])
    if strict and (
        not isinstance(roots, list)
        or len(roots) != 1
        or not isinstance(roots[0], dict)
        or roots[0].get("nodeType") != "Test Plan"
    ):
        raise ValueError(f"expected one test plan in {result}")
    cases = []

    def walk(node, bundle=None, suite="Tests"):
        if strict and (
            not isinstance(node, dict)
            or not isinstance(node.get("children", []), list)
            or not isinstance(node.get("name"), str)
            or not isinstance(node.get("nodeType"), str)
        ):
            raise ValueError(f"malformed test node in {result}")
        kind = node.get("nodeType", "")
        name = node.get("name", "")
        outcome = node.get("result", "Unknown")
        if strict and ("result" in node or kind in EXECUTION_NODES):
            if not isinstance(outcome, str) or outcome not in OUTCOMES:
                raise ValueError(f"unknown outcome for {kind} {name!r} in {result}")
            if outcome == "Failed" and roots[0].get("result") != "Failed":
                raise ValueError(f"unreported failure for {name!r} in {result}")
        if kind == "Unit test bundle":
            bundle = name
        elif kind == "Test Suite":
            suite = name
        elif kind == "Test Case":
            identifier = node.get("nodeIdentifier", "")
            if strict and (
                not bundle
                or not name
                or not isinstance(identifier, str)
                or not identifier
            ):
                raise ValueError(f"missing test identity in {result}")
            physical = bundle or "Xcode"
            logical = (
                grouped_suites().logical_bundle(identifier)
                if physical == GROUPED_BUNDLE
                else physical
            )
            # Some suites share the bundle name. In Suite/test() the first
            # component is still the suite, even when it equals the bundle.
            relative = (
                identifier.removeprefix(physical + "/")
                if identifier.count("/") >= 2
                else identifier
            )
            if strict and logical.endswith("SnapshotTests"):
                # Snapshot assignments use the top-level Swift declaration.
                # A nested suite or a custom label need not have that name.
                suite = relative.partition("/")[0].partition(".")[0]
            cases.append(
                Case(
                    logical,
                    suite,
                    name,
                    outcome,
                    duration(node),
                    f"{logical}/{relative}" if identifier else "",
                )
            )
        for child in node.get("children", []):
            walk(child, bundle, suite)

    for root in roots:
        walk(root)
    if strict:
        verify_summary(result, roots[0], cases)
    return cases


def write_junit(test_cases, output):
    suites = ET.Element("testsuites")
    grouped = {}
    for case in test_cases:
        grouped.setdefault((case.bundle, case.suite), []).append(case)
    for (bundle, suite_name), cases in sorted(grouped.items()):
        failures = sum(case.result.lower() == "failed" for case in cases)
        skipped = sum(case.result.lower() == "skipped" for case in cases)
        suite = ET.SubElement(
            suites,
            "testsuite",
            name=f"{bundle}.{suite_name}",
            tests=str(len(cases)),
            failures=str(failures),
            skipped=str(skipped),
            time=f"{sum(case.elapsed for case in cases):.3f}",
        )
        for case in cases:
            test_case = ET.SubElement(
                suite,
                "testcase",
                classname=f"{bundle}.{suite_name}",
                file=f"{bundle}/{suite_name}",
                name=case.name,
                time=f"{case.elapsed:.3f}",
            )
            if case.identifier:
                test_case.set("id", case.identifier)
            if case.result.lower() == "failed":
                ET.SubElement(
                    test_case, "failure", message="Failed; see the xcresult artifact"
                )
            elif case.result.lower() == "skipped":
                ET.SubElement(test_case, "skipped")
            elif case.result == "Expected Failure":
                test_case.set("status", "Expected Failure")

    output.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(suites).write(output, encoding="utf-8", xml_declaration=True)
    print(f"Exported {len(test_cases)} test results to {output}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input_directory", type=pathlib.Path)
    parser.add_argument("output", type=pathlib.Path)
    parser.add_argument("--test-artifact-manifest", type=pathlib.Path)
    parser.add_argument(
        "--require-scheme",
        action="append",
        default=[],
        metavar="NAME",
        help="Require exactly these complete .xcresult bundles (repeat for each scheme)",
    )
    args = parser.parse_args()
    strict = bool(args.require_scheme)

    @cache
    def grouped_suites():
        return GroupedTestSuites.from_manifest_or_repository(
            repository_root(__file__),
            args.test_artifact_manifest,
            require_manifest=strict,
        )

    try:
        results = sorted(args.input_directory.glob("*.xcresult"))
        if strict:
            expected = sorted(f"{scheme}.xcresult" for scheme in args.require_scheme)
            if [result.name for result in results] != expected or any(
                result.is_symlink() or not result.is_dir() for result in results
            ):
                raise ValueError(
                    f"expected exactly {expected} in {args.input_directory}"
                )
            if "Stuff-iOS-FullTests" in args.require_scheme:
                grouped_suites()
        test_cases = [
            case
            for result in results
            for case in test_cases_in(result, grouped_suites, strict=strict)
        ]
        if strict and len({case.identifier for case in test_cases}) != len(test_cases):
            raise ValueError("duplicate test identifier in Xcode results")
        write_junit(test_cases, args.output)
        if strict and any(case.result == "Failed" for case in test_cases):
            raise ValueError(f"test failures recorded in {args.output}")
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
