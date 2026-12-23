"""Check module imports against private test ownership without loading inspected code."""

from __future__ import annotations

import ast
from dataclasses import dataclass
from itertools import chain
import json
from pathlib import Path, PurePosixPath
import posixpath
import subprocess

from Tools.repository import FIXTURE_INPUTS, fixture_inputs, fixture_reader, test_group


_SHARED = ("Tools/Tests/Support/", "Tools/Tests/Fixtures/")


def private_owner(path: str) -> str | None:
    """Use the containing group for private helpers with no discoverable cases."""
    if group := test_group(path):
        return group
    if path.startswith(_SHARED):
        return None
    if path.startswith(".circleci/Tests/"):
        return ".circleci"
    if path.startswith("Tools/Tests/"):
        return "Shared"
    parts = path.split("/")
    if len(parts) > 3 and parts[0] == "Tools" and parts[2] == "Tests":
        return parts[1]
    if parts[0] == "Apple" and "Tools" in parts and "Tests" in parts:
        if "/Tools/Tests/Commands/" in path:
            return parts[parts.index("Tools") - 1]
        return "/".join(parts[: parts.index("Tests") + 1])
    return None


@dataclass(frozen=True)
class Imports:
    edges: frozenset[tuple[str, str]]
    errors: tuple[str, ...]
    gaps: tuple[str, ...]


def _checked(edges, gaps, *, copies=()):
    errors = set()
    for reader, target in chain(edges, copies):
        owner = private_owner(target)
        group = private_owner(reader)
        if owner and group != owner:
            errors.add(
                f"{reader}: {target} is private to {owner}. "
                "Move reusable helpers to Tools/Tests/Support."
            )
        elif (
            target.startswith(_SHARED) and not group and not reader.startswith(_SHARED)
        ):
            errors.add(f"{reader}: production code cannot use test support {target}")
    # A namespace package has a boundary, but no file to select for a change.
    files = frozenset(edge for edge in edges if not edge[1].endswith("/"))
    return Imports(files, tuple(sorted(errors)), tuple(sorted(gaps)))


def _modules(reader, statement):
    if isinstance(statement, ast.Import):
        for alias in statement.names:
            yield alias.name.replace(".", "/"), ()
        return
    parent = (statement.module or "").replace(".", "/")
    if statement.level:
        prefix = reader.split("/")[: -statement.level]
        if not prefix:
            raise ValueError("relative import beyond top-level package")
        parent = "/".join([*prefix, parent]).rstrip("/")
    yield parent, tuple(alias.name for alias in statement.names)


def _targets(reader, module, members, files, packages, gaps):
    # CircleCI scripts run with .circleci on sys.path. The GIS tests likewise
    # put the adjacent Sources directory on their import path.
    if not module.startswith(("Tools/", "Apple/", "Web/")):
        if reader.startswith(".circleci/") and ".circleci/" + module + ".py" in files:
            local = ".circleci/" + module
        else:
            local = posixpath.join(posixpath.dirname(reader), module)
        if local + ".py" in files or local in packages:
            module = local
        elif "/Boundaries/Tests/" in reader:
            local = reader.partition("/Tests/")[0] + "/Sources/" + module
            if local + ".py" in files:
                module = local

    if module + ".py" in files:
        yield module + ".py"
    elif module in packages:
        if (not members or members == ("*",)) and module + "/__init__.py" not in files:
            yield module + "/"
        for member in members:
            if member == "*":
                continue
            child = f"{module}/{member}"
            if child + ".py" in files:
                yield child + ".py"
            elif child + "/__init__.py" in files:
                yield child + "/__init__.py"
            elif child in packages:
                yield child + "/"
            elif module + "/__init__.py" not in files:
                gaps.add(f"{reader}: unresolved Python import {child}")
    else:
        if module.startswith(("Tools/", "Apple/", "Web/")):
            gaps.add(f"{reader}: unresolved Python import {module}")
        return
    # Loading a submodule also executes its package initializers. A re-export
    # in an initializer then contributes its own edge, even for wildcard users.
    file = PurePosixPath(module)
    for package in (file, *file.parents):
        initializer = str(package / "__init__.py")
        if initializer in files and initializer != reader:
            yield initializer


def python_imports(inventory, tree) -> Imports:
    files, _, _ = inventory.sources_for(tree)
    packages = {
        str(parent)
        for path in files
        if path.endswith(".py")
        for parent in PurePosixPath(path).parents
    }
    edges, copies, gaps = set(), set(), set()
    for path, source in files.items():
        if path.endswith(FIXTURE_INPUTS):
            # A declared checkout copy grants no access to private tests.
            # Keep it out of the import graph: the list owns the dependency.
            reader = fixture_reader(path)
            try:
                copies.update((reader, target) for target in fixture_inputs(source))
            except ValueError as error:
                gaps.add(f"{path}: {error}")
            continue
        if not path.endswith(".py") and not (
            source.startswith("#!") and "python" in source.partition("\n")[0]
        ):
            continue
        refs = inventory.references_for(path, source)
        if "unreadable input" in refs.errors:
            gaps.add(f"{path}: cannot parse Python imports")
        if refs.dynamic_import:
            gaps.add(f"{path}: dynamic Python import")
        for statement in refs.python_imports:
            try:
                for module, members in _modules(path, statement):
                    for target in _targets(
                        path, module, members, files, packages, gaps
                    ):
                        edges.add((path, target))
            except ValueError as error:
                gaps.add(f"{path}: {error}")
    return _checked(edges, gaps, copies=copies)


def ruby_imports(inventory, tree) -> Imports:
    files, _, _ = inventory.sources_for(tree)
    sources = {
        path: source
        for path, source in files.items()
        if path.endswith(".rb")
        or (source.startswith("#!") and "ruby" in source.partition("\n")[0])
    }
    # These two non-executable manifests also contain Ruby source.
    manifests = {"Gemfile", "fastlane/Fastfile"} & tree.modes.keys()
    tree.load(manifests)
    sources.update((path, tree.read(path).decode()) for path in manifests)
    if not sources:
        return _checked(set(), set())
    # Always run this checkout's parser, even when inspecting a historical tree.
    process = subprocess.run(
        ["ruby", "--disable-gems", str(Path(__file__).with_suffix(".rb"))],
        input=json.dumps(sources),
        capture_output=True,
        text=True,
        check=True,
        timeout=30,
    )
    loads = json.loads(process.stdout)
    if not isinstance(loads, dict) or loads.keys() != sources.keys():
        raise ValueError("Incomplete Ruby load inventory")
    edges, gaps = set(), set()
    for reader, calls in loads.items():
        for name, argument in calls:
            if argument is None:
                gaps.add(f"{reader}: {name}")
                continue
            target = argument
            if name == "require_relative":
                target = posixpath.join(posixpath.dirname(reader), target)
            target = posixpath.normpath(target)
            # Pinned Git trees include directories. Ruby can load x.rb
            # alongside an x/ directory, while load uses an exact filename.
            if (
                name != "load"
                and not target.endswith(".rb")
                and (target + ".rb" in tree.modes or target not in tree.modes)
            ):
                target += ".rb"
            if tree.modes.get(target) in ("100644", "100755"):
                edges.add((reader, target))
            elif name == "require_relative" or target.startswith(("Tools/", "Apple/")):
                gaps.add(f"{reader}: unresolved Ruby {name} {argument}")
    return _checked(edges, gaps)
