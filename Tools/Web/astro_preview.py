"""Supervise one foreground Astro server and the files it reads."""

from contextlib import contextmanager
from pathlib import Path
import shutil
import signal
import sys
import tempfile

from Tools import process_group
from Tools.Web.astro_site import astro_command


@contextmanager
def _preview_workspace(site, mode):
    build_root = site / ".build"
    build_root.mkdir(exist_ok=True)
    workspace = Path(tempfile.mkdtemp(prefix=f"{mode}-", dir=build_root))
    retain = False
    try:
        yield workspace
    except process_group.UnconfirmedStop:
        # A descendant may still be serving files, even if the launcher exited.
        retain = True
        print(
            f"Could not confirm shutdown. Retained preview at {workspace}",
            file=sys.stderr,
        )
        raise
    finally:
        if not retain:
            shutil.rmtree(workspace)


def serve_astro(site, mode, *, prepare, port, host="127.0.0.1", path="/"):
    """Prepare a private Astro root, serve it in the foreground, then clean up."""
    # Finish a short setup or cleanup before exiting. During the long-running
    # server, process_group.child takes over these signals and forwards them.
    cancelled = None

    def defer(number, _frame):
        nonlocal cancelled
        cancelled = cancelled or number

    previous = {}
    try:
        for number in process_group.CANCELLATION_SIGNALS:
            previous[number] = signal.signal(number, defer)
        with _preview_workspace(site, mode) as workspace:
            try:
                environment = prepare(workspace)
            except Exception:
                # Ctrl-C can also stop the foreground setup command, which
                # reports a build failure before we check the signal.
                if cancelled:
                    raise process_group.Interrupted(cancelled) from None
                raise
            if cancelled:
                raise process_group.Interrupted(cancelled)
            # There is no shared output for Astro to lock.
            arguments = [
                mode,
                "--host",
                host,
                "--port",
                str(port),
                "--outDir",
                str(workspace / "site"),
            ]
            if mode == "dev":
                arguments.append("--ignore-lock")
            environment["STUFF_PREVIEW_PATH"] = path
            command = astro_command(site, workspace, *arguments)
            with process_group.child(command, cwd=site, env=environment) as server:
                # Cancellation can arrive between the check and signal handoff.
                if cancelled:
                    raise process_group.Interrupted(cancelled)
                status = server.wait()
    finally:
        for number, handler in previous.items():
            signal.signal(number, handler)
    if cancelled:
        raise process_group.Interrupted(cancelled)
    return status if status >= 0 else 128 - status
