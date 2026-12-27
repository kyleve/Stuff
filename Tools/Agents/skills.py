"""Names, pins and filesystem boundaries shared by guidance and installation."""

import json
from pathlib import Path
import re
import stat
import subprocess

from Tools.identifiers import caseless_key

MANIFEST = Path(".agents/external-skills.json")
SKILLS = Path(".agents/skills")
IGNORE = SKILLS / ".gitignore"
LINKS = Path(".claude/skills")
HEADER = re.compile(r"\A---\r?\n(.*?)\r?\n---(?:\r?\n|\Z)", re.DOTALL)


class InvalidSkill(ValueError):
    """Only a missing or invalid package is eligible for automatic repair."""


def validate_name(name):
    if not isinstance(name, str) or not re.fullmatch("[a-z0-9][a-z0-9-]{0,63}", name):
        raise InvalidSkill(f"invalid skill name: {name!r}")


def validate_repository(repository):
    if (
        not isinstance(repository, str)
        or not re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII)
        or any(part in (".", "..") for part in repository.split("/"))
    ):
        raise ValueError("repo must be owner/repository")


def _validate_path(path):
    if (
        not isinstance(path, str)
        or "\0" in path
        or "\\" in path
        or any(part in ("", ".", "..") for part in path.split("/"))
    ):
        raise ValueError(f"invalid relative skill path: {path!r}")


def load_pins(root):
    path = root / MANIFEST
    if not path.exists():
        return {}
    pins = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(pins, dict):
        raise ValueError(f"{MANIFEST} must contain an object")
    for name, pin in pins.items():
        validate_name(name)
        if not isinstance(pin, dict):
            raise ValueError(f"{name}: manifest entry must be an object")
        validate_repository(pin.get("repo"))
        _validate_path(pin.get("path"))
        ref = pin.get("ref")
        if not isinstance(ref, str) or not ref or ref.startswith("-") or "\0" in ref:
            raise ValueError(f"{name}: ref must be a nonempty revision")
        exclusions = pin.get("exclude", [])
        if not isinstance(exclusions, list):
            raise ValueError(f"{name}: exclude must be an array")
        for item in exclusions:
            _validate_path(item)
            if item == "SKILL.md":
                raise ValueError(f"{name}: cannot exclude SKILL.md")
    return pins


def validate_external_paths(root, names):
    # Even a missing directory can contain tracked files on a sparse checkout.
    # A pin cannot transfer their ownership to the external installer.
    if not names:
        return
    tracked = (
        subprocess.check_output(
            ["git", "ls-files", "--cached", "-z", "--", SKILLS], cwd=root
        )
        .decode()
        .split("\0")
    )
    owned = {
        caseless_key(Path(path).relative_to(SKILLS).parts[0])
        for path in tracked
        if path
    }
    for name in names:
        path = root / SKILLS / name
        if caseless_key(name) in owned:
            raise ValueError(f"{SKILLS / name}: refusing to replace a tracked skill")
        if path.is_symlink() or (path.exists() and not path.is_dir()):
            raise ValueError(f"{SKILLS / name}: expected an unlinked skill directory")


def entries(directory, exclusions=()):
    """Enumerate files and directories, including the root, without following links."""

    def visit(path):
        mode = path.lstat().st_mode
        if stat.S_ISLNK(mode):
            raise InvalidSkill(f"skill package contains a symlink: {path}")
        if stat.S_ISDIR(mode):
            yield path
            for child in sorted(path.iterdir()):
                if child.relative_to(directory).as_posix() not in exclusions:
                    yield from visit(child)
        elif stat.S_ISREG(mode):
            yield path
        else:
            raise InvalidSkill(f"skill package contains a special file: {path}")

    yield from visit(directory)


def validate_trees(root, names):
    for name in sorted(names):
        for _ in entries(root / SKILLS / name):
            pass


def text(path):
    if path.is_symlink() or not path.is_file():
        raise InvalidSkill(f"{path}: expected a regular file, not a symlink")
    try:
        # Preserve line endings when measuring UTF-8 guidance budgets.
        return path.read_bytes().decode("utf-8")
    except UnicodeDecodeError as error:
        raise InvalidSkill(f"{path}: invalid UTF-8") from error
