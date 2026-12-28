"""Fetch trusted captures or render one local viewer."""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess

from Tools.repository import repository_root


def fetch(output: Path, github) -> None:
    from Tools.Flyover.flyover_apps import load_apps
    from Tools.Flyover.flyover_releases import latest_by_app

    latest = latest_by_app(github.releases())
    output.mkdir(parents=True)
    selection = {}
    for app in load_apps():
        release = latest.get(app.app_id)
        if release is None:
            selection[app.app_id] = None
            continue
        capture = release.capture
        github.check_tag(capture.tag, capture.commit)
        directory = output / app.app_id
        directory.mkdir()
        asset = github.download(release, directory / "capture.zip")
        (directory / "capture.json").write_text(
            json.dumps(
                {
                    "tag": capture.tag,
                    "title": app.title,
                    "size": asset.size,
                    "digest": asset.digest,
                }
            )
        )
        selection[app.app_id] = capture.tag
    # The selection exists only after every lookup and download has succeeded.
    (output / "captures.json").write_text(json.dumps(selection))


def main(arguments=None) -> None:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("fetch").add_argument("--output", type=Path, required=True)
    viewer = commands.add_parser("render", allow_abbrev=False)
    viewer.add_argument("--app", required=True)
    viewer.add_argument("--input", type=Path, required=True)
    viewer.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(arguments)
    if args.command == "fetch":
        from Tools.Flyover.flyover_releases import GitHub

        fetch(args.output, GitHub(os.environ["GITHUB_REPOSITORY"]))
        return
    from Tools.Flyover.flyover_render import CaptureInput, render

    revision = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=repository_root(__file__), text=True
    ).strip()
    source = CaptureInput.read(args.app, args.input)
    print(json.dumps(render(source, args.output, viewer=revision)))


if __name__ == "__main__":
    main()
