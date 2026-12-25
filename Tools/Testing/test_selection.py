"""Conservative, explainable selection of logical test bundles from Git changes."""

from __future__ import annotations

from dataclasses import dataclass, field
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import subprocess
import time

from Tools.CI.ci_paths import (
    INDEPENDENT_INPUTS,
    INSTALLER_SITE,
    MOSAIC_SITE,
    MR_REVIEW_ROOT,
    MR_REVIEW_RUNNER,
    TLA_ROOTS,
    documentation_path,
    group_test_root,
    independent_input,
    mr_review_path,
    raw_changes,
    regular_modes,
    where_tla_spec,
)
from Tools.CI.ci_declarations import (
    Declarations,
    InvalidDeclaration,
    load_declarations,
    ownership_input,
)
from Tools.repository import PROJECT_MANIFESTS
from Tools.TLA.tla_selection import affected_models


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
    INSTALLER_SITE,
    "Tools/InstallerKit/installer_update_site.py",
    "Tools/InstallerKit/installer_site_data.py",
    "Tools/Web/astro_site.py",
    "Tools/Tests/Fixtures/installer_update_fixtures.py",
    "Tools/Tests/Fixtures/installer_update_site_snapshots.py",
    "package.json",
    "package-lock.json",
)
SWIFT_TOKEN = re.compile(
    r'"""[\s\S]*?"""|"(?:\\.|[^"\\])*"|//[^\n]*|/\*[\s\S]*?\*/|[()\[\]{}]'
)
STRING = r'"(?:\\.|[^"\\])*"'


def installer_input(path: str, artwork) -> bool:
    """Both native snapshots and the web worker consume generated site inputs."""
    return path in (artwork or ()) or any(
        path == entry or (entry.endswith("/") and path.startswith(entry))
        for entry in SITE_INPUTS
    )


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


