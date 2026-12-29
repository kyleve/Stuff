"""Read iOS build inputs from one checkout. No Git comparison or CI policy."""

from __future__ import annotations

from collections import defaultdict, deque
from dataclasses import dataclass, field
from graphlib import TopologicalSorter
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile

from Tools.Apple.artifacts import FULL, SNAPSHOTS, UNIT
from Tools.Testing import snapshot_shards, test_targets
from Tools.Testing.grouped_tests import GROUPED_BUNDLE
from Tools.InstallerKit.Examples.fixture_files import fixture_inputs

GROUP = f"Tests/{GROUPED_BUNDLE}"

# An unchanged script name says nothing about what a new implementation
# reads. Include the helpers which still run in the original checkout.
WHERE_STAMP = "Apple/Apps/Where/App/Scripts/stamp-build-info.sh"
INSTALLER_STAMP = "Tools/InstallerKit/stamp-installer-info.sh"
FIXTURE = "Tools/Tests/Fixtures/installer-site.sh"
STAGE = "Tools/Tests/Fixtures/installer_update_site_snapshots.py"
AUDITED = {
    WHERE_STAMP: "9cd0799fbd77982977135bb46fe7d8554a6a2f088b4e2cd0abc1dfa5cc7af431",
    INSTALLER_STAMP: "a8be6e0ddc2e1cd3697b5266eb48729bd5b28a3cde84e8fe6b04d3bd36fefa63",
    FIXTURE: "1224d3a4fafe49679e89a81366bf063ce23f809c8cf23a35e5b416d4ab81b9d7",
    STAGE: "240cf133b078624575ba756eee5966a3996570f0bcad627c811a53128a850bbf",
    "Tools/InstallerKit/Examples/fixture_files.py": "7d9005c606eb578c31297fb2a1b5c9d8456a19adab8731e1f244db1ca2b04bbd",
    "Tools/repository.py": "99b167a0c4391c0b422042861f82923270b0d5fa2c343a8ff2ded120b0127112",
    "Tools/Web/astro_site.py": "fce2dc88025e812efbfac4bdce8f4b5ecd5a2b16cb7bada7872ab9d3b19cc679",
    # Snapshot assertions resolve references next to each suite. Their
    # __Snapshots__ directories are included in the graph below.
    "Apple/Shared/SnapshotKitTesting/Sources/AssertSnapshots.swift": "37a8826f34dcbae7b0e7679de2e10974954fa23aa80941f6264107584506a7f5",
    "Apple/Shared/SnapshotKitTesting/Sources/AssertHTMLSnapshots.swift": "66230606f499e1843e562c25d980fb0a04c6edf0995497837430f8999944c883",
}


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
    configuration: dict = field(default_factory=dict)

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
    if len(array) % 2:
        raise ValueError("Unpaired key in the Tuist graph")
    return ((array[index], array[index + 1]) for index in range(0, len(array), 2))


def aggregate_schemes(schemes):
    actions = {s["name"]: s for s in schemes}
    for name in (UNIT, FULL, SNAPSHOTS):
        for kind in ("buildAction", "testAction"):
            action = actions[name][kind]
            if action["preActions"] or action["postActions"]:
                raise UnknownInput(f"Unaccounted {kind} script on {name}")
    return actions


