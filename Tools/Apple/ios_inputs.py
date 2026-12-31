"""Read iOS build inputs from one checkout. No Git comparison or CI policy."""

from __future__ import annotations

from collections.abc import Collection
from collections import defaultdict, deque
from dataclasses import dataclass, field
from graphlib import TopologicalSorter
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile

from Tools.Apple.artifacts import FULL, GROUP, SNAPSHOTS, UNIT, unique
from Tools.Apple.input_paths import check_spelling, reference_sources
from Tools.Testing import snapshot_shards, test_targets
from Tools.InstallerKit.Examples.fixture_files import fixture_inputs
from Tools.repository import TEST_PROJECT_MANIFEST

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
    # Follow the suite path through the adapters, reference reader and diff reporter.
    # Only their __Snapshots__ directories are inputs to the graph below.
    "Apple/Shared/SnapshotKitTesting/Sources/AssertComparisonSnapshots.swift": "dcb35eeb951f50d3dfa0c88f26009ee1a33222445ac5b66fafe43c86ca6a0a45",
    "Apple/Shared/SnapshotKitTesting/Sources/SnapshotReferenceDiff.swift": "153c03988a14fa259113465b31d2d34c61636377744675f658c241f14b618d13",
    "Apple/Shared/SnapshotKitTesting/Sources/AssertSnapshots.swift": "37a8826f34dcbae7b0e7679de2e10974954fa23aa80941f6264107584506a7f5",
    "Apple/Shared/SnapshotKitTesting/Sources/AssertHTMLSnapshots.swift": "66230606f499e1843e562c25d980fb0a04c6edf0995497837430f8999944c883",
    "Apple/Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift": "f44be39e35efa0d1a1d04b9932736e0a4bd631990a6d212faddca070e24d9d2e",
    "Apple/Shared/SnapshotKitTesting/Sources/SnapshotReferenceURL.swift": "ec9bea8673df354fa93ecebaa30c3dbed21a720f8363eb66a2b363e28d55fed9",
}


class UnknownInput(Exception):
    """A valid project can use features we don't know how to narrow."""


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
    source_owners: dict[str, set[str]] = field(default_factory=dict)
    resource_owners: dict[str, set[str]] = field(default_factory=dict)
    missing_suites: dict[str, str] = field(default_factory=dict)

    @property
    def outputs(self):
        return self.apps | self.units | self.images

    def input_roles(self, path):
        # A target may both compile and copy the same file.
        return (
            self.owners.get(path),
            self.source_owners.get(path),
            self.resource_owners.get(path),
        )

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
    actions = {}
    for name in (UNIT, FULL, SNAPSHOTS):
        matches = [s for s in schemes if s["name"] == name]
        if len(matches) != 1:
            raise ValueError(f"Expected one aggregate scheme named {name}")
        actions[name] = matches[0]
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


def embedding_apps(products, links, apps):
    """Tests depend on their host. Apps depend on the extensions they embed."""
    for key, product in products.items():
        if key in apps:
            continue
        hosts = (
            links[key] & apps
            if product["product"] == "unit_tests"
            else {app for app in apps if key in links[app]}
        )
        if len(hosts) != 1:
            raise UnknownInput(f"Expected a single host for {key}")
        yield key, next(iter(hosts))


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


def local(name):
    return not name.startswith("Tuist/.build/")


