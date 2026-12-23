"""Path ownership shared by local affected tests and both CI providers."""

from __future__ import annotations

from dataclasses import dataclass
from fnmatch import fnmatchcase
from pathlib import PurePosixPath
import re


from Tools.InstallerKit.Registry.Sources.installer_inputs import (
    SITE_INPUTS,
    installer_web_input,
)
from Tools.repository import (
    FLYOVER_WORKSPACE,
    MOSAIC_WORKSPACE,
    documentation_path as repository_documentation,
    test_group,
    tool_location,
)


# Previously deployed controllers still load this forwarding entry point.
SIGNING_SHIM = "Tools/InstallerKit/signing_workflow.rb"
INSTALLER_PREFLIGHT_INPUTS = (
    "Project.swift",
    "Apps/*",
    "Tests/Project.swift",
    "Workspace.swift",
    "Package.swift",
    "Package.resolved",
    "Tuist.swift",
    "Tuist/*",
    "ide",
    "signing",
    "Tools/repository.rb",
    "Tools/InstallerKit/__init__.py",
    "Tools/InstallerKit/Sources/installer_apps.py",
    "Tools/InstallerKit/Registry/Sources/installer_apps.py",
    "Tools/InstallerKit/Sources/circleci_archive.py",
    "Tools/InstallerKit/Sources/circleci_distribution.py",
    "Tools/InstallerKit/Sources/signing_*",
    SIGNING_SHIM,
    "Tools/InstallerKit/Signing/Sources/*",
    "Tools/InstallerKit/Distribution/Sources/signing_command.rb",
    "Tools/InstallerKit/Distribution/Sources/circleci_archive.py",
    "Tools/InstallerKit/Distribution/Sources/circleci_distribution.py",
    "Tools/InstallerKit/Distribution/Sources/stamp-installer-info.sh",
    "Tools/InstallerKit/Sources/stamp-installer-info.sh",
    "fastlane/Fastfile",
    "Tools/repository.py",
    ".github/installer-*",
    ".github/workflows/installer-distribut*.yml",
    ".github/workflows/ci.yml",
    ".circleci/*.yml",
    ".mise.toml",
    ".xcode-version",
    "Gemfile*",
    "Tools/CI/Sources/ci_changes.py",
    "Tools/CI/Sources/ci_paths.py",
)


def installer_preflight_input(path):
    return any(fnmatchcase(path, pattern) for pattern in INSTALLER_PREFLIGHT_INPUTS)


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


HOST_FILES = {
    "attribution:generator": "Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb",
    "backup:upgrader": "Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb",
}


def direct_tool_check(path):
    if path in {
        "Tools/Web/Tests/lint_rules.test.mjs",
        "ruff.toml",
        "eslint.config.mjs",
        "stylelint.config.mjs",
    }:
        return LINT_RULES
    if path == ".circleci/snapshot-shards.json":
        return SHARDS
    if path.startswith(".circleci/Tests/"):
        return HELPERS
    return None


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


@dataclass(frozen=True)
class RegionInput:
    """Generator checks can accompany native tests. Only a tool scope permits a shortcut."""

    checks: frozenset[str] = frozenset()
    tool_scope: str | None = None


