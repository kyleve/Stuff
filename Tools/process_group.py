"""Own a foreground command and its writers until they have stopped."""

from contextlib import contextmanager, suppress
import os
import signal
import subprocess
import time


class Interrupted(SystemExit):
    def __init__(self, number: int):
        self.number = number
        super().__init__(128 + number)


def _stop(process, interrupted):
    if interrupted:
        with suppress(ProcessLookupError, PermissionError):
            os.killpg(process.pid, interrupted)
    deadline = time.monotonic() + 2
    while True:
        # Poll the group as well as the leader. Bash can exit before a writer
        # has handled the forwarded signal and closed its output.
        process.poll()
        graceful = interrupted and time.monotonic() < deadline
        try:
            os.killpg(process.pid, 0 if graceful else signal.SIGKILL)
            if not graceful:
                break
        except ProcessLookupError:
            break
        except PermissionError:
            # On macOS an exiting group can briefly report EPERM before ESRCH.
            # Only accept disappearance. A persistent error still stops us.
            if time.monotonic() >= deadline:
                raise
        time.sleep(0.01)
    process.wait()


@contextmanager
def child(command, **options):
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
                _stop(owned, interrupted)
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
