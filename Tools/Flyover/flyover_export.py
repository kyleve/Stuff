"""Compose build metadata, hosted capture, validation, and atlas publication."""

from contextlib import contextmanager
from dataclasses import dataclass
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import signal
import subprocess
import time

from Tools.Flyover.flyover_manifest import (
    validate_artifact,
    validate_recording,
    require_exact_files,
)
from Tools.Flyover.flyover_apps import FlyoverApp
from Tools.Flyover.flyover_publication import AtlasPublication, validate_destination


@dataclass(frozen=True)
class ExportRequest:
    destination: Path
    profiles: tuple[str, ...]
    app: FlyoverApp


class Interrupted(BaseException):
    def __init__(self, number: int):
        self.number = number
        super().__init__(f"interrupted by signal {number}")


@contextmanager
def interruption_handling():
    def interrupt(number, _frame):
        # Let recovery finish even if the caller repeats Ctrl-C.
        for item in (signal.SIGINT, signal.SIGTERM):
            signal.signal(item, signal.SIG_IGN)
        raise Interrupted(number)

    previous = {
        number: signal.signal(number, interrupt)
        for number in (signal.SIGINT, signal.SIGTERM)
    }
    try:
        yield
    finally:
        for number, handler in previous.items():
            signal.signal(number, handler)


def run_capture_process(arguments: list[str], *, environment=None) -> None:
    """Reap the capture runner before publication or recovery can proceed."""
    # ./test runs a pipeline. Stopping the shell alone can leave xcodebuild writing
    # into staging while the caller discards it or retries the recording.
    process = subprocess.Popen(arguments, env=environment, start_new_session=True)
    try:
        status = process.wait()
        if status:
            raise subprocess.CalledProcessError(status, arguments)
    except BaseException:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait()
        raise


def build_environment(workspace: Path, destination: Path) -> dict[str, str]:
    """Read Git before staging so generated output does not mark a clean tree dirty."""

    def git(*arguments, fallback=None):
        result = subprocess.run(
            ["git", "-C", str(workspace), *arguments],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        if result.returncode:
            if fallback is not None:
                return fallback
            raise ValueError("could not read the Git working-tree status")
        return result.stdout.rstrip("\n")

    status_arguments = ["status", "--porcelain", "--untracked-files=all", "--", "."]
    if destination.exists():
        try:
            relative = destination.relative_to(workspace)
        except ValueError:
            relative = None
        if relative is not None:
            status_arguments.append(":(exclude,top,literal)" + relative.as_posix())
    dirty = bool(git(*status_arguments))
    xcode = os.environ.get("FLYOVER_XCODE_VERSION_OVERRIDE")
    if not xcode:
        try:
            result = subprocess.run(
                ["xcodebuild", "-version"],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
            )
            xcode = (
                result.stdout.strip().replace("\n", " ")
                if result.returncode == 0
                else ""
            )
        except FileNotFoundError:
            xcode = ""
    return {
        "FLYOVER_EXPORT_COMMIT": git("rev-parse", "HEAD", fallback="unknown"),
        "FLYOVER_EXPORT_DIRTY": str(dirty).lower(),
        "FLYOVER_EXPORT_BRANCH": git("branch", "--show-current", fallback=""),
        "FLYOVER_EXPORT_XCODE_VERSION": xcode or "unknown",
        "FLYOVER_EXPORT_SIMULATOR_DEVICE": "iPhone 17",
        "FLYOVER_EXPORT_SIMULATOR_OS": "27.2",
    }


def record_capture(
    request: ExportRequest,
    workspace: Path,
    metadata: dict[str, str],
    *,
    prepared: bool = False,
) -> None:
    """Record into a fresh, private directory. A passing test alone can mean no output."""
    run_capture_process(
        [
            os.environ.get("FLYOVER_CAPTURE_RUNNER", str(workspace / "test")),
            "--flyover-record",
            request.app.test_identifier,
            *(["--no-generate", "--skip-architecture"] if prepared else []),
        ],
        environment={
            **os.environ,
            **metadata,
            "FLYOVER_EXPORT_GENERATED_AT": datetime.now(timezone.utc).strftime(
                "%Y-%m-%dT%H:%M:%SZ"
            ),
            "FLYOVER_EXPORT_DIRECTORY": str(request.destination),
            "FLYOVER_EXPORT_PROFILES": ",".join(request.profiles),
        },
    )


def export_atlas(request: ExportRequest, workspace: Path, *, viewer: bool) -> None:
    validate_destination(request.destination, replace=viewer)
    metadata = build_environment(workspace, request.destination)
    started = time.monotonic()
    with AtlasPublication(request.destination, replace=viewer) as publication:
        staging = publication.staging
        print(
            f"==> Recording {len(request.profiles)} profile(s) to {request.destination}",
            flush=True,
        )
        record_capture(
            ExportRequest(staging, request.profiles, request.app), workspace, metadata
        )
        validate_recording(
            staging,
            app_id=request.app.app_id,
            commit=metadata["FLYOVER_EXPORT_COMMIT"],
            dirty=metadata["FLYOVER_EXPORT_DIRTY"] == "true",
            profiles=request.profiles,
        )
        if viewer:
            builder = os.environ.get("FLYOVER_WEB_BUILD_RUNNER")
            if builder:
                run_capture_process([builder, str(staging)])
            else:
                from Tools.Flyover.flyover_site import build_shell

                build_shell(staging)
            require_exact_files(validate_artifact(staging, require_marker=False))
        publication.publish()
    print_summary(request.destination, int(time.monotonic() - started), viewer=viewer)


def print_summary(destination: Path, elapsed: int, *, viewer: bool) -> None:
    operation = "export" if viewer else "capture"
    manifest = json.loads((destination / "manifest.json").read_text())
    size = sum(path.stat().st_size for path in destination.rglob("*") if path.is_file())
    print(
        f"Flyover {operation} complete: {len(manifest['screens'])} screens, "
        f"{sum(len(screen['variants']) for screen in manifest['screens'])} states, "
        f"{len(manifest['profiles'])} profiles, {len(manifest['images'])} images, "
        f"{size} bytes in {elapsed}s"
    )
    print(destination)
