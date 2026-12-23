"""Shared checkout paths, workspace registrations, and Git comparisons."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess


INSTALLER_WORKSPACE = Path("Web/InstallerKit")
FLYOVER_WORKSPACE = Path("Web/Flyover")
MOSAIC_WORKSPACE = Path("Web/SubwayMosaic")

APP_PROJECT_MANIFEST = Path("Apps/Project.swift")
TEST_PROJECT_MANIFEST = Path("Tests/Project.swift")
TEST_SUITES = Path("Tuist/ProjectDescriptionHelpers/TestSuites.swift")
PROJECT_MANIFESTS = (APP_PROJECT_MANIFEST, TEST_PROJECT_MANIFEST)

DOCUMENTATION_SUFFIXES = {".md", ".markdown"}
# Markdown here can be rendered content or a test/build input.
INPUT_DIRECTORIES = {"resources", "fixtures", "__snapshots__", "src", "public"}


def documentation_path(path: str) -> bool:
    """Recognize documentation by location. A known reader can still require checks."""
    file = PurePosixPath(path)
    return path.startswith("Plans/") or (
        file.suffix.lower() in DOCUMENTATION_SUFFIXES
        and not any(part.lower() in INPUT_DIRECTORIES for part in file.parts[:-1])
        and not re.match(r"Web/[^/]+/tests/", path)
    )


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


def checkout_reader(root):
    def read(path):
        file = root / path
        if file.resolve() != file.absolute() or not file.is_file():
            raise ValueError(f"Invalid workspace input: {path}")
        return file.read_text(encoding="utf-8")

    return read


def web_workspaces(read):
    result = {}
    roots = json.loads(read("package.json"))["workspaces"]
    if not isinstance(roots, list):
        raise ValueError("Expected literal workspace paths")
    for path in roots:
        if not isinstance(path, str) or not re.fullmatch(r"Web/[A-Za-z0-9_-]+", path):
            raise ValueError("Invalid workspace root")
        data = json.loads(read(path + "/package.json"))
        name = data["name"]
        if (
            not isinstance(name, str)
            or name in result
            or not isinstance(data.get("scripts", {}), dict)
        ):
            raise ValueError(f"Invalid workspace {name}")
        result[name] = {"scripts": {}, **data, "path": path}
    return result


_RAW_DIFF = (
    "diff",
    "--raw",
    "-z",
    "--no-renames",
    "--no-ext-diff",
    "--no-textconv",
)


def raw_diff(root, revisions, *paths):
    return subprocess.check_output(
        ["git", *_RAW_DIFF, revisions, "--", *paths],
        cwd=root,
        stderr=subprocess.PIPE,
        timeout=60,
    )


def raw_changes(raw_diff: bytes) -> Iterator[tuple[str, tuple[bytes, bytes]]]:
    """Decode git diff --raw -z --no-renames without losing either file mode."""
    fields = raw_diff.split(b"\0")
    if fields.pop() != b"" or len(fields) % 2:
        raise ValueError("Incomplete Git diff")
    for index in range(0, len(fields), 2):
        metadata = fields[index].split()
        if (
            len(metadata) != 5
            or not metadata[0].startswith(b":")
            or metadata[4] not in (b"A", b"M", b"D", b"T")
            or not fields[index + 1]
        ):
            raise ValueError("Unexpected Git diff record")
        old, new = metadata[0][1:], metadata[1]
        if (old == b"000000") != (metadata[4] == b"A") or (new == b"000000") != (
            metadata[4] == b"D"
        ):
            raise ValueError("Inconsistent Git diff modes")
        yield os.fsdecode(fields[index + 1]), (old, new)


def regular_modes(modes: Iterable[bytes]) -> bool:
    # A deletion or mode change can remove an executable, symlink or submodule.
    return all(mode in (b"000000", b"100644") for mode in modes)


def _git_revision(root, *args):
    revision = subprocess.check_output(
        ["git", *args], cwd=root, text=True, stderr=subprocess.PIPE, timeout=30
    ).strip()
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Missing or ambiguous revision")
    return revision


def merge_base(root, base, head):
    """Require a single common base for a pinned comparison."""
    return _git_revision(root, "merge-base", "--all", base, head)


def merge_tree(root, base, head):
    """Read a prospective merge without checking it out or moving a branch."""
    return _git_revision(root, "merge-tree", "--write-tree", base, head)


def git_changes(
    root: Path, base: str, head: str | None, *, timeout: float | None = None
) -> tuple[dict[str, bool], dict, str]:
    """Read changes from the merge base, including local edits for an unpinned head."""

    def git(*arguments: str) -> bytes:
        return subprocess.run(
            ["git", *arguments],
            cwd=root,
            capture_output=True,
            check=True,
            timeout=timeout,
        ).stdout

    comparison = {
        "base": base,
        "head": head or "HEAD",
        "includes_local_changes": head is None,
    }
    try:
        # Resolve refs first so callers cannot supply diff flags.
        head_sha = (
            git(
                "rev-parse",
                "--verify",
                "--end-of-options",
                (head or "HEAD") + "^{commit}",
            )
            .decode()
            .strip()
        )
        # A shallow checkout can still resolve the requested head even when
        # it lacks the merge base. Keep that identity for conservative callers.
        comparison["head_commit"] = head_sha
        base_sha = (
            git("rev-parse", "--verify", "--end-of-options", base + "^{commit}")
            .decode()
            .strip()
        )
        common_base = git("merge-base", base_sha, head_sha).decode().strip()
        comparison.update(base_commit=base_sha, merge_base=common_base)
        records = [git(*_RAW_DIFF, common_base, head_sha, "--")]
        changes = {}
        if head is None:
            # A staged executable may have been made regular again on disk.
            # Preserve the least safe mode across all three comparisons.
            records.extend(
                (git(*_RAW_DIFF, "--cached", head_sha, "--"), git(*_RAW_DIFF, "--"))
            )
            others = git("ls-files", "--others", "--exclude-standard", "-z").split(
                b"\0"
            )
            if others.pop():
                raise ValueError("incomplete Git paths")
            for value in others:
                path = os.fsdecode(value)
                mode = (root / path).lstat().st_mode
                changes[path] = stat.S_ISREG(mode) and not (mode & 0o111)
        observed_modes = {}
        for raw in records:
            for path, modes in raw_changes(raw):
                observed_modes.setdefault(path, set()).update(modes)
                changes[path] = changes.get(path, True) and regular_modes(modes)
        # --no-renames gives both paths of a move a missing side. Keep that
        # evidence even if a later index or working-tree edit restores the mode.
        executable_edits = sorted(
            path for path, modes in observed_modes.items() if modes == {b"100755"}
        )
        if executable_edits:
            comparison["executable_edits"] = executable_edits
        return changes, comparison, ""
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return (
            {},
            comparison,
            f"Git comparison unavailable ({type(error).__name__})",
        )
