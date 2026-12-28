"""Measure builds and serial test runs without failing on timing thresholds."""

from __future__ import annotations

import argparse
import json
import math
import shutil
import subprocess
import sys
import time

from Tools.Apple import artifacts, profile_results, xcode
from Tools.Testing import snapshot_reports


def parse(arguments):
    parser = argparse.ArgumentParser(
        prog="./profile",
        description=__doc__,
        allow_abbrev=False,
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
    )
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument(
        "--build-only", action="store_true", help="profile just the cold unit build"
    )
    scope.add_argument(
        "--tests-only", action="store_true", help="measure combined build and test time"
    )
    parser.add_argument(
        "--no-snapshots", action="store_true", help="skip the serial image suite"
    )
    parser.add_argument(
        "--ci-shape",
        action="store_true",
        help="give snapshots separate DerivedData for a second cold build",
    )
    parser.add_argument(
        "--device", default=xcode.Simulator.device, help="simulator device"
    )
    parser.add_argument("--os", default=xcode.Simulator.os, help="iOS version")
    parser.add_argument(
        "--top", type=int, default=15, help="number of slow tests to show"
    )
    parser.add_argument(
        "--test-threshold",
        type=float,
        default=0.1,
        metavar="SECS",
        help="highlight tests this slow or slower",
    )
    parser.add_argument(
        "--typecheck-threshold",
        type=int,
        default=100,
        metavar="MS",
        help="warn on slow type checks",
    )
    options = parser.parse_args(arguments)
    if not options.device or not options.os:
        parser.error("device and OS must be nonempty")
    if options.top <= 0 or options.typecheck_threshold <= 0:
        parser.error("top and type-check threshold must be positive")
    if not math.isfinite(options.test_threshold) or options.test_threshold < 0:
        parser.error("test threshold must be a nonnegative number")
    return options


def main(arguments=None) -> int:
    options = parse(arguments)
    work = xcode.work_directory("profile", "PROFILE_WORKDIR")
    session = xcode.Session(work)
    legs = [("unit", xcode.Scheme(artifacts.UNIT))]
    if not options.build_only and not options.no_snapshots:
        xcode.check_snapshot_version()
        legs.append(("snapshot", xcode.Scheme(artifacts.SNAPSHOTS)))

    start = time.monotonic()
    destination = session.destination(xcode.Simulator(options.device, options.os))
    walls = {"simulator resolve/boot": time.monotonic() - start}
    walls["project generation"] = session.generate()

    # Matching flags and DerivedData let the image build reuse unit products.
    limit = options.typecheck_threshold
    flags = (
        f"OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -warn-long-function-bodies={limit} "
        f"-Xfrontend -warn-long-expression-type-checking={limit}"
    )
    documents = []
    for leg, scheme in legs:
        image = leg == "snapshot"
        prefix = "snapshot-" if image else ""
        separate = image and options.ci_shape
        derived = work / ("SnapshotDerivedData" if separate else "DerivedData")
        args = scheme.derived_args(destination, derived)
        if not options.tests_only:
            cold = not image or separate
            label = f"{'cold' if cold else 'incremental'} {leg} build"
            print(f"==> {label} ({scheme.name})", flush=True)
            log = work / f"{prefix}build.log"
            walls[label] = session.logged(
                [
                    "xcodebuild",
                    *(["clean"] if cold else []),
                    "build-for-testing",
                    *args,
                    *([] if image else ["-showBuildTimingSummary"]),
                    flags,
                ],
                log,
                "build",
                scheme.name,
            )
            if not image:
                print("\nBUILD HOT SPOTS")
                try:
                    print(
                        profile_results.build_report(
                            log.read_text(errors="replace"), limit
                        )
                    )
                except (OSError, ValueError) as error:
                    print(
                        f"warning: couldn't parse build results: {error}",
                        file=sys.stderr,
                    )
        if options.build_only:
            break
        result = work / f"{prefix}tests.xcresult"
        data = result.with_suffix(".json")
        data.unlink(missing_ok=True)
        if result.exists():
            shutil.rmtree(result)
        log = work / f"{prefix}test.log"
        action = "test" if options.tests_only else "test-without-building"
        label = f"{leg} {'build+test' if options.tests_only else 'test-execution'} wall"
        print(f"==> {action} {scheme.name}", flush=True)
        walls[label] = session.logged(
            [
                "xcodebuild",
                action,
                *args,
                "-resultBundlePath",
                result,
                "-collect-test-diagnostics",
                "never",
            ],
            log,
            f"{leg}-test leg",
            scheme.name,
            environment={"TEST_RUNNER_SNAPSHOT_TIMING": "1"} if image else None,
        )
        try:
            document = xcode.read_result(result)
            documents.append(document)
            data.write_text(json.dumps(document))
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            print(
                f"warning: couldn't parse test results for {scheme.name}: {error}",
                file=sys.stderr,
            )
        if image:
            print("\nSNAPSHOT CAPTURE PHASES")
            try:
                rows = snapshot_reports.extract(
                    [log], work / "snapshot-timings.jsonl", "SNAPSHOT_TIMING"
                )
                print(
                    snapshot_reports.timing_report(
                        rows, detailed=True, empty_message="no timing lines found"
                    )
                )
            except (OSError, KeyError, TypeError, ValueError, OverflowError) as error:
                print(
                    f"warning: couldn't parse snapshot timings: {error}",
                    file=sys.stderr,
                )

    if documents:
        print("\nTEST HOT SPOTS")
        print(
            profile_results.test_report(
                documents, top=options.top, threshold=options.test_threshold
            )
        )
    print("\nPROFILE WALLS")
    for label, seconds in walls.items():
        print(f"  {label}: {seconds:.2f}s")
    print(f"\nLogs and result bundles: {work}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except subprocess.CalledProcessError as error:
        sys.exit(xcode.exit_status(error.returncode))
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
    except KeyboardInterrupt:
        sys.exit(130)
