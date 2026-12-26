"""Prove the tool comparison independently of current CI routing."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.CI.Sources.tool_consumers import (
    assignment_errors,
    comparison_lines,
    tool_comparison,
    tool_setup,
)
from Tools.repository import repository_root
from Tools.Tests.Support.checkout import inputs


REPORT = "Tools/Reports/Sources/amount.py"
READER = "Tools/Reader/Tests/test_display.py"
CASE = """
import unittest
from Tools.Reports.Sources.amount import cost

class PriceTests(unittest.TestCase):
    def test_single(self):
        self.assertEqual(cost(), 42)
"""


class ToolComparisonTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name).resolve()
        self.git("init", "-q")
        self.write(REPORT, "def cost(): return 42")
        self.write("Tools/Reports/Tests/test_amount.py", CASE)
        self.write("Tools/Other/Tests/test_amount.py", "raise AssertionError()")

    def test_workspace_script_keeps_the_site_registered_in_its_own_tree(self):
        path = "Apple/Shared/Example/Tools/Tests/check.sh"
        self.write(path, "npm test --workspace first")
        self.workspaces("First")
        base = self.tree()
        self.write(path, "echo removed")
        (self.root / "Web/First").rename(self.root / "Web/Second")
        self.write("package.json", '{"workspaces":["Web/Second"]}')
        head = self.tree()
        edges = {}
        result = tool_comparison(self.root, [path], base, head, edges=edges)
        self.assertIn("workspace:Web/First", result["chains"][path])
        self.assertEqual(edges[path, "workspace:Web/First"][path, "script"], {base})
        self.assertNotIn(
            (path, "script"), edges.get((path, "workspace:Web/Second"), {})
        )

    def test_unchanged_python_reader_resolves_against_each_tree(self):
        self.write(READER, "from Tools.X import child")
        parent = self.write("Tools/X.py", "child = 1")
        base = self.tree()
        parent.unlink()
        child = "Tools/X/child.py"
        self.write(child, "")
        head = self.tree()
        edges = {}
        result = tool_comparison(self.root, [child], base, head, edges=edges)
        self.assertEqual(result["chains"][child]["group:Reader"], [child, READER])
        self.assertEqual(edges[child, READER][READER, "import"], {head})
        self.assertEqual(edges["Tools/X.py", READER][READER, "import"], {base})

    def test_unstaged_deletion_outside_sources_keeps_uncertainty(self):
        path = "Apple/Shared/UI/Tests/Deleted.swift"
        file = self.write(path, "")
        base = self.tree()
        file.unlink()
        result = tool_comparison(self.root, [path], base, ":worktree")
        self.assertIn(f"Missing tool input: {path}", result["uncertainty"])

    def test_fixture_inputs_follow_the_list_in_each_checkout(self):
        fixture = "Tools/Tests/Support/prices.py"
        manifest = "Tools/Tests/Support/prices.inputs.txt"
        self.write(READER, "from Tools.Tests.Support.prices import checkout")
        self.write(fixture, "def checkout(): pass")
        self.write(manifest, REPORT)
        before = self.tree()
        replacement = "Tools/Other/Sources/unit prices.json"
        self.write(replacement, "{}")
        self.write(manifest, replacement)
        edges = {}
        result = tool_comparison(
            self.root, [REPORT, replacement, manifest], before, ":worktree", edges=edges
        )
        self.assertFalse(result["uncertainty"])
        for path in (REPORT, replacement, manifest):
            self.assertEqual(
                result["chains"][path]["group:Reader"], [path, fixture, READER]
            )
        self.assertEqual(edges[REPORT, fixture][manifest, "fixture"], {before})
        self.assertEqual(
            edges[replacement, fixture][manifest, "fixture"], {":worktree"}
        )

        for invalid in (
            "",
            "../outside",
            "/absolute",
            "missing",
            REPORT + "\n" + REPORT,
        ):
            with self.subTest(invalid=invalid):
                self.write(manifest, invalid)
                result = tool_comparison(self.root, [REPORT])
                self.assertIn(manifest, " ".join(result["uncertainty"]))
                self.assertEqual(result["groups"], sorted(result["inventory"]))

    def test_region_compiler_inputs_follow_the_exporter_in_both_trees(self):
        from Tools.CI.Sources.ci_paths import REGION_COMPILER, REGION_KIT

        source, _ = inputs(__file__)
        self.assertEqual(source, repository_root(__file__) / REGION_COMPILER)
        names = json.loads(source.read_text())
        names.append("NewGeometry.swift")
        sources = [REGION_KIT + "Sources/" + name for name in names]
        other = REGION_KIT + "Sources/Other.swift"
        for path in [*sources, other]:
            self.write(path, "")
        self.write(REGION_COMPILER, json.dumps(names[:-1]))
        self.git("add", ".")
        self.write(REGION_COMPILER, json.dumps(names[1:]))
        selection = tool_comparison(self.root, [*sources, other], ":index", ":worktree")
        self.assertEqual(
            selection["region_checks"], {path: ["region:offline"] for path in sources}
        )
        self.assertFalse(selection["scopes"])
        for invalid in (None, '["Géometry.swift"]', '["A.swift", "A.swift"]'):
            with self.subTest(invalid=invalid):
                if invalid is None:
                    (self.root / REGION_COMPILER).unlink()
                else:
                    self.write(REGION_COMPILER, invalid)
                self.assertEqual(
                    tool_comparison(self.root, [other])["region_checks"][other],
                    ["region:offline"],
                )

    def test_region_release_without_its_folder_rule_keeps_both_generators(self):
        from Tools.CI.Sources.ci_declarations import load_declarations
        from Tools.CI.Sources.ci_paths import REGION_TOOLS

        rule = REGION_TOOLS + "Boundaries/Inputs/.ciconfig"
        release = REGION_TOOLS + "Boundaries/Inputs/release/report.json"
        self.write(release, "{}")
        self.write(REGION_TOOLS + "Tests/Commands/region_test.rb", "")
        before = self.tree()
        _, declared = inputs(__file__)
        self.assertEqual(declared, repository_root(__file__) / rule)
        self.write(rule, declared.read_text())
        after = self.tree()
        for revision in (before, after):
            with self.subTest(revision=revision):
                additions = load_declarations(self.root, revision)
                result = tool_comparison(
                    self.root, [release], revision, additions=additions
                )
                if revision == after:
                    self.assertEqual(additions.suites(release), {"region:offline"})
                    self.assertNotIn(release, result["region_checks"])
                    self.assertEqual(result["groups"], ["RegionKit"])
                else:
                    self.assertEqual(
                        result["region_checks"][release],
                        ["region:gis", "region:offline"],
                    )
                    self.assertNotIn(release, result["scopes"])

    def test_public_command_contract_follows_the_launcher_without_shared_checks(self):
        from Tools.CI.Sources.ci_paths import tool_checks

        cleanup = "Tools/Environments/Sources/worktree_cleanup.py"
        contract = "Tools/PublicCommands/Tests/public_command_contract_test.rb"
        self.write(cleanup, "def clean(): pass")
        self.write("Tools/Environments/Tests/test_cleanup.py", "")
        self.write("Tools/Tests/test_shared.py", "")
        self.write(
            "worktree",
            "#!/bin/sh\npython3 -m Tools.Environments.Sources.worktree_cleanup",
        ).chmod(0o755)
        self.write(contract, "COMMANDS = %w[worktree].freeze")
        comparison = tool_comparison(self.root, [cleanup])
        self.assertEqual(
            comparison["chains"][cleanup]["group:PublicCommands"],
            [cleanup, "worktree", contract],
        )
        self.assertEqual(comparison["groups"], ["Environments", "PublicCommands"])
        self.assertFalse(tool_checks(" ".join(comparison["groups"])))
        self.assertEqual(
            assignment_errors(comparison, ["Environments"]),
            ["Missing tool group: PublicCommands"],
        )

    def test_staged_reader_adds_a_group_but_setup_uses_the_running_copy(self):
        launcher = "Tools/Web/Astro/Sources/astro_site.py"
        self.write(launcher, "def build(): pass")
        self.write("Gemfile", "")
        self.write("Tools/Other/Tests/gems_test.rb", "File.join(ROOT, 'Gemfile')")
        self.write(READER, "from Tools.Web.Astro.Sources.astro_site import build")
        self.write(
            "Tools/Reports/Tests/test_site.py",
            "import Tools.Web.Astro.Sources.astro_site",
        )
        self.git("add", ".")
        self.write("Tools/Reports/Tests/test_site.py", "# Removed on disk")
        result = tool_comparison(self.root, [launcher], ":index", ":worktree")
        self.assertIn("Reports", result["required"])
        self.assertEqual(
            tool_setup(self.root, "Reports"), {"npm": False, "bundler": False}
        )

    def test_setup_tracks_the_launcher_in_each_tree_across_a_move(self):
        original = "Tools/Web/Sources/astro_site.py"
        moved = "Tools/Web/Astro/Sources/astro_site.py"
        self.write("Gemfile", "")
        self.write("Tools/Other/Tests/gems_test.rb", "File.join(ROOT, 'Gemfile')")
        self.write(original, "def build(): pass")
        self.write(READER, "from Tools.Web.Sources.astro_site import build")
        before = self.tree()
        self.write(moved, "def build(): pass")
        both = self.tree()
        (self.root / original).unlink()
        self.write(READER, "from Tools.Web.Astro.Sources.astro_site import build")
        after = self.tree()
        for revision in (before, after):
            with self.subTest(revision=revision):
                self.assertEqual(
                    tool_setup(self.root, "Reader", revision=revision),
                    {"npm": True, "bundler": False},
                )
                self.assertEqual(
                    tool_setup(self.root, "Reports", revision=revision),
                    {"npm": False, "bundler": False},
                )
        self.assertEqual(
            tool_setup(self.root, "Reports", revision=both),
            {"npm": True, "bundler": True},
        )
        result = tool_comparison(self.root, [original, moved], before, after)
        for path in (original, moved):
            self.assertEqual(result["chains"][path]["group:Reader"], [path, READER])

    def test_tool_setup_uses_the_requested_revision_and_checks_input_modes(self):
        self.write("Tools/Web/Astro/Sources/astro_site.py", "def build(): pass")
        self.write("Gemfile", "")
        self.write(READER, "from Tools.Web.Astro.Sources.astro_site import build")
        self.write("Tools/Reader/Tests/gems_test.rb", "File.join(ROOT, 'Gemfile')")
        self.git("add", ".")
        self.git(
            "-c",
            "user.name=Fixture",
            "-c",
            "user.email=fixture@example.org",
            "commit",
            "-qm",
            "launcher",
        )
        head = self.git("rev-parse", "HEAD")
        self.write(
            "Tools/Reports/Tests/test_site.py",
            "from Tools.Web.Astro.Sources.astro_site import build",
        )
        self.assertEqual(
            tool_setup(self.root, "Reports"), {"npm": True, "bundler": False}
        )
        self.assertEqual(
            tool_setup(self.root, "Reports", revision=head),
            {"npm": False, "bundler": False},
        )
        (self.root / "Gemfile").unlink()
        (self.root / "Gemfile").symlink_to("Other")
        self.assertEqual(
            tool_setup(self.root, "Reports"), {"npm": True, "bundler": True}
        )

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-c", "core.hooksPath=/dev/null", *args],
            cwd=self.root,
            text=True,
            stderr=subprocess.PIPE,
        ).strip()

    def write(self, path, source):
        target = self.root / path
        target.parent.mkdir(exist_ok=True, parents=True)
        target.write_text(source)
        return target

    def tree(self):
        self.git("add", "--all")
        return self.git("write-tree")

    def workspaces(self, *names):
        roots = [f"Web/{name}" for name in names]
        self.write("package.json", json.dumps({"workspaces": roots}))
        for site in roots:
            self.write(
                site + "/package.json",
                json.dumps(
                    {
                        "name": site.split("/")[1].lower(),
                        "scripts": {
                            "check": "astro check",
                            "test:unit": "node --test tests/*.test.ts",
                        },
                    }
                ),
            )

    def test_private_workspace_check_needs_an_unchanged_reader_and_complete_modes(self):
        from Tools.CI.Sources.ci_routing import group_names
        from Tools.CI.Sources.ci_changes import path_inputs

        self.workspaces("Example")
        path = "Web/Example/tests/view.test.ts"
        self.write(path, "export const a = 1")
        self.write(READER, "# consumer")
        base = self.tree()
        self.write(path, "export const a = 2")
        head = self.tree()
        isolated = tool_comparison(self.root, [path], base, head)
        self.assertEqual(":empty", group_names(isolated))
        self.assertEqual(
            "tools", path_inputs([path], scopes=isolated["scopes"]).selection
        )
        self.assertEqual(
            "Reports",
            group_names(tool_comparison(self.root, [path, REPORT], base, head)),
        )
        self.write(READER, 'open("Web/Example/tests/view.test.ts")')
        read = self.tree()
        self.assertEqual(
            "Reader", group_names(tool_comparison(self.root, [path], read, head))
        )
        self.write("Web/Example/src/view.ts", 'import { a } from "../tests/view.test"')
        (self.root / READER).unlink()
        self.assertEqual(
            "all", group_names(tool_comparison(self.root, [path], head, self.tree()))
        )
        (self.root / path).unlink()
        self.assertEqual(
            "all", group_names(tool_comparison(self.root, [path], head, self.tree()))
        )

    def test_python_directory_reads_select_the_group_for_the_matching_site(self):
        from Tools.CI.Sources.ci_routing import group_names

        self.workspaces("Example", "Other")
        path = "Web/Example/tests/view.test.ts"
        other = "Web/Other/tests/view.test.ts"
        self.write(path, "")
        self.write(other, "")
        for body in (
            'list(Path("Web/Example/tests").glob("*.test.ts"))',
            'glob.glob("./Web/Example/tests/*.test.ts")',
            'glob.glob(f"Web/Example/tests/{name}*.test.ts")',
            'directory = root / "Web" / "Example" / "tests"\n(directory / filename).read_text()',
            'directory = root / "Web" / "Example" / "tests"\nopen(f"{directory}/{name}.test.ts")',
            'open(os.path.join("Web/Example/tests", filename))',
            'Path("Web/Example/tests").joinpath(filename).read_text()',
            'Path("Web/Example/tests", filename).read_bytes()',
            'open("Web/Example/tests/" + name + ".test.ts")',
            'open(f"Web/Example/tests/{name}.test.ts")',
        ):
            with self.subTest(body=body):
                self.write(READER, body)
                result = tool_comparison(self.root, [path, other])
                self.assertEqual(group_names(result), "Reader")
                self.assertEqual(result["chains"][path]["group:Reader"], [path, READER])
                self.assertNotIn("group:Reader", result["chains"][other])

        for body in (
            'glob.glob(f"Web/{site}/tests/*.test.ts")',
            '(root / "Web" / site / "tests").glob("*.test.ts")',
        ):
            with self.subTest(body=body):
                self.write(READER, body)
                result = tool_comparison(self.root, [path, other])
                for test in (path, other):
                    self.assertIn("group:Reader", result["chains"][test])

    def test_workspace_reads_keep_both_working_directory_and_module_paths(self):
        from Tools.CI.Sources.ci_changes import path_inputs
        from Tools.CI.Sources.ci_routing import group_names

        self.workspaces("InstallerKit")
        path = "Web/InstallerKit/tests/view.test.ts"
        reader = "Web/InstallerKit/src/view.ts"
        self.write(path, "")
        private = tool_comparison(self.root, [path])
        self.assertEqual(group_names(private), ":empty")
        self.assertFalse(path_inputs([path], scopes=private["scopes"]).run_native)
        for body in (
            "readFileSync('tests/view.test.ts')",
            "fs.readFileSync('./tests/view.test.ts', 'utf8')",
            "const entry = 'tests/view.test.ts'; readFileSync(entry)",
            "import '../tests/view.test'",
        ):
            with self.subTest(body=body):
                self.write(reader, body)
                result = tool_comparison(self.root, [path])
                self.assertFalse(result["uncertainty"])
                self.assertEqual(group_names(result), "all")
                self.assertTrue(path_inputs([path], scopes=result["scopes"]).run_native)

        self.write(reader, "")
        self.write(
            "Web/InstallerKit/package.json",
            '{"name":"installer","scripts":{"check":"check","test:unit":"node --test tests/other.test.ts"}}',
        )
        unproven = tool_comparison(self.root, [path])
        self.assertEqual(group_names(unproven), "all")
        self.assertTrue(path_inputs([path], scopes=unproven["scopes"]).run_native)

    def test_relative_import_does_not_read_a_sibling_workspace_with_the_same_name(self):
        self.workspaces("InstallerKit", "Other")
        own = "Web/InstallerKit/Other/src/theme.css"
        sibling = "Web/Other/src/theme.css"
        reader = "Web/InstallerKit/src/main.ts"
        self.write(own, "")
        self.write(sibling, "")
        self.write(reader, 'import "../Other/src/theme.css"')
        result = tool_comparison(self.root, [own, sibling])
        self.assertIn("workspace:Web/InstallerKit", result["chains"][own])
        self.assertNotIn("workspace:Web/InstallerKit", result["chains"][sibling])
        self.assertFalse(result["uncertainty"])

    def test_stylesheet_readers_survive_removal_across_sites(self):
        from Tools.CI.Sources.web_selection import web_comparison

        self.workspaces("Example", "Other", "Unrelated")
        reader = "Web/Example/src/site.css"
        theme = "Web/Other/src/theme.css"
        icon = "Web/Other/src/marker.svg"
        self.write(theme, "")
        self.write(icon, "")
        self.write(
            reader,
            """@import "../../Other/src/theme.css";
            a { background: url(../../Other/src/marker.svg#pin) }
            """,
        )
        before = self.tree()
        self.write(
            reader,
            """@import url("https://example.org/theme.css");
            a { background: url(data:image/png;base64,AAAA) }
            """,
        )
        after = self.tree()
        trace = {path: {"kind": "independent"} for path in (theme, icon)}
        tools = tool_comparison(self.root, trace, before, after)
        plan = web_comparison(self.root, trace, tools)
        self.assertEqual(plan["sites"], ["example", "other"])
        for path in trace:
            self.assertEqual(plan["chains"][path]["example"], [path, reader])
        current = tool_comparison(self.root, trace, after)
        self.assertEqual(web_comparison(self.root, trace, current)["sites"], ["other"])

    def test_only_streams_with_path_arguments_can_be_file_reads(self):
        self.workspaces("Example")
        reader = "Web/Example/tests/download.ts"
        self.write(reader, "const result = await download.createReadStream()")
        self.assertFalse(
            tool_comparison(self.root, [reader], self.tree())["uncertainty"]
        )
        self.write(reader, "const result = fs.createReadStream(name)")
        self.assertIn(
            "dynamic web file read",
            " ".join(tool_comparison(self.root, [reader], self.tree())["uncertainty"]),
        )

    def test_unresolved_web_reads_widen_the_selection(self):
        self.workspaces("Example")
        path = "Web/Example/tests/view.test.ts"
        self.write(path, "")
        for reader, body in (
            ("src/view.ts", "readFileSync('tests/' + name + '.test.ts')"),
            ("src/view.ts", "readFile(`tests/${name}.test.ts`)"),
            ("src/view.ts", "const file = join('tests', name); readFileSync(file)"),
            ("src/view.ts", "readFileSync(filename)"),
            ("src/view.ts", "const file = process.env.THEME; readFileSync(file)"),
            (
                "src/view.ts",
                "const {readFileSync: load} = require('node:fs'); load(filename)",
            ),
            (
                "src/view.ts",
                "import { readFileSync as read } from 'node:fs'; read('../Other/tests/' + name)",
            ),
            ("src/view.css", "@import var(--theme);"),
            ("src/view.astro", "<style>@import url(./missing.css);</style>"),
            ("src/view.css", "a { background: url(var(--icon)) }"),
            ("src/view.css", "@import url('./missing.css');"),
        ):
            with self.subTest(body=body):
                source = self.write("Web/Example/" + reader, body)
                result = tool_comparison(self.root, [path])
                self.assertIn(reader, "\n".join(result["uncertainty"]))
                self.assertFalse(result["omitted"])
                source.unlink()

    def test_new_bilingual_group_needs_no_shared_registration(self):
        from Tools.CI.Sources.ci_changes import path_inputs
        from Tools.CI.Sources.ci_routing import group_names

        source = "Tools/Probe/Sources/value.py"
        helper = "Tools/Probe/Tests/Support/sample.py"
        self.write(source, "value = 7")
        self.write(helper, "from Tools.Probe.Sources.value import value")
        self.write(
            "Tools/Probe/Tests/test_example.py",
            "from Tools.Probe.Tests.Support.sample import value",
        )
        self.write(
            "Tools/Probe/Tests/example_test.rb", 'require_relative "../Sources/value"'
        )
        self.write("Tools/Probe/Sources/value.rb", "VALUE = 7")
        self.write("Tools/Other/Tests/Support/sample.py", "")
        self.write(READER, "from Tools.Probe.Sources.value import value")
        base = self.tree()
        self.write(READER, "# import removed")
        after = self.tree()
        for path, expected in (
            (source, "Probe Reader"),
            (helper, "Probe"),
            ("Tools/Probe/Sources/value.rb", "Probe"),
        ):
            result = tool_comparison(self.root, [path], base, after)
            self.assertEqual(expected, group_names(result))
            self.assertEqual(
                "tools", path_inputs([path], scopes=result["scopes"]).selection
            )
            self.assertEqual(["python", "ruby"], result["inventory"]["Probe"])
        self.write(
            "Tools/Other/Sources/read.py",
            "from Tools.Probe.Tests.Support.sample import value",
        )
        self.assertNotIn(
            helper, tool_comparison(self.root, [helper], after, self.tree())["scopes"]
        )
        self.write("Tools/Probe/Tests/Support/orphan.py", "")
        self.assertFalse(
            tool_comparison(self.root, ["Tools/Probe/Tests/Support/orphan.py"])[
                "scopes"
            ]
        )

    def test_external_check_readers_cannot_vanish_behind_a_group_filter(self):
        for path, command in (
            (".circleci/Tests/test_cost.py", f'open("{REPORT}")'),
            ("snapshot-shards", f'#!/bin/sh\ncat "{REPORT}"'),
            ("eslint.config.mjs", f'readFileSync("{REPORT}")'),
        ):
            with self.subTest(path):
                caller = self.write(path, command)
                if path == "snapshot-shards":
                    caller.chmod(0o755)
                base = self.tree()
                caller.unlink()
                comparison = tool_comparison(self.root, [REPORT], base, self.tree())
                self.assertEqual(
                    set(comparison["groups"]), set(comparison["inventory"])
                )
                self.assertIn(
                    f"Additional tool check required: {REPORT}", comparison["fallback"]
                )

    def test_python_script_and_directory_reads_add_the_consumer(self):
        for body in (
            'subprocess.run([sys.executable, "Tools/Reports/Sources/amount.py"], check=True)',
            'subprocess.run("python3 -m Tools.Reports.Sources.amount", shell=True)',
            'command = "python3 -m Tools.Reports.Sources.amount"\nsubprocess.run(args=command, shell=True)',
            'def check(name):\n    (Path("Tools/Reports/Sources") / name).read_text()\ncheck("amount.py")',
            'open("Tools/Reports/Sources/" + name)',
            'directory = Path("Tools/Reports/Sources")\ntarget = directory / name\nopen(target)',
            '(root / "Tools" / "Reports" / "Sources" / name).open("rb")',
            'list(Path("Tools/Reports/Sources").glob("*.py"))',
            'list(Path("Tools/Reports/Sources").iterdir())',
            'from glob import glob as scan\nscan("Tools/Reports/Sources/*.py")',
            'from glob import glob\nglob("Tools/Reports/Sources/*.py")',
            'os.listdir("Tools/Reports/Sources")',
            'os.walk("Tools/Reports/Sources")',
            'directory = Path("Tools/Reports/Sources")\nlist(directory.glob("*.py"))',
            '(Path("Tools") / "Reports" / "Sources" / "amount.py").read_text()',
            'target = "Tools/Reports/Sources/amount.py"\nopen(target)',
            'target = "Tools/Reports/Sources/amount.py"\nopen(target)\ntarget = "other"',
            'def first():\n    path="Tools/Reports/Sources/amount.py"\n    open(path)\ndef second():\n    path="other"',
            'directory = Path("Tools", "Reports", "Sources")\n(directory / "amount.py").read_bytes()',
            'directory = root / "Tools" / "Reports"\nlist(directory.rglob("*.py"))',
        ):
            with self.subTest(body=body):
                self.write(READER, body)
                result = tool_comparison(self.root, [REPORT])
                self.assertEqual(["Reader", "Reports"], result["groups"])
                self.assertEqual(
                    [REPORT, READER], result["chains"][REPORT]["group:Reader"]
                )

    def test_qualified_import_adds_only_real_consumer_and_both_groups_run(self):
        self.assertEqual(["Reports"], tool_comparison(self.root, [REPORT])["groups"])
        self.write(READER, CASE)
        preview = tool_comparison(self.root, [REPORT])
        self.assertEqual(preview["fallback"], [])
        self.assertEqual(preview["groups"], ["Reader", "Reports"])
        self.assertEqual(preview["omitted"], ["Other"])
        self.assertEqual(preview["chains"][REPORT]["group:Reader"], [REPORT, READER])
        self.assertIn(READER, "\n".join(comparison_lines(preview)))
        self.assertEqual([], assignment_errors(preview, preview["groups"]))
        self.assertEqual(
            ["Missing tool group: Reader"], assignment_errors(preview, ["Reports"])
        )
        self.assertEqual(
            len(assignment_errors(preview, ["Reader", "Reader", "Other2"])), 3
        )
        result = subprocess.run(
            [
                sys.executable,
                "-B",
                "-m",
                "unittest",
                "-v",
                "Tools.Reports.Tests.test_amount",
                "Tools.Reader.Tests.test_display",
            ],
            cwd=self.root,
            capture_output=True,
            text=True,
            check=True,
        )
        self.assertIn("Ran 2 tests", result.stderr)

    def test_helper_and_ruby_command_reach_tests_in_another_group(self):
        launcher = self.write(
            "report", "#!/bin/sh\npython3 -m Tools.Reports.Sources.amount"
        )
        launcher.chmod(0o755)
        self.write("Tools/Ruby/call.rb", 'system("./report")')
        target = "Tools/Reader/Tests/price_test.rb"
        self.write(target, 'require_relative "../../Ruby/call"')
        self.write(READER, "from .. import display")
        self.write(
            "Tools/Reader/display.py", "from Tools.Reports.Sources import amount"
        )
        self.write(
            ".circleci/Tests/test_price.py",
            "from Tools.Reader.Tests import test_display",
        )
        preview = tool_comparison(self.root, [REPORT])
        self.assertEqual(preview["required"], ["Reader", "Reports"])
        self.assertIn(f"Additional tool check required: {REPORT}", preview["fallback"])
        self.assertEqual(preview["inventory"]["Reader"], ["python", "ruby"])
        self.assertIn("circleci:helpers", preview["chains"][REPORT])
        result = tool_comparison(self.root, ["report"])
        self.assertEqual(
            result["chains"]["report"]["group:Reader"],
            ["report", "Tools/Ruby/call.rb", target],
        )
        self.assertFalse(result["omitted"])

    def test_shared_fixture_reaches_site_generator_and_project(self):
        fixture = "Tools/Tests/Fixtures/catalog.py"
        self.write(fixture, "site = 'example'")
        module = "from Tools.Tests.Fixtures.catalog import site"
        self.write("Tools/Installer/Tests/test_site.py", module)
        self.write("Tools/Tests/Fixtures/renderer.py", module)
        self.write("Tests/Project.swift", "python3 -m Tools.Tests.Fixtures.renderer")
        self.write(
            ".circleci/fixture.py",
            "argv = ['python3', '-m', 'Tools.Tests.Fixtures.renderer']",
        )
        self.write("package.json", '{"workspaces":["Web/Example"]}')
        self.write("Web/Example/package.json", '{"name":"example"}')
        self.write("Web/Example/tests/site.test.ts", module)
        result = tool_comparison(self.root, [fixture])
        self.assertEqual(
            set(result["chains"][fixture]),
            {
                "workspace:Web/Example",
                "manifest:Tests/Project.swift",
                "circleci:.circleci/fixture.py",
                "group:Installer",
            },
        )

    def test_shell_invocation_covers_loader_and_site_and_cross_root_inputs(self):
        base = "Apple/Shared/Example/"
        runner = base + "Tools/Tests/example_test.sh"
        loader = base + "Tools/Tests/loader.js"
        manifest = base + "Tests/Fixtures/wire.json"
        self.write(loader, "// standalone host test")
        self.write(
            runner,
            'node --test "$ROOT/' + loader + '"\nnpm run test:unit --workspace example',
        ).chmod(0o755)
        self.write(manifest, "{}")
        self.write("package.json", '{"workspaces":["Web/Example"]}')
        self.write("Web/Example/package.json", '{"name":"example"}')
        self.write(
            "Web/Example/tests/site.ts",
            f"new URL('../../../{manifest}', import.meta.url)",
        )
        result = tool_comparison(self.root, [runner, manifest])
        self.assertIn("host:" + loader, result["chains"][runner])
        for path in (runner, manifest):
            self.assertIn("workspace:Web/Example", result["chains"][path])
        self.assertFalse(result["omitted"])

    def test_dynamic_import_missing_module_and_unreadable_input_widen(self):
        for path, source in (
            (READER, "from importlib import import_module as get\nget(name)"),
            (READER, "from Tools.Unknown import module"),
            (READER, "open(f'Tools/{name}/source.py')"),
            (
                READER,
                "subprocess.run([sys.executable, f'Tools/Reports/Sources/{name}.py'])",
            ),
            (
                READER,
                "target = f'Tools/{name}.py'\nsubprocess.run(['python3', target])",
            ),
            (READER, "invalid syntax"),
            ("Tools/Reader/Tests/price_test.rb", "require_relative name"),
            ("Tools/Reader/run.sh", 'python3 -m "$module"'),
        ):
            with self.subTest(source=source):
                file = self.write(path, source)
                result = tool_comparison(self.root, [REPORT])
                self.assertIn(path, "\n".join(result["fallback"]))
                self.assertFalse(result["omitted"])
                file.unlink()

    def test_pinned_and_staged_callers_survive_removal_and_unrelated_local_edits(self):
        self.write(READER, CASE)
        before = self.tree()
        self.write(READER, "# no longer imports amount")
        after = self.tree()
        self.write(READER, "__import__(name)")
        result = tool_comparison(self.root, [REPORT], before, after)
        self.assertEqual(result["groups"], ["Reader", "Reports"])
        self.assertEqual(
            tool_comparison(self.root, [REPORT], after)["groups"], ["Reports"]
        )
        self.assertTrue(
            tool_comparison(self.root, [REPORT], after, ":index", ":worktree")[
                "fallback"
            ]
        )
        self.assertTrue(
            tool_comparison(self.root, [REPORT], "bad-ref", after)["fallback"]
        )

    def test_executable_requires_same_path_and_mode_at_every_revision(self):
        source = "Tools/Testing/Tests/test_shards.py"
        file = self.write(source, "# original")
        file.chmod(0o755)
        before = self.tree()
        file.write_text("# edited")
        after = self.tree()
        result = tool_comparison(self.root, [source], before, after)
        self.assertEqual(result["groups"], ["Testing"])
        self.assertEqual(result["modes"][source], ["100755", "100755"])
        self.assertTrue(tool_comparison(self.root, [source])["fallback"])
        file.chmod(0o644)
        self.tree()
        file.chmod(0o755)
        staged = tool_comparison(self.root, [source], before, ":index", ":worktree")
        self.assertEqual(staged["modes"][source], ["100755", "100644", "100755"])
        self.assertFalse(staged["omitted"])
        file.unlink()
        file.symlink_to("other.py")
        linked = tool_comparison(self.root, [source], before, self.tree())
        self.assertEqual(linked["modes"][source], ["100755", "120000"])
        self.assertFalse(linked["omitted"])

    def test_audit_is_complete_and_deterministic(self):
        self.write(
            "Tools/Tests/test_contract.py", "import Tools.Reports.Sources.amount"
        )
        result = tool_comparison(self.root, [REPORT], audit=True)
        self.assertEqual(["Other", "Reports", "Shared"], result["groups"])
        self.assertFalse(result["omitted"])
        self.assertEqual(
            result,
            json.loads(json.dumps(tool_comparison(self.root, [REPORT], audit=True))),
        )
