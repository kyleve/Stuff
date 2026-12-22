"""Conservative, explainable selection of logical test bundles from Git changes."""

from __future__ import annotations

from dataclasses import dataclass, field
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import sys

if not __package__:
    # Root commands also invoke these helpers as standalone scripts.
    from repository import repository_root

    sys.path.insert(0, str(repository_root(__file__)))

from Tools.ci_paths import (
    REPORTS_ROOT,
    TLA_ROOT,
    TOOL_TESTS_ROOT,
    documentation_path,
    mr_review_path,
    raw_changes,
    regular_modes,
    subway_mosaic_path,
    tooling_path,
    where_tla_spec,
)
from Tools.repository import PROJECT_MANIFESTS
from Tools.tla_selection import affected_models


GLOBAL_PATHS = {
    "Package.swift",
    "Package.resolved",
    *(path.as_posix() for path in PROJECT_MANIFESTS),
    "Workspace.swift",
    "Tuist.swift",
    ".swiftformat",
    ".mise.toml",
    ".xcode-version",
    "test",
    "simulator",
    "ide",
}
GLOBAL_DIRECTORIES = (".github/", ".circleci/", "Tuist/")
SNAPSHOT_PLAN = ".circleci/snapshot-shards.json"
# This suite crosses standalone packages, the app transport and the renderer.
# Some inputs also have iOS consumers in the workspace graph.
MR_REVIEW_HOST = "MrReviewHostTests"
# These inputs generate ToolsSnapshotTests' HTML through the production Astro site.
# Other unowned tools conservatively select everything.
SITE_INPUTS = (
    "Tools/InstallerKit/Site/",
    "Tools/InstallerKit/installer_update_site.py",
    "Tools/InstallerKit/installer_site_data.py",
    "Tools/astro_site.py",
    "Tools/Tests/Fixtures/installer_update_fixtures.py",
    "Tools/Tests/Fixtures/installer_update_site_snapshots.py",
    "package.json",
    "package-lock.json",
)
SWIFT_TOKEN = re.compile(
    r'"""[\s\S]*?"""|"(?:\\.|[^"\\])*"|//[^\n]*|/\*[\s\S]*?\*/|[()\[\]{}]'
)
STRING = r'"(?:\\.|[^"\\])*"'


def _without_comments(text: str) -> str:
    return SWIFT_TOKEN.sub(
        lambda match: " " if match[0].startswith(("//", "/*")) else match[0], text
    )


def _end(text: str, start: int) -> int:
    stack = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for match in SWIFT_TOKEN.finditer(text, start):
        token = match[0]
        if token in ("(", "[", "{"):
            stack.append(token)
        elif token in pairs:
            if not stack or stack.pop() != pairs[token]:
                raise ValueError("unbalanced Project.swift declaration")
            if not stack:
                return match.end()
    raise ValueError("unterminated Project.swift declaration")


def declarations(project: str) -> dict[str, str]:
    """Read whole literal target calls, without consuming the next declaration."""
    project = _without_comments(project)
    manifest = re.search(r"\blet project = Project\(", project)
    if manifest:
        project = project[manifest.end() :]
        array = re.search(
            r"\btargets:\s*(addingGroupedLibraryTests\(to:\s*)?\[", project
        )
        if not array:
            raise ValueError("unsupported Project.swift target list")
        start = array.end() - 1
        end = _end(project, start)
        suffix = r"\s*\)\s*," if array[1] else r"\s*,"
        if not re.match(suffix, project[end:]):
            raise ValueError("unsupported Project.swift target list expression")
        project = project[start + 1 : end - 1]
    result = {}
    call = re.compile(r'(?:\bunitTests|\.target)\(\s*name:\s*"(\w+)"\s*,')
    # Advance past each whole declaration. Its dependencies may contain nested
    # .target calls with platform conditions that also start with a literal name.
    offset = 0
    while match := call.search(project, offset):
        if manifest and project[offset : match.start()].strip(" \t\r\n,"):
            raise ValueError("target list must contain literal unitTests/.target calls")
        offset = _end(project, project.index("(", match.start()))
        window = project[match.start() : offset]
        if "sources:" not in window and "product:" not in window:
            raise ValueError(f"{match[1]} has no literal target sources")
        if match[1] in result:
            raise ValueError(f"duplicate target {match[1]}")
        result[match[1]] = window
    if manifest and project[offset:].strip(" \t\r\n,"):
        raise ValueError("target list must contain literal unitTests/.target calls")
    return result


