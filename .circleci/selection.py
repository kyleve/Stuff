"""Plan a native build on the Mac and run each worker's verified assignment."""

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

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from Tools.Testing.Sources import test_artifacts
from Tools.TLA.Manifest.Sources.tla_selection import TLA_SPEC_NAME
from Tools.Testing.Sources.grouped_tests import GroupedTestSuites
from Tools.repository import repository_root
from Tools.Testing.Sources.snapshot_shards import execution_partition, load_plan
from Tools.Testing.NativeGraph.Sources.native_graph import declarations, read_projects
from Tools.CI.Sources.ci_circleci_policy import (
    pull_request_fields,
    record,
    setup_result,
)
from Tools.CI.Sources.ci_suites import native_omissions
from Tools.CI.Sources.ci_controls import RUNTIME

ROOT = repository_root(__file__)
BUILD = ROOT / "ci-test-build"
VERSION = 3
# Set to "compare" to record affected suites while running the full inventory.
POLICY = "production"
UNITS = "Stuff-iOS-FullTests"
SNAPSHOTS = "StuffSnapshotTests"
NAME = re.compile(r"[A-Za-z_][A-Za-z_0-9]*")
SHA = re.compile(r"[0-9a-f]{40}")


def git(*args):
    return subprocess.check_output(
        ["git", *args], cwd=ROOT, text=True, timeout=60, stderr=subprocess.PIPE
    ).strip()


def identity(env):
    if env.get("CIRCLECI") != "true" or env.get("GITHUB_ACTIONS") == "true":
        raise ValueError("Hosted iOS coverage requires CircleCI")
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
    setup = setup_result(env)
    pr = pull_request_fields(env)
    if env["CI_VALIDATION_SCOPE"] not in {"full", "candidate"}:
        raise ValueError("Unexpected native build scope")
    return {
        "version": VERSION,
        "provider": "circleci",
        "xcode": (ROOT / ".xcode-version").read_text().strip(),
        "runtime": RUNTIME,
        "setup": setup,
        "policy": POLICY,
        "pipeline": env["CI_PIPELINE_ID"],
        "workflow": env["CIRCLE_WORKFLOW_ID"],
        "repository": env["CI_REPOSITORY"],
        "scope": env["CI_VALIDATION_SCOPE"],
        "event": env["CI_EVENT"],
        "pr": pr["CI_PR_NUMBER"],
        "base": pr["CI_BASE_SHA"],
        "pr_head": pr["CI_HEAD_SHA"],
        "head": checkout,
        "tree": git("rev-parse", "HEAD^{tree}"),
    }


def validate_mac(event, env, *, simulator=True):
    # The Linux verifier reconstructs the pins from the same checkout.
    # Only Mac jobs can attest to the installed Xcode and selected runtime.
    if env.get("CI_VALIDATED_XCODE") != event["xcode"] or (
        simulator and env.get("CI_VALIDATED_RUNTIME") != event["runtime"]
    ):
        raise ValueError("Missing or mismatched CircleCI Xcode or simulator runtime")


def preflight(env):
    path = BUILD.parent / "ci-build-decision.json"
    record(path, env, "preflight", "full", "unavailable_evidence")
    event = identity(env)
    reason = {
        "violation": "invalid_policy",
        "checked": "pending_preview",
        "control": "intentional_full",
        "unavailable": "unavailable_evidence",
    }[event["setup"]["result"]]
    record(path, env, "preflight", event["scope"], reason)
    return event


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
        type(report["format_version"]) is not int
        or report["format_version"] != 2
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


def eligible(event):
    return (
        event["scope"] == "candidate"
        and event["event"] == "pull_request"
        and event["head"] == event["pr_head"]
        and re.fullmatch("[1-9][0-9]*", event["pr"])
        and SHA.fullmatch(event["base"])
    )


def preview_violation(report):
    explanation = report["explanation"]
    if (
        type(explanation["version"]) is not int
        or explanation["version"] != 1
        or type(explanation["violation"]) is not bool
    ):
        raise ValueError("Invalid ownership comparison")
    if explanation["violation"]:
        return True
    # A successful preview can still drop a consumer while keeping selected
    # and skipped bundles disjoint. Check its actual assignments before use.
    if report["mode"] in ("affected", "empty"):
        return bool(native_omissions(report))
    return False


