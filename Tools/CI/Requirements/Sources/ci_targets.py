"""Ownership and build facts for one repository version, without jobs or Git history."""

from __future__ import annotations

from collections import defaultdict, deque
from graphlib import CycleError, TopologicalSorter
from typing import NamedTuple

from Tools.CI.Sources.ci_paths import (
    HELPERS,
    HOST_FILES,
    SIGNING_SHIM,
    MR_REVIEW_ROOT,
    MR_REVIEW_RUNNER,
    direct_tool_check,
    region_input,
    mr_review_path,
)
from Tools.CI.Sources.ci_test_boundaries import (
    boundary_errors,
    declared_inputs,
    private_owner,
)
from Tools.CI.Sources.web_selection import FLYOVER_COMMAND, integrations
from Tools.InstallerKit.Registry.Sources.installer_inputs import (
    CATALOG_ENV,
    CATALOG_READER,
    INSTALLER_HTML,
    SNAPSHOT_BUILDER,
    fixture_sources,
    registered_artwork,
)
from Tools.Pages.SiteRegistry.Sources.sites import (
    browser_projects,
    publication_sites,
    validate_scripts,
    validation_files,
)
from Tools.Web.Imports.Sources.workspace_imports import (
    local_import,
    workspace_imports,
)
from Tools.Testing.NativeGraph.Sources.native_graph import owns_path
from Tools.TLA.Manifest.Sources.tla_selection import TLA_ROOTS, CHECKER_INPUTS
from Tools.repository import (
    INSTALLER_WORKSPACE,
    PROJECT_MANIFESTS,
    documentation_path,
    test_group,
    tool_location,
    WEB_SOURCES,
)


REGULAR = {"100644", "100755"}


def product(path):
    if path == SIGNING_SHIM:
        return "tool:InstallerKit/Signing"
    location = tool_location(path)
    if location and location.section in {"Sources", "Resources"}:
        return "tool:" + location.module
    return None


class Link(NamedTuple):
    reader: str
    source: str
    rule: str


