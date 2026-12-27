"""Own a foreground command and its writers until they have stopped."""

from contextlib import contextmanager, suppress
import os
import signal
import subprocess
import sys
import time


# A terminal can hang up while a command runs in its own session. The
# parent is then the only process that can tell the group to stop.
CANCELLATION_SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)


class Interrupted(SystemExit):
    def __init__(self, number: int):
        self.number = number
        super().__init__(128 + number)


class UnconfirmedStop(SystemExit):
    """Abort the whole command. A surviving writer makes further work unsafe."""


def _wait_for_group(process, seconds=2) -> bool:
    deadline = time.monotonic() + seconds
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


def _signal_group(process, number):
    with suppress(ProcessLookupError, PermissionError):
        os.killpg(process.pid, number)


def _stop(process, number, *, supervisor, grace) -> bool:
    if number:
        _signal_group(process, number)
        if supervisor:
            # A cooperative runner owns its own child groups. Killing the
            # runner at our timeout can orphan a child just before it reaps it.
            process.wait()
        if _wait_for_group(process, grace):
            return True
    _signal_group(process, signal.SIGKILL)
    return _wait_for_group(process)


@contextmanager
def child(command, *, supervisor=False, grace=2, **options):
    """Forward cancellation even when it reaches only the public caller."""
    process = None
    running = False
    interrupted = None
    timeout = None

    def interrupt(number, _frame):
        nonlocal interrupted
        if interrupted is not None:
            return
        interrupted = number
        # Never unwind Popen before we have the handle or interrupt cleanup.
        if running:
            raise Interrupted(number)
        if timeout is not None:
            # The timeout's TERM was our own. Forward a real cancellation
            # during its grace period without restarting the clock.
            _signal_group(process, number)

    previous = {
        number: signal.signal(number, interrupt) for number in CANCELLATION_SIGNALS
    }
    try:
        process = subprocess.Popen(command, start_new_session=True, **options)
        try:
            running = True
            if interrupted:
                raise Interrupted(interrupted)
            yield process
        except subprocess.TimeoutExpired as error:
            timeout = error
        finally:
            # A signal at this boundary must still enter the outer cleanup.
            running = False
    finally:
        try:
            if process is not None:
                # A successful leader can also leave a writer behind.
                number = interrupted or (signal.SIGTERM if timeout else None)
                if not _stop(
                    process,
                    number,
                    supervisor=supervisor and timeout is None,
                    grace=grace,
                ):
                    print(
                        f"could not confirm that process group {process.pid} stopped",
                        file=sys.stderr,
                    )
                    raise UnconfirmedStop(128 + interrupted if interrupted else 1)
        finally:
            for number, handler in previous.items():
                signal.signal(number, handler)
    if interrupted:
        raise Interrupted(interrupted)
    if timeout:
        raise timeout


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