def _array(window: str, field: str) -> str:
    match = re.search(rf"\b{field}:\s*", window)
    if not match:
        if field == "sources":
            raise ValueError(f"missing {field}")
        return ""
    start = match.end()
    suffix = r"\s*[,)]"
    if field == "sources":
        paths = re.match(r"\.paths\(\s*", window[start:])
        if not paths:
            raise ValueError("sources must be a literal array passed to .paths")
        start += paths.end()
        suffix = r"\s*,?\s*\)\s*[,)]"
    if window[start : start + 1] != "[":
        raise ValueError(f"{field} must be a literal array")
    end = _end(window, start)
    if not re.match(suffix, window[end:]):
        raise ValueError(f"unsupported {field} expression")
    return window[start + 1 : end - 1]


def _strings(array: str, *, resources: bool = False) -> list[str]:
    # Only explicit Path arguments interpret // relative to the checkout.
    # Tuist treats a bare source or resource glob as a manifest-relative string.
    element = (
        rf"\.(?:folderReference\(\s*path|glob\(\s*pattern):\s*({STRING})\s*,?\s*\)"
        if resources
        else rf"({STRING})"
    )
    if re.sub(element, "", array).strip(" \t\r\n,"):
        raise ValueError("unsupported literal string array")
    values = [json.loads(match[1]) for match in re.finditer(element, array)]
    if any("\\" in value for value in values):
        raise ValueError("unsupported interpolated string")
    return values


def _repository_paths(values: list[str]) -> list[str]:
    if any(not value.startswith("//") for value in values):
        raise ValueError("expected a repository-relative // path")
    values = [value.removeprefix("//") for value in values]
    if any(
        not value or ".." in PurePosixPath(value).parts or value.startswith("/")
        for value in values
    ):
        raise ValueError("invalid repository-relative path")
    return [PurePosixPath(value).as_posix() for value in values]


def target_sources(window: str) -> list[str]:
    sources = _repository_paths(_strings(_array(window, "sources")))
    if not sources:
        raise ValueError("empty target sources")
    return sources


def _dependencies(array: str) -> set[str]:
    # A platform-specific updater still has a host. Include its tests regardless
    # of which destination is running the selection command.
    condition = r"\s*,\s*condition:\s*\.when\(\s*\[\s*\.(?:catalyst|ios)\s*\]\s*\)"
    pattern = rf'\.(external|target)\(\s*name:\s*"(\w+)"(?:{condition})?\s*\)'
    if re.sub(pattern, "", array).strip(" \t\r\n,"):
        raise ValueError("unsupported target dependency expression")
    return {
        ("product:" if match[1] == "external" else "target:") + match[2]
        for match in re.finditer(pattern, array)
    }


def _prefix(pattern: str) -> str:
    # Select the enclosing directory for globs. This deliberately includes new
    # fixtures, deleted files, and snapshot references without filesystem globs.
    prefix = re.split(r"[*?\[]", pattern, maxsplit=1)[0]
    if prefix != pattern:
        prefix = prefix.rpartition("/")[0]
    return "" if prefix == "." else prefix.rstrip("/")


def owns_path(pattern: str, path: str) -> bool:
    """Include the entire fixed prefix of a glob so a new source cannot be missed."""
    prefix = _prefix(pattern)
    return not prefix or path == prefix or path.startswith(prefix + "/")


def _unit_test_dependencies(project: str) -> set[str]:
    helper = re.search(
        r"func unitTests\([\s\S]*?\) -> (?:ProjectDescription\.)?Target\s*\{",
        project,
    )
    if not helper:
        if re.search(r"\bunitTests\(\s*name:", project):
            raise ValueError("unsupported or missing unitTests helper")
        return set()
    signature = helper[0]
    for parameter in ("resources", "extraPackageProducts", "scripts"):
        if re.search(rf"\b{parameter}:", signature) and not re.search(
            rf"\b{parameter}:\s*(?:\[\w+\]|\w+)\s*=\s*\[\s*\]\s*[,)]",
            signature,
        ):
            raise ValueError(f"unsupported unitTests helper {parameter} default")
    start = helper.end() - 1
    body = project[start : _end(project, start)]
    for parameter in ("dependencies", "sources", "resources", "scripts"):
        if (
            parameter == "dependencies" or re.search(rf"\b{parameter}:", signature)
        ) and not re.search(rf"\b{parameter}:\s*{parameter}\s*[,)]", body):
            raise ValueError(f"unsupported unitTests helper {parameter} forwarding")
    match = re.search(r"var dependencies: \[TargetDependency\] = (\[[\s\S]*?\])", body)
    if not match:
        raise ValueError("unsupported unitTests helper dependencies")
    dependency_section = body[1 : body.index("return .target(")]
    known = re.compile(
        r"\s*var dependencies: \[TargetDependency\] = \[[\s\S]*?\]"
        r"\s*for product in extraPackageProducts\s*\{"
        r"\s*dependencies.append\(\.external\(name: product\)\)\s*\}\s*"
    )
    if not known.fullmatch(dependency_section):
        raise ValueError("unsupported unitTests helper dependency construction")
    array = match[1][1:-1].replace(".external(name: productDependency),", "")
    return _dependencies(array)


