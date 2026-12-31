"""Run both checkout commands with a private HOME and no real installers."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root


class CheckoutCommandTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="setup ü ")
        self.addCleanup(temporary.cleanup)
        home = Path(temporary.name).resolve()
        self.checkout = home / "Stuff with spaces"
        self.bin = home / "bin"
        self.bin.mkdir()
        self.brew_bin = home / "brew bin"
        self.brew_bin.mkdir()
        self.log = home / "commands"
        self.env = {
            "HOME": str(home),
            "PATH": str(self.bin),
            "LOG": str(self.log),
            "BREW_BIN": str(self.brew_bin),
        }
        root = repository_root(__file__)
        for path in (
            "setup",
            "xcode",
            "Tools/Environments/setup.sh",
            "Tools/Environments/mise.sh",
            "Tools/Apple/workspace.sh",
            "Tools/Apple/install-packages.sh",
        ):
            destination = self.checkout / path
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(root / path, destination)
        (self.bin / "cat").symlink_to("/bin/cat")
        self.stub("uname", 'echo "${PLATFORM:-Darwin}"')
        self.stub("xcode-select", 'echo "/Applications/Xcode.app/Contents/Developer"')
        self.stub("xcodebuild", "exit 0")
        self.stub("curl", "exit 99")
        for name in ("git", "mise", "sudo"):
            self.stub(
                name,
                f'echo "{name} $*" >> "$LOG"\n'
                f'if [[ "{name} $*" == "$FAIL" ]]; then exit 54; fi',
            )
        self.stub(
            "brew",
            r"""echo "brew $*" >> "$LOG"
case "$1" in
  shellenv) printf 'export PATH=%q:$PATH\n' "$BREW_BIN" ;;
  install)
    [ "$2" != "$FAIL" ] || exit 42
    /bin/ln -s /usr/bin/true "$BREW_BIN/${2##*/}" ;;
  *) exit 99 ;;
esac""",
        )

    def stub(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/bash\n" + body + "\n")
        path.chmod(0o755)

    def invoke(self, command, *arguments, **env):
        self.log.unlink(missing_ok=True)
        return subprocess.run(
            [str(self.checkout / command), *arguments],
            cwd=self.checkout.parent,
            env={**self.env, **env},
            capture_output=True,
            text=True,
            timeout=20,
        )

    def test_mac_installs_once_per_setup_and_generates_without_opening(self):
        for first in (True, False):
            result = self.invoke("setup")
            self.assertEqual(result.returncode, 0, result.stderr)
            commands = self.log.read_text().splitlines()
            tools = {"git-lfs", "gh", "circleci", "cloc", "schpet/tap/linear"}
            installed = {
                line.split()[-1]
                for line in commands
                if line.startswith("brew install ")
            }
            self.assertEqual(installed, tools if first else set())
            self.assertIn("git lfs pull", commands)
            self.assertIn("mise exec -- bundle install", commands)
            self.assertIn("mise exec -- npm ci", commands)
            self.assertEqual(commands.count("mise exec -- ./sync-agents --install"), 1)
            self.assertEqual(
                commands[-2:],
                ["mise exec -- tuist install", "mise exec -- tuist generate --no-open"],
            )

    def test_linux_installs_lfs_before_hooks_and_omits_mac_steps(self):
        result = self.invoke("setup", PLATFORM="Linux", MISE_NO_HOOKS="1")
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = self.log.read_text().splitlines()
        self.assertLess(
            commands.index("sudo apt-get install -y -qq git-lfs"),
            commands.index("git lfs install --local --skip-repo"),
        )
        self.assertIn("mise exec -- npm ci", commands)
        self.assertLess(
            commands.index("mise exec -- python -EsB -m Tools.Python.prepare"),
            commands.index("mise exec -- ./sync-agents --install"),
        )
        self.assertEqual(commands[-1], "git config core.hooksPath .githooks")
        self.assertNotRegex(self.log.read_text(), r"brew|tuist|bundle|lfs pull")

    def test_unusable_platform_stops_before_installation(self):
        result = self.invoke("setup", PLATFORM="Unknown")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("macOS and Linux", result.stderr)
        self.stub("xcodebuild", "exit 54")
        result = self.invoke("setup")
        self.assertIn("full Xcode", result.stderr)
        self.assertEqual(result.returncode, 54)
        self.stub("xcode-select", "echo /Applications/Xcode.app; exit 43")
        self.assertEqual(self.invoke("setup").returncode, 43)
        self.assertFalse(self.log.exists())

    def test_a_setup_failure_never_enables_hooks_or_generates(self):
        for operation, status in (
            ("git-lfs", 42),
            ("git lfs pull", 54),
            ("mise install", 54),
            ("mise exec -- npm ci", 54),
            ("mise exec -- python -EsB -m Tools.Python.prepare", 54),
            ("mise exec -- ./sync-agents --install", 54),
        ):
            with self.subTest(operation=operation):
                result = self.invoke("setup", FAIL=operation)
                self.assertEqual(result.returncode, status, result.stderr)
                self.assertIn("setup failed", result.stderr)
                self.assertNotRegex(self.log.read_text(), r"hooksPath|tuist")
                if "Tools.Python.prepare" in operation:
                    self.assertNotIn("sync-agents", self.log.read_text())
        self.assertEqual(self.invoke("setup").returncode, 0)

    def test_workspace_always_resolves_and_only_updates_a_team_on_request(self):
        self.stub(
            "mise",
            """[[ "$MISE_NO_HOOKS" == 1 && "$MISE_AUTO_INSTALL" == 0 ]] || exit 19
echo "mise $*" >> "$LOG"
if [[ "mise $*" == "$FAIL" ]]; then exit 54; fi""",
        )
        for args, team, option in (
            (("--team-id=ONE",), "ONE", ""),
            (("--team-id", "TWO", "--no-open"), "TWO", " --no-open"),
            (("--no-open",), None, " --no-open"),
        ):
            result = self.invoke("xcode", *args)
            self.assertEqual(result.returncode, 0, result.stderr)
            changes = (
                [f"mise set --file .mise.local.toml TUIST_DEVELOPMENT_TEAM={team}"]
                if team
                else []
            )
            self.assertEqual(
                self.log.read_text().splitlines(),
                [
                    *changes,
                    "mise exec -- tuist install",
                    f"mise exec -- tuist generate{option}",
                ],
            )
        result = self.invoke("xcode", FAIL="mise exec -- tuist install")
        self.assertEqual(result.returncode, 54)
        self.assertNotIn("generate", self.log.read_text())