class UnsafeShortcut(ValueError):
    """An established shortcut conflicts with a native build input."""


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
            # A future file in a group test root can be both a native resource
            # and a tool test, even when no such resource has landed yet.
            if (
                group_test_root(prefix, include_parents=True)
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
                    pattern in self.resources
                    and documentation_path(prefix + "/Future.md")
                )
            ):
                raise UnsafeShortcut(f"Native input overlaps a CI shortcut: {pattern}")

    def select(
        self,
        changed: list[str],
        *,
        fallback: str = "",
        review_available: bool = True,
        artwork: set[str] | None = None,
        unsafe: set[str] | None = None,
        models: dict[str, list[str]] | None = None,
        additions: Declarations | None = None,
        trace: dict | None = None,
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
        additions = additions or Declarations({})
        non_docs = {
            path
            for path in changed
            if not documentation_path(path)
            or path in (unsafe or ())
            or additions.consumers(path)
            or any(owns_path(pattern, path) for pattern in self.resources)
        }
        ordinary = {path for path in non_docs if not where_tla_spec(path)}
        checks = set()
        test_nodes = set(self.bundles.values())
        tests_only = bool(ordinary)
        for path in sorted(set(changed)):
            entry = {"owners": [], "chains": {}, "checks": []}
            if trace is not None:
                trace[path] = entry
            if path in (unsafe or ()):
                entry["unsafe_mode"] = True
            if path not in non_docs:
                ignored.append(path)
                entry["kind"] = "documentation"
                continue
            if PurePosixPath(path).name == ".ciconfig":
                entry["kind"] = "policy"
                fallback = fallback or f"ownership declaration: {path}"
                continue
            rule = independent_input(path)
            if rule:
                checks.update(rule.checks)
                entry["checks"] = list(rule.checks)
                entry["route"] = rule.selection
            elif path != SNAPSHOT_PLAN and (
                path in GLOBAL_PATHS or path.startswith(GLOBAL_DIRECTORIES)
            ):
                fallback = fallback or f"global test/build input: {path}"
                entry["kind"] = "global"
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
            if path == f"{MR_REVIEW_ROOT}/App/attribution-sources.json":
                owners.add("target:MrReview")
            generated = installer_input(path, artwork)
            if generated:
                if "ToolsSnapshotTests" not in self.bundles:
                    raise ValueError(
                        "generated site inputs have no ToolsSnapshotTests target"
                    )
                owners.add(self.bundles["ToolsSnapshotTests"])
                entry["generated"] = "installer HTML"
            related = additions.for_path(path)
            if related:
                entry["declarations"] = {
                    key: sorted(names) for key, names in related.items()
                }
                tests_only = False
            if (name := where_tla_spec(path)) and name in models:
                entry["model"] = name
                if not owners and not related:
                    entry["kind"] = "model"
                    continue
            if not owners or not owners.issubset(test_nodes) or generated:
                tests_only = False
            # A declared native consumer takes precedence over path shortcuts.
            if not owners and rule and not related:
                entry["kind"] = "independent"
                continue
            if review_available and (
                mr_review_path(path) or path in {"package.json", "package-lock.json"}
            ):
                selected.setdefault(MR_REVIEW_HOST, []).append(path)
                entry["chains"][MR_REVIEW_HOST] = [MR_REVIEW_RUNNER]
                if not owners:
                    if path == "mr-review" or path.startswith(
                        (
                            f"{MR_REVIEW_ROOT}/API/",
                            f"{MR_REVIEW_ROOT}/Portable/",
                            f"{MR_REVIEW_ROOT}/Tools/",
                        )
                    ):
                        if not related:
                            entry["kind"] = "host"
                            continue
                    # An app input outside a declared source or resource glob
                    # can affect generation. Keep every Mr Review bundle.
                    owners.update(
                        node
                        for name, node in self.bundles.items()
                        if name.startswith("MrReview")
                    )
            if not owners and not related:
                if ownership_input(path):
                    entry["kind"] = "global"
                    fallback = fallback or f"global ownership input: {path}"
                    continue
                unowned.append(path)
                entry["kind"] = "gap"
                fallback = fallback or f"unowned input: {path}"
                continue
            unknown = not (
                owners or rule or documentation_path(path) or where_tla_spec(path)
            )
            if unknown:
                # An extra native obligation alone cannot establish that an
                # unknown input has no other consumers.
                unowned.append(path)
                fallback = fallback or f"unowned input: {path}"
            entry["owners"] = sorted(owners)
            # Keep one deterministic witness per reached consumer. Never
            # reconstruct ownership from the widened all-tests result.
            chains = {node: [node] for node in sorted(owners)}
            frontier = list(chains)
            for node in frontier:
                for dependent in sorted(reverse.get(node, ())):
                    if dependent not in chains:
                        chains[dependent] = [*chains[node], dependent]
                        frontier.append(dependent)
            for source, names in related.items():
                for name in sorted(names):
                    node = self.bundles[name]
                    if node in chains:
                        entry.setdefault("redundant", []).append([source, name])
                    else:
                        chains[node] = [source, node]
            # The server is built by the Mac job and has no simulator bundle.
            # Continue tracing in case a shared input also reaches iOS tests.
            reached = review_available and "target:MrReviewServer" in chains
            if reached:
                entry["chains"]["MrReviewServer"] = chains["target:MrReviewServer"]
            for name, node in all_tests.items():
                if node in chains:
                    chain = chains[node]
                    if generated and name == "ToolsSnapshotTests":
                        chain = ["installer HTML", *chain]
                    entry["chains"][name] = chain
                    selected.setdefault(name, []).append(path)
                    reached = True
            entry["kind"] = "owned" if reached and not unknown else "gap"
            if not reached and not unknown:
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
        if (checks or models) and not fallback and not selected:
            independent = []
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
        if any(path.startswith(MOSAIC_SITE) for path in non_docs):
            checks.add("subway mosaic")
        independent.extend(sorted(checks.difference(independent)))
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
    root: Path, base: str, head: str | None, *, timeout: float | None = None
) -> tuple[dict[str, bool], dict, str]:
    def git(*arguments: str) -> bytes:
        return subprocess.run(
            ["git", *arguments],
            cwd=root,
            capture_output=True,
            check=True,
            timeout=timeout,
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
        observed_modes = {}
        for raw in records:
            for path, modes in raw_changes(raw):
                observed_modes.setdefault(path, set()).update(modes)
                changes[path] = changes.get(path, True) and regular_modes(modes)
        # --no-renames gives both paths of a move a missing side. Keep that
        # evidence even if a later index or working-tree edit restores the mode.
        executable_edits = sorted(
            path for path, modes in observed_modes.items() if modes == {b"100755"}
        )
        if executable_edits:
            comparison["executable_edits"] = executable_edits
        return changes, comparison, ""
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        return (
            {},
            comparison,
            f"Git comparison unavailable ({type(error).__name__}); run the full suite",
        )


def read_package(root: Path, *, timeout: float | None = None) -> dict:
    return json.loads(
        subprocess.run(
            ["swift", "package", "dump-package"],
            timeout=timeout,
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


def _select(
    root: Path,
    changed: dict[str, bool],
    *,
    comparison: dict,
    fallback: str = "",
    hypothetical: bool = False,
    audit: bool = False,
) -> dict:
    from Tools.CI.ci_suites import assignments, project_consumers, workspaces
    from Tools.CI import ci_routing, tool_consumers

    started = time.monotonic()
    revision = (
        comparison.get("head_commit")
        if not comparison.get("includes_local_changes")
        else None
    )
    if audit:
        models, model_fallback = None, ""
    else:
        models, model_fallback = affected_models(
            root,
            revision,
            changed,
            base=comparison.get("merge_base"),
            full=bool(fallback),
        )
    graph = Graph.read(read_package(root), *read_projects(root))
    graph_time = time.monotonic()
    errors = []
    warnings = []
    if revision:
        # The Swift graph, npm scripts and browser projects come from this
        # checkout. A different graph cannot provide exact selection evidence.
        if subprocess.run(
            [
                "git",
                "diff",
                "--quiet",
                "--no-ext-diff",
                revision,
                "--",
                "Package.swift",
                "Package.resolved",
                "Workspace.swift",
                ".xcode-version",
                "Tools/CI/ci-validation-jobs.json",
                ":(glob)**/package.json",
                ":(glob)**/playwright.config.ts",
                *PROJECT_MANIFESTS,
            ],
            cwd=root,
            capture_output=True,
        ).returncode:
            fallback = fallback or "Pinned revision differs from checkout manifests"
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

    additions = Declarations({})
    try:
        revisions = [
            comparison[key]
            for key in ("merge_base", "head_commit")
            if key in comparison
        ]
        if not revision:
            if not (audit or hypothetical):
                revisions.append(":index")
            revisions.append(":worktree")
        additions = load_declarations(
            root, *revisions, bundles=graph.bundles, paths=changed if audit else None
        )
    except InvalidDeclaration as error:
        errors.append(str(error))
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        fallback = (
            fallback or f"Cannot read ownership declarations ({type(error).__name__})"
        )
    try:
        graph.validate_shortcuts(artwork)
    except UnsafeShortcut as error:
        errors.append(str(error))
    unsafe = {path for path, regular in changed.items() if not regular}
    try:
        tools = tool_consumers.tool_comparison(root, changed, *revisions, audit=audit)
    except (
        KeyError,
        ValueError,
        OSError,
        TypeError,
        subprocess.SubprocessError,
    ) as error:
        tools = None
        warnings.append(f"Suite comparison unavailable ({type(error).__name__})")
    if tools is not None:
        # With core.filemode disabled the raw working-tree diff can omit a
        # transition that the independent lstat in tool discovery still sees.
        for path, history in tools["modes"].items():
            if set(history) - {"000000", "100644"}:
                unsafe.add(path)
        for path in comparison.get("executable_edits", ()):
            if ci_routing.proven_executable(path, tools, len(revisions)):
                unsafe.discard(path)
    trace = {}
    report = graph.select(
        list(changed),
        fallback=(errors[0] if errors else fallback or model_fallback),
        unsafe=unsafe,
        artwork=artwork,
        models=models,
        review_available=(root / MR_REVIEW_RUNNER).is_file(),
        additions=additions,
        trace=trace,
    )
    report["comparison"] = comparison
    report["graph"] = "current checkout manifests (including local edits)"
    indexed = time.monotonic()
    suites = {}
    try:
        sites = workspaces(root)
        for site, data in sites.items():
            for path, entry in trace.items():
                if path.startswith(data["path"] + "/"):
                    entry.setdefault("workspaces", []).append(site)
        suites = assignments(root, report, trace, unsafe, audit=audit)
        errors.extend(suites.pop("errors"))
        if tools is None:
            suites = {}
        else:
            suites["tools"] = tools
            errors.extend(
                project_consumers(
                    root,
                    suites,
                    trace,
                    revision=revision,
                    full=audit or bool(errors or fallback or model_fallback),
                )
            )
    except (
        KeyError,
        ValueError,
        OSError,
        TypeError,
        subprocess.SubprocessError,
    ) as error:
        # Partial assignments describe the original selection. Comparing them
        # with the widened inventory would report false omissions. Preserve any
        # proven errors separately and let CI treat the comparison as missing.
        suites = {}
        warnings.append(f"Suite comparison unavailable ({type(error).__name__})")
    if (errors or warnings) and not report["fallback_reason"]:
        report.update(
            graph.select(
                list(changed),
                fallback=(errors or warnings)[0],
                unsafe=unsafe,
                models=models,
                artwork=artwork,
                additions=additions,
                review_available=(root / MR_REVIEW_RUNNER).is_file(),
            )
        )
    if report["unowned_paths"]:
        warnings.append(
            f"{len(report['unowned_paths'])} input(s) have no proven consumer"
        )
    reason = report["mode"]
    if errors:
        reason = "invalid_policy"
    elif fallback or model_fallback or warnings and not report["unowned_paths"]:
        reason = "unavailable"
    elif audit:
        reason = "inventory"
    elif unsafe:
        reason = "unsafe_mode"
    elif any(x["kind"] == "global" for x in trace.values()):
        reason = "global"
    elif any(x["kind"] == "policy" for x in trace.values()):
        reason = "declaration"
    elif report["unowned_paths"]:
        reason = "unowned"
    report["explanation"] = {
        "version": 1,
        "hypothetical": hypothetical,
        "reason": reason,
        "violation": bool(errors),
        "errors": errors,
        "warnings": warnings,
        "paths": trace,
        **suites,
    }
    if not audit:
        return report
    return {
        "format_version": 1,
        **report["explanation"],
        "tracked": len(changed),
        "gaps": report["unowned_paths"],
        "global_inputs": [
            p for p, d in trace.items() if d["kind"] in {"global", "policy"}
        ],
        "redundant": [
            [p, *pair] for p, d in trace.items() for pair in d.get("redundant", [])
        ],
        "timings_ms": {
            "graph": round((graph_time - started) * 1000, 2),
            "ownership": round((indexed - graph_time) * 1000, 2),
            "assignments": round((time.monotonic() - indexed) * 1000, 2),
        },
    }


def repository_selection(root: Path, base: str, head: str | None) -> dict:
    changed, comparison, fallback = git_changes(root, base, head)
    if head and not comparison.get("head_commit"):
        raise ValueError("Cannot resolve requested preview head")
    return _select(root, changed, comparison=comparison, fallback=fallback)


def explain_path(root: Path, path: str) -> dict:
    item = PurePosixPath(path)
    if (
        not path
        or item.is_absolute()
        or ".." in item.parts
        or item.as_posix() != path
        or path == "."
    ):
        raise ValueError("Expected a normalized repository-relative file path")
    file = root / item
    if file.parent.resolve() != file.parent:
        raise ValueError("A repository path cannot traverse a symbolic link")
    try:
        mode = file.lstat().st_mode
    except FileNotFoundError:
        regular = True
    else:
        if stat.S_ISDIR(mode):
            raise ValueError("Expected a file, not a directory")
        regular = stat.S_ISREG(mode) and not (mode & 0o111)
    return _select(root, {path: regular}, comparison={}, hypothetical=True)


def audit_ownership(root: Path) -> dict:
    start = time.monotonic()
    raw = subprocess.check_output(["git", "ls-files", "--stage", "-z"], cwd=root)
    tracked = {}
    for entry in raw.split(b"\0"):
        if not entry:
            continue
        details, path = entry.split(b"\t", 1)
        mode, _, stage = details.split()
        if stage != b"0":
            raise ValueError("Unmerged files in the ownership inventory")
        tracked[os.fsdecode(path)] = mode == b"100644"
    if not tracked:
        raise ValueError("No tracked files in the ownership inventory")
    listed = time.monotonic()
    report = _select(root, tracked, comparison={}, audit=True)
    report["timings_ms"].update(
        listing=round((listed - start) * 1000, 2),
        total=round((time.monotonic() - start) * 1000, 2),
    )
    return report


def ownership_lines(info: dict) -> list[str]:
    lines = [f"Ownership: {info['reason']}"]
    for path, entry in info["paths"].items():
        lines.append(f"{path} [{entry['kind']}]")
        for name, chain in entry["chains"].items():
            lines.append(f"  {' -> '.join(chain)} -> {name}")
        for check in entry["checks"]:
            lines.append(f"  check: {check}")
        if "model" in entry:
            lines.append(f"  TLA+: {entry['model']}")
        if "workspaces" in entry:
            lines.append("  workspace: " + ", ".join(entry["workspaces"]))
        for source, name in entry.get("redundant", ()):
            lines.append(f"  redundant: {source} also names {name}")
    if tools := info.get("tools"):
        from Tools.CI.tool_consumers import comparison_lines

        lines.extend(comparison_lines(tools))
    if web := info.get("web"):
        from Tools.CI.web_selection import web_lines

        lines.extend(web_lines(web))
    for suite, count in info.get("repeated", {}).items():
        lines.append(f"Repeated {count} times: {suite}")
    for suite in info.get("omitted", ()):
        lines.append(f"Omitted from CI: {suite}")
    for level in ("warnings", "errors"):
        lines.extend(f"{level}: {text}" for text in info[level])
    for key in ("proposed", "effective"):
        if key == "proposed" and info.get(key) == info.get("effective"):
            continue
        if key in info:
            lines.append(f"{key.capitalize()} CI assignments (preview):")
            for row in info[key]:
                lines.append(
                    f"  {row['suite']} [{row['environment']}] -> {row['provider']} / {row['job']} / {row['step']} ({row['command']})"
                )
    if controls := info.get("controls"):
        lines.append("CI setup and gates (preview):")
        for row in controls:
            details = [
                f"{key} {row[key]}"
                for key in ("xcode", "runtime", "when")
                if key in row
            ]
            suffix = f" [{', '.join(details)}]" if details else ""
            lines.append(
                f"  {row['provider']} / {row['job']} / {row['step']} ({row['command']}){suffix}"
            )
    return lines


def describe(report: dict) -> str:
    lines = []
    if info := report.get("explanation"):
        if info["hypothetical"]:
            lines.append("Hypothetical edit (no tests run)")
        lines.extend(ownership_lines(info))
    lines += [f"Selection: {report['mode']}"]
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
