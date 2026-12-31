"""Choose the checks for ./test. Platform commands own their execution."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import math
import os
from pathlib import Path
import shlex
import subprocess
import sys

from Tools import process_group
from Tools.Apple import macros, mr_review, native, xcode

FLYOVER = ("bash", "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh")
VIEWER = (
    "mise",
    "exec",
    "--",
    "npm",
    "run",
    "test:unit",
    "--workspace",
    "stuff-flyover-site",
)
ATTRIBUTION = (
    "python3",
    "-B",
    "-m",
    "Tools.Testing.run_unittests",
    "Apple/Shared/CreditKit/Tools/Tests/Host",
)
BACKUPS = (
    "python3",
    "-B",
    "-m",
    "Tools.Testing.run_unittests",
    "Apple/Apps/Where/Tools/Tests/Host",
)
HOST_BUNDLES = {"PeriscopeMacrosTests", "MrReviewHostTests"}

SCOPE_HELP = """Run tests. Run ./lint separately for checkout and architecture checks.

Local scopes:
  (default)           All TLA+ models, host checks, iOS units and images
  --everything        All host checks, iOS units and images
  --all               All host checks and iOS units
  --snapshots         Only images and their required fixtures
  BundleName ...      Only the named tests. PeriscopeMacrosTests and
                      MrReviewHostTests (where available) run on the Mac.

The last broad scope replaces earlier bundle names. A later name starts
a focused selection. Explicit --only and --only-file tests always run
alongside retained names, overriding broad defaults. The first model
run downloads about 350 MB. Explicit scopes leave models to ./tla-check.

Artifact builds:
  With a broad scope, --build-artifacts also checks Flyover, its viewer
  and attribution. Unit builds add the Mac test bundles. Build jobs leave
  backups and models to separate commands. CI uses --skip-host-tests to
  delegate all host checks.
"""


def nonempty(value: str) -> str:
    if not value:
        raise argparse.ArgumentTypeError("expected a nonempty argument")
    return value


def path_argument(value: str) -> Path:
    return Path(nonempty(value))


def parse(arguments):
    parser = argparse.ArgumentParser(
        prog="./test",
        allow_abbrev=False,
        usage="./test [options] [BundleName ...]",
        description=SCOPE_HELP,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""Examples:
  ./test WhereCoreTests WhereUITests
  ./test --only 'WhereUITests/WhereStylesheetEnvironmentTests'
  ./test --snapshots --record never --review""",
    )
    parser.add_argument(
        "--only",
        metavar="ID",
        action="append",
        default=[],
        help="iOS bundle, Bundle/Suite or Bundle/Suite/test(), repeatable",
    )
    parser.add_argument(
        "--only-file",
        metavar="PATH",
        type=path_argument,
        action="append",
        help="one iOS identifier per line, all in one scheme",
    )
    parser.add_argument(
        "--skip-host-tests",
        action="store_true",
        help="delegate host checks to another invocation",
    )
    parser.add_argument(
        "--no-build", action="store_true", help="reuse existing test products"
    )
    parser.add_argument(
        "--no-generate", action="store_true", help="reuse the current workspace"
    )
    artifacts = parser.add_mutually_exclusive_group()
    artifacts.add_argument(
        "--build-artifacts",
        metavar="DIR",
        type=path_argument,
        help="build schemes for CI without booting a simulator",
    )
    artifacts.add_argument(
        "--test-artifacts",
        metavar="DIR",
        type=path_argument,
        help="use verified products without generating, building or running host checks",
    )
    enumeration = parser.add_mutually_exclusive_group()
    enumeration.add_argument(
        "--enumerate-suites",
        metavar="PATH",
        type=path_argument,
        help="list suites for --snapshots --test-artifacts DIR",
    )
    enumeration.add_argument(
        "--enumerate-cases",
        metavar="PATH",
        type=path_argument,
        help="list compiled cases for --all or --snapshots with --test-artifacts DIR",
    )
    parser.add_argument(
        "--record",
        choices=("all", "failed", "missing", "never"),
        help="snapshot reference recording policy",
    )
    parser.add_argument(
        "--device",
        type=nonempty,
        default=xcode.Simulator.device,
        help="simulator device (default: %(default)s)",
    )
    parser.add_argument(
        "--os",
        type=nonempty,
        default=xcode.Simulator.os,
        help="iOS version (default: %(default)s)",
    )
    parser.add_argument(
        "--shared",
        action="store_true",
        help="allow a shared simulator on an isolated CI machine",
    )
    parser.add_argument(
        "--timings", action="store_true", help="collect and report snapshot timings"
    )
    parser.add_argument(
        "--review", action="store_true", help="describe snapshot differences"
    )
    parser.add_argument(
        "--heartbeat",
        type=float,
        default=15,
        metavar="SECS",
        help="progress interval outside a terminal (default: %(default)s)",
    )
    parser.add_argument(
        "--status-file",
        type=path_argument,
        metavar="PATH",
        help="write the latest progress line",
    )
    # argparse groups positional arguments. Consume the scope words in their
    # original order so 'Bundle --all' and '--all Bundle' stay distinct.
    options, scopes = parser.parse_known_args(arguments)
    if not math.isfinite(options.heartbeat) or options.heartbeat < 0:
        parser.error("--heartbeat must be a nonnegative interval")
    return options, scopes


