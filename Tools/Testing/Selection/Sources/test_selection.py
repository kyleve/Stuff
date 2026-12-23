"""Conservative, explainable selection of logical test bundles from Git changes."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path, PurePosixPath
import stat
import subprocess
import time

from Tools.InstallerKit.Registry.Sources.installer_inputs import (
    INSTALLER_HTML,
    SITE_INPUTS,
    installer_input,
    registered_artwork,
    artwork_paths,
)
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_origins import origin_lines, origins
from Tools.CI.Sources.ci_paths import (
    INDEPENDENT_INPUTS,
    SITE_ROOTS,
    REGION_COMMANDS,
    REGION_TOOLS,
    region_input,
    MR_REVIEW_ROOT,
    MR_REVIEW_RUNNER,
    documentation_path,
    group_test_root,
    independent_input,
    mr_review_path,
)
from Tools.CI.Sources.ci_declarations import (
    Declarations,
    InvalidDeclaration,
    load_declarations,
    ownership_input,
)
from Tools.repository import (
    WorkspaceError,
    tool_location,
    INSTALLER_WORKSPACE,
    PROJECT_MANIFESTS,
    git_changes,
    merge_tree,
)
from Tools.Testing.NativeGraph.Sources.native_graph import (
    NativeGraph,
    attribution_configs,
    global_build_input,
    input_prefix,
    owns_path,
    read_package,
    read_projects,
)
from Tools.TLA.Manifest.Sources.tla_selection import (
    TLA_ROOTS,
    affected_models,
    where_tla_spec,
)


SNAPSHOT_PLAN = ".circleci/snapshot-shards.json"
# This suite crosses standalone packages, the app transport and the renderer.
# Some inputs also have iOS consumers in the workspace graph.
MR_REVIEW_HOST = "MrReviewHostTests"


class UnsafeShortcut(ValueError):
    """An established shortcut conflicts with a native build input."""


class Graph(NativeGraph):
    def validate_shortcuts(self, artwork: set[str]) -> None:
        # Inspect roots, not just files present today. A new resource under
        # a broad glob can otherwise start bypassing the Mac on its first PR.
        for pattern in (
            self.resources
            | artwork
            | {root for roots in self.roots.values() for root in roots}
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
        patterns = set(SITE_INPUTS) | artwork | self.resources
        for roots in self.roots.values():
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
                    pattern in self.resources
                    and documentation_path(prefix + "/Future.md")
                )
            ):
                raise UnsafeShortcut(f"Native input overlaps a CI shortcut: {pattern}")

    def select(
        self,
        changed: list[str],
        *,
        scopes=None,
        regions=None,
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
        reverse = self.reverse_dependencies()
        # The host command also owns packages and the standalone Mac server.
        # A shared library may reach those without linking the iOS app.
        review_roots = tuple(
            f"{MR_REVIEW_ROOT}/{folder}/" for folder in ("API", "Portable", "Tools")
        )
        review_nodes = {
            node
            for node, roots in self.roots.items()
            if any(path.startswith(review_roots) for path in roots)
        }
        if "MrReview" in self.products:
            review_nodes.add(self.products["MrReview"])
        snapshots = sorted(
            name for name in self.bundles if name.endswith("SnapshotTests")
        )
        unit = sorted(set(self.bundles) - set(snapshots))
        all_tests = self.bundles | self.host_tests
        additions = additions or Declarations({})
        non_docs = {
            path
            for path in changed
            if not documentation_path(path, scopes)
            or path in (unsafe or ())
            or additions.consumers(path)
            or any(owns_path(pattern, path) for pattern in self.resources)
        }
        ordinary = {path for path in non_docs if not where_tla_spec(path)}
        checks = set()
        test_nodes = set(self.bundles.values())
        tests_only = bool(ordinary)
        for path in sorted(set(changed)):
            entry = {"owners": [], "chains": {}, "products": {}, "checks": []}
            if trace is not None:
                trace[path] = entry
            if path in (unsafe or ()):
                entry["unsafe_mode"] = True
            extra = additions.suites_for_path(path)
            if extra:
                entry["suite_declarations"] = {
                    key: sorted(names) for key, names in extra.items()
                }
            required = (
                set(regions.get(path, ()))
                if regions is not None
                else set(region_input(path, declared=additions.suites(path)).checks)
            )
            for key, names in extra.items():
                for name in sorted(names & required):
                    entry.setdefault("redundant", []).append([key, name])
                required.update(names & REGION_COMMANDS.keys())
            if path not in non_docs and not required:
                if extra:
                    entry["kind"] = "independent"
                else:
                    ignored.append(path)
                    entry["kind"] = "documentation"
                continue
            if PurePosixPath(path).name == ".ciconfig":
                entry["kind"] = "policy"
                fallback = fallback or f"ownership declaration: {path}"
                continue
            checks.update(required)
            entry["checks"] = sorted(required)
            rule = independent_input(path, scopes)
            if rule:
                checks.update(rule.checks)
                entry["checks"] = sorted(required.union(rule.checks))
                entry["route"] = rule.selection
            elif path != SNAPSHOT_PLAN and global_build_input(path):
                fallback = fallback or f"global test/build input: {path}"
                entry["kind"] = "global"
                continue
            owners = self.owners(path)
            if path == SNAPSHOT_PLAN:
                # Moving one suite can change the assignment on any snapshot
                # worker. Unit bundles never read the shard plan.
                owners.update(self.bundles[name] for name in snapshots)
                tests_only = False
            if path in self.attribution:
                entry["generated"] = self.attribution[path]
            generated = installer_input(path, artwork, scopes)
            if generated:
                if "ToolsSnapshotTests" not in self.bundles:
                    raise ValueError(
                        "generated site inputs have no ToolsSnapshotTests target"
                    )
                owners.add(self.bundles["ToolsSnapshotTests"])
                entry["generated"] = INSTALLER_HTML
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
            standalone = path == "mr-review" or path.startswith(review_roots)
            if review_available and (
                mr_review_path(path) or path in {"package.json", "package-lock.json"}
            ):
                selected.setdefault(MR_REVIEW_HOST, []).append(path)
                entry["chains"][MR_REVIEW_HOST] = [MR_REVIEW_RUNNER]
                if not owners and not path.endswith("/attribution-sources.json"):
                    if standalone:
                        if not related:
                            entry["kind"] = "host"
                            continue
                    elif PurePosixPath(path).name in (
                        "Package.swift",
                        "Package.resolved",
                    ):
                        # A second manifest can package the same sources for
                        # host tools. Its edges are outside the workspace dump.
                        owners.update(
                            self.bundles[name]
                            for name in self.family_bundles("MrReview")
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
                owners
                or rule
                or documentation_path(path, scopes)
                or where_tla_spec(path)
            )
            if unknown:
                # An extra native obligation alone cannot establish that an
                # unknown input has no other consumers.
                unowned.append(path)
                fallback = fallback or f"unowned input: {path}"
            entry["owners"] = sorted(owners)
            chains = self.consumers(owners, reverse)
            entry["products"] = {
                product: chains[node]
                for product, node in sorted(self.products.items())
                if node in chains
            }
            if review_available and MR_REVIEW_HOST not in entry["chains"]:
                reached_hosts = review_nodes.intersection(chains)
                if reached_hosts:
                    selected.setdefault(MR_REVIEW_HOST, []).append(path)
                    entry["chains"][MR_REVIEW_HOST] = [
                        *chains[min(reached_hosts)],
                        MR_REVIEW_RUNNER,
                    ]
            for source, names in related.items():
                for name in sorted(names):
                    node = self.bundles[name]
                    if node in chains:
                        entry.setdefault("redundant", []).append([source, name])
                    else:
                        chains[node] = [source, node]
            # Standalone Mac tools may also be literal Tuist targets. Keep
            # looking for shared consumers, but their host tests count even
            # when a server-only target has no iOS reverse dependencies.
            reached = (
                standalone
                and MR_REVIEW_HOST in entry["chains"]
                and not entry["products"]
            )
            for name, node in all_tests.items():
                if node in chains:
                    chain = chains[node]
                    if generated and name == "ToolsSnapshotTests":
                        chain = [INSTALLER_HTML, *chain]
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
        if fallback:
            checks.update(REGION_COMMANDS)
            for site in SITE_ROOTS:
                if any(path.startswith(site + "/") for path in non_docs):
                    checks.add("site " + site)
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


def validate_shortcuts(root: Path) -> None:
    graph = Graph.read(read_package(root), *read_projects(root))
    graph.add_attribution(attribution_configs(root))
    graph.validate_shortcuts(registered_artwork(root))


def registration_warnings(
    root: Path, graph: NativeGraph, tracked: dict, apps
) -> list[str]:
    """A conventional directory can suggest registration but never authorize it."""
    hosts = set()
    for path in tracked:
        parts = path.split("/")
        if len(parts) > 4 and parts[:2] == ["Apple", "Apps"] and parts[3] == "App":
            hosts.add("/".join(parts[:4]))
    for app in apps.values():
        directory = app.source_directory
        source = root / directory
        if source.resolve() != source:
            raise ValueError(f"Linked app host: {directory}")
        if not source.exists() and app.optional_source:
            continue
        if not source.is_dir() or not any(
            path.startswith(directory + "/")
            for path in graph.app_sources.get(app.product, ())
        ):
            raise ValueError(f"Missing {app.product} host target in {directory}")
        hosts.discard(directory)
    return [f"Unregistered app host: {directory}" for directory in sorted(hosts)]


def local_site_checks(sites: dict, web: dict | None, trace: dict) -> set[str]:
    """Plain ./test runs Astro and units once per site. Browser projects stay in CI."""
    selected = sites if web is None or web["full"] else web["sites"]
    checks = {"site " + sites[name]["path"] for name in selected}
    if web and "flyover:command" in web.get("integrations", []):
        checks.add("flyover command")
    # The native graph can still identify the renderer with a broken npm manifest.
    if any(entry.get("generated") == INSTALLER_HTML for entry in trace.values()):
        checks.add(f"site {INSTALLER_WORKSPACE}")
    return checks


def _select(
    root: Path,
    changed: dict[str, bool],
    *,
    comparison: dict,
    fallback: str = "",
    inventory: Inventory | None = None,
    hypothetical: bool = False,
    audit: bool = False,
) -> dict:
    prepared = prepare_selection(
        inventory or Inventory(root),
        comparison,
        fallback=fallback,
        hypothetical=hypothetical,
        audit_paths=changed if audit else None,
    )
    return evaluate(prepared, changed)


@dataclass(frozen=True)
class PreparedSelection:
    """Observations shared by changes evaluated against one verified checkout."""

    inventory: Inventory
    comparison: dict
    roles: dict
    revisions: tuple
    graph: Graph
    artwork: set
    additions: Declarations
    native_matches: bool
    fallback: str
    comparison_failed: bool
    errors: tuple
    warnings: tuple
    hypothetical: bool
    audit: bool
    started: float
    graph_time: float


def prepare_selection(
    inventory, comparison, *, fallback="", hypothetical=False, audit_paths=None
):
    started = time.monotonic()
    root = inventory.root
    comparison_failed = bool(fallback)
    revision = (
        comparison.get("head_commit")
        if not comparison.get("includes_local_changes")
        else None
    )
    audit = audit_paths is not None
    if revision:
        projects = read_projects(root)
    else:
        try:
            current = inventory.tree(":worktree")
            projects = [
                current.read(path.as_posix()).decode() for path in PROJECT_MANIFESTS
            ]
        except (KeyError, OSError, ValueError, subprocess.SubprocessError):
            # Git may be unavailable. Full execution still needs the runnable
            # bundles from this checkout and must stop if those cannot be read.
            fallback = fallback or "Cannot verify checkout inventory"
            projects = read_projects(root)
    graph = Graph.read(read_package(root), *projects)
    try:
        # A pinned deletion may have been recreated as an untracked local
        # file. The manifest diff below cannot see those local additions.
        graph.add_attribution(attribution_configs(root, tracked_only=bool(revision)))
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        fallback = (
            fallback or f"Cannot verify attribution outputs ({type(error).__name__})"
        )
    graph_time = time.monotonic()
    errors = []
    warnings = []
    native_matches = True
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
                ":(glob)**/attribution-sources.json",
                ":(glob)**/package.json",
                ":(glob)**/playwright.config.ts",
                *PROJECT_MANIFESTS,
            ],
            cwd=root,
            capture_output=True,
        ).returncode:
            native_matches = False
            fallback = fallback or "Pinned revision differs from checkout manifests"
    artwork = set()
    try:
        if audit:
            from Tools.InstallerKit.Registry.Sources.installer_apps import load_apps

            registry = root / ".github/installer-apps.json"
            if registry.resolve() != registry:
                raise ValueError("Installer registry uses a symbolic link")
            apps = load_apps(registry)
            artwork = artwork_paths(root, (app.presentation for app in apps.values()))
            warnings.extend(registration_warnings(root, graph, audit_paths, apps))
        else:
            artwork = registered_artwork(
                root, tree=inventory.tree(revision) if revision else None
            )
    except (
        OSError,
        KeyError,
        TypeError,
        ValueError,
        subprocess.SubprocessError,
    ) as error:
        if audit:
            errors.append(f"Invalid app registration: {error}")
        fallback = fallback or f"Cannot read installer artwork ({type(error).__name__})"

    additions = Declarations({})
    roles = {
        role: comparison[key]
        for role, key in (
            ("ancestor", "merge_base"),
            ("head", "head_commit"),
            ("target", "base_commit"),
        )
        if key in comparison
    }
    revisions = [roles[r] for r in ("ancestor", "head") if r in roles]
    if not revision:
        if not (audit or hypothetical):
            roles["index"] = ":index"
            revisions.append(":index")
        roles["worktree"] = ":worktree"
        revisions.append(":worktree")
    if "target" in roles and roles["target"] != roles.get("ancestor"):
        try:
            roles["merge"] = merge_tree(root, roles["target"], roles["head"])
        except (OSError, ValueError, subprocess.SubprocessError):
            # A conflict widens coverage. It cannot excuse invalid policy
            # in the head, index or working copy we can still inspect.
            fallback = fallback or "Cannot verify prospective merge"
        revisions = [roles[r] for r in ("target", "merge") if r in roles] + revisions
    try:
        additions = load_declarations(
            root,
            *revisions,
            bundles=graph.bundles,
            paths=audit_paths,
            inventory=inventory,
            historical=roles.get("ancestor")
            if roles.get("ancestor") != roles.get("head")
            else None,
        )
    except InvalidDeclaration as error:
        errors.append(str(error))
    except (KeyError, ValueError, OSError, subprocess.SubprocessError) as error:
        fallback = (
            fallback or f"Cannot read ownership declarations ({type(error).__name__})"
        )
    try:
        graph.validate_shortcuts(artwork)
    except UnsafeShortcut as error:
        errors.append(str(error))
    return PreparedSelection(
        inventory,
        comparison,
        roles,
        tuple(revisions),
        graph,
        artwork,
        additions,
        native_matches,
        fallback,
        comparison_failed,
        tuple(errors),
        tuple(warnings),
        hypothetical,
        audit,
        started,
        graph_time,
    )


def model_inputs(prepared, changed):
    if prepared.audit:
        return None, ""
    return affected_models(
        prepared.inventory.root,
        prepared.roles.get("head") if "worktree" not in prepared.roles else None,
        changed,
        base=prepared.comparison.get("merge_base"),
        full=prepared.comparison_failed,
        validation=prepared.inventory.models,
    )


def evaluate(prepared, changed, *, model_evidence=None):
    from Tools.CI.Sources.ci_suites import assignments, project_consumers, workspaces
    from Tools.CI.Sources import ci_routing, tool_consumers

    inventory = prepared.inventory
    root = inventory.root
    comparison = prepared.comparison
    revision = prepared.roles.get("head") if "worktree" not in prepared.roles else None
    graph, artwork = prepared.graph, prepared.artwork
    revisions, roles, additions = prepared.revisions, prepared.roles, prepared.additions
    fallback, comparison_failed = prepared.fallback, prepared.comparison_failed
    errors, warnings = list(prepared.errors), list(prepared.warnings)
    audit, hypothetical = prepared.audit, prepared.hypothetical
    models, model_fallback = model_evidence or model_inputs(prepared, changed)
    unsafe = {path for path, regular in changed.items() if not regular}
    web_edit = any(path.startswith("Web/") for path in changed)
    edges = {}
    try:
        tools = tool_consumers.tool_comparison(
            root,
            changed,
            *revisions,
            audit=audit,
            additions=additions,
            inventory=inventory,
            edges=edges,
        )
    except (
        KeyError,
        ValueError,
        OSError,
        TypeError,
        subprocess.SubprocessError,
    ) as error:
        tools = None
        cause = (
            str(error) if isinstance(error, WorkspaceError) else type(error).__name__
        )
        warnings.append(f"Suite comparison unavailable ({cause})")
        if web_edit:
            fallback = fallback or "Cannot verify installer renderer inputs"
    if tools is not None:
        # With core.filemode disabled the raw working-tree diff can omit a
        # transition that the independent lstat in tool discovery still sees.
        for path, history in tools["modes"].items():
            if set(history) - {"000000", "100644"}:
                unsafe.add(path)
        for path in comparison.get("executable_edits", ()):
            if ci_routing.proven_executable(path, tools, len(revisions)) or (
                path in graph.scripts
                and tools["modes"].get(path) == ["100755"] * len(revisions)
            ):
                unsafe.discard(path)
        if hypothetical:
            # --explain models a content edit to the current file. A real
            # comparison also checks the mode in each revision above.
            for path in graph.scripts & unsafe:
                if tools["modes"].get(path) == ["100755"]:
                    unsafe.discard(path)
    review_available = (root / MR_REVIEW_RUNNER).is_file()
    if revision:
        from Tools.CI.Sources.ci_changes import review_runner

        review_available = review_runner(inventory, revision)
    trace = {}
    report = graph.select(
        list(changed),
        fallback=(errors[0] if errors else fallback or model_fallback),
        unsafe=unsafe,
        artwork=artwork,
        models=models,
        review_available=review_available,
        additions=additions,
        trace=trace,
        regions=tools.get("region_checks") if tools else None,
        scopes=tools.get("scopes") if tools else None,
    )
    report["comparison"] = comparison
    report["graph"] = "current checkout manifests (including local edits)"
    indexed = time.monotonic()
    suites = {}
    sites = {}
    try:
        sites = workspaces(root, revision=revision, inventory=inventory)
        for site, data in sites.items():
            for path, entry in trace.items():
                if path.startswith(data["path"] + "/"):
                    entry.setdefault("workspaces", []).append(site)
        suites = assignments(
            root,
            report,
            trace,
            unsafe,
            audit=audit,
            graph=graph,
            review_available=review_available,
            comparison_failed=comparison_failed,
            tools=tools,
            scopes=tools.get("scopes") if tools else None,
        )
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
                    packages=sites,
                    inventory=inventory,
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
        cause = (
            str(error) if isinstance(error, WorkspaceError) else type(error).__name__
        )
        warnings.append(f"Suite comparison unavailable ({cause})")
    if (errors or warnings) and not report["fallback_reason"]:
        report.update(
            graph.select(
                list(changed),
                fallback=(errors or warnings)[0],
                unsafe=unsafe,
                models=models,
                artwork=artwork,
                additions=additions,
                review_available=review_available,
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
    if not audit:
        from Tools.CI.Sources.ci_paths import HELPERS, TOOL_CHECKS, tool_checks

        local = report["independent_checks"]
        extra = set()
        # A failed diff cannot justify narrowing tool checks. Otherwise
        # keep readers even when the diff contains no tool files.
        if comparison_failed or (
            suites
            and tools["required"]
            and tools.get("assigned")
            and TOOL_CHECKS.isdisjoint(local)
        ):
            extra.add("tool groups")
        if (set(local) | extra) & TOOL_CHECKS:
            assigned = {row["suite"] for row in suites.get("effective", ())}
            for suite in tool_checks("all"):
                if comparison_failed or suite in assigned:
                    extra.add("CircleCI helper tests" if suite == HELPERS else suite)
        if SNAPSHOT_PLAN in changed:
            extra.add("snapshot-shards:check")
        extra.update(local_site_checks(sites, suites.get("web"), trace))
        local.extend(sorted(extra.difference(local)))
    # Historical v1 consumers still read both names for the same assignment.
    if "effective" in suites:
        suites["proposed"] = suites["effective"]
    report["explanation"] = {
        "version": 1,
        "hypothetical": hypothetical,
        "reason": reason,
        "violation": bool(errors),
        "errors": errors,
        "warnings": warnings,
        "products": sorted(graph.products),
        "paths": trace,
        **suites,
    }
    if not audit:
        report["explanation"]["origins"] = origins(
            comparison,
            roles,
            inventory,
            additions,
            tools,
            trace,
            graph,
            artwork,
            native_matches=prepared.native_matches,
            edges=edges,
            sites=sites,
        )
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
            "graph": round((prepared.graph_time - prepared.started) * 1000, 2),
            "ownership": round((indexed - prepared.graph_time) * 1000, 2),
            "assignments": round((time.monotonic() - indexed) * 1000, 2),
        },
    }


def repository_selection(root: Path, base: str, head: str | None) -> dict:
    inventory = Inventory(root)
    if not head:
        try:
            inventory.tree(":index")
            inventory.tree(":worktree")
        except (OSError, ValueError, subprocess.SubprocessError):
            return _full_retry(root, None, "Cannot capture local changes")
    changed, comparison, fallback = git_changes(root, base, head)
    if head and not comparison.get("head_commit"):
        raise ValueError("Cannot resolve requested preview head")
    if fallback:
        fallback += ". Run the full suite."
    report = _select(
        root, changed, comparison=comparison, fallback=fallback, inventory=inventory
    )
    if not head:
        try:
            inventory.check_stable()
        except (OSError, ValueError, subprocess.SubprocessError):
            # The diff may describe neither version. Keep the failure visible
            # and rebuild the full runnable inventory from a fresh observation.
            if report["explanation"]["violation"]:
                return report
            return _full_retry(root, comparison, "Local files changed during selection")
    return report


def _full_retry(root, comparison, reason):
    # Even a full assignment enumerates specific suites. If a second edit
    # invalidates that list, stop instead of returning a stale inventory.
    inventory = Inventory(root)
    changed = {}
    if comparison:
        inventory.tree(":index")
        inventory.tree(":worktree")
        base = comparison["base"]
        changed, comparison, _ = git_changes(
            root, comparison.get("base_commit", base), None
        )
        comparison["base"] = base
    report = _select(
        root,
        changed,
        comparison=comparison or {},
        inventory=inventory,
        fallback=f"{reason}. Run the full suite.",
    )
    inventory.check_stable()
    return report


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
    inventory = Inventory(root)
    inventory.tree(":worktree")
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
    report = _select(
        root, {path: regular}, comparison={}, hypothetical=True, inventory=inventory
    )
    inventory.check_stable()
    return report


def audit_ownership(root: Path) -> dict:
    start = time.monotonic()
    inventory = Inventory(root)
    tracked = {
        path: mode == "100644" for path, mode in inventory.tree(":index").modes.items()
    }
    if not tracked:
        raise ValueError("No tracked files in the ownership inventory")
    listed = time.monotonic()
    report = _select(root, tracked, comparison={}, audit=True, inventory=inventory)
    inventory.check_stable()
    report["timings_ms"].update(
        listing=round((listed - start) * 1000, 2),
        total=round((time.monotonic() - start) * 1000, 2),
    )
    return report


def ownership_lines(info: dict) -> list[str]:
    lines = [f"Ownership: {info['reason']}"]
    for path, entry in info["paths"].items():
        lines.append(f"{path} [{entry['kind']}]")
        if path_output := entry.get("generated"):
            lines.append(f"  generates: {path_output}")
        for name, chain in entry.get("products", {}).items():
            lines.append(f"  affected app: {name} via {' -> '.join(chain)}")
        if (
            entry["kind"] in {"global", "policy"}
            or entry.get("unsafe_mode")
            or (entry["kind"] == "gap" and not entry["owners"])
        ):
            lines.append("  app impact uncertain")
        elif info.get("products") and not entry["products"]:
            lines.append("  no shipping app reached")
        for name, chain in entry["chains"].items():
            lines.append(f"  {' -> '.join(chain)} -> {name}")
        for check in entry["checks"]:
            lines.append(f"  check: {check}")
        if "model" in entry:
            lines.append(f"  TLA+: {entry['model']}")
        if "workspaces" in entry:
            lines.append("  workspace: " + ", ".join(entry["workspaces"]))
        for source, names in entry.get("suite_declarations", {}).items():
            lines.append(f"  {source} adds {', '.join(names)}")
        for source, name in entry.get("redundant", ()):
            lines.append(f"  redundant: {source} also names {name}")
    if tools := info.get("tools"):
        from Tools.CI.Sources.tool_consumers import comparison_lines

        lines.extend(comparison_lines(tools))
    lines.extend(origin_lines(info.get("origins")))
    if web := info.get("web"):
        from Tools.CI.Sources.web_selection import web_lines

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
