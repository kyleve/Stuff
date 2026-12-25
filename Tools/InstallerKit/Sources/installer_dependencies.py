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
from Tools.Testing.Sources.test_selection import (
    GLOBAL_DIRECTORIES,
    GLOBAL_PATHS,
    Graph,
    git_changes,
    installer_input,
    owns_path,
    read_package,
    read_projects,
)


APPS = Path(".github/installer-apps.json")
SIGNING = Path(".github/installer-signing-apps.json")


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


def _unrelated(graph, dependencies, path):
    if (
        ownership_input(path)
        or path in GLOBAL_PATHS
        or path.startswith(GLOBAL_DIRECTORIES)
    ):
        return False
    owners = {
        node
        for node, patterns in graph.roots.items()
        if any(owns_path(pattern, path) for pattern in patterns)
    }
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
        inputs = (Path("Package.swift"), *PROJECT_MANIFESTS, APPS, SIGNING)
        if (
            git("rev-parse", "HEAD").decode() != self.sha
            or any(self.root.glob("Package@*.swift"))
            or any(
                (self.root / path).resolve(strict=True) != self.root / path
                for path in inputs
            )
            or git("status", "--porcelain", "--ignored", "-uall", "--", *inputs)
        ):
            raise ValueError("Unverified checkout")
        package = read_package(self.root, timeout=45)
        graph = Graph.read(package, *read_projects(self.root))
        return graph, _remote_products(package)

    def _dependencies(self, app_id, graph, remote):
        app = load_app(app_id, self.root / APPS)
        descriptor = json.loads((self.root / SIGNING).read_text())[app_id]
        targets = [item["name"] for item in descriptor["targets"]]
        bundles = sorted(Path(bundle).stem for bundle in app.signed_bundles)
        if (
            app.bundle_path != f"Payload/{descriptor['product']}.app"
            or sorted(targets) != bundles
        ):
            raise ValueError("Cannot map the signed bundles to app targets")
        pending = {"target:" + name for name in targets}
        visited = set()
        while pending:
            node = pending.pop()
            visited.add(node)
            if node in remote and node not in graph.dependencies:
                continue
            pending.update(graph.dependencies[node] - visited)
        return visited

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
            for base in dict.fromkeys((before, released)):
                changes, comparison, failure = git_changes(
                    self.root, base, self.sha, timeout=5
                )
                if (
                    failure
                    or comparison["merge_base"] != base
                    or not changes
                    or not all(changes.values())
                ):
                    return False
                paths.update(changes)
            graph, remote = self._graph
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
