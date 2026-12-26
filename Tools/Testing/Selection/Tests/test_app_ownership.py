"""Follow app sources, scripts and generated files through local selection."""

import json
import unittest

from Tools.Testing.Selection.Sources.test_selection import Graph
from Tools.Tests.Support.native_manifests import APP, CONFIG, OUTPUT, STAMP, manifests
from Tools.Tests.Support.selection_command import SelectionCommandFixture


class NativeGraphTests(unittest.TestCase):
    def setUp(self):
        self.package, self.tests = manifests()
        self.graph = Graph.read(self.package, self.tests, APP)

    def test_product_chains_and_tests_follow_extensions_and_shared_dependencies(self):
        self.graph.add_attribution({CONFIG: OUTPUT})
        trace = {}
        shared = "Shared/Core/Sources/F.swift"
        viewer = "Apple/Apps/Fourth/Viewer/Sources/View.swift"
        report = self.graph.select([shared, STAMP, CONFIG], trace=trace)
        self.assertEqual("affected", report["mode"])
        self.assertEqual([shared], report["reasons"]["MrReviewHostTests"])
        self.assertEqual({"Fourth", "MrReview"}, set(trace[shared]["products"]))
        self.assertEqual(
            ["target:PlugIn", "target:Fourth"], trace[CONFIG]["products"]["Fourth"]
        )
        self.assertEqual(OUTPUT, trace[CONFIG]["generated"])
        for path in (STAMP, CONFIG, OUTPUT):
            self.assertEqual(["ReaderTests"], self.graph.select([path])["selected"])
        self.assertEqual("full", self.graph.select([viewer], trace=trace)["mode"])
        self.assertEqual({}, trace[viewer]["products"])
        self.assertEqual("full", self.graph.select([STAMP + ".unknown"])["mode"])
        package = self.graph.select(["Apple/Apps/MrReview/Core/Package.swift"])
        self.assertEqual(["FourthUnrelatedTests"], package["selected"])
        self.assertEqual(["MrReviewHostTests"], package["host_tests"])

    def test_standalone_host_target_keeps_its_mac_tests_and_shared_consumers(self):
        path = "Apple/Apps/MrReview/Tools/ServerApp/Resources/Icon.png"
        report = self.graph.select([path])
        self.assertEqual("affected", report["mode"])
        self.assertEqual(["MrReviewHostTests"], report["host_tests"])
        self.assertEqual([], report["selected"])
        self.assertEqual(
            "full", self.graph.select([path], review_available=False)["mode"]
        )
        self.graph.dependencies["target:Fourth"].add("target:ServerApp")
        shared = self.graph.select([path])
        self.assertEqual(["ReaderTests"], shared["selected"])
        self.assertEqual(["MrReviewHostTests"], shared["host_tests"])

    def test_shared_inputs_reach_standalone_mac_targets_and_declared_scripts(self):
        path = "Shared/UI/Sources/Logo.swift"
        self.graph.dependencies["target:ServerApp"].add("product:UI")
        trace = {}
        report = self.graph.select([path], trace=trace)
        self.assertEqual(["MrReviewHostTests"], report["host_tests"])
        self.assertIn("target:ServerApp", trace[path]["chains"]["MrReviewHostTests"])
        for options in (
            f'inputPaths: ["//{path}"], basedOnDependencyAnalysis: false',
            f'inputPaths : ["//{path}"]',
        ):
            project = APP.replace("basedOnDependencyAnalysis: false", options)
            graph = Graph.read(self.package, self.tests, project)
            self.assertIn("ReaderTests", graph.select([path])["selected"])
            self.assertIn("target:Fourth", graph.owners(path))
        for field in ("inputFileListPaths: []", "inputPaths: computed"):
            with self.subTest(field=field), self.assertRaises(ValueError):
                Graph.read(
                    self.package, self.tests, APP.replace('name: "Stamp",', field + ",")
                )


class AppOwnershipCommandTests(SelectionCommandFixture):
    def test_untracked_manifest_cannot_hide_a_pinned_deletion(self):
        self.write("Apps/Project.swift", APP)
        contents = json.dumps({"output": OUTPUT})
        self.write(CONFIG, contents)
        self.git("add", ".")
        self.git("commit", "-qm", "Add report")
        self.git("rm", CONFIG)
        self.git("commit", "-qm", "Remove report")
        self.write(CONFIG, contents)
        pinned = self.preview("--base", "HEAD^", "--head", "HEAD")
        self.assertEqual("full", pinned["mode"])
        self.assertEqual([CONFIG], pinned["unowned_paths"])
        local = self.preview("--base", "HEAD")
        self.assertEqual(["ReaderTests"], local["selected"])

    def test_declared_executable_and_its_product_have_text_and_json_evidence(self):
        self.write("Apps/Project.swift", APP)
        self.git("config", "core.filemode", "true")
        self.write(STAMP, "#!/bin/bash")
        (self.root / STAMP).chmod(0o755)
        self.git("add", ".")
        self.git("commit", "-qm", "App")
        self.write(STAMP, "edit")
        report = self.preview("--base", "HEAD")
        self.assertEqual(["ReaderTests"], report["selected"], report["fallback_reason"])
        self.assertEqual(
            {"Fourth": ["target:Fourth"]},
            report["explanation"]["paths"][STAMP]["products"],
        )
        result = self.fixture.run("test", "--explain", STAMP)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertIn("affected app: Fourth via target:Fourth", result.stdout)
        self.assertIn("Selection: affected", result.stdout)
        (self.root / STAMP).chmod(0o644)
        self.assertEqual("full", self.preview("--base", "HEAD")["mode"])

    def test_audit_warns_on_unregistered_apps_and_blocks_missing_required_hosts(self):
        self.write("Apple/Apps/Fourth/App/Sources/Main.swift", "new app")
        self.write("Apple/Apps/Fourth/Viewer/Sources/Main.swift", "developer app")
        self.git("add", "Apple")
        result = self.fixture.run("test", "--audit-ownership", "--json")
        self.assertEqual(0, result.returncode, result.stdout[-500:] + result.stderr)
        warnings = json.loads(result.stdout)["warnings"]
        self.assertIn("Unregistered app host: Apple/Apps/Fourth/App", warnings)
        self.assertNotIn("Viewer", str(warnings))
        self.write("Apps/Project.swift", APP)
        result = self.fixture.run("test", "--audit-ownership", "--json")
        self.assertEqual(1, result.returncode, result.stderr)
        self.assertIn("Missing Where host", str(json.loads(result.stdout)["errors"]))
