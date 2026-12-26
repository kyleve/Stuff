"""Repository observations shared by the readers in one selection command."""

from __future__ import annotations

import ast
from functools import cached_property
import json
from pathlib import Path
import posixpath
import re
import subprocess
from types import MappingProxyType

from Tools.CI.Sources.ci_paths import REGION_COMPILER, REGION_KIT
from Tools.repository import FIXTURE_INPUTS, WEB_SOURCES, Tree, merge_tree, tree_id


def group_discovery(path, call, name):
    """The tool runner only loads the test modules it enumerated."""
    return (
        path
        in {
            "Tools/Testing/Sources/tool_tests.py",
            "Tools/Testing/ToolRunner/Sources/tool_tests.py",
        }
        and name == "import_module"
        and bool(call.args)
        and isinstance(call.args[0], ast.Name)
        and call.args[0].id == "name"
    )


def source_input(path, mode):
    if path.startswith(("Plans/", ".claude/")):
        return False
    return (
        path.endswith(
            (
                ".py",
                ".rb",
                ".sh",
                *WEB_SOURCES,
                "/package.json",
                "/Project.swift",
            )
        )
        or path in {"package.json", REGION_COMPILER}
        or "/Tests/" in path
        and path.endswith(FIXTURE_INPUTS)
        or path.startswith((".circleci/", ".github/workflows/"))
        and path.endswith(".yml")
        or mode == "100755"
        and "." not in posixpath.basename(path)
    )


def read_sources(tree):
    """Decode only candidate sources. Asset names still participate in resolution."""
    problems = set()
    paths = []
    for path, mode in tree.modes.items():
        if mode == "040000":
            continue
        if mode == "000000" and (
            source_input(path, "100755") or path.startswith("Web/")
        ):
            problems.add(f"Missing tool input: {path}")
        elif source_input(path, mode):
            if mode not in ("100644", "100755"):
                problems.add(f"Unsafe tool input: {path}")
            else:
                paths.append(path)
    files = {}
    for path, value in tree.readable(paths):
        if isinstance(value, Exception):
            problems.add(f"Unreadable source {path}: {value}")
            continue
        try:
            files[path] = value.decode()
        except UnicodeDecodeError:
            problems.add(f"Invalid UTF-8 in {path}")
    return files, problems, _compiler_inputs(tree.modes, files)


def _compiler_inputs(modes, files):
    # The artwork exporter reads the same list. An unreadable version
    # makes every RegionKit Swift file a candidate.
    try:
        names = json.loads(files[REGION_COMPILER])
    except (ValueError, KeyError):
        return None
    if (
        modes[REGION_COMPILER] != "100644"
        or not isinstance(names, list)
        or not names
        or not all(
            isinstance(name, str)
            and re.fullmatch(r"[A-Za-z_]\w*\.swift", name, re.ASCII)
            for name in names
        )
        or len(set(names)) != len(names)
    ):
        return None
    return {REGION_KIT + "Sources/" + name for name in names}


def comparison_versions(inventory, comparison, *, audit=False, hypothetical=False):
    """Return observed roles and the legacy comparison order, with execution last."""
    fallback = ""
    roles = {
        role: comparison[key]
        for role, key in (
            ("ancestor", "merge_base"),
            ("head", "head_commit"),
            ("target", "base_commit"),
        )
        if key in comparison
    }
    revisions = [roles[r] for r in ("ancestor", "head") if r in roles]
    if not (
        comparison.get("head_commit") and not comparison.get("includes_local_changes")
    ):
        if not (audit or hypothetical):
            roles["index"] = ":index"
            revisions.append(":index")
        roles["worktree"] = ":worktree"
        revisions.append(":worktree")
    if "target" in roles and roles["target"] != roles.get("ancestor"):
        try:
            roles["merge"] = inventory.merge(roles["target"], roles["head"])
        except (OSError, ValueError, subprocess.SubprocessError):
            # A conflict widens coverage. It cannot excuse invalid policy
            # in the head, index or working copy we can still inspect.
            fallback = fallback or "Cannot verify prospective merge"
        revisions = [roles[r] for r in ("target", "merge") if r in roles] + revisions
    return roles, tuple(revisions), fallback


class Inventory:
    """The roles in one comparison can point to the same immutable Git tree."""

    def __init__(self, root: Path, *, paths=None):
        self.root = Path(root).resolve()
        self._paths = paths
        self._trees = {}
        self._versions = {}
        self._merges = {}
        self._blobs = {}
        self.graphs = {}
        self.sources = {}
        self.references = {}
        self.web_imports = {}
        self._syntax = {}
        self.declarations = {}

    @property
    def versions(self):
        return MappingProxyType(self._versions)

    @cached_property
    def models(self):
        from Tools.TLA.Manifest.Sources.tla_selection import ModelValidation

        return ModelValidation(self.tree)

    def tree(self, revision: str) -> Tree:
        if revision not in self._versions:
            identity = (
                revision
                if revision in (":index", ":stage0", ":worktree")
                else tree_id(self.root, revision)
            )
            if identity not in self._trees:
                self._trees[identity] = Tree(
                    self.root, identity, self._blobs, self._paths
                )
            self._versions[revision] = self._trees[identity]
        return self._versions[revision]

    def merge(self, base, head):
        if (base, head) not in self._merges:
            self._merges[base, head] = merge_tree(self.root, base, head)
        return self._merges[base, head]

    def sources_for(self, tree: Tree):
        if tree not in self.sources:
            self.sources[tree] = read_sources(tree)
        return self.sources[tree]

    def python_tree(self, path, source):
        """Parse a given source once, then resolve imports against each version."""
        key = path, source
        if key not in self._syntax:
            try:
                self._syntax[key] = ast.parse(source, filename=path)
            except (SyntaxError, RecursionError):
                self._syntax[key] = None
        return self._syntax[key]

    def check_stable(self):
        for tree in self._trees.values():
            tree.check_stable()