def comparison_report(arguments, *, audit=False):
    try:
        output = subprocess.check_output(["./test", *arguments], cwd=ROOT, timeout=180)
    except subprocess.CalledProcessError as error:
        # A blocking comparison can still return a complete JSON finding.
        if error.returncode == 1 and error.output:
            data = json.loads(error.output, object_pairs_hook=unique_fields)
            finding = data if audit else data["explanation"]
            if finding["violation"] is True:
                return data
        raise
    return json.loads(output, object_pairs_hook=unique_fields)


def audit_ownership():
    data = comparison_report(["--audit-ownership", "--json"], audit=True)
    if (
        type(data["format_version"]) is not int
        or data["format_version"] != 1
        or type(data["violation"]) is not bool
    ):
        raise ValueError("Invalid ownership audit")
    try:
        save(BUILD / "ownership-audit.json", data)
    except OSError:
        print("Could not save ownership audit diagnostics.", file=sys.stderr)
    if data["violation"]:
        print("Ownership audit findings:", json.dumps(data["errors"]), file=sys.stderr)
    return data["violation"]


def preview(event, full):
    if not eligible(event):
        return None, None, "Full validation requested by setup"
    try:
        event["merge_base"] = git("merge-base", "--all", event["base"], event["head"])
        if not SHA.fullmatch(event["merge_base"]):
            raise ValueError("Ambiguous merge base")
        report = comparison_report(
            ["--dry-run", "--json", "--base", event["base"], "--head", event["head"]]
        )
        if preview_violation(report):
            # Even a proposal missing its entire assignment must not lose
            # the finding in candidate()'s ordinary "unavailable" fallback.
            return report, None, "Native ownership violation"
        return report, candidate(report, event, full), report["fallback_reason"]
    except (
        ValueError,
        OSError,
        subprocess.SubprocessError,
        KeyError,
        TypeError,
        AttributeError,
    ) as error:
        event.pop("merge_base", None)
        print(
            f"Comparison unavailable ({type(error).__name__}). Running full validation.",
            file=sys.stderr,
        )
        return None, None, "Invalid or unavailable Mac comparison"


def unique_fields(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate field in native selection or worker report")
    return result


def read_record(path):
    return json.loads(path.read_text(), object_pairs_hook=unique_fields)


def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2) + "\n")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def requested_scope(event, report, proposed, full):
    if (
        proposed
        and eligible(event)
        and report["mode"] == "affected"
        and report.get("explanation", {}).get("baseline")
        not in ("full", "nightly", "review")
        and POLICY == "production"
        and (proposed["units"] or proposed["snapshots"])
    ):
        return "affected", proposed
    return "full", full


def required_schemes(assignment, env):
    schemes = []
    if assignment["units"]:
        schemes.append(UNITS)
    if (
        assignment["snapshots"]
        or subprocess.check_output(
            ["bash", ".circleci/validate_snapshot_inventory.sh", "--needed"],
            cwd=ROOT,
            env=env,
            text=True,
            timeout=60,
        ).strip()
        != "no"
    ):
        schemes.append(SNAPSHOTS)
    return schemes


