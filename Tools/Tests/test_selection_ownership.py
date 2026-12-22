"""Regression checks for paths that appear to have a single owner."""

import json
import unittest

from Tools.Tests.test_test_selection import Graph, SelectionCommandFixture, manifests


class ShortcutTests(unittest.TestCase):
    def test_native_owners_survive_independent_routing(self):
        package, project = manifests()
        for root, path in (
            ("Where/Specifications", "Where/Specifications/NewCase/NewCase.tla"),
            ("SubwayMosaic/src", "SubwayMosaic/src/preview.ts"),
            ("Tools/Reports", "Tools/Reports/cost.py"),
            ("Tools/Tests", "Tools/Tests/test_report.py"),
            (".circleci/Tests", ".circleci/Tests/test_worker.py"),
            (".bumper/Tests", ".bumper/Tests/Rules.swift"),
            (".agents/skills/new", ".agents/skills/new/agents/openai.yaml"),
            ("Shared/Flyover/Web/src", "Shared/Flyover/Web/src/app.ts"),
        ):
            with self.subTest(root=root):
                graph = Graph.read(
                    package, project.replace("Shared/UI/Tests/**", root + "/**")
                )
                report = graph.select([path])
                self.assertEqual(["UITests"], report["selected"])
                self.assertEqual([path], report["reasons"]["UITests"])
                if root.startswith("Where/"):
                    self.assertEqual(["NewCase"], report["tla_specs"])
                elif root.startswith("SubwayMosaic/"):
                    self.assertIn("subway mosaic", report["independent_checks"])
                with self.assertRaises(ValueError):
                    graph.validate_shortcuts(set())

    def test_shortcuts_cover_future_inputs_including_generated_artwork(self):
        package, project = manifests()
        graph = Graph.read(package, project)
        graph.validate_shortcuts({"Shared/UI/Sources/Icon.png"})
        for path in (
            "SubwayMosaic/public/Icon.png",
            "Plans/Artwork/Icon.png",
            "Tools/Reports/report.py",
            "Tools/Tests/test_report.py",
        ):
            with self.subTest(path=path), self.assertRaises(ValueError):
                graph.validate_shortcuts({path})
        for pattern in (
            "Where/**",
            "Tools/**",
            "Tools/Reports/*.py",
            "Tools/Tests/example_test.rb",
            ".circleci/Tests/*.py",
            "Shared/Flyover/Web/src/assets/*.png",
            "BumperBowling.swift",
            ".agents/skills/demo/agents/**",
            "SubwayMosaic/src/*.swift",
            "Plans/**",
            "Shared/Copy.md",
        ):
            with self.subTest(pattern=pattern), self.assertRaises(ValueError):
                Graph.read(
                    package, project.replace("Shared/UI/Tests/**", pattern)
                ).validate_shortcuts(set())

        package["targets"][0]["path"] = "Where/Specifications/NewCase"
        with self.assertRaises(ValueError):
            Graph.read(package, project).validate_shortcuts(set())

    def test_standalone_tools_keep_models_but_do_not_mask_other_inputs(self):
        graph = Graph.read(*manifests())
        path = "Tools/Reports/example.py"
        report = graph.select(
            [path, "Where/Specifications/Sync/Sync.tla", "CI_COST.md"]
        )
        self.assertEqual(["Sync"], report["tla_specs"])
        self.assertEqual(["Python tool tests"], report["independent_checks"])
        self.assertFalse(
            report["selected"] or report["host_tests"] or report["unowned_paths"]
        )
        self.assertFalse(report["tests_only"])
        self.assertEqual("full", graph.select([path], unsafe={path})["mode"])
        self.assertEqual("full", graph.select([path, "Tools/ci_changes.py"])["mode"])
        mixed = graph.select([path, "Shared/UI/Sources/View.swift"])
        self.assertEqual(["UISnapshotTests", "UITests"], mixed["selected"])
        self.assertIn("Python tool tests", mixed["independent_checks"])
        self.assertIn("architecture", mixed["independent_checks"])

    def test_markdown_in_a_declared_resource_cannot_be_ignored(self):
        package, project = manifests()
        project = project.replace(
            "Shared/Core/Tests/Fixtures", "Shared/Core/Tests/Copy"
        )
        package["targets"][1]["resources"] = [{"path": "Help"}]
        graph = Graph.read(package, project)
        for path, names in (
            ("Shared/Core/Tests/Copy/Future.md", ["CoreTests"]),
            ("Shared/UI/Sources/Help/Future.md", ["UISnapshotTests", "UITests"]),
        ):
            with self.subTest(path=path):
                report = graph.select([path])
                self.assertEqual([], report["ignored_documentation"])
                self.assertEqual(names, report["selected"])
        with self.assertRaises(ValueError):
            graph.validate_shortcuts(set())

    def test_only_test_owners_can_qualify_for_the_first_filtering_stage(self):
        package, project = manifests()
        graph = Graph.read(package, project)
        helper = "Shared/UI/Tests/Support/TestStore.swift"
        self.assertTrue(graph.select([helper, "README.md"])["tests_only"])
        for path in ("Shared/UI/Sources/Screen.swift", "Package.swift", "unknown"):
            with self.subTest(path=path):
                self.assertFalse(graph.select([helper, path])["tests_only"])

        # A test-looking path can also feed a library that other targets import.
        package["targets"][0]["path"] = "Shared/UI/Tests/Support"
        self.assertFalse(Graph.read(package, project).select([helper])["tests_only"])