@dataclass(frozen=True)
class Checkout:
    """Resolve each export against the Git tree it describes."""

    root: Path
    files: Collection[str]

    def relative(self, path):
        # SwiftPM can spell the same temporary directory /var or /private/var.
        # Resolve the checkout prefix, but reject links within it.
        item = Path(path)
        if not item.is_relative_to(self.root):
            for prefix in (*reversed(item.parents), item):
                if prefix.resolve() == self.root:
                    item = self.root / item.relative_to(prefix)
                    break
            else:
                raise UnknownInput(f"Linked or external input: {path}")
        if item.resolve() != item:
            raise UnknownInput(f"Linked input: {path}")
        return str(item.relative_to(self.root))

    def target(self, path, name):
        return f"{self.relative(path)}/{name}"

    def projects(self, tuist):
        targets = {}
        configuration = {}
        for directory, project in pairs(tuist["projects"]):
            folder = self.relative(directory)
            if not local(folder):
                continue
            configuration[folder] = build_settings(project)
            for name, value in project["targets"].items():
                key = self.target(directory, name)
                if (
                    value["name"] != name
                    or project["path"] != directory
                    or key in targets
                ):
                    raise ValueError(f"Wrong or duplicate Tuist target: {key}")
                targets[key] = value
                configuration[key] = {
                    # Compare evaluated declarations, including external products.
                    # Inputs are tracked by ownership and destinations form a set.
                    **{
                        k: v
                        for k, v in value.items()
                        if k not in ("sources", "resources")
                    },
                    "settings": build_settings(value),
                    "destinations": sorted(value.get("destinations", [])),
                }
        return targets, configuration

    def links(self, tuist, targets):
        """A project reference and its resolved graph edge must agree."""

        def node(entry):
            item = entry["target"]
            return self.target(item["path"], item["name"])

        links = {name: set() for name in targets}
        resolved_inputs = {}
        for entry, dependencies in pairs(tuist["dependencies"]):
            key = node(entry)
            if not local(key):
                continue
            if key not in targets or key in resolved_inputs:
                raise UnknownInput(f"Unknown or duplicate dependency list for {key}")
            resolved_inputs[key] = sorted(dependencies, key=sort_key)
            resolved = {node(d) for d in dependencies if "target" in d}
            links[key] = {name for name in resolved if local(name)}
        tuple(TopologicalSorter(links).static_order())
        for key, value in targets.items():
            if (
                self.declared_links(key, value) != links[key]
                or not links[key] <= targets.keys()
            ):
                raise UnknownInput(f"Unresolved local links in {key}")
        return links, resolved_inputs

    def declared_links(self, key, value):
        declared = set()
        for link in value["dependencies"]:
            if "target" in link:
                declared.add(f"{key.rsplit('/', 1)[0]}/{link['target']['name']}")
            elif "project" in link:
                declared.add(
                    self.target(link["project"]["path"], link["project"]["target"])
                )
            elif "xcframework" not in link or local(
                self.relative(link["xcframework"]["path"])
            ):
                raise UnknownInput(f"Unsupported dependency in {key}")
        return {name for name in declared if local(name)}

    def target_files(self, key, value):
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
                if not self.relative(item["folderReference"]["path"]).startswith(
                    "Tuist/.build/"
                ):
                    raise UnknownInput(f"Unaccounted copy in {key}")
        sources = {self.relative(s["path"]) for s in value["sources"]}
        resources = set()
        for item in value["resources"]["resources"]:
            if set(item) not in ({"file"}, {"folderReference"}):
                raise UnknownInput(f"Unsupported resource in {key}")
            resources.add(self.relative(next(iter(item.values()))["path"]))
        return sources, resources

    def checked_file(self, key, name):
        path = self.root / name
        if name not in self.files or self.relative(path) != name or not path.is_file():
            raise UnknownInput(f"{key}: missing or linked input {name}")
        return name

    def check_readers(self):
        """A linked helper can resolve a different checkout even with identical bytes."""
        for entry, expected in AUDITED.items():
            self.checked_file("build reader", entry)
            if hashlib.sha256((self.root / entry).read_bytes()).hexdigest() != expected:
                raise UnknownInput(f"Review the build inputs of {entry}")
            if entry.endswith(".py") and any(
                str(folder / "__init__.py") in self.files
                for folder in Path(entry).parents
            ):
                raise UnknownInput(f"Review the package initializers for {entry}")

    def tracked_files(self, key, names):
        for name in names:
            path = self.root / name
            if name in self.files and path.is_file():
                yield name
            elif name != "." and path.is_dir():
                # A case-insensitive lookup can open a misspelled folder while
                # the exact prefix below silently drops every resource in it.
                children = [p for p in self.files if p.startswith(name + "/")]
                if not children:
                    raise UnknownInput(
                        f"{key}: no tracked files under {name}. Check the folder spelling"
                    )
                for child in children:
                    yield self.checked_file(key, child)
            else:
                raise UnknownInput(f"Untracked input to {key}: {name}")

    def script_inputs(self, key, value):
        for script in value["scripts"]:
            reader = script["script"].get("scriptPath")
            path = self.relative(reader["path"]) if reader else None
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
                for item in fixture_inputs(self.files):
                    yield self.checked_file(key, item)

    def check_package(self, package, manifest, sources, resources, links):
        modules = {f"./{t['name']}": t for t in package["targets"]}
        dumped = test_targets.direct_dependencies(manifest)
        if set(modules) != {n for n in sources if n.startswith("./")} or set(
            dumped
        ) != {"package:" + t["name"] for t in modules.values()}:
            raise UnknownInput("Different Tuist and SwiftPM targets")
        for key, module in modules.items():
            expected_sources = {str(Path(module["path"], p)) for p in module["sources"]}
            expected_resources = {
                self.relative(r["path"]) for r in module.get("resources", [])
            }
            expected_links = {
                f"./{name}" for name in module.get("target_dependencies", [])
            }
            raw = {
                f"./{n}" for n in dumped["package:" + module["name"]]
            } & modules.keys()
            if (sources[key], resources[key], links[key], raw) != (
                expected_sources,
                expected_resources,
                expected_links,
                expected_links,
            ):
                raise UnknownInput(f"SwiftPM and Tuist disagree about {key}")

    def test_inventory(self, schemes, apps, products):
        def identifiers(refs):
            return unique(self.target(ref["projectPath"], ref["name"]) for ref in refs)

        def tests(scheme):
            action = schemes[scheme]["testAction"]
            entries = action["targets"]
            if action["skippedTests"] or any(t["isSkipped"] for t in entries):
                raise ValueError(f"Skipped targets in {scheme}")
            return identifiers(t["target"] for t in entries)

        def built(scheme):
            return identifiers(schemes[scheme]["buildAction"]["targets"])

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
        return units, images, members


