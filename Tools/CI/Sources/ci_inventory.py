"""Repository observations shared by the readers in one selection command."""

from __future__ import annotations

import ast
from functools import cached_property
import json
from pathlib import Path
import posixpath
import re
from types import MappingProxyType

from Tools.CI.Sources.ci_paths import REGION_COMPILER, REGION_KIT
from Tools.repository import FIXTURE_INPUTS, Tree, tree_id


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
                ".ts",
                ".mjs",
                ".js",
                ".astro",
                ".css",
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
    tree.load(paths)
    files = {path: tree.read(path).decode() for path in paths}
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


class Inventory:
    """The roles in one comparison can point to the same immutable Git tree."""

    def __init__(self, root: Path, *, paths=None):
        self.root = Path(root).resolve()
        self._paths = paths
        self._trees = {}
        self._versions = {}
        self._blobs = {}
        self.graphs = {}
        self.sources = {}
        self.references = {}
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
                if revision in (":index", ":worktree")
                else tree_id(self.root, revision)
            )
            if identity not in self._trees:
                self._trees[identity] = Tree(
                    self.root, identity, self._blobs, self._paths
                )
            self._versions[revision] = self._trees[identity]
        return self._versions[revision]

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

    def references_for(self, path, source):
        from Tools.CI.Sources.tool_consumers import _parse

        key = path, source
        if key not in self.references:
            self.references[key] = _parse(path, source, self)
        return self.references[key]

    def check_stable(self):
        for tree in self._trees.values():
            tree.check_stable()
