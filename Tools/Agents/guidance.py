"""Check a checkout without installing missing skills or creating local links."""

from collections import defaultdict
from functools import cache
import os
from pathlib import Path
import re
import sys
from urllib.parse import unquote

from Tools.Agents import compatibility, markdown
from Tools.Agents.metadata import declared_name, validate_installation
from Tools.Agents.skills import (
    LINKS,
    MANIFEST,
    SKILLS,
    InvalidSkill,
    text,
    validate_trees,
)
from Tools.repository import checkout_files

ROOT_LIMIT = 8 * 1024
CHAIN_LIMIT = 28 * 1024
SKILL_LIMIT = 12 * 1024


def inventory(root):
    for name in sorted(set(checkout_files(root))):
        path = Path(name)
        if any(
            compatibility.private_entry(part) or part in compatibility.DEPENDENCIES
            for part in path.parts
        ):
            continue
        if os.path.lexists(root / path):
            yield path


def _instructions(paths, read, errors):
    if Path("AGENTS.md") not in paths:
        errors.append("AGENTS.md: missing root contract")
    selected = {}
    for path in paths:
        content = read(path)
        size = len(content.encode())
        directory = path.parent
        if directory == Path(".") and size > ROOT_LIMIT:
            errors.append(
                f"{path}: root instruction is {size} bytes (limit {ROOT_LIMIT})"
            )
        if content.strip() and (
            directory not in selected or path.name == "AGENTS.override.md"
        ):
            selected[directory] = path

    largest = 0
    for path in selected.values():
        chain = [
            selected[parent] for parent in reversed(path.parents) if parent in selected
        ]
        size = len("\n\n".join(map(read, chain)).encode())
        largest = max(largest, size)
        if size > CHAIN_LIMIT:
            errors.append(
                f"{path}: instruction chain is {size} bytes (limit {CHAIN_LIMIT}): {' -> '.join(map(str, chain))}"
            )
    return largest


def _owned_skills(paths, pins, read, errors):
    names = dict.fromkeys(pins, MANIFEST)
    count = 0
    for directory, files in paths.items():
        root = SKILLS / directory
        entry = root / "SKILL.md"
        definitions = [path for path in files if path.name == "SKILL.md"]
        if definitions != [entry]:
            errors.append(
                f"{root}: expected exactly one root SKILL.md; found {', '.join(map(str, definitions))}"
            )
        if entry not in definitions:
            continue
        count += 1
        content = read(entry)
        size = len(content.encode())
        if size > SKILL_LIMIT:
            errors.append(
                f"{entry}: skill entry point is {size} bytes (limit {SKILL_LIMIT})"
            )
        try:
            name = declared_name(content)
        except InvalidSkill as error:
            errors.append(f"{entry}: {error}")
            continue
        if name in names:
            errors.append(
                f"{entry}: duplicate skill name {name!r} (also {names[name]})"
            )
        names[name] = entry
        if name != directory:
            errors.append(f"{entry}: name must match directory {directory!r}")
    return count


def _check_links(root, documents, read, errors):
    @cache
    def anchors(path):
        return markdown.anchors(read(path))

    for path in documents:
        origins = [path]
        if SKILLS in path.parents:
            origins.append(LINKS / path.relative_to(SKILLS))
        for line, target in markdown.links(read(path)):
            if re.match(r"(?:[a-z][a-z0-9+.-]*:|//)", target, re.I):
                continue
            location, _, fragment = target.partition("#")
            location = unquote(location.partition("?")[0])
            for origin in origins:
                base = root if location.startswith("/") else root / origin.parent
                absolute = (
                    Path(os.path.abspath(base / location.lstrip("/")))
                    if location
                    else root / origin
                )
                if not absolute.is_relative_to(root):
                    errors.append(
                        f"{path}:{line}: local link escapes repository: {target}"
                    )
                    continue
                destination = absolute.relative_to(root)
                # Simulate the link tree even in CI, where it has never existed.
                if origin != path and LINKS in destination.parents:
                    destination = SKILLS / destination.relative_to(LINKS)
                if not (root / destination).exists():
                    suffix = " from Claude skill path" if origin != path else ""
                    errors.append(f"{path}:{line}: missing local link {target}{suffix}")
                elif (
                    fragment
                    and destination.suffix.lower() == ".md"
                    and unquote(fragment) not in anchors(destination)
                ):
                    errors.append(f"{path}:{line}: missing anchor {target}")


def check(root, pins):
    errors = []

    @cache
    def read(path):
        try:
            return text(root / path)
        except (InvalidSkill, OSError) as error:
            errors.append(str(error))
            return ""

    instructions = []
    documents = []
    owned = defaultdict(list)
    for path in inventory(root):
        instruction = (
            path.name in ("AGENTS.md", "AGENTS.override.md")
            and path.parts[0] != ".claude"
        )
        if instruction:
            instructions.append(path)
        package = SKILLS in path.parents and len(path.parts) > 3
        external = package and path.parts[2] in pins
        if package and not external:
            owned[path.parts[2]].append(path)
        if path.suffix == ".md" and (
            instruction
            or "Guidance" in path.parts[1:-1]
            or (
                path.parts[0] == ".agents"
                and "assets" not in path.parts
                and not external
            )
        ):
            documents.append(path)
    largest = _instructions(instructions, read, errors)
    count = _owned_skills(owned, pins, read, errors)
    _check_links(root, documents, read, errors)
    missing = []
    for name, pin in pins.items():
        directory = root / SKILLS / name
        if not os.path.lexists(directory):
            missing.append(name)
            continue
        try:
            validate_installation(directory, name, pin)
        except InvalidSkill as error:
            errors.append(f"{SKILLS / name}: {error}")
    try:
        links = compatibility.inspect_links(root)
        validate_trees(root, links.names - pins.keys())
        for path in compatibility.generated_documents(root):
            errors.append(
                f"{path.relative_to(root)}: legacy generated instructions; run ./sync-agents"
            )
        for name in sorted(links.copies | links.stale):
            errors.append(
                f"{LINKS / name}: expected a link to an installed canonical skill; run ./sync-agents"
            )
        if links.missing:
            print(f"Claude skill links absent (allowed): {len(links.missing)}.")
    except ValueError as error:
        errors.append(str(error))

    print(
        f"Agent guidance: {len(instructions)} instruction files, {count} repo-owned skills; largest chain {largest}/{CHAIN_LIMIT} bytes."
    )
    if missing:
        print(f"External skills absent (layout checks skipped): {', '.join(missing)}.")
    for error in errors:
        print(f"error: {error}", file=sys.stderr)
    print(
        f"Agent guidance checks failed ({len(errors)})."
        if errors
        else "Agent guidance checks passed."
    )
    return not errors
