import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root
from Tools.Tests.model_fixture import write_model
from Tools.Testing.Tests.test_xcode_command_contracts import XcodeCommandFixture

from Tools.Testing.Sources.test_selection import Graph


def manifests():
    package = {
        "products": [{"name": "PublicCore", "targets": ["Core"]}],
        "targets": [
            {"name": "Core", "path": "Shared/Core/Sources", "dependencies": []},
            {
                "name": "UI",
                "path": "Shared/UI/Sources",
                "dependencies": [{"target": ["Core"]}],
            },
            {
                "name": "MacrosTests",
                "type": "test",
                "path": "Macros/Tests",
                "dependencies": [{"byName": ["Core"]}],
            },
        ],
    }
    package["products"].append({"name": "UI", "targets": ["UI"]})
    project = """
func unitTests() -> Target {
    var dependencies: [TargetDependency] = [
        .external(name: productDependency),
        .target(name: "Host"),
    ]
    for product in extraPackageProducts {
        dependencies.append(.external(name: product))
    }
    return .target(name: name, dependencies: dependencies)
}
let project = Project(
    targets: addingGroupedLibraryTests(to: [
        .target(
            name: "Host",
            product: .app,
            sources: .paths(["//Host/Sources/**"]),
            resources: [.glob(
                pattern: "//Host/Resources/**",
            )],
            dependencies: [.target(name: "Extension")],
        ),
        .target(
            name: "Extension",
            product: .appExtension,
            sources: .paths(["//Extension/Sources/**"]),
            dependencies: [],
        ),
"""
    for name, source, product, extra in [
        (
            "CoreTests",
            "Shared/Core/Tests/**/*.swift",
            "PublicCore",
            'resources: [.folderReference(path: "//Shared/Core/Tests/Fixtures")],',
        ),
        ("UITests", "Shared/UI/Tests/**", "UI", ""),
        ("UISnapshotTests", "Shared/UI/SnapshotTests/**", "UI", ""),
        ("ToolsSnapshotTests", "Tools/SnapshotTests/**", "External", ""),
    ] + [(f"Other{i}Tests", f"Other/{i}/Tests/**", "External", "") for i in range(11)]:
        sources = json.dumps("//" + source)
        if name == "UISnapshotTests":
            sources += ',\n                "//Shared/UI/Tests/Support/TestStore.swift"'
        project += f'''        unitTests(
            name: "{name}",
            productDependency: "{product}",
            sources: .paths([{sources}]),
            {extra}
        ),
'''
    return package, project + "    ]),\n)"


