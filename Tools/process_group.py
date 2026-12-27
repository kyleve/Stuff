"""Own a foreground command and its writers until they have stopped."""

from contextlib import contextmanager, suppress
import os
import signal
import subprocess
import sys
import time


class Interrupted(SystemExit):
    def __init__(self, number: int):
        self.number = number
        super().__init__(128 + number)


class UnconfirmedStop(SystemExit):
    """Abort the whole command. A surviving writer makes further work unsafe."""


def _wait_for_group(process) -> bool:
    deadline = time.monotonic() + 2
    while True:
        # Reap the leader, then check for writers that outlived it. Sending
        # SIGKILL alone does not tell us when the last writer has stopped.
        process.poll()
        try:
            os.killpg(process.pid, 0)
        except ProcessLookupError:
            process.wait()
            return True
        except PermissionError:
            # An exiting group on macOS can briefly report EPERM before ESRCH.
            pass
        if time.monotonic() >= deadline:
            return False
        time.sleep(0.01)


def _stop(process, interrupted, supervisor):
    if interrupted:
        with suppress(ProcessLookupError, PermissionError):
            os.killpg(process.pid, interrupted)
        if supervisor:
            # A cooperative runner owns its own child groups. Killing the
            # runner at our timeout can orphan a child just before it reaps it.
            process.wait()
        if _wait_for_group(process):
            return
    with suppress(ProcessLookupError, PermissionError):
        os.killpg(process.pid, signal.SIGKILL)
    if not _wait_for_group(process):
        print(
            f"could not confirm that process group {process.pid} stopped",
            file=sys.stderr,
        )
        raise UnconfirmedStop(128 + interrupted if interrupted else 1)


@contextmanager
def child(command, *, supervisor=False, **options):
    """Forward cancellation even when it reaches only the public caller."""
    process = None
    interrupted = None

    def interrupt(number, _frame):
        nonlocal interrupted
        if interrupted is None:
            interrupted = number
            # Popen can have started a child without returning its handle yet.
            # Defer the exception until we can stop the whole process group.
            if process is not None:
                raise Interrupted(number)

    previous = {
        number: signal.signal(number, interrupt)
        for number in (signal.SIGINT, signal.SIGTERM)
    }
    try:
        process = subprocess.Popen(command, start_new_session=True, **options)
        if interrupted:
            raise Interrupted(interrupted)
        yield process
    finally:
        try:
            # Even a successful leader may have left a writer behind. Never
            # let a second attempt or publication race that writer.
            owned, process = process, None
            if owned is not None:
                _stop(owned, interrupted, supervisor)
        finally:
            for number, handler in previous.items():
                signal.signal(number, handler)
    if interrupted:
        raise Interrupted(interrupted)


def run(command, *, check=False, **options):
    """Like subprocess.run for a command whose descendants we also own."""
    with child(command, **options) as process:
        stdout, stderr = process.communicate()
        result = subprocess.CompletedProcess(
            command, process.returncode, stdout, stderr
        )
    if check:
        result.check_returncode()
    return result
