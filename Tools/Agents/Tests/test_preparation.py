"""Check the setup handoff using an offline uv stand-in and the real reader."""

import subprocess
import sys

from Tools.Agents.Tests.Support.checkout import AgentCheckout, write


class PreparationTests(AgentCheckout):
    def test_only_an_explicit_sync_can_repair_the_checkout_reader(self):
        package = next(self.venv.glob("lib/python*/site-packages/yaml"))
        backup = package.rename(self.base / "original")
        uv = write(
            self.base / "bin/uv",
            """#!/bin/sh
set -eu
[ "$UV_PROJECT_ENVIRONMENT" = "$PWD/Tools/Python/.venv" ] || exit 61
[ -z "${VIRTUAL_ENV:-}" ] || exit 62
echo "$*" >> "$HOME/calls"
case "$MODE" in
    fail) exit 42 ;;
    repair)
        case "$*" in
            *"--reinstall-package pyyaml"*) mv "$HOME/original" "$PACKAGE" ;;
        esac ;;
esac
""",
        )
        uv.chmod(0o755)
        self.env.update(
            PATH=f"{uv.parent}:{self.env['PATH']}",
            VIRTUAL_ENV=str(self.base),
            UV_PROJECT_ENVIRONMENT=str(self.base),
            PACKAGE=str(package),
        )
        self.command("--check", error="./setup")
        calls = self.base / "calls"
        self.assertFalse(calls.exists())

        for mode, count, status in (
            ("fail", 1, 42),
            ("still-broken", 2, 1),
            ("repair", 2, 0),
            ("healthy", 1, 0),
        ):
            with self.subTest(mode=mode):
                result = subprocess.run(
                    [sys.executable, "-EsB", "-m", "Tools.Python.prepare"],
                    env={**self.env, "MODE": mode},
                    cwd=self.root,
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode, status, result.stderr)
                commands = calls.read_text().splitlines()
                self.assertEqual(len(commands), count)
                for command in commands:
                    for option in ("--locked", "--no-build", "--no-python-downloads"):
                        self.assertIn(option, command.split())
                    self.assertIn(f"--python {sys.executable}", command)
                self.assertNotIn("--reinstall-package", commands[0])
                calls.unlink()
        self.assertFalse(backup.exists())
        self.command("--check")