# A setting can read a file even if the setting itself never changes.
# Review new keys before narrowing. For example, INFOPLIST_PREFIX_HEADER can
# include a file even when the graph has no source or resource edge to it.
VALUE_SETTINGS = {
    "ALWAYS_SEARCH_USER_PATHS",
    "APPLICATION_EXTENSION_API_ONLY",
    "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES",
    "ASSETCATALOG_COMPILER_APPICON_NAME",
    "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME",
    "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS",
    "ASSETCATALOG_COMPILER_OPTIMIZATION",
    "CLANG_ENABLE_OBJC_WEAK",
    "CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER",
    "CODE_SIGN_IDENTITY",
    "DERIVE_MACCATALYST_PRODUCT_BUNDLE_IDENTIFIER",
    "ENABLE_STRICT_OBJC_MSGSEND",
    "ENABLE_TESTING_SEARCH_PATHS",
    "ENABLE_USER_SCRIPT_SANDBOXING",
    "GCC_NO_COMMON_BLOCKS",
    "GCC_WARN_INHIBIT_ALL_WARNINGS",
    "INSTALLER_APP_ID",
    "INSTALLER_CHANNEL",
    "INSTALLER_FEED_URL",
    "INSTALLER_REPOSITORY_URL",
    "IPHONEOS_DEPLOYMENT_TARGET",
    "PRODUCT_BUNDLE_IDENTIFIER",
    "REMOVE_HEADER_DIRECTORIES",
    "STRING_CATALOG_GENERATE_SYMBOLS",
    "SWIFT_ACTIVE_COMPILATION_CONDITIONS",
    "SWIFT_SUPPRESS_WARNINGS",
    "SWIFT_VERSION",
    "USE_HEADERMAP",
    "WHERE_APP_GROUP_IDENTIFIER",
    "WHERE_AUDIENCE",
    "WHERE_DISPLAY_NAME",
    "WHERE_PRIMARY_APP_ICON_NAME",
}


def build_settings(value):
    """File-backed settings add readers outside the source/resource lists."""
    raw = value.get("settings", {})
    if raw.keys() - {
        "base",
        "baseDebug",
        "configurations",
        "defaultSettings",
        "defaultConfiguration",
    }:
        raise UnknownInput("Additional build settings layer")
    layers = {name: raw.get(name, {}) for name in ("base", "baseDebug")}
    for key, config in pairs(raw.get("configurations", [])):
        if config.keys() - {"settings"}:
            raise UnknownInput("Unaccounted configuration file")
        layers[key["name"]] = config.get("settings", {})
    # Unchanged flags can still read a changed file. For example, ld can
    # embed a file directly with -sectcreate without a resource declaration.
    supported = {
        "STUFF_ROOT": [{"string": {"_0": "$(PROJECT_DIR)/.."}}],
        "GCC_PREPROCESSOR_DEFINITIONS": [
            {"array": {"_0": ["$(inherited)", "SWIFT_PACKAGE=1"]}}
        ],
        "OTHER_LDFLAGS": [{"string": {"_0": "$(inherited) -ObjC"}}],
        "OTHER_SWIFT_FLAGS": [
            {"array": {"_0": ["$(inherited)"]}},
            {"array": {"_0": ["$(inherited)", "-package-name", "Stuff"]}},
        ],
        "FRAMEWORK_SEARCH_PATHS": [
            {
                "array": {
                    "_0": [
                        "$(inherited)",
                        "$(PLATFORM_DIR)/Developer/Library/Frameworks",
                    ]
                }
            }
        ],
    }
    for layer in layers.values():
        for setting, content in layer.items():
            name = setting.partition("[")[0]
            if name not in VALUE_SETTINGS and content not in supported.get(name, ()):
                raise UnknownInput(f"Unaccounted build setting {setting}")
    return layers


def check_readers(root, files):
    """Full CI checks these at the change that would disable later reductions."""
    for entry, expected in AUDITED.items():
        if (
            entry not in files
            or hashlib.sha256((root / entry).read_bytes()).hexdigest() != expected
        ):
            raise UnknownInput(f"Review the build inputs of {entry}")
        if entry.endswith(".py") and any(
            str(folder / "__init__.py") in files for folder in Path(entry).parents
        ):
            raise UnknownInput(f"Review the package initializers for {entry}")


