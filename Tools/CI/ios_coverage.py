"""Check coverage against the setup request, source declarations and compiled cases."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from xml.etree import ElementTree as ET

from Tools.Apple import artifacts
from Tools.CI import ios_scope
from Tools.CI.ios_request import digest
from Tools.CI.ios_scope import names
from Tools.Testing.grouped_tests import GROUPED_BUNDLE, GroupedTestSuites


def read(path):
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"Missing or linked evidence: {path}")
    return json.loads(path.read_bytes())


def manifest_id(directory):
    return hashlib.sha256((directory / "manifest.json").read_bytes()).hexdigest()


def compiled_cases(enumeration, scope, groups):
    """Map the whole compiled module before taking any selected subset."""
    if enumeration.keys() != scope.schemes.keys():
        raise ValueError("Missing compiled inventory")
    cases = set()
    grouped_suites = set()
    for scheme, targets in scope.schemes.items():
        document = enumeration[scheme]
        [plan] = document["values"]
        if document["errors"] or plan["testPlan"] != scheme:
            raise ValueError(f"Failed to enumerate {scheme}")
        seen = set()
        for case in [*plan["enabledTests"], *plan["disabledTests"]]:
            bundle, _, suffix = case["identifier"].partition("/")
            if not suffix:
                raise ValueError("Missing compiled case identifier")
            if bundle == GROUPED_BUNDLE:
                bundle = groups.logical_bundle(suffix)
                grouped_suites.add(suffix.partition("/")[0].partition(".")[0])
            identifier = f"{bundle}/{suffix}"
            if identifier in cases:
                raise ValueError(f"Duplicate compiled case: {identifier}")
            cases.add(identifier)
            seen.add(bundle)
        expected = names(targets)
        if GROUPED_BUNDLE in expected:
            expected.remove(GROUPED_BUNDLE)
            expected.update(names(scope.members))
        if seen != expected:
            raise ValueError(
                f"Compiled and requested products differ: {sorted(seen ^ expected)}"
            )
    if groups and grouped_suites != groups.owners.keys():
        raise ValueError("Grouped source suites differ from the compiled inventory")
    return cases


def suite(identifier):
    bundle, _, test = identifier.partition("/")
    return f"{bundle}/{test.partition('/')[0].partition('.')[0]}"


def check_cases(report, worker, expected):
    if report.tag != "testsuites" or (
        not expected and (len(report) or report.attrib or report.text)
    ):
        raise ValueError(f"Invalid test report for {worker}")
    if report.find(".//error") is not None or report.find(".//failure") is not None:
        raise ValueError(f"{worker} reported a failure")
    for node in (report, *report.iter("testsuite")):
        for key, count in (
            ("tests", len(node.findall(".//testcase"))),
            ("skipped", len(node.findall(".//skipped"))),
            ("failures", 0),
            ("errors", 0),
        ):
            if key in node.attrib and node.attrib[key] != str(count):
                raise ValueError(f"{worker} reported inconsistent {key}")
    seen = set()
    passed = set()
    for case in report.iter("testcase"):
        file = case.attrib["file"]
        name = file.partition("/")[0] if worker == "units" else file
        key = case.attrib["id"]
        if not key or key in seen or name not in expected:
            raise ValueError(f"{worker} has a duplicate or unexpected test {key}")
        if key.partition("/")[0] != file.partition("/")[0] or (
            worker != "units" and suite(key) != file
        ):
            raise ValueError(f"Misplaced test case {key}")
        seen.add(key)
        if case.find("skipped") is None:
            passed.add(name)
    if passed != expected:
        raise ValueError(
            f"{worker} missing or all skipped: {sorted(expected - passed)}"
        )
    return seen


def check_invocation(record, manifest, scope, groups, worker, expected, full):
    if not expected:
        if record is not None:
            raise ValueError("Unexpected invocation on an empty worker")
        return
    units = worker == "units"
    scheme = scope.unit_scheme if units else artifacts.SNAPSHOTS
    path = Path(manifest["artifactRoot"]) / manifest["schemes"][scheme]
    if record["scheme"] != scheme or record["product"] != str(path):
        raise ValueError("Wrong test scheme or run file")
    if units:
        filters = [] if full else sorted(expected)
        if groups:
            filters = groups.filters(filters)
        if record["response"] is not None or record["filters"] != [
            f"-only-testing:{item}" for item in filters
        ]:
            raise ValueError("Unit filter differs from the whole requested bundles")
    elif (
        record["response"] != sorted(expected)
        or len(record["filters"]) != 2
        or record["filters"][0] != "-only-testing"
        or not record["filters"][1].startswith("@")
    ):
        raise ValueError(f"Wrong test assignment for {worker}")


def verify_build(directory, request, scope, workflow, builder, layout):
    record = read(directory / "build.json")
    if (
        record["request"] != digest(request)
        or record["workflow"] != workflow
        or record["job"] != builder
        or record["layout"] != layout
        or record["commit"] != request["merge"]
    ):
        raise ValueError("Wrong build revision, job, request or layout")
    work = request["work"]
    if record["swiftChecks"] != ["layout", "implicit"]:
        raise ValueError("Missing Swift checks in the build")
    if record["products"].keys() != scope.products or (
        work["mode"] == "focused" and record["products"] != work["products"]
    ):
        raise ValueError("Built products differ from the request")
    if not scope.schemes:
        if (directory / "manifest.json").exists() or record["manifest"] is not None:
            raise ValueError("Unexpected test manifest for build-only request")
        return record, None, None
    manifest = artifacts.read_manifest(directory, evidence_only=True)
    if (
        manifest["commit"] != request["merge"]
        or manifest["workflow"] != workflow
        or manifest["schemes"].keys() != scope.schemes.keys()
        or Path(manifest["artifactRoot"])
        != Path(manifest["checkout"]) / ".build/ci-test-build"
        or manifest_id(directory) != record["manifest"]
    ):
        raise ValueError("Wrong or stale artifact manifest")
    groups = GroupedTestSuites.from_manifest(manifest) if scope.grouped else None
    if groups and (
        groups.bundles != names(scope.members)
        or (work["mode"] == "focused" and groups.owners != work["owners"])
    ):
        raise ValueError("Inconsistent grouped suite ownership")
    return record, manifest, groups


def verify(root, directory, request, layout, *, source, workflow, jobs):
    """All upstream jobs succeeded. Independently require the exact work and evidence."""
    work = request["work"]
    scope = ios_scope.resolve(source, work, layout)
    assignments = scope.assignments(root, layout)
    if not scope.products:
        if work.get("swiftChecks") != ["layout", "implicit"] or set(
            p.name for p in directory.iterdir()
        ) != {"checks"}:
            raise ValueError(
                "Missing Swift checks or unexpected products for zero-build validation"
            )
        return {}
    if read(directory / "request.json") != request:
        raise ValueError("The builder did not use the original request")
    build, manifest, groups = verify_build(
        directory, request, scope, workflow, jobs["build-ios-tests"], layout
    )
    receipts = {"build": build}
    results = directory / "results"
    actual = {p.name for p in results.iterdir()} if results.exists() else set()
    if actual != {
        f"{name}.{suffix}" for name in assignments for suffix in ("json", "xml")
    }:
        raise ValueError("Missing or unexpected worker results")
    if not assignments:
        return receipts
    cases = compiled_cases(read(results / "units.json")["compiled"], scope, groups)
    selected = names(scope.units | scope.images)
    all_cases = {case for case in cases if case.partition("/")[0] in selected}
    covered = set()
    for worker, expected in assignments.items():
        role = "test-ios" if worker == "units" else "snapshot"
        job = jobs["build-ios-tests" if layout == "serial" else role]
        receipt = read(results / (worker + ".json"))
        xml = results / (worker + ".xml")
        if (
            receipt["job"] != job
            or receipt["worker"] != worker
            or receipt["build"] != digest(build)
            or xml.is_symlink()
            or receipt["xml"] != hashlib.sha256(xml.read_bytes()).hexdigest()
        ):
            raise ValueError(f"Stale or misplaced evidence for {worker}")
        check_invocation(
            receipt["invocation"],
            manifest,
            scope,
            groups,
            worker,
            expected,
            work["mode"] == "full",
        )
        report = ET.parse(xml).getroot()
        found = check_cases(report, worker, expected)
        if covered & found:
            raise ValueError(f"Duplicate results on {worker}")
        covered.update(found)
        print(f"{worker} covered {len(expected)} groups in {len(found)} cases")
        receipts[worker] = receipt
    if covered != all_cases:
        raise ValueError(
            f"Results differ from unfiltered compiled cases: {sorted(covered ^ all_cases)[:10]}"
        )
    return receipts
