"""Locate the checkout that owns a tool without assuming its directory depth."""

from pathlib import Path


INSTALLER_WORKSPACE = Path("Web/InstallerKit")
FLYOVER_WORKSPACE = Path("Web/Flyover")
MOSAIC_WORKSPACE = Path("Web/SubwayMosaic")

APP_PROJECT_MANIFEST = Path("Apps/Project.swift")
TEST_PROJECT_MANIFEST = Path("Tests/Project.swift")
TEST_SUITES = Path("Tuist/ProjectDescriptionHelpers/TestSuites.swift")
PROJECT_MANIFESTS = (APP_PROJECT_MANIFEST, TEST_PROJECT_MANIFEST)


def workspace_test(path):
    """A top-level test entry point may be private to the site tests."""
    parts = path.split("/")
    return (
        len(parts) == 4
        and parts[0] == "Web"
        and parts[2] == "tests"
        and parts[3].endswith(".test.ts")
    )


def workspace_guidance(path):
    """Only consider instructions at the workspace root, outside assets or tests."""
    parts = path.split("/")
    return (
        len(parts) == 3
        and parts[0] == "Web"
        and parts[2] in {"AGENTS.md", "AGENTS.override.md"}
    )


def repository_root(source_file):
    """Find the nearest checkout, including a linked worktree's .git file."""
    for directory in Path(source_file).resolve().parents:
        marker = directory / ".git"
        if marker.is_dir() or marker.is_file():
            return directory
    raise FileNotFoundError(f"Cannot find a Git checkout containing {source_file}")


def test_group(path):
    """Map a checkout-relative test path to its group without importing any tests."""
    path = Path(path)
    if not (path.match("test_*.py") or path.match("*_test.rb")):
        return None
    parts = path.parts
    if {"fixtures", "vendor", "node_modules", ".build", ".venv"}.intersection(
        part.lower() for part in parts
    ):
        return None
    if parts[:2] == ("Tools", "Tests"):
        return "Shared"
    if len(parts) >= 4 and parts[0] == "Tools" and parts[2] == "Tests":
        return parts[1]
    # Product command tests use the ordinary tool environment. Other tests in
    # the same product can require a GIS environment or a separate host runner.
    if parts[0] == "Apple":
        for index in range(2, len(parts) - 3):
            if parts[index : index + 3] == ("Tools", "Tests", "Commands"):
                return parts[index - 1]
    return None
