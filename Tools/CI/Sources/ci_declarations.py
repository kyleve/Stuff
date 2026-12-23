"""Additive, directory-scoped checks from pinned or local inputs."""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass, field
from io import BytesIO
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess

from Tools.CI.Sources.ci_paths import REGION_COMMANDS
from Tools.repository import PROJECT_MANIFESTS, test_group, web_workspaces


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
            ".circleci/installer_snapshot_fixture.py",
            ".circleci/verify_coverage.py",
            "Tools/CI/ci-validation-jobs.json",
            "Tools/CI/Sources/tool_consumers.py",
            "Tools/CI/Sources/web_selection.py",
            "Tools/CI/Sources/web_evidence.py",
            "Tools/CI/Sources/web_worker.py",
            "Tools/CI/Sources/ci_npm_shell.sh",
            "Tools/repository.py",
            "Tools/Testing/Sources/focused.py",
            "Tools/Testing/Sources/test_runner.py",
            "Tools/Testing/Sources/native_graph.py",
            "Tools/Testing/tool_tests.py",
            "Tools/Testing/Sources/tool_tests.py",
            "Tools/Testing/Sources/tool_tests.rb",
            "Tools/TLA/Sources/tla_selection.py",
            "Tools/InstallerKit/Sources/installer_apps.py",
            "Tools/InstallerKit/Sources/installer_inputs.py",
            "Tools/Pages/Sources/sites.py",
        }
        or path.rpartition("/")[2] in {CONFIG, "package.json"}
        or path.startswith("Tuist/")
        or (
            path.startswith(
                ("Tools/CI/Sources/ci_", "Tools/Testing/Sources/test_selection")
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


def _git(root: Path, *args: str, data: bytes | None = None) -> bytes:
    return subprocess.check_output(
        ["git", *args], cwd=root, input=data, stderr=subprocess.PIPE, timeout=30
    )


def _config(path: str) -> bool:
    if path.startswith("Plans/"):
        return False
    if CONFIG in path.split("/")[:-1]:
        raise InvalidDeclaration(path.partition(CONFIG + "/")[0] + CONFIG, "directory")
    return path.rpartition("/")[2] == CONFIG


def _manifest(path: str) -> bool:
    return path == "package.json" or (
        path.startswith("Web/") and path.endswith("/package.json")
    )


def _files(root: Path, revision: str, need_projects: bool):
    if revision == ":index":
        records = _git(root, "ls-files", "--stage", "-z")
    else:
        if not re.fullmatch("[a-f0-9]{40}", revision):
            raise ValueError("Expected a pinned revision or tree")
        records = _git(root, "ls-tree", "-rtz", revision)
    objects = {}
    groups = set()
    for record in records.split(b"\0"):
        if not record:
            continue
        meta, name = record.split(b"\t", 1)
        path = os.fsdecode(name)
        if path.endswith((".py", ".rb")) and meta.startswith((b"100644 ", b"100755 ")):
            if group := test_group(path):
                groups.add(group)
        if (
            not _config(path)
            and not _manifest(path)
            and not (need_projects and path in PROJECTS)
        ):
            continue
        if revision == ":index":
            mode, oid, stage = meta.split()
            if stage != b"0":
                raise ValueError("Unmerged ownership inputs")
        else:
            mode, _, oid = meta.split()
        if mode != b"100644":
            if _manifest(path):
                continue
            if path in PROJECTS:
                raise ValueError("Unsafe project manifest")
            raise InvalidDeclaration(path, "expected a regular non-executable file")
        objects[path] = oid
    if not any(_config(name) for name in objects):
        return {}, groups
    # Read by object ID, never by interpolating an untrusted path into batch
    # commands. A checkout may not contain any of the files under comparison.
    oids = sorted(set(objects.values()))
    stream = BytesIO(_git(root, "cat-file", "--batch", data=b"\n".join(oids) + b"\n"))
    blobs = {}
    for oid in oids:
        identity, kind, size = stream.readline().split()
        if identity != oid or kind != b"blob":
            raise ValueError("Unexpected ownership object")
        blobs[oid] = stream.read(int(size))
        if stream.read(1) != b"\n":
            raise ValueError("Incomplete ownership object")
    return {path: blobs[oid] for path, oid in objects.items()}, groups


def _local(root: Path, paths: Iterable[str] | None):
    if paths is None:
        names = _git(
            root, "ls-files", "-z", "--cached", "--others", "--exclude-standard"
        )
        paths = (os.fsdecode(name) for name in names.split(b"\0") if name)
    result = {}
    groups = set()
    for path in paths:
        if path.endswith((".py", ".rb")) and (group := test_group(path)):
            file = root / path
            if file.is_file() and file.resolve() == file.absolute():
                groups.add(group)
        if _manifest(path):
            file = root / path
            if file.is_file() and file.resolve() == file.absolute():
                result[path] = file.read_bytes()
        if not _config(path):
            continue
        file = root / path
        try:
            if file.is_symlink() or file.parent.resolve() != file.parent:
                raise InvalidDeclaration(path, "symbolic link")
            mode = file.lstat().st_mode
        except FileNotFoundError:
            # A tracked file deleted locally remains visible in :index.
            continue
        if not stat.S_ISREG(mode) or mode & 0o111:
            raise InvalidDeclaration(path, "expected a regular non-executable file")
        result[path] = file.read_bytes()
    return result, groups


def _registered(files: dict[str, bytes]) -> set[str]:
    # Linux can read the same literal target names as Graph without SwiftPM.
    from Tools.Testing.Sources.native_graph import declarations

    if not files.keys() & PROJECTS:
        raise ValueError("Cannot verify native consumers without project manifests")
    return {
        name
        for path in PROJECTS & files.keys()
        for name in declarations(files[path].decode("utf-8"))
        if name.endswith("Tests")
    }


def load_declarations(
    root: Path,
    *revisions: str,
    bundles: Iterable[str] | None = None,
    paths: Iterable[str] | None = None,
) -> Declarations:
    """Union a merge base, head and optional :index and :worktree snapshots.

    Check current declarations first. Broken policy in the old tree makes
    comparison unavailable, but must not permanently prevent its own repair.
    """
    entries = {}
    suite_entries = {}
    root = root.resolve()
    allowed = None if bundles is None else set(bundles)
    ordered = list(dict.fromkeys(revisions))
    for revision in reversed(ordered):
        try:
            if revision == ":worktree":
                files, groups = _local(root, paths)
                if files and allowed is None:
                    for project in PROJECTS:
                        file = root / project
                        if file.is_file() and file.resolve() == file.absolute():
                            files[project] = file.read_bytes()
            else:
                files, groups = _files(root, revision, allowed is None)
            parsed = {
                path: _parse(path, content)
                for path, content in files.items()
                if _config(path)
            }
            sites = None
            registered = allowed
            for path, (names, suites) in parsed.items():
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
                            try:
                                sites = web_workspaces(files.__getitem__)
                            except (KeyError, TypeError, ValueError) as error:
                                raise InvalidDeclaration(
                                    path, "invalid workspace inventory"
                                ) from error
                        if (
                            name not in sites
                            or not {"check", "test:unit"}
                            <= sites[name]["scripts"].keys()
                        ):
                            raise InvalidDeclaration(path, f"unknown site {name!r}")
                if suites:
                    suite_entries[path] = suite_entries.get(path, frozenset()) | suites
                if not names:
                    continue
                if registered is None:
                    registered = _registered(files)
                if unknown := names - registered:
                    raise InvalidDeclaration(path, f"unknown bundle {min(unknown)!r}")
                entries[path] = entries.get(path, frozenset()) | names
        except InvalidDeclaration as error:
            if (
                len(ordered) > 1
                and revision == ordered[0]
                and not revision.startswith(":")
            ):
                raise ValueError("Unverifiable historical declaration") from error
            raise
    return Declarations(entries, suite_entries)
