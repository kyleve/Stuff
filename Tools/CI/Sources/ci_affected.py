"""Compare whole-suite requirements. No runner or skip decision consumes this index."""

from __future__ import annotations

from collections import defaultdict, deque
from dataclasses import dataclass, field
import subprocess

from Tools.CI.Sources.ci_changes import installer_preflight_input
from Tools.CI.Sources.ci_declarations import ownership_input
from Tools.CI.Sources.ci_paths import (
    HELPERS,
    HOST_FILES,
    REGION_COMMANDS,
    direct_tool_check,
    documentation_path,
    region_input,
    tool_checks,
)
from Tools.CI.Sources.ci_test_boundaries import (
    private_owner,
    python_imports,
    ruby_imports,
)
from Tools.CI.Sources.web_selection import FLYOVER_COMMAND, integrations
from Tools.InstallerKit.Registry.Sources.installer_inputs import INSTALLER_HTML
from Tools.Pages.SiteRegistry.Sources.sites import publication_sites
from Tools.TLA.Manifest.Sources.tla_selection import affected_models
from Tools.repository import (
    FIXTURE_INPUTS,
    INSTALLER_WORKSPACE,
    PROJECT_MANIFESTS,
    fixture_inputs,
    fixture_reader,
    test_group,
    tool_location,
    workspace_test,
    workspace_guidance,
)


@dataclass
class Requirements:
    # Preserve positive evidence even if uncertainty forces a broader run.
    reasons: dict = field(default_factory=dict)
    also: dict = field(default_factory=dict)
    widen: dict = field(default_factory=lambda: defaultdict(set))
    violations: set = field(default_factory=set)

    def require(self, path, name, source, rule, roles, *, via=()):
        chain = [*via, dict(reader=name, source=source, rule=rule, roles=sorted(roles))]
        first = self.reasons.setdefault(path, {}).setdefault(name, chain)
        if first != chain:
            self.also.setdefault(path, {}).setdefault(name, []).append(chain)

    def json(self):
        return {
            "reasons": self.reasons,
            "also": self.also,
            "widen": {scope: sorted(why) for scope, why in self.widen.items() if why},
            "violations": sorted(self.violations),
        }


_DIRECT = (
    tool_checks("all").keys()
    | REGION_COMMANDS.keys()
    | HOST_FILES.keys()
    | {"flyover:command"}
)


def _product(path):
    location = tool_location(path)
    if location and location.section == "Sources":
        return "product:" + location.module
    return None


def _consumer(path):
    owner = private_owner(path)
    if owner == ".circleci":
        return HELPERS
    if owner and ("/" not in owner or path.startswith("Tools/")):
        return "group:" + owner.partition("/")[0]
    return _product(path) or path