def read_projects(root: Path) -> list[str]:
    return [(root / manifest).read_text() for manifest in PROJECT_MANIFESTS]


@dataclass
class Graph:
    roots: dict[str, list[str]]
    dependencies: dict[str, set[str]]
    bundles: dict[str, str]
    host_tests: dict[str, str]
    resources: set[str] = field(default_factory=set)

    @classmethod
    def read(cls, package: dict, *projects: str) -> "Graph":
        roots, dependencies, bundles, host_tests = {}, {}, {}, {}
        resources = set()
        targets = package["targets"]
        names = {target["name"] for target in targets}
        for target in targets:
            node = "package:" + target["name"]
            path = target.get("path")
            if not path:
                raise ValueError(f"{node} needs an explicit package path")
            if PurePosixPath(path).is_absolute() or ".." in PurePosixPath(path).parts:
                raise ValueError(f"{node} needs a repository-relative package path")
            path = PurePosixPath(path).as_posix()
            roots[node] = [path]
            for resource in target.get("resources", []):
                relative = PurePosixPath(resource["path"])
                if relative.is_absolute() or ".." in relative.parts:
                    raise ValueError(f"unsupported package resource in {node}")
                resources.add(str(PurePosixPath(path) / relative))
            dependencies[node] = set()
            for dependency in target.get("dependencies", []):
                kind = next(
                    (
                        key
                        for key in ("target", "byName", "product")
                        if key in dependency
                    ),
                    None,
                )
                if kind is None:
                    raise ValueError(f"unsupported package dependency in {node}")
                name = dependency[kind][0]
                prefix = (
                    "package:" if kind != "product" and name in names else "product:"
                )
                dependencies[node].add(prefix + name)
            if target.get("type") == "test":
                host_tests[target["name"]] = node
        for product in package.get("products", []):
            dependencies["product:" + product["name"]] = {
                "package:" + name for name in product["targets"]
            }
        # Some test fixtures omit products. The real dump always supplies them.
        if "products" not in package:
            for name in names:
                dependencies["product:" + name] = {"package:" + name}

        for project in projects:
            helper_dependencies = _unit_test_dependencies(_without_comments(project))
            targets = declarations(project)
            if not targets:
                raise ValueError("Project.swift has no target declarations")
            for name, window in targets.items():
                node = "target:" + name
                if node in roots:
                    raise ValueError(f"duplicate target {name} across projects")
                try:
                    inputs = _repository_paths(
                        _strings(_array(window, "resources"), resources=True)
                    )
                    resources.update(inputs)
                    roots[node] = target_sources(window) + inputs
                    dependencies[node] = _dependencies(_array(window, "dependencies"))
                    if window.startswith("unitTests("):
                        product = re.search(
                            r'productDependency:\s*"(\w+)"\s*[,)]', window
                        )
                        if not product:
                            raise ValueError("missing literal productDependency")
                        dependencies[node] |= helper_dependencies | {
                            "product:" + product[1]
                        }
                        dependencies[node] |= {
                            "product:" + product
                            for product in _strings(
                                _array(window, "extraPackageProducts")
                            )
                        }
                    if name.endswith("Tests"):
                        bundles[name] = node
                except ValueError as error:
                    raise ValueError(f"{name}: {error}") from error
        if len(bundles) < 15:
            raise ValueError(f"only found {len(bundles)} test bundles")
        missing = {
            dependency
            for items in dependencies.values()
            for dependency in items
            if dependency.startswith("target:") and dependency not in dependencies
        }
        if missing:
            raise ValueError(f"missing target declarations: {sorted(missing)}")
        return cls(roots, dependencies, bundles, host_tests, resources)

    def validate_shortcuts(self, artwork: set[str]) -> None:
        # Inspect roots, not just files present today. A new resource under
        # a broad glob can otherwise start bypassing the Mac on its first PR.
        patterns = set(SITE_INPUTS) | artwork | self.resources
        for roots in self.roots.values():
            patterns.update(roots)
        for pattern in sorted(patterns):
            prefix = _prefix(pattern)
            if (
                owns_path(pattern, TLA_ROOT.rstrip("/"))
                or prefix.startswith(TLA_ROOT)
                or owns_path(pattern, "SubwayMosaic")
                or prefix.startswith("SubwayMosaic/")
                or owns_path(pattern, REPORTS_ROOT)
                or owns_path(pattern, TOOL_TESTS_ROOT)
                or tooling_path(prefix)
                or owns_path(pattern, "Plans")
                or prefix.startswith("Plans/")
                or documentation_path(pattern)
                or (
                    pattern in self.resources
                    and documentation_path(prefix + "/Future.md")
                )
            ):
                raise ValueError(f"Native input overlaps a CI shortcut: {pattern}")

    def select(
        self,
        changed: list[str],
        *,
        fallback: str = "",
        review_available: bool = True,
        artwork: set[str] | None = None,
        unsafe: set[str] | None = None,
        models: dict[str, list[str]] | None = None,
    ) -> dict:
        if models is None:
            models = {}
            for path in sorted(set(changed)):
                if name := where_tla_spec(path):
                    models.setdefault(name, []).append(path)
        if unsafe:
            fallback = fallback or f"Unsafe Git mode: {min(unsafe)}"
        selected: dict[str, list[str]] = {}
        ignored, unowned = [], []
        reverse: dict[str, set[str]] = {}
        for node, dependencies in self.dependencies.items():
            for dependency in dependencies:
                reverse.setdefault(dependency, set()).add(node)
        snapshots = sorted(
            name for name in self.bundles if name.endswith("SnapshotTests")
        )
        unit = sorted(set(self.bundles) - set(snapshots))
        all_tests = self.bundles | self.host_tests
        non_docs = {
            path
            for path in changed
            if not documentation_path(path)
            or path in (unsafe or ())
            or any(owns_path(pattern, path) for pattern in self.resources)
        }
        ordinary = {path for path in non_docs if not where_tla_spec(path)}
        mosaic_only = bool(ordinary) and all(map(subway_mosaic_path, ordinary))
        tools_only = bool(ordinary) and all(map(tooling_path, ordinary))
        test_nodes = set(self.bundles.values())
        tests_only = bool(ordinary)
        for path in sorted(set(changed)):
            if path not in non_docs:
                ignored.append(path)
                continue
            if path != SNAPSHOT_PLAN and (
                path in GLOBAL_PATHS or path.startswith(GLOBAL_DIRECTORIES)
            ):
                fallback = fallback or f"global test/build input: {path}"
                continue
            owners = {
                node
                for node, patterns in self.roots.items()
                if any(owns_path(pattern, path) for pattern in patterns)
            }
            if path == SNAPSHOT_PLAN:
                # Moving one suite can change the assignment on any snapshot
                # worker. Unit bundles never read the shard plan.
                owners.update(self.bundles[name] for name in snapshots)
                tests_only = False
            if path == "MrReview/App/attribution-sources.json":
                owners.add("target:MrReview")
            generated = path in (artwork or ()) or any(
                path == entry or (entry.endswith("/") and path.startswith(entry))
                for entry in SITE_INPUTS
            )
            if generated:
                if "ToolsSnapshotTests" not in self.bundles:
                    raise ValueError(
                        "generated site inputs have no ToolsSnapshotTests target"
                    )
                owners.add(self.bundles["ToolsSnapshotTests"])
            if not owners and where_tla_spec(path):
                continue
            if not owners or not owners.issubset(test_nodes) or generated:
                tests_only = False
            # A declared native consumer takes precedence over path shortcuts.
            if not owners and (mosaic_only or tools_only):
                continue
            if review_available and (
                mr_review_path(path) or path in {"package.json", "package-lock.json"}
            ):
                selected.setdefault(MR_REVIEW_HOST, []).append(path)
                if not owners:
                    if path == "mr-review" or path.startswith(
                        ("MrReview/API/", "MrReview/Portable/", "MrReview/Tools/")
                    ):
                        continue
                    # An app input outside a declared source or resource glob
                    # can affect generation. Keep every Mr Review bundle.
                    owners.update(
                        node
                        for name, node in self.bundles.items()
                        if name.startswith("MrReview")
                    )
            if not owners:
                unowned.append(path)
                fallback = fallback or f"unowned input: {path}"
                continue
            affected = set(owners)
            frontier = list(owners)
            while frontier:
                for dependent in reverse.get(frontier.pop(), ()):
                    if dependent not in affected:
                        affected.add(dependent)
                        frontier.append(dependent)
            reached = False
            for name, node in all_tests.items():
                if node in affected:
                    selected.setdefault(name, []).append(path)
                    reached = True
            if not reached:
                unowned.append(path)
                fallback = fallback or f"no test consumer for input: {path}"
        if fallback:
            selected = {name: [fallback] for name in sorted(all_tests)}
            if review_available:
                selected[MR_REVIEW_HOST] = [fallback]
        independent = ["architecture"]
        review_only = (
            review_available
            and any(map(mr_review_path, changed))
            and all(map(mr_review_path, ordinary))
        )
        if (
            (mosaic_only or tools_only or (models and not ordinary))
            and not fallback
            and not selected
        ):
            independent = []
            if tools_only:
                if any(path.endswith(".py") for path in ordinary):
                    independent.append("Python tool tests")
                if any(path.endswith(".rb") for path in ordinary):
                    independent.append("Ruby tool tests")
        elif fallback or not review_only:
            independent.extend(
                [
                    "architecture rules",
                    "flyover command",
                    "attribution",
                    "backup upgrader",
                ]
            )
        elif any(
            path.endswith(("/attribution.json", "/attribution-sources.json"))
            for path in ordinary
        ):
            independent.append("attribution")
        if any(path.startswith("SubwayMosaic/") for path in non_docs):
            independent.append("subway mosaic")
        return {
            "format_version": 2,
            "mode": "full"
            if fallback
            else "affected"
            if selected or models
            else "empty",
            "tests_only": tests_only and not fallback,
            "tla_specs": sorted(models),
            "tla_reasons": dict(sorted(models.items())),
            "fallback_reason": fallback or None,
            "changed_paths": sorted(set(changed)),
            "selected": sorted(self.bundles.keys() & selected.keys()),
            "skipped": sorted(self.bundles.keys() - selected.keys()),
            "unit_bundles": unit,
            "snapshot_bundles": snapshots,
            "host_tests": sorted(selected.keys() - self.bundles.keys()),
            "reasons": dict(sorted(selected.items())),
            "ignored_documentation": ignored,
            "unowned_paths": unowned,
            "independent_checks": independent,
        }


