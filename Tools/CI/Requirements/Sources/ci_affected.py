"""Derive whole-suite evidence per version. No scheduler consumes this proposal."""

from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass, field
import fnmatch
import subprocess
import sys

from Tools.CI.Sources.ci_declarations import (
    InvalidDeclaration,
    tree_declarations,
    ownership_input,
)
from Tools.CI.Sources.ci_paths import (
    independent_input,
    installer_preflight_input,
    tool_checks,
    HOST_FILES,
    UnsafeShortcut,
    validate_native_inputs,
)
from Tools.CI.Requirements.Sources.ci_targets import REGULAR, Link, Targets
from Tools.CI.Sources.ci_test_boundaries import (
    private_owner,
    python_imports,
    ruby_imports,
)
from Tools.CI.Sources.web_selection import FLYOVER_COMMAND
from Tools.InstallerKit.Registry.Sources.installer_inputs import (
    INSTALLER_HTML,
    fixture_digest,
)
from Tools.Testing.NativeGraph.Sources.native_graph import (
    NativeGraph,
    attribution_outputs,
    global_build_input,
    read_package,
)
from Tools.TLA.Manifest.Sources.tla_selection import model_change, where_tla_spec
from Tools.repository import (
    ASTRO_LAUNCHERS,
    FIXTURE_INPUTS,
    WEB_SOURCES,
    UnmergedIndex,
    PROJECT_MANIFESTS,
    documentation_path,
    tool_location,
)


UNAVAILABLE = (OSError, KeyError, TypeError, ValueError, subprocess.SubprocessError)


@dataclass
class Requirements:
    reasons: dict = field(default_factory=dict)
    also: dict = field(default_factory=dict)
    joins: dict = field(default_factory=dict)
    policy: dict = field(default_factory=dict)
    widen: dict = field(default_factory=lambda: defaultdict(set))
    violations: set = field(default_factory=set)
    notes: list = field(default_factory=list)

    def suites(self, path):
        return self.reasons[path].keys() | self.policy.get(path, {}).keys()

    def json(self):
        return {
            "reasons": self.reasons,
            "also": self.also,
            "joins": self.joins,
            "policy": self.policy,
            "widen": {scope: sorted(why) for scope, why in self.widen.items() if why},
            "violations": sorted(self.violations),
            "notes": self.notes,
        }


def _verify_package(inventory, execution):
    # SwiftPM executes the local manifest even when replaying a pinned change.
    # It can also prefer an ignored, version-specific manifest.
    local = inventory.tree(":worktree")
    manifest, alternate = "Package.swift", "Package@swift-*.swift"
    if (
        local.modes.get(manifest) != "100644"
        or execution.modes.get(manifest) != "100644"
        or local.read(manifest) != execution.read(manifest)
    ):
        raise ValueError("Cannot verify Package.swift against the execution tree")
    if any(inventory.root.glob(alternate)) or fnmatch.filter(
        execution.modes, alternate
    ):
        raise ValueError("Cannot verify a version-specific Swift package manifest")
    inventory.check_stable()


def execution_package(inventory, execution):
    if sys.platform != "darwin":
        raise ValueError("SwiftPM requires a Mac")
    _verify_package(inventory, execution)
    package = read_package(inventory.root, timeout=60)
    _verify_package(inventory, execution)
    return package


def _native(graph, execution, package):
    tree = graph.tree
    # Only reuse the local SwiftPM dump for identical manifests. Literal project
    # declarations and resource membership remain usable even without that dump.
    if package is not None and (
        tree.modes.get("Package.swift") != "100644"
        or tree.read("Package.swift") != execution.read("Package.swift")
        or fnmatch.filter(tree.modes, "Package@swift-*.swift")
    ):
        graph.gaps["native"].add("Different Package.swift")
        package = None
    projects = [tree.read(p.as_posix()).decode() for p in PROJECT_MANIFESTS]
    native = NativeGraph.read(package or {"targets": [], "products": []}, *projects)
    configs = [
        p
        for p in tree.modes
        if p.endswith("/attribution-sources.json") and not p.startswith("Plans/")
    ]
    try:
        native.add_attribution(
            attribution_outputs(
                configs, tree.read, lambda path: tree.modes.get(path) in REGULAR
            )
        )
    except UNAVAILABLE as error:
        graph.gaps["native"].add(f"Cannot verify attribution: {error}")
    graph.native(native)
    try:
        validate_native_inputs(native, graph.artwork)
    except UnsafeShortcut as error:
        graph.errors.add(str(error))


def _policies(path, graph, suites):
    """Mandatory checks never stand in for proof of an owner or a reader."""
    if not documentation_path(path):
        if installer_preflight_input(path):
            for name in ("installer:deployed", "installer:proposed"):
                yield name, path, "unsigned preflight"
        if (rule := independent_input(path)) and rule.selection == "architecture":
            for name in rule.checks:
                yield name, rule.root, "architecture"
        launcher = "/" not in path and graph.tree.modes.get(path) == "100755"
        if "PublicCommands" in graph.groups and (
            launcher
            or path.startswith("Tools/")
            and not private_owner(path)
            and not path.startswith("Tools/Tests/")
        ):
            yield "group:PublicCommands", path, "public commands"
    for suite in sorted(suites):
        if suite.startswith("group:"):
            for check in tool_checks(suite[6:]):
                yield check, suite, "group checks"


