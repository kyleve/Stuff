"""Compare the Mac's affected-test preview with the full native run."""

from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

import test_artifacts
from ci_paths import TLA_SPEC_NAME
from repository import repository_root
from snapshot_shards import execution_partition, load_plan
from test_selection import declarations, read_projects, validate_shortcuts

ROOT = repository_root(__file__)
BUILD = ROOT / "ci-test-build"
VERSION = 1
POLICY = "compare"
NAME = re.compile(r"[A-Za-z_][A-Za-z_0-9]*")
SHA = re.compile(r"[0-9a-f]{40}")


def git(*args):
    return subprocess.check_output(
        ["git", *args], cwd=ROOT, text=True, timeout=60, stderr=subprocess.PIPE
    ).strip()


def identity(env):
    checkout = git("rev-parse", "HEAD")
    if checkout != env["CI_CHECKOUT_SHA"] or (
        env["CI_EVENT"] == "pull_request"
        and env.get("CI_HEAD_SHA")
        and env["CI_HEAD_SHA"] != checkout
    ):
        raise ValueError("Checkout differs from the pipeline revision")
    if not all(
        env.get(key)
        for key in ("CI_PIPELINE_ID", "CIRCLE_WORKFLOW_ID", "CI_REPOSITORY")
    ):
        raise ValueError("Missing validation identity")
    return {
        "version": VERSION,
        "policy": POLICY,
        "pipeline": env["CI_PIPELINE_ID"],
        "workflow": env["CIRCLE_WORKFLOW_ID"],
        "repository": env["CI_REPOSITORY"],
        "scope": env.get("CI_VALIDATION_SCOPE", "full"),
        "event": env["CI_EVENT"],
        "pr": env.get("CI_PR_NUMBER", ""),
        "base": env.get("CI_BASE_SHA", ""),
        "pr_head": env.get("CI_HEAD_SHA", ""),
        "head": checkout,
        "tree": git("rev-parse", "HEAD^{tree}"),
    }


def full_assignment(root):
    # This inventory must work even if the preview failed. It also catches
    # new logical bundles that weren't added to the aggregate schemes.
    names = [
        name
        for project in read_projects(root)
        for name in declarations(project)
        if name.endswith("Tests")
    ]
    inventory, shards = execution_partition(
        load_plan(root / ".circleci/snapshot-shards.json"), root
    )
    units = sorted(n for n in names if not n.endswith("SnapshotTests"))
    snapshots = sorted({s.split("/")[0] for s in inventory})
    if (
        not units
        or len(names) != len(set(names))
        or any(not NAME.fullmatch(n) for n in names)
        or set(units + snapshots) != set(names)
    ):
        raise ValueError("Incomplete or inconsistent native inventory")
    return {"units": units, "snapshots": snapshots, "shards": shards}


def names_in(report, key):
    names = report[key]
    if (
        not isinstance(names, list)
        or not all(isinstance(n, str) for n in names)
        or names != sorted(set(names))
    ):
        raise ValueError(f"Invalid {key} in preview")
    return set(names)


def candidate(report, event, full):
    comparison = report["comparison"]
    if (
        report["format_version"] != 2
        or comparison["includes_local_changes"] is not False
        or comparison["base_commit"] != event["base"]
        or comparison["head_commit"] != event["head"]
        or comparison["merge_base"] != event["merge_base"]
        or report["mode"] not in ("affected", "full")
        or bool(report["fallback_reason"]) != (report["mode"] == "full")
        or type(report["tests_only"]) is not bool
    ):
        raise ValueError("Mismatched preview version, comparison or mode")
    units = names_in(report, "unit_bundles")
    snapshots = names_in(report, "snapshot_bundles")
    selected = names_in(report, "selected")
    skipped = names_in(report, "skipped")
    hosts = names_in(report, "host_tests")
    models = names_in(report, "tla_specs")
    checks = report["independent_checks"]
    if (
        units != set(full["units"])
        or any(not NAME.fullmatch(name) for name in hosts)
        or any(not TLA_SPEC_NAME.fullmatch(name) for name in models)
        or not isinstance(checks, list)
        or not all(isinstance(name, str) and name for name in checks)
        or snapshots != set(full["snapshots"])
        or units & snapshots
        or not selected
        or selected & skipped
        or selected | skipped != units | snapshots
        or (report["mode"] == "full" and skipped)
        or (report["mode"] == "affected" and report["unowned_paths"])
        or not report["changed_paths"]
    ):
        raise ValueError("Invalid preview partition")
    for field, expected in (("reasons", selected | hosts), ("tla_reasons", models)):
        if set(report[field]) != expected or any(
            not isinstance(reasons, list)
            or not reasons
            or not all(isinstance(path, str) and path for path in reasons)
            for reasons in report[field].values()
        ):
            raise ValueError(f"Incomplete preview {field}")
    shards = [
        [suite for suite in shard if suite.partition("/")[0] in selected]
        for shard in full["shards"]
    ]
    return {
        "units": sorted(selected & units),
        "snapshots": sorted(selected & snapshots),
        "shards": shards,
    }


