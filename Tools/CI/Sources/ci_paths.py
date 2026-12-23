"""Path ownership shared by local affected tests and both CI providers."""

from __future__ import annotations

from collections.abc import Iterable, Iterator
from dataclasses import dataclass
import os
from pathlib import PurePosixPath
import re


from Tools.repository import (
    FLYOVER_WORKSPACE,
    INSTALLER_WORKSPACE,
    MOSAIC_WORKSPACE,
    test_group,
)


DOCUMENTATION_SUFFIXES = {".md", ".markdown"}
# Markdown here can be rendered content or a test/build input. Add new
# consumers before allowing their documentation to skip validation.
INPUT_DIRECTORIES = {"resources", "fixtures", "__snapshots__", "src", "public"}
INSTALLER_SITE = INSTALLER_WORKSPACE.as_posix() + "/"
INSTALLER_HTML = "installer HTML"


def installer_web_input(path: str, scopes) -> bool:
    """Share renderer dependencies between snapshots, their cache and CI."""
    scope = scopes.get(path) if scopes else None
    # Without a reader graph, keep the entire renderer as a possible input.
    return scope == INSTALLER_HTML or (
        path.startswith(INSTALLER_SITE)
        and scope not in ("documentation", f"site {INSTALLER_WORKSPACE}")
    )


REGION_KIT = "Apple/Apps/Where/RegionKit/"
REGION_TOOLS = REGION_KIT + "Tools/"
REGION_COMPILER = REGION_TOOLS + "Artwork/sources.json"
REGION_COMMANDS = {
    "region:gis": (
        "mise",
        "exec",
        "python@3.12",
        "--",
        "python",
        "-B",
        REGION_TOOLS + "Boundaries/Sources/run_tests.py",
    ),
    "region:offline": (
        "mise",
        "exec",
        "--",
        "ruby",
        REGION_TOOLS + "generate-regions.rb",
        "--check",
    ),
}


TOOL_CHECKS = frozenset({"tool groups", "Python tool tests", "Ruby tool tests"})
HELPERS = "python:.circleci/Tests"
HELPER_DISCOVERY = ("discover", "-s", ".circleci/Tests", "-p", "test_*.py")
SHARDS = "snapshot-shards:check"
LINT_RULES = "npm:stuff-web-tooling:test:lint"


def tool_checks(selection, *, job=None):
    """The verified reader groups also own checks outside Python/Ruby discovery."""
    groups = set((selection or "all").split())
    broad = bool(groups & {"all", "CI", "Shared"})
    checks = {}
    if job in (None, "test-tools") and (broad or "Testing" in groups):
        checks[HELPERS] = ("python3", "-m", "unittest", *HELPER_DISCOVERY)
        checks[SHARDS] = ("./snapshot-shards", "check")
    if job in (None, "format") and (broad or "Web" in groups):
        checks[LINT_RULES] = ("mise", "exec", "--", "npm", "run", "test:lint")
    return checks


def region_checks(path, compiler=None):
    """Swift compiler inputs and shipped bytes retain their native consumers."""
    if path in {
        ".github/workflows/ci.yml",
        ".mise.toml",
        "Tools/CI/Sources/ci_changes.py",
        "Tools/CI/Sources/ci_paths.py",
    }:
        return set(REGION_COMMANDS)
    if not path.startswith(REGION_KIT):
        return set()
    if path.startswith(REGION_TOOLS):
        relative = path.removeprefix(REGION_TOOLS)
        if (
            relative.startswith(("Boundaries/Tests/", "Boundaries/Sources/"))
            or relative == "Boundaries/requirements-boundaries.txt"
        ):
            return {"region:gis"}
        if relative.startswith(("Tests/Commands/", "Boundaries/Inputs/")):
            return set()
        if (
            relative.startswith(("Artwork/", "Sources/"))
            and not relative.endswith("/tiny_wkb.rb")
            or relative in {"generate-regions.rb", "aliases.json", "europe.json"}
        ):
            return {"region:offline"}
        return set(REGION_COMMANDS)
    if path.startswith(REGION_KIT + "Sources/Resources/") or (
        path.startswith(REGION_KIT + "Sources/")
        and path.endswith(".swift")
        and (compiler is None or path in compiler)
    ):
        return {"region:offline"}
    return set()


