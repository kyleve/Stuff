"""Exercise the same native inputs through local selection and main archives."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Tests.Support.git_repository import GitRepository
from Tools.InstallerKit.Sources import installer_dependencies
from Tools.Testing.Sources.native_graph import attribution_configs, family_bundles
from Tools.Testing.Sources.test_selection import Graph
from Tools.Testing.Tests.test_test_selection import SelectionCommandFixture
from Tools.Tests.Support.native_manifests import manifests


STAMP = "Apple/Apps/Fourth/App/Scripts/stamp.sh"
CONFIG = "Apple/Apps/Fourth/PlugIn/attribution-sources.json"
OUTPUT = "Apple/Apps/Fourth/PlugIn/Resources/Credits/notice.json"
APP = """
let project = Project(
    targets: [
        .target(name: "Fourth", product: .app,
                sources: .paths(["//Apple/Apps/Fourth/App/Sources/**"]),
                scripts: [.post(path: "//Apple/Apps/Fourth/App/Scripts/stamp.sh",
                                name: "Stamp", basedOnDependencyAnalysis: false)],
                dependencies: [.target(name: "PlugIn", condition: .when([.catalyst]))]),
        .target(name: "PlugIn", product: .bundle,
                sources: .paths(["//Apple/Apps/Fourth/PlugIn/Sources/**"]),
                resources: [.glob(pattern: "//Apple/Apps/Fourth/PlugIn/Resources/Credits/notice.json")],
                dependencies: [.external(name: "PublicCore")]),
        .target(name: "ReaderTests", product: .unitTests,
                sources: .paths(["//Apple/Apps/Fourth/App/Tests/**"]),
                dependencies: [.target(name: "Fourth")]),
        .target(name: "FourthViewer", product: .app,
                sources: .paths(["//Apple/Apps/Fourth/Viewer/Sources/**"])),
        .target(name: "ServerApp", product: .app,
                sources: .paths(["//Apple/Apps/MrReview/Tools/ServerApp/Sources/**"]),
                resources: [.glob(pattern: "//Apple/Apps/MrReview/Tools/ServerApp/Resources/**")]),
        .target(name: "MrReview", product: .app,
                sources: .paths(["//Apple/Apps/MrReview/App/Sources/**"]),
                dependencies: [.external(name: "PublicCore")]),
        .target(name: "FourthUnrelatedTests", product: .unitTests,
                sources: .paths(["//Apple/Apps/MrReview/App/Tests/**"]),
                dependencies: [.target(name: "MrReview")]),
    ],
)
"""


class NativeGraphTests(unittest.TestCase):
    def setUp(self):
        self.package, self.tests = manifests()
        self.graph = Graph.read(self.package, self.tests, APP)

    def test_family_membership_uses_literal_sources_not_names_or_resources(self):
        for family, expected in [
            ("Fourth", {"ReaderTests"}),
            ("MrReview", {"FourthUnrelatedTests"}),
            ("Absent", set()),
        ]:
            with self.subTest(family=family):
                self.assertEqual(expected, self.graph.family_bundles(family))
                self.assertEqual(expected, family_bundles(family, self.tests, APP))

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

    def test_computed_and_escaping_build_inputs_cannot_prove_skips(self):
        for replacement in ("computedPath", '"//../escape.sh"', '"local.sh"'):
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                Graph.read(
                    self.package, self.tests, APP.replace(f'"//{STAMP}"', replacement)
                )

    def test_one_trusted_graph_serves_every_archive_and_both_comparisons(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        repo = GitRepository(root)
        apps = [
            {
                "id": name.lower(),
                "name": name,
                "bundleIdentifier": f"com.stuff.{name.lower()}",
                "signing": {
                    "host": {
                        "name": name,
                        "environment_key": f"TUIST_{name.upper()}_PROFILE",
                    }
                },
            }
            for name in ("Fourth", "MrReview")
        ]
        self.package["dependencies"] = []
        repo.write(".github/installer-apps.json", json.dumps(apps))
        repo.write("Package.swift", "// trusted checkout")
        repo.write("Tests/Project.swift", self.tests)
        repo.write("Apps/Project.swift", APP)
        repo.write(CONFIG, json.dumps({"output": OUTPUT}))
        repo.write(STAMP, "#!/bin/bash")
        (root / STAMP).chmod(0o755)
        previous = repo.commit()
        with patch.object(
            installer_dependencies, "read_package", return_value=self.package
        ):
            for path, skipped in (
                (STAMP, {"mrreview"}),
                (CONFIG, {"mrreview"}),
                ("Apple/Apps/Fourth/Viewer/Sources/Tool.swift", {"mrreview", "fourth"}),
                ("Shared/Core/Sources/Core.swift", set()),
                ("Apple/Apps/Fourth/App/Scripts/new.sh", set()),
            ):
                with self.subTest(path=path):
                    if path == CONFIG:
                        repo.write(path, json.dumps({"output": OUTPUT, "sources": []}))
                    else:
                        repo.write(path, "new")
                    head = repo.commit()
                    archives = installer_dependencies.ArchiveDependencies(root, head)
                    self.assertEqual(
                        skipped,
                        {
                            app["id"]
                            for app in apps
                            if archives.unaffected(app["id"], previous, previous)
                        },
                    )
                    previous = head
        for output in (
            "Apple/Apps/Fourth/App/out.json",
            str(root / OUTPUT),
            "../out.json",
        ):
            repo.write(CONFIG, json.dumps({"output": output}))
            with self.subTest(output=output), self.assertRaises(ValueError):
                attribution_configs(root)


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
