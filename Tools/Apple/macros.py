"""Run the isolated Periscope SwiftPM macro suite on macOS."""

from pathlib import Path
import re
import subprocess
import sys

from Tools.Apple import xcode
from Tools.Testing.periscope_macro_package import prepare_package


def run(work: Path) -> int:
    print("==> Testing PeriscopeMacrosTests on macOS", flush=True)
    log = work / "PeriscopeMacrosTests.log"
    try:
        package = prepare_package(xcode.ROOT).relative_to(xcode.ROOT)
        child = subprocess.run(
            [
                "mise",
                "exec",
                "--",
                "swift",
                "test",
                "--package-path",
                package,
                "--scratch-path",
                package.parent,
                "--force-resolved-versions",
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors="replace",
        )
        output = child.stdout
        status = xcode.exit_status(child.returncode)
    except (OSError, ValueError, KeyError, TypeError) as error:
        output = f"error: cannot run PeriscopeMacrosTests: {error}\n"
        status = 1
    print(output, end="", flush=True)
    try:
        log.write_text(output)
    except OSError as error:
        print(f"error: {error}", file=sys.stderr)
        return status or 1
    # XCTest can report success with zero cases before Swift Testing starts.
    if not status and not re.search(r"Test run with [1-9][0-9]* tests? ", output):
        print(
            f"error: Swift Testing reported no tests for PeriscopeMacrosTests. See {log}",
            file=sys.stderr,
        )
        return 1
    return status


if __name__ == "__main__":
    sys.exit(run(xcode.work_directory("test", "TEST_WORKDIR")))
