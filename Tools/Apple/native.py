"""Resolve iOS test schemes, including the grouped products shared by CI."""

from __future__ import annotations

from pathlib import Path
import re
import subprocess
import sys

from Tools.Apple import artifacts, xcode
from Tools.Apple.artifacts import FULL, SNAPSHOTS, UNIT
from Tools.Apple.xcode import Scheme, TestOutput
from Tools.Testing import snapshot_reports
from Tools.Testing.grouped_tests import GROUPED_BUNDLE, GroupedTestSuites
from Tools.Testing.test_runner import failure_report

MR_SNAPSHOTS = "MrReviewSnapshotTests"
MR_BUNDLES = {
    "MrReviewCoreTests",
    "MrReviewUITests",
    "MrReviewTests",
    "MrReviewUISnapshotTests",
}


def full_schemes(*, units: bool, images: bool) -> tuple[Scheme, ...]:
    result = []
    if units:
        result.append(Scheme(FULL))
    if images:
        result.append(Scheme(SNAPSHOTS))
    return tuple(result)


def focused_schemes(identifiers: list[str], *, artifact: bool) -> tuple[Scheme, ...]:
    if not identifiers:
        return ()
    if any(
        not item.strip() or item.startswith(("/", "-")) or "\n" in item
        for item in identifiers
    ):
        raise ValueError("expected a bundle or iOS test identifier")
    images = set(xcode.snapshots())
    bundles = {item.partition("/")[0] for item in identifiers}
    # Xcode builds an entire scheme before filtering tests. Only local
    # Mr Review requests can use the smaller, product-specific schemes.
    mr_review = not artifact and bundles <= MR_BUNDLES
    units = "MrReview-iOS-Tests" if mr_review else UNIT
    if GROUPED_BUNDLE in bundles:
        units = FULL
    selected = {}
    whole = set(identifiers)
    for identifier in dict.fromkeys(identifiers):
        bundle, separator, _ = identifier.partition("/")
        if separator and bundle in whole:
            continue
        name = units
        if bundle in images:
            name = MR_SNAPSHOTS if mr_review else SNAPSHOTS
        selected.setdefault(name, []).append(identifier)
    return tuple(Scheme(name, tuple(ids)) for name, ids in selected.items())


def local_scheme(request: Scheme) -> Scheme:
    if request.name != FULL or all(
        item.partition("/")[0] == GROUPED_BUNDLE for item in request.identifiers
    ):
        return request
    suites = GroupedTestSuites.from_repository(xcode.ROOT)
    return Scheme(FULL, tuple(suites.filters(request.identifiers)))


def snapshot_rows(outputs: list[TestOutput], path: Path, marker: str) -> list[dict]:
    pattern = re.compile(marker + r" (\{.*\})")
    with path.open("w") as stream:
        for output in outputs:
            with output.log.open(errors="replace") as log:
                for line in log:
                    if match := pattern.search(line):
                        print(match[1], file=stream)
    return snapshot_reports.load_json_lines(path)


def report(
    outputs: list[TestOutput],
    work: Path,
    *,
    manifest: Path | None,
    timings: bool,
    review: bool,
    recording: bool,
) -> int:
    status = next((result.status for result in outputs if result.status), 0)
    if status:
        print("\nFAILURES", flush=True)
        for output in outputs:
            if not output.status or not output.result.is_dir():
                continue
            try:
                tests = xcode.read_result(output.result)
                report = failure_report(tests, str(output.result), manifest=manifest)
                if report:
                    print(report)
            except (OSError, ValueError, subprocess.CalledProcessError) as error:
                print(f"warning: cannot read {output.result}: {error}", file=sys.stderr)
    try:
        if timings:
            print("\nSNAPSHOT CAPTURE PHASES")
            rows = snapshot_rows(outputs, work / "timings.jsonl", "SNAPSHOT_TIMING")
            print(
                snapshot_reports.timing_report(
                    rows,
                    detailed=False,
                    empty_message="no timing lines — was this a snapshot scheme?",
                )
            )
        if review:
            print("\nSNAPSHOT DIFFERENCES")
            rows = snapshot_rows(outputs, work / "diffs.jsonl", "SNAPSHOT_DIFF")
            print(snapshot_reports.difference_report(rows, is_recording=recording))
    except (OSError, ValueError, TypeError, KeyError) as error:
        print(f"error: cannot generate snapshot report: {error}", file=sys.stderr)
        return status or 1
    return status


def run(schemes: tuple[Scheme, ...], options, work: Path) -> int:
    session = xcode.Session(work)
    if any(s.name in (SNAPSHOTS, MR_SNAPSHOTS) for s in schemes):
        xcode.check_snapshot_version()
    if not options.test_artifacts and not options.no_generate:
        session.generate()
    if options.build_artifacts:
        artifacts.build(schemes, options.build_artifacts, session)
        return 0

    simulator = xcode.Simulator(options.device, options.os, options.shared)
    root = options.test_artifacts
    if root:
        products = artifacts.resolve(root, schemes)
        print("Validated test artifacts before simulator boot.", flush=True)
        destination = session.destination(simulator)
        if options.enumerate_suites:
            (product,) = products
            artifacts.enumerate_suites(
                product, destination, session, options.enumerate_suites
            )
            return 0
        runs = [(product.scheme, product.path) for product in products]
    else:
        runs = [(local_scheme(scheme), None) for scheme in schemes]
        destination = session.destination(simulator)

    settings = {}
    if options.record:
        settings["SNAPSHOT_RECORD"] = options.record
    if options.timings:
        settings["SNAPSHOT_TIMING"] = "1"
    if options.review:
        settings["SNAPSHOT_DIFF"] = "1"

    outputs = []
    for scheme, path in runs:
        if path is None and not options.no_build:
            session.build(scheme, destination)
        outputs.append(
            session.run_tests(
                scheme,
                destination,
                settings=settings,
                product=path,
                use_file=bool(options.only_file),
                heartbeat=options.heartbeat,
                status_file=options.status_file,
            )
        )
    return report(
        outputs,
        work,
        manifest=root / "manifest.json" if root else None,
        timings=options.timings,
        review=options.review,
        recording=options.record not in (None, "never"),
    )
