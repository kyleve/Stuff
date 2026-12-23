"""Check the hosted group runner and the evidence read by the Tool Tests job."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.CI.Sources import ci_observation
from Tools.CI.Sources.ci_changes import Decision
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
        module = "Tools/Testing/Sources/tool_tests.rb"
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
            [sys.executable, "-m", "Tools.CI.Sources.ci_observation", *args],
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

    def verify(self, groups, *, decision=None, **kwargs):
        flags = (decision or Decision("tools", "")).outputs()
        flags.update(verified="success", tool_groups=groups)
        selection = json.dumps({"result": "success", "outputs": flags})
        self.command("verify", CI_SELECTION=selection, **kwargs)

    def other_steps(self):
        for name in ("python:.circleci/Tests", "snapshot-shards:check"):
            ci_observation.record(name, "success", self.env)

    def test_each_selected_region_command_must_finish_once_and_succeed(self):
        from Tools.CI.Sources.ci_paths import REGION_COMMANDS

        self.repo.write(
            "mise",
            '#!/bin/sh\necho "$@"\nif [ -n "$FAIL" ]; then echo drift >&2; exit 1; fi\n',
        )
        (self.repo.root / "mise").chmod(0o755)
        self.env["PATH"] = str(self.repo.root) + os.pathsep + self.env["PATH"]
        self.command("tools", CI_TOOL_GROUPS=":empty")
        gis = Decision("tools", "", run_boundary_tests=True)
        both = Decision("tools", "", run_boundary_tests=True, run_region_check=True)
        self.verify(":empty", decision=gis, error="unverified: region:gis")
        output = self.command("run", "region:gis")
        self.assertEqual(
            "mise " + output.strip(), " ".join(REGION_COMMANDS["region:gis"])
        )
        self.verify(":empty", decision=gis)
        self.verify(":empty", decision=both, error="unverified: region:offline")
        output = self.command("run", "region:offline")
        self.assertEqual(
            "mise " + output.strip(), " ".join(REGION_COMMANDS["region:offline"])
        )
        self.verify(":empty", decision=both)
        self.verify(
            ":empty", decision=gis, error="unexpected invocation: region:offline"
        )
        self.command("run", "region:offline", FAIL="1", error="drift")
        self.verify(":empty", decision=both, error="failure: region:offline")

    def test_proven_empty_requires_receipts_for_both_languages(self):
        groups = ":empty"
        self.verify(groups, error="unverified: python:empty")
        self.command("tools", "python", CI_TOOL_GROUPS=groups)
        self.verify(groups, error="unverified: ruby:empty")
        self.command("tools", "ruby", CI_TOOL_GROUPS=groups)
        self.verify(groups)
        self.verify("Reports", error="unverified: python:group:Reports")

    def test_reports_only_needs_a_python_result_and_explicit_empty_ruby_step(self):
        groups = "Reports"
        self.assertIn("summary", self.command("tools", "python", CI_TOOL_GROUPS=groups))
        self.verify(groups, error="unverified: ruby:empty")
        result = self.command("tools", "ruby", CI_TOOL_GROUPS=groups)
        self.assertIn("No ruby tests", result)
        self.verify(groups)
        self.verify("Other Reports", error="unverified: ruby:group:Other")
        self.verify(groups, error="stale result", GITHUB_RUN_ATTEMPT="3")
        self.command("tools", "python", CI_TOOL_GROUPS=groups)
        self.verify(groups, error="unexpected invocation: python:group:Reports")

    def test_input_checks_follow_the_verified_assignment_and_require_child_proof(self):
        def run(groups, **flags):
            outputs = Decision("tools", "", tool_groups=groups).outputs()
            outputs.update({"verified": "success", **flags})
            self.command(
                "checks",
                CI_SELECTION=json.dumps({"result": "success", "outputs": outputs}),
            )

        run("Reports")
        run(":empty")
        self.assertFalse(self.results.exists())
        self.repo.write(
            ".circleci/Tests/test_helpers.py",
            "import unittest\nclass Tests(unittest.TestCase):\n    def test_one(self): pass",
        )
        self.repo.write(
            "Tools/Testing/Tests/test_extra.py",
            "import unittest\nclass Tests(unittest.TestCase):\n    def test_one(self): pass",
        )
        self.repo.write("snapshot-shards", '#!/bin/sh\ntest "$1" = check\n')
        (self.repo.root / "snapshot-shards").chmod(0o755)
        self.env["GITHUB_SHA"] = self.repo.commit()
        run("Reports", verified="failure")
        self.assertCountEqual(
            [
                json.loads(line)["suite"]
                for line in self.results.read_text().splitlines()
            ],
            ["python:.circleci/Tests", "snapshot-shards:check"],
        )
        self.results.unlink()
        run("Testing")
        self.command("tools", CI_TOOL_GROUPS="Testing")
        self.verify("Testing")
        self.results.write_text(
            "".join(
                line
                for line in self.results.read_text().splitlines(True)
                if "snapshot-shards:check" not in line
            )
        )
        self.verify("Testing", error="unverified: snapshot-shards:check")

    def test_lint_guard_needs_web_or_broad_coverage(self):
        for selection in ("Web", "Reports Web", "CI", "Shared", "all", "", None):
            self.assertIn(
                "npm:stuff-web-tooling:test:lint", ci_observation.tool_checks(selection)
            )
        self.assertFalse(ci_observation.tool_checks("Other Reports"))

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
        output = self.command("tools")
        self.assertIn("summary", output)
        self.assertIn("ran Ruby", output)
        self.other_steps()
        self.verify("all")
        self.verify(
            "InstallerKit Other Reports",
            error="unexpected invocation: snapshot-shards:check",
        )
        rows = self.results.read_text().splitlines()
        missing = ci_observation.PUBLICATION[0]
        self.results.write_text("\n".join(line for line in rows if missing not in line))
        self.verify("all", error=f"unverified: {missing}")

    def test_full_run_still_checks_publication_after_installer_group_disappears(self):
        self.command("tools", "python")
        self.command("tools", "ruby")
        self.other_steps()
        self.verify("all", error=f"unverified: {ci_observation.PUBLICATION[0]}")

    def test_either_language_failure_blocks_the_combined_step(self):
        groups = "Other Reports"
        path = "Tools/Reports/Tests/test_report.py"
        good = (self.repo.root / path).read_text()
        self.repo.write(
            path, good.replace("print('summary')", "self.fail('bad summary')")
        )
        self.command("tools", CI_TOOL_GROUPS=groups, error="bad summary")
        self.assertIn("ruby:group:Other", self.results.read_text())
        self.results.unlink()
        self.repo.write(path, good)
        self.repo.write(
            "Tools/Other/Tests/example_test.rb",
            'require "minitest/autorun"\nclass Example < Minitest::Test\n'
            '  def test_case; flunk "bad Ruby"; end\nend\n',
        )
        self.command(
            "tools", CI_TOOL_GROUPS=groups, error="ruby tool tests did not complete"
        )
        self.assertIn("python:group:Reports", self.results.read_text())
        self.verify(groups, error="failure: ruby:group:Other")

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
