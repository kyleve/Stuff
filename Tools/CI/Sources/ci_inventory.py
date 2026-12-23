"""Repository observations shared by the readers in one selection command."""

from __future__ import annotations

from functools import cached_property
from pathlib import Path
from types import MappingProxyType

from Tools.repository import Tree, tree_id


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
        from Tools.CI.Sources.tool_consumers import _read

        if tree not in self.sources:
            self.sources[tree] = _read(tree)
        return self.sources[tree]

    def references_for(self, path, source):
        from Tools.CI.Sources.tool_consumers import _parse

        key = path, source
        if key not in self.references:
            self.references[key] = _parse(path, source)
        return self.references[key]

    def check_stable(self):
        for tree in self._trees.values():
            tree.check_stable()