def preview(event, full):
    if (
        event["scope"] != "candidate"
        or event["event"] != "pull_request"
        or event["head"] != event["pr_head"]
        or not event["pr"].isdecimal()
        or int(event["pr"]) <= 0
        or not SHA.fullmatch(event["base"])
    ):
        return None, None, "Full validation requested by setup"
    try:
        event["merge_base"] = git("merge-base", event["base"], event["head"])
        output = subprocess.check_output(
            [
                "./test",
                "--dry-run",
                "--json",
                "--base",
                event["base"],
                "--head",
                event["head"],
            ],
            cwd=ROOT,
            timeout=180,
        )
        report = json.loads(output)
        return report, candidate(report, event, full), report["fallback_reason"]
    except (
        ValueError,
        OSError,
        subprocess.SubprocessError,
        KeyError,
        TypeError,
        AttributeError,
    ) as error:
        print(
            f"Comparison unavailable ({type(error).__name__}). Running full validation.",
            file=sys.stderr,
        )
        return None, None, "Invalid or unavailable Mac comparison"


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def prepare(env):
    event = identity(env)
    full = full_assignment(ROOT)
    report, proposed, fallback = preview(event, full)
    # A new root can bypass this builder on *future* PRs. Validate the
    # graph when introducing or changing policy, even on forced full runs.
    if fallback:
        validate_shortcuts(ROOT)
    selection = {
        "event": event,
        "builder": env["CIRCLE_WORKFLOW_JOB_ID"],
        "url": env["CIRCLE_BUILD_URL"],
        "report": report,
        "candidate": proposed,
        "fallback": fallback,
        "requested": "full",
        "assignment": full,
    }
    save(BUILD / "selection.json", selection)
    print("Requested full native validation.")
    if proposed:
        print("Candidate units:", ", ".join(proposed["units"]) or "none")
        print("Candidate snapshot bundles:", ", ".join(proposed["snapshots"]) or "none")
        print(
            "Candidate suites per worker:", [len(shard) for shard in proposed["shards"]]
        )
    if fallback:
        print("Full coverage reason:", json.dumps(fallback))
    if report:
        for name in report["selected"]:
            print(name, json.dumps(report["reasons"][name]))
        print(
            "Local host and independent checks (GitHub runs its full jobs):",
            json.dumps(report["host_tests"] + report["independent_checks"]),
        )
        print("Models in the preview:", json.dumps(report["tla_specs"]))


def validate_event(selection, env):
    expected = identity(env)
    actual = selection["event"]
    if (
        any(actual.get(key) != value for key, value in expected.items())
        or not selection["builder"]
    ):
        raise ValueError("Stale builder selection")
    if selection["requested"] != "full" or selection["assignment"] != full_assignment(
        ROOT
    ):
        raise ValueError("Invalid native assignment")
    if selection["report"] is not None:
        if (
            candidate(selection["report"], actual, selection["assignment"])
            != selection["candidate"]
        ):
            raise ValueError("Builder proposal does not match its preview")
    elif selection["candidate"] is not None or not selection["fallback"]:
        raise ValueError("Unexplained missing preview")