def region_input(path, compiler=None, *, declared=()):
    both = frozenset(REGION_COMMANDS)
    offline = frozenset({"region:offline"})
    if path in {
        ".github/workflows/ci.yml",
        ".mise.toml",
        "Tools/CI/Sources/ci_changes.py",
        "Tools/CI/Sources/ci_paths.py",
    }:
        return RegionInput(both)
    if not path.startswith(REGION_KIT):
        return RegionInput()
    if path.startswith(REGION_TOOLS):
        relative = path.removeprefix(REGION_TOOLS)
        if (
            relative.startswith(("Boundaries/Tests/", "Boundaries/Sources/"))
            or relative == "Boundaries/requirements-boundaries.txt"
        ):
            return RegionInput(frozenset({"region:gis"}), "region:gis")
        if relative.startswith("Tests/Commands/"):
            return RegionInput()
        if (
            relative.startswith("Boundaries/Inputs/release/")
            and "region:offline" in declared
        ):
            # The parent folder adds reproduction. Missing evidence keeps both checks.
            return RegionInput(tool_scope="tool groups")
        if relative in {"Sources/tiny_wkb.rb", "europe.json"}:
            return RegionInput(both, "tool groups")
        if relative.startswith(("Artwork/", "Sources/")) or relative == "aliases.json":
            return RegionInput(offline, "tool groups")
        if relative == "generate-regions.rb":
            return RegionInput(offline)
        return RegionInput(both)
    if path.startswith(REGION_KIT + "Sources/Resources/") or (
        path.startswith(REGION_KIT + "Sources/")
        and path.endswith(".swift")
        and (compiler is None or path in compiler)
    ):
        return RegionInput(offline)
    return RegionInput()


MR_REVIEW_ROOT = "Apple/Apps/MrReview"
MR_REVIEW_RUNNER = MR_REVIEW_ROOT + "/Tools/test.rb"


def documentation_path(path: str, scopes=None) -> bool:
    if installer_web_input(path, scopes):
        return False
    if scopes and scopes.get(path) == "documentation":
        return True
    return repository_documentation(path) and not independent_input(path)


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


# Preserve the direct-case route across module moves. Helpers, fixtures
# and nested test directories remain outside this shortcut.
# Use the same shapes to reject native globs covering future command tests.
GROUP_TEST_ROOTS = (
    "Tools/*/Tests",
    "Tools/*/*/Tests",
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
        if (
            part == "SnapshotTests"
            or (
                parts[0] == "Tools"
                and part in {"Sources", "Resources", "Fixtures", "Tests"}
            )
            or (
                parts[0] == "Apple"
                and part in {"Sources", "Resources", "Tests", "Tools"}
            )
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


class UnsafeShortcut(ValueError):
    """An established shortcut conflicts with a native build input."""


def validate_native_inputs(graph, artwork):
    from Tools.Testing.NativeGraph.Sources.native_graph import input_prefix, owns_path
    from Tools.TLA.Manifest.Sources.tla_selection import TLA_ROOTS

    # Inspect roots, not just files present today. A new resource under
    # a broad glob can otherwise start bypassing the Mac on its first PR.
    for pattern in (
        graph.resources
        | artwork
        | {root for roots in graph.roots.values() for root in roots}
    ):
        prefix = input_prefix(pattern)
        location = tool_location(prefix)
        if (
            location
            and location.section in {"Sources", "Tests"}
            and (
                not PurePosixPath(prefix).suffix
                or prefix.endswith((".py", ".rb"))
                or location.section == "Tests"
            )
        ):
            raise UnsafeShortcut(f"Native input overlaps a tool group: {pattern}")
    patterns = set(SITE_INPUTS) | artwork | graph.resources
    for roots in graph.roots.values():
        patterns.update(roots)
    for pattern in sorted(patterns):
        prefix = input_prefix(pattern)
        # A future file in a group test root can be both a native resource
        # and a tool test, even when no such resource has landed yet.
        if (
            prefix == REGION_TOOLS.rstrip("/")
            or prefix.startswith(REGION_TOOLS)
            or prefix == "Web"
            or prefix.startswith("Web/")
            or group_test_root(prefix, include_parents=True)
            or independent_input(prefix)
            or any(
                owns_path(pattern, path.rstrip("/")) or prefix.startswith(path)
                for path in TLA_ROOTS
            )
            or any(
                owns_path(pattern, rule.root)
                or rule.matches(prefix)
                or (rule.recursive and prefix.startswith(rule.root + "/"))
                for rule in INDEPENDENT_INPUTS
            )
            or owns_path(pattern, "Plans")
            or prefix.startswith("Plans/")
            or documentation_path(pattern)
            or (
                pattern in graph.resources and documentation_path(prefix + "/Future.md")
            )
        ):
            raise UnsafeShortcut(f"Native input overlaps a CI shortcut: {pattern}")
