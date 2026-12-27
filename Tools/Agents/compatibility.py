"""Recognize local Claude files before changing either copy of a skill."""

from dataclasses import dataclass
import os
from pathlib import Path
import re
import sys
from tempfile import TemporaryDirectory

from Tools.Agents.skills import IGNORE, LINKS, MANIFEST, SKILLS, entries
from Tools.file_transaction import Remove, Replace, apply

MARKER = "<!-- Generated from AGENTS.md — do not edit directly -->".encode()
DEPENDENCIES = {
    ".git",
    ".build",
    ".cursor",
    ".venv",
    "Derived",
    "node_modules",
    "vendor",
}


def private_entry(name):
    # Both the retired Ruby writer (PID and 12 hex digits) and the Python
    # transaction can leave recovery copies beside the original.
    return (
        name.startswith((".skill-stage-", ".skill-links-"))
        or bool(re.fullmatch(r"\..+\.backup-[a-f0-9]{16}", name))
        or bool(re.fullmatch(r"\..+\.(?:backup|rollback)-[0-9]+-[a-f0-9]{12}", name))
    )


def validate_destinations(root):
    for relative in (SKILLS.parent, SKILLS, LINKS.parent, LINKS):
        path = root / relative
        if path.is_symlink() or (path.exists() and not path.is_dir()):
            raise ValueError(f"{relative}: expected a directory, not a symlink or file")
    for relative in (IGNORE, MANIFEST):
        path = root / relative
        if path.is_symlink() or (path.exists() and not path.is_file()):
            raise ValueError(
                f"{relative}: expected a regular file, not a symlink or directory"
            )


def _children(directory):
    return sorted(directory.iterdir()) if directory.exists() else []


def _same_tree(original, copy):
    if not copy.is_dir():
        return False

    def contents(base):
        return {path.relative_to(base): path.stat().st_mode for path in entries(base)}

    source = contents(original)
    return source == contents(copy) and all(
        (original / path).is_dir()
        or (original / path).read_bytes() == (copy / path).read_bytes()
        for path in source
    )


def _target(name):
    return f"../../{SKILLS}/{name}"


@dataclass(frozen=True)
class Links:
    names: set
    missing: set
    stale: set
    copies: set


def inspect_links(root):
    names = set()
    for path in _children(root / SKILLS):
        if private_entry(path.name):
            continue
        if path.is_symlink():
            raise ValueError(f"{path}: canonical skill must not be a symlink")
        if path.is_dir():
            names.add(path.name)
        elif not path.is_file():
            raise ValueError(f"skill package contains a special file: {path}")
    linked, copies = set(), set()
    for path in _children(root / LINKS):
        source = root / SKILLS / path.name
        if path.is_symlink():
            # Recognize our own dangling links after a branch change.
            if path.name != IGNORE.name and os.readlink(path) == _target(path.name):
                linked.add(path.name)
                continue
        elif path.name == IGNORE.name:
            if (
                path.is_file()
                and source.is_file()
                and path.read_bytes() == source.read_bytes()
            ):
                copies.add(path.name)
                continue
        elif path.name in names and _same_tree(source, path):
            copies.add(path.name)
            continue
        raise ValueError(
            f"{path.relative_to(root)}: unrecognized or changed local content; preserved. "
            f"Reconcile it with {SKILLS}/ before running ./sync-agents"
        )
    return Links(names, names - linked - copies, linked - names, copies)


def _fail(error):
    raise error


def generated_documents(root):
    # Git ignores these local files. Never follow an instruction link or descend
    # into a dependency tree or a retained backup to look for old mirrors.
    for directory, dirs, files in os.walk(root, onerror=_fail):
        dirs[:] = [
            name
            for name in dirs
            if name not in DEPENDENCIES and not private_entry(name)
        ]
        for name in sorted({"CLAUDE.md", "CLAUDE.local.md"}.intersection(files)):
            path = Path(directory) / name
            relative = path.relative_to(root)
            if ".claude" in relative.parts:
                if name == "CLAUDE.local.md":
                    continue
            elif name == "CLAUDE.md" and not path.is_symlink() and path.is_file():
                with path.open("rb") as stream:
                    if stream.readline().rstrip(b"\r\n") == MARKER:
                        yield path
                        continue
            print(
                f"warning: {relative}: preserved local Claude instructions; these can "
                "suppress native AGENTS.md loading. See .agents/references/agent-maintenance.md",
                file=sys.stderr,
            )


def publish(root, links, documents=(), *, defer=()):
    changes = [Remove(path) for path in documents]
    if links.copies or links.stale or links.missing.difference(defer):
        target = root / LINKS
        target.parent.mkdir(exist_ok=True)
        with TemporaryDirectory(prefix=".skill-links-", dir=target.parent) as stage:
            candidate = Path(stage) / "skills"
            candidate.mkdir()
            for name in sorted(links.names.difference(defer)):
                (candidate / name).symlink_to(_target(name))
            apply([*changes, Replace(target, candidate)], dry_run=False)
        print(f"Linked {LINKS}/ → {SKILLS}/")
    elif changes:
        apply(changes, dry_run=False)
    for path in documents:
        print(f"Removed generated {path.relative_to(root)}")
