"""Additive, directory-scoped checks from pinned or local inputs."""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass, field
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
from types import MappingProxyType
from typing import TYPE_CHECKING

from Tools.CI.Sources.ci_paths import REGION_COMMANDS
from Tools.repository import PROJECT_MANIFESTS, Tree, test_group


if TYPE_CHECKING:
    from Tools.CI.Sources.ci_inventory import Inventory

CONFIG = ".ciconfig"
GENERATOR_SUITES = REGION_COMMANDS.keys()
PROJECTS = {path.as_posix() for path in PROJECT_MANIFESTS}


def ownership_input(path: str) -> bool:
    """Changes to ownership or its verification need a full comparison."""
    if path.startswith("Plans/"):
        return False
    return (
        path in PROJECTS
        or path
        in {
            "Project.swift",
            "Package.swift",
            "Package.resolved",
            "Workspace.swift",
            "Tuist.swift",
            "test",
            "package-lock.json",
            ".github/installer-apps.json",
            ".github/workflows/ci.yml",
            ".circleci/config.yml",
            ".circleci/continue.yml",
            ".circleci/selection.py",
            ".circleci/mr_review_tests.py",
            "Tools/Testing/Sources/mr_review_tests.py",
            ".circleci/installer_snapshot_fixture.py",
            ".circleci/verify_coverage.py",
            "Tools/CI/ci-validation-jobs.json",
            "Tools/CI/Sources/tool_consumers.py",
            "Tools/CI/Sources/web_selection.py",
            "Tools/CI/Sources/web_evidence.py",
            "Tools/CI/Sources/web_worker.py",
            "Tools/CI/Sources/ci_npm_shell.sh",
            "Tools/CI/Sources/ci_test_boundaries.rb",
            "Tools/repository.py",
            "Tools/Testing/Sources/focused.py",
            "Tools/Testing/Sources/test_runner.py",
            "Tools/Testing/Sources/native_graph.py",
            "Tools/Testing/NativeGraph/Sources/native_graph.py",
            "Tools/Testing/tool_tests.py",
            "Tools/Testing/Sources/tool_tests.py",
            "Tools/Testing/ToolRunner/Sources/tool_tests.py",
            "Tools/Testing/Sources/tool_tests.rb",
            "Tools/Testing/ToolRunner/Sources/tool_tests.rb",
            "Tools/TLA/Sources/tla_selection.py",
            "Tools/TLA/Manifest/Sources/tla_manifest.py",
            "Tools/TLA/Manifest/Sources/tla_selection.py",
            "Tools/InstallerKit/Sources/installer_apps.py",
            "Tools/InstallerKit/Registry/Sources/installer_apps.py",
            "Tools/InstallerKit/Sources/installer_inputs.py",
            "Tools/InstallerKit/Registry/Sources/installer_inputs.py",
            "Tools/Pages/Sources/sites.py",
            "Tools/Pages/SiteRegistry/Sources/sites.py",
        }
        or path.rpartition("/")[2] in {CONFIG, "package.json"}
        or path.startswith(("Tuist/", "Tools/Web/Imports/Sources/"))
        or (
            path.startswith(
                (
                    "Tools/CI/Sources/ci_",
                    "Tools/CI/Requirements/Sources/",
                    "Tools/Testing/Sources/test_selection",
                    "Tools/Testing/Selection/Sources/test_selection",
                )
            )
            and path.endswith(".py")
        )
    )


class InvalidDeclaration(ValueError):
    def __init__(self, path: str, detail: str):
        self.path = path
        super().__init__(f"Invalid {path!r}: {detail}")


def _inherited(
    path: str, entries: dict[str, frozenset[str]]
) -> dict[str, frozenset[str]]:
    if not entries or path.startswith("Plans/"):
        return {}
    return {
        source: entries[source]
        for parent in reversed(PurePosixPath(path).parents)
        if (source := str(parent / CONFIG)) in entries
    }


