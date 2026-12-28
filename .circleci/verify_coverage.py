"""Match the current build's JUnit files against all native bundles and snapshot suites."""

import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import subprocess
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from Tools.Apple import artifacts
from Tools.CI import validation
from Tools.repository import repository_root
from Tools.Testing.grouped_tests import GroupedTestSuites
from Tools.Testing.snapshot_shards import execution_partition, load_plan
from Tools.Testing.test_targets import declarations, read_projects


def expected_workers(root):
    names = [
        name
        for project in read_projects(root)
        for name, target in declarations(project).items()
        if target.startswith("unitTests(")
        or re.search(r"\bproduct:\s*\.(unitTests|uiTests)\b", target)
    ]
    units = {name for name in names if not name.endswith("SnapshotTests")}
    inventory, shards = execution_partition(
        load_plan(root / ".circleci/snapshot-shards.json"), root
    )
    snapshots = {suite.partition("/")[0] for suite in inventory}
    if not units or len(names) != len(set(names)) or units | snapshots != set(names):
        raise ValueError("Incomplete or inconsistent native inventory")
    return {
        "units": units,
        **{f"snapshots-{i}": set(shard) for i, shard in enumerate(shards)},
    }


def manifest_id(build):
    return hashlib.sha256((build / "manifest.json").read_bytes()).hexdigest()


def stage(build, worker, junit, job):
    # An explicitly empty intake still owes a result. Never treat missing XML
    # from an active worker as an empty run.
    if junit is None:
        if worker == "units":
            raise ValueError("Unit tests require a JUnit file")
        report = ET.Element("testsuites")
    else:
        report = ET.parse(junit).getroot()
    report.set("worker", worker)
    report.set("job", job)
    report.set("manifest", manifest_id(build))
    directory = build / "results"
    directory.mkdir(exist_ok=True)
    with (directory / f"{worker}.xml").open("xb") as stream:
        ET.ElementTree(report).write(stream, encoding="utf-8", xml_declaration=True)


def check_cases(report, worker, expected):
    seen = set()
    passed = set()
    for case in report.iter("testcase"):
        suite = case.attrib["file"]
        name = suite.partition("/")[0] if worker == "units" else suite
        key = (suite, case.attrib["id"])
        if not key[1] or key in seen or name not in expected:
            raise ValueError(f"{worker} has a duplicate or unexpected test {key}")
        seen.add(key)
        if case.find("failure") is not None or case.find("error") is not None:
            raise ValueError(f"{worker} failed {key}")
        if case.find("skipped") is None:
            passed.add(name)
    if passed != expected:
        raise ValueError(
            f"{worker} missing or all skipped: {sorted(expected - passed)}"
        )
    return len(seen)


def verify(root, build, commit, workflow):
    path = build / "manifest.json"
    contents = path.read_bytes()
    manifest = json.loads(contents)
    if (
        manifest["formatVersion"] != artifacts.FORMAT_VERSION
        or manifest["commit"] != commit
        or not workflow
        or manifest["workflow"] != workflow
        or set(manifest["schemes"]) != {artifacts.FULL, artifacts.SNAPSHOTS}
    ):
        raise ValueError("Wrong build revision, workflow or schemes")
    groups = GroupedTestSuites.from_manifest(manifest)
    workers = expected_workers(root)
    if not groups.bundles <= workers["units"]:
        raise ValueError("Unknown grouped unit bundle")
    directory = build / "results"
    if {p.name for p in directory.iterdir()} != {f"{w}.xml" for w in workers}:
        raise ValueError("Missing or unexpected worker results")
    digest = hashlib.sha256(contents).hexdigest()
    jobs = {}
    for worker, expected in workers.items():
        file = directory / f"{worker}.xml"
        if file.is_symlink() or not file.is_file():
            raise ValueError(f"Invalid worker result for {worker}")
        report = ET.parse(file).getroot()
        if report.get("worker") != worker or report.get("manifest") != digest:
            raise ValueError(f"Stale or misplaced results for {worker}")
        role = worker.partition("-")[0]
        job = report.get("job")
        if not job or jobs.setdefault(role, job) != job:
            raise ValueError(f"Expected one job for {role}")
        count = check_cases(report, worker, expected)
        print(f"{worker} covered {len(expected)} groups in {count} cases")
    if jobs["units"] == jobs["snapshots"]:
        raise ValueError("Unit and snapshot results must come from different jobs")
    return jobs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("units", "snapshots", "verify", "full"))
    args = parser.parse_args()
    root = repository_root(__file__)
    build = root / "ci-test-build"
    if args.command in ("verify", "full"):
        commit = subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=root, text=True
        ).strip()
        workflow = os.environ["CIRCLE_WORKFLOW_ID"]
        native = verify(root, build, commit, workflow)
        if args.command == "full":
            validation.verify(
                build / "checks",
                validation.jobs(workflow),
                native,
                workflow=workflow,
                verifier=os.environ["CIRCLE_WORKFLOW_JOB_ID"],
                commit=commit,
                config=os.environ["VALIDATION_CONFIG_SHA"],
                event=os.environ["VALIDATION_EVENT"],
            )
        return
    job = os.environ["CIRCLE_WORKFLOW_JOB_ID"]
    if args.command == "units":
        stage(build, "units", root / "test-results-ios/results.xml", job)
    else:
        index = int(os.environ["CIRCLE_NODE_INDEX"])
        assignment = Path(os.environ["TEST_WORKDIR"]) / "assignment.txt"
        junit = root / "test-results-snapshots/results.xml"
        if not assignment.read_bytes() and not junit.exists():
            junit = None
        stage(build, f"snapshots-{index}", junit, job)


if __name__ == "__main__":
    try:
        main()
    except (KeyError, OSError, ValueError, ET.ParseError) as error:
        sys.exit(f"error: {error}")
