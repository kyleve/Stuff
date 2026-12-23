"""Select and validate complete TLA+ concerns from a checkout or a pinned Git tree."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys

from Tools.repository import documentation_path
from Tools.TLA.Sources.tla_check import TlaCheckError, parse_manifest


CHECKER_INPUTS = {
    "tla-check",
    "Tools/TLA/Sources/tla_check.py",
    "Tools/TLA/Sources/tla_selection.py",
}

TLA_ROOT = "Specifications/Where/"
# A comparison can include the same concern under both old and new names.
TLA_ROOTS = (TLA_ROOT, "Where/Specifications/")
# These names also cross the GitHub output and ./tla-check argument boundaries.
TLA_SPEC_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]*")
TLA_INPUT = re.compile(
    "(?:" + "|".join(map(re.escape, TLA_ROOTS)) + rf")({TLA_SPEC_NAME.pattern})/"
    r"(?:manifest\.json|[A-Za-z0-9_][A-Za-z0-9_.-]*\.(?:tla|cfg))"
)


def where_tla_spec(path: str) -> str | None:
    match = TLA_INPUT.fullmatch(path)
    return match[1] if match else None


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


def _checkout_files(root: Path, prefix: str) -> Iterator[tuple[str, bool]]:
    directory = root / prefix
    if not directory.exists():
        return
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


def _tree_files(root: Path, head: str, prefix: str) -> Iterator[tuple[str, bool]]:
    tree = _git(root, "ls-tree", "-rz", head, "--", prefix.rstrip("/"))
    for record in tree.split(b"\0"):
        if record:
            metadata, path = record.split(b"\t", 1)
            yield os.fsdecode(path), metadata.startswith(b"100644 blob ")


def _non_model_input(path: str, regular: bool) -> bool:
    # Ownership declarations are validated separately on both revisions.
    # A symlink or executable in the model directory is still an unsafe sibling.
    if not regular:
        return False
    return documentation_path(path) or (
        path.endswith("/.ciconfig")
        and any(
            path.startswith(prefix) and path.removeprefix(prefix).count("/") <= 1
            for prefix in TLA_ROOTS
        )
    )


def _inventory(root: Path, head: str | None) -> tuple[str, dict[str, dict[str, bool]]]:
    prefix = model_root(root, head)
    files = _tree_files(root, head, prefix) if head else _checkout_files(root, prefix)
    inventory: dict[str, dict[str, bool]] = {}
    for path, regular in files:
        if not path.startswith(prefix):
            raise ValueError(f"Unsafe model directory {path!r}")
        name, _, filename = path.removeprefix(prefix).partition("/")
        if _non_model_input(path, regular):
            continue
        inventory.setdefault(name, {})[filename] = regular
    return prefix, inventory


def _validate(
    root: Path, head: str | None, prefix: str, name: str, files: dict[str, bool]
) -> None:
    if not TLA_SPEC_NAME.fullmatch(name):
        raise ValueError(f"Unsafe model name {name!r}")
    for filename, regular in files.items():
        path = f"{prefix}{name}/{filename}"
        if not regular or not where_tla_spec(path):
            raise ValueError(f"Unsafe model input {path!r}")
    manifest = Path(prefix) / name / "manifest.json"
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
    prefix, inventory = _inventory(root, head)
    for name in names:
        _validate(root, head, prefix, name, inventory.get(name, {}))


def affected_models(
    root: Path,
    head: str | None,
    changed: dict[str, bool],
    *,
    base: str | None = None,
    full: bool = False,
) -> tuple[dict[str, list[str]], str]:
    """Return sorted model reasons and any reason to widen native coverage."""
    shared = sorted(CHECKER_INPUTS.intersection(changed))
    if full:
        shared.append("Git comparison unavailable")
    affected: dict[str, list[str]] = {}
    fallback = ""
    roots = set()
    for path, regular in sorted(changed.items()):
        if _non_model_input(path, regular):
            continue
        for prefix in TLA_ROOTS:
            if path.startswith(prefix):
                roots.add(prefix)
                name = path.removeprefix(prefix).partition("/")[0]
                affected.setdefault(name, []).append(path)
                if not regular or not where_tla_spec(path):
                    fallback = fallback or f"Unsafe model change: {path}"
    if not shared and not affected:
        return {}, ""
    prefix, inventory = _inventory(root, head)
    if not inventory:
        raise ValueError(f"No models found under {prefix}")

    # Git reports a move as deletion plus addition. A changed path alone cannot
    # tell us whether its former owner survived. Compare the two inventories,
    # including siblings that were unchanged in the diff.
    if base and affected:
        old_prefix, old = _inventory(root, base)
        removed = sorted(old.keys() - inventory.keys())
        if removed:
            fallback = fallback or f"Removed model: {removed[0]}"
        if old and old_prefix != prefix:
            fallback = fallback or "Model root moved"
        for name, files in old.items():
            if files.keys() - inventory.get(name, {}).keys():
                fallback = fallback or f"Removed model input in {name}"
        if fallback:
            for name, files in old.items():
                _validate(root, base, old_prefix, name, files)
    if roots - {prefix}:
        fallback = fallback or "Model root moved"
    for name in sorted(affected.keys() - inventory.keys()):
        fallback = fallback or f"Removed model: {name}"
    if shared or fallback:
        for name in inventory:
            affected.setdefault(name, [fallback] if fallback else []).extend(shared)
    selected = {}
    for name, reasons in sorted(affected.items()):
        if name in inventory:
            _validate(root, head, prefix, name, inventory[name])
            selected[name] = sorted(reasons)
    return selected, fallback


if __name__ == "__main__":
    root = Path.cwd()
    try:
        if sys.argv[1:]:
            validate_models(root, sys.argv[1:])
        else:
            models, _ = affected_models(root, None, {}, full=True)
            for model in models:
                print(model)
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