class AffectedModules:
    """Compile producer → consumer edges once. Only products propagate product edits."""

    def __init__(
        self,
        inventory,
        roles,
        execution,
        additions,
        *,
        web_edges=None,
        web_gaps=(),
        unverified_readers=(),
    ):
        self.links = defaultdict(lambda: defaultdict(set))
        self.gaps = defaultdict(set)
        self.violations = set()
        self.gaps["web"].update(web_gaps)
        self.web_readers = {
            path for (path, reader) in (web_edges or {}) if reader.startswith("Web/")
        }
        self.gaps["tools"].update(
            f"Unverified reader: {path}" for path in unverified_readers
        )
        self.declarations = additions
        self.groups = defaultdict(set)
        self.current = execution
        self.revisions = roles
        self.sites = {}
        self.model_validation = inventory.models
        self.root = inventory.root
        self.inputs = defaultdict(set)
        trees = defaultdict(set)
        for role, revision in roles.items():
            try:
                trees[inventory.tree(revision)].add(role)
            except (OSError, KeyError, ValueError, subprocess.SubprocessError) as error:
                self.gaps["full"].add(f"Missing {role}: {error}")
        for tree, observed in trees.items():
            try:
                self._index(inventory, tree, observed)
            except (OSError, KeyError, ValueError, subprocess.SubprocessError) as error:
                self.gaps["full"].add(f"Incomplete {sorted(observed)}: {error}")
        # Retain known cross-site imports until workspace privacy is enforceable.
        # Never use an inferred file absence to exclude a site.
        for (path, reader), evidence in (web_edges or {}).items():
            if reader.startswith("Web/") and path.startswith("Web/"):
                for (source, kind), versions in evidence.items():
                    observed = {
                        role
                        for tree, names in trees.items()
                        if tree.identity in versions
                        for role in names
                    }
                    self._edge(path, reader, source, kind, observed)
                    if not observed:
                        self.gaps["web"].add(f"Unverified web reader: {reader}")
        if not any(execution in observed for observed in trees.values()):
            self.gaps["full"].add("Execution checkout unavailable")
        # Never evaluate a historical Swift package to fill in missing facts.
        for path in (
            "Package.swift",
            "Package.resolved",
            "Workspace.swift",
            *(p.as_posix() for p in PROJECT_MANIFESTS),
        ):
            try:
                if (
                    len(
                        {
                            tree.read(path) if path in tree.modes else None
                            for tree in trees
                        }
                    )
                    > 1
                ):
                    self.gaps["native"].add(f"Different native manifests: {path}")
            except (OSError, KeyError, ValueError, subprocess.SubprocessError):
                self.gaps["native"].add(f"Unreadable native manifest: {path}")

    def _edge(self, provider, reader, source, rule, roles):
        if provider != reader:
            self.links[provider][reader, source, rule].update(roles)

    def _index(self, inventory, tree, roles):
        current = self.current in roles
        files, failures, compiler = inventory.sources_for(tree)
        self.gaps["full"].update(failures)
        groups = {group for path in tree.modes if (group := test_group(path))}
        host_groups = {
            private_owner(script): check
            for check, script in HOST_FILES.items()
            if script in tree.modes
        }
        for path, mode in tree.modes.items():
            if mode not in ("100644", "100755"):
                continue
            self.inputs[path].update(roles)
            if current and (group := test_group(path)):
                self.groups[group].add("ruby" if path.endswith(".rb") else "python")
            if host := host_groups.get(private_owner(path)):
                self._edge(path, host, path, "host test", roles)
            if check := direct_tool_check(path):
                self._edge(path, check, path, "direct", roles)
            if documentation_path(path):
                continue
            node = _consumer(path)
            self._edge(path, node, path, "owner", roles)
            if path.startswith("Tools/") and not private_owner(path):
                # Resources have both their module's readers and direct readers,
                # e.g. a shared example imported by website tests.
                location = tool_location(path)
                module = location.module if location else path.split("/")[1]
                group = module.partition("/")[0]
                if location or group in groups:
                    product = "product:" + module
                    if node != product:
                        self._edge(path, product, path, "resource", roles)
                    self._edge(
                        product,
                        "group:" + group,
                        "Tools/" + module,
                        "product tests",
                        roles,
                    )
            if path.startswith(".circleci/") and path.endswith(".py"):
                self._edge(path, HELPERS, path, "helper", roles)
            declared = {
                name
                for source, suites in self.declarations.suites_for_path(path).items()
                for name in suites
                if any(
                    self.revisions[role] in self.declarations.origins[source, name]
                    for role in roles
                )
            }
            region = region_input(path, compiler, declared=declared)
            if region.tool_scope == "tool groups":
                self._edge(path, "group:RegionKit", path, "generator tools", roles)
            for check in region.checks:
                self._edge(path, check, path, "generator", roles)
            if path.endswith(FIXTURE_INPUTS) and path in files:
                reader = fixture_reader(path)
                for item in [path, *fixture_inputs(files[path])]:
                    if (
                        tree.modes.get(item) not in ("100644", "100755")
                        or reader not in files
                    ):
                        self.gaps["tools"].add(
                            f"Missing fixture input {item} for {reader}"
                        )
                    self._edge(item, _consumer(reader), path, "fixture", roles)
        for parser in (python_imports, ruby_imports):
            facts = parser(inventory, tree)
            if current:
                self.violations.update(facts.errors)
            else:
                self.gaps["tools"].update(facts.errors)
            self.gaps["tools"].update(facts.gaps)
            for reader, target in facts.edges:
                self._edge(
                    _product(target) or target,
                    _consumer(reader),
                    reader,
                    "import",
                    roles,
                )
        if "package.json" in tree.modes:
            sites = tree.workspaces()
            if current:
                self.sites = sites
            published = publication_sites(sites)
            for name, site in sites.items():
                prefix = site["path"] + "/"
                manifest = prefix + "package.json"
                product = "workspace:" + name
                self._edge(product, "site:" + name, manifest, "workspace", roles)
                self._integrations(product, name, published, roles)
                for field in (
                    "dependencies",
                    "peerDependencies",
                    "optionalDependencies",
                    "devDependencies",
                ):
                    deps = site.get(field, {})
                    if not isinstance(deps, dict):
                        self.gaps["web"].add(f"Invalid {field}: {manifest}")
                        continue
                    for provider in deps.keys() & sites.keys():
                        self._edge(
                            "workspace:" + provider, product, manifest, field, roles
                        )
                for path in tree.modes:
                    if workspace_guidance(path) and path not in self.web_readers:
                        continue
                    if path.startswith(prefix) and not documentation_path(path):
                        target = "site:" + name if workspace_test(path) else product
                        self._edge(path, target, manifest, "workspace", roles)

        # The shell regression invokes the exporter and a simulated capture.
        # Neither is an import of the shell script by the application.
        shell = FLYOVER_COMMAND[-1]
        if shell in files:
            self._edge(shell, "flyover:command", shell, "export", roles)
            for site in tree.workspaces() if "package.json" in tree.modes else ():
                if "flyover:command" in integrations([site], {}):
                    self._edge(shell, "site:" + site, shell, "viewer units", roles)
        for script, contents in files.items():
            # Retain positive resource and launcher evidence from the live
            # reader. A missing reference cannot prove the absence of a reader.
            if product := _product(script):
                for resource in inventory.references_for(script, contents).paths:
                    if resource in tree.modes and resource.endswith(".json"):
                        self._edge(
                            resource, product, script, "resource reference", roles
                        )
            if script != shell and ("/" in script or tree.modes[script] != "100755"):
                continue
            references = inventory.references_for(script, contents)
            for launcher in references.paths:
                if "/" not in launcher and tree.modes.get(launcher) == "100755":
                    self._edge(launcher, script, script, "command reference", roles)
            modules = references.modules
            if script == shell and not modules:
                self.gaps["web"].add(f"No known export inputs: {shell}")
            for module in modules:
                source = module.replace(".", "/") + ".py"
                if source in files:
                    self._edge(
                        _product(source) or source,
                        script,
                        script,
                        "command input",
                        roles,
                    )

    def _integrations(self, path, site, published, roles):
        for suite in integrations([site], published):
            self._edge(path, suite.removeprefix("python:"), site, "integration", roles)

    def _reachable(self, path, result):
        queue = deque([(path, [])])
        seen = {path}
        while queue:
            node, chain = queue.popleft()
            for (target, source, rule), roles in sorted(
                self.links.get(node, {}).items()
            ):
                if target.startswith(("group:", "site:")) or target in _DIRECT:
                    result.require(path, target, source, rule, roles, via=chain)
                elif target not in seen:
                    seen.add(target)
                    link = dict(
                        reader=target, source=source, rule=rule, roles=sorted(roles)
                    )
                    queue.append((target, [*chain, link]))

    def select(self, paths, *, native=None, unsafe=(), models=None):
        """Native evidence is supplied by the verified Mac, never inferred on Linux."""
        result = Requirements(violations=set(self.violations))
        for scope, causes in self.gaps.items():
            if causes:
                result.widen[scope].update(causes)
        changed = sorted(set(paths))
        if not changed:
            result.widen["full"].add("No comparable changes")
        version = self.revisions[self.current]
        if models is None:
            try:
                models, fallback = affected_models(
                    self.root,
                    None if version == ":worktree" else version,
                    {path: path not in unsafe for path in changed},
                    base=self.revisions.get("ancestor"),
                    validation=self.model_validation,
                )
                if fallback:
                    result.widen["full"].add(fallback)
            except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
                models = {}
                result.widen["full"].add(f"Cannot verify model inputs: {error}")
        for path in changed:
            reasons = result.reasons.setdefault(path, {})
            self._reachable(path, result)
            if installer_preflight_input(path) and not documentation_path(path):
                for suite in ("installer:deployed", "installer:proposed"):
                    result.require(
                        path,
                        suite,
                        path,
                        "unsigned preflight",
                        self.inputs.get(path, ()),
                    )
            for model, inputs in models.items():
                if path in inputs:
                    result.require(path, "tla:" + model, path, "model", [self.current])
            if path in unsafe or ownership_input(path):
                result.widen["full"].add(f"Policy or unsafe mode: {path}")

            # An additional reader cannot establish that the input is owned.
            owned = bool(reasons)
            for source, suites in self.declarations.suites_for_path(path).items():
                for name in sorted(suites):
                    revisions = self.declarations.origins[source, name]
                    roles = [
                        role for role, ref in self.revisions.items() if ref in revisions
                    ]
                    result.require(path, name, source, "declaration", roles)
            if native is None or path not in native:
                result.widen["native"].add("Mac graph required")
            else:
                owned |= self._native(path, native[path], result)
            guidance = workspace_guidance(path) and path not in self.web_readers
            if path not in self.inputs or (
                (not owned or not reasons)
                and not guidance
                and not documentation_path(path)
            ):
                result.widen["full"].add(f"Unknown owner: {path}")
            for suite in tuple(reasons):
                if suite.startswith("group:"):
                    group = suite.removeprefix("group:")
                    if group not in self.groups:
                        result.widen["tools"].add(f"Missing group: {group}")
                    for check in tool_checks(group):
                        result.require(
                            path,
                            check,
                            group,
                            "direct",
                            [self.current],
                            via=reasons[suite],
                        )
                if suite.startswith("site:") and suite[5:] not in self.sites:
                    result.widen["web"].add(f"Missing site: {suite}")
        return result

    def _native(self, path, entry, result):
        current = [self.current]
        kind = entry.get("kind")
        if kind in ("global", "policy"):
            result.widen["full"].add(f"Global input: {path}")
        if kind == "gap":
            result.widen["native"].add(f"Unverified native owner: {path}")
        renderer = entry.get("generated") == INSTALLER_HTML
        via = ()
        if renderer:
            for site, data in self.sites.items():
                if data["path"] == str(INSTALLER_WORKSPACE):
                    name = "site:" + site
                    via = result.reasons[path].get(name, ())
                    if not via:
                        result.require(path, name, path, "renderer", current)
        for name, chain in entry.get("chains", {}).items():
            if chain and chain[0] in entry.get("declarations", {}):
                refs = self.declarations.origins[chain[0], name]
                roles = [role for role, ref in self.revisions.items() if ref in refs]
                result.require(path, name, chain[0], "declaration", roles)
            else:
                result.require(
                    path,
                    name,
                    chain,
                    "native",
                    current,
                    via=via if chain and chain[0] == INSTALLER_HTML else (),
                )
        for check in entry.get("checks", ()):
            if check in ("architecture", "architecture rules", "CircleCI helper tests"):
                suite = HELPERS if check == "CircleCI helper tests" else check
                result.require(path, suite, path, "direct", current)
        return kind in {
            "model",
            "owned",
            "host",
            "documentation",
            "independent",
        } or (not kind and bool(entry.get("chains")))