def sort_key(value):
    return json.dumps(value, sort_keys=True)


def read_graph(root, files, tuist, package, manifest):
    """Join evaluated inputs, preserving every owner of a file or folder."""
    checkout = Checkout(root, files)
    checkout.check_readers()
    try:
        check_spelling(files)
    except ValueError as error:
        raise UnknownInput(str(error)) from error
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

    targets, configuration = checkout.projects(tuist)
    links, resolved = checkout.links(tuist, targets)
    owners = defaultdict(set)
    source_owners, resource_owners = defaultdict(set), defaultdict(set)
    products = {}
    sources, resources = {}, {}
    for key, value in targets.items():
        sources[key], resources[key] = checkout.target_files(key, value)
        for path in sources[key]:
            checkout.checked_file(key, path)
            source_owners[path].add(key)
            owners[path].add(key)
        for path in checkout.tracked_files(key, resources[key]):
            resource_owners[path].add(key)
            owners[path].add(key)
        for path in checkout.script_inputs(key, value):
            owners[path].add(key)
        if value.get("destinations") == ["mac"]:
            # Keep the target's inputs and edges in the graph. Only its
            # physical product is absent from the simulator build.
            continue
        if value["product"] in (
            "app",
            "app_extension",
            "unit_tests",
        ) and not key.startswith("./"):
            products[key] = {
                k: value[k] for k in ("product", "productName", "bundleId")
            }
            settings = configuration[key]["settings"]
            for name in ("base", "baseDebug", "Debug"):
                layer = settings.get(name, {})
                if "PRODUCT_BUNDLE_IDENTIFIER" in layer:
                    products[key]["bundleId"] = layer["PRODUCT_BUNDLE_IDENTIFIER"][
                        "string"
                    ]["_0"]

    checkout.check_package(package, manifest, sources, resources, links)
    apps = {k for k, p in products.items() if p["product"] == "app"}
    schemes = aggregate_schemes(workspace["schemes"])
    units, images, members = checkout.test_inventory(schemes, apps, products)
    for entries in (sources, resources, links):
        if entries[GROUP] != set().union(*(entries[n] for n in members)):
            raise UnknownInput(f"{GROUP} has independent inputs")
    check_runtime_inputs(root, sorted(source_owners))
    missing_suites = {}
    checkout.checked_file("snapshot targets", str(TEST_PROJECT_MANIFEST))
    try:
        roots = snapshot_shards.snapshot_source_roots(
            (root / TEST_PROJECT_MANIFEST).read_text()
        )
        if {f"Tests/{bundle}" for bundle in roots.values()} != images:
            raise ValueError(
                f"Snapshot targets in {TEST_PROJECT_MANIFEST} disagree with {SNAPSHOTS}"
            )
        for path, bundle, suite in reference_sources(files, roots):
            target = f"Tests/{bundle}"
            checkout.checked_file(target, path)
            if suite not in files:
                missing_suites[path] = suite
            elif suite not in sources[target]:
                raise ValueError(f"{path}: {target} must compile {suite}")
            else:
                # A suite compiled into two bundles can compare the same file
                # twice, even if only one target declares the snapshot root.
                others = sorted(source_owners[suite] - {target})
                if others:
                    raise ValueError(
                        f"{path}: only {target} should compile {suite}. Also compiled by {', '.join(others)}"
                    )
                owners[path].add(target)
    except ValueError as error:
        raise UnknownInput(str(error)) from error

    # The same manifest can evaluate differently if it reads an edited file.
    # Keep this comparison separate from source ownership and dependency walks.
    configuration["actions"] = {name: schemes[name] for name in (UNIT, FULL, SNAPSHOTS)}
    # External dependencies stop at the checkout boundary, but a different
    # platform condition or product still changes the build on this side.
    configuration["manifest"] = manifest
    configuration["resolved"] = resolved
    configuration["conditions"] = sorted(
        pairs(tuist.get("dependencyConditions", [])), key=sort_key
    )
    evaluated = json.dumps(configuration, sort_keys=True)
    # Tuist can spell the package directory as /var while Xcode uses /private/var.
    for directory in {str(root), *(path for path, _ in pairs(tuist["projects"]))}:
        if Path(directory).resolve() == root:
            evaluated = evaluated.replace(f'"{directory}"', '"."').replace(
                f'"{directory}/', '"./'
            )
    return Graph(
        links,
        dict(owners),
        products,
        apps,
        units,
        images,
        members,
        configuration=json.loads(evaluated),
        source_owners=dict(source_owners),
        resource_owners=dict(resource_owners),
        missing_suites=missing_suites,
    )