@dataclass(frozen=True)
class Declarations:
    entries: dict[str, frozenset[str]]
    suite_entries: dict[str, frozenset[str]] = field(default_factory=dict)

    origins: dict[tuple[str, str], frozenset[str]] = field(default_factory=dict)

    def for_path(self, path: str) -> dict[str, frozenset[str]]:
        return _inherited(path, self.entries)

    def consumers(self, path: str) -> frozenset[str]:
        return frozenset().union(*self.for_path(path).values())

    def suites_for_path(self, path: str) -> dict[str, frozenset[str]]:
        return _inherited(path, self.suite_entries)

    def suites(self, path: str) -> frozenset[str]:
        return frozenset().union(*self.suites_for_path(path).values())


def _unique(pairs: list[tuple]) -> dict:
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("duplicate key")
    return result


def _parse(path: str, data: bytes) -> tuple[frozenset[str], frozenset[str]]:
    try:
        meta = json.loads(data.decode("utf-8"), object_pairs_hook=_unique)
    except (ValueError, RecursionError) as error:
        raise InvalidDeclaration(path, "expected unique keys and UTF-8 JSON") from error
    if not isinstance(meta, dict) or type(meta.get("version")) is not int:
        raise InvalidDeclaration(path, "expected a versioned object")
    suites = frozenset()
    if meta["version"] == 2:
        if meta.keys() - {"version", "alsoTests", "alsoSuites"}:
            raise InvalidDeclaration(path, "unexpected keys in version 2")
        names = meta.get("alsoSuites")
        if not isinstance(names, list) or not names:
            raise InvalidDeclaration(path, "expected a nonempty alsoSuites list")
        for name in names:
            if not isinstance(name, str) or not (
                name in GENERATOR_SUITES or name.startswith(("group:", "site:"))
            ):
                raise InvalidDeclaration(path, f"unknown suite {name!r}")
        suites = frozenset(names)
    elif meta["version"] != 1 or meta.keys() != {"version", "alsoTests"}:
        raise InvalidDeclaration(
            path, "expected version 1 with alsoTests or version 2 with alsoSuites"
        )

    tests = meta.get("alsoTests", [])
    if "alsoTests" in meta and (
        not isinstance(tests, list)
        or not tests
        or not all(
            isinstance(name, str) and re.fullmatch("[A-Za-z_]\\w*Tests", name, re.ASCII)
            for name in tests
        )
    ):
        raise InvalidDeclaration(path, "expected alsoTests bundle names")
    return frozenset(tests), suites


def _config(path: str) -> bool:
    if path.startswith("Plans/"):
        return False
    if CONFIG in path.split("/")[:-1]:
        raise InvalidDeclaration(path.partition(CONFIG + "/")[0] + CONFIG, "directory")
    return path.rpartition("/")[2] == CONFIG


def _registered(tree: Tree) -> set[str]:
    # Linux can read the same literal target names as Graph without SwiftPM.
    from Tools.Testing.NativeGraph.Sources.native_graph import declarations

    projects = {path for path in PROJECTS if tree.modes.get(path) == "100644"}
    if not projects:
        raise ValueError("Cannot verify native consumers without project manifests")
    tree.load(projects)
    return {
        name
        for path in projects
        for name in declarations(tree.read(path).decode("utf-8"))
        if name.endswith("Tests")
    }


def _sites(path, tree, scope):
    try:
        sites = tree.workspaces()
        manifests = {
            "package.json",
            *(p["path"] + "/package.json" for p in sites.values()),
        }
        if any(
            file not in scope
            or (tree.identity != ":worktree" and tree.modes[file] != "100644")
            for file in manifests
        ):
            raise ValueError("Unsafe workspace manifest")
        return sites
    except (KeyError, TypeError, ValueError) as error:
        raise InvalidDeclaration(
            path, f"invalid workspace inventory ({error})"
        ) from error


