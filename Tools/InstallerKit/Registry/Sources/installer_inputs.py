"""Inputs shared by installer rendering, native snapshots and archive planning."""

from __future__ import annotations

import hashlib
import json
import os
import platform
import sys
from pathlib import Path, PurePosixPath

from Tools.InstallerKit.Registry.Sources.installer_apps import registered_presentations
from Tools.repository import ASTRO_LAUNCHERS, INSTALLER_WORKSPACE, TEST_PROJECT_MANIFEST


INSTALLER_SITE = INSTALLER_WORKSPACE.as_posix() + "/"
CATALOG_ENV = "INSTALLER_SITE_DATA"
CATALOG_READER = INSTALLER_SITE + "src/site-input.mjs"
INSTALLER_HTML = "installer HTML"
SNAPSHOT_BUILDER = "Tools/Tests/Fixtures/installer_update_site_snapshots.py"
FIXTURE_ENVIRONMENT = (
    ".circleci/installer_snapshot_fixture.py",
    ".circleci/continue.yml",
    ".github/installer-apps.json",
    ".mise.toml",
    ".npmrc",
    ".python-version",
    ".xcode-version",
    ".xcode-build-version",
    "package-lock.json",
    "npm-shrinkwrap.json",
    TEST_PROJECT_MANIFEST.as_posix(),
)


def fixture_sources(paths):
    """Non-import inputs to the offline renderer, including npm's shared resolution."""
    for path in paths:
        if (
            path in FIXTURE_ENVIRONMENT
            or path == "package.json"
            or path.endswith("/package.json")
        ):
            yield path


def fixture_digest(paths, read):
    """Keep the same key format for the preview and the real fixture cache."""
    runtime = (
        sys.implementation.name,
        platform.python_version(),
        sys.platform,
        platform.release(),
        platform.machine(),
    )
    digest = hashlib.sha256(json.dumps(runtime).encode())
    for relative in sorted(map(Path, paths)):
        digest.update(os.fsencode(relative) + b"\0")
        digest.update(hashlib.sha256(read(relative.as_posix())).digest())
    return digest.hexdigest()


def installer_web_input(path: str, scopes) -> bool:
    """Share renderer dependencies between snapshots, their cache and CI."""
    scope = scopes.get(path) if scopes else None
    # Without a reader graph, keep the entire renderer as a possible input.
    return scope == INSTALLER_HTML or (
        path.startswith(INSTALLER_SITE)
        and scope not in ("documentation", f"site {INSTALLER_WORKSPACE}")
    )


# These inputs generate ToolsSnapshotTests' HTML through the production Astro site.
# Other unowned tools conservatively select everything.
SITE_INPUTS = (
    "Tools/InstallerKit/Website/Sources/installer_update_site.py",
    "Tools/InstallerKit/Website/Sources/installer_site_data.py",
    "Tools/InstallerKit/Website/Fixtures/installer_update_fixtures.py",
    *ASTRO_LAUNCHERS,
    # Preserve renderer inputs on both sides of a move.
    "Tools/InstallerKit/Sources/installer_update_site.py",
    "Tools/InstallerKit/Sources/installer_site_data.py",
    "Tools/InstallerKit/Fixtures/installer_update_fixtures.py",
    # A comparison can still include the catalog before it moved out of Tests.
    "Tools/InstallerKit/Tests/Fixtures/installer_update_fixtures.py",
    SNAPSHOT_BUILDER,
    "package.json",
    "package-lock.json",
)


# These inputs also validate signed builds. An HTML dependency alone cannot
# prove that a main archive is unaffected.
CATALOG_INPUTS = (
    "Tools/InstallerKit/Catalog/Sources/installer_catalog.py",
    "Tools/InstallerKit/Catalog/Sources/installer_installation.py",
    "Tools/InstallerKit/Sources/installer_installation.py",
    "Tools/InstallerKit/Sources/installer_update_feed.py",
    "Tools/InstallerKit/Sources/github_releases.py",
)


def site_only_input(path: str, scopes=None) -> bool:
    return path in SITE_INPUTS or installer_web_input(path, scopes)


def installer_input(path: str, artwork, scopes=None) -> bool:
    """Both native snapshots and the web worker consume generated site inputs."""
    return (
        path in (artwork or ())
        or path in CATALOG_INPUTS
        or site_only_input(path, scopes)
    )


def registered_artwork(root: Path, *, tree=None) -> set[str]:
    registry = ".github/installer-apps.json"
    if tree is None:
        source = root / registry
        if source.resolve() != source:
            raise ValueError("installer registry uses a symbolic link")
        data = source.read_bytes()
    else:
        data = tree.read(registry)
    return artwork_paths(
        root, registered_presentations(json.loads(data)).values(), tree=tree
    )


def artwork_paths(root, presentations, *, tree=None):
    artwork = set()
    for site in presentations:
        for path in (site.icon, site.dark_icon):
            if not path:
                continue
            # A linked parent also hides the real file from the registered path.
            regular = (
                (root / path).resolve() == root / path
                if tree is None
                else tree.modes.get(path) == "100644"
            )
            if path != PurePosixPath(path).as_posix() or not regular:
                raise ValueError(f"missing or unsafe registered artwork: {path}")
            artwork.add(path)
    return artwork
