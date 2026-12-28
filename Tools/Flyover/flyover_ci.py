"""One unsigned Mac prepares the workspace once and records each app separately."""

import argparse
from contextlib import ExitStack
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from Tools.Flyover.flyover_apps import FlyoverApp, load_apps
from Tools.Flyover.flyover_bundle import Capture, pack_capture
from Tools.Flyover.flyover_export import (
    ExportRequest,
    Interrupted,
    build_environment,
    interruption_handling,
    record_capture,
)
from Tools.Flyover.flyover_schema_values import DEFAULT_PROFILES
from Tools.process_group import UnconfirmedStop
from Tools.repository import repository_root


def _record_app(
    app: FlyoverApp, workspace: Path, metadata: dict[str, str], output: Path
) -> None:
    capture = Capture(app.app_id, metadata["FLYOVER_EXPORT_COMMIT"])
    for attempt in range(1, 4):
        print(f"Recording {app.app_id}, attempt {attempt} of 3", flush=True)
        with ExitStack() as cleanup:
            root = Path(tempfile.mkdtemp(dir=output.parent))
            cleanup.callback(shutil.rmtree, root)
            recording = root / "recording"
            recording.mkdir()
            request = ExportRequest(recording, DEFAULT_PROFILES, app)
            try:
                record_capture(request, workspace, metadata, prepared=True)
            except UnconfirmedStop:
                cleanup.pop_all()
                print(f"Retained Flyover staging at {root}", file=sys.stderr)
                raise
            except subprocess.CalledProcessError as error:
                # Even a complete render can be followed by a failing test command.
                if attempt == 3:
                    raise
                print(
                    f"{app.app_id} test exited {error.returncode}. Discarding this attempt.",
                    flush=True,
                )
                continue

            # Validation and packaging are final. Never recapture to repair either one.
            archive = root / "capture.zip"
            pack_capture(recording, archive, capture)
            destination = output / app.app_id
            destination.mkdir()
            archive.rename(destination / archive.name)
            return


def build(output: Path, sha: str) -> None:
    # The hosted test resolves paths in its simulator container. Python 3.9
    # preserves a relative parent when creating the attempt directory.
    output = output.absolute()
    workspace = repository_root(__file__)
    metadata = build_environment(workspace, output)
    if (
        metadata["FLYOVER_EXPORT_COMMIT"] != sha
        or metadata["FLYOVER_EXPORT_DIRTY"] != "false"
    ):
        raise ValueError(
            "CircleCI checkout differs from the requested clean main commit"
        )
    apps = load_apps()
    output.mkdir(parents=True)
    completed = 0
    for app in apps:
        try:
            _record_app(app, workspace, metadata, output)
        except Exception as error:
            print(f"Failed Flyover capture for {app.app_id}: {error}", file=sys.stderr)
        else:
            completed += 1
    # The controller diagnoses missing app IDs and publishes valid siblings.
    if completed == 0:
        raise ValueError("No Flyover recording succeeded")


def main(arguments=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--artifacts", required=True, type=Path)
    args = parser.parse_args(arguments)
    try:
        with interruption_handling():
            build(args.artifacts, os.environ["FLYOVER_SOURCE_SHA"])
    except Interrupted as error:
        return 128 + error.number
    return 0


if __name__ == "__main__":
    sys.exit(main())