MR_REVIEW_ROOT = "Apple/Apps/MrReview"
MR_REVIEW_RUNNER = MR_REVIEW_ROOT + "/Tools/test.rb"
TLA_ROOT = "Specifications/Where/"
# A comparison can include the same concern under both old and new names.
TLA_ROOTS = (TLA_ROOT, "Where/Specifications/")
# These names also cross the GitHub output and ./tla-check argument boundaries.
TLA_SPEC_NAME = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]*")
TLA_INPUT = re.compile(
    "(?:" + "|".join(map(re.escape, TLA_ROOTS)) + rf")({TLA_SPEC_NAME.pattern})/"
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


def documentation_path(path: str, scopes=None) -> bool:
    if installer_web_input(path, scopes):
        return False
    if path.startswith("Plans/") or (scopes and scopes.get(path) == "documentation"):
        return True
    file = PurePosixPath(path)
    return (
        file.suffix.lower() in DOCUMENTATION_SUFFIXES
        and not any(part.lower() in INPUT_DIRECTORIES for part in file.parts[:-1])
        and not re.match(r"Web/[^/]+/tests/", path)
        and not independent_input(path)
    )


@dataclass(frozen=True)
class IndependentInput:
    """One owner outside the native graph. Patterns match a whole relative path."""

    root: str
    pattern: str
    selection: str
    checks: tuple[str, ...]
    recursive: bool = False

    def matches(self, path: str) -> bool:
        if not self.pattern:
            return path == self.root
        if not path.startswith(self.root + "/"):
            return False
        relative = path[len(self.root) + 1 :]
        return (self.recursive or "/" not in relative) and bool(
            re.fullmatch(self.pattern, relative, re.ASCII)
        )


# Source and test trees are site-specific. Workspace manifests, lock files
# and unfamiliar configuration can affect other consumers.
SITE_FILES = r"(?:(?:src|public|tests)/.+|astro\.config\.mjs|playwright\.config\.ts|tsconfig\.json)"
PYTHON_TEST = r"test_\w+\.py"
RULE_CHECKS = ("architecture", "architecture rules")
INDEPENDENT_INPUTS = (
    IndependentInput(
        "Tools/Reports/Sources", r"[a-zA-Z]\w*\.py", "tools", ("Python tool tests",)
    ),
    # CircleCI's comparison tests import the Actions evidence fixture from
    # Tools/Tests. Run both discovery roots so a move cannot strand that import.
    IndependentInput(
        "Tools/Tests",
        PYTHON_TEST,
        "tools",
        ("Python tool tests", "CircleCI helper tests"),
    ),
    IndependentInput("Tools/Tests", r"\w+_test\.rb", "tools", ("Ruby tool tests",)),
    IndependentInput(
        ".circleci/Tests", PYTHON_TEST, "tools", ("CircleCI helper tests",)
    ),
    IndependentInput(
        ".agents/skills",
        r"[\w-]+/agents/openai\.yaml",
        "tools",
        ("Ruby tool tests",),
        recursive=True,
    ),
    IndependentInput("BumperBowling.swift", "", "architecture", RULE_CHECKS),
    IndependentInput(".bumper/Sources", r"\w+\.swift", "architecture", RULE_CHECKS),
    IndependentInput(".bumper/Tests", r"\w+\.swift", "architecture", RULE_CHECKS),
    IndependentInput(
        FLYOVER_WORKSPACE.as_posix(),
        SITE_FILES,
        "tools",
        ("flyover command", f"site {FLYOVER_WORKSPACE}"),
        recursive=True,
    ),
    IndependentInput(
        MOSAIC_WORKSPACE.as_posix(),
        SITE_FILES + r"|(?:docs/screenshots/)?[^/]+\.jpg",
        "sites",
        (f"site {MOSAIC_WORKSPACE}",),
        recursive=True,
    ),
)


# Sites with additional checks retain their own rule even if a generic
# workspace path would also match.
SITE_ROOTS = {rule.root for rule in INDEPENDENT_INPUTS if rule.root.startswith("Web/")}


# Shortcuts are narrower than discovery. Only direct cases in a group, an
# Apple family or a module of that family can stand in for Tools/Tests.
# Use the same shapes to reject native globs covering future command tests.
GROUP_TEST_ROOTS = (
    "Tools/*/Tests",
    "Apple/Apps/*/Tools/Tests/Commands",
    "Apple/Apps/*/*/Tools/Tests/Commands",
    "Apple/Shared/*/Tools/Tests/Commands",
    "Apple/Shared/*/*/Tools/Tests/Commands",
)


def group_test_root(directory: str, *, include_parents: bool = False) -> bool:
    parts = directory.split("/")

    def matches(part, expected):
        if expected != "*":
            return part == expected
        if part == "SnapshotTests" or (
            parts[0] == "Apple" and part in {"Sources", "Resources", "Tests", "Tools"}
        ):
            return False
        return re.fullmatch(r"[A-Za-z]\w*", part, re.ASCII) is not None

    for pattern in GROUP_TEST_ROOTS:
        root = pattern.split("/")
        if len(parts) == len(root) or (include_parents and len(parts) < len(root)):
            if all(matches(part, token) for part, token in zip(parts, root)):
                return True
    return False


def independent_input(path: str, scopes=None) -> IndependentInput | None:
    # A discovered shortcut needs the same positive evidence in both trees.
    if installer_web_input(path, scopes):
        return None
    if scopes and path in scopes and scopes[path] != "documentation":
        check = scopes[path]
        return IndependentInput(path, "", "tools", (check,))
    directory, _, name = path.rpartition("/")
    if test_group(path) and group_test_root(directory):
        return IndependentInput(path, "", "tools", ("tool groups",))
    return next((rule for rule in INDEPENDENT_INPUTS if rule.matches(path)), None)


def mr_review_path(path: str) -> bool:
    return path == "mr-review" or path.startswith(MR_REVIEW_ROOT + "/")


def where_tla_spec(path: str) -> str | None:
    match = TLA_INPUT.fullmatch(path)
    return match[1] if match else None
