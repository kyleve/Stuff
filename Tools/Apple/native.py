"""Resolve iOS test schemes, including the grouped products shared by CI."""

from __future__ import annotations

import json
import re
import subprocess
import sys

from Tools.Apple import xcode
from Tools.Apple.xcode import Scheme
from Tools.Testing.grouped_tests import GROUPED_BUNDLE, GroupedTestSuites
from Tools.Testing.test_runner import grouped_filters

UNIT = "Stuff-iOS-Tests"
FULL = "Stuff-iOS-FullTests"
SNAPSHOTS = "StuffSnapshotTests"
MR_SNAPSHOTS = "MrReviewSnapshotTests"
MR_BUNDLES = {
    "MrReviewCoreTests",
    "MrReviewUITests",
    "MrReviewTests",
    "MrReviewUISnapshotTests",
}
ARTIFACT = (sys.executable, "-B", ".circleci/test_artifacts.py")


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


def scheme_args(schemes):
    return [word for scheme in schemes for word in ("--scheme", scheme.name)]


def build_artifacts(schemes, root, work):
    root.mkdir(parents=True, exist_ok=True)
    root = root.resolve()
    for scheme in schemes:
        scheme.build("generic/platform=iOS Simulator", work, artifact=root)
    subprocess.run(
        [*ARTIFACT, "create", "--root", root, *scheme_args(schemes)], check=True
    )
    size = subprocess.check_output(
        ["du", "-sk", root / "DerivedData/Build/Products"]
    ).split()[0]
    print(
        "CI_ARTIFACT "
        + json.dumps({"bytes": int(size) * 1024, "schemes": len(schemes)})
    )


def product_schemes(schemes, root):
    names = subprocess.check_output(
        [
            *ARTIFACT,
            "resolve-all",
            "--root",
            root,
            "--unit-schemes",
            UNIT,
            FULL,
            "--names-only",
            *scheme_args(schemes),
        ],
        text=True,
    ).splitlines()
    print("Validated test artifacts before simulator boot.", flush=True)
    return tuple(
        Scheme(name, request.identifiers) for name, request in zip(names, schemes)
    )


def translated(scheme, manifest):
    if scheme.name != FULL or not scheme.identifiers:
        return scheme
    if not manifest and all(
        item.partition("/")[0] == GROUPED_BUNDLE for item in scheme.identifiers
    ):
        return scheme
    suites = GroupedTestSuites.from_manifest_or_repository(
        xcode.ROOT,
        manifest,
        require_manifest=manifest is not None,
    )
    return Scheme(FULL, tuple(grouped_filters(scheme.identifiers, suites)))


def enumerate_suites(scheme, path, destination, work, output):
    raw = work / f"{scheme.name}-enumeration.json"
    xcode.logged(
        [
            "xcodebuild",
            "test-without-building",
            "-xctestrun",
            path,
            "-destination",
            destination,
            "-enumerate-tests",
            "-test-enumeration-style",
            "hierarchical",
            "-test-enumeration-format",
            "json",
            "-test-enumeration-output-path",
            raw,
        ],
        work / f"{scheme.name}-enumeration.log",
        "enumerate",
        scheme.name,
    )
    subprocess.run(
        [*ARTIFACT, "suites", "--input", raw, "--output", output], check=True
    )


def reports(outputs, options, work, manifest):
    if any(output.status for output in outputs):
        print("\nFAILURES", flush=True)
        for output in outputs:
            if not output.result.is_dir():
                continue
            path = work / "failures.json"
            with path.open("wb") as stream:
                subprocess.run(
                    [
                        "xcrun",
                        "xcresulttool",
                        "get",
                        "test-results",
                        "tests",
                        "--path",
                        output.result,
                    ],
                    stdout=stream,
                    stderr=subprocess.DEVNULL,
                )
            subprocess.run(
                [
                    sys.executable,
                    "-B",
                    "-m",
                    "Tools.Testing.test_runner",
                    "failures",
                    "--result",
                    output.result,
                    "--tests-json",
                    path,
                    *(["--manifest", manifest] if manifest else []),
                ]
            )
    for enabled, heading, marker, command, filename in (
        (
            options.timings,
            "SNAPSHOT CAPTURE PHASES",
            "SNAPSHOT_TIMING",
            "timings",
            "timings.jsonl",
        ),
        (
            options.review,
            "SNAPSHOT DIFFERENCES",
            "SNAPSHOT_DIFF",
            "differences",
            "diffs.jsonl",
        ),
    ):
        if enabled:
            print(f"\n{heading}", flush=True)
            rows = work / filename
            with rows.open("w") as stream:
                for output in outputs:
                    with output.log.open(errors="replace") as log:
                        for line in log:
                            if match := re.search(marker + r" (\{.*\})", line):
                                print(match[1], file=stream)
            args = [
                sys.executable,
                "-B",
                "-m",
                "Tools.Testing.snapshot_reports",
                command,
                rows,
            ]
            if (
                command == "differences"
                and options.record
                and options.record != "never"
            ):
                args.append("--recording")
            subprocess.run(args, check=True)


def run(schemes, options, work) -> int:
    if any(s.name in (SNAPSHOTS, MR_SNAPSHOTS) for s in schemes):
        xcode.check_snapshot_version()
    root = options.test_artifacts
    if not root and not options.no_generate:
        xcode.generate(work)
    if options.build_artifacts:
        build_artifacts(schemes, options.build_artifacts, work)
        return 0
    manifest = root / "manifest.json" if root else None
    if root:
        schemes = product_schemes(schemes, root)
    schemes = [translated(scheme, manifest) for scheme in schemes]
    destination = xcode.Simulator(
        options.device, options.os, options.shared
    ).destination()
    settings = {}
    if options.record:
        settings["SNAPSHOT_RECORD"] = options.record
    if options.timings:
        settings["SNAPSHOT_TIMING"] = "1"
    if options.review:
        settings["SNAPSHOT_DIFF"] = "1"
    outputs = []
    for scheme in schemes:
        path = None
        if root:
            path = subprocess.check_output(
                [*ARTIFACT, "resolve", "--root", root, "--scheme", scheme.name],
                text=True,
            ).strip()
            if options.enumerate_suites:
                enumerate_suites(
                    scheme, path, destination, work, options.enumerate_suites
                )
                return 0
        elif not options.no_build:
            scheme.build(destination, work)
        outputs.append(
            xcode.run_tests(
                scheme,
                destination,
                work,
                settings=settings,
                product=path,
                use_file=bool(options.only_file),
                heartbeat=options.heartbeat,
                status_file=options.status_file,
            )
        )
    status = next((result.status for result in outputs if result.status), 0)
    reports(outputs, options, work, manifest)
    return status