class SelectionPolicyTests(unittest.TestCase):
    def setUp(self):
        self.package, self.project = manifests()
        self.graph = Graph.read(self.package, self.project)

    def test_shared_multiline_sources_include_every_owner(self):
        report = self.graph.select(["Shared/UI/Tests/Support/TestStore.swift"])
        self.assertEqual(["UISnapshotTests", "UITests"], report["selected"])
        self.assertEqual(13, len(report["skipped"]))

    def test_nested_guidance_is_ignored_unless_it_is_a_build_input(self):
        guidance = "Shared/Core/Sources/AGENTS.md"
        test = "Shared/UI/Tests/Fixture.swift"
        report = self.graph.select([guidance, test])
        self.assertEqual(["UITests"], report["selected"])
        self.assertEqual([guidance], report["ignored_documentation"])

        resource = "Shared/Core/Sources/Resources/AGENTS.md"
        report = self.graph.select([resource, test])
        self.assertEqual([], report["ignored_documentation"])
        self.assertEqual(
            ["CoreTests", "UISnapshotTests", "UITests"], report["selected"]
        )
        self.assertEqual([resource], report["reasons"]["CoreTests"])

    def test_literal_resource_directory_and_double_star_extension(self):
        for path in (
            "Shared/Core/Tests/Nested/Test.swift",
            "Shared/Core/Tests/Fixtures/a flight.json",
        ):
            self.assertEqual(["CoreTests"], self.graph.select([path])["selected"])

    def test_product_alias_reverse_dependencies_and_host_tests(self):
        report = self.graph.select(["Shared/Core/Sources/Value.swift"])
        self.assertEqual(
            ["CoreTests", "UISnapshotTests", "UITests"], report["selected"]
        )
        self.assertEqual(["MacrosTests"], report["host_tests"])

    def test_implicit_host_and_transitive_host_extensions(self):
        for path in (
            "Host/Sources/Main.swift",
            "Host/Resources/icon.png",
            "Extension/Sources/Extension.swift",
        ):
            self.assertEqual(15, len(self.graph.select([path])["selected"]))

    def test_generated_site_inputs_and_unknown_tooling(self):
        guide = "Web/InstallerKit/AGENTS.md"
        self.assertEqual(["ToolsSnapshotTests"], self.graph.select([guide])["selected"])
        private = self.graph.select([guide], scopes={guide: "documentation"})
        self.assertEqual([], private["selected"])
        self.assertEqual([guide], private["ignored_documentation"])

        for path in (
            "Web/InstallerKit/src/components/EmptyState.astro",
            "Tools/InstallerKit/Sources/installer_update_site.py",
            "Tools/InstallerKit/Tests/Fixtures/installer_update_fixtures.py",
            "Tools/Tests/Fixtures/installer_update_site_snapshots.py",
            "package-lock.json",
        ):
            self.assertEqual(
                ["ToolsSnapshotTests"], self.graph.select([path])["selected"]
            )
        for path in (
            "Tools/Testing/Sources/test_runner.py",
            ".circleci/continue.yml",
            "unknown.swift",
            "Apps/Project.swift",
            "Tests/Project.swift",
            "Workspace.swift",
            "Tuist/ProjectDescriptionHelpers/TestSuites.swift",
            "Tools/InstallerKit/Sources/stamp-installer-info.sh",
        ):
            report = self.graph.select([path])
            self.assertEqual("full", report["mode"])
            self.assertEqual([], report["skipped"])
            self.assertEqual(["MacrosTests", "MrReviewHostTests"], report["host_tests"])

    def test_mosaic_checks_are_additive_and_unknown_inputs_still_widen(self):
        editor = "Web/SubwayMosaic/src/sign.ts"
        for path in ("package-lock.json", "Shared/Core/Sources/Core.swift"):
            with self.subTest(path=path):
                expected = self.graph.select([path])
                mixed = self.graph.select([editor, path])
                self.assertEqual("affected", mixed["mode"])
                self.assertEqual(expected["selected"], mixed["selected"])
                self.assertEqual(expected["host_tests"], mixed["host_tests"])
                self.assertIn("site Web/SubwayMosaic", mixed["independent_checks"])
        for paths in (
            ["Web/SubwayMosaic/package.json"],
            [editor, "Tools/Testing/Sources/test_runner.py"],
        ):
            with self.subTest(paths=paths):
                report = self.graph.select(paths)
                self.assertEqual("full", report["mode"])
                self.assertIn("site Web/SubwayMosaic", report["independent_checks"])
                self.assertIn("architecture", report["independent_checks"])
        self.assertEqual(
            "full", self.graph.select([editor], fallback="missing history")["mode"]
        )

    def test_standalone_packages_and_launcher_do_not_select_unrelated_apps(self):
        for path in (
            "mr-review",
            "Apple/Apps/MrReview/Portable/Package.resolved",
            "Apple/Apps/MrReview/API/Tests/Fixtures/example.md",
            "Apple/Apps/MrReview/Tools/Render/render.mjs",
            "Apple/Apps/MrReview/Tools/Sources/Service.swift",
        ):
            with self.subTest(path=path):
                docs = [
                    "README.md",
                    "Plans/plan/figure.svg",
                    "Plans/plan/v/files/a.source",
                ]
                report = self.graph.select([path, *docs])
                self.assertEqual("affected", report["mode"])
                self.assertEqual([], report["selected"])
                self.assertEqual(["MrReviewHostTests"], report["host_tests"])
                self.assertEqual([path], report["reasons"]["MrReviewHostTests"])
                self.assertEqual(sorted(docs), report["ignored_documentation"])
                self.assertEqual(["architecture"], report["independent_checks"])

    def test_shared_renderer_inputs_and_mixed_changes_keep_other_checks(self):
        for changed in (
            ["package-lock.json"],
            ["package.json"],
            ["mr-review", "Tools/SnapshotTests/Test.swift"],
        ):
            report = self.graph.select(changed)
            self.assertEqual(["ToolsSnapshotTests"], report["selected"])
            self.assertEqual(["MrReviewHostTests"], report["host_tests"])
            self.assertIn("backup upgrader", report["independent_checks"])
        report = self.graph.select(["mr-review", "unknown.swift"])
        self.assertEqual("full", report["mode"])
        self.assertIn("MrReviewHostTests", report["host_tests"])

    def test_old_product_tree_does_not_narrow_the_native_inventory(self):
        report = self.graph.select(["MrReview/Tools/Sources/Service.swift"])
        self.assertEqual("full", report["mode"])
        self.assertEqual([], report["skipped"])

    def test_mr_review_shared_sources_keep_workspace_consumers(self):
        self.package["targets"][0]["path"] = (
            "Apple/Apps/MrReview/API/Sources/MrReviewAPI"
        )
        graph = Graph.read(self.package, self.project)
        report = graph.select(
            ["Apple/Apps/MrReview/API/Sources/MrReviewAPI/Review.swift"]
        )
        self.assertEqual(
            ["CoreTests", "UISnapshotTests", "UITests"], report["selected"]
        )
        self.assertEqual(["MacrosTests", "MrReviewHostTests"], report["host_tests"])

    def test_qualified_helper_return_type_preserves_host_dependencies(self):
        graph = Graph.read(
            self.package,
            self.project.replace("-> Target", "-> ProjectDescription.Target"),
        )
        self.assertEqual(15, len(graph.select(["Host/Sources/Main.swift"])["selected"]))

    def test_empty_docs_and_unknown_rendered_markdown(self):
        self.assertEqual("empty", self.graph.select([])["mode"])
        report = self.graph.select(
            ["Apple/Apps/MrReview/README.md", "Plans/example/diagram.svg"]
        )
        self.assertEqual("empty", report["mode"])
        self.assertEqual([], report["host_tests"])
        self.assertEqual(["architecture"], report["independent_checks"])
        self.assertEqual(
            "empty", self.graph.select(["Plans/example/README.md"])["mode"]
        )
        self.assertEqual(
            "full", self.graph.select(["NewApp/Resources/content.md"])["mode"]
        )

    def test_overlapping_source_roots_are_not_first_match_wins(self):
        self.package["targets"].append(
            {"name": "Nested", "path": "Shared/Core/Sources/Nested", "dependencies": []}
        )
        self.package["products"].append({"name": "External", "targets": ["Nested"]})
        graph = Graph.read(self.package, self.project)
        report = graph.select(["Shared/Core/Sources/Nested/Value.swift"])
        self.assertEqual(15, len(report["selected"]))

    def test_equivalent_roots_cannot_bypass_native_consumers(self):
        model = "Specifications/Where/Future/Case.tla"
        project = self.project.replace(
            "Shared/UI/Tests/**", "Specifications/./Where//Future/**"
        )
        graph = Graph.read(self.package, project)
        self.assertEqual(["UITests"], graph.select([model])["selected"])
        with self.assertRaisesRegex(ValueError, "shortcut"):
            graph.validate_shortcuts(set())
        for path in ("Specifications/./Where/", "."):
            self.package["targets"][0]["path"] = path
            graph = Graph.read(self.package, self.project)
            self.assertIn("CoreTests", graph.select([model])["selected"])
            with self.assertRaisesRegex(ValueError, "shortcut"):
                graph.validate_shortcuts(set())

    def test_unsupported_sources_resources_dependencies_and_target_lists_fail(self):
        changes = [
            ('"//Shared/UI/Tests/**"', '"Shared/UI/Tests/**"'),
            (
                'sources: .paths(["//Shared/UI/Tests/**"])',
                'sources: ["//Shared/UI/Tests/**"]',
            ),
            (
                '.folderReference(path: "//Shared/Core/Tests/Fixtures")',
                '"//Shared/Core/Tests/Fixtures"',
            ),
            ("-> Target", "-> UnknownTarget"),
            ('productDependency: "PublicCore"', 'productDependency: "Public" + "Core"'),
            (
                "func unitTests()",
                'func unitTests(extraPackageProducts: [String] = ["PublicCore"])',
            ),
            (
                "func unitTests()",
                'func unitTests(resources: ResourceFileElements = ["Shared/Fixtures/**"])',
            ),
            (
                "dependencies: dependencies)",
                "dependencies: dependencies + otherDependencies)",
            ),
            ('sources: .paths(["//Shared/UI/Tests/**"])', "sources: computedSources"),
            (
                'sources: .paths(["//Shared/UI/Tests/**"])',
                'sources: .paths(["//Shared/UI/Tests/**"]) + otherSources',
            ),
            (
                'resources: [.folderReference(path: "//Shared/Core/Tests/Fixtures")]',
                "resources: computedResources",
            ),
            ("dependencies: []", "dependencies: [.target(name: computedName)]"),
            (
                '.target(name: "Extension")',
                '.target(name: "Extension", condition: .when(platforms))',
            ),
            ('name: "Extension"', "name: computedName"),
            (
                "for product in extraPackageProducts",
                "dependencies += moreDependencies\n    for product in extraPackageProducts",
            ),
        ]
        for before, after in changes:
            with self.subTest(after=after), self.assertRaises(ValueError):
                Graph.read(self.package, self.project.replace(before, after))


