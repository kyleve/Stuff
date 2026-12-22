"""Path ownership shared by local affected tests and both CI providers."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
import os
from pathlib import PurePosixPath
import re


DOCUMENTATION_SUFFIXES = {".md", ".markdown"}
# Markdown here can be rendered content or a test/build input. Add new
# consumers before allowing their documentation to skip validation.
INPUT_DIRECTORIES = {"resources", "fixtures", "__snapshots__", "src", "public"}
REPORTS_ROOT = "Tools/Reports"
TOOL_TESTS_ROOT = "Tools/Tests"
TLA_ROOT = "Where/Specifications/"
# These names also cross the GitHub output and ./tla-check argument boundaries.
TLA_SPEC_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]*")
TLA_INPUT = re.compile(
    TLA_ROOT + rf"({TLA_SPEC_NAME.pattern})/"
    r"(?:manifest\.json|[A-Za-z0-9_][A-Za-z0-9_.-]*\.(?:tla|cfg))"
)


def raw_changes(raw_diff: bytes) -> Iterator[tuple[str, tuple[bytes, bytes]]]:
    """Decode git diff --raw -z --no-renames without losing either file mode."""
    fields = raw_diff.split(b"\0")
    if fields.pop() != b"" or len(fields) % 2:
        raise ValueError("Incomplete Git diff")
    for index in range(0, len(fields), 2):
        metadata = fields[index].split()
        if (
            len(metadata) != 5
            or not metadata[0].startswith(b":")
            or metadata[4] not in (b"A", b"M", b"D", b"T")
            or not fields[index + 1]
        ):
            raise ValueError("Unexpected Git diff record")
        old, new = metadata[0][1:], metadata[1]
        if (old == b"000000") != (metadata[4] == b"A") or (new == b"000000") != (
            metadata[4] == b"D"
        ):
            raise ValueError("Inconsistent Git diff modes")
        yield os.fsdecode(fields[index + 1]), (old, new)


def regular_modes(modes: Iterable[bytes]) -> bool:
    # A deletion or mode change can remove an executable, symlink or submodule.
    return all(mode in (b"000000", b"100644") for mode in modes)


def documentation_path(path: str) -> bool:
    if path.startswith("Plans/"):
        return True
    file = PurePosixPath(path)
    return file.suffix.lower() in DOCUMENTATION_SUFFIXES and not any(
        part.lower() in INPUT_DIRECTORIES for part in file.parts[:-1]
    )


def tooling_path(path: str) -> bool:
    # The rest of Tools includes build logic, publication and snapshot inputs.
    # Match only direct children covered by the reports or test conventions.
    parent, _, name = path.rpartition("/")
    if parent == REPORTS_ROOT:
        return bool(re.fullmatch(r"[a-zA-Z]\w*\.py", name, re.ASCII))
    return parent == TOOL_TESTS_ROOT and bool(
        re.fullmatch(r"test_\w+\.py|\w+_test\.rb", name, re.ASCII)
    )


def mr_review_path(path: str) -> bool:
    return path == "mr-review" or path.startswith("MrReview/")


def where_tla_spec(path: str) -> str | None:
    match = TLA_INPUT.fullmatch(path)
    return match[1] if match else None


def subway_mosaic_path(path: str) -> bool:
    # Workspace manifests can change dependency resolution for all three sites.
    # Keep unfamiliar top-level inputs on the full path as well.
    directory, _, relative = path.partition("/")
    # Git reports both the old and new paths when a screenshot moves.
    parent, _, filename = relative.rpartition("/")
    return directory == "SubwayMosaic" and (
        relative.startswith(("src/", "public/", "tests/"))
        or relative in {"astro.config.mjs", "playwright.config.ts", "tsconfig.json"}
        or (parent in {"", "docs/screenshots"} and filename.endswith(".jpg"))
    )
