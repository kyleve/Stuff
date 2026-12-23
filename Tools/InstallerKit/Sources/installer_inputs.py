"""Inputs shared by installer rendering, native snapshots and archive planning."""

from __future__ import annotations

import json
import os
from pathlib import Path, PurePosixPath
import subprocess

from Tools.InstallerKit.Sources.installer_apps import registered_presentations
from Tools.repository import INSTALLER_WORKSPACE


INSTALLER_SITE = INSTALLER_WORKSPACE.as_posix() + "/"
INSTALLER_HTML = "installer HTML"


def installer_web_input(path: str, scopes) -> bool:
    """Share renderer dependencies between snapshots, their cache and CI."""
    scope = scopes.get(path) if scopes else None
    # Without a reader graph, keep the entire renderer as a possible input.
    return scope == INSTALLER_HTML or (
        path.startswith(INSTALLER_SITE)
        and scope not in ("documentation", f"site {INSTALLER_WORKSPACE}")
    )


CATALOG_FIXTURES = "Tools/InstallerKit/Tests/Fixtures/installer_update_fixtures.py"

# These inputs generate ToolsSnapshotTests' HTML through the production Astro site.
# Other unowned tools conservatively select everything.
SITE_INPUTS = (
    "Tools/InstallerKit/Sources/installer_update_site.py",
    "Tools/InstallerKit/Sources/installer_site_data.py",
    "Tools/Web/Sources/astro_site.py",
    CATALOG_FIXTURES,
    "Tools/Tests/Fixtures/installer_update_site_snapshots.py",
    "package.json",
    "package-lock.json",
)


def installer_input(path: str, artwork, scopes=None) -> bool:
    """Both native snapshots and the web worker consume generated site inputs."""
    return (
        path in (artwork or ())
        or path in SITE_INPUTS
        or installer_web_input(path, scopes)
    )


def registered_artwork(root: Path, head: str | None = None) -> set[str]:
    registry = ".github/installer-apps.json"
    if head:
        data = subprocess.check_output(
            ["git", "cat-file", "blob", f"{head}:{registry}"],
            cwd=root,
            stderr=subprocess.PIPE,
        )
    else:
        source = root / registry
        if source.resolve() != source:
            raise ValueError("installer registry uses a symbolic link")
        data = source.read_bytes()
    sites = registered_presentations(json.loads(data))
    artwork = set()
    for site in sites.values():
        for path in (site.icon, site.dark_icon):
            if path:
                if path != PurePosixPath(path).as_posix() or (
                    not head and (root / path).resolve() != root / path
                ):
                    raise ValueError(f"unsafe installer artwork path: {path}")
                artwork.add(path)
    if head and artwork:
        # A link (including a linked parent) can move the real image outside
        # its registered path. Inspect the pinned objects, even for replays
        # where the current checkout contains completely different artwork.
        tree = subprocess.check_output(
            [
                "git",
                "--literal-pathspecs",
                "ls-tree",
                "-z",
                head,
                "--",
                *sorted(artwork),
            ],
            cwd=root,
            stderr=subprocess.PIPE,
        )
        files = {
            os.fsdecode(record.split(b"\t", 1)[1])
            for record in tree.split(b"\0")
            if record.startswith(b"100644 blob ")
        }
        if files != artwork:
            raise ValueError("missing or unsafe registered artwork")
    return artwork