class SelectionModeTests(SelectionCommandFixture):
    def test_staged_executable_is_not_masked_by_unstaged_reversion(self):
        path = "Shared/UI/Sources/AGENTS.md"
        self.write(path, "guide")
        self.git("config", "core.filemode", "true")
        self.git("add", path)
        self.git("commit", "-qm", "regular guide")
        (self.root / path).chmod(0o755)
        self.git("add", path)
        (self.root / path).chmod(0o644)
        report = self.preview("--base", "HEAD")
        self.assertEqual([path], report["changed_paths"])
        self.assertEqual([], report["ignored_documentation"])
        self.assertEqual("full", report["mode"])
        self.assertEqual(
            "empty", self.preview("--base", "HEAD", "--head", "HEAD")["mode"]
        )

    def test_untracked_links_and_executables_do_not_earn_a_documentation_skip(self):
        guide = "Plans/Future/notes.md"
        self.write(guide, "# guide")
        (self.root / guide).chmod(0o755)
        link = "Plans/Future/diagram.svg"
        (self.root / link).symlink_to("missing")
        report = self.preview()
        self.assertEqual(sorted([guide, link]), report["changed_paths"])
        self.assertEqual([], report["ignored_documentation"])
        self.assertEqual("full", report["mode"])

    def test_historical_removal_of_an_executable_cannot_earn_a_skip(self):
        guide = "Shared/UI/Sources/README.md"
        self.write(guide, "# guide")
        (self.root / guide).chmod(0o755)
        self.git("add", guide)
        self.git("commit", "-qm", "executable guide")
        self.git("rm", "-q", guide)
        self.git("commit", "-qm", "remove executable")
        report = self.preview("--base", "HEAD^", "--head", "HEAD")
        self.assertEqual([guide], report["changed_paths"])
        self.assertEqual([], report["ignored_documentation"])
        self.assertEqual("full", report["mode"])


class RegisteredArtworkTests(SelectionCommandFixture):
    registry = ".github/installer-apps.json"
    light = "App/Sources/Icon.png"
    dark = "App/Sources/Dark.png"

    def registrations(self):
        return json.dumps(
            [
                {
                    "id": "app",
                    "name": "App",
                    "bundleIdentifier": "com.stuff.app",
                    "site": {
                        "subtitle": "Example",
                        "icon": self.light,
                        "darkIcon": self.dark,
                    },
                }
            ]
        )

    def commit_registry(self):
        self.write(self.registry, self.registrations())
        self.write(self.light, "original light")
        self.write(self.dark, "original dark")
        self.git("add", self.registry, self.light, self.dark)
        self.git("commit", "-qm", "register icons")

    def test_both_appearances_are_shared_with_the_installer_site(self):
        self.commit_registry()
        self.write(self.light, "light icon")
        self.write(self.dark, "dark icon")
        report = self.preview("--base", "HEAD")
        self.assertEqual(["AppTests", "ToolsSnapshotTests"], report["selected"])
        for bundle in report["selected"]:
            self.assertEqual(sorted([self.light, self.dark]), report["reasons"][bundle])
        self.assertFalse(report["tests_only"])

    def test_pinned_preview_uses_committed_site_data_and_local_move_widens(self):
        self.commit_registry()
        self.write(self.light, "light icon")
        self.git("add", self.light)
        self.git("commit", "-qm", "edit icon")
        self.write(
            self.registry, self.registrations().replace(self.light, "Other/Icon.png")
        )
        report = self.preview("--base", "HEAD^", "--head", "HEAD")
        self.assertEqual(["AppTests", "ToolsSnapshotTests"], report["selected"])
        self.assertEqual("full", self.preview("--base", "HEAD^")["mode"])

    def test_unreadable_or_escaping_registration_widens_even_on_an_owned_edit(self):
        for data in (
            None,
            "{",
            "[]",
            self.registrations().replace(self.dark, "../Dark.png"),
        ):
            with self.subTest(registry=data):
                if data is None:
                    (self.root / self.registry).unlink()
                else:
                    self.write(self.registry, data)
                self.git("add", self.registry)
                self.git("commit", "-qm", "invalid registration")
                self.write("App/Sources/View.swift", "feature edit")
                report = self.preview("--base", "HEAD")
                self.assertEqual(["App/Sources/View.swift"], report["changed_paths"])
                self.assertEqual("full", report["mode"])
                self.assertTrue(report["fallback_reason"])
