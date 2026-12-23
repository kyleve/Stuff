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

    def test_region_compiler_inputs_follow_the_exporter_in_both_trees(self):
        from Tools.CI.Sources.ci_paths import REGION_COMPILER, REGION_KIT

        names = json.loads(
            (Path(__file__).resolve().parents[3] / REGION_COMPILER).read_text()
        )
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
        (self.root / REGION_COMPILER).unlink()
        self.assertEqual(
            tool_comparison(self.root, [other])["region_checks"][other],
            ["region:offline"],
        )

    def test_tool_setup_uses_the_requested_revision_and_checks_input_modes(self):
        self.write("Tools/Web/Sources/astro_site.py", "def build(): pass")
        self.write("Gemfile", "")
        self.write(READER, "from Tools.Web.Sources.astro_site import build")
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
            "from Tools.Web.Sources.astro_site import build",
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

    def test_private_workspace_check_needs_an_unchanged_reader_and_complete_modes(self):
        from Tools.CI.Sources.ci_routing import group_names
        from Tools.CI.Sources.ci_changes import path_inputs

        self.write("package.json", '{"workspaces":["Web/Example"]}')
        self.write(
            "Web/Example/package.json",
            '{"name":"@org/example","scripts":{"check":"astro check","test:unit":"node --test tests/*.test.ts"}}',
        )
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
