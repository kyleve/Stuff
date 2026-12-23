"""Prove when an automatic main archive would contain no affected inputs."""

from functools import cached_property
import json
from pathlib import Path
import re
import subprocess
import sys

from Tools.CI.Sources.ci_declarations import ownership_input
from Tools.CI.Sources.ci_paths import (
    documentation_path,
    independent_input,
    where_tla_spec,
)
from Tools.InstallerKit.Sources.installer_apps import load_app
from Tools.repository import PROJECT_MANIFESTS
from Tools.Testing.Sources.native_graph import (
    NativeGraph,
    attribution_configs,
    read_package,
    read_projects,
)
from Tools.Testing.Sources.test_selection import (
    GLOBAL_DIRECTORIES,
    GLOBAL_PATHS,
    git_changes,
    installer_input,
)


APPS = Path(".github/installer-apps.json")


def _remote_products(package):
    # The local graph stops at products from remote packages. Missing local
    # targets must still invalidate the proof, even on an unrelated web edit.
    providers = {
        source["identity"].lower()
        for dependency in package["dependencies"]
        for source in dependency.get("sourceControl", [])
        if source["location"].get("remote")
    }
    products = set()
    for target in package["targets"]:
        for dependency in target.get("dependencies", []):
            if "product" in dependency:
                name, package_name, *_ = dependency["product"]
                if package_name.lower() in providers:
                    products.add("product:" + name)
    return products


def _tuist_products(root, graph, known):
    """Resolve direct Tuist-only imports when all local products are accounted for."""
    missing = {
        edge
        for node, edges in graph.dependencies.items()
        if node.startswith("target:")
        for edge in edges
        if edge.startswith("product:") and edge not in graph.dependencies
    } - known
    if not missing:
        return set()
    # A dependency of a SwiftPM target cannot be satisfied by a Tuist pin.
    for node, edges in graph.dependencies.items():
        if node.startswith("package:"):
            missing.difference_update(edges)
    package = read_package(root / "Tuist", timeout=45)
    if package["targets"] or package["products"]:
        return set()
    pins = json.loads((root / "Tuist/Package.resolved").read_text())["pins"]
    pinned = {
        (pin["identity"], pin["location"])
        for pin in pins
        if pin["kind"] == "remoteSourceControl" and pin["state"].get("revision")
    }
    remote = set()
    for dependency in package["dependencies"]:
        if "fileSystem" in dependency:
            # An additional local package could supply an identically named
            # product with changed source files outside the root graph.
            if [entry["path"] for entry in dependency["fileSystem"]] != [str(root)]:
                return set()
            continue
        for entry in dependency["sourceControl"]:
            identity = entry["identity"]
            if any(
                (identity, url["urlString"]) in pinned
                for url in entry["location"]["remote"]
            ):
                remote.add(identity)
    return {edge for edge in missing if edge.removeprefix("product:").lower() in remote}


def _unrelated(graph, dependencies, path):
    if (
        ownership_input(path)
        or path in GLOBAL_PATHS
        or path.startswith(GLOBAL_DIRECTORIES)
    ):
        return False
    owners = graph.owners(path)
    if owners:
        return dependencies.isdisjoint(owners)
    # Only another known consumer or a documentation path can justify a skip.
    # An unfamiliar script, plist or build input may affect every archive.
    return bool(
        documentation_path(path)
        or independent_input(path)
        or where_tla_spec(path)
        or installer_input(path, ())
    )


class ArchiveDependencies:
    """Share the trusted main graph across the apps selected for one push."""

    def __init__(self, root: Path, sha: str):
        self.root = root.resolve()
        self.sha = sha
        self.timed_out = False

    @cached_property
    def _graph(self):
        def git(*args):
            return subprocess.check_output(
                ["git", *args], cwd=self.root, stderr=subprocess.PIPE, timeout=30
            ).strip()

        # SwiftPM executes Package.swift. Never read it from another checkout
        # or evaluate a manifest from a historical release to compute its diff.
        inputs = (Path("Package.swift"), *PROJECT_MANIFESTS, APPS)
        tuist = self.root / "Tuist"
        if (tuist / "Package.swift").exists():
            inputs += (Path("Tuist/Package.swift"), Path("Tuist/Package.resolved"))
        if (
            git("rev-parse", "HEAD").decode() != self.sha
            or any(tuist.glob("Package@*.swift"))
            or any(self.root.glob("Package@*.swift"))
            or any(
                (self.root / path).resolve(strict=True) != self.root / path
                for path in inputs
            )
            or git(
                "status",
                "--porcelain",
                "--ignored",
                "-uall",
                "--",
                *inputs,
            )
            # A recursive ignored-files query also returns unrelated SwiftPM
            # checkouts. Only tracked configurations enter this trusted graph.
            or git(
                "status",
                "--porcelain",
                "--untracked-files=no",
                "--",
                ":(glob)**/attribution-sources.json",
            )
        ):
            raise ValueError("Unverified checkout")
        package = read_package(self.root, timeout=45)
        graph = NativeGraph.read(package, *read_projects(self.root))
        graph.add_attribution(attribution_configs(self.root, tracked_only=True))
        remote = _remote_products(package)
        if (tuist / "Package.swift").exists():
            remote.update(_tuist_products(self.root, graph, remote))
        return graph, remote

    def _dependencies(self, app_id, graph, remote):
        app = load_app(app_id, self.root / APPS)
        targets = [item["name"] for item in app.signing["targets"]]
        return graph.dependency_closure(targets, remote)

    def unaffected(self, app_id: str, before: str, released: str) -> bool:
        try:
            if self.timed_out or not all(
                re.fullmatch("[a-f0-9]{40}", value)
                for value in (self.sha, before, released)
            ):
                return False
            # A newer push may have superseded an earlier, still unpublished
            # native edit. Both the push and the actual release must be safe.
            paths = set()
            executable_edits = set()
            for base in dict.fromkeys((before, released)):
                changes, comparison, failure = git_changes(
                    self.root, base, self.sha, timeout=5
                )
                scripts = set(comparison.get("executable_edits", ()))
                if (
                    failure
                    or comparison["merge_base"] != base
                    or not changes
                    or any(
                        not regular and path not in scripts
                        for path, regular in changes.items()
                    )
                ):
                    return False
                executable_edits.update(scripts)
                paths.update(changes)
            graph, remote = self._graph
            if not executable_edits.issubset(graph.scripts):
                return False
            dependencies = self._dependencies(app_id, graph, remote)
            return all(_unrelated(graph, dependencies, path) for path in paths)
        except (
            AttributeError,
            LookupError,
            OSError,
            RuntimeError,
            TypeError,
            ValueError,
            subprocess.SubprocessError,
        ) as error:
            # A stuck manifest must not consume the job timeout once per app.
            self.timed_out = isinstance(error, subprocess.TimeoutExpired)
            print(
                f"Cannot verify {app_id} archive inputs ({type(error).__name__}). Keeping the archive.",
                file=sys.stderr,
            )
            return False
