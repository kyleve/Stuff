"""Fetch trusted captures, render one local viewer, or include every site in Pages."""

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


def include(source: Path, output: Path, records: Path, *, viewer: str) -> dict:
    """The combined workflow owns the directory and final size check."""
    from Tools.Flyover.flyover_apps import load_apps
    from Tools.Flyover.flyover_directory import write_directory
    from Tools.Flyover.flyover_releases import checked_selection
    from Tools.Flyover.flyover_render import render

    if not (output / "apps/index.html").is_file():
        raise ValueError("Expected an install site before combining Pages outputs")
    titles = {app.app_id: app.title for app in load_apps()}
    selection = json.loads((source / "captures.json").read_text())
    present = checked_selection(selection, set(titles))
    destination = output / "flyover"
    destination.mkdir()
    records.mkdir(parents=True)
    included = {}
    for app_id, tag in present.items():
        record = render(app_id, source / app_id, destination / app_id, viewer=viewer)
        if record["tag"] != tag or record["title"] != titles[app_id]:
            raise ValueError("Rendered Flyover site differs from the selected release")
        (records / f"{app_id}.json").write_text(json.dumps(record))
        included[app_id] = titles[app_id]
    write_directory(destination, included)
    if (
        sum(path.stat().st_size for path in output.rglob("*") if path.is_file())
        > 1_000_000_000
    ):
        raise ValueError("Combined Pages site exceeds the 1 GB publication budget")
    return selection


def main(arguments=None) -> None:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("fetch").add_argument("--output", type=Path, required=True)
    for name in ("render", "include"):
        command = commands.add_parser(name)
        command.add_argument("--input", type=Path, required=True)
        command.add_argument("--output", type=Path, required=True)
        if name == "render":
            command.add_argument("--app", required=True)
        else:
            command.add_argument("--records", type=Path, required=True)
    args = parser.parse_args(arguments)
    if args.command == "fetch":
        from Tools.Flyover.flyover_releases import GitHub

        fetch(args.output, GitHub(os.environ["GITHUB_REPOSITORY"]))
        return
    viewer = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=repository_root(__file__), text=True
    ).strip()
    if args.command == "render":
        from Tools.Flyover.flyover_render import render

        print(json.dumps(render(args.app, args.input, args.output, viewer=viewer)))
        return
    selection = include(args.input, args.output, args.records, viewer=viewer)
    if "GITHUB_OUTPUT" in os.environ:
        with open(os.environ["GITHUB_OUTPUT"], "a") as stream:
            print(f"captures={json.dumps(selection)}", file=stream)
            print(f"has-captures={json.dumps(any(selection.values()))}", file=stream)


if __name__ == "__main__":
    main()