def check_runtime_inputs(root, sources):
    # A test can navigate from its source path to an undeclared fixture
    # in a different target. Even unchanged readers matter on a later edit.
    for name in sources:
        if name in AUDITED:
            continue
        if not name.endswith(".swift") or re.search(
            rb"#(?:file|filePath|sourceLocation)\b|\.\s*filePath\b|\bcurrentDirectoryPath\b",
            (root / name).read_bytes(),
        ):
            raise UnknownInput(
                f"Review checkout reads in {name}. Bundle runtime fixtures as resources"
            )


def read_graph(root, files, tuist, package, manifest):
    """Join evaluated inputs, preserving every owner of a file or folder."""
    check_readers(root, files)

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
    configuration = {}
    for directory, project in pairs(tuist["projects"]):
        if not local(relative(directory)):
            continue
        configuration[relative(directory)] = build_settings(project)
        for name, value in project["targets"].items():
            key = target(directory, name)
            if value["name"] != name or project["path"] != directory or key in targets:
                raise ValueError(f"Wrong or duplicate Tuist target: {key}")
            targets[key] = value
            configuration[key] = {
                "settings": build_settings(value),
                **{
                    field: value.get(field)
                    for field in (
                        "infoPlist",
                        "entitlements",
                        "deploymentTargets",
                        "environmentVariables",
                        "scripts",
                    )
                },
            }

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
            elif "xcframework" not in link or local(
                relative(link["xcframework"]["path"])
            ):
                raise UnknownInput(f"Unsupported dependency in {key}")
        if {name for name in declared if local(name)} != links[key] or not links[
            key
        ] <= targets.keys():
            raise UnknownInput(f"Unresolved local links in {key}")
        if (
            value.get("infoPlist", {}).keys() - {"extendingDefault", "dictionary"}
            or value.get("entitlements", {}).keys() - {"dictionary"}
            or any(s.keys() != {"path"} for s in value["sources"])
            or any(
                value[field]
                for field in (
                    "buildableFolders",
                    "coreDataModels",
                    "buildRules",
                    "rawScriptBuildPhases",
                )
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
            if (
                path not in (WHERE_STAMP, INSTALLER_STAMP, FIXTURE)
                or reader.get("args")
                or script["shellPath"] != "/bin/sh"
                # Xcode resolves these files before it launches the script.
                or any(
                    script[field]
                    for field in (
                        "inputPaths",
                        "outputPaths",
                        "inputFileListPaths",
                        "outputFileListPaths",
                    )
                )
            ):
                raise UnknownInput(f"Unaccounted reader on {key}: {script['name']}")
            if path == FIXTURE:
                for path in fixture_inputs(files):
                    owners[path].add(key)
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
    check_runtime_inputs(root, sorted(set().union(*sources.values())))
    for directory, bundle in snapshot_shards.snapshot_source_roots(root).items():
        owner = f"Tests/{bundle}"
        if owner not in images:
            raise ValueError(f"Missing snapshot action for {owner}")
        for path in files:
            if path.startswith(directory + "/") and "/__Snapshots__/" in path:
                owners[path].add(owner)

    # The same manifest can evaluate differently if it reads an edited file.
    # Keep this comparison separate from source ownership and dependency walks.
    configuration["actions"] = {name: schemes[name] for name in (UNIT, FULL, SNAPSHOTS)}
    evaluated = json.dumps(configuration, sort_keys=True).replace(str(root) + "/", "./")
    return Graph(
        links,
        dict(owners),
        products,
        apps,
        units,
        images,
        members,
        json.loads(evaluated),
    )


def export(root, files, environment):
    # An optional export can be unavailable on the planner. Keep parsing,
    # inventory checks and cycle detection outside this recovery path.
    try:
        graph, package, manifest = project_descriptions(root, environment)
    except (FileNotFoundError, subprocess.CalledProcessError) as error:
        raise UnknownInput(f"Native graph export unavailable: {error}") from error
    return read_graph(root, files, graph, package, manifest)


def project_descriptions(root, environment):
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

    return graph, swift("describe", "--type", "json"), swift("dump-package")
