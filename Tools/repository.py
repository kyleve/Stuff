"""Shared checkout paths, workspace registrations, and Git comparisons."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
from copy import deepcopy
from dataclasses import dataclass
from functools import lru_cache
from io import BytesIO
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
from types import MappingProxyType


INSTALLER_WORKSPACE = Path("Web/InstallerKit")
FLYOVER_WORKSPACE = Path("Web/Flyover")
MOSAIC_WORKSPACE = Path("Web/SubwayMosaic")

# Compared revisions can include the shared launcher before and after its move.
ASTRO_LAUNCHERS = (
    "Tools/Web/Astro/Sources/astro_site.py",
    "Tools/Web/Sources/astro_site.py",
)

APP_PROJECT_MANIFEST = Path("Apps/Project.swift")
TEST_PROJECT_MANIFEST = Path("Tests/Project.swift")
TEST_SUITES = Path("Tuist/ProjectDescriptionHelpers/TestSuites.swift")
PROJECT_MANIFESTS = (APP_PROJECT_MANIFEST, TEST_PROJECT_MANIFEST)
FIXTURE_INPUTS = ".inputs.txt"
WEB_SOURCES = (
    ".astro",
    ".css",
    ".js",
    ".mjs",
    ".cjs",
    ".ts",
    ".mts",
    ".cts",
    ".tsx",
    ".jsx",
)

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


def workspace_input(path: str) -> bool:
    """A workspace root in an input list names its built site."""
    return bool(re.fullmatch(r"Web/[A-Za-z0-9_-]+", path))


def fixture_reader(path: str) -> str:
    """Pair an input list with its command or test. An explicit suffix takes priority."""
    stem = path.removesuffix(FIXTURE_INPUTS)
    if stem.endswith((".rb", ".sh", ".py")):
        return stem
    return stem + (".rb" if stem.endswith("_test") else ".py")


def fixture_inputs(source: str) -> list[str]:
    """Read the repository paths used by the adjacent command or fixture."""
    paths = source.splitlines()
    if not paths or len(paths) != len(set(paths)):
        raise ValueError("Expected a nonempty list of distinct fixture inputs")
    for path in paths:
        file = PurePosixPath(path)
        if (
            not file.parts
            or file.is_absolute()
            or ".." in file.parts
            or file.as_posix() != path
        ):
            raise ValueError(f"Invalid fixture input: {path!r}")
    return paths


@dataclass(frozen=True)
class ToolLocation:
    """One producer may share its entire test run with sibling producers."""

    module: str
    section: str

    @property
    def group(self):
        return self.module.partition("/")[0]


@lru_cache(maxsize=8192)
def tool_location(path: str) -> ToolLocation | None:
    """Recognize the first layout boundary, never nested fixture contents."""
    parts = path.split("/", 4)
    if len(parts) < 3 or parts[0] != "Tools" or parts[1] == "Tests":
        return None
    for depth in (2, 3):
        if len(parts) > depth and parts[depth] in {
            "Sources",
            "Tests",
            "Resources",
            "Fixtures",
        }:
            return ToolLocation("/".join(parts[1:depth]), parts[depth])
    return None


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
    location = tool_location(path.as_posix())
    if location and location.section == "Tests":
        return location.group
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


class WorkspaceError(ValueError):
    """A manifest path and the reason it cannot establish site ownership."""


def _manifest(read, path):
    try:
        data = read(path)
        result = json.loads(data.decode("utf-8") if isinstance(data, bytes) else data)
    except (OSError, KeyError, ValueError, RecursionError) as error:
        raise WorkspaceError(f"{path}: {error}") from error
    if not isinstance(result, dict):
        raise WorkspaceError(f"{path}: expected a JSON object")
    return result


def web_workspaces(read):
    result = {}
    roots = _manifest(read, "package.json").get("workspaces")
    if not isinstance(roots, list):
        raise WorkspaceError("package.json: expected literal workspace paths")
    for path in roots:
        if not isinstance(path, str) or not workspace_input(path):
            raise WorkspaceError(f"package.json: invalid workspace root {path!r}")
        manifest = path + "/package.json"
        data = _manifest(read, manifest)
        name = data.get("name")
        if not isinstance(name, str) or not isinstance(data.get("scripts", {}), dict):
            raise WorkspaceError(f"{manifest}: invalid workspace name or scripts")
        if name in result:
            raise WorkspaceError(
                f"{manifest}: duplicate workspace {name!r} in {result[name]['path']}"
            )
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


def tree_id(root: Path, revision: str) -> str:
    if not re.fullmatch("[a-f0-9]{40}", revision):
        raise ValueError("Expected a pinned revision or tree")
    return _git_revision(
        root, "--no-replace-objects", "rev-parse", "--verify", revision + "^{tree}"
    )


def _git_bytes(root, *args, data=None):
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args],
        cwd=root,
        input=data,
        stderr=subprocess.PIPE,
        timeout=30,
    )


class UnmergedIndex(ValueError):
    """A normal index read requires every path to be resolved."""


def git_entries(root: Path, identity: str, paths=None):
    """List mode and object ID without depending on a populated checkout."""
    scope = ("--", *paths) if paths is not None else ()
    if identity in {":index", ":stage0"}:
        raw = _git_bytes(root, "ls-files", "--stage", "-z", *scope)
    else:
        if not re.fullmatch("[a-f0-9]{40}", identity):
            raise ValueError("Expected a pinned tree")
        raw = _git_bytes(root, "ls-tree", "-rtz", identity, *scope)
    entries = {}
    for record in raw.split(b"\0"):
        if not record:
            continue
        meta, name = record.split(b"\t", 1)
        mode, kind, oid = meta.split()
        if identity in {":index", ":stage0"}:
            if oid != b"0":
                # The comparison can still report facts from resolved files.
                # Never choose a side of a conflict or use it to approve a skip.
                if identity == ":stage0":
                    entries[os.fsdecode(name)] = ("000000", None)
                    continue
                raise UnmergedIndex("Unmerged index")
            oid = kind
        entries[os.fsdecode(name)] = (mode.decode(), oid)
    return entries


def git_blobs(root: Path, objects: set[bytes]) -> dict[bytes, bytes]:
    """Batch only object IDs. A path can itself contain a newline."""
    if not objects:
        return {}
    ids = sorted(objects)
    raw = _git_bytes(root, "cat-file", "--batch", data=b"\n".join(ids) + b"\n")
    stream = BytesIO(raw)
    blobs = {}
    for oid in ids:
        name, kind, size = stream.readline().split()
        if name != oid or kind != b"blob" or not size.isdigit():
            raise ValueError("Unexpected Git object")
        blobs[oid] = stream.read(int(size))
        if stream.read(1) != b"\n":
            raise ValueError("Incomplete Git object")
    return blobs


def _signature(info):
    return (
        info.st_dev,
        info.st_ino,
        info.st_mode,
        info.st_size,
        info.st_mtime_ns,
        info.st_ctime_ns,
    )


def working_entries(root: Path, paths=None):
    """Include untracked readers, deleted inputs and modes Git can ignore."""
    if paths is None:
        raw = _git_bytes(
            root, "ls-files", "-z", "--cached", "--others", "--exclude-standard"
        )
        paths = (os.fsdecode(name) for name in raw.split(b"\0") if name)
    entries = {}
    linked = {}
    for path in paths:
        file = root / path
        if ".." in file.parts or not file.is_relative_to(root):
            raise ValueError("Invalid checkout path")
        if file.parent not in linked:
            try:
                linked[file.parent] = file.parent.resolve() != file.parent
            except RuntimeError:
                # Python 3.9 reports a cycle in a linked parent as RuntimeError.
                linked[file.parent] = True
        if linked[file.parent]:
            entries[path] = ("120000", None)
            continue
        try:
            info = file.lstat()
        except (FileNotFoundError, NotADirectoryError):
            entries[path] = ("000000", None)
            continue
        mode = "120000"
        if stat.S_ISREG(info.st_mode):
            mode = "100755" if info.st_mode & 0o111 else "100644"
        entries[path] = (mode, _signature(info))
    return entries


def working_bytes(path: Path, signature) -> bytes:
    """Refuse replacements between enumeration and opening an input."""
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as source:
        if _signature(os.fstat(fd)) != signature:
            raise ValueError("Working copy changed during selection")
        return source.read()


class Tree:
    """A read-only version, with file contents loaded only on demand."""

    def __init__(self, root, identity, blobs, paths=None):
        self.identity = identity
        self._root = root
        self._blobs = blobs
        self._paths = paths
        self._entries = self._list()
        self.modes = MappingProxyType(
            {name: mode for name, (mode, _) in self._entries.items()}
        )
        self._workspaces = None

    def _list(self):
        if self.identity == ":worktree":
            return working_entries(self._root, self._paths)
        return git_entries(self._root, self.identity, self._paths)

    def check_stable(self):
        if self.identity.startswith(":") and self._entries != self._list():
            raise ValueError(f"{self.identity} changed during selection")

    def conflicted(self, path):
        """An unresolved index entry has no usable blob and proves no deletion."""
        return self.identity == ":stage0" and self.modes.get(path) == "000000"

    def _key(self, path):
        mode, key = self._entries[path]
        if mode == "000000":
            raise KeyError(path)
        if mode not in ("100644", "100755"):
            raise ValueError(f"Unsafe selection input: {path}")
        return key

    def load(self, paths):
        if self.identity == ":worktree":
            for path in paths:
                self.read(path)
            return
        missing = {self._key(path) for path in paths} - self._blobs.keys()
        if missing:
            self._blobs.update(git_blobs(self._root, missing))

    def readable(self, paths):
        """Keep other inputs available when one Git object or local file is bad."""
        try:
            self.load(paths)
        except (KeyError, ValueError, OSError, subprocess.SubprocessError) as error:
            # Preserve the single batch on the ordinary path. Splitting a bad
            # batch avoids spawning one Git process per source in a large tree.
            if len(paths) == 1:
                yield paths[0], error
            elif paths:
                half = len(paths) // 2
                yield from self.readable(paths[:half])
                yield from self.readable(paths[half:])
            return
        for path in paths:
            yield path, self.read(path)

    def read(self, path: str) -> bytes:
        key = self._key(path)
        if key not in self._blobs:
            if self.identity == ":worktree":
                self._blobs[key] = working_bytes(self._root / path, key)
            else:
                self.load([path])
        return self._blobs[key]

    def workspaces(self):
        # A sparse checkout can have many manifests. Keep them in one Git batch.
        if self._workspaces is None:
            self.load(
                path
                for path, mode in self.modes.items()
                if mode in ("100644", "100755")
                and (
                    path == "package.json"
                    or path.startswith("Web/")
                    and path.endswith("/package.json")
                )
            )
            try:
                self._workspaces = web_workspaces(self.read)
            except WorkspaceError as error:
                self._workspaces = str(error)
        if isinstance(self._workspaces, str):
            raise WorkspaceError(self._workspaces)
        # Scripts and browser project lists are nested JSON. A consumer editing
        # its copy cannot change another caller's validation.
        return deepcopy(self._workspaces)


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
        comparison["base_commit"] = base_sha
        common_base = git("merge-base", base_sha, head_sha).decode().strip()
        comparison["merge_base"] = common_base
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