def _evidence(chains):
    for chain, roles in chains.items():
        yield [
            dict(
                reader=edge.reader.removeprefix("suite:"),
                source=edge.source,
                rule=edge.rule,
                roles=sorted(roles),
            )
            for edge in chain
        ]


class AffectedModules:
    """Observe each tree once. Only complete paths may cross the version boundary."""

    def __init__(self, inventory, roles, execution, *, fallback=""):
        self.current = execution
        self.gaps = defaultdict(set)
        self.violations = set()
        self.graphs = {}
        observed = {}
        self.runnable = None
        if fallback:
            self.gaps["full"].add(fallback)
        for role, revision in roles.items():
            try:
                try:
                    tree = inventory.tree(revision)
                except UnmergedIndex as error:
                    self.gaps["full"].add(str(error))
                    tree = inventory.tree(":stage0")
            except UNAVAILABLE as error:
                self.gaps["full"].add(f"Missing {role}: {error}")
                continue
            if tree not in observed:
                observed[tree] = Targets(tree)
            graph = observed[tree]
            self.graphs.setdefault(graph, set()).add(role)
            if role == execution:
                self.runnable = graph
        self.execution = self.runnable.tree if self.runnable else None
        self.package = None
        if self.execution is None:
            self.gaps["full"].add("Execution checkout unavailable")
        elif any("Package.swift" in tree.modes for tree in observed):
            try:
                self.package = execution_package(inventory, self.execution)
            except UNAVAILABLE as error:
                self.gaps["native"].add(f"{execution}: {error}")
        for graph, names in self.graphs.items():
            self._observe(inventory, graph, names)
        self.groups = self.runnable.groups if self.runnable else {}
        self.sites = self.runnable.sites if self.runnable else {}

    def _observe(self, inventory, graph, names):
        label = ", ".join(sorted(names))
        root, tree = inventory.root, graph.tree
        graph.additions, issues = tree_declarations(inventory, tree)
        for error in issues:
            if isinstance(error, InvalidDeclaration):
                graph.errors.add(str(error))
            else:
                graph.gaps["full"].add(f"Cannot read declarations: {error}")

        # Failure of one source of facts must not erase the others.
        for scope, discover, args in (
            ("full", graph.tools, (inventory, graph.additions)),
            ("full", graph.imports, (inventory, python_imports)),
            ("full", graph.imports, (inventory, ruby_imports)),
            ("web", graph.websites, (inventory,)),
            ("native", graph.installer, (root,)),
            ("full", graph.models, (inventory,)),
        ):
            try:
                discover(*args)
            except UNAVAILABLE as error:
                graph.gaps[scope].add(f"Cannot read {discover.__name__}: {error}")
        if graph.gaps["web"]:
            graph.gaps["native"].add("Unverified installer HTML inputs")
            graph.gaps["tools"].add("Unverified inputs to site builds")
        if "Package.swift" in tree.modes or any(
            p.as_posix() in tree.modes for p in PROJECT_MANIFESTS
        ):
            try:
                _native(graph, self.execution, self.package)
            except UNAVAILABLE as error:
                graph.gaps["native"].add(f"Cannot read native graph: {error}")
        graph.validate()
        strict = names & {"head", "index", "worktree", "merge", self.current}
        for error in graph.errors:
            issue = f"{error} ({label})"
            if strict:
                self.violations.add(issue)
            else:
                self.gaps["full"].add(issue)
        for scope, problems in graph.gaps.items():
            self.gaps[scope].update(f"{label}: {problem}" for problem in problems)

    def select(self, paths, *, unsafe=()):
        result = Requirements(violations=set(self.violations))
        for scope, causes in self.gaps.items():
            result.widen[scope].update(causes)
        if not paths:
            result.widen["full"].add("No comparable changes")
        for path in sorted(set(paths)):
            if path in unsafe or ownership_input(path) or global_build_input(path):
                result.widen["full"].add(f"Policy or unsafe mode: {path}")
            self._select_path(path, result)
        return result

    def _select_path(self, path, result):
        proofs = defaultdict(lambda: defaultdict(set))
        policies = defaultdict(lambda: defaultdict(set))
        joins = defaultdict(set)
        present = False
        for graph, roles in self.graphs.items():
            mode = graph.tree.modes.get(path)
            if (
                where_tla_spec(path)
                and graph.model_inputs
                and self.runnable
                and self.runnable.model_inputs
                and (
                    reason := model_change(
                        graph.model_inputs, self.runnable.model_inputs
                    )
                )
            ):
                for name in self.runnable.model_suites:
                    policies[name][(path, reason)].update(roles)
            suites = set()
            owned_reader = False
            other_paths = []
            for suite, chain in graph.walk(path, joins=other_paths):
                proofs[suite][chain].update(roles)
                suites.add(suite)
                owned_reader |= chain[-1].rule != "declaration"
            for chain in other_paths:
                joins[chain].update(roles)
            # A current rule can apply to an old path, even after deletion.
            if mode not in REGULAR or documentation_path(path):
                for rules in (
                    graph.additions.for_path,
                    graph.additions.suites_for_path,
                ):
                    for source, names in rules(path).items():
                        for suite in sorted(names):
                            proofs[suite][
                                (Link("suite:" + suite, source, "declaration"),)
                            ].update(roles)
            for suite, source, rule in _policies(
                path, graph, suites | graph.additions.suites(path)
            ):
                policies[suite][(source, rule)].update(roles)
            if not mode or mode == "000000":
                continue
            present = True
            label = ", ".join(sorted(roles))
            if mode != "100644":
                result.widen["full"].add(f"Unsafe mode {mode} for {path} ({label})")
            if not documentation_path(path) and (
                path not in graph.owned or not owned_reader
            ):
                result.widen["full"].add(f"Unknown owner or reader: {path} ({label})")
            location = tool_location(path)
            if (
                location
                and not documentation_path(path)
                and (
                    location.section == "Resources"
                    or "/Tests/Fixtures/" in path
                    or not path.endswith(
                        (".py", ".rb", ".sh", ".swift", FIXTURE_INPUTS, *WEB_SOURCES)
                    )
                )
            ):
                result.widen["tools"].add(f"Unisolated tool data: {path} ({label})")
        if not present:
            result.widen["full"].add(f"Missing input: {path}")
        result.reasons[path] = {}
        if joins:
            result.joins[path] = list(_evidence(joins))
        for suite, chains in sorted(proofs.items()):
            primary, *others = _evidence(chains)
            result.reasons[path][suite] = primary
            if others:
                result.also.setdefault(path, {})[suite] = others
            if not any(self.current in names for names in chains.values()):
                versions = sorted(set().union(*chains.values()))
                result.notes.append(
                    f"{path} → {suite} has a reader only in {', '.join(versions)}"
                )
        for suite, records in sorted(policies.items()):
            result.policy.setdefault(path, {})[suite] = [
                dict(source=source, rule=rule, roles=sorted(names))
                for (source, rule), names in sorted(records.items())
            ]
        runnable_files = {**HOST_FILES, "flyover:command": FLYOVER_COMMAND[-1]}
        for suite in result.suites(path):
            if (
                self.execution
                and suite in runnable_files
                and self.execution.modes.get(runnable_files[suite]) not in REGULAR
            ):
                result.widen["full"].add(f"Missing host reader: {suite} for {path}")
            if suite.startswith("group:") and suite[6:] not in self.groups:
                result.widen["tools"].add(f"Missing group: {suite[6:]} for {path}")
            if suite.startswith("site:") and suite[5:] not in self.sites:
                result.widen["web"].add(f"Missing site: {suite} for {path}")
            if (
                self.runnable
                and suite.startswith("tla:")
                and suite not in self.runnable.model_suites
            ):
                result.widen["full"].add(f"Missing model: {suite} for {path}")
            if (
                self.runnable
                and suite.endswith("Tests")
                and ":" not in suite
                and suite not in self.runnable.native_suites
            ):
                result.widen["native"].add(f"Missing bundle: {suite} for {path}")

    def execution_inputs(self):
        """Runnable targets, environment and fixture bytes come from one checkout."""
        graph = self.runnable
        if not graph:
            return None
        setup = {}
        for key, launchers in (("npm", ASTRO_LAUNCHERS), ("bundler", ("Gemfile",))):
            present = [
                p for p in launchers if graph.tree.modes.get(p, "000000") != "000000"
            ]
            sources = [*present, "package.json"] if key == "npm" else present
            consumers = {
                name[6:]
                for source in sources
                for name, _ in graph.walk(source)
                if name.startswith("group:")
            }
            if (
                len(present) != 1
                or graph.tree.modes[present[0]] != "100644"
                or not consumers
                or graph.gaps["tools"]
                or graph.gaps["full"]
                or graph.errors
            ):
                consumers = set(self.groups)
            setup[key] = sorted(consumers & self.groups.keys())
        # An import introduced only by main can require a page from this PR.
        # Hash the union of complete input walks using only execution bytes.
        paths = set().union(*(g.inputs(INSTALLER_HTML) for g in self.graphs))
        fixture = {"paths": sorted(paths)}
        if paths and not any(self.gaps.values()) and not self.violations:
            try:
                graph.tree.load(paths)
                fixture["sha256"] = fixture_digest(paths, graph.tree.read)
            except UNAVAILABLE as error:
                fixture["unavailable"] = f"Cannot read execution inputs: {error}"
        return {
            "groups": {
                name: sorted(languages) for name, languages in self.groups.items()
            },
            "sites": graph.site_inputs,
            "hosts": sorted(graph.host_suites),
            "native": sorted(graph.native_suites - graph.host_suites),
            "models": sorted(graph.model_suites),
            "setup": setup,
            "fixture": fixture,
        }