def bind(env):
    path = BUILD / "selection.json"
    selection = json.loads(path.read_text())
    validate_event(selection, env)
    if selection["builder"] != env["CIRCLE_WORKFLOW_JOB_ID"]:
        raise ValueError("Builder identity changed")
    manifest = test_artifacts.load_and_validate(BUILD)
    if set(manifest["schemes"]) != {
        "Stuff-iOS-FullTests",
        "StuffSnapshotTests",
    } or not manifest.get("groupedSuiteOwners"):
        raise ValueError("Expected both full suites and grouped ownership")
    selection["manifest"] = digest(BUILD / "manifest.json")
    save(path, selection)


def coverage(xml, expected, proposed, snapshots):
    executed, skipped, failed = set(), set(), {}
    identifiers = Counter()
    cases = ET.parse(xml).iter("testcase") if xml is not None else ()
    for case in cases:
        suite = case.attrib["file"]
        key = suite if snapshots else suite.partition("/")[0]
        identifier = (suite, case.attrib["id"])
        identifiers[identifier] += 1
        if case.find("skipped") is not None:
            skipped.add(key)
        else:
            executed.add(key)
        if case.find("failure") is not None or case.find("error") is not None:
            failed[identifier[1]] = key
    return {
        "assigned": sorted(expected),
        "candidate": sorted(proposed) if proposed is not None else None,
        "actual": sorted(executed),
        "cases": sum(identifiers.values()),
        "omitted": sorted(expected - proposed) if proposed is not None else None,
        "missing": sorted(expected - executed),
        "unexpected": sorted((executed | skipped) - expected),
        "skipped_only": sorted(skipped - executed),
        "duplicate": sorted(case for (_, case), n in identifiers.items() if n > 1),
        "failed": sorted(failed),
        "omitted_failures": sorted(
            case
            for case, key in failed.items()
            if proposed is not None and key not in proposed
        ),
    }


def compare(env, worker, xml):
    path = BUILD / "selection.json"
    selection = json.loads(path.read_text())
    validate_event(selection, env)
    if selection["manifest"] != digest(BUILD / "manifest.json"):
        raise ValueError("Selection belongs to a different build")
    snapshots = worker == "snapshots"
    index = int(env["CIRCLE_NODE_INDEX"]) if snapshots else 0

    def assigned(data):
        if not snapshots:
            return set(data["units"])
        if len(data["shards"]) != int(env["CIRCLE_NODE_TOTAL"]) or not 0 <= index < len(
            data["shards"]
        ):
            raise ValueError("Invalid snapshot worker index")
        return set(data["shards"][index])

    expected = assigned(selection["assignment"])
    proposed = assigned(selection["candidate"]) if selection["candidate"] else None
    if xml is None and expected:
        raise ValueError("Missing results for nonempty assignment")
    result = coverage(xml, expected, proposed, snapshots)
    result.update(
        selection=digest(path),
        event=selection["event"],
        builder=selection["builder"],
        worker=worker,
        index=index,
        job=env["CIRCLE_WORKFLOW_JOB_ID"],
        url=env["CIRCLE_BUILD_URL"],
    )
    save(Path(env["TEST_WORKDIR"]) / "comparison.json", result)
    print(
        "Native coverage:",
        json.dumps(
            {
                k: len(v) if v is not None else None
                for k, v in result.items()
                if k in ("assigned", "candidate", "actual", "omitted")
            }
        ),
    )
    for key in (
        "missing",
        "unexpected",
        "skipped_only",
        "duplicate",
        "failed",
        "omitted_failures",
    ):
        if result[key]:
            print(key, json.dumps(result[key]))
    if any(
        result[key]
        for key in ("missing", "unexpected", "skipped_only", "duplicate", "failed")
    ):
        raise ValueError(f"Native coverage failed. See {result['url']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(required=True, dest="command")
    commands.add_parser("prepare")
    commands.add_parser("bind")
    commands.add_parser("empty-snapshots")
    for name in ("units", "snapshots"):
        commands.add_parser(name).add_argument("junit", type=Path)
    args = parser.parse_args()
    if args.command == "prepare":
        prepare(os.environ)
    elif args.command == "bind":
        bind(os.environ)
    elif args.command == "empty-snapshots":
        compare(os.environ, "snapshots", None)
    else:
        compare(os.environ, args.command, args.junit)


if __name__ == "__main__":
    main()