def _facts(tree: Tree, registered, paths):
    scope = tree.modes if paths is None else paths
    configs = []
    issues = []
    groups = set()
    for path in scope:
        mode = tree.modes.get(path, "000000")
        if mode == "000000":
            continue
        if mode in ("100644", "100755") and path.endswith((".py", ".rb")):
            if group := test_group(path):
                groups.add(group)
        try:
            configuration = _config(path)
        except InvalidDeclaration as error:
            issues.append(error)
            continue
        if configuration:
            if mode != "100644":
                issues.append(
                    InvalidDeclaration(path, "expected a regular non-executable file")
                )
            else:
                configs.append(path)
        elif path in PROJECTS and registered is None and mode != "100644":
            issues.append(ValueError(f"Unsafe project manifest: {path}"))
    entries, suite_entries = {}, {}
    sites = None
    for path, contents in tree.readable(configs):
        if isinstance(contents, Exception):
            issues.append(ValueError(f"Unreadable declaration {path}: {contents}"))
            continue
        try:
            names, suites = _parse(path, contents)
            for suite in suites:
                kind, _, name = suite.partition(":")
                if kind == "group" and (
                    name not in groups
                    or name == "all"
                    or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", name)
                ):
                    raise InvalidDeclaration(path, f"unknown tool group {name!r}")
                if kind == "site":
                    if sites is None:
                        sites = _sites(path, tree, scope)
                    if (
                        name not in sites
                        or not {"check", "test:unit"} <= sites[name]["scripts"].keys()
                    ):
                        raise InvalidDeclaration(path, f"unknown site {name!r}")
            if names:
                if registered is None:
                    registered = _registered(tree)
                if unknown := names - registered:
                    raise InvalidDeclaration(path, f"unknown bundle {min(unknown)!r}")
            if names:
                entries[path] = names
            if suites:
                suite_entries[path] = suites
        except (ValueError, KeyError, OSError, subprocess.SubprocessError) as error:
            issues.append(error)
    return Declarations(
        MappingProxyType(entries), MappingProxyType(suite_entries)
    ), tuple(issues)


def tree_declarations(inventory, tree, allowed=None, scope=None):
    """Keep valid declarations alongside any errors in the same revision."""
    key = tree.identity, allowed, scope
    if key not in inventory.declarations:
        inventory.declarations[key] = _facts(tree, allowed, scope)
    return inventory.declarations[key]


def load_declarations(
    root: Path,
    *revisions: str,
    bundles: Iterable[str] | None = None,
    paths: Iterable[str] | None = None,
    inventory: Inventory | None = None,
    historical: str | None = None,
) -> Declarations:
    """Only the old tree being repaired can downgrade a violation to full coverage."""
    tracked = frozenset(paths) if paths is not None else None
    if inventory is None:
        # Archive selection needs only ownership_input, even in a sparse checkout.
        from Tools.CI.Sources.ci_inventory import Inventory

        inventory = Inventory(root, paths=tracked)
    allowed = None if bundles is None else frozenset(bundles)
    entries, suite_entries, origins = {}, {}, {}
    ordered = list(dict.fromkeys(revisions))
    for revision in reversed(ordered):
        tree = inventory.tree(revision)
        scope = tracked if revision == ":worktree" else None
        facts, errors = tree_declarations(inventory, tree, allowed, scope)
        if errors:
            first = errors[0]
            if (
                isinstance(first, InvalidDeclaration)
                and revision == historical
                and not revision.startswith(":")
            ):
                raise ValueError("Unverifiable historical declaration") from first
            raise first
        for additions, merged in (
            (facts.entries, entries),
            (facts.suite_entries, suite_entries),
        ):
            for path, names in additions.items():
                merged[path] = merged.get(path, frozenset()) | names
                for consumer in names:
                    origin = (path, consumer)
                    origins[origin] = origins.get(origin, frozenset()) | {revision}
    return Declarations(
        MappingProxyType(entries),
        MappingProxyType(suite_entries),
        MappingProxyType(origins),
    )