def prepare(env):
    event = preflight(env)
    path = BUILD.parent / "ci-build-decision.json"
    record(path, env, "inventory", "full", "unavailable_evidence")
    validate_mac(event, env)
    full = full_assignment(ROOT)
    report, proposed, fallback = preview(event, full)
    requested, assignment = requested_scope(event, report, proposed, full)
    # A new shortcut can bypass this builder on future PRs. Full runs,
    # including manual and nightly controls, always check the entire graph.
    violation = event["setup"]["result"] == "violation" or (
        report is not None and preview_violation(report)
    )
    reason = "unavailable_evidence"
    examples = ()
    if report is not None:
        reason = report["explanation"].get("reason", requested)
        examples = report.get("unowned_paths") or report.get("changed_paths", ())
    elif event["setup"]["result"] == "control":
        reason = "intentional_full"
    elif event["scope"] == "full" and event["setup"]["result"] == "checked":
        reason = "setup_full"
    record(
        path,
        env,
        "builder",
        requested,
        "invalid_policy" if violation else reason,
        examples,
    )
    audit = None
    if requested == "full":
        try:
            audit = audit_ownership()
        except (OSError, KeyError, TypeError, ValueError, subprocess.SubprocessError):
            record(path, env, "audit", requested, "unavailable_evidence", examples)
            raise
    if audit:
        record(path, env, "audit", requested, "invalid_policy", examples)
    selection = {
        "event": event,
        "audit_violation": audit,
        "violation": violation or audit is True,
        "builder": env["CIRCLE_WORKFLOW_JOB_ID"],
        "url": env["CIRCLE_BUILD_URL"],
        "report": report,
        "candidate": proposed,
        "fallback": fallback,
        "requested": requested,
        "full": full,
        "assignment": assignment,
        "schemes": required_schemes(assignment, env),
    }
    save(BUILD / "selection.json", selection)
    print(f"Requested {requested} native validation.", selection["schemes"])
    if proposed:
        print("Candidate units:", ", ".join(proposed["units"]) or "none")
        print("Candidate snapshot bundles:", ", ".join(proposed["snapshots"]) or "none")
        print(
            "Candidate suites per worker:", [len(shard) for shard in proposed["shards"]]
        )
    if fallback:
        print("Full coverage reason:", json.dumps(fallback))
    if report and violation:
        explanation = report["explanation"]
        print(
            "Ownership findings:",
            json.dumps(
                explanation.get("errors", [])
                if explanation["violation"]
                else native_omissions(report)
            ),
            file=sys.stderr,
        )
    elif report:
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
    report = selection["report"]
    if report is not None:
        if not eligible(expected):
            raise ValueError(
                "Stale builder selection. This event cannot use a preview."
            )
        expected["merge_base"] = git(
            "merge-base", "--all", expected["base"], expected["head"]
        )
    if (
        actual != expected
        or type(actual["version"]) is not int
        or not selection["builder"]
    ):
        raise ValueError("Stale builder selection")
    full = full_assignment(ROOT)
    proposed = selection["candidate"]
    violation = actual["setup"]["result"] == "violation"
    if report is not None:
        if preview_violation(report):
            violation = True
            if (
                proposed is not None
                or selection["fallback"] != "Native ownership violation"
            ):
                raise ValueError("Invalid policy violation fallback")
        elif (
            not SHA.fullmatch(actual["merge_base"])
            or selection["fallback"] != report["fallback_reason"]
            or candidate(report, actual, full) != proposed
        ):
            raise ValueError("Builder proposal does not match its preview")
    elif proposed is not None or not selection["fallback"]:
        raise ValueError("Unexplained missing preview")
    requested, assignment = requested_scope(actual, report, proposed, full)
    audit = selection["audit_violation"]
    if (
        (requested == "full" and type(audit) is not bool)
        or (requested != "full" and audit is not None)
        or selection["violation"] is not (violation or audit is True)
        or (selection["violation"] and requested != "full")
    ):
        raise ValueError("Inconsistent native ownership result")
    if (
        selection["full"] != full
        or selection["requested"] != requested
        or selection["assignment"] != assignment
        or selection["schemes"] != required_schemes(assignment, env)
    ):
        raise ValueError("Invalid native assignment")


def builder_selection(env):
    selection = read_record(BUILD / "selection.json")
    validate_event(selection, env)
    validate_mac(selection["event"], env)
    if selection["builder"] != env["CIRCLE_WORKFLOW_JOB_ID"]:
        raise ValueError("Builder identity changed")
    return selection


def build(env):
    schemes = builder_selection(env)["schemes"]
    scope = {
        (UNITS, SNAPSHOTS): "--everything",
        (UNITS,): "--all",
        (SNAPSHOTS,): "--snapshots",
    }[tuple(schemes)]
    subprocess.run(
        [
            "./test",
            scope,
            "--build-artifacts",
            str(BUILD),
            "--no-generate",
            "--skip-architecture",
            "--skip-host-tests",
        ],
        cwd=ROOT,
        check=True,
    )


def validate_manifest(selection, *, mac):
    # The Linux verifier shares the build digest, not the Mac's absolute
    # paths, architecture or Xcode installation.
    path = BUILD / "manifest.json"
    manifest = test_artifacts.load_and_validate(BUILD) if mac else read_record(path)
    if (
        type(manifest["formatVersion"]) is not int
        or manifest["formatVersion"] != test_artifacts.FORMAT_VERSION
        or manifest["commit"] != selection["event"]["head"]
        or set(manifest["schemes"]) != set(selection["schemes"])
    ):
        raise ValueError("Wrong artifact revision or schemes")
    if UNITS in selection["schemes"]:
        groups = GroupedTestSuites.from_manifest_or_repository(
            ROOT, path, require_manifest=True
        )
        if not groups.bundles.issubset(selection["full"]["units"]):
            raise ValueError("Unknown grouped bundle in build")


