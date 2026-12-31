"""A Swift package consumed by a test host through a Tuist project link."""

from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Apple import ios_inputs
from Tools.Apple.artifacts import FULL, GROUP, SNAPSHOTS, UNIT


def exports(root):
    tests = str(root / "Tests")
    package = str(root)
    grouped = GROUP.split("/")[1]
    assets = dict(path=str(root / "Feature/Assets"))

    def target(name, product, *dependencies):
        return dict(
            name=name,
            productName=name,
            product=product,
            bundleId=name,
            dependencies=list(dependencies),
            resources=dict(resources=[]),
            sources=[],
            scripts=[],
            copyFiles=[],
            buildableFolders=[],
            coreDataModels=[],
            buildRules=[],
            rawScriptBuildPhases=[],
        )

    def node(name, path=tests):
        return dict(target=dict(name=name, path=path))

    def project(path, *targets):
        return dict(path=path, targets={t["name"]: t for t in targets})

    def scheme(name, test):
        bundle = dict(projectPath=tests, name=test)
        built = (
            [bundle]
            if name == SNAPSHOTS
            else [bundle, dict(projectPath=tests, name="Host")]
        )
        return dict(
            name=name,
            buildAction=dict(preActions=[], postActions=[], targets=built),
            testAction=dict(
                preActions=[],
                postActions=[],
                skippedTests=[],
                targets=[dict(target=bundle, isSkipped=False)],
            ),
        )

    library = target("Feature", "framework")
    library["resources"]["resources"] = [dict(folderReference=assets)]
    host = target("Host", "app", dict(project=dict(path=package, target="Feature")))
    desktop = dict(target("Server", "app"), destinations=["mac"])
    units = ["FruitTests", grouped, "FruitSnapshotTests"]
    bundles = [target(name, "unit_tests", node("Host")) for name in units]
    edges = [node("Host"), [node("Feature", package)]]
    for name in units:
        edges.extend([node(name), [node("Host")]])
    schemes = [
        scheme(UNIT, units[0]),
        scheme(FULL, grouped),
        scheme(SNAPSHOTS, units[2]),
    ]
    tuist = dict(
        path=package,
        workspace=dict(path=package, schemes=schemes),
        dependencies=edges,
        projects=[
            package,
            project(package, library),
            tests,
            project(tests, host, desktop, *bundles),
        ],
    )
    feature = dict(name="Feature", path="Feature", sources=[], resources=[assets])
    description = dict(path=package, targets=[feature])
    manifest = dict(
        packageKind=dict(root=[package]), targets=[dict(name="Feature")], products=[]
    )
    return tuist, description, manifest


class InputTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve()
        self.file = "Feature/Assets/en/labels.txt"
        (self.root / self.file).parent.mkdir(parents=True)
        (self.root / self.file).touch()
        self.tuist, self.package, self.manifest = exports(self.root)
        self.targets = self.tuist["projects"][-1]["targets"]
        self.suite = "Apple/Fruit/SnapshotTests/CardTests.swift"
        self.files = {self.file, self.suite, "Tests/Project.swift"}
        (self.root / self.suite).parent.mkdir(parents=True)
        (self.root / self.suite).write_text("struct CardTests {}")
        (self.root / "Tests").mkdir()
        (self.root / "Tests/Project.swift").write_text(
            'unitTests(name: "FruitSnapshotTests", sources: .paths(["//Apple/Fruit/SnapshotTests/**"]))'
        )
        self.targets["FruitSnapshotTests"]["sources"] = [
            {"path": str(self.root / self.suite)}
        ]

    def read(self):
        with patch.dict(ios_inputs.AUDITED, clear=True):
            graph = ios_inputs.read_graph(
                self.root, self.files, self.tuist, self.package, self.manifest
            )
        return ios_inputs.prepare_selection(graph)

    def test_an_openable_manifest_must_still_match_the_tree(self):
        self.files.remove("Tests/Project.swift")
        self.files.add("Tests/project.swift")
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "Tests/Project.swift"):
            self.read()

    def test_copying_the_image_does_not_prove_the_suite_is_compiled(self):
        reference = "Apple/Fruit/SnapshotTests/__Snapshots__/CardTests/phones/title.png"
        self.files.add(reference)
        (self.root / reference).parent.mkdir(parents=True)
        (self.root / reference).touch()
        self.targets["Host"]["resources"]["resources"].append(
            {"file": {"path": str(self.root / reference)}}
        )
        self.assertEqual(
            self.read().owners[reference], {"Tests/Host", "Tests/FruitSnapshotTests"}
        )
        for bundle in ("FruitTests", GROUP.split("/")[1]):
            self.targets[bundle]["sources"] = self.targets["FruitSnapshotTests"][
                "sources"
            ]
        with self.assertRaisesRegex(
            ios_inputs.UnknownInput, "Also compiled by .*FruitTests"
        ):
            self.read()
        for bundle in ("FruitTests", GROUP.split("/")[1]):
            self.targets[bundle]["sources"] = []
        self.targets["FruitSnapshotTests"]["sources"].clear()
        with self.assertRaisesRegex(
            ios_inputs.UnknownInput, "FruitSnapshotTests must compile"
        ):
            self.read()

    def test_folder_expansion_cannot_silently_drop_a_resource(self):
        for directory in ("Feature/assets", "Feature/Empty", "."):
            path = self.root / directory
            path.mkdir(exist_ok=True)
            checkout = ios_inputs.Checkout(self.root, self.files)
            with (
                self.subTest(directory=directory),
                self.assertRaises(ios_inputs.UnknownInput),
            ):
                list(checkout.tracked_files("App", {directory}))
        self.files.add("Feature/assets/other.txt")
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "Ambiguous"):
            self.read()
        self.files.remove("Feature/assets/other.txt")
        link = "Feature/Assets/link"
        (self.root / link).symlink_to(self.root / self.file)
        self.files.add(link)
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "[Ll]inked"):
            self.read()

    def test_script_inputs_outside_the_native_roots_must_be_regular_files(self):
        self.targets["Host"]["scripts"] = [
            dict(
                script=dict(scriptPath=dict(path=str(self.root / ios_inputs.FIXTURE))),
                shellPath="/bin/sh",
                inputPaths=[],
                outputPaths=[],
                inputFileListPaths=[],
                outputFileListPaths=[],
            )
        ]
        name = "Web/InstallerKit/src/example.txt"
        page = self.root / name
        page.parent.mkdir(parents=True)
        page.touch()
        self.files.add(name)
        self.assertEqual(self.read().owners[name], {"Tests/Host"})
        page.unlink()
        page.symlink_to(self.root / self.file)
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "Linked input"):
            self.read()

    def test_a_linked_parent_can_preserve_the_entire_target_suffix(self):
        parent = self.root / "Web"
        parent.mkdir()
        (parent / "Feature").symlink_to(self.root / "Feature")
        self.package["targets"][0]["resources"][0]["path"] = str(
            parent / "Feature/Assets"
        )
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "Linked input"):
            self.read()

    def test_conditional_product_identity_only_blocks_selection(self):
        self.targets["Host"]["settings"] = {
            "base": {
                "PRODUCT_BUNDLE_IDENTIFIER[sdk=iphonesimulator*]": {
                    "string": {"_0": "app"}
                }
            }
        }
        with patch.dict(ios_inputs.AUDITED, clear=True):
            graph = ios_inputs.read_graph(
                self.root, self.files, self.tuist, self.package, self.manifest
            )
        with self.assertRaisesRegex(
            ios_inputs.UnknownInput, "Conditional product identity"
        ):
            ios_inputs.prepare_selection(graph)

    def test_only_an_ios_capable_app_needs_an_ios_build_action(self):
        self.assertEqual(self.read().apps, {"Tests/Host"})
        server = self.tuist["projects"][-1]["targets"]["Server"]
        server["destinations"] = ["iPad", "macCatalyst"]
        with self.assertRaisesRegex(ValueError, "actions do not cover"):
            self.read()

    def test_an_external_product_can_change_without_a_local_edge_change(self):
        checkout = str(self.root / "Tuist/.build/checkouts/Icons")
        host = self.tuist["projects"][-1]["targets"]["Host"]
        original = self.read()
        host["dependencies"].append(dict(project=dict(path=checkout, target="Icons")))
        self.tuist["dependencies"][1].append(
            dict(target=dict(path=checkout, name="Icons"))
        )
        linked = self.read()
        self.assertEqual(original.links, linked.links)
        self.assertNotEqual(original.configuration, linked.configuration)

        condition = {"platformNames": ["ios"]}
        self.manifest["targets"][0]["dependencies"] = [
            {"product": ["Icons", "Icons", None, condition]}
        ]
        on_ios = self.read()
        condition["platformNames"] = ["macos"]
        self.assertNotEqual(on_ios.configuration, self.read().configuration)

    def test_nested_package_resources_reach_the_host_only_with_consistent_exports(self):
        graph = self.read()
        self.assertEqual(graph.owners[self.file], {"./Feature"})
        self.assertEqual(
            graph.consumers([self.file])[self.file].keys() & graph.outputs,
            graph.outputs,
        )
        self.assertEqual(graph.products[GROUP]["host"], "Tests/Host")
        with (
            patch.dict(self.tuist["workspace"], path="/old"),
            self.assertRaisesRegex(ValueError, "another checkout"),
        ):
            self.read()
        self.package["targets"][0]["sources"].append("missing.swift")
        with self.assertRaisesRegex(ios_inputs.UnknownInput, "disagree"):
            self.read()