def prepare_selection(graph):
    # A valid project may still have more than one possible host or bundle ID.
    # Only the planner needs a single identity for each physical product.
    projects = {target.rsplit("/", 1)[0] for target in graph.links}
    for name in projects | graph.links.keys():
        entry = graph.configuration[name]
        settings = entry if name in projects else entry["settings"]
        for layer in settings.values():
            for key in layer:
                if key.startswith("PRODUCT_BUNDLE_IDENTIFIER["):
                    raise UnknownInput(f"Conditional product identity: {key}")
    for key, host in embedding_apps(graph.products, graph.links, graph.apps):
        graph.products[key]["host"] = host
    if graph.missing_suites:
        raise UnknownInput(f"Missing snapshot suite for {min(graph.missing_suites)}")
    return graph


def export(root, files, environment):
    # An optional export can be unavailable on the planner. Keep parsing,
    # inventory checks and cycle detection outside this recovery path.
    try:
        graph, package, manifest = project_descriptions(root, environment)
    except (FileNotFoundError, subprocess.CalledProcessError) as error:
        raise UnknownInput(f"Native graph export unavailable: {error}") from error
    return prepare_selection(read_graph(root, files, graph, package, manifest))


def describe_package(root, environment=None):
    return json.loads(
        subprocess.check_output(
            ["swift", "package", "describe", "--type", "json"],
            cwd=root,
            env=environment,
        )
    )


def project_descriptions(root, environment):
    # The workspace can also generate only the requested schemes for a worker.
    environment = dict(environment, MISE_NO_HOOKS="1", MISE_AUTO_INSTALL="0")
    environment.pop("TUIST_IOS_SELECTION", None)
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

    manifest = subprocess.check_output(
        ["swift", "package", "dump-package"], cwd=root, env=environment
    )
    return graph, describe_package(root, environment), json.loads(manifest)
