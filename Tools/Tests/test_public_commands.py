"""Public commands must handle help and usage before starting their tools."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root


class PublicCommandTests(unittest.TestCase):
    def setUp(self):
        # Swift can crash at startup with a Unicode TMPDIR. Keep testing the
        # command's actual working directory and home with non-ASCII names.
        temporary = tempfile.TemporaryDirectory(dir="/tmp")
        self.addCleanup(temporary.cleanup)
        self.cwd = Path(temporary.name) / "outside the checkout ü"
        self.home = Path(temporary.name) / "home ü"
        self.cwd.mkdir()
        self.home.mkdir()
        self.env = {
            "HOME": str(self.home),
            "LC_ALL": "C",
            "PATH": "/usr/bin:/bin",
            "TMPDIR": temporary.name,
        }

    def invoke(self, command, argument):
        return subprocess.run(
            [repository_root(__file__) / command, argument],
            cwd=self.cwd,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=30,
        )

    def check_help(self, command):
        result = self.invoke(command, "--help")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(result.stdout.strip())
        self.assertEqual(result.stderr, "")
        self.assertEqual(list(self.cwd.iterdir()), [])

    def test_help_from_an_unrelated_working_directory(self):
        for command in (
            "lint",
            "test",
            "profile",
            "flaky",
            "simulator",
            "icons",
            "Apple/Apps/Where/install",
            "Apple/Apps/Where/upgrade-backup",
            "tla-check",
            "setup",
            "xcode",
            "swiftformat",
            "sf-symbols",
            "sync-agents",
            "worktree",
            "attribution",
            "shellcheck",
            "codex-watchdog",
            "circleci-artifacts",
            "snapshot-shards",
            "loc",
        ):
            with self.subTest(command=command):
                self.check_help(command)

    @unittest.skipUnless(
        sys.platform == "darwin", "xcstrings runs /usr/bin/swift on macOS"
    )
    def test_xcstrings_help(self):
        self.check_help("xcstrings")

    def test_usage_errors_before_starting_dependencies(self):
        for command, argument, diagnostic in (
            ("setup", "--unknown", "unknown option"),
            ("xcode", "--unknown", "unknown option"),
            ("xcode", "--team-id", "requires a value"),
            ("sync-agents", "--unknown", "unknown option"),
            ("sync-agents", "--add", "requires a GitHub URL"),
            ("shellcheck", "--unknown", "unknown option"),
        ):
            with self.subTest(command=command, argument=argument):
                result = self.invoke(command, argument)
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, "")
                self.assertIn(diagnostic, result.stderr)
                self.assertEqual(list(self.home.iterdir()), [])
                self.assertEqual(list(self.cwd.iterdir()), [])
