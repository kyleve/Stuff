"""Exercise the archive job’s actual entry points without access to macOS security."""

from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root


WRAPPER = repository_root(__file__) / ".github/installer-signing.sh"


class InstallerSigningCommandTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="CI signing ü ")
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name).resolve()
        self.runner = self.home / "tmp"
        self.state = self.runner / "installer-signing-job"
        self.bin = self.home / "bin"
        self.bin.mkdir()
        (self.bin / "dirname").symlink_to("/usr/bin/dirname")
        self.log = self.home / "operations"
        self.credentials = {
            "MATCH_PASSWORD": "fixture-secret",
            "MATCH_DEPLOY_KEY": "fixture-key",
        }

    def command(self, *args, status=0, wrapper=WRAPPER, **overrides):
        environment = {
            "PATH": str(self.bin),
            "HOME": str(self.home),
            "CIRCLECI": "true",
            "RUNNER_TEMP": str(self.runner),
            "INSTALLER_SIGNING_DIR": str(self.state),
            "LOG": str(self.log),
            **overrides,
        }
        result = subprocess.run(
            ["/bin/bash", wrapper, *args],
            cwd=self.home,
            env=environment,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, status, result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertNotIn("fixture-secret", result.stderr)
        if not status:
            self.assertEqual(result.stderr, "")
        return result.stderr

    def test_usage_and_runner_checks_precede_tool_lookup(self):
        self.assertIn("Usage:", self.command(status=1))
        self.assertIn("CircleCI", self.command("prepare", status=1, CIRCLECI=""))

    def test_cleanup_before_prepare_needs_no_runtime(self):
        # No Python package in this checkout. Both the runner and its child can be absent.
        wrapper = self.home / ".github/installer-signing.sh"
        wrapper.parent.mkdir()
        shutil.copyfile(WRAPPER, wrapper)
        self.command("cleanup", wrapper=wrapper)
        self.runner.mkdir()
        self.command("cleanup", wrapper=wrapper)
        long_name = self.runner / ("installer-signing-" + "a" * 256)
        self.command("cleanup", status=1, INSTALLER_SIGNING_DIR=str(long_name))
        indirect = f"{self.runner}/../tmp"
        self.command(
            "cleanup",
            status=1,
            RUNNER_TEMP=indirect,
            INSTALLER_SIGNING_DIR=f"{indirect}/{self.state.name}",
        )
        self.runner.rmdir()
        self.runner.symlink_to(self.home)
        self.assertIn("$INSTALLER_SIGNING_DIR", self.command("cleanup", status=1))

    def install_tools(self):
        # The controlled PATH cannot fall through to a real keychain command.
        security = self.bin / "security"
        security.write_text(
            f"#!{sys.executable}\n"
            + r"""
import os, sys
from pathlib import Path
action, *args = sys.argv[1:]
with open(os.environ["LOG"], "a") as stream:
    print("set search list" if action == "list-keychains" and "-s" in args else action, file=stream)
if action == "list-keychains":
    if "-s" in args:
        expected = ["/first path", "/second"]
        if os.environ.get("MATCH_PASSWORD"):
            expected.insert(0, str(Path(os.environ["INSTALLER_SIGNING_DIR"]) / "signing.keychain-db"))
        assert args == ["-d", "user", "-s", *expected]
    else:
        print('"/first path"\n"/second"')
        print('fixture-secret', file=sys.stderr)
if action == "create-keychain":
    Path(args[-1]).touch()
if action == os.environ.get("FAIL"):
    print("fixture-secret", args)
    print("fixture-secret", args, file=sys.stderr)
    sys.exit(47)
if action == "delete-keychain" and not os.environ.get("STUCK"):
    Path(args[-1]).unlink()
"""
        )
        security.chmod(0o755)
        mise = self.bin / "mise"
        mise.write_text(
            f'#!/bin/bash\ncase "$1" in\nconfig) echo fixture;;\nwhich) echo "{sys.executable}";;\n*) exit 1;;\nesac\n'
        )
        mise.chmod(0o755)

    def test_only_prepare_requires_the_pinned_python(self):
        self.install_tools()
        mise = self.bin / "mise"
        unavailable = mise.rename(self.bin / "unavailable")
        self.assertIn(
            "mise install python", self.command("prepare", status=1, **self.credentials)
        )
        self.assertFalse(self.runner.exists())
        self.assertFalse(self.log.exists())

        unavailable.rename(mise)
        self.command("prepare", **self.credentials)
        mise.unlink()
        self.command("cleanup")
        self.assertFalse(self.state.exists())
        self.assertEqual(
            self.log.read_text().splitlines(),
            [
                "list-keychains",
                "create-keychain",
                "set-keychain-settings",
                "unlock-keychain",
                "set search list",
                "set search list",
                "delete-keychain",
            ],
        )

    def test_security_failure_never_reports_arguments_or_output(self):
        self.install_tools()
        error = self.command(
            "prepare", status=1, FAIL="unlock-keychain", **self.credentials
        )
        self.assertIn("status 47", error)
        self.assertNotIn("unlock-keychain", error)
        password = (self.state / "keychain-password").read_text()
        self.assertTrue(password)
        self.assertNotIn(password, error)
        self.assertEqual((self.state / "repository-key").read_text(), "fixture-key")

        (self.bin / "mise").unlink()
        error = self.command("cleanup", status=1, FAIL="delete-keychain")
        self.assertIn("$INSTALLER_SIGNING_DIR", error)
        self.assertEqual(
            {path.name for path in self.state.iterdir()},
            {"owned-by-installer-signing", "signing.keychain-db"},
        )
        self.command("cleanup", status=1, STUCK="1")
        self.command("cleanup")
        self.assertFalse(self.state.exists())
        before = self.log.read_text()
        self.command("cleanup")
        self.assertEqual(self.log.read_text(), before)
