"""Public signing command through the handoff to Fastlane, without Apple access."""

import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root


ROOT = repository_root(__file__)


class SigningCommandTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="signing ü ")
        self.addCleanup(temporary.cleanup)
        self.caller = Path(temporary.name).resolve()
        (self.caller / "dirname").symlink_to("/usr/bin/dirname")
        self.log = self.caller / "calls"
        mise = self.caller / "mise"
        mise.write_text(
            f"#!{sys.executable}\n"
            + r"""
import json, os, sys
args = sys.argv[1:]
if args == ["config", "get", "--file", ".mise.toml", "tools.python"]:
    print("fixture")
    sys.exit(0)
if args == ["which", "python", "--tool=python@fixture"]:
    print(sys.executable)
    sys.exit(0)
assert os.environ["INSTALLER_SIGNING_PYTHON"] == sys.executable
with open(os.environ["LOG"], "a") as log:
    print(json.dumps([os.getcwd(), os.environ["BUNDLE_GEMFILE"], os.environ["BUNDLE_PATH"],
                      os.environ["BUNDLE_FROZEN"], args]), file=log)
if args[-1] == "check":
    sys.exit(int(os.environ.get("CHECK_STATUS", 0)))
if os.environ.get("TERMINATE"):
    os.kill(os.getpid(), 15)
sys.exit(42)
"""
        )
        mise.chmod(0o755)

    def command(self, *args, cwd=None, launcher=ROOT / "signing", **overrides):
        return subprocess.run(
            [launcher, *args],
            cwd=cwd or self.caller,
            env={
                "HOME": str(self.caller),
                "PATH": str(self.caller),
                "LOG": str(self.log),
                "BUNDLE_GEMFILE": "/wrong/Gemfile",
                "BUNDLE_PATH": "/wrong/bundle",
                "BUNDLE_FROZEN": "false",
                **overrides,
            },
            capture_output=True,
            text=True,
        )

    def test_direct_refresh_rejects_a_linked_launcher_before_using_the_bundle(self):
        (self.caller / "xcode").symlink_to(ROOT / "xcode")
        result = self.command("refresh", "--app", "where", "--source", str(self.caller))
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("executable ./xcode", result.stderr)
        self.assertFalse(self.log.exists())

    def test_archive_uses_controller_bundle_and_caller_paths(self):
        # A sibling of a symlinked working directory belongs to its physical parent.
        parent = self.caller / "physical"
        (parent / "working").mkdir(parents=True)
        alias = self.caller / "alias"
        alias.symlink_to(parent / "working")
        (parent / "controller").symlink_to(ROOT)
        (self.caller / "controller").mkdir()
        source = parent / "old source"
        source.mkdir()
        (source / "xcode").touch(mode=0o755)
        (self.caller / "Tools").mkdir()
        (self.caller / "Tools/__init__.py").write_text(
            "raise RuntimeError('wrong controller')"
        )
        result = self.command(
            "archive",
            "--app",
            "where",
            "--output",
            "../new output",
            "--source",
            "../old source",
            launcher="../controller/signing",
            cwd=alias,
            PWD=str(alias),
            CIRCLECI="true",
            PYTHONPATH=str(self.caller),
        )
        self.assertEqual(result.returncode, 42, result.stderr)
        self.assertEqual((result.stdout, result.stderr), ("", ""))
        controller = [
            str(ROOT),
            str(ROOT / "Gemfile"),
            str(ROOT / "vendor/bundle"),
            "true",
        ]
        self.assertEqual(
            [json.loads(line) for line in self.log.read_text().splitlines()],
            [
                [*controller, ["exec", "--", "bundle", "check"]],
                [
                    *controller,
                    [
                        "exec",
                        "--",
                        "bundle",
                        "exec",
                        "fastlane",
                        "archive",
                        f"source:{source}",
                        "app:where",
                        f"output:{parent / 'new output'}",
                    ],
                ],
            ],
        )

    def test_invalid_input_and_ci_maintenance_precede_tools(self):
        (self.caller / "dangling").symlink_to("absent")
        for args in [
            ("archive", "--app", "missing", "--output", "new"),
            ("archive", "--app", "where"),
            ("archive", "--app", "where", "--output", "."),
            ("archive", "--app", "where", "--output", "dangling"),
            ("refresh", "--app", "where", "--output", "new"),
            ("register-device", "--app", "where", "--name", "Phone", "--udid", "bad"),
        ]:
            with self.subTest(args=args):
                self.assertEqual(self.command(*args).returncode, 1)
        result = self.command("refresh", "--app", "where", CIRCLECI="")
        self.assertEqual(result.returncode, 1)
        self.assertIn("local only", result.stderr)
        self.assertFalse(self.log.exists())

    def test_device_lane_receives_name_and_udid(self):
        udid = "12345678-1234567890abcdef"
        result = self.command(
            "register-device", "--app", "where", "--name", "My phone", "--udid", udid
        )
        self.assertEqual(result.returncode, 42, result.stderr)
        args = json.loads(self.log.read_text().splitlines()[-1])[-1]
        self.assertEqual(
            args[5:],
            [
                "register_install_device",
                f"source:{ROOT}",
                "app:where",
                "name:My phone",
                f"udid:{udid}",
            ],
        )

    def test_refresh_preserves_signal_and_reports_missing_bundle(self):
        args = ("refresh", "--app", "where")
        result = self.command(*args, CHECK_STATUS="47")
        self.assertEqual(result.returncode, 1)
        self.assertIn("./setup", result.stderr)
        self.assertEqual(self.command(*args, TERMINATE="1").returncode, -15)
