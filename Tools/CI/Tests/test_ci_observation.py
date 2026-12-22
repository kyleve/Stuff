"""Check the hosted group runner and the evidence read by the Tool Tests job."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.CI import ci_observation
from Tools.CI.ci_changes import Decision
from Tools.CI.Tests.ci_test_support import GitRepository
from Tools.repository import repository_root


class ToolObservationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="tool proof ü ")
        self.addCleanup(temp.cleanup)
        self.repo = GitRepository(temp.name)
        self.repo.write("Tools/Tests/README.md", "Shared tests")
        self.repo.write(
            "Tools/Reports/Tests/test_report.py",
            "import unittest\nclass Report(unittest.TestCase):\n"
            "    def test_summary(self): print('summary')\n",
        )
        self.repo.write(
            "Tools/Other/Tests/example_test.rb",
            'require "minitest/autorun"\nclass Example < Minitest::Test\n'
            '  def test_case; puts "ran Ruby"; assert true; end\nend\n',
        )
        module = "Tools/Testing/tool_tests.rb"
        shutil.copyfile(repository_root(__file__) / module, self.repo.root / module)
        self.env = {
            "PATH": os.environ["PATH"],
            "GITHUB_SHA": self.repo.commit(),
            "GITHUB_JOB": "test-tools",
            "GITHUB_REPOSITORY": "owner/repo",
            "GITHUB_RUN_ID": "7",
            "GITHUB_RUN_ATTEMPT": "2",
            "RUNNER_TEMP": temp.name,
        }
        self.results = ci_observation.results_path(self.env)

    def command(self, *args, error=None, **env):
        result = subprocess.run(
            [sys.executable, "-m", "Tools.CI.ci_observation", *args],
            cwd=self.repo.root,
            env={**self.env, **env},
            capture_output=True,
            text=True,
        )
        if error:
            self.assertNotEqual(0, result.returncode)
            self.assertIn(error, result.stderr)
        else:
            self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        return result.stdout

    def verify(self, groups, **kwargs):
        flags = Decision("tools", "").outputs()
        flags.update(verified="success", tool_groups=groups)
        selection = json.dumps({"result": "success", "outputs": flags})
        self.command("verify", CI_SELECTION=selection, **kwargs)

    def other_steps(self):
        for name in ("python:.circleci/Tests", "snapshot-shards:check"):
            ci_observation.record(name, "success", self.env)

    def test_reports_only_needs_a_python_result_and_explicit_empty_ruby_step(self):
        groups = "Reports"
        self.assertIn("summary", self.command("tools", "python", CI_TOOL_GROUPS=groups))
        self.other_steps()
        self.verify(groups, error="unverified: ruby:empty")
        result = self.command("tools", "ruby", CI_TOOL_GROUPS=groups)
        self.assertIn("No ruby tests", result)
        self.verify(groups)
        self.verify("Other Reports", error="unverified: ruby:group:Other")
        self.verify(groups, error="stale result", GITHUB_RUN_ATTEMPT="3")
        self.command("tools", "python", CI_TOOL_GROUPS=groups)
        self.verify(groups, error="unexpected invocation: python:group:Reports")

    def test_missing_selection_runs_all_groups_and_requires_named_publication_cases(
        self,
    ):
        self.repo.write(
            "Tools/InstallerKit/Tests/test_installer_update_site.py",
            "import unittest\nclass InstallerUpdateSiteTests(unittest.TestCase):\n"
            + "".join(
                f"    def {suite.split('.')[-1]}(self): pass\n"
                for suite in ci_observation.PUBLICATION
            ),
        )
        self.env["GITHUB_SHA"] = self.repo.commit()
        self.assertIn("summary", self.command("tools", "python"))
        self.assertIn("ran Ruby", self.command("tools", "ruby", CI_TOOL_GROUPS="all"))
        self.other_steps()
        self.verify("all")
        self.verify("InstallerKit Other Reports")
        rows = self.results.read_text().splitlines()
        missing = ci_observation.PUBLICATION[0]
        self.results.write_text("\n".join(line for line in rows if missing not in line))
        self.verify("all", error=f"unverified: {missing}")

    def test_full_run_still_checks_publication_after_installer_group_disappears(self):
        self.command("tools", "python")
        self.command("tools", "ruby")
        self.other_steps()
        self.verify("all", error=f"unverified: {ci_observation.PUBLICATION[0]}")

    def test_missing_duplicated_and_failing_groups_cannot_verify(self):
        for groups, error in (
            ("Missing Reports", "Unknown or empty test group: Missing"),
            ("Reports Reports", "Invalid tool group list"),
        ):
            self.command("tools", "ruby", CI_TOOL_GROUPS=groups, error=error)
        self.assertFalse(self.results.exists())
        self.repo.write(
            "Tools/Reports/Tests/test_report.py",
            "import unittest\nclass Report(unittest.TestCase):\n"
            "    def test_summary(self): self.fail('bad summary')\n",
        )
        self.env["GITHUB_SHA"] = self.repo.commit()
        self.command("tools", "python", CI_TOOL_GROUPS="Reports", error="bad summary")
        self.verify("Reports", error="failure: python:group:Reports")