@dataclass(frozen=True)
class Plan:
    checks: tuple[tuple[str, ...], ...]
    macros: bool
    schemes: tuple[xcode.Scheme, ...]


def select(options, scopes, *, mr_review_command: tuple[str, ...] | None) -> Plan:
    broad = None
    named = []
    for word in scopes:
        if word in ("--all", "--snapshots", "--everything"):
            broad = word
            named.clear()
        elif word.startswith("-"):
            raise ValueError(f"unknown option: {word}")
        else:
            broad = None
            named.append(word)

    explicit = options.only.copy()
    if options.only_file:
        if len(options.only_file) != 1:
            raise ValueError("provide only one --only-file")
        path = options.only_file[0]
        if not path.is_file():
            raise ValueError(f"--only-file requires a regular file: {path}")
        lines = [line.strip() for line in path.read_text().splitlines() if line.strip()]
        if not lines:
            raise ValueError(f"--only-file contains no test identifiers: {path}")
        explicit.extend(lines)
    if options.build_artifacts and (options.no_build or explicit):
        raise ValueError(
            "--build-artifacts cannot be combined with test filters or --no-build"
        )
    if options.enumerate_suites and (
        not options.test_artifacts or broad != "--snapshots" or explicit
    ):
        raise ValueError(
            "--enumerate-suites requires unfiltered --snapshots and --test-artifacts"
        )
    if options.enumerate_cases and (
        not options.test_artifacts or broad not in ("--all", "--snapshots") or explicit
    ):
        raise ValueError(
            "--enumerate-cases requires unfiltered --all or --snapshots and --test-artifacts"
        )
    if any(item.partition("/")[0] in HOST_BUNDLES for item in explicit):
        raise ValueError(
            "--only and --only-file require iOS tests. Name a host bundle directly."
        )

    artifact = bool(options.test_artifacts or options.build_artifacts)
    hosts = HOST_BUNDLES.intersection(named)
    if hosts and (options.skip_host_tests or options.test_artifacts):
        raise ValueError(f"{min(hosts)} requires host tests to be enabled")

    checks = []
    if not named and not explicit:
        if not broad and not artifact:
            checks.append(("./tla-check",))
        units = broad != "--snapshots"
        schemes = native.full_schemes(units=units, images=broad != "--all")
        if not options.skip_host_tests and not options.test_artifacts:
            # Producers historically exercise the viewer and attribution, even
            # on a snapshot build. The shared CI builder delegates all hosts.
            if units or options.build_artifacts:
                checks.extend((FLYOVER, VIEWER, ATTRIBUTION))
            if units:
                hosts.add("PeriscopeMacrosTests")
                if mr_review_command is not None:
                    hosts.add("MrReviewHostTests")
                if not options.build_artifacts:
                    checks.append(BACKUPS)
    else:
        identifiers = [item for item in named if item not in HOST_BUNDLES] + explicit
        schemes = native.focused_schemes(identifiers, artifact=artifact)
        if options.only_file and len(schemes) != 1:
            raise ValueError("--only-file requires identifiers for one test scheme")
    if "MrReviewHostTests" in hosts:
        if mr_review_command is None:
            raise ValueError("this checkout does not include MrReviewHostTests")
        checks.append(mr_review_command)
    if options.build_artifacts and not schemes:
        raise ValueError("--build-artifacts needs at least one iOS scheme")
    return Plan(tuple(checks), "PeriscopeMacrosTests" in hosts, schemes)


def main(arguments=None) -> int:
    options, scopes = parse(arguments)
    plan = select(options, scopes, mr_review_command=mr_review.host_command())
    for command in plan.checks:
        print(f"==> {shlex.join(command)}", flush=True)
        process_group.run(command, check=True, env=xcode.clean_environment())
    if not plan.schemes and not plan.macros:
        return 0

    work = xcode.work_directory("test", "TEST_WORKDIR")
    confirm = os.environ.get("TEST_CONFIRM_SHUTDOWN") == "1"
    try:
        status = macros.run(work) if plan.macros else 0
        if plan.schemes:
            # A macro failure must not prevent a producer from finishing the build.
            native_status = native.run(plan.schemes, options, work)
            status = status or native_status
    except process_group.UnconfirmedStop:
        confirm = False
        raise
    finally:
        # A caller with a fresh private workspace may remove it only after
        # this acknowledgement. A killed runner or full disk cannot give it.
        if confirm:
            try:
                (work / xcode.WRITERS_STOPPED).touch(exist_ok=False)
            except OSError as error:
                print(f"Could not confirm test shutdown: {error}", file=sys.stderr)
    result = f"Failed (exit {status})" if status else "Passed"
    print(f"\n==> {result}. Logs and result bundles: {work}")
    return status


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
    except subprocess.CalledProcessError as error:
        sys.exit(xcode.exit_status(error.returncode))
    except KeyboardInterrupt:
        sys.exit(130)
