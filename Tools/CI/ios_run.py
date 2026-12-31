"""Build or execute the requested iOS products on this validation Mac."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

from Tools import process_group
from Tools.Apple import artifacts, ios_products, xcode
from Tools.CI import ios_coverage, ios_request, ios_scope, ios_timings
from Tools.CI.ios_coverage import read
from Tools.CI.ios_scope import names


def save(path, value):
    with path.open("xb") as stream:
        stream.write(ios_request.canonical(value))


def phases(work):
    try:
        return [
            json.loads(line)
            for line in (work / "phases.jsonl").read_text().splitlines()
        ]
    except (OSError, ValueError):
        return []


def invoke(work, *args):
    """Use the same runner and cancellation protocol for all placements."""
    work.mkdir(parents=True)
    print("==> ./test", *args, flush=True)
    process_group.run(
        ["./test", *args],
        check=True,
        supervisor=True,
        env=dict(
            os.environ,
            TEST_WORKDIR=str(work),
            TEST_CONFIRM_SHUTDOWN="1",
            TEST_PHASE_TIMINGS=str(work / "phases.jsonl"),
        ),
    )
    if not (work / xcode.WRITERS_STOPPED).exists():
        raise ValueError(f"Test runner did not confirm shutdown in {work}")


def generate(session, scope, *, focused):
    npm = 0
    if scope.install_npm:
        # An install hook in a sibling workspace could copy an undeclared
        # input into node_modules before the fixture generator isolates it.
        npm = session.logged(
            ["mise", "exec", "--", "npm", "ci", "--ignore-scripts"],
            session.work / "npm.log",
            "npm",
        )
    selection = (
        tuple(sorted(scope.apps | scope.units | scope.images)) if focused else ()
    )
    return npm, session.generate(ios_selection=selection)


def product_bytes(directory):
    # Keep valid products available even when history must ignore this sample.
    try:
        result = subprocess.check_output(
            ["du", "-sk", directory / artifacts.PRODUCTS], timeout=30
        )
        return int(result.split()[0]) * 1024
    except (OSError, subprocess.SubprocessError, ValueError, IndexError) as error:
        print(f"Product size unavailable ({type(error).__name__})")
        return None


def build(directory, work, request, scope, layout):
    """Generate once with scoped inputs. Always check both Swift invariants."""
    directory.mkdir(parents=True)
    save(directory / "request.json", request)
    focused = request["work"]["mode"] == "focused"
    session = xcode.Session(work)
    started = time.monotonic()
    npm, generation = generate(session, scope, focused=focused)
    ios_products.check_actions(ios_request.ROOT, scope.schemes, scope.apps)
    checks = ios_request.check_swift(ios_request.ROOT)
    compiled = time.monotonic()
    if scope.schemes:
        # The scheme contains all physical modules, even when execution
        # later filters a shared module by its logical owners.
        targets = sorted(names(scope.unit_products)) + sorted(names(scope.images))
        invoke(
            work / "build",
            *(targets if focused else ["--everything"]),
            "--build-artifacts",
            directory,
            "--no-generate",
            "--skip-host-tests",
        )
    else:
        ios_products.build_apps(directory, session)
    duration = time.monotonic() - compiled
    products = ios_products.inspect(
        ios_request.ROOT,
        directory,
        required=scope.products,
        schemes=scope.schemes,
        commit=request["merge"],
    )
    size = product_bytes(directory)
    record = {
        "request": ios_request.digest(request),
        "job": os.environ["CIRCLE_WORKFLOW_JOB_ID"],
        "workflow": os.environ["CIRCLE_WORKFLOW_ID"],
        "layout": layout,
        "commit": request["merge"],
        "products": products,
        "toolchain": ios_timings.toolchain(
            artifacts.read_manifest(directory)
            if scope.schemes
            else artifacts.environment_metadata()
        ),
        "fingerprint": ios_products.fingerprint(directory)
        if layout != "serial"
        else None,
        "manifest": ios_coverage.manifest_id(directory) if scope.schemes else None,
        "swiftChecks": checks,
        "metrics": {
            "wall": time.monotonic() - started,
            "npm": npm,
            "generate": generation,
            "build": duration,
            "bytes": size,
        },
    }
    save(directory / "build.json", record)


def enumerate_cases(work, scope, common):
    compiled = {}
    timings = []
    for scheme in scope.schemes:
        flag = "--snapshots" if scheme == artifacts.SNAPSHOTS else "--all"
        folder = work / ("list-" + scheme)
        output = folder / "cases.json"
        invoke(folder, flag, *common, "--enumerate-cases", output)
        compiled[scheme] = read(output)
        timings.extend(phases(folder))
    return compiled, timings


def run_tests(directory, work, scheme, flags, common, output):
    try:
        invoke(work, *flags, *common)
    finally:
        # Keep a real test failure visible in CircleCI's Tests tab too.
        if (work / xcode.WRITERS_STOPPED).exists():
            output.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(
                [
                    sys.executable,
                    "-B",
                    ".circleci/xcresult_to_junit.py",
                    work,
                    output,
                    "--require-scheme",
                    scheme,
                    "--test-artifact-manifest",
                    directory / "manifest.json",
                ],
                check=True,
            )
    return read(work / (scheme + "-invocation.json"))


def execute(directory, work, scope, record, worker, assigned, *, full, shared):
    started = time.monotonic()
    common = ["--test-artifacts", directory, "--os", "27.2"]
    if shared:
        common.append("--shared")
    units = worker == "units"
    results = directory / "results"
    results.mkdir(exist_ok=True)
    evidence = results / (worker + ".xml")
    listing = {}
    enumeration = []
    if units:
        # List every requested scheme even when there are no unit tests to run.
        listing, enumeration = enumerate_cases(work, scope, common)
        scheme = scope.unit_scheme
        flags = ["--all"] if full else sorted(assigned)
    else:
        scheme = artifacts.SNAPSHOTS
        assignment = work / "assignment.txt"
        assignment.write_text("".join(s + "\n" for s in sorted(assigned)))
        flags = [
            "--snapshots",
            "--only-file",
            assignment,
            "--record",
            "never",
            "--review",
            "--timings",
        ]
        if assigned:
            subprocess.run(
                ["./snapshot-shards", "hydrate", "--assignment", assignment], check=True
            )
    prepared = time.monotonic()
    invocation = None
    timings = []
    if assigned:
        role = "ios" if units else "snapshots"
        output = ios_request.ROOT / f"test-results-{role}/results.xml"
        folder = work / worker
        invocation = run_tests(directory, folder, scheme, flags, common, output)
        shutil.copyfile(output, evidence)
        timings = phases(folder)
    else:
        evidence.write_text("<testsuites/>")
    receipt = {
        "job": os.environ["CIRCLE_WORKFLOW_JOB_ID"],
        "worker": worker,
        "build": ios_request.digest(record),
        "xml": hashlib.sha256(evidence.read_bytes()).hexdigest(),
        "invocation": invocation,
        "compiled": listing,
        "metrics": {
            "wall": time.monotonic() - started,
            "prepare": prepared - started,
            "enumeration": enumeration,
            "phases": timings,
        },
    }
    save(results / (worker + ".json"), receipt)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["build", "units", "snapshots"])
    parser.add_argument("--request", type=Path)
    parser.add_argument("--shared", action="store_true")
    args = parser.parse_args()
    directory = ios_request.ROOT / ".build/ci-test-build"
    work = Path(os.environ["TEST_WORKDIR"]).resolve()
    work.mkdir(parents=True, exist_ok=True)
    layout = os.environ["IOS_LAYOUT"]
    builder = args.command == "build"
    if bool(args.request) != builder:
        raise ValueError("Only the builder accepts the original request")
    request = read(args.request if builder else directory / "request.json")
    if (
        ios_request.digest(request) != os.environ["IOS_REQUEST_DIGEST"]
        or ios_request.git(ios_request.ROOT, "rev-parse", "HEAD").strip()
        != request["merge"]
    ):
        raise ValueError("Unexpected iOS request or checkout")
    scope = ios_scope.resolve(
        ios_scope.inventory(ios_request.ROOT), request["work"], layout
    )
    assignments = scope.assignments(ios_request.ROOT, layout)
    if args.command == "snapshots":
        # The source partition includes the intake worker, even when empty.
        expected = len(assignments.keys() - {"units"})
        if int(os.environ["CIRCLE_NODE_TOTAL"]) != expected:
            raise ValueError(f"Expected {expected} snapshot workers for {layout}")
    if not scope.products or (not builder and layout == "serial"):
        raise ValueError("This job has no requested work")
    if builder:
        build(directory, work, request, scope, layout)
        if layout == "serial":
            (directory / "results").mkdir()
        else:
            # Avoid starting the test Macs for a merge already known to be stale.
            # The verifier checks again after all jobs finish.
            ios_request.recheck_refs(ios_request.ROOT, request)
        workers = list(assignments) if layout == "serial" else []
        builder_id = os.environ["CIRCLE_WORKFLOW_JOB_ID"]
    else:
        artifacts.load_and_validate(directory)
        builder_id = read(directory / "build.json")["job"]
        workers = [
            "units"
            if args.command == "units"
            else "snapshots-" + os.environ["CIRCLE_NODE_INDEX"]
        ]
    record, _, _ = ios_coverage.verify_build(
        directory, request, scope, os.environ["CIRCLE_WORKFLOW_ID"], builder_id, layout
    )
    if not builder and ios_products.fingerprint(directory) != record["fingerprint"]:
        raise ValueError("Restored products differ from the build")
    for worker in workers:
        execute(
            directory,
            work,
            scope,
            record,
            worker,
            assignments[worker],
            full=request["work"]["mode"] == "full",
            shared=args.shared,
        )


if __name__ == "__main__":
    main()
