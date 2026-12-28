"""Measure flaky tests by repeating the suite, then retrying failures in isolation."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from Tools.Apple import artifacts, flaky_results, xcode
from Tools.Apple.flaky_results import Counts


def positive(value: str) -> int:
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("expected a positive number")
    return number


def parse(arguments):
    parser = argparse.ArgumentParser(
        prog="./flaky",
        description=__doc__,
        allow_abbrev=False,
        formatter_class=argparse.ArgumentDefaultsHelpFormatter,
        epilog="Only passes and failures count. No observations leaves FLAKY_TESTS.md unchanged and fails the command.",
    )
    parser.add_argument(
        "--suite-runs", type=positive, default=10, help="full suite runs"
    )
    parser.add_argument(
        "--iterations", type=positive, default=50, help="isolated attempts per suspect"
    )
    parser.add_argument(
        "--device", default=xcode.Simulator.device, help="simulator device"
    )
    parser.add_argument("--os", default=xcode.Simulator.os, help="iOS version")
    parser.add_argument(
        "--scheme", default=artifacts.UNIT, help="scheme to build and exercise"
    )
    parser.add_argument(
        "--relaunch",
        choices=("YES", "NO"),
        default="YES",
        help="start a new process for each retry",
    )
    parser.add_argument(
        "--no-update",
        action="store_true",
        help="print the report without updating FLAKY_TESTS.md",
    )
    parser.add_argument(
        "--top",
        type=positive,
        default=1000000,
        help="maximum number of flaky tests to list",
    )
    options = parser.parse_args(arguments)
    if not options.scheme or not options.device or not options.os:
        parser.error("scheme, device and OS must be nonempty")
    return options


def work_directory() -> Path:
    # macOS purges temporary files, including package manifests. Keep the warm
    # build in Xcode's cache but never reuse observations from a previous run.
    root = Path.home() / "Library/Developer/Xcode/DerivedData"
    work = root / f"where-flaky-{xcode.checkout_id()}"
    if work.is_symlink():
        raise ValueError(f"unexpected symlink at {work}")
    work.mkdir(mode=0o700, parents=True, exist_ok=True)
    work.chmod(0o700)
    for name in ("suite", "tight"):
        folder = work / name
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir()
    return work


def run_tests(
    session: xcode.Session, arguments: list, output: Path, retries: list
) -> tuple[Path, int]:
    result = output.with_suffix(".xcresult")
    with output.with_suffix(".log").open("wb") as stream:
        child = session.run(
            [
                "xcodebuild",
                "test-without-building",
                *arguments,
                *retries,
                "-resultBundlePath",
                result,
                "-collect-test-diagnostics",
                "never",
            ],
            stdout=stream,
            stderr=subprocess.STDOUT,
            env=xcode.clean_environment(),
        )
    return result, xcode.exit_status(child.returncode)


def isolated_results(result: Path, identifier: str, iterations: int) -> Counts:
    try:
        document = xcode.read_result(result)
    except (OSError, ValueError, subprocess.CalledProcessError):
        document = {}
    observations = flaky_results.retry_results(document, identifier, iterations)
    if observations is not None:
        return observations
    return flaky_results.summary_results(
        xcode.read_result(result, "summary"),
        identifier,
        iterations,
        document=document,
    )


def replace_report(path: Path, contents: str) -> None:
    # Keep the last report intact even if writing or renaming the new one fails.
    with tempfile.TemporaryDirectory(dir=path.parent, prefix=".flaky-") as temporary:
        pending = Path(temporary) / path.name
        pending.write_text(contents)
        pending.replace(path)


def main(arguments=None) -> int:
    options = parse(arguments)
    work = work_directory()
    print(f"Logs and result bundles: {work}", flush=True)
    session = xcode.Session(work)
    destination = session.destination(xcode.Simulator(options.device, options.os))
    session.generate()
    args = xcode.Scheme(options.scheme).derived_args(destination, work / "DerivedData")
    session.logged(
        ["xcodebuild", "build-for-testing", *args],
        work / "build.log",
        "build",
        options.scheme,
    )

    suite: dict[str, Counts] = {}
    warnings = []
    for index in range(1, options.suite_runs + 1):
        print(f"==> Suite run {index}/{options.suite_runs}", flush=True)
        result, status = run_tests(session, args, work / "suite" / f"run_{index}", [])
        try:
            run = flaky_results.suite_results(xcode.read_result(result))
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            warnings.append(f"could not read {result}: {error}")
            continue
        observed = run.observed
        if not observed:
            warnings.append(f"no observed passes or failures in {result}")
        elif run.incomplete:
            warnings.append(f"could not read some test results in {result}")
        elif status and not any(count.failed for count in observed.values()):
            warnings.append(f"suite run {index} exited {status} without a test failure")
        for identifier, counts in observed.items():
            suite[identifier] = suite.get(identifier, Counts()) + counts

    missing = sum(count.total < options.suite_runs for count in suite.values())
    if missing:
        warnings.append(f"{missing} tests have fewer observations than requested")
    suspects = sorted(name for name, counts in suite.items() if counts.failed)
    print(f"Observed {len(suite)} tests. Retrying {len(suspects)} in isolation.")
    retries = {}
    for index, identifier in enumerate(suspects, 1):
        print(f"==> Retry {index}/{len(suspects)} {identifier}", flush=True)
        result, status = run_tests(
            session,
            args,
            work / "tight" / f"tight_{index}",
            [
                f"-only-testing:{identifier}",
                "-test-iterations",
                str(options.iterations),
                "-test-repetition-relaunch-enabled",
                options.relaunch,
            ],
        )
        try:
            counts = isolated_results(result, identifier, options.iterations)
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            warnings.append(f"could not use retries for {identifier}: {error}")
            continue
        retries[identifier] = counts
        if counts.total < options.iterations:
            warnings.append(
                f"observed {counts.total}/{options.iterations} retries for {identifier}"
            )
        elif status and not counts.failed:
            warnings.append(f"{identifier} exited {status} without a test failure")

    for warning in warnings:
        print(f"warning: {warning}", file=sys.stderr)
    rows = flaky_results.flaky_rows(suite, retries)
    print("\nFLAKY TEST REPORT" + (" (partial results)" if warnings else ""))
    print(flaky_results.console_report(rows, options.top))
    if not options.no_update:
        report = flaky_results.markdown_report(
            rows,
            top=options.top,
            suite_runs=options.suite_runs,
            iterations=options.iterations,
            relaunch=options.relaunch,
            device=options.device,
            os_version=options.os,
            generated_at=datetime.now(timezone.utc),
            partial=bool(warnings),
        )
        replace_report(xcode.ROOT / "FLAKY_TESTS.md", report)
        print("\nWrote FLAKY_TESTS.md")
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