def git_changes(
    root: Path, base: str, head: str | None
) -> tuple[dict[str, bool], dict, str]:
    def git(*arguments: str) -> bytes:
        return subprocess.run(
            ["git", *arguments], cwd=root, capture_output=True, check=True
        ).stdout

    comparison = {
        "base": base,
        "head": head or "HEAD",
        "includes_local_changes": head is None,
    }
    try:
        # Resolve refs before using them as diff arguments; never interpret a ref as a flag.
        head_sha = (
            git(
                "rev-parse",
                "--verify",
                "--end-of-options",
                (head or "HEAD") + "^{commit}",
            )
            .decode()
            .strip()
        )
        # Even if history is shallow, a pinned preview must read the requested
        # tree's complete model inventory instead of the developer's checkout.
        comparison["head_commit"] = head_sha
        base_sha = (
            git("rev-parse", "--verify", "--end-of-options", base + "^{commit}")
            .decode()
            .strip()
        )
        merge_base = git("merge-base", base_sha, head_sha).decode().strip()
        comparison.update(base_commit=base_sha, merge_base=merge_base)
        arguments = (
            "diff",
            "--raw",
            "-z",
            "--no-renames",
            "--no-ext-diff",
            "--no-textconv",
        )
        records = [git(*arguments, merge_base, head_sha, "--")]
        changes = {}
        if head is None:
            # A staged executable may have been made regular again on disk.
            # Preserve the least safe mode across all three comparisons.
            records.extend(
                (git(*arguments, "--cached", head_sha, "--"), git(*arguments, "--"))
            )
            others = git("ls-files", "--others", "--exclude-standard", "-z").split(
                b"\0"
            )
            if others.pop():
                raise ValueError("incomplete Git paths")
            for value in others:
                path = os.fsdecode(value)
                mode = (root / path).lstat().st_mode
                changes[path] = stat.S_ISREG(mode) and not (mode & 0o111)
        for raw in records:
            for path, modes in raw_changes(raw):
                changes[path] = changes.get(path, True) and regular_modes(modes)
        return changes, comparison, ""
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return (
            {},
            comparison,
            f"Git comparison unavailable ({type(error).__name__}); run the full suite",
        )


