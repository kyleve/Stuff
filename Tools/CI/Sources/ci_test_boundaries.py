"""Check module imports against private test ownership without loading inspected code."""

from __future__ import annotations

import ast
from dataclasses import dataclass
import json
from pathlib import Path, PurePosixPath
import posixpath
import subprocess

from Tools.CI.Sources.ci_inventory import group_discovery
from Tools.repository import (
    FIXTURE_INPUTS,
    fixture_inputs,
    fixture_reader,
    tool_location,
    workspace_input,
)


_SHARED = ("Tools/Tests/Support/", "Tools/Tests/Fixtures/")


def private_owner(path: str) -> str | None:
    """A sibling can run in the same group without seeing this module's tests."""
    location = tool_location(path)
    if location and location.section == "Tests":
        return location.module
    if path.startswith(_SHARED):
        return None
    if path.startswith(".circleci/Tests/"):
        return ".circleci"
    if path.startswith("Tools/Tests/"):
        return "Shared"
    parts = path.split("/")
    if parts[0] == "Web" and parts[2:3] == ["tests"]:
        return "/".join(parts[:2])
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


def boundary_errors(edges):
    errors = set()
    for reader, target in edges:
        owner = private_owner(target)
        group = private_owner(reader)
        if owner and group != owner:
            errors.add(
                f"{reader}: {target} is private to {owner}. "
                + (
                    "Use a shared workspace for reusable code."
                    if owner.startswith("Web/")
                    else "Move reusable helpers to Tools/Tests/Support."
                )
            )
        elif (
            target.startswith(_SHARED) and not group and not reader.startswith(_SHARED)
        ):
            errors.add(f"{reader}: production code cannot use test support {target}")
    return errors


def declared_inputs(tree):
    """Apply the same access rules to checked-out files and runtime inputs."""
    lists = [
        path
        for path, mode in tree.modes.items()
        if path.endswith(FIXTURE_INPUTS)
        and mode != "000000"
        and not path.startswith("Plans/")
    ]
    records, errors = [], set()
    for path, contents in tree.readable(lists):
        command = fixture_reader(path)
        if isinstance(contents, Exception):
            errors.add(f"{path}: {contents}")
            continue
        try:
            items = fixture_inputs(contents.decode())
        except ValueError as error:
            errors.add(f"{path}: {error}")
            continue
        if tree.modes.get(command) not in ("100644", "100755") and not tree.conflicted(
            command
        ):
            errors.add(f"Missing or unsafe reader {command} in {path}")
        for item in [path, *items]:
            if workspace_input(item):
                try:
                    if not any(s["path"] == item for s in tree.workspaces().values()):
                        raise ValueError(f"unknown workspace {item}")
                except (
                    ValueError,
                    OSError,
                    KeyError,
                    subprocess.SubprocessError,
                ) as error:
                    errors.add(f"{path}: {error}")
                item = "build:" + item
            elif tree.modes.get(item) not in (
                "100644",
                "100755",
            ) and not tree.conflicted(item):
                errors.add(f"Missing or unsafe input {item} for {command} in {path}")
            records.append((command, item, path))
    errors.update(boundary_errors((reader, item) for reader, item, _ in records))
    return records, tuple(sorted(errors))


def _checked(edges, gaps):
    errors = boundary_errors(edges)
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


def _python_statements(path, syntax, gaps):
    # A dynamic loader can resolve a module the ordinary import graph cannot see.
    # Only the test runner restricts this operation to enumerated test groups.
    statements, loaders = (
        [],
        {
            "__import__",
            "import_module",
            "run_module",
            "run_path",
            "spec_from_file_location",
            "SourceFileLoader",
        },
    )
    calls = []
    for node in ast.walk(syntax):
        if isinstance(node, (ast.Import, ast.ImportFrom)):
            statements.append(node)
            if isinstance(node, ast.ImportFrom):
                for alias in node.names:
                    if alias.asname and alias.name in loaders:
                        loaders.add(alias.asname)
        elif isinstance(node, ast.Call):
            calls.append(node)
    for call in calls:
        name = getattr(call.func, "attr", None) or getattr(call.func, "id", None)
        if name in loaders and not group_discovery(path, call, name):
            gaps.add(f"{path}: dynamic Python import")
    return statements


def python_imports(inventory, tree) -> Imports:
    files, _, _ = inventory.sources_for(tree)
    packages = {
        str(parent)
        for path in files
        if path.endswith(".py")
        for parent in PurePosixPath(path).parents
    }
    edges, gaps = set(), set()
    for path, source in files.items():
        if not path.endswith(".py") and not (
            source.startswith("#!") and "python" in source.partition("\n")[0]
        ):
            continue
        syntax = inventory.python_tree(path, source)
        if syntax is None:
            gaps.add(f"{path}: cannot parse Python imports")
            continue
        for statement in _python_statements(path, syntax, gaps):
            try:
                for module, members in _modules(path, statement):
                    for target in _targets(
                        path, module, members, files, packages, gaps
                    ):
                        edges.add((path, target))
            except ValueError as error:
                gaps.add(f"{path}: {error}")
    return _checked(edges, gaps)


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
