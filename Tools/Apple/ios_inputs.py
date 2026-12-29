"""Read iOS build inputs from one checkout. No Git comparison or CI policy."""

from __future__ import annotations

from collections import defaultdict, deque
from dataclasses import dataclass
from graphlib import TopologicalSorter
import json
from pathlib import Path
import subprocess
import tempfile

from Tools.Apple.artifacts import FULL, SNAPSHOTS, UNIT
from Tools.Testing import snapshot_shards, test_targets
from Tools.Testing.grouped_tests import GROUPED_BUNDLE
from Tools.InstallerKit.Examples.fixture_files import fixture_inputs

GROUP = f"Tests/{GROUPED_BUNDLE}"


class UnknownInput(Exception):
    """A valid project can use features we don't know how to narrow."""


def unique(values):
    result = set()
    for value in values:
        if value in result:
            raise ValueError(f"Duplicate native entry: {value}")
        result.add(value)
    return result


@dataclass
class Graph:
    # Tuist names both the package and the app project Stuff. Always use
    # checkout-relative project paths, including in the exported request.
    links: dict[str, set[str]]
    owners: dict[str, set[str]]
    products: dict[str, dict]
    apps: set[str]
    units: set[str]
    images: set[str]
    grouped: set[str]

    @property
    def outputs(self):
        return self.apps | self.units | self.images

    def consumers(self, names):
        reverse = defaultdict(set)
        for target, dependencies in self.links.items():
            for link in dependencies:
                reverse[link].add(target)
        return {name: walk(self.owners.get(name, ()), reverse) for name in names}

    def build(self, requested):
        targets = set(requested)
        if targets & self.grouped:
            targets.difference_update(self.grouped)
            targets.add(GROUP)
        return walk(targets, self.links)


def walk(start, edges):
    """Keep one shortest explanation per reachable node."""
    paths = {name: [name] for name in sorted(start)}
    queue = deque(paths)
    while queue:
        node = queue.popleft()
        for neighbor in sorted(edges[node]):
            if neighbor not in paths:
                paths[neighbor] = paths[node] + [neighbor]
                queue.append(neighbor)
    return paths


def pairs(array):
    return zip(array[::2], array[1::2], strict=True)


def aggregate_schemes(schemes):
    actions = {s["name"]: s for s in schemes}
    for name in (UNIT, FULL, SNAPSHOTS):
        for kind in ("buildAction", "testAction"):
            action = actions[name][kind]
            if action["preActions"] or action["postActions"]:
                raise UnknownInput(f"Unaccounted {kind} script on {name}")
    return actions


