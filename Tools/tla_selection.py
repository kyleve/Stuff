"""Select and validate complete TLA+ concerns from a checkout or a pinned Git tree."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
import json
import os
from pathlib import Path
import re
import stat
import subprocess

if __package__:
    from .ci_paths import TLA_ROOT, TLA_SPEC_NAME, documentation_path, where_tla_spec
    from .tla_check import TlaCheckError, parse_manifest
else:
    from ci_paths import TLA_ROOT, TLA_SPEC_NAME, documentation_path, where_tla_spec
    from tla_check import TlaCheckError, parse_manifest


CHECKER_INPUTS = {"tla-check", "Tools/tla_check.py", "Tools/tla_selection.py"}


def _git(root: Path, *args: str) -> bytes:
    return subprocess.check_output(
        ["git", *args], cwd=root, stderr=subprocess.PIPE, timeout=15
    )


def _checkout_files(root: Path) -> Iterator[tuple[str, bool]]:
    # The runner copies every sibling, including files the diff didn't touch.
    # Inspect each component before descending, including the spec root itself.
    directory = root
    for part in Path(TLA_ROOT).parts:
        directory /= part
        try:
            mode = directory.lstat().st_mode
        except FileNotFoundError:
            return
        if not stat.S_ISDIR(mode):
            raise ValueError(f"Unsafe model directory {directory}")
    for entry in directory.iterdir():
        files = (entry,)
        if stat.S_ISDIR(entry.lstat().st_mode):
            files = entry.iterdir()
        for child in files:
            mode = child.lstat().st_mode
            yield (
                child.relative_to(root).as_posix(),
                stat.S_ISREG(mode) and not (mode & 0o111),
            )


def _tree_files(root: Path, head: str) -> Iterator[tuple[str, bool]]:
    if not re.fullmatch("[a-f0-9]{40}", head):
        raise ValueError("Expected the pinned model revision")
    # A sparse checkout can omit the entire tree. Query Git, including the
    # parent, so replacing a directory with a link cannot look like deletion.
    parent = Path(TLA_ROOT).parent.as_posix()
    entry = _git(root, "ls-tree", "-z", head, "--", parent)
    if entry and not entry.startswith(b"040000 tree "):
        raise ValueError(f"Unsafe model directory {parent}")
    tree = _git(root, "ls-tree", "-rz", head, "--", TLA_ROOT.rstrip("/"))
    for record in tree.split(b"\0"):
        if record:
            metadata, path = record.split(b"\t", 1)
            yield os.fsdecode(path), metadata.startswith(b"100644 blob ")


def _non_model_input(path: str, regular: bool) -> bool:
    # Ownership declarations are validated separately on both revisions.
    # A symlink or executable in the model directory is still an unsafe sibling.
    if not regular:
        return False
    relative = path.removeprefix(TLA_ROOT)
    return documentation_path(path) or (
        path.startswith(TLA_ROOT)
        and relative.count("/") <= 1
        and relative.rpartition("/")[2] == ".ciconfig"
    )


def _inventory(root: Path, head: str | None) -> dict[str, dict[str, bool]]:
    files = _tree_files(root, head) if head else _checkout_files(root)
    inventory: dict[str, dict[str, bool]] = {}
    for path, regular in files:
        if not path.startswith(TLA_ROOT):
            raise ValueError(f"Unsafe model directory {path!r}")
        name, _, filename = path.removeprefix(TLA_ROOT).partition("/")
        if _non_model_input(path, regular):
            continue
        inventory.setdefault(name, {})[filename] = regular
    return inventory


def _validate(root: Path, head: str | None, name: str, files: dict[str, bool]) -> None:
    if not TLA_SPEC_NAME.fullmatch(name):
        raise ValueError(f"Unsafe model name {name!r}")
    for filename, regular in files.items():
        path = f"{TLA_ROOT}{name}/{filename}"
        if not regular or not where_tla_spec(path):
            raise ValueError(f"Unsafe model input {path!r}")
    manifest = Path(TLA_ROOT) / name / "manifest.json"
    if "manifest.json" not in files:
        raise ValueError(f"Missing {manifest}")
    data = (
        _git(root, "cat-file", "blob", f"{head}:{manifest}")
        if head
        else (root / manifest).read_bytes()
    )
    try:
        spec = parse_manifest(json.loads(data.decode("utf-8")), manifest)
    except (TlaCheckError, ValueError) as error:
        raise ValueError(f"Invalid {manifest}: {error}") from error
    if spec.module not in files or not spec.module.endswith(".tla"):
        raise ValueError(f"Invalid or missing module in {manifest}")
    for case in spec.cases:
        # Case names also become state and log paths in the runner.
        if not TLA_SPEC_NAME.fullmatch(case.name):
            raise ValueError(f"Unsafe case name in {manifest}")
        if case.config not in files or not case.config.endswith(".cfg"):
            raise ValueError(f"Invalid or missing config in {manifest}")


def validate_models(root: Path, names: Iterable[str], head: str | None = None) -> None:
    """Recheck the named inputs against the tree that will actually run TLC."""
    inventory = _inventory(root, head)
    for name in names:
        _validate(root, head, name, inventory.get(name, {}))


def affected_models(
    root: Path, head: str | None, changed: dict[str, bool], *, full: bool = False
) -> tuple[dict[str, list[str]], str]:
    """Return sorted model reasons and any reason to widen native coverage."""
    shared = sorted(CHECKER_INPUTS.intersection(changed))
    if full:
        shared.append("Git comparison unavailable")
    affected: dict[str, list[str]] = {}
    fallback = ""
    for path, regular in sorted(changed.items()):
        if _non_model_input(path, regular):
            continue
        if path.startswith(TLA_ROOT):
            name = path.removeprefix(TLA_ROOT).partition("/")[0]
            affected.setdefault(name, []).append(path)
            if not regular or not where_tla_spec(path):
                fallback = fallback or f"Unsafe model change: {path}"
    if not shared and not affected:
        return {}, ""
    inventory = _inventory(root, head)
    if shared:
        if not inventory:
            raise ValueError(f"No models found under {TLA_ROOT}")
        for name in inventory:
            affected.setdefault(name, []).extend(shared)
    selected = {}
    for name, reasons in sorted(affected.items()):
        if name not in inventory:
            fallback = fallback or f"Removed model: {name}"
            continue
        _validate(root, head, name, inventory[name])
        selected[name] = sorted(reasons)
    return selected, fallback
