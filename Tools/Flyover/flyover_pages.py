"""Compose the latest complete Flyover bundle into the shared Pages deployment."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import sys

from Tools.repository import repository_root
from Tools.Flyover.flyover_apps import load_apps
from Tools.Flyover.flyover_bundle import MAX_BYTES, unpack_bundle
from Tools.Flyover.flyover_manifest import validate_artifact
from Tools.Flyover.flyover_directory import write_directory
from Tools.Flyover.flyover_render import render, version_images


def latest_release(releases: list[dict]) -> dict | None:
    candidates = []
    for release in releases:
        match = re.fullmatch(
            r"flyover-atlas-([1-9][0-9]*)-([1-9][0-9]*)", release.get("tag_name", "")
        )
        if match and not release.get("draft", True):
            candidates.append((int(match[1]), int(match[2]), release))
    return max(candidates, key=lambda item: item[:2])[2] if candidates else None


def compose(output: Path, repository: str) -> str | None:
    if not (output / "apps/index.html").is_file() or (output / "flyover").exists():
        raise ValueError("Flyover requires a fresh, complete install-site output")
    pages = json.loads(
        subprocess.check_output(
            ["gh", "api", f"repos/{repository}/releases", "--paginate", "--slurp"],
            text=True,
        )
    )
    release = latest_release([release for page in pages for release in page])
    destination = output / "flyover"
    with tempfile.TemporaryDirectory(prefix="flyover-pages-") as temporary:
        root = Path(temporary)
        extracted = root / "extracted"
        extracted.mkdir()
        published_apps = []
        if release is not None:
            assets = [
                asset for asset in release["assets"] if asset["name"] == "atlases.zip"
            ]
            if (
                len(assets) != 1
                or not 0 < assets[0]["size"] <= MAX_BYTES
                or not re.fullmatch(r"sha256:[0-9a-f]{64}", assets[0].get("digest", ""))
            ):
                raise ValueError(
                    "The Flyover release needs one bounded, digest-verified atlas bundle"
                )
            subprocess.run(
                [
                    "gh",
                    "release",
                    "download",
                    release["tag_name"],
                    "--repo",
                    repository,
                    "--pattern",
                    "atlases.zip",
                    "--dir",
                    str(root),
                ],
                check=True,
            )
            archive = root / "atlases.zip"
            if archive.stat().st_size != assets[0]["size"]:
                raise ValueError("Flyover release size mismatch")
            with archive.open("rb") as stream:
                digest = hashlib.sha256()
                while chunk := stream.read(1024 * 1024):
                    digest.update(chunk)
            if "sha256:" + digest.hexdigest() != assets[0]["digest"]:
                raise ValueError("Flyover release digest mismatch")
            receipt = unpack_bundle(archive, extracted, release["target_commitish"])
            published_apps = receipt["apps"]
        registered = {app.app_id for app in load_apps()}
        destination.mkdir()
        sites = {}
        for app in published_apps:
            if app["id"] in registered:
                shutil.copytree(extracted / app["id"], destination / app["id"])
                version_images(validate_artifact(destination / app["id"]))
                validate_artifact(destination / app["id"])
                sites[app["id"]] = app["title"]
        write_directory(destination, sites)
        if (
            sum(path.stat().st_size for path in output.rglob("*") if path.is_file())
            > 1_000_000_000
        ):
            raise ValueError("Combined Pages site exceeds the 1 GB publication budget")
    return release["tag_name"] if release is not None else None


def main(arguments=None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    arguments = sys.argv[1:] if arguments is None else arguments
    if arguments[:1] == ["render"]:
        parser.add_argument("--app", required=True)
        parser.add_argument("--input", required=True, type=Path)
        parser.add_argument("--output", required=True, type=Path)
        args = parser.parse_args(arguments[1:])
        viewer = subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=repository_root(__file__), text=True
        ).strip()
        print(json.dumps(render(args.app, args.input, args.output, viewer=viewer)))
        return
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(arguments)
    tag = compose(args.output, os.environ["GITHUB_REPOSITORY"])
    if tag is not None and "GITHUB_OUTPUT" in os.environ:
        with open(os.environ["GITHUB_OUTPUT"], "a") as stream:
            stream.write(f"release={tag}\n")


if __name__ == "__main__":
    main()