def read_package(root: Path) -> dict:
    return json.loads(
        subprocess.run(
            ["swift", "package", "dump-package"],
            cwd=root,
            capture_output=True,
            text=True,
            check=True,
        ).stdout
    )


def registered_artwork(root: Path, head: str | None = None) -> set[str]:
    from Tools.InstallerKit.installer_apps import registered_presentations

    registry = ".github/installer-apps.json"
    if head:
        data = subprocess.check_output(
            ["git", "cat-file", "blob", f"{head}:{registry}"],
            cwd=root,
            stderr=subprocess.PIPE,
        )
    else:
        source = root / registry
        if source.resolve() != source:
            raise ValueError("installer registry uses a symbolic link")
        data = source.read_bytes()
    sites = registered_presentations(json.loads(data))
    artwork = set()
    for site in sites.values():
        for path in (site.icon, site.dark_icon):
            if path:
                if path != PurePosixPath(path).as_posix() or (
                    not head and (root / path).resolve() != root / path
                ):
                    raise ValueError(f"unsafe installer artwork path: {path}")
                artwork.add(path)
    if head and artwork:
        # A link (including a linked parent) can move the real image outside
        # its registered path. Inspect the pinned objects, even for replays
        # where the current checkout contains completely different artwork.
        tree = subprocess.check_output(
            [
                "git",
                "--literal-pathspecs",
                "ls-tree",
                "-z",
                head,
                "--",
                *sorted(artwork),
            ],
            cwd=root,
            stderr=subprocess.PIPE,
        )
        files = {
            os.fsdecode(record.split(b"\t", 1)[1])
            for record in tree.split(b"\0")
            if record.startswith(b"100644 blob ")
        }
        if files != artwork:
            raise ValueError("missing or unsafe registered artwork")
    return artwork


