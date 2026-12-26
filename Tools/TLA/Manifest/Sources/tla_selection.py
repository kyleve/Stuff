"""Select and validate complete TLA+ concerns from a checkout or a pinned Git tree."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
import json
from pathlib import Path
import re
import stat
import sys

from Tools.repository import Tree, documentation_path, tree_id
from Tools.TLA.Manifest.Sources.tla_manifest import TlaCheckError, parse_manifest


CHECKER_INPUTS = {
    "tla-check",
    "Tools/TLA/Sources/tla_check.py",
    "Tools/TLA/Sources/tla_selection.py",
    "Tools/TLA/Manifest/Sources/tla_manifest.py",
    "Tools/TLA/Manifest/Sources/tla_selection.py",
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


def _pinned_tree(root, head, tree_for):
    if head is None:
        return None
    if not re.fullmatch("[a-f0-9]{40}", head):
        raise ValueError("Expected the pinned model revision")
    if tree_for:
        return tree_for(head)
    # Standalone TLA+ commands need only these roots and their ancestors.
    paths = tuple(prefix.split("/")[0] for prefix in TLA_ROOTS)
    return Tree(root, tree_id(root, head), {}, paths=paths)


def model_root(root: Path, head: str | None) -> str:
    """Resolve a single layout from the requested tree, even in a sparse checkout."""
    return _prefix(root, _pinned_tree(root, head, None))


def _prefix(root: Path, tree: Tree | None) -> str:
    found = []
    for prefix in TLA_ROOTS:
        directory = Path()
        for part in Path(prefix).parts:
            directory /= part
            if tree is not None:
                key = directory.as_posix()
                mode = tree.modes.get(key)
                if mode in (None, "000000"):
                    # Only committed trees contain directory entries. A staged
                    # or working directory exists if it has surviving contents.
                    if not any(
                        p.startswith(key + "/") and m != "000000"
                        for p, m in tree.modes.items()
                    ):
                        break
                    continue
                safe = mode == "040000"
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
    if tree is None and found and found[0] != TLA_ROOT:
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


def _inventory(root: Path, tree: Tree | None) -> tuple[str, dict[str, dict[str, bool]]]:
    prefix = _prefix(root, tree)
    if tree is None:
        # The live checker also sees ignored siblings absent from Git.
        files = _checkout_files(root, prefix)
    else:
        files = (
            (path, mode == "100644")
            for path, mode in tree.modes.items()
            if path.startswith(prefix) and mode not in ("040000", "000000")
        )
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
    root: Path, tree: Tree | None, prefix: str, name: str, files: dict[str, bool]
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
        tree.read(manifest.as_posix())
        if tree is not None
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


class _ModelInputs:
    def __init__(self, root: Path, tree: Tree | None):
        self._root = root
        self._tree = tree
        self.prefix, self.files = _inventory(root, tree)
        self._checked = set()

    def check(self, name: str):
        if name not in self._checked:
            _validate(
                self._root, self._tree, self.prefix, name, self.files.get(name, {})
            )
            self._checked.add(name)


class ModelValidation:
    """Share successful checks only within one command and one pinned tree."""

    def __init__(self, tree_for=None):
        self._tree_for = tree_for
        self._pinned = {}

    def inputs(self, root: Path, head: str | None) -> _ModelInputs:
        tree = _pinned_tree(root, head, self._tree_for)
        if tree is None:
            return _ModelInputs(root, None)
        return self.tree_inputs(root, tree)

    def tree_inputs(self, root: Path, tree: Tree) -> _ModelInputs:
        """Read a captured tree, including a local index, without rebuilding it."""
        if tree not in self._pinned:
            self._pinned[tree] = _ModelInputs(root, tree)
        return self._pinned[tree]


def validate_models(
    root: Path,
    names: Iterable[str],
    head: str | None = None,
    *,
    validation: ModelValidation | None = None,
) -> None:
    """Recheck the named inputs against the tree that will actually run TLC."""
    inputs = (validation or ModelValidation()).inputs(root, head)
    for name in names:
        inputs.check(name)


def model_change(old, current) -> str:
    """A move or removal requires all remaining concerns in the runnable tree."""
    removed = sorted(old.files.keys() - current.files.keys())
    if removed:
        return f"Removed model: {removed[0]}"
    if old.files and old.prefix != current.prefix:
        return "Model root moved"
    for name, files in old.files.items():
        if files.keys() - current.files[name].keys():
            return f"Removed model input in {name}"
    return ""


def affected_models(
    root: Path,
    head: str | None,
    changed: dict[str, bool],
    *,
    base: str | None = None,
    full: bool = False,
    validation: ModelValidation | None = None,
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
    validation = validation or ModelValidation()
    current = validation.inputs(root, head)
    prefix, inventory = current.prefix, current.files
    if not inventory:
        raise ValueError(f"No models found under {prefix}")

    # Git reports a move as deletion plus addition. A changed path alone cannot
    # tell us whether its former owner survived. Compare the two inventories,
    # including siblings that were unchanged in the diff.
    if base and affected:
        old = validation.inputs(root, base)
        fallback = fallback or model_change(old, current)
        if fallback:
            for name in old.files:
                old.check(name)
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
            current.check(name)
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
