"""Exercise the same discovery entry point from a small standalone checkout."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.Tests.Support.checkout import copy_inputs


PYTHON = """\
import unittest

class Example(unittest.TestCase):
    def test_case(self):
        print(__name__)
"""
RUBY = """\
require "minitest/autorun"

class Example < Minitest::Test
  def test_case
    puts "ran Ruby"
    assert true
  end
end
"""


class ToolDiscoveryTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="tool tests ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        subprocess.run(["git", "init", "-q"], check=True, cwd=self.root)
        (self.root / "Tools/Tests").mkdir(parents=True)
        copy_inputs(__file__, self.root)

    def write(self, path, content):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(content)
        return file

    def command(self, *args, error=None):
        result = subprocess.run(
            [sys.executable, "-m", "Tools.Testing.tool_tests", *args],
            cwd=self.root,
            capture_output=True,
            text=True,
        )
        if error:
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn(error, result.stderr)
        else:
            self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def test_tracks_sources_and_qualified_names_in_both_layouts(self):
        files = {
            "Tools/Tests/test_same.py": "Shared",
            "Tools/Reports/Tests/test_same.py": "Reports",
            "Tools/New/Tests/test_same.py": "New",
            "Apple/Apps/Example/Tools/Tests/Commands/test_same.py": "Example",
        }
        for path in files:
            self.write(path, PYTHON)
        for ignored in [
            "Tools/Tests/Fixtures/test_same.py",
            "Tools/Reports/Tests/vendor/test_same.py",
            "Tools/vendor/Tests/test_same.py",
            "Apple/Apps/Example/Tools/Tests/test_same.py",
            "Apple/Apps/Example/Tools/test_boundary.py",
        ]:
            self.write(ignored, 'raise RuntimeError("unexpected import")')
        rows = [json.loads(row) for row in self.command("--list").splitlines()]
        self.assertEqual([row["file"] for row in rows], sorted(files))
        self.assertEqual({row["file"]: row["group"] for row in rows}, files)
        for row in rows:
            module = row["file"][:-3].replace("/", ".")
            self.assertEqual(row["id"], f"{module}.Example.test_case")
        self.assertCountEqual(
            self.command("--group", "Reports", "--group", "New").splitlines(),
            ["Tools.Reports.Tests.test_same", "Tools.New.Tests.test_same"],
        )

    def test_sibling_modules_run_as_one_bilingual_group(self):
        first = "Tools/New/Reader/Tests/test_same.py"
        second = "Tools/New/Writer/Tests/test_same.py"
        ruby = "Tools/New/Writer/Tests/case_test.rb"
        for path in (first, second):
            self.write(path, PYTHON)
        self.write(ruby, RUBY)
        self.write("Tools/New/Sources/Tests/test_not_a_case.py", "raise RuntimeError")
        rows = [
            json.loads(line)
            for line in self.command("--group", "New", "--list").splitlines()
        ]
        self.assertCountEqual([row["file"] for row in rows], [first, second, ruby])
        self.assertEqual({row["group"] for row in rows}, {"New"})
        output = self.command("--group", "New")
        for name in ("Reader.Tests.test_same", "Writer.Tests.test_same", "ran Ruby"):
            self.assertIn(name, output)
        subprocess.run(["git", "add", "."], cwd=self.root, check=True)
        (self.root / first).unlink()
        self.command("--group", "New", "--list", error=first)

    def test_group_runs_both_languages_and_supports_explicit_language(self):
        self.write("Tools/New/Tests/test_case.py", PYTHON)
        self.write("Tools/New/Tests/nested/case_test.rb", RUBY)
        self.write("Tools/New/Tests/Fixtures/ignored_test.rb", "raise")
        rows = [json.loads(row) for row in self.command("--list").splitlines()]
        self.assertEqual(
            [(row["id"], row["language"]) for row in rows],
            [
                ("Tools.New.Tests.test_case.Example.test_case", "python"),
                ("Example#test_case", "ruby"),
            ],
        )
        self.assertEqual(rows[1]["file"], "Tools/New/Tests/nested/case_test.rb")
        self.assertEqual(rows[1]["group"], "New")
        output = self.command("--group", "New")
        self.assertEqual(output.count("ran Ruby"), 1)
        self.assertEqual(output.count("Tools.New.Tests.test_case"), 1)
        self.assertNotIn("ran Ruby", self.command("--language", "python"))
        self.assertNotIn(
            "Tools.New.Tests.test_case", self.command("--language", "ruby")
        )

    def test_empty_group_or_language_and_missing_root_fail(self):
        self.write("Tools/Empty/Tests/README.md", "No tests yet")
        self.write("Tools/New/Tests/test_case.py", PYTHON)
        self.command("--group", "Empty", error="empty test group: Empty")
        self.command(
            "--group", "New", "--group", "Never", error="empty test group: Never"
        )
        self.command("--language", "ruby", error="No ruby tests")
        (self.root / "Tools/Tests").rmdir()
        self.command(error="Missing shared test root")

    def test_missing_and_linked_tests_are_errors_even_with_other_cases(self):
        self.write("Tools/Tests/test_good.py", PYTHON)
        missing = self.write("Tools/Reports/Tests/test_missing.py", PYTHON)
        subprocess.run(["git", "add", "Tools"], cwd=self.root, check=True)
        missing.unlink()
        self.command(error="Missing or linked tool test")
        missing.symlink_to(self.root / "Tools/Tests/test_good.py")
        self.command(error="Missing or linked tool test")

    def test_missing_import_and_shadowed_module_fail(self):
        self.write("Tools/Tests/test_broken.py", "import package_that_does_not_exist")
        self.command(error="No module named 'package_that_does_not_exist'")
        self.write(
            "Tools/Tests/__init__.py",
            'import sys\nsys.modules["Tools.Tests.test_broken"] = sys.modules[__name__]\n',
        )
        self.command(error="Shadowed module Tools.Tests.test_broken")

    def test_repeated_cases_fail_in_both_languages(self):
        self.write(
            "Tools/Tests/test_duplicate.py",
            PYTHON + "\ndef load_tests(loader, tests, pattern):\n"
            "    return unittest.TestSuite([tests, tests])\n",
        )
        self.command(error="Duplicate test: Tools.Tests.test_duplicate")
        self.write("Tools/Reports/Tests/example_test.rb", RUBY)
        self.write("Tools/Tests/example_test.rb", RUBY)
        self.command(
            "--language", "ruby", error="Duplicate Ruby test: Example#test_case"
        )

    def test_missing_or_repeated_python_result_fails_even_on_successful_exit(self):
        for calls in (0, 2):
            with self.subTest(calls=calls):
                self.write(
                    "Tools/Tests/test_result.py",
                    PYTHON + "\n    def run(self, result):\n"
                    "        result.startTest(self)\n"
                    f"        for _ in range({calls}): result.addSuccess(self)\n"
                    "        result.stopTest(self)\n",
                )
                self.command(error="results differ from discovery")

    def test_publication_must_complete_each_discovered_case(self):
        self.write("Tools/Pages/Tests/test_good.py", PYTHON)
        self.write(
            "Tools/Pages/Tests/test_publish.py",
            PYTHON.replace("print(__name__)", 'self.skipTest("no catalog")'),
        )
        self.command("--group", "Pages", error="Required Pages test did not pass")

    def test_skipped_group_cannot_hide_behind_success_in_another_group(self):
        self.write("Tools/Tests/test_good.py", PYTHON)
        self.write(
            "Tools/Reports/Tests/test_skipped.py",
            PYTHON.replace("print(__name__)", 'self.skipTest("unavailable")'),
        )
        self.command(error="All Python tests skipped in Reports")
        self.write("Tools/Tests/good_test.rb", RUBY.replace("Example", "Good"))
        self.write(
            "Tools/Reports/Tests/example_test.rb",
            RUBY.replace("assert true", 'skip "unavailable"'),
        )
        self.command("--language", "ruby", error="All Ruby tests skipped in Reports")