class SelectionCommandFixture(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.fixture = XcodeCommandFixture(self.temporary.name)
        self.root = self.fixture.root
        self.git_binary = shutil.which("git")
        (self.fixture.bin / "git").unlink()
        (self.fixture.bin / "git").symlink_to(self.git_binary)
        package, project = manifests()
        # Public command fixtures need the actual host suite known to the runner.
        package["targets"][-1]["name"] = "PeriscopeMacrosTests"
        self.write("Tests/Project.swift", project)
        self.write(
            "Apps/Project.swift",
            """
let appScheme = Scheme(buildAction: .buildAction(targets: ["App"]))
let project = Project(
    targets: [
        .target(name: "Where", product: .app, sources: .paths(["//Apple/Apps/Where/App/Sources/**"])),
        .target(name: "Plugin", product: .bundle, sources: .paths(["//Plugin/Sources/**"])),
        .target(name: "App", product: .app, sources: .paths(["//App/Sources/**"]),
                resources: [.glob(pattern: "//App/Resources/**")],
                dependencies: [
                    .target(name: "Plugin", condition: .when([.catalyst])),
                    .external(name: "UI", condition: .when([.ios])),
                ]),
        .target(name: "AppTests", product: .unitTests, sources: .paths(["//App/Tests/**"]),
                dependencies: [.target(name: "App")]),
    ],
)
""",
        )
        (self.root / "package-fixture.json").write_text(json.dumps(package))
        self.fixture._write_executable(
            self.fixture.bin / "swift",
            """#!/bin/bash
printf 'swift %s\\n' "$*" >>"$TOOL_LOG"
if [ "${PACKAGE_STATUS:-0}" != 0 ]; then exit "$PACKAGE_STATUS"; fi
cat package-fixture.json
""",
        )
        self.git("init", "-q")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        self.fixture._copy("package.json")
        for site in json.loads((self.root / "package.json").read_text())["workspaces"]:
            self.fixture._copy(f"{site}/package.json")
            if (
                "test:browser"
                in json.loads((self.root / site / "package.json").read_text())[
                    "scripts"
                ]
            ):
                self.fixture._copy(f"{site}/playwright.config.ts")
        (self.root / ".gitignore").write_text(
            "home/\ncommands.log\n*.xcresult/\ntest work/\ntemporary files/\n__pycache__/\n"
        )
        self.write("Shared/UI/Tests/Support/TestStore.swift", "old")
        self.write("Tools/Tests/README.md", "Shared fixtures")
        self.write(
            "Tools/Pages/Tests/test_pages.py",
            "import unittest\nclass Publication(unittest.TestCase):\n"
            "    def test_catalog(self): print('verified Pages')\n",
        )
        self.write(
            ".circleci/Tests/test_helper.py", "print('discovered helper tests')\n"
        )
        self.fixture._write_executable(
            self.root / "snapshot-shards",
            '#!/bin/bash\nprintf "snapshot-shards %s\\n" "$*" >>"$TOOL_LOG"\n',
        )
        self.fixture._write_executable(
            self.root / "prototype",
            '#!/bin/bash\nprintf "prototype %s\\n" "$*" >>"$TOOL_LOG"\n',
        )
        self.fixture._write_executable(
            self.root / "tla-check",
            """#!/bin/bash
{
    printf 'tla-check'
    printf ' [%s]' "$@"
    printf '\\n'
} >>"$TOOL_LOG"
echo 'checker output'
if [ "${CHECKER_STATUS:-0}" = interrupt ]; then kill -INT "$$"; fi
if [ "${CHECKER_STATUS:-0}" != 0 ]; then echo 'checker failed' >&2; fi
exit "${CHECKER_STATUS:-0}"
""",
        )
        self.git("add", ".")
        self.git("commit", "-qm", "base")
        self.git("branch", "base")

    def git(self, *arguments):
        return subprocess.run(
            [self.git_binary, *arguments],
            cwd=self.root,
            capture_output=True,
            text=True,
            env={
                **os.environ,
                "GIT_CONFIG_NOSYSTEM": "1",
                "GIT_CONFIG_GLOBAL": os.devnull,
            },
            check=True,
        ).stdout.strip()

    def write(self, relative, contents):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(contents)

    def preview(self, *arguments):
        result = self.fixture.run(
            "test", "--dry-run", "--json", "--base", "base", *arguments
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertFalse(self.fixture.test_work.exists())
        self.assertNotIn("xcodebuild", self.fixture.command_log())
        self.assertNotIn("mise ", self.fixture.command_log())
        self.assertNotIn("xcrun", self.fixture.command_log())
        return json.loads(result.stdout)


class SelectionCommandTests(SelectionCommandFixture):
    def test_preview_shares_reads_across_setup_and_selection(self):
        from unittest.mock import patch
        from Tools import repository
        from Tools.CI.Sources import tool_consumers
        from Tools.Testing.Sources import test_selection

        report = "Tools/Reports/Tests/test_summary.py"
        reader = "Tools/Environments/Tests/test_reader.py"
        self.write(report, "# Original")
        self.write(reader, "# Original")
        self.write("Tools/Web/Sources/astro_site.py", "")
        self.write("Gemfile", "")
        self.write("Tools/Other/Tests/gems_test.rb", "File.join(ROOT, 'Gemfile')")
        self.write(
            "Tools/Other/Tests/test_site.py", "import Tools.Web.Sources.astro_site"
        )
        self.git("add", ".")
        self.git("commit", "-qm", "Two independent groups")
        self.write(reader, "from Tools.Reports.Tests import test_summary")
        self.git("add", reader)
        self.write(reader, "# Working copy")
        self.write(report, "# Changed")
        self.root = self.root.resolve()
        package = json.loads((self.root / "package-fixture.json").read_text())
        read = repository.working_bytes
        seen = set()

        def once(path, key):
            self.assertNotIn(path, seen)
            seen.add(path)
            return read(path, key)

        for local in (False, True):
            seen.clear()
            with (
                self.subTest(local=local),
                patch.object(test_selection, "read_package", return_value=package),
                patch.object(repository, "working_bytes", side_effect=once),
                patch.object(
                    repository, "web_workspaces", wraps=repository.web_workspaces
                ) as parse,
                patch.object(
                    tool_consumers, "_read", wraps=tool_consumers._read
                ) as scan,
                patch.object(
                    tool_consumers, "_Consumers", wraps=tool_consumers._Consumers
                ) as graph,
            ):
                result = (
                    test_selection.repository_selection(self.root, "HEAD", None)
                    if local
                    else test_selection.explain_path(self.root, report)
                )
                expected = ["Environments", "Reports"] if local else ["Reports"]
                self.assertEqual(result["explanation"]["tools"]["groups"], expected)
                self.assertIn(self.root / report, seen)
                identities = [":worktree"]
                if local:
                    identities.extend([":index", self.git("rev-parse", "HEAD^{tree}")])
                self.assertCountEqual(
                    [c.args[0].identity for c in scan.call_args_list], identities
                )
                self.assertCountEqual(
                    [c.args[0].__self__.identity for c in parse.call_args_list],
                    identities,
                )
                self.assertEqual(graph.call_count, 2 if local else 1)

    def test_origins_cover_direct_site_and_helper_chains(self):
        for path, reader, source in (
            (
                "Web/Flyover/src/new.ts",
                "workspace:Web/Flyover",
                "Web/Flyover/package.json",
            ),
            (
                ".circleci/Tests/test_helper.py",
                "circleci:helpers",
                ".circleci/Tests/test_helper.py",
            ),
        ):
            with self.subTest(path=path):
                result = self.fixture.run("test", "--json", "--explain", path)
                self.assertEqual(result.returncode, 0, result.stderr)
                links = json.loads(result.stdout)["explanation"]["origins"]["links"]
                self.assertTrue(
                    any(
                        (link["input"], link["reader"], link["source"], link["roles"])
                        == (path, reader, source, ["worktree"])
                        for link in links
                    ),
                    links,
                )

    def test_checkout_only_runner_cannot_be_attributed_to_pinned_head(self):
        path = "Apple/Apps/MrReview/API/test.swift"
        runner = self.root / "Apple/Apps/MrReview/Tools/test.rb"
        runner.unlink()
        self.write(path, "// API")
        self.git("add", ".")
        self.git("commit", "-qm", "No runner")
        clean = self.preview("--head", "HEAD")
        runner.write_text("# Local runner")
        report = self.preview("--head", "HEAD")
        self.assertEqual(clean, report)
        self.assertFalse(report["explanation"]["violation"])
        self.assertNotIn("MrReviewHostTests", report["host_tests"])
        self.assertFalse(
            any(
                link["source"] == "Apple/Apps/MrReview/Tools/test.rb"
                for link in report["explanation"]["origins"]["links"]
            )
        )

        self.git("add", str(runner))
        self.git("commit", "-qm", "Add the runner")
        clean = self.preview("--head", "HEAD")
        self.assertIn("MrReviewHostTests", clean["host_tests"])
        runner.unlink()
        self.assertEqual(clean, self.preview("--head", "HEAD"))

    def test_staged_reader_is_explained_even_when_both_groups_already_run(self):
        report = "Tools/Reports/Tests/test_ci_cost.py"
        reader = "Tools/Environments/Tests/test_worktree_cleanup.py"
        self.write(report, "# Original\n")
        self.write(reader, "# Original\n")
        self.git("add", "Tools")
        self.git("commit", "-qm", "Two independent groups")
        self.write(reader, "from Tools.Reports.Tests import test_ci_cost\n")
        self.git("add", reader)
        self.write(reader, "# Working copy\n")
        self.write(report, "# Changed\n")

        before = self.preview("--base", "HEAD")["explanation"]
        dependency = dict(
            input=report, reader=reader, source=reader, kind="import", roles=["index"]
        )
        self.assertIn(dependency, before["origins"]["links"])
        text = self.fixture.run("test", "--dry-run", "--base", "HEAD")
        self.assertEqual(text.returncode, 0, text.stderr)
        self.assertEqual(
            text.stdout.count(f"{reader} imports {report} (staged copy)"), 1
        )

        self.git("add", reader)
        after = self.preview("--base", "HEAD")["explanation"]
        for info in (before, after):
            self.assertEqual(["Environments", "Reports"], info["tools"]["groups"])
        self.assertNotIn("group:Environments", after["tools"]["chains"][report])
        self.assertFalse(
            any(link["reader"] == reader for link in after["origins"]["links"])
        )

    def test_only_the_running_copy_of_a_reports_test_requests_site_setup(self):
        test = "Tools/Reports/Tests/test_site.py"
        script = "import Tools.Web.Sources.astro_site\n"
        self.write("Tools/Web/Sources/astro_site.py", "")
        self.write("Gemfile", "")
        self.write("Tools/Other/Tests/gems_test.rb", "File.join(ROOT, 'Gemfile')")
        self.write("Tools/Other/Tests/test_site.py", script)
        self.write(test, "# Original\n")
        self.git("add", ".")
        self.git("commit", "-qm", "Original setup consumers")
        self.write(test, script)
        self.git("add", test)
        for content in ("# Working copy\n", script):
            self.write(test, content)
            info = self.preview("--base", "HEAD")["explanation"]
            self.assertEqual(["Reports"], info["tools"]["groups"])
            steps = {
                row["step"] for row in info["controls"] if row["job"] == "Tool Tests"
            }
            self.assertEqual("Install site dependencies" in steps, content == script)

    def test_local_markdown_retains_consumers_added_on_main_or_only_in_the_index(self):
        path = "Examples/guide.md"
        policy = "Examples/.ciconfig"
        suites = ["group:Reader", "site:stuff-subway-mosaic"]
        data = json.dumps({"version": 2, "alsoSuites": suites})

        def commit():
            self.git("add", ".")
            self.git("commit", "-qm", "fixture")
            return self.git("rev-parse", "HEAD")

        self.write(
            "Tools/Reader/Tests/test_reader.py",
            "import unittest\nclass Reader(unittest.TestCase):\n"
            "    def test_guide(self): print('verified Reader')\n",
        )
        self.write(path, "first")
        start = commit()
        self.write(path, "second")
        revision = commit()
        self.git("checkout", "-q", "--detach", start)
        self.write(policy, data)
        main = commit()
        self.git("checkout", "-q", "--detach", revision)
        divergent = self.preview("--base", main)
        self.write(policy, data)
        self.git("add", policy)
        (self.root / policy).unlink()
        indexed = self.preview("--base", start)
        for report, roles in ((divergent, {"target", "merge"}), (indexed, {"index"})):
            info = report["explanation"]
            self.assertEqual(info["paths"][path]["suite_declarations"][policy], suites)
            self.assertEqual(
                {name: roles for name in suites},
                {
                    link["reader"]: set(link["roles"])
                    for link in info["origins"]["links"]
                    if link["input"] == path and link["source"] == policy
                },
            )
            self.assertIn("Reader", info["tools"]["required"])
            self.assertIn("stuff-subway-mosaic", info["web"]["sites"])
            self.assertNotIn(path, report["ignored_documentation"])
        self.assertEqual(indexed["mode"], "full")
        self.git("restore", "--staged", policy)
        result = self.fixture.run("test", "--base", main)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(result.stdout.count("verified Reader"), 1)
        self.assertEqual(result.stdout.count("verified Pages"), 1)
        self.assertIn(
            "test:unit --workspace Web/SubwayMosaic", self.fixture.command_log()
        )

    def test_installer_import_on_main_adds_snapshots_to_a_mixed_pr(self):
        # The builder checks out the PR head. Only the prospective merge
        # contains both the import and the new stylesheet.
        css = "Web/SubwayMosaic/src/theme.css"
        self.write(css, "body { color: blue }")
        self.git("add", ".")
        self.git("commit", "-qm", "Existing theme")
        common = self.git("rev-parse", "HEAD")
        self.write(
            "Web/InstallerKit/src/base.css",
            '@import "../../SubwayMosaic/src/theme.css";',
        )
        self.git("add", ".")
        self.git("commit", "-qm", "Reuse the theme in installer HTML")
        main = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", "--detach", common)
        self.write(css, "body { color: red }")
        self.write("Shared/UI/Tests/Support/TestStore.swift", "changed")
        self.git("add", ".")
        self.git("commit", "-qm", "Change theme and unrelated test")
        before = self.preview("--base", common, "--head", "HEAD")
        self.assertEqual(before["selected"], ["UISnapshotTests", "UITests"])
        after = self.preview("--base", main, "--head", "HEAD")
        self.assertEqual(
            after["selected"], ["ToolsSnapshotTests", "UISnapshotTests", "UITests"]
        )
        self.assertEqual(after["reasons"]["ToolsSnapshotTests"], [css])
        origins = after["explanation"]["origins"]
        versions = {v["role"]: v for v in origins["versions"]}
        self.assertEqual(versions["ancestor"]["commit"], common)
        self.assertEqual(versions["target"]["commit"], main)
        self.assertEqual(versions["head"]["commit"], self.git("rev-parse", "HEAD"))
        self.assertEqual(
            versions["merge"]["tree"],
            self.git("merge-tree", "--write-tree", main, "HEAD"),
        )
        self.assertNotIn("commit", versions["merge"])
        self.assertNotIn("worktree", versions)
        reader = "Web/InstallerKit/src/base.css"
        self.assertIn(
            dict(
                input=css,
                reader=reader,
                source=reader,
                kind="import",
                roles=["target", "merge"],
            ),
            origins["links"],
        )
        text = self.fixture.run("test", "--dry-run", "--base", main, "--head", "HEAD")
        self.assertEqual(text.returncode, 0, text.stderr)
        self.assertIn(
            f"{reader} imports {css} (target branch, proposed merge)", text.stdout
        )

    def test_pinned_registry_cannot_hide_an_unchanged_artwork_link(self):
        app = json.loads((self.root / ".github/installer-apps.json").read_text())[0]
        icon = self.root / app["site"]["icon"]
        icon.unlink()
        icon.symlink_to("Original.png")
        original = icon.with_name("Original.png")
        original.write_bytes(b"old artwork")
        self.git("add", ".")
        self.git("commit", "-qm", "Register an indirect icon")
        original.write_bytes(b"new artwork")
        self.git("add", ".")
        self.git("commit", "-qm", "Edit only the underlying image")
        icon.unlink()
        icon.write_bytes(b"local checkout")
        report = self.preview("--base", "HEAD^", "--head", "HEAD")
        self.assertEqual("full", report["mode"])
        self.assertIn("artwork", report["fallback_reason"])

    def test_preview_and_execution_use_same_bundle_selection(self):
        self.write("Shared/UI/Tests/Support/TestStore.swift", "changed")
        report = self.preview()
        self.assertEqual(["UISnapshotTests", "UITests"], report["selected"])
        self.assertEqual(
            "", self.fixture.run("test", "--dry-run", "--base", "base").stderr
        )
        result = self.fixture.run(
            "test",
            "--base",
            "base",
            "--no-generate",
            "--skip-architecture",
            "--skip-host-tests",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        for name in report["selected"]:
            self.assertIn("-only-testing:" + name, commands)
        self.assertNotIn("-only-testing:CoreTests", commands)

    def test_preview_follows_catalyst_plugin_to_its_host_tests(self):
        self.write("Plugin/Sources/Updater.swift", "new")
        report = self.preview()
        self.assertEqual("affected", report["mode"])
        self.assertEqual(["AppTests"], report["selected"])

    def test_preview_follows_ios_only_library_to_its_host_tests(self):
        self.write("Shared/UI/Sources/Updates.swift", "new")
        report = self.preview()
        self.assertEqual("affected", report["mode"])
        self.assertEqual(["AppTests", "UISnapshotTests", "UITests"], report["selected"])

    def test_preview_combines_app_hosted_and_shared_tests(self):
        self.write("App/Sources/Feature.swift", "new")
        self.write("Shared/Core/Tests/Other.swift", "new")
        self.assertEqual(["AppTests", "CoreTests"], self.preview()["selected"])

    def test_shard_plan_selects_every_snapshot_and_retains_other_owners(self):
        plan = ".circleci/snapshot-shards.json"
        self.write(plan, "plan")
        report = self.preview()
        self.assertEqual("affected", report["mode"])
        self.assertEqual(["ToolsSnapshotTests", "UISnapshotTests"], report["selected"])
        self.assertEqual(report["snapshot_bundles"], report["selected"])
        self.assertEqual(report["unit_bundles"], report["skipped"])
        self.assertEqual(
            {name: [plan] for name in report["selected"]}, report["reasons"]
        )
        self.assertFalse(report["tests_only"] or report["host_tests"])
        self.write("Shared/UI/Tests/Spec.swift", "test")
        self.assertEqual(
            sorted([*report["selected"], "UITests"]), self.preview()["selected"]
        )
        self.write(".circleci/selection.py", "policy")
        self.assertEqual("full", self.preview()["mode"])

    def test_hypothetical_model_selection_uses_the_same_manifest_inventory_as_a_diff(
        self,
    ):
        write_model(self.root, "Replay")
        write_model(self.root, "Capture")
        for path, expected in (
            ("tla-check", ["Capture", "Replay"]),
            ("Tools/TLA/Sources/tla_selection.py", ["Capture", "Replay"]),
            ("Specifications/Where/NoSuchModel/Model.tla", ["Capture", "Replay"]),
        ):
            with self.subTest(path=path):
                result = self.fixture.run("test", "--explain", path, "--json")
                self.assertEqual(result.returncode, 0, result.stderr)
                report = json.loads(result.stdout)
                self.assertEqual(expected, report["tla_specs"])
                if "NoSuchModel" in path:
                    self.assertEqual(report["mode"], "full")
                    self.assertNotIn("model", report["explanation"]["paths"][path])
        self.assertFalse(self.fixture.test_work.exists())

    def test_preview_combines_model_and_target_reasons(self):
        project = self.root / "Tests/Project.swift"
        project.write_text(
            project.read_text()
            .replace("Shared/Core/Tests", "Apple/Apps/Where/WhereCore/Tests")
            .replace("CoreTests", "WhereCoreTests")
        )
        self.git("add", "Tests/Project.swift")
        self.git("commit", "-qm", "Where fixture")
        self.write("Apple/Apps/Where/WhereCore/Tests/ReplayTests.swift", "test")
        write_model(self.root, "Replay")
        self.write("Plans/review/README.md", "notes")
        report = self.preview("--base", "HEAD")
        self.assertEqual("affected", report["mode"])
        self.assertEqual(["WhereCoreTests"], report["selected"])
        self.assertEqual(["Replay"], report["tla_specs"])
        self.assertEqual([], report["host_tests"])
        self.assertIsNone(report["fallback_reason"])

    def test_independent_paths_run_their_checks_once_and_propagate_failures(self):
        self.write(
            "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh", "echo built-shell\n"
        )
        self.git("add", ".")
        self.git("commit", "-qm", "install command fixture")
        self.write("Web/Flyover/src/main.ts", "app")
        self.write("Web/Flyover/tests/browser/site.spec.ts", "test")
        self.write(".circleci/Tests/test_worker.py", "print('tested worker')\n")
        self.write(".bumper/Tests/Rules.swift", "rules")
        report = self.preview("--base", "HEAD")
        self.assertEqual(
            [
                "CircleCI helper tests",
                "architecture",
                "architecture rules",
                "flyover command",
                "site Web/Flyover",
            ],
            report["independent_checks"],
        )
        self.assertFalse(report["selected"] or report["host_tests"])
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual(1, result.stdout.count("built-shell"))
        self.assertEqual(1, result.stdout.count("tested worker"))
        commands = self.fixture.command_log()
        self.assertIn("swift run bumper test .", commands)
        self.assertNotIn("xcodebuild", commands)
        self.write(
            ".circleci/Tests/test_worker.py", "raise RuntimeError('broken worker')\n"
        )
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertNotEqual(0, result.returncode)
        self.assertIn("broken worker", result.stderr)

    def test_standalone_tooling_runs_the_previewed_suites_without_a_simulator(self):
        self.write("Tools/Reports/Sources/report.py", "report")
        self.write("CI_COST.md", "weekly report")
        report = self.preview()
        # The new, untracked module has no known reader in the base.
        extra = [
            "CircleCI helper tests",
            "npm:stuff-web-tooling:test:lint",
            "snapshot-shards:check",
        ]
        self.assertEqual(["Python tool tests", *extra], report["independent_checks"])
        self.assertFalse(report["selected"] or report["host_tests"])
        self.assertIsNone(report["fallback_reason"])
        self.write("Tools/Tests/report_test.rb", "test")
        self.write(
            "Tools/Tests/test_report.py",
            "import unittest\nclass Report(unittest.TestCase):\n    def test_report(self): print('discovered report tests')\n",
        )
        self.assertEqual(
            [
                "CircleCI helper tests",
                "Python tool tests",
                "Ruby tool tests",
                *extra[1:],
            ],
            self.preview()["independent_checks"],
        )
        self.assertEqual([], self.preview("--skip-host-tests")["independent_checks"])
        result = self.fixture.run("test", "--base", "base")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("discovered report tests", result.stdout)
        self.assertEqual(1, result.stdout.count("discovered helper tests"))
        self.assertIn("No iOS bundles selected", result.stdout)
        commands = self.fixture.command_log()
        self.assertIn("snapshot-shards check", commands)
        self.assertIn("npm run test:lint", commands)
        self.assertIn("mise exec -- ruby", commands)
        for unrelated in ("bumper", "xcodebuild", "xcrun", "prototype"):
            self.assertNotIn(unrelated, commands)
        result = self.fixture.run("test", "--base", "base", MISE_STATUS="47")
        self.assertEqual(47, result.returncode)
        self.write(
            "Tools/Tests/test_report.py", "raise RuntimeError('broken report')\n"
        )
        result = self.fixture.run("test", "--base", "base")
        self.assertNotEqual(0, result.returncode)
        self.assertIn("broken report", result.stderr)

    def test_mosaic_changes_run_only_the_previewed_web_checks(self):
        self.write("Web/SubwayMosaic/src/sign.ts", "sign")
        self.write("Web/SubwayMosaic/docs/screenshots/arrivals.jpg", "example")
        self.write("Web/SubwayMosaic/README.md", "guide")
        report = self.preview()
        self.assertEqual(["site Web/SubwayMosaic"], report["independent_checks"])
        self.assertEqual([], report["selected"])
        self.assertEqual([], report["host_tests"])
        self.assertEqual(
            ["Web/SubwayMosaic/README.md"], report["ignored_documentation"]
        )
        self.assertEqual([], self.preview("--skip-host-tests")["independent_checks"])
        result = self.fixture.run("test", "--base", "base")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("Checking and testing Web/SubwayMosaic", result.stdout)
        self.assertEqual(result.stdout.count("verified Pages"), 1)
        self.assertNotIn("FAILED", result.stderr)
        commands = self.fixture.command_log()
        self.assertIn("check --workspace Web/SubwayMosaic", commands)
        self.assertIn(
            "mise exec -- npm run test:unit --workspace Web/SubwayMosaic", commands
        )
        for unrelated in ("bumper", "xcodebuild", "xcrun", "ruby"):
            self.assertNotIn(unrelated, commands)
        result = self.fixture.run("test", "--base", "base", MISE_STATUS="47")
        self.assertEqual(47, result.returncode)

    def test_mr_review_host_only_executes_preview_without_simulator(self):
        self.write("mr-review", "launcher")
        self.write("Plans/example/figure.svg", "illustration")
        self.assertEqual(["MrReviewHostTests"], self.preview()["host_tests"])
        result = self.fixture.run("test", "--base", "base")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertIn("mise exec -- ruby Apple/Apps/MrReview/Tools/test.rb", commands)
        self.assertIn("swift run bumper config .", commands)
        self.assertIn("swift run bumper lint .", commands)
        for unrelated in (
            "bumper test",
            "generate_attribution_test",
            "upgrade_backup_test",
            "xcodebuild",
            "xcrun",
        ):
            self.assertNotIn(unrelated, commands)

    def test_mr_review_host_delegation_and_failure(self):
        self.write("Apple/Apps/MrReview/Portable/Package.swift", "package")
        options = ["--skip-host-tests", "--skip-architecture"]
        report = self.preview(*options)
        self.assertEqual("empty", report["mode"])
        self.assertEqual([], report["host_tests"])
        self.assertEqual([], report["independent_checks"])
        self.assertEqual({}, report["reasons"])
        result = self.fixture.run("test", "--base", "base", *options, MISE_STATUS="47")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("mise ", self.fixture.command_log())
        self.assertNotIn("xcodebuild", self.fixture.command_log())
        result = self.fixture.run("test", "--base", "base", MISE_STATUS="47")
        self.assertEqual(47, result.returncode, result.stdout + result.stderr)

    def test_mr_review_app_execution_preserves_both_consumers(self):
        from contextlib import redirect_stderr
        from io import StringIO
        from unittest.mock import patch
        from Tools.CI.Sources.ci_actions_ownership import assess

        app = self.root / "Apps/Project.swift"
        # Match the generated unit and snapshot schemes in XcodeCommandFixture.
        siblings = "".join(
            f'.target(name: "{name}", product: .unitTests, sources: .paths(["//Apple/Apps/MrReview/{name}/Tests/**"])),\n'
            for name in (
                "MrReviewCoreTests",
                "MrReviewUITests",
                "MrReviewUISnapshotTests",
            )
        )
        app.write_text(
            app.read_text()
            .replace("targets: [\n", "targets: [\n" + siblings)
            .replace('"App"', '"MrReview"')
            .replace('"AppTests"', '"MrReviewTests"')
            .replace("//App/", "//Apple/Apps/MrReview/App/")
        )
        self.git("add", "Apps/Project.swift")
        self.git("commit", "-qm", "app fixture")
        self.write("Apple/Apps/MrReview/App/Sources/App.swift", "new")
        report = self.preview("--base", "HEAD")
        self.assertEqual(["MrReviewTests"], report["selected"])
        self.assertEqual(["MrReviewHostTests"], report["host_tests"])
        self.assertEqual("review", report["explanation"]["baseline"])
        with patch("Tools.repository.repository_root", return_value=self.root):
            self.assertFalse(assess(report, True, 0).violation)
            assigned = report["explanation"]["effective"]
            row = next(item for item in assigned if item["suite"] == "MrReviewTests")
            row["suite"] = "UITests"
            with redirect_stderr(StringIO()) as errors:
                self.assertTrue(assess(report, True, 0).violation)
            self.assertIn(
                "Expected CircleCI iOS execution for UITests", errors.getvalue()
            )
        self.write(
            "Apple/Apps/MrReview/App/attribution-sources.json",
            '{"output":"Apple/Apps/MrReview/App/Resources/attribution.json"}',
        )
        report = self.preview("--base", "HEAD")
        self.assertEqual(["architecture", "attribution"], report["independent_checks"])
        self.assertEqual(["MrReviewTests"], report["selected"])
        result = self.fixture.run("test", "--base", "HEAD", "--no-generate")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertIn("-only-testing:MrReviewTests", commands)
        self.assertIn("-scheme MrReview-iOS-Tests", commands)
        self.assertIn("Apple/Apps/MrReview/Tools/test.rb", commands)
        self.assertIn("generate_attribution_test", commands)
        self.assertNotIn("upgrade_backup_test", commands)

    def test_mixed_execution_keeps_other_bundles_and_host_checks(self):
        self.write("Apple/Apps/MrReview/Tools/test.rb", "suite")
        self.write("Shared/UI/Tests/Other.swift", "test")
        report = self.preview()
        self.assertEqual(["UITests"], report["selected"])
        self.assertEqual(["MrReviewHostTests"], report["host_tests"])
        result = self.fixture.run("test", "--base", "base", "--no-generate")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertIn("Apple/Apps/MrReview/Tools/test.rb", commands)
        self.assertIn("upgrade_backup_test", commands)
        self.assertIn("bumper test", commands)
        self.assertIn("-only-testing:UITests", commands)
        self.assertNotIn("-only-testing:MrReviewHostTests", commands)

    def test_architecture_only_can_skip_rule_tests_without_reading_the_diff(self):
        result = self.fixture.run("test", "--architecture-only", "--skip-rule-tests")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertIn("bumper config", commands)
        self.assertIn("bumper lint", commands)
        self.assertNotIn("bumper test", commands)
        self.assertNotIn("dump-package", commands)

    def explicit_bundles(self, command, project, *, cwd, changed=""):
        result = subprocess.run(
            [
                sys.executable,
                "-m",
                "Tools.Testing.Sources.test_runner",
                command,
                "--project",
                project,
            ],
            cwd=cwd,
            env=self.fixture.environment(
                {"PYTHONPATH": str(repository_root(__file__))}
            ),
            input=changed,
            capture_output=True,
            text=True,
        )
        self.assertEqual(0, result.returncode, result.stderr)
        return result.stdout.splitlines()

    def test_explicit_project_selects_the_owning_checkout_from_another_directory(self):
        for manifest in ("Apps/Project.swift", "Tests/Project.swift"):
            for command, expected in (
                ("affected-bundles", ["AppTests", "CoreTests"]),
                ("snapshot-bundles", ["ToolsSnapshotTests", "UISnapshotTests"]),
            ):
                with self.subTest(manifest=manifest, command=command):
                    bundles = self.explicit_bundles(
                        command,
                        self.root / manifest,
                        cwd=self.temporary.name,
                        changed="App/Sources/Feature.swift\nShared/Core/Tests/Other.swift\n",
                    )
                    self.assertEqual(expected, bundles)

    def test_standalone_project_uses_its_own_targets_and_callers_package(self):
        project = Path(self.temporary.name) / "Fixture.swift"
        project.write_text(
            (self.root / "Tests/Project.swift")
            .read_text()
            .replace("UISnapshotTests", "FixtureSnapshotTests")
        )
        bundles = self.explicit_bundles(
            "affected-bundles",
            project,
            cwd=self.root,
            changed="Shared/UI/Sources/View.swift\n",
        )
        self.assertEqual(["FixtureSnapshotTests", "UITests"], bundles)
        self.assertEqual(
            ["FixtureSnapshotTests", "ToolsSnapshotTests"],
            self.explicit_bundles("snapshot-bundles", project, cwd=self.root),
        )

    def test_duplicate_target_in_another_project_stops_selection(self):
        app = self.root / "Apps/Project.swift"
        app.write_text(app.read_text().replace('"AppTests"', '"CoreTests"'))
        result = self.fixture.run("test", "--dry-run", "--base", "base")
        self.assertNotEqual(0, result.returncode)
        self.assertIn("duplicate target CoreTests across projects", result.stderr)

    def test_rename_deletion_newline_and_untracked_paths(self):
        old = "Shared/UI/Tests/Support/TestStore.swift"
        new = "Shared/Core/Tests/name with spaces ü\nTest.swift"
        (self.root / new).parent.mkdir(parents=True, exist_ok=True)
        self.git("mv", old, new)
        self.write("Shared/UI/Tests/New.swift", "new")
        report = self.preview()
        self.assertEqual(
            ["CoreTests", "UISnapshotTests", "UITests"], report["selected"]
        )
        self.assertIn(old, report["changed_paths"])
        self.assertIn(new, report["changed_paths"])
        self.assertIn("Shared/UI/Tests/New.swift", report["changed_paths"])

    def test_head_replay_excludes_dirty_and_untracked_files(self):
        self.write("Shared/Core/Tests/Test.swift", "new")
        self.git("add", "Shared/Core")
        self.git("commit", "-qm", "feature")
        self.write("unknown.swift", "dirty")
        report = self.preview("--head", "HEAD")
        self.assertEqual(["CoreTests"], report["selected"])
        self.assertFalse(report["comparison"]["includes_local_changes"])
        self.assertNotIn("unknown.swift", report["changed_paths"])

    def test_missing_history_falls_back_to_all_bundles_and_models(self):
        write_model(self.root, "Replay")
        self.git("add", "Specifications")
        self.git("commit", "-qm", "Add existing model")
        write_model(self.root, "Capture")
        report = self.preview("--base", "missing-branch")
        self.assertEqual(["Capture", "Replay"], report["tla_specs"])
        self.assertEqual("full", report["mode"])
        self.assertEqual([], report["skipped"])
        self.assertIn("Git comparison unavailable", report["fallback_reason"])
        result = self.fixture.run(
            "test",
            "--base",
            "missing-branch",
            "--no-generate",
            "--skip-architecture",
            "--skip-host-tests",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("tla-check [--] [Capture] [Replay]", self.fixture.command_log())
        self.assertIn("-scheme Stuff-iOS-FullTests", self.fixture.command_log())
        self.assertIn("-scheme StuffSnapshotTests", self.fixture.command_log())
        self.assertNotIn("-only-testing:", self.fixture.command_log())

    def test_complete_merge_base_includes_earlier_feature_commits(self):
        self.write("Shared/Core/Tests/First.swift", "first")
        self.git("add", "Shared/Core")
        self.git("commit", "-qm", "first feature commit")
        self.write("Shared/UI/Tests/Last.swift", "last")
        self.git("add", "Shared/UI")
        self.git("commit", "-qm", "last feature commit")
        head = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", "base")
        self.write("Host/Sources/Main.swift", "main advance")
        self.git("add", "Host")
        self.git("commit", "-qm", "base advance")
        report = self.preview("--head", head)
        self.assertEqual(["CoreTests", "UITests"], report["selected"])
        self.assertNotIn("Host/Sources/Main.swift", report["changed_paths"])

    def test_bad_flags_and_manifest_failure_do_not_launch_builds(self):
        for arguments in (
            ("--head", "HEAD"),
            ("--json",),
            ("--dry-run", "--all"),
            ("--dry-run", "--no-build"),
        ):
            result = self.fixture.run("test", *arguments)
            self.assertNotEqual(0, result.returncode)
            self.assertIn("error:", result.stderr)
            self.assertEqual("", self.fixture.command_log())
        result = self.fixture.run(
            "test", "--dry-run", "--base", "base", PACKAGE_STATUS="3"
        )
        self.assertNotEqual(0, result.returncode)
        self.assertIn("./test --everything", result.stderr)
        self.assertIn("swift package dump-package", self.fixture.command_log())
        self.assertNotIn("xcodebuild", self.fixture.command_log())

    def test_git_failure_is_not_an_empty_selection(self):
        (self.fixture.bin / "git").unlink()
        self.fixture._write_executable(self.fixture.bin / "git", "#!/bin/sh\nexit 2\n")
        missing = self.fixture.run("test", "--dry-run", "--json")
        self.assertNotEqual(0, missing.returncode)
        self.assertIn("No models found", missing.stderr)
        self.assertEqual("", missing.stdout)

        write_model(self.root, "Replay")
        report = self.preview()
        self.assertEqual("full", report["mode"])
        self.assertEqual(["Replay"], report["tla_specs"])

    def test_full_fallback_without_the_product_keeps_existing_suites(self):
        (self.root / "Apple/Apps/MrReview/Tools/test.rb").unlink()
        result = self.fixture.run("test", "MrReviewHostTests")
        self.assertEqual(1, result.returncode)
        self.assertIn("does not include MrReviewHostTests", result.stderr)
        self.assertEqual("", self.fixture.command_log())
        self.assertEqual("full", self.preview()["mode"])
        self.assertNotIn("MrReviewHostTests", self.preview()["host_tests"])
        result = self.fixture.run("test", "--base", "base", "--no-generate")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertNotIn("Apple/Apps/MrReview/Tools/test.rb", commands)
        self.assertIn("-scheme Stuff-iOS-FullTests", commands)
        self.assertIn("-scheme StuffSnapshotTests", commands)
        self.assertIn("upgrade_backup_test", commands)

    def test_full_fallback_executes_mr_review_host_once(self):
        self.write("unknown.swift", "unknown")
        self.write("mr-review", "launcher")
        self.assertEqual("full", self.preview()["mode"])
        result = self.fixture.run("test", "--base", "base", "--no-generate")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertEqual(1, commands.count("Apple/Apps/MrReview/Tools/test.rb"))
        self.assertIn("-scheme Stuff-iOS-FullTests", commands)
        self.assertIn("-scheme StuffSnapshotTests", commands)
        self.assertIn("upgrade_backup_test", commands)


if __name__ == "__main__":
    unittest.main()