def validate_shortcuts(root: Path) -> None:
    graph = Graph.read(read_package(root), *read_projects(root))
    graph.validate_shortcuts(registered_artwork(root))


def repository_selection(root: Path, base: str, head: str | None) -> dict:
    changed, comparison, fallback = git_changes(root, base, head)
    revision = comparison.get("head_commit") if head else None
    if head and revision is None:
        raise ValueError("Cannot resolve requested preview head")
    models, model_fallback = affected_models(
        root, revision, changed, full=bool(fallback)
    )
    artwork = set()
    try:
        artwork = registered_artwork(root, revision)
    except (
        OSError,
        KeyError,
        TypeError,
        ValueError,
        subprocess.SubprocessError,
    ) as error:
        fallback = fallback or f"Cannot read installer artwork ({type(error).__name__})"
    graph = Graph.read(read_package(root), *read_projects(root))
    report = graph.select(
        list(changed),
        fallback=fallback or model_fallback,
        unsafe={path for path, regular in changed.items() if not regular},
        artwork=artwork,
        models=models,
        review_available=(root / "MrReview/Tools/test.rb").is_file(),
    )
    report["comparison"] = comparison
    report["graph"] = "current checkout manifests (including local edits)"
    return report


def describe(report: dict) -> str:
    lines = [f"Selection: {report['mode']}"]
    if report["fallback_reason"]:
        lines.append(f"Reason: {report['fallback_reason']}")
    lines.append(
        f"Selected {len(report['selected'])} of {len(report['selected']) + len(report['skipped'])} iOS bundles:"
    )
    for name in report["selected"]:
        lines.append(f"  {name}")
        lines.extend(f"    {reason}" for reason in report["reasons"][name])
    lines.append(f"Skipped {len(report['skipped'])} iOS bundles:")
    lines.extend(f"  {name}" for name in report["skipped"])
    lines.append("TLA+ models: " + (", ".join(report["tla_specs"]) or "none selected"))
    for name in report["tla_specs"]:
        lines.extend(f"  {name}: {reason}" for reason in report["tla_reasons"][name])
    lines.append("Host tests: " + (", ".join(report["host_tests"]) or "none selected"))
    for name in report["host_tests"]:
        lines.extend(f"  {name}: {reason}" for reason in report["reasons"][name])
    lines.append(
        "Independent checks: " + (", ".join(report["independent_checks"]) or "none")
    )
    lines.append(
        "This previews execution scope. Builds still compile the selected schemes."
    )
    return "\n".join(lines)
