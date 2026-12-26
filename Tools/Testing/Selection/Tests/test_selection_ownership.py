"""Regression checks for paths that appear to have a single owner."""

import json
import unittest

from Tools.Testing.Selection.Sources.test_selection import Graph
from Tools.Tests.Support.selection_command import SelectionCommandFixture
from Tools.Tests.Support.native_manifests import manifests


class ShortcutTests(unittest.TestCase):
    def test_region_native_inputs_keep_bundles_and_offline_generation(self):
        from Tools.CI.Sources.ci_paths import REGION_KIT

        package, project = manifests()
        package["targets"][1]["path"] = REGION_KIT + "Sources"
        graph = Graph.read(package, project)
        for name in ("Coordinate.swift", "Resources/regions.json"):
            with self.subTest(name=name):
                result = graph.select([REGION_KIT + "Sources/" + name])
                self.assertEqual(result["selected"], ["UISnapshotTests", "UITests"])
                self.assertIn("region:offline", result["independent_checks"])
                self.assertNotIn("region:gis", result["independent_checks"])

    def test_native_owners_survive_independent_routing(self):
        package, project = manifests()
        for root, path in (
            ("Specifications/Where", "Specifications/Where/NewCase/NewCase.tla"),
            ("Web/SubwayMosaic/src", "Web/SubwayMosaic/src/preview.ts"),
            ("Tools/Reports", "Tools/Reports/Sources/cost.py"),
            (
                "Apple/Apps/Where/RegionKit/Tools/Boundaries",
                "Apple/Apps/Where/RegionKit/Tools/Boundaries/Sources/europe.py",
            ),
            ("Tools/Tests", "Tools/Tests/test_report.py"),
            ("Tools/Reports/Tests", "Tools/Reports/Tests/test_report.py"),
            (
                "Apple/Apps/Example/Tools/Tests/Commands",
                "Apple/Apps/Example/Tools/Tests/Commands/test_archive.py",
            ),
            (".circleci/Tests", ".circleci/Tests/test_worker.py"),
            (".bumper/Tests", ".bumper/Tests/Rules.swift"),
            (".agents/skills/new", ".agents/skills/new/agents/openai.yaml"),
            ("Web/Flyover/src", "Web/Flyover/src/app.ts"),
        ):
            with self.subTest(root=root):
                graph = Graph.read(
                    package, project.replace("Shared/UI/Tests/**", root + "/**")
                )
                report = graph.select([path])
                self.assertEqual(["UITests"], report["selected"])
                self.assertEqual([path], report["reasons"]["UITests"])
                if root.startswith("Specifications/"):
                    self.assertEqual(["NewCase"], report["tla_specs"])
                elif root.startswith("Web/SubwayMosaic/"):
                    self.assertIn("site Web/SubwayMosaic", report["independent_checks"])
                with self.assertRaises(ValueError):
                    graph.validate_shortcuts(set())

    def test_shortcuts_cover_future_inputs_including_generated_artwork(self):
        package, project = manifests()
        graph = Graph.read(package, project)
        graph.validate_shortcuts({"Shared/UI/Sources/Icon.png"})
        for path in (
            "Web/SubwayMosaic/public/Icon.png",
            "Plans/Artwork/Icon.png",
            "Tools/Reports/Sources/report.py",
            "Tools/Tests/test_report.py",
        ):
            with self.subTest(path=path), self.assertRaises(ValueError):
                graph.validate_shortcuts({path})
        for pattern in (
            "Specifications/**",
            "Tools/**",
            "Tools/Reports/Sources/*.py",
            "Tools/New/Library/Sources/helper.rb",
            "Tools/New/Library/Tests/*.py",
            "Tools/New/Library/Tests/Support/**",
            "Tools/Tests/example_test.rb",
            "Apple/**",
            "Apple/Apps/Example/**",
            "Apple/Apps/Where/RegionKit/Tools/**",
            "Apple/Shared/Kit/Tools/Tests/**",
            "Apple/Apps/Example/Tools/Tests/Commands/test_archive.py",
            ".circleci/Tests/*.py",
            "Web/Fourth/tests/*.ts",
            "Web/Flyover/src/assets/*.png",
            "BumperBowling.swift",
            ".agents/skills/demo/agents/**",
            "Web/SubwayMosaic/src/*.swift",
            "Plans/**",
            "Shared/Copy.md",
        ):
            with self.subTest(pattern=pattern), self.assertRaises(ValueError):
                Graph.read(
                    package, project.replace("Shared/UI/Tests/**", pattern)
                ).validate_shortcuts(set())

        package["targets"][0]["path"] = "Specifications/Where/NewCase"
        with self.assertRaises(ValueError):
            Graph.read(package, project).validate_shortcuts(set())

    def test_standalone_tools_keep_models_but_do_not_mask_other_inputs(self):
        graph = Graph.read(*manifests())
        path = "Tools/Reports/Sources/example.py"
        report = graph.select(
            [path, "Specifications/Where/Sync/Sync.tla", "CI_COST.md"]
        )
        self.assertEqual(["Sync"], report["tla_specs"])
        self.assertEqual(["Python tool tests"], report["independent_checks"])
        self.assertFalse(
            report["selected"] or report["host_tests"] or report["unowned_paths"]
        )
        self.assertFalse(report["tests_only"])
        self.assertEqual("full", graph.select([path], unsafe={path})["mode"])
        self.assertEqual(
            "full", graph.select([path, "Tools/CI/Sources/ci_changes.py"])["mode"]
        )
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
    def executable_test(self):
        path = "Tools/Testing/Tests/test_shards.py"
        self.git("config", "core.filemode", "true")
        self.write(path, "value = 1\n")
        (self.root / path).chmod(0o755)
        self.write("Tools/Other/Tests/test_reader.py", "pass\n")
        self.git("add", "Tools")
        self.git("commit", "-qm", "Add executable test")
        return path

    def test_stable_executable_case_uses_each_revision_and_the_consumer_graph(self):
        path = self.executable_test()
        self.write(path, "value = 2\n")
        for stage in ("worktree", "index", "committed"):
            with self.subTest(stage=stage):
                if stage == "index":
                    self.git("add", path)
                if stage == "committed":
                    self.git("commit", "-qm", "Edit test")
                    report = self.preview("--base", "HEAD^", "--head", "HEAD")
                else:
                    report = self.preview("--base", "HEAD")
                self.assertEqual("empty", report["mode"])
                info = report["explanation"]
                self.assertEqual("tools", info["baseline"])
                self.assertNotIn("unsafe_mode", info["paths"][path])
                self.assertEqual(["Testing"], info["tools"]["groups"])
                count = 2 if stage == "committed" else 4
                self.assertEqual(["100755"] * count, info["tools"]["modes"][path])
        # A hypothetical edit supplies only the current mode, not the history.
        result = self.fixture.run("test", "--json", "--explain", path)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual("full", json.loads(result.stdout)["mode"])

    def test_executable_test_needs_a_complete_consumer_inventory(self):
        path = self.executable_test()
        self.write(path, "import Tools.Outside.unknown\n")
        report = self.preview("--base", "HEAD")
        self.assertTrue(report["explanation"]["tools"]["fallback"])
        self.assertEqual("full", report["mode"])
        self.assertTrue(report["explanation"]["paths"][path]["unsafe_mode"])

    def test_worktree_mode_transition_stays_broad_when_git_ignores_file_modes(self):
        path = "Tools/Testing/Tests/test_regular.py"
        self.write(path, "value = 1\n")
        self.git("add", path)
        self.git("commit", "-qm", "Add regular case")
        self.git("config", "core.filemode", "false")
        self.write(path, "value = 2\n")
        (self.root / path).chmod(0o755)
        report = self.preview("--base", "HEAD")
        self.assertTrue(report["explanation"]["paths"][path]["unsafe_mode"])
        self.assertEqual("full", report["mode"])

    def test_new_moved_and_temporarily_regular_executable_cases_stay_broad(self):
        path = self.executable_test()
        self.assertEqual(
            "full", self.preview("--base", "HEAD^", "--head", "HEAD")["mode"]
        )
        self.write(path, "value = 2\n")
        (self.root / path).chmod(0o644)
        self.git("add", path)
        (self.root / path).chmod(0o755)
        report = self.preview("--base", "HEAD")
        self.assertEqual("full", report["mode"])
        self.assertEqual(
            ["100755", "100755", "100644", "100755"],
            report["explanation"]["tools"]["modes"][path],
        )
        self.git("add", path)
        moved = "Tools/Testing/Tests/test_other.py"
        self.git("mv", path, moved)
        report = self.preview("--base", "HEAD")
        self.assertEqual("full", report["mode"])
        for name in (path, moved):
            self.assertTrue(report["explanation"]["paths"][name]["unsafe_mode"])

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
        links = report["explanation"]["origins"]["links"]
        for icon in (self.light, self.dark):
            self.assertIn(
                dict(
                    input=icon,
                    reader="installer HTML",
                    source=self.registry,
                    kind="registration",
                    roles=["worktree"],
                ),
                links,
            )
            self.assertIn(
                dict(
                    input=icon,
                    reader="target:App",
                    source="Apps/Project.swift",
                    kind="manifest",
                    roles=["worktree"],
                ),
                links,
            )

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


