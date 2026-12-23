"""Run the proposed site selection against the real catalog and isolated edits."""

import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.CI.Requirements.Sources.ci_affected import AffectedModules
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_observation import FLYOVER, PUBLICATION
from Tools.InstallerKit.Registry.Sources.installer_inputs import (
    SNAPSHOT_BUILDER,
    fixture_digest,
)
from Tools.Tests.Support.native_manifests import APP, manifests
from Tools.CI.Sources.tool_consumers import tool_comparison
from Tools.CI.Sources.web_selection import (
    playwright_projects,
    web_comparison,
    web_lines,
    workspaces,
)
from Tools.repository import repository_root


FLYOVER_SITE = "stuff-flyover-site"
MOSAIC_SITE = "stuff-subway-mosaic"
INSTALLER_SITE = "stuff-installer-site"
FLYOVER_CSS = "Web/Flyover/src/styles/base.css"
FLYOVER_ARTIFACT = "Tools/Tests/Support/flyover_test_support.py"
CATALOG = "Tools/InstallerKit/Website/Fixtures/installer_update_fixtures.py"
RENDERINGS = "Web/SubwayMosaic/tests/browser/renderings.spec.ts"
INSTALLER_PAGE = "Web/InstallerKit/src/pages/apps/index.astro"
NATIVE = "Apple/Apps/Where/WhereCore/Sources/About/BuildInfo.swift"
REPORT = "Tools/Reports/Sources/ci_cost_selection.py"
GUIDANCE = ("AGENTS.md", ".agents/references/agent-maintenance.md", "Tools/AGENTS.md")


class SiteSelectionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.root = repository_root(__file__)
        cls.inputs = [
            *GUIDANCE,
            FLYOVER_CSS,
            RENDERINGS,
            INSTALLER_PAGE,
            NATIVE,
            REPORT,
            "Tools/Flyover/Sources/flyover_site.py",
            FLYOVER_ARTIFACT,
            CATALOG,
            "Tools/Web/Sources/astro_site.py",
            "Tools/Web/Astro/Sources/astro_site.py",
            "package-lock.json",
            "Web/Flyover/package.json",
            "Future/unknown",
            "README.md",
            "Specifications/Where/Sync/Sync.tla",
        ]
        cls.tools = tool_comparison(cls.root, cls.inputs)

    def select(self, *paths, kind="independent", **flags):
        trace = {path: {"kind": kind} for path in paths}
        return web_comparison(self.root, trace, self.tools, **flags)

    def test_flyover_readers_remain_visible_without_the_declaration(self):
        from Tools.CI.Sources.ci_declarations import load_declarations

        path = "Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json"
        expected = {"group:Flyover", "site:" + FLYOVER_SITE}
        self.assertEqual(
            load_declarations(self.root, ":worktree").suites(path), expected
        )
        discovered = tool_comparison(self.root, [path])
        self.assertIn("Flyover", discovered["required"])
        self.assertIn("workspace:Web/Flyover", discovered["chains"][path])

    def test_linux_traces_generated_fixtures_to_the_installer_site(self):
        from Tools.CI.Sources.ci_routing import _trace

        path = "Tools/Tests/Fixtures/installer_update_site_snapshots.py"
        trace = _trace({path: (b"100644", b"100644")}, set())
        tools = tool_comparison(self.root, [path])
        self.assertEqual(
            [INSTALLER_SITE], web_comparison(self.root, trace, tools)["sites"]
        )

    def test_shared_flyover_artifact_reaches_both_groups_and_the_shell_capture(self):
        consumers = self.tools["chains"][FLYOVER_ARTIFACT]
        self.assertIn("group:Flyover", consumers)
        self.assertIn("group:Pages", consumers)
        self.assertEqual(
            consumers["workspace:Web/Flyover"],
            [
                FLYOVER_ARTIFACT,
                "Tools/Tests/Support/flyover_capture.py",
                "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh",
            ],
        )
        self.assertEqual(self.select(FLYOVER_ARTIFACT)["integrations"], list(FLYOVER))

    def test_real_projection_keeps_the_worker_and_only_proven_groups(self):
        from Tools.CI.Sources.ci_suites import assignments, project_consumers

        trace = {
            REPORT: {
                "kind": "independent",
                "route": "tools",
                "chains": {},
                "checks": ["tool groups"],
            }
        }
        report = dict(
            mode="empty",
            tla_specs=[],
            unit_bundles=[],
            snapshot_bundles=[],
            selected=[],
            host_tests=[],
        )
        result = assignments(
            self.root,
            report,
            trace,
            set(),
            audit=False,
            graph=None,
            review_available=False,
        )
        result["tools"] = tool_comparison(self.root, [REPORT])
        project_consumers(self.root, result, trace, revision=None, full=False)
        self.assertFalse(result["errors"])
        self.assertEqual(result["web"]["sites"], [])
        proposed = {row["suite"]: row for row in result["effective"]}
        self.assertTrue(set(PUBLICATION).isdisjoint(proposed))
        from Tools.CI.Sources.ci_paths import tool_checks

        self.assertTrue(tool_checks("all").keys().isdisjoint(proposed))
        self.assertNotIn("ruby:Tools/Tests", proposed)
        self.assertNotIn("python:Tools/Tests", proposed)
        self.assertEqual(
            ["python:group:Reports"], [key for key in proposed if ":group:" in key]
        )
        row = proposed["python:group:Reports"]
        self.assertEqual("Tool Tests", row["job"])
        self.assertIn("--group Reports", row["command"])
        self.assertEqual(["Reports"], result["tools"]["assigned"])
        result["effective"] = []
        errors = project_consumers(self.root, result, trace, revision=None, full=False)
        self.assertIn("Missing tool group: Reports", errors)
        self.assertEqual([], result["tools"]["assigned"])
        self.assertEqual(["Reports"], result["tools"]["unassigned"])

    def test_unrelated_changes_omit_web_work(self):
        for path, kind in (
            (NATIVE, "owned"),
            (REPORT, "independent"),
            ("README.md", "documentation"),
            ("Specifications/Where/Sync/Sync.tla", "model"),
        ):
            with self.subTest(path=path):
                result = self.select(path, kind=kind, publication=True)
                self.assertIsNone(result["worker"])
                self.assertEqual(result["sites"], [])
                self.assertEqual(result["assigned"], [])
                self.assertEqual(result["elsewhere"], [])
                self.assertEqual(result["inventory"], result["omitted"])
                self.assertTrue(set(PUBLICATION).isdisjoint(result["omitted"]))
                self.assertIn("no web worker", "\n".join(web_lines(result)))

    def test_guidance_validation_stops_before_developer_setup(self):
        from Tools.CI.Sources.ci_routing import _trace

        # Both the validator and the installer handle agent files. Only setup
        # is reachable from project generation during real Flyover captures.
        self.assertIn("command:check-agents", self.tools["chains"]["AGENTS.md"])
        for path in GUIDANCE:
            with self.subTest(path=path):
                self.assertNotIn("command:ide", self.tools["chains"][path])
                self.assertIsNone(self.select(path, kind="documentation")["worker"])
        changes = dict.fromkeys((*GUIDANCE, RENDERINGS), (b"100644", b"100644"))
        mixed = web_comparison(self.root, _trace(changes, set()), self.tools)
        self.assertEqual(mixed["sites"], [MOSAIC_SITE])

    def test_guidance_does_not_expand_the_tool_assignment_in_a_mixed_change(self):
        from Tools.CI.Sources.ci_changes import path_inputs, with_readers
        from Tools.CI.Sources.ci_routing import group_names

        self.assertEqual(group_names(tool_comparison(self.root, GUIDANCE)), ":empty")
        for path, expected in ((REPORT, "tools"), (RENDERINGS, "sites")):
            with self.subTest(path=path):
                changed = [path, *GUIDANCE, "New/AGENTS.md"]
                tools = tool_comparison(self.root, changed)
                decision = with_readers(
                    path_inputs(changed, scopes=tools["scopes"]), tools
                )
                self.assertEqual(decision.selection, expected)
                if decision.run_tools:
                    self.assertEqual(group_names(tools), "Reports")

    def test_real_browser_projects_on_one_worker_with_no_duplicate_children(self):
        projects = playwright_projects(self.root)
        self.assertEqual(len(projects[FLYOVER_SITE]), 6)
        self.assertEqual(set(projects[MOSAIC_SITE]), {"desktop", "renderings", "phone"})
        for paths, sites in (
            ([FLYOVER_CSS], [FLYOVER_SITE]),
            ([RENDERINGS], [MOSAIC_SITE]),
            ([FLYOVER_CSS, RENDERINGS], [FLYOVER_SITE, MOSAIC_SITE]),
        ):
            with self.subTest(paths=paths):
                result = self.select(*paths)
                self.assertEqual(result["sites"], sites)
                self.assertEqual(result["worker"]["browser_workspaces"], sites)
                suites = [row["suite"] for row in result["proposed"]]
                self.assertEqual(sorted(suites), sorted(set(result["assigned"])))
                for site in sites:
                    for project in projects[site]:
                        self.assertIn(f"npm:{site}:test:browser:{project}", suites)
                    for script in ("check", "test:unit"):
                        self.assertIn(f"npm:{site}:{script}", suites)
                self.assertEqual(FLYOVER_SITE in sites, set(FLYOVER) <= set(suites))
                self.assertEqual(MOSAIC_SITE in sites, set(PUBLICATION) <= set(suites))

        result = self.select(FLYOVER_CSS, RENDERINGS, publication=True, lint=True)
        self.assertTrue(set(FLYOVER) <= set(result["assigned"]))
        covered = {*PUBLICATION, "mosaic:eslint", "mosaic:stylelint"}
        self.assertEqual(set(result["elsewhere"]), covered)
        self.assertTrue(covered.isdisjoint(result["assigned"]))
        self.assertEqual(
            sorted(result["assigned"] + result["omitted"]), result["inventory"]
        )

    def test_viewer_unit_edits_keep_current_export_but_compare_without_it(self):
        examples = [
            ("Web/Flyover/tests/load-atlas.test.ts", []),
            (FLYOVER_CSS, list(FLYOVER)),
            ("Apple/Shared/Flyover/Tools/Tests/flyover_test.sh", list(FLYOVER)),
            ("Tools/Flyover/Sources/flyover_export.py", list(FLYOVER)),
        ]
        tools = tool_comparison(self.root, [path for path, _ in examples])
        for path, shared in examples:
            with self.subTest(path=path):
                result = web_comparison(
                    self.root, {path: {"kind": "independent"}}, tools
                )
                self.assertEqual(result["integrations"], list(FLYOVER))
                self.assertEqual(result["affected_integrations"], shared)
                self.assertIn(f"npm:{FLYOVER_SITE}:test:unit", result["assigned"])

    def test_cross_root_inputs_include_each_consuming_site(self):
        self.assertIn("group:InstallerKit", self.tools["chains"][CATALOG])
        self.assertIn("group:Pages", self.tools["chains"][CATALOG])
        for path, site in (
            ("Tools/Flyover/Sources/flyover_site.py", FLYOVER_SITE),
            (CATALOG, INSTALLER_SITE),
            (INSTALLER_PAGE, INSTALLER_SITE),
        ):
            result = self.select(path, kind="owned")
            self.assertEqual(result["sites"], [site])
            self.assertIn(path, result["chains"])
            if site == INSTALLER_SITE:
                self.assertEqual(result["worker"]["browser_workspaces"], [])

    def test_both_astro_launchers_keep_all_registered_sites(self):
        for path in (
            "Tools/Web/Sources/astro_site.py",
            "Tools/Web/Astro/Sources/astro_site.py",
        ):
            with self.subTest(path=path):
                self.assertEqual(
                    self.select(path, kind="owned")["sites"],
                    sorted(workspaces(self.root)),
                )

    def test_shared_inputs_unknowns_and_missing_graph_widen(self):
        all_sites = sorted(workspaces(self.root))
        for path in (
            "Tools/Web/Sources/astro_site.py",
            "Tools/Web/Astro/Sources/astro_site.py",
            "package-lock.json",
            "Web/Flyover/package.json",
            "Future/unknown",
        ):
            self.assertEqual(self.select(path, kind="gap")["sites"], all_sites)
        for tools in (
            {},
            {"chains": {}, "uncertainty": []},
            dict(self.tools, uncertainty=["dynamic"]),
        ):
            result = web_comparison(self.root, {NATIVE: {"kind": "owned"}}, tools)
            self.assertEqual(result["sites"], all_sites)
            self.assertTrue(result["fallback"])
        result = self.select(REPORT, full=True)
        self.assertEqual(result["sites"], all_sites)
        self.assertEqual(result["assigned"], result["inventory"])
        self.assertFalse(result["fallback"])


class WorkspaceDiscoveryTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve()
        self.git("init", "-q")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.com")
        self.git("config", "commit.gpgsign", "false")
        self.write(
            "package.json", '{"workspaces":["Web/First","Web/Other","Web/Third"]}'
        )
        for name in ("First", "Other", "Third"):
            self.write(
                f"Web/{name}/package.json",
                json.dumps(
                    {
                        "name": name.lower(),
                        "scripts": {"check": "check", "test:unit": "node --test"},
                    }
                ),
            )

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-c", "core.hooksPath=/dev/null", *args], cwd=self.root, text=True
        ).strip()

    def write(self, path, text):
        file = self.root / path
        file.parent.mkdir(exist_ok=True, parents=True)
        file.write_text(text)

    def commit(self):
        self.git("add", "--all")
        self.git("commit", "-qm", "Fixture")
        return self.git("rev-parse", "HEAD")

    def test_declared_consumers_prevent_markdown_reuse_without_a_scanner_edge(self):
        from Tools.CI.Sources.ci_changes import classify_diff, _docs_only
        from Tools.CI.Sources.ci_routing import web_plan, tool_groups
        from Tools.CI.Sources.ci_declarations import (
            load_declarations,
            InvalidDeclaration,
        )

        path = "Examples/guide.md"
        policy = "Examples/.ciconfig"
        self.write(path, "first")
        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        for group in ("Reader", "Other"):
            self.write(f"Tools/{group}/Tests/test_example.py", "import unittest")
        self.write(policy, '{"version":2,"alsoSuites":["group:Reader","site:third"]}')
        base = self.commit()
        self.write(path, "second")
        head = self.commit()
        selection = classify_diff(self.root, base, head, pull_request=True)
        self.assertEqual(selection.selection, "tools", selection.reason)
        self.assertEqual(selection.tool_groups, "Reader")
        self.assertFalse(_docs_only(self.root, base, head))
        self.assertEqual(tool_groups(self.root, base, head, head), "Reader")
        web = web_plan(
            self.root, base=base, revision=head, checkout=head, selection="tools"
        )
        self.assertEqual(web["sites"], ["third"])
        self.assertEqual(web["chains"][path]["third"], [path, policy])

        (self.root / policy).unlink()
        self.assertFalse(load_declarations(self.root, ":worktree").suites(path))
        self.assertEqual(
            load_declarations(self.root, ":index", ":worktree").suites(path),
            {"site:third", "group:Reader"},
        )
        for target in ("site:absent", "group:absent", "job:test-tools"):
            self.write(policy, json.dumps({"version": 2, "alsoSuites": [target]}))
            with self.assertRaises(InvalidDeclaration):
                load_declarations(self.root, ":worktree")
            bad = self.commit()
            self.assertTrue(
                classify_diff(self.root, head, bad, pull_request=True).violation
            )

    def test_additions_from_either_side_of_a_divergent_change_survive(self):
        from Tools.CI.Sources.ci_declarations import load_declarations
        from Tools.CI.Sources.tool_consumers import assignment_errors

        path = "Examples/guide.md"
        self.write(path, "first")
        self.write("Tools/Reader/Tests/test_example.py", "import unittest")
        start = self.commit()
        self.write(path, "second")
        head = self.commit()
        self.git("checkout", "-q", "--detach", start)
        self.write(
            "Examples/.ciconfig",
            '{"version":2,"alsoSuites":["group:Reader","site:third"]}',
        )
        base = self.commit()
        merged = self.git("merge-tree", "--write-tree", base, head)
        for tree in (base, merged, ":index"):
            with self.subTest(tree=tree):
                revisions = (start, tree, head)
                rules = load_declarations(self.root, *revisions)
                tools = tool_comparison(self.root, [path], *revisions, additions=rules)
                self.assertEqual(tools["required"], ["Reader"])
                self.assertTrue(assignment_errors(tools, []))
                self.assertIn("site:third", tools["chains"][path])
        self.assertFalse(load_declarations(self.root, start, head).suites(path))

    def test_fourth_site_needs_publication_even_without_the_editor(self):
        from Tools.CI.Sources.ci_routing import web_plan

        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        self.write("Tools/Pages/Tests/test_guide.py", "import unittest")
        self.write("Tools/InstallerKit/Tests/test_catalog.py", "import unittest")
        self.write(
            "Web/Third/package.json",
            json.dumps(
                {
                    "name": "third",
                    "pages": "guide/",
                    "scripts": {
                        "check": "check",
                        "test:unit": "node --test tests/*.test.ts",
                        "build": "node build.mjs",
                    },
                }
            ),
        )
        self.write("Web/Third/tests/guide.test.ts", "// unit")
        self.write("Web/Third/build.mjs", "// assemble site")
        base = self.commit()
        self.write("Web/Third/src/guide.ts", "export const title = 'Welcome'")

        def compare(route):
            head = self.commit()
            return web_plan(
                self.root, base=base, revision=head, checkout=head, selection=route
            )

        site = compare("sites")
        self.assertEqual(site["sites"], ["third"])
        self.assertEqual(site["integrations"], list(PUBLICATION))
        self.assertEqual(site["affected_integrations"], list(PUBLICATION))
        # A brand new source has unproven modes, so tool discovery widens.
        # Use an existing, isolated unit edit to exercise the narrow route.
        base = self.git("rev-parse", "HEAD")
        self.write("Web/Third/tests/guide.test.ts", "// updated")
        self.write("Tools/InstallerKit/Tests/test_catalog.py", "# catalog")
        self.assertEqual(compare("tools")["integrations"], list(PUBLICATION))
        self.write("Tools/Pages/Tests/test_guide.py", "# guide")
        combined = compare("tools")
        self.assertFalse(combined["integrations"])
        self.assertEqual(combined["elsewhere"], list(PUBLICATION))

    def test_fourth_site_is_discovered_from_the_pinned_merge(self):
        from Tools.CI.Sources.ci_routing import web_plan

        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        self.write("Tools/Tests/test_shared.py", "import unittest")
        before = self.commit()
        package = json.loads((self.root / "package.json").read_text())
        package["workspaces"].append("Web/Fourth")
        self.write("package.json", json.dumps(package))
        self.write("package-lock.json", "{}")
        self.write(
            "Web/Fourth/package.json",
            json.dumps(
                {
                    "name": "@example/fourth",
                    "scripts": {
                        "check": "check",
                        "test:unit": "node --test",
                        "test:browser": "playwright test",
                    },
                    "browserProjects": [{"name": "phone", "browserName": "webkit"}],
                }
            ),
        )
        self.write(
            "Web/Fourth/playwright.config.ts", "// Project settings belong to the site"
        )
        path = "Web/Fourth/tests/check.test.ts"
        self.write(path, "// original")
        base = self.commit()
        registered = web_plan(
            self.root, base=before, revision=base, checkout=base, selection="native"
        )
        self.assertEqual(
            registered["sites"], ["@example/fourth", "first", "other", "third"]
        )

        self.write(path, "// revised")
        head = self.commit()
        merge = self.git(
            "commit-tree", "HEAD^{tree}", "-p", base, "-p", head, "-m", "merge"
        )
        self.git("sparse-checkout", "set", "Tools")
        selected = web_plan(
            self.root, base=base, revision=head, checkout=merge, selection="tools"
        )
        self.assertEqual(selected["sites"], ["@example/fourth"])
        self.assertEqual(
            selected["assigned"],
            [
                "npm:@example/fourth:check",
                "npm:@example/fourth:test:browser:phone",
                "npm:@example/fourth:test:unit",
            ],
        )

    def test_workspace_markdown_fixture_keeps_site_checks(self):
        from Tools.CI.Sources.ci_changes import classify_diff
        from Tools.CI.Sources.ci_routing import _trace

        path = "Web/First/tests/expected.md"
        self.write(
            "Web/First/tests/page.test.ts",
            "readFileSync(new URL('./expected.md', import.meta.url), 'utf8')",
        )
        self.write(path, "before")
        base = self.commit()
        self.write(path, "after")
        head = self.commit()
        decision = classify_diff(self.root, base, head, pull_request=True)
        self.assertTrue(decision.run_tools)
        trace = _trace({path: (b"100644", b"100644")}, set())
        result = web_comparison(
            self.root, trace, tool_comparison(self.root, [path], base, head)
        )
        self.assertEqual(["first"], result["sites"])
        self.write("Web/First/README.md", "guide")
        self.assertTrue(
            classify_diff(
                self.root, head, self.commit(), pull_request=True
            ).skip_validation
        )

    def test_same_site_markdown_import_survives_the_documentation_shortcut(self):
        from Tools.CI.Sources.ci_changes import _docs_only
        from Tools.CI.Sources.ci_routing import _trace

        path = "Web/First/AGENTS.md"
        reader = "Web/First/src/guide.ts"
        self.write(reader, "import guide from '../AGENTS.md?raw'")
        self.write(path, "before")
        base = self.commit()
        self.write(path, "after")
        head = self.commit()
        tools = tool_comparison(self.root, [path], base, head)
        trace = _trace({path: (b"100644", b"100644")}, set(), tools["scopes"])
        plan = web_comparison(self.root, trace, tools)
        self.assertEqual(plan["sites"], ["first"])
        self.assertEqual(plan["chains"][path]["first"], [path, reader])
        self.assertFalse(_docs_only(self.root, base, head))

    def write_renderer(self):
        self.write(SNAPSHOT_BUILDER, "")
        self.write("Apps/Project.swift", APP)
        project = manifests()[1].replace(
            'name: "ToolsSnapshotTests",',
            'name: "ToolsSnapshotTests", scripts: [.post(script: "render", '
            f'inputPaths: ["//{SNAPSHOT_BUILDER}"])],',
        )
        self.write("Tests/Project.swift", project)

    def test_installer_guidance_needs_no_renderer_until_consumed(self):
        from Tools.CI.Sources.ci_changes import _docs_only, classify_diff
        from Tools.CI.Sources.ci_routing import web_plan

        self.write("package.json", '{"workspaces":["Web/InstallerKit"]}')
        self.write(
            "Web/InstallerKit/package.json",
            '{"name":"installer","scripts":{"check":"check","test:unit":"node --test"}}',
        )
        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        self.write_renderer()
        path = "Web/InstallerKit/AGENTS.md"
        self.write(path, "before")
        for reader in (
            "",
            "import '../AGENTS.md?raw'",
            "import '/AGENTS.md?raw'",
            "readFileSync('AGENTS.md')",
            "readFileSync(`${process.cwd()}/AGENTS.md`)",
            "import.meta.glob('/*.md')",
        ):
            with self.subTest(reader=reader):
                self.write("Web/InstallerKit/src/guide.ts", reader)
                base = self.commit()
                self.write(path, f"guide for {reader}")
                head = self.commit()
                decision = classify_diff(self.root, base, head, pull_request=True)
                self.assertEqual(_docs_only(self.root, base, head), not reader)
                self.assertEqual(
                    decision.selection, "native" if reader else "documentation"
                )
                plan = web_plan(
                    self.root,
                    base=base,
                    revision=head,
                    checkout=head,
                    selection=decision.selection,
                )
                self.assertEqual(plan["sites"], ["installer"] if reader else [])
                self.assertEqual(bool(plan["fallback"]), "glob" in reader)
                index = AffectedModules(Inventory(self.root), {"head": head}, "head")
                result = index.select([path])
                fixture = index.execution_inputs()["fixture"]
                if "glob" in reader or "cwd" in reader:
                    self.assertTrue(result.widen["web"] and result.widen["native"])
                    self.assertNotIn("sha256", fixture)
                else:
                    self.assertFalse(
                        result.json()["widen"] or result.violations, result.json()
                    )
                    self.assertEqual(
                        result.suites(path),
                        {"site:installer", "ToolsSnapshotTests"} if reader else set(),
                    )
                    self.assertEqual(path in fixture["paths"], bool(reader))
                    self.assertIn("sha256", fixture)

    def test_shared_style_retains_native_snapshots_and_both_sites(self):
        from Tools.CI.Sources.ci_changes import classify_diff
        from Tools.CI.Sources.ci_routing import web_plan

        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        self.write(
            "package.json",
            '{"workspaces":["Web/InstallerKit","Web/First","Web/SubwayMosaic","Web/Other"]}',
        )
        for site in ("InstallerKit", "SubwayMosaic"):
            self.write(
                f"Web/{site}/package.json",
                json.dumps(
                    {
                        "name": site.lower(),
                        "scripts": {"check": "check", "test:unit": "node --test"},
                    }
                ),
            )

        self.write_renderer()
        for site, suffix in (("First", "astro"), ("SubwayMosaic", "css")):
            style = f"Web/{site}/src/theme.css"
            reader = f"Web/InstallerKit/src/site.{suffix}"
            self.write(style, "body { color: red }")
            self.write(reader, "")
            common = self.commit()
            rule = f"@import url(../../{site}/src/theme.css);"
            self.write(reader, f"<style>{rule}</style>" if suffix == "astro" else rule)
            main = self.commit()
            self.git("checkout", "--detach", "-q", common)
            self.write(style, "body { color: blue }")
            head = self.commit()
            merged = self.git("merge-tree", "--write-tree", main, head)
            for base, checkout, imported in (
                (common, head, False),
                (main, merged, True),
            ):
                with self.subTest(site=site, imported=imported):
                    decision = classify_diff(
                        self.root, base, head, checkout=checkout, pull_request=True
                    )
                    self.assertEqual(decision.run_native, imported)
                    plan = web_plan(
                        self.root,
                        base=base,
                        revision=head,
                        checkout=checkout,
                        selection=decision.selection,
                    )
                    self.assertEqual(
                        plan["sites"],
                        sorted([site.lower(), "installerkit"])
                        if imported
                        else [site.lower()],
                    )
                    self.assertFalse(plan["fallback"])

                    roles = {"target": base, "merge": checkout, "head": head}
                    inventory = Inventory(self.root)
                    index = AffectedModules(inventory, roles, "head")
                    result = index.select([style])
                    self.assertFalse(
                        result.violations or result.json()["widen"], result.json()
                    )
                    reasons = result.reasons[style]
                    self.assertIn("site:" + site.lower(), reasons)
                    self.assertEqual("site:installerkit" in reasons, imported)
                    self.assertEqual("ToolsSnapshotTests" in reasons, imported)
                    fixture = index.execution_inputs()["fixture"]
                    self.assertEqual(style in fixture["paths"], imported)
                    self.assertEqual(
                        fixture["sha256"],
                        fixture_digest(fixture["paths"], inventory.tree(head).read),
                    )
                    if imported:
                        self.assertNotEqual(
                            fixture["sha256"],
                            fixture_digest(fixture["paths"], inventory.tree(main).read),
                        )
                        (link,) = (
                            part
                            for part in reasons["ToolsSnapshotTests"]
                            if part["rule"] == "workspace import"
                        )
                        self.assertEqual(link["source"], reader)
                        self.assertEqual(set(link["roles"]), {"target", "merge"})

    def test_moved_or_missing_renderer_is_not_a_valid_cache_or_skip(self):
        self.write_renderer()
        self.write("package.json", '{"workspaces":["Web/InstallerKit"]}')
        self.write(
            "Web/InstallerKit/package.json",
            '{"name":"installer","scripts":{"check":"check","test:unit":"node --test"}}',
        )
        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        style = "Web/InstallerKit/src/theme.css"
        self.write(style, "body { color: red }")
        (self.root / SNAPSHOT_BUILDER).unlink()
        missing = self.commit()
        replacement = "Tools/Tests/Fixtures/replacement.py"
        project = (self.root / "Tests/Project.swift").read_text()
        self.write(replacement, "")
        self.write(
            "Tests/Project.swift", project.replace(SNAPSHOT_BUILDER, replacement)
        )
        renamed = self.commit()
        self.write_renderer()
        self.write(SNAPSHOT_BUILDER, "__import__(runtime)")
        dynamic = self.commit()
        for head in (missing, renamed, dynamic):
            with self.subTest(head=head):
                index = AffectedModules(Inventory(self.root), {"head": head}, "head")
                result = index.select([style])
                self.assertIn("site:installer", result.suites(style))
                if head == dynamic:
                    self.assertIn(SNAPSHOT_BUILDER, " ".join(result.widen["tools"]))
                    self.assertTrue(result.widen["full"])
                else:
                    self.assertIn(SNAPSHOT_BUILDER, " ".join(result.widen["native"]))
                if head == missing:
                    self.assertIn("ToolsSnapshotTests", result.suites(style))
                self.assertNotIn("sha256", index.execution_inputs()["fixture"])

        self.write(SNAPSHOT_BUILDER, "")
        self.write(
            "Tests/Project.swift",
            project.replace("ToolsSnapshotTests", "OtherSnapshotTests"),
        )
        renamed_bundle = AffectedModules(
            Inventory(self.root), {"head": self.commit()}, "head"
        )
        self.assertIn(
            "OtherSnapshotTests", renamed_bundle.select([style]).suites(style)
        )
        self.assertIn("sha256", renamed_bundle.execution_inputs()["fixture"])

    def write_installer_and_other_site(self):
        self.write_renderer()
        self.write("package.json", '{"workspaces":["Web/InstallerKit","Web/Other"]}')
        self.write(
            "Web/InstallerKit/package.json",
            '{"name":"installer","scripts":{"check":"check","test:unit":"node --test"}}',
        )
        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )

    def test_uncertain_filesystem_inputs_withhold_the_key_and_keep_the_renderer(self):
        self.write_installer_and_other_site()
        source = "Web/Other/src/data.ts"
        self.write(source, "export const value = 12")
        for file, body in (
            (
                "src/input.cjs",
                "const {readFileSync: load} = require('node:fs'); load('../Other/src/data.ts')",
            ),
            (
                "src/alias.ts",
                "import { readFileSync } from 'node:fs'; const load = readFileSync; load('../Other/src/data.ts')",
            ),
            (
                "tests/browser/download.ts",
                "import { readFile } from 'node:fs/promises'; readFile(await resource.path())",
            ),
            ("src/input.ts", "const file = process.env.THEME; readFileSync(file)"),
            (
                "src/input.mjs",
                "import { readdirSync } from 'node:fs'; readdirSync(directory)",
            ),
            (
                "tests/browser/access.spec.ts",
                "const file = resolve(folder, name); readFileSync(file)",
            ),
        ):
            self.write("Web/InstallerKit/" + file, body)
        uncertain = self.commit()
        index = AffectedModules(Inventory(self.root), {"head": uncertain}, "head")
        result = index.select([source])
        self.assertEqual(len(result.widen["web"]), 6, result.json())
        self.assertTrue(result.widen["tools"])
        self.assertTrue(result.widen["native"])
        self.assertNotIn("sha256", index.execution_inputs()["fixture"])
        self.git("rm", "-q", "-r", "Web/InstallerKit/src", "Web/InstallerKit/tests")
        self.write(
            "Web/InstallerKit/src/page.astro",
            "<p>{(await import('../../Other/src/data.ts')).value}</p>",
        )
        complete = AffectedModules(
            Inventory(self.root), {"head": self.commit()}, "head"
        )
        self.assertEqual(
            complete.select([source]).suites(source),
            {"site:other", "site:installer", "ToolsSnapshotTests"},
        )
        self.assertIn(source, complete.execution_inputs()["fixture"]["paths"])

    def test_only_the_catalog_adapter_can_consume_the_producers_input(self):
        self.write_installer_and_other_site()
        path = "Web/Other/src/data.json"
        self.write(path, "{}")
        read = "readFileSync(process.env.INSTALLER_SITE_DATA)"
        for name, body, verified in (
            ("src/site-input.mjs", read, True),
            (
                "src/site-input.mjs",
                "process.env.INSTALLER_SITE_DATA = '../Other/src/data.json';" + read,
                False,
            ),
            (
                "src/site-input.mjs",
                "const process = {env:{INSTALLER_SITE_DATA:'../Other/src/data.json'}};"
                + read,
                False,
            ),
            ("astro.config.mjs", read, False),
        ):
            with self.subTest(file=name, source=body):
                reader = "Web/InstallerKit/" + name
                self.write(reader, body)
                graph = AffectedModules(
                    Inventory(self.root), {"head": self.commit()}, "head"
                )
                self.assertEqual(bool(graph.select([path]).widen["web"]), not verified)
                self.assertEqual(
                    "sha256" in graph.execution_inputs()["fixture"], verified
                )
                (self.root / reader).unlink()

    def test_one_unknown_read_keeps_literal_urls_and_private_violations(self):
        self.write_installer_and_other_site()
        source = "Web/Other/src/colors.json"
        guide = "Web/InstallerKit/AGENTS.md"
        config = "Web/InstallerKit/astro.config.mjs"
        self.write(source, "{}")
        self.write(guide, "data")
        valid = (
            "import { readFileSync } from 'node:fs';"
            "readFileSync(new URL('AGENTS.md', import.meta.url));"
            "new URL('../Other/src/colors.json', import.meta.url);"
        )
        self.write(config, valid)
        index = AffectedModules(Inventory(self.root), {"head": self.commit()}, "head")
        fixture = index.execution_inputs()["fixture"]
        self.assertIn("sha256", fixture)
        self.assertTrue({guide, source} <= set(fixture["paths"]))
        self.write("Web/InstallerKit/tests/secret.ts", "")
        self.write(
            config,
            "import(variable);"
            + valid
            + "readFileSync(new URL('tests/secret.ts', import.meta.url));",
        )
        index = AffectedModules(Inventory(self.root), {"head": self.commit()}, "head")
        selected = index.select([source, guide])
        for path in (source, guide):
            self.assertIn("ToolsSnapshotTests", selected.suites(path))
        self.assertIn("is private", " ".join(selected.violations))
        self.assertIn(config, " ".join(selected.widen["web"]))
        self.assertNotIn("sha256", index.execution_inputs()["fixture"])

    def test_a_local_import_of_a_linked_asset_cannot_approve_reuse(self):
        self.write_installer_and_other_site()
        source = "Web/Other/src/colors.json"
        self.write(source, "{}")
        config = "Web/InstallerKit/astro.config.mjs"
        self.write(config, "import './src/colors.json' with { type: 'json' }")
        link = self.root / "Web/InstallerKit/src/colors.json"
        link.parent.mkdir(parents=True, exist_ok=True)
        link.symlink_to("../../Other/src/colors.json")
        index = AffectedModules(Inventory(self.root), {"head": self.commit()}, "head")
        self.assertIn(
            "unsafe workspace member", " ".join(index.select([source]).widen["web"])
        )
        self.assertNotIn("sha256", index.execution_inputs()["fixture"])

    def test_workspace_privacy_is_independent_of_import_spelling(self):
        unit = "Web/First/tests/secret.test.ts"
        self.write(unit, "export const value = 3")
        for reader, name in (
            ("Web/First/src/page.mts", "../tests/secret.test"),
            ("Web/First/src/view.tsx", "/tests/secret.test.js"),
            ("Web/Other/tests/view.test.ts", "../../First/tests/secret.test.ts"),
            ("Web/Other/src/load.cjs", "first/tests/secret.test"),
        ):
            self.write(reader, f"import '{name}'")
        self.write(
            "Web/Other/src/view.astro", "<style>@import url(missing.css);</style>"
        )
        self.write("Web/First/tests/helpers.ts", "import './secret.test.js'")
        revision = self.commit()
        index = AffectedModules(Inventory(self.root), {"head": revision}, "head")
        result = index.select([unit])
        self.assertEqual(result.suites(unit), {"site:first"})
        self.assertEqual(len(result.violations), 4, result.violations)
        self.assertTrue(
            all("is private to Web/First" in msg for msg in result.violations)
        )
        self.assertIn("missing.css", " ".join(result.widen["web"]))

    def test_site_and_tool_privacy_also_apply_across_languages(self):
        self.write("Web/First/tests/secret.test.ts", "")
        self.write("Tools/Tests/Support/browser.mjs", "")
        self.write(
            "Web/Other/src/page.mts",
            "import '../../../Tools/Tests/Support/browser.mjs'",
        )
        self.write("Tools/Sample/Sources/read.py", "")
        self.write(
            "Tools/Sample/Sources/read.inputs.txt", "Web/First/tests/secret.test.ts"
        )
        index = AffectedModules(Inventory(self.root), {"head": self.commit()}, "head")
        messages = " ".join(index.violations)
        self.assertIn("is private to Web/First", messages)
        self.assertIn("production code cannot use test support", messages)

    def test_invalid_launch_settings_do_not_erase_a_workspace_reader(self):
        self.write(
            "Web/First/package.json",
            '{"name":"first","scripts":{"check":"check","test:unit":"node --test","test:browser":"playwright test"}}',
        )
        source = "Web/First/src/module.ts"
        self.write(source, "")
        index = AffectedModules(Inventory(self.root), {"head": self.commit()}, "head")
        result = index.select([source])
        self.assertEqual(result.suites(source), {"site:first"})
        self.assertIn("browser projects", " ".join(result.widen["web"]))
        self.assertEqual(set(index.execution_inputs()["sites"]), {"other", "third"})

    def test_second_consumer_and_pinned_sparse_checkout(self):
        fixture = "Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json"
        self.write(fixture, "{}")
        trace = {fixture: {"kind": "owned"}}
        source = f"readFileSync(new URL('../../../{fixture}', import.meta.url))"
        self.write("Web/First/tests/catalog.ts", source)
        self.git("add", "--all")
        tree = self.git("write-tree")
        self.write("Web/Other/tests/catalog.ts", source)
        tools = tool_comparison(self.root, trace)
        live = web_comparison(self.root, trace, tools)
        self.assertEqual(live["sites"], ["first", "other"])
        self.assertEqual(
            live["chains"][fixture]["other"], [fixture, "Web/Other/tests/catalog.ts"]
        )
        (self.root / "Web").rename(self.root / "offline")
        pinned = web_comparison(
            self.root, trace, tool_comparison(self.root, trace, tree), revision=tree
        )
        self.assertEqual(pinned["sites"], ["first"])

    def test_declared_workspace_dependencies_keep_transitive_readers_after_removal(
        self,
    ):
        from Tools.CI.Sources.ci_routing import web_plan

        self.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        self.write("Tools/Tests/test_shared.py", "import unittest")

        def package(site, **fields):
            path = f"Web/{site}/package.json"
            manifest = json.loads((self.root / path).read_text())
            self.write(path, json.dumps({**manifest, **fields}))

        path = "Web/Other/src/inputs.ts"
        package("Other", name="@org/other", exports="./src/inputs.ts")
        package("First", dependencies={"@org/other": "*"})
        package("Third", devDependencies={"first": "*"})
        self.write("Web/First/src/index.ts", 'export { value } from "@org/other"')
        self.write(path, "export const value = 1")
        base = self.commit()
        self.write(path, "export const value = 2")
        head = self.commit()
        plan = web_plan(
            self.root, base=base, revision=head, checkout=head, selection="tools"
        )
        self.assertFalse(plan["fallback"])
        self.assertEqual(plan["sites"], ["@org/other", "first", "third"])
        package("First", dependencies={})
        removed = self.commit()
        result = tool_comparison(self.root, [path], head, removed)
        self.assertEqual(
            result["chains"][path]["workspace:Web/Third"],
            [path, "Web/First/package.json", "Web/Third/package.json"],
        )

    def test_deleted_consumer_and_renamed_workspace_keep_coverage(self):
        path = "Web/Other/src/inputs.ts"
        self.write(path, "export const value = 0")
        reader = "Web/First/tests/catalog.ts"
        self.write(reader, "import '../../Other/src/inputs.ts'")
        old = self.commit()
        self.write(reader, "// deleted import")
        current = self.commit()
        trace = {path: {"kind": "owned"}}
        tools = tool_comparison(self.root, trace, old, current)
        self.assertEqual(
            web_comparison(self.root, trace, tools)["sites"], ["first", "other"]
        )
        (self.root / "Web/First").rename(self.root / "Web/Renamed")
        self.write(
            "package.json", '{"workspaces":["Web/Renamed","Web/Other","Web/Third"]}'
        )
        renamed = self.commit()
        tools = tool_comparison(self.root, trace, old, renamed)
        self.assertTrue(web_comparison(self.root, trace, tools)["full"])

    def test_invalid_inventory_cannot_drop_a_script_or_browser_project(self):
        self.write(
            "Web/First/package.json",
            '{"name":"first","scripts":{"test:smoke":"check"}}',
        )
        with self.assertRaisesRegex(ValueError, "Unsupported"):
            web_comparison(self.root, {}, {}, full=True)
        project = {"name": "desktop", "browserName": "chromium"}
        scripts = {
            "check": "check",
            "test:unit": "unit",
            "test:browser": "playwright test",
        }
        for projects in (
            None,
            [],
            "dynamic",
            [project, project],
            [dict(project, name="../out")],
            [dict(project, browserName="unsupported")],
            [dict(project, setup="run")],
        ):
            self.write(
                "Web/First/package.json",
                json.dumps(
                    dict(name="first", scripts=scripts, browserProjects=projects)
                ),
            )
            with self.subTest(projects=projects), self.assertRaises(ValueError):
                web_comparison(self.root, {}, {}, full=True)
        del scripts["test:browser"]
        self.write(
            "Web/First/package.json",
            json.dumps(dict(name="first", scripts=scripts, browserProjects=[project])),
        )
        with self.assertRaises(ValueError):
            web_comparison(self.root, {}, {}, full=True)