class Targets:
    """Edges point from inputs to readers. Test suites are always leaves."""

    def __init__(self, tree):
        self.tree = tree
        self.links = defaultdict(set)
        self.owned = set()
        self.groups = defaultdict(set)
        self.sites = {}
        self.site_inputs = {}
        self.native_suites = set()
        self.host_suites = set()
        self.hosts = {
            private_owner(p): name for name, p in HOST_FILES.items() if p in tree.modes
        }
        self.artwork = set()
        self.model_suites = set()
        self.model_inputs = None
        self.gaps = defaultdict(set)
        self.errors = set()

    def link(self, provider, reader, source, rule):
        if provider != reader:
            self.links[provider].add(Link(reader, source, rule))

    def suite(self, provider, name, source, rule):
        self.link(provider, "suite:" + name, source, rule)

    def walk(self, path, *, joins=None):
        """Visit each target once. Keep other paths to it without expanding them again."""
        queue = deque([(path, ())])
        seen = {path}
        while queue:
            node, chain = queue.popleft()
            for link in sorted(self.links.get(node, ())):
                if link.reader.startswith("suite:"):
                    yield link.reader[6:], (*chain, link)
                elif link.reader not in seen:
                    seen.add(link.reader)
                    queue.append((link.reader, (*chain, link)))
                elif joins is not None:
                    joins.append((*chain, link))

    def inputs(self, target):
        """The cache consumes the same edges as the forward walk."""
        providers = defaultdict(set)
        for node, links in self.links.items():
            for edge in links:
                providers[edge.reader].add(node)
        seen, pending = {target}, [target]
        while pending:
            new = providers[pending.pop()] - seen
            pending.extend(new)
            seen.update(new)
        return seen & self.tree.modes.keys()

    def validate(self):
        order = TopologicalSorter()
        for provider, links in sorted(self.links.items()):
            for link in sorted(links):
                order.add(link.reader, provider)
        try:
            order.prepare()
        except CycleError as error:
            nodes = error.args[1]
            sources = [
                min(link.source for link in self.links[a] if link.reader == b)
                for a, b in zip(nodes, nodes[1:])
            ]
            self.errors.add(
                "Dependency cycle: " + " → ".join(nodes) + " from " + ", ".join(sources)
            )

    def reader(self, path):
        owner = private_owner(path)
        if owner in self.hosts:
            return "suite:" + self.hosts[owner]
        if owner == ".circleci" or (
            path.startswith(".circleci/") and path.endswith(".py")
        ):
            return "suite:" + HELPERS
        if owner and ("/" not in owner or path.startswith("Tools/")):
            return "suite:group:" + owner.partition("/")[0]
        return product(path) or path

    def imports(self, inventory, parse):
        facts = parse(inventory, self.tree)
        self.errors.update(facts.errors)
        self.gaps["tools"].update(facts.gaps)
        if facts.gaps:
            # A computed load can feed a generator outside the tools job.
            self.gaps["full"].add("Unverified inputs to downstream consumers")
        for consumer, provider in facts.edges:
            self.link(
                product(provider) or provider, self.reader(consumer), consumer, "import"
            )

    def tools(self, inventory, additions):
        files, failures, compiler = inventory.sources_for(self.tree)
        self.gaps["full"].update(failures)
        paths = self.tree.modes
        for path, mode in paths.items():
            if mode in REGULAR and (group := test_group(path)):
                self.groups[group].add("ruby" if path.endswith(".rb") else "python")
        for path, mode in paths.items():
            if mode not in REGULAR:
                continue
            if name := direct_tool_check(path):
                self.owned.add(path)
                self.suite(path, name, path, "direct")
            if documentation_path(path):
                continue
            if ("/" not in path and mode == "100755") or path.startswith(
                ("Tools/Tests/Fixtures/", "Tools/Tests/Support/")
            ):
                self.owned.add(path)
            target = self.reader(path)
            # A declared consumer of a runnable entry point also reads its
            # imports. Keep file ownership independent of this extra reader.
            for rules in (additions.for_path, additions.suites_for_path):
                for source, suites in rules(path).items():
                    for name in suites:
                        self.suite(product(path) or path, name, source, "declaration")
            if target != path:
                self.link(path, target, path, "owner")
                self.owned.add(path)
            if path.startswith("Tools/") and not private_owner(path):
                location = tool_location(path)
                group = path.split("/")[1]
                if location or group in self.groups:
                    self.owned.add(path)
                    self.suite(
                        target, "group:" + group, "Tools/" + group, "product tests"
                    )
            region = region_input(path, compiler, declared=additions.suites(path))
            if region.tool_scope == "tool groups":
                self.suite(path, "group:RegionKit", path, "generator tools")
            if region.checks or region.tool_scope:
                self.owned.add(path)
            for check in region.checks:
                self.suite(path, check, path, "generator")

        records, errors = declared_inputs(self.tree)
        self.errors.update(errors)
        for command, item, path in records:
            self.owned.add(path)
            self.link(product(item) or item, self.reader(command), path, "input")
        shell = FLYOVER_COMMAND[-1]
        if shell in files:
            self.owned.add(shell)
            self.suite(shell, "flyover:command", shell, "export")

    def websites(self, inventory):
        if "package.json" not in self.tree.modes:
            return
        self.sites = sites = self.tree.workspaces()
        try:
            published = publication_sites(sites)
        except ValueError as error:
            self.gaps["web"].add(str(error))
            published = {}
        members = {}
        for name, site in sites.items():
            try:
                validate_scripts(name, site["scripts"])
                browser_projects({name: site})
                self.site_inputs[name] = {
                    "path": site["path"],
                    "scripts": sorted(site["scripts"]),
                    "browserProjects": site.get("browserProjects", []),
                }
            except ValueError as error:
                self.gaps["web"].add(str(error))
            prefix = site["path"] + "/"
            manifest = prefix + "package.json"
            workspace = "workspace:" + name
            for resolution in (
                "package.json",
                "package-lock.json",
                ".npmrc",
                "npm-shrinkwrap.json",
            ):
                if resolution in self.tree.modes:
                    self.owned.add(resolution)
                    self.link(resolution, workspace, manifest, "shared npm resolution")
            if "CI" in self.groups:
                for config in validation_files(site):
                    self.suite(config, "group:CI", manifest, "web worker configuration")
            self.link(workspace, "build:" + site["path"], manifest, "site build")
            self.suite(workspace, "site:" + name, manifest, "workspace")
            for suite in integrations([name], published):
                self.suite(
                    workspace, suite.removeprefix("python:"), manifest, "integration"
                )
            for field in (
                "dependencies",
                "peerDependencies",
                "optionalDependencies",
                "devDependencies",
            ):
                dependencies = site.get(field, {})
                if not isinstance(dependencies, dict):
                    self.gaps["web"].add(f"Invalid {field}: {manifest}")
                    continue
                for provider in dependencies.keys() & sites.keys():
                    self.link("workspace:" + provider, workspace, manifest, field)
            for path, mode in self.tree.modes.items():
                if not path.startswith(prefix) or mode == "040000":
                    continue
                if mode not in REGULAR:
                    self.gaps["web"].add(f"Missing or unsafe workspace member: {path}")
                    continue
                if documentation_path(path):
                    continue
                target = "suite:site:" + name if private_owner(path) else workspace
                self.owned.add(path)
                self.link(path, target, manifest, "workspace")
                members[path] = target

        files, _, _ = inventory.sources_for(self.tree)
        sources = {
            p: files[p] for p in members if p in files and p.endswith(WEB_SOURCES)
        }
        owners = {site["path"]: name for name, site in sites.items()}
        references, gaps = workspace_imports(inventory.web_imports, sources)
        for path in gaps:
            self.gaps["web"].add(f"Cannot verify workspace imports for {path}")
        for path, imports in references.items():
            for specifier in imports:
                if specifier.startswith("env:"):
                    # The installer command stages its catalog outside the checkout.
                    if specifier != "env:" + CATALOG_ENV or path != CATALOG_READER:
                        self.gaps["web"].add(
                            f"Unknown runtime input: {path} → {specifier}"
                        )
                    continue
                target = local_import(sites, path, specifier)
                if target is None:
                    continue
                root = "/".join(target.split("/")[:2])
                owner = owners.get(root)
                local = path.startswith(root + "/")
                if issues := boundary_errors([(path, target)]):
                    self.errors.update(issues)
                elif owner is None or documentation_path(target):
                    if self.tree.modes.get(target) not in REGULAR:
                        self.gaps["web"].add(
                            f"Missing workspace input: {path} → {target}"
                        )
                    else:
                        self.link(target, members[path], path, "imported resource")
                elif not local:
                    self.link(
                        "workspace:" + owner, members[path], path, "workspace import"
                    )
                # Module edges do not require expanding a .js alias or a
                # TypeScript extension. CSS assets must exist as written.
                if (
                    target.endswith(".css")
                    and self.tree.modes.get(target) not in REGULAR
                ):
                    self.gaps["web"].add(f"Missing stylesheet: {path} → {target}")

    def installer(self, root):
        paths = self.tree.modes
        has_installer = any(
            s["path"] == str(INSTALLER_WORKSPACE) for s in self.sites.values()
        )
        if paths.get(SNAPSHOT_BUILDER) not in REGULAR:
            if not has_installer:
                return
            self.gaps["native"].add(
                f"Missing or unsafe snapshot builder: {SNAPSHOT_BUILDER}"
            )
        self.link(SNAPSHOT_BUILDER, INSTALLER_HTML, SNAPSHOT_BUILDER, "render")
        self.owned.add(SNAPSHOT_BUILDER)
        for source in fixture_sources(paths):
            self.link(source, INSTALLER_HTML, SNAPSHOT_BUILDER, "render input")
        site = "build:" + str(INSTALLER_WORKSPACE)
        if not has_installer:
            self.gaps["native"].add("Missing installer workspace")
        self.link(site, INSTALLER_HTML, SNAPSHOT_BUILDER, "render site")
        self.artwork = registered_artwork(root, tree=self.tree)
        for source in self.artwork:
            self.link(source, site, ".github/installer-apps.json", "registered artwork")

    def native(self, graph):
        """Join the native graph at its real roots, including generated resources."""
        self.native_suites.update(graph.bundles)
        self.native_suites.update(graph.host_tests)
        self.host_suites.update(graph.host_tests)
        for name, target in (graph.bundles | graph.host_tests).items():
            self.suite(target, name, "native targets", "bundle")
            if name.endswith("SnapshotTests"):
                self.suite(
                    ".circleci/snapshot-shards.json", name, "snapshot plan", "sharding"
                )
        for target, dependencies in graph.dependencies.items():
            source = (
                PROJECT_MANIFESTS[graph.project_indices[target]].as_posix()
                if target in graph.project_indices
                else "Package.swift"
            )
            for provider in dependencies:
                self.link(provider, target, source, "native dependency")
        review = MR_REVIEW_RUNNER in self.tree.modes
        if review:
            self.native_suites.add("MrReviewHostTests")
            self.host_suites.add("MrReviewHostTests")
            roots = tuple(
                MR_REVIEW_ROOT + "/" + name + "/"
                for name in ("API", "Portable", "Tools")
            )
            for node, patterns in graph.roots.items():
                if graph.products.get("MrReview") == node or any(
                    p.startswith(roots) for p in patterns
                ):
                    self.suite(node, "MrReviewHostTests", MR_REVIEW_RUNNER, "host")
        for path, mode in self.tree.modes.items():
            if mode not in REGULAR:
                continue
            if review and (
                mr_review_path(path) or path in {"package.json", "package-lock.json"}
            ):
                self.suite(path, "MrReviewHostTests", MR_REVIEW_RUNNER, "host")
                if path == "mr-review" or path.startswith(roots):
                    self.owned.add(path)
                if path.rpartition("/")[2] in {"Package.swift", "Package.resolved"}:
                    for name in graph.family_bundles("MrReview"):
                        self.suite(path, name, MR_REVIEW_RUNNER, "host package")
            if documentation_path(path) and not any(
                owns_path(p, path) for p in graph.resources
            ):
                continue
            for node in graph.owners(path):
                self.owned.add(path)
                source = (
                    PROJECT_MANIFESTS[graph.project_indices[node]].as_posix()
                    if node in graph.project_indices
                    else "Package.swift"
                )
                if path != SNAPSHOT_BUILDER or path not in graph.script_inputs.get(
                    node, ()
                ):
                    self.link(path, node, source, "native input")
        # Only declared script inputs bind the generated artifact. Keep that
        # evidence across a bundle rename and a deleted producer.
        consumers = [
            node
            for node, inputs in graph.script_inputs.items()
            if SNAPSHOT_BUILDER in inputs
        ]
        for node in consumers:
            self.link(
                INSTALLER_HTML,
                node,
                PROJECT_MANIFESTS[graph.project_indices[node]].as_posix(),
                "native input",
            )
        if self.links.get(SNAPSHOT_BUILDER) and not consumers:
            self.gaps["native"].add(
                "Missing snapshot script input in project manifests"
            )

    def models(self, inventory):
        if not any(p.startswith(TLA_ROOTS) for p in self.tree.modes):
            return
        self.model_inputs = inputs = inventory.models.tree_inputs(
            inventory.root, self.tree
        )
        for name, files in inputs.files.items():
            prefix = inputs.prefix + name + "/"
            try:
                inputs.check(name)
            except (ValueError, KeyError, OSError) as error:
                self.gaps["full"].add(f"Cannot verify model {name}: {error}")
                continue
            self.model_suites.add("tla:" + name)
            for file in files:
                self.owned.add(prefix + file)
                self.suite(
                    prefix + file, "tla:" + name, prefix + "manifest.json", "model"
                )
            for shared in CHECKER_INPUTS:
                self.suite(shared, "tla:" + name, prefix + "manifest.json", "checker")