class OwnershipPreviewTests(SelectionCommandFixture):
    def test_an_import_removed_before_its_input_exists_is_only_an_inference(self):
        from Tools.Testing.Selection.Sources.test_selection import describe

        source = "Tools/Reports/Sources/cost.py"
        test = "Tools/Reader/Tests/test_report.py"
        self.write(test, "import Tools.Reports.Sources.cost\n")
        self.git("add", test)
        self.git("commit", "-qm", "Reference before the module exists")
        self.write(test, "")
        self.write(source, "# New module\n")
        report = self.preview("--base", "HEAD")
        self.assertIn(
            dict(input=source, reader=test, source=test, kind="inferred", roles=[]),
            report["explanation"]["origins"]["links"],
        )
        self.assertIn(
            f"{test} may read {source} (inferred across versions)", describe(report)
        )

    def test_a_chain_can_require_a_check_even_when_its_imports_never_coexist(self):
        source = "Tools/Reports/Sources/cost.py"
        bridge = "Tools/Reports/Sources/summary.py"
        test = "Tools/Reader/Tests/test_report.py"
        for path in (source, bridge, test):
            self.write(path, "")
        self.git("add", "Tools")
        self.git("commit", "-qm", "No imports")
        self.write(bridge, "import Tools.Reports.Sources.cost\n")
        self.git("add", bridge)
        self.write(bridge, "")
        self.write(test, "import Tools.Reports.Sources.summary\n")
        self.write(source, "# Changed")
        info = self.preview("--base", "HEAD")["explanation"]
        self.assertEqual(
            info["tools"]["chains"][source]["group:Reader"], [source, bridge, test]
        )
        self.assertEqual(
            [(source, bridge, ["index"]), (bridge, test, ["worktree"])],
            [
                (edge["input"], edge["reader"], edge["roles"])
                for edge in info["origins"]["links"]
                if edge.get("mixed")
            ],
        )
        text = self.fixture.run("test", "--dry-run", "--base", "HEAD")
        self.assertEqual(text.returncode, 0, text.stderr)
        self.assertIn("No single version", text.stdout)

        # Now both imports coexist in the index but an unrelated source
        # prevents reading it. The remaining evidence cannot prove absence.
        self.git("commit", "-qm", "The first import also exists in history")
        self.git("add", test)
        broken = self.root / "Tools/Reader/broken.py"
        broken.write_bytes(b"\xff")
        self.git("add", str(broken))
        broken.write_text("")
        self.assertEqual(
            self.git("show", ":" + bridge), "import Tools.Reports.Sources.cost"
        )
        self.assertEqual(
            self.git("show", ":" + test), "import Tools.Reports.Sources.summary"
        )
        info = self.preview("--base", "HEAD")["explanation"]
        self.assertTrue(info["tools"]["uncertainty"])
        self.assertEqual(
            info["tools"]["chains"][source]["group:Reader"], [source, bridge, test]
        )
        self.assertFalse(any(link.get("mixed") for link in info["origins"]["links"]))

    def test_hypothetical_site_shows_both_consumers_without_execution(self):
        site = "Web/InstallerKit/src/data.ts"
        result = self.fixture.run("test", "--json", "--explain", site)
        self.assertEqual(0, result.returncode, result.stderr)
        data = json.loads(result.stdout)
        self.assertEqual(["ToolsSnapshotTests"], data["selected"])
        info = data["explanation"]
        self.assertTrue(info["hypothetical"])
        self.assertFalse(info["violation"])
        self.assertEqual(info["origins"]["versions"], [{"role": "worktree"}])
        self.assertIn(
            dict(
                input="installer HTML",
                reader="target:ToolsSnapshotTests",
                source="Tests/Project.swift",
                kind="manifest",
                roles=["worktree"],
            ),
            info["origins"]["links"],
        )
        self.assertEqual(
            ["installer HTML", "target:ToolsSnapshotTests"],
            info["paths"][site]["chains"]["ToolsSnapshotTests"],
        )
        self.assertEqual(info["effective"], info["proposed"])
        jobs = {row["suite"]: row["provider"] for row in info["effective"]}
        self.assertEqual("circleci", jobs["ToolsSnapshotTests"])
        self.assertEqual("circleci", jobs["npm:stuff-installer-site:test:unit"])
        plain = self.fixture.run("test", "--explain", site)
        self.assertEqual(0, plain.returncode, plain.stderr)
        self.assertIn("Hypothetical edit", plain.stdout)
        self.assertNotIn("(working copy)", plain.stdout)
        self.assertEqual(plain.stdout.count("CI assignments (preview)"), 1)
        # Saved v1 comparisons may still have two distinct lists.
        from Tools.Testing.Selection.Sources.test_selection import describe

        del info["origins"]
        info["proposed"] = []
        self.assertEqual(describe(data).count("CI assignments (preview)"), 2)
        self.assertIn("installer HTML -> target:ToolsSnapshotTests", plain.stdout)
        self.assertNotIn("xcodebuild", self.fixture.command_log())
        self.assertFalse(self.fixture.test_work.exists())

    def test_audit_uses_one_graph_and_does_not_block_gaps(self):
        self.write("Outside/Unknown.in", "unowned")
        self.write("Plans/notes/.ciconfig", "not a declaration")
        self.git("add", "Outside", "Plans")
        result = self.fixture.run("test", "--audit-ownership", "--json")
        self.assertEqual(0, result.returncode, result.stderr)
        audit = json.loads(result.stdout)
        self.assertEqual(
            1, self.fixture.command_log().count("swift package dump-package")
        )
        self.assertEqual(len(self.git("ls-files").splitlines()), audit["tracked"])
        self.assertEqual(
            "documentation", audit["paths"]["Plans/notes/.ciconfig"]["kind"]
        )
        self.assertIn("Outside/Unknown.in", audit["gaps"])
        self.assertIn("Package.swift", audit["global_inputs"])
        self.assertEqual({}, audit["repeated"])
        self.assertFalse(audit["violation"])
        self.assertFalse(self.fixture.test_work.exists())

    def test_no_execution_options_or_escaping_files(self):
        (self.root / "outside-link").symlink_to(self.root.parent)
        for args in (
            ("--explain", "/etc/hosts"),
            ("--explain", "../file"),
            ("--explain", "outside-link/file"),
            ("--explain", "README.md", "--base", "base"),
            ("--audit-ownership", "--all"),
            ("--dry-run", "--explain", "example"),
            ("--audit-ownership", "--explain", "foo"),
        ):
            with self.subTest(args=args):
                result = self.fixture.run("test", *args)
                self.assertNotEqual(0, result.returncode)
                self.assertTrue(result.stderr)
        self.assertFalse(self.fixture.test_work.exists())

    def test_mixed_independent_routes_use_web_and_architecture_only(self):
        self.write("Web/Flyover/src/styles/base.css", "edit")
        self.write(".bumper/Tests/WhereProjectRulesTests.swift", "rule")
        info = self.preview()["explanation"]
        self.assertFalse(info["violation"])
        self.assertEqual("architecture", info["baseline"])
        self.assertIn("circleci", {r["provider"] for r in info["effective"]})
        proposed = {r["suite"] for r in info["proposed"]}
        self.assertIn("architecture:rules", proposed)
        self.assertIn("flyover:command", proposed)
        self.assertEqual(["stuff-flyover-site"], info["web"]["sites"])
        self.assertTrue(info["web"]["assigned"])
        self.assertEqual(
            set(info["web"]["assigned"]),
            {r["suite"] for r in info["proposed"] if r["provider"] == "circleci"},
        )
        self.assertIn("UITests", info["omitted"])
        self.write("Shared/UI/Tests/Other.swift", "test")
        proposed = self.preview()["explanation"]["proposed"]
        ios = [r["suite"] for r in proposed if r["environment"] == "iOS simulator"]
        self.assertEqual(["UITests"], ios)

    def test_ancestor_consumers_are_additive_and_redundancy_is_reported(self):
        self.write(
            "Shared/.ciconfig", '{"version":1,"alsoTests":["ToolsSnapshotTests"]}'
        )
        self.write(
            "Shared/UI/.ciconfig", '{"version":1,"alsoTests":["UITests","CoreTests"]}'
        )
        self.git("add", "Shared")
        self.git("commit", "-qm", "Register extra consumers")
        path = "Shared/UI/Tests/Other.swift"
        self.write(path, "other")
        report = self.preview("--base", "HEAD")
        self.assertEqual(
            ["CoreTests", "ToolsSnapshotTests", "UITests"], report["selected"]
        )
        self.assertFalse(report["tests_only"])
        reason = report["explanation"]["paths"][path]
        self.assertEqual([["Shared/UI/.ciconfig", "UITests"]], reason["redundant"])
        self.assertEqual(
            ["Shared/.ciconfig", "target:ToolsSnapshotTests"],
            reason["chains"]["ToolsSnapshotTests"],
        )
        self.write("Shared/Notes.md", "guide")
        self.assertNotIn(
            "Shared/Notes.md", self.preview("--base", "HEAD")["ignored_documentation"]
        )

    def test_declaration_inside_a_web_source_root_requires_full_validation(self):
        path = "Web/Flyover/src/.ciconfig"
        self.write(path, '{"version":1,"alsoTests":["UITests"]}')
        report = self.preview()
        self.assertEqual("full", report["mode"])
        self.assertFalse(report["skipped"])
        self.assertFalse(report["explanation"]["violation"])
        self.assertEqual("policy", report["explanation"]["paths"][path]["kind"])

    def test_bad_declaration_blocks_and_preserves_all_native_assignments(self):
        self.write("Shared/.ciconfig", '{"version":1,"alsoTests":["MissingTests"]}')
        self.git("add", "Shared")
        preview = self.preview()
        self.assertEqual("full", preview["mode"])
        self.assertFalse(preview["skipped"])
        self.assertTrue(preview["explanation"]["violation"])
        result = self.fixture.run("test", "--audit-ownership", "--json")
        self.assertEqual(1, result.returncode)
        self.assertIn("MissingTests", str(json.loads(result.stdout)["errors"]))

    def test_pinned_head_with_a_different_local_graph_cannot_justify_skip(self):
        self.write("Shared/UI/Tests/New.swift", "new")
        self.git("add", "Shared")
        self.git("commit", "-qm", "Test")
        self.write("Package.swift", "another graph")
        report = self.preview("--head", "HEAD")
        self.assertEqual("full", report["mode"])
        self.assertIn("checkout manifests", report["fallback_reason"])
        self.assertFalse(report["explanation"]["violation"])
        self.assertIn(
            dict(
                input="Shared/UI/Tests/New.swift",
                reader="target:UITests",
                source="Tests/Project.swift",
                kind="manifest",
                roles=["checkout"],
            ),
            report["explanation"]["origins"]["links"],
        )

    def test_pinned_preview_widens_for_checkout_only_web_graph_changes(self):
        self.write("Web/Flyover/src/main.ts", "feature")
        self.git("add", "Web")
        self.git("commit", "-qm", "Web feature")
        original = self.preview("--head", "HEAD")
        self.assertEqual(original["mode"], "empty")
        for path in (
            "package.json",
            "Web/Flyover/package.json",
            "Web/Flyover/playwright.config.ts",
        ):
            with self.subTest(path=path):
                data = (self.root / path).read_text()
                if path == "Web/Flyover/package.json":
                    package = json.loads(data)
                    package["scripts"].pop("test:browser")
                    package.pop("browserProjects", None)
                    data = json.dumps(package)
                self.write(path, data + "\n")
                report = self.preview("--head", "HEAD")
                self.assertEqual(report["mode"], "full")
                self.assertIn("checkout manifests", report["fallback_reason"])
                self.assertFalse(report["explanation"]["violation"])
                self.git("restore", path)

    def test_missing_git_objects_in_pinned_comparison_keep_full_validation(self):
        self.write("Web/Flyover/src/main.ts", "feature")
        self.git("add", "Web")
        self.git("commit", "-qm", "Web feature")
        git = self.fixture.bin / "git"
        git.unlink()
        self.fixture._write_executable(
            git,
            f"""#!/bin/bash
if [[ "$*" == *"cat-file --batch"* ]]; then exit 128; fi
exec "{self.git_binary}" "$@"
""",
        )
        report = self.preview("--head", "HEAD")
        self.assertEqual("full", report["mode"])
        self.assertEqual("unavailable", report["explanation"]["reason"])
        self.assertIn("Cannot read installer artwork", report["fallback_reason"])
        self.assertIn(
            "Suite comparison unavailable", " ".join(report["explanation"]["warnings"])
        )
        self.assertFalse(report["explanation"]["violation"])
        self.assertNotIn("proposed", report["explanation"])
        self.assertNotIn("effective", report["explanation"])

    def test_invalid_assignment_is_detected_before_combining_with_full_results(self):
        from Tools.CI.Sources.ci_suites import assignment_errors

        catalog = json.loads(
            (self.root / "Tools/CI/ci-validation-jobs.json").read_text()
        )["circleci"]
        self.write("Shared/UI/Tests/Other.swift", "test")
        preview = self.preview()["explanation"]
        self.assertFalse(preview["violation"])
        actual = next(r for r in preview["proposed"] if r["suite"] == "UITests")

        def errors(rows):
            return assignment_errors(rows, {"UITests"}, {"UITests"}, catalog)

        self.assertFalse(errors([actual]))
        for rows in [
            [],
            [actual, actual],
            [dict(actual, provider="github_actions", xcode="27.2")],
            [dict(actual, job=catalog["jobs"][2])],
        ]:
            self.assertTrue(errors(rows))

    def test_augmented_graph_rejects_a_shortcut_even_when_all_bundles_run(self):
        file = self.root / "Tests/Project.swift"
        file.write_text(
            file.read_text().replace("Shared/UI/Tests/**", "Tools/Reports/Sources/**")
        )
        report = self.preview()
        self.assertEqual("full", report["mode"])
        self.assertTrue(report["explanation"]["violation"])
        self.assertIn("Tools/Reports", str(report["explanation"]["errors"]))