def read_graph(root, files, tuist, package, manifest):
    """Join evaluated inputs, preserving every owner of a file or folder."""

    def relative(path):
        # SwiftPM can spell the same temporary directory /var or /private/var.
        # Resolve the checkout prefix, but reject links within it.
        item = Path(path).resolve()
        if not item.is_relative_to(root):
            raise UnknownInput(f"Linked or external input: {path}")
        suffix = item.relative_to(root)
        if suffix.parts and Path(path).parts[-len(suffix.parts) :] != suffix.parts:
            raise UnknownInput(f"Linked input: {path}")
        return str(suffix)

    def target(path, name):
        return f"{relative(path)}/{name}"

    def local(name):
        return not name.startswith("Tuist/.build/")

    workspace = tuist["workspace"]
    if any(
        path != str(root)
        for path in (
            tuist["path"],
            workspace["path"],
            package["path"],
            *manifest["packageKind"]["root"],
        )
    ):
        raise ValueError("Native exports belong to another checkout")

    targets = {}
    for directory, project in pairs(tuist["projects"]):
        if not local(relative(directory)):
            continue
        for name, value in project["targets"].items():
            key = target(directory, name)
            if value["name"] != name or project["path"] != directory or key in targets:
                raise ValueError(f"Wrong or duplicate Tuist target: {key}")
            targets[key] = value

    def node(entry):
        item = entry["target"]
        return target(item["path"], item["name"])

    links = {name: set() for name in targets}
    for entry, dependencies in pairs(tuist["dependencies"]):
        key = node(entry)
        if local(key):
            links[key] = {
                node(d) for d in dependencies if "target" in d and local(node(d))
            }
    tuple(TopologicalSorter(links).static_order())

    owners = defaultdict(set)
    products = {}
    sources, resources = {}, {}
    for key, value in targets.items():
        declared = set()
        for link in value["dependencies"]:
            if "target" in link:
                declared.add(f"{key.rsplit('/', 1)[0]}/{link['target']['name']}")
            elif "project" in link:
                declared.add(target(link["project"]["path"], link["project"]["target"]))
            elif "xcframework" not in link:
                raise UnknownInput(f"Unsupported dependency in {key}")
        if {name for name in declared if local(name)} != links[key] or not links[
            key
        ] <= targets.keys():
            raise UnknownInput(f"Unresolved local links in {key}")
        if any(
            value[field]
            for field in (
                "buildableFolders",
                "coreDataModels",
                "buildRules",
                "rawScriptBuildPhases",
            )
        ):
            raise UnknownInput(f"Additional build phase in {key}")
        for phase in value["copyFiles"]:
            for item in phase["files"]:
                if not relative(item["folderReference"]["path"]).startswith(
                    "Tuist/.build/"
                ):
                    raise UnknownInput(f"Unaccounted copy in {key}")
        sources[key] = {relative(s["path"]) for s in value["sources"]}
        resources[key] = set()
        for item in value["resources"]["resources"]:
            if set(item) not in ({"file"}, {"folderReference"}):
                raise UnknownInput(f"Unsupported resource in {key}")
            resources[key].add(relative(next(iter(item.values()))["path"]))
        for name in sources[key] | resources[key]:
            if name in files:
                owners[name].add(key)
            elif (root / name).is_dir():
                for path in files:
                    if path.startswith(name + "/"):
                        owners[path].add(key)
            else:
                raise UnknownInput(f"Untracked input to {key}: {name}")
        for script in value["scripts"]:
            reader = script["script"].get("scriptPath")
            path = relative(reader["path"]) if reader else None
            if path in {
                "Apple/Apps/Where/App/Scripts/stamp-build-info.sh",
                "Tools/InstallerKit/stamp-installer-info.sh",
            }:
                # Reads only Git identity, build settings and the pinned installer stamper.
                continue
            if path == "Tools/Tests/Fixtures/installer-site.sh":
                for path in fixture_inputs(files):
                    owners[path].add(key)
                continue
            raise UnknownInput(f"Unaccounted reader on {key}: {script['name']}")
        if value["product"] in (
            "app",
            "app_extension",
            "unit_tests",
        ) and not key.startswith("./"):
            products[key] = {
                k: value[k] for k in ("product", "productName", "bundleId")
            }
            settings = value.get("settings", {})
            debug = next(
                (
                    v
                    for k, v in pairs(settings.get("configurations", []))
                    if k["name"] == "Debug"
                ),
                {},
            )
            for layer in (settings.get("base", {}), debug.get("settings", {})):
                if "PRODUCT_BUNDLE_IDENTIFIER" in layer:
                    products[key]["bundleId"] = layer["PRODUCT_BUNDLE_IDENTIFIER"][
                        "string"
                    ]["_0"]

    modules = {f"./{t['name']}": t for t in package["targets"]}
    dumped = test_targets.direct_dependencies(manifest)
    if set(modules) != {n for n in targets if n.startswith("./")} or set(dumped) != {
        "package:" + t["name"] for t in modules.values()
    }:
        raise UnknownInput("Different Tuist and SwiftPM targets")
    for key, module in modules.items():
        expected_sources = {str(Path(module["path"], p)) for p in module["sources"]}
        expected_resources = {relative(r["path"]) for r in module.get("resources", [])}
        expected_links = {f"./{name}" for name in module.get("target_dependencies", [])}
        raw = {f"./{n}" for n in dumped["package:" + module["name"]]} & modules.keys()
        if (sources[key], resources[key], links[key], raw) != (
            expected_sources,
            expected_resources,
            expected_links,
            expected_links,
        ):
            raise UnknownInput(f"SwiftPM and Tuist disagree about {key}")

    schemes = aggregate_schemes(workspace["schemes"])

    def identifiers(refs):
        return unique(target(ref["projectPath"], ref["name"]) for ref in refs)

    def tests(scheme):
        action = schemes[scheme]["testAction"]
        entries = action["targets"]
        if action["skippedTests"] or any(t["isSkipped"] for t in entries):
            raise ValueError(f"Skipped targets in {scheme}")
        return identifiers(t["target"] for t in entries)

    def built(scheme):
        return identifiers(schemes[scheme]["buildAction"]["targets"])

    apps = {k for k, p in products.items() if p["product"] == "app"}
    all_tests = {k for k, p in products.items() if p["product"] == "unit_tests"}
    units, full, images = tests(UNIT), tests(FULL), tests(SNAPSHOTS)
    members = units - full
    if (
        not apps
        or not units
        or not images
        or not members
        or units & images
        or full - units != {GROUP}
        or (units | images | {GROUP}) != all_tests
        or built(UNIT) != apps | units
        or built(FULL) != apps | full
        or built(SNAPSHOTS) != images
    ):
        raise ValueError("Test and build actions do not cover the native inventory")
    for entries in (sources, resources, links):
        if entries[GROUP] != set().union(*(entries[n] for n in members)):
            raise UnknownInput(f"{GROUP} has independent inputs")
    for directory, bundle in snapshot_shards.snapshot_source_roots(root).items():
        owner = f"Tests/{bundle}"
        if owner not in images:
            raise ValueError(f"Missing snapshot action for {owner}")
        for path in files:
            if path.startswith(directory + "/") and "/__Snapshots__/" in path:
                owners[path].add(owner)

    return Graph(links, dict(owners), products, apps, units, images, members)


def export(root, files, environment):
    with tempfile.TemporaryDirectory() as directory:
        subprocess.run(
            [
                "mise",
                "exec",
                "--",
                "tuist",
                "graph",
                "--format",
                "json",
                "--no-open",
                "--output-path",
                directory,
            ],
            cwd=root,
            env=environment,
            check=True,
            stdout=subprocess.DEVNULL,
        )
        graph = json.loads(Path(directory, "graph.json").read_bytes())

    def swift(*args):
        return json.loads(
            subprocess.check_output(["swift", "package", *args], cwd=root)
        )

    return read_graph(
        root, files, graph, swift("describe", "--type", "json"), swift("dump-package")
    )
