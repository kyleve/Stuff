"""Run the isolated Periscope SwiftPM macro suite on macOS."""

from contextlib import ExitStack
from pathlib import Path
import re
import subprocess
import sys

from Tools import process_group
from Tools.Apple import xcode
from Tools.Testing.periscope_macro_package import prepare_package


def run(work: Path) -> int:
    print("==> Testing PeriscopeMacrosTests on macOS", flush=True)
    log = work / "PeriscopeMacrosTests.log"
    failure = 0
    with ExitStack() as stack:
        try:
            stream = stack.enter_context(log.open("wb", buffering=0))
        except OSError as error:
            print(f"error: {error}", file=sys.stderr)
            stream = None
            failure = 1
        try:
            package = prepare_package(xcode.ROOT).relative_to(xcode.ROOT)
            command = [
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
            ]
            child = stack.enter_context(
                process_group.child(
                    command,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    env=xcode.clean_environment(),
                )
            )
        except (OSError, ValueError, KeyError, TypeError) as error:
            message = f"error: cannot run PeriscopeMacrosTests: {error}"
            if stream:
                stream.write((message + "\n").encode())
            print(message, flush=True)
            return 1

        # Keep the log useful if compilation is interrupted. Continue draining
        # SwiftPM if one output fails so its own exit status still wins.
        tests = False
        with child.stdout:
            for line in child.stdout:
                # XCTest can finish with zero cases before Swift Testing starts.
                if re.search(rb"Test run with [1-9][0-9]* tests? ", line):
                    tests = True
                if stream:
                    try:
                        stream.write(line)
                    except OSError as error:
                        print(f"error: cannot write {log}: {error}", file=sys.stderr)
                        stream = None
                        failure = 1
                try:
                    sys.stdout.buffer.write(line)
                    sys.stdout.buffer.flush()
                except BrokenPipeError:
                    xcode.discard_stdout()
                    failure = 141
        status = xcode.exit_status(child.wait())
    if not status and not tests:
        print(
            f"error: Swift Testing reported no tests for PeriscopeMacrosTests. See {log}",
            file=sys.stderr,
        )
        return 1
    return status or failure


if __name__ == "__main__":
    sys.exit(run(xcode.work_directory("test", "TEST_WORKDIR")))
