"""Locate the checkout that owns a tool without assuming its directory depth."""

from pathlib import Path


APP_PROJECT_MANIFEST = Path("Apps/Project.swift")
TEST_PROJECT_MANIFEST = Path("Tests/Project.swift")
TEST_SUITES = Path("Tuist/ProjectDescriptionHelpers/TestSuites.swift")
PROJECT_MANIFESTS = (APP_PROJECT_MANIFEST, TEST_PROJECT_MANIFEST)


def repository_root(source_file):
    """Find the nearest checkout, including a linked worktree's .git file."""
    for directory in Path(source_file).resolve().parents:
        marker = directory / ".git"
        if marker.is_dir() or marker.is_file():
            return directory
    raise FileNotFoundError(f"Cannot find a Git checkout containing {source_file}")