def bind(env):
    selection = builder_selection(env)
    validate_manifest(selection, mac=True)
    selection["manifest"] = digest(BUILD / "manifest.json")
    save(BUILD / "selection.json", selection)


def load_selection(env, *, mac=True):
    selection = read_record(BUILD / "selection.json")
    validate_event(selection, env)
    if selection["manifest"] != digest(BUILD / "manifest.json"):
        raise ValueError("Selection belongs to a different build")
    validate_manifest(selection, mac=mac)
    return selection


def assigned(data, worker, env):
    if worker == "units":
        return data["units"]
    index = int(env["CIRCLE_NODE_INDEX"])
    if len(data["shards"]) != int(env["CIRCLE_NODE_TOTAL"]) or not 0 <= index < len(
        data["shards"]
    ):
        raise ValueError("Invalid snapshot worker index")
    return data["shards"][index]


def worker_command(env, worker, *, run):
    selection = load_selection(env, mac=not run)
    validate_mac(selection["event"], env, simulator=run)
    names = assigned(selection["assignment"], worker, env)
    path = Path(env["TEST_WORKDIR"]) / "assignment.txt"
    content = "".join(name + "\n" for name in names)
    if not run:
        path.write_text(content)
        print(f"Assigned {len(names)} {worker}: {json.dumps(names)}")
        if not names:
            compare(env, worker, None)
        return
    # Never give ./test an empty filter. Its default is a separate selection.
    if not names or path.read_text() != content:
        raise ValueError("Missing or changed worker assignment")
    args = ["./test"]
    if worker == "snapshots":
        args.extend(["--snapshots", "--only-file", str(path), "--review", "--timings"])
    else:
        args.extend(names if selection["requested"] == "affected" else ["--all"])
    args.extend(
        [
            "--shared",
            "--os",
            RUNTIME,
            "--test-artifacts",
            str(BUILD),
            "--skip-architecture",
        ]
    )
    subprocess.run(args, cwd=ROOT, check=True)


def coverage(xml, expected, proposed, snapshots, *, full=None):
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
        "omitted": sorted((full if full is not None else expected) - proposed)
        if proposed is not None
        else None,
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
    selection = load_selection(env, mac=False)
    validate_mac(selection["event"], env, simulator=xml is not None)
    snapshots = worker == "snapshots"
    index = int(env["CIRCLE_NODE_INDEX"]) if snapshots else 0
    expected = set(assigned(selection["assignment"], worker, env))
    proposed = (
        set(assigned(selection["candidate"], worker, env))
        if selection["candidate"]
        else None
    )
    full = set(assigned(selection["full"], worker, env))
    if xml is None and expected:
        raise ValueError("Missing results for nonempty assignment")
    result = coverage(xml, expected, proposed, snapshots, full=full)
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
    save(BUILD.parent / "ci-results" / "results" / f"{worker}-{index}.json", result)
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
    commands.add_parser("preflight")
    commands.add_parser("prepare")
    commands.add_parser("bind")
    commands.add_parser("build")
    commands.add_parser("needs-snapshots")
    for action in ("assign", "run"):
        commands.add_parser(action).add_argument(
            "worker", choices=("units", "snapshots")
        )
    for name in ("units", "snapshots"):
        commands.add_parser(name).add_argument("junit", type=Path)
    args = parser.parse_args()
    if args.command == "preflight":
        preflight(os.environ)
    elif args.command == "prepare":
        prepare(os.environ)
    elif args.command == "bind":
        bind(os.environ)
    elif args.command == "build":
        build(os.environ)
    elif args.command == "needs-snapshots":
        print("yes" if SNAPSHOTS in builder_selection(os.environ)["schemes"] else "no")
    elif args.command in ("assign", "run"):
        worker_command(os.environ, args.worker, run=args.command == "run")
    else:
        compare(os.environ, args.command, args.junit)


if __name__ == "__main__":
    main()
