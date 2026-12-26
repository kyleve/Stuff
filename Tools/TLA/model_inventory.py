"""Validate complete local TLA+ concerns and resolve the model root for pinned reviews."""

from __future__ import annotations

import re
from pathlib import Path
import stat
import subprocess
import sys

from Tools.TLA.tla_check import TlaCheckError, load_manifest


TLA_ROOT = "Specifications/Where/"
# Reviews may refer to a revision before the specifications moved.
TLA_ROOTS = (TLA_ROOT, "Where/Specifications/")
SPEC_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]*")
INPUT = re.compile(r"manifest\.json|[A-Za-z0-9_][A-Za-z0-9_.-]*\.(?:tla|cfg)")


def _git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args],
        cwd=root,
        stderr=subprocess.PIPE,
        timeout=15,
    )


def model_root(root: Path, head: str | None) -> str:
    """Resolve a single layout from the requested tree, even in a sparse checkout."""
    if head is not None and not re.fullmatch("[a-f0-9]{40}", head):
        raise ValueError("Expected the pinned model revision")
    found = []
    for prefix in TLA_ROOTS:
        directory = Path()
        for part in Path(prefix).parts:
            directory /= part
            if head:
                record = _git(root, "ls-tree", "-z", head, "--", directory.as_posix())
                if not record:
                    break
                safe = record.startswith(b"040000 tree ")
            else:
                try:
                    safe = stat.S_ISDIR((root / directory).lstat().st_mode)
                except FileNotFoundError:
                    break
            if not safe:
                raise ValueError(f"Unsafe model directory {directory}")
        else:
            found.append(prefix)
    if len(found) > 1:
        raise ValueError("Ambiguous model inventory under both specification roots")
    if not head and found and found[0] != TLA_ROOT:
        raise ValueError(f"Missing current specification root {TLA_ROOT}")
    return found[0] if found else TLA_ROOT


def _documentation(path: Path, mode: int) -> bool:
    return (
        stat.S_ISREG(mode)
        and not mode & 0o111
        and path.suffix.lower() in (".md", ".markdown")
    )


def _validate(directory: Path, name: str) -> None:
    if not SPEC_NAME.fullmatch(name):
        raise ValueError(f"Unsafe model name {name!r}")
    folder = directory / name
    if not stat.S_ISDIR(folder.lstat().st_mode):
        raise ValueError(f"Unsafe model directory {folder}")
    files = set()
    for path in folder.iterdir():
        mode = path.lstat().st_mode
        if _documentation(path, mode):
            continue
        if not stat.S_ISREG(mode) or mode & 0o111 or not INPUT.fullmatch(path.name):
            raise ValueError(f"Unsafe model input {path}")
        files.add(path.name)
    manifest = folder / "manifest.json"
    if "manifest.json" not in files:
        raise ValueError(f"Missing {manifest}")
    try:
        spec = load_manifest(manifest)
    except (TlaCheckError, ValueError) as error:
        raise ValueError(f"Invalid {manifest}: {error}") from error
    if spec.module not in files or not spec.module.endswith(".tla"):
        raise ValueError(f"Invalid or missing module in {manifest}")
    for case in spec.cases:
        # Case names also become state and log paths in the runner.
        if not SPEC_NAME.fullmatch(case.name):
            raise ValueError(f"Unsafe case name in {manifest}")
        if case.config not in files or not case.config.endswith(".cfg"):
            raise ValueError(f"Invalid or missing config in {manifest}")


def validate_models(root: Path, names: list[str]) -> list[str]:
    directory = root / model_root(root, None)
    if not names:
        names = sorted(
            path.name
            for path in directory.iterdir()
            if not _documentation(path, path.lstat().st_mode)
        )
        if not names:
            raise ValueError(f"No specs found under {directory}")
    for name in names:
        _validate(directory, name)
    return names


if __name__ == "__main__":
    try:
        models = validate_models(Path.cwd(), sys.argv[1:])
        if not sys.argv[1:]:
            for model in models:
                print(model)
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
