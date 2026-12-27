"""Install only fake apps in private checkouts, even when testing real interleavings."""

import json
import os
from pathlib import Path
import pty
import select
import shutil
import subprocess
import sys
import tempfile
import unittest

from Apple.Apps.Where.Tools.Tests.where_project import project
from Tools.repository import repository_root


WHERE = Path("Apple/Apps/Where")
PHONE = "Kai's 📱\tLab $(false)"


def device(identifier="phone"):
    return {
        "identifier": identifier,
        "properties": {
            "hardware": {
                "platform": "iOS",
                "reality": "physical",
                "udid": identifier + "-udid",
            },
            "state": {"name": PHONE},
        },
    }


# The executable is invoked through the same CLI as the real dependency.
# Build a marker for the checkout, then read it again from the install path.
TOOLS = r"""#!/usr/bin/env python3
import json,os,plistlib,sys
from pathlib import Path
root=Path.cwd()
work=Path(os.environ["WORK"])
args=sys.argv[1:]
tool=Path(sys.argv[0]).name
if tool=="mise":
    assert args[:2]==["exec","--"]
    tool,args=args[2],args[3:]
if tool=="xcrun":
    assert args[0]=="devicectl"
    tool={"list":"list","install":"install","process":"launch"}[args[2] if args[1]=="device" else args[1]]
with (work/"events").open("a") as stream:
    print(json.dumps([tool,*args]),file=stream)
if os.environ.get("FAIL")==tool:
    print("failed "+tool,file=sys.stderr)
    sys.exit(38)
if tool=="sh":
    print(os.environ["TEAM"])
elif tool=="tuist":
    assert args==["dump","--path","Apps"]
    print((work/"project").read_text())
elif tool=="xcode":
    assert args==["--no-open"]
elif tool=="xcodebuild":
    config=args[args.index("-configuration")+1]
    derived=Path(args[args.index("-derivedDataPath")+1])
    product=derived/"Build/Products"/(config+"-iphoneos")/"Where.app"
    if not os.environ.get("MISSING"):
        product.mkdir(parents=True,exist_ok=True)
        (product/"checkout").write_text(str(root))
        workspace=root/args[args.index("-workspace")+1]
        (derived/"info.plist").write_bytes(plistlib.dumps({"WorkspacePath":str(workspace)}))
    if os.environ.get("PAUSE"):
        print("built",flush=True)
        assert input()=="continue"
elif tool=="list":
    assert args[:4]==["devicectl","list","devices","--json-output"]
    Path(args[-1]).write_bytes((work/"devices").read_bytes())
elif tool=="install":
    assert (Path(args[-1])/"checkout").read_text()==str(root)
elif tool!="launch":
    sys.exit(73)
"""


class InstallTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="Where install ü ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.bin = self.root / "bin"
        self.bin.mkdir()
        (self.bin / "python3").symlink_to(sys.executable)
        (self.bin / "dirname").symlink_to(shutil.which("dirname"))
        (self.bin / "Apple.py").write_text("raise AssertionError('wrong checkout')")
        for name in ("mise", "xcrun"):
            tool = self.bin / name
            tool.write_text(TOOLS)
            tool.chmod(0o755)
        self.events = self.root / "events"
        self.events.touch()
        self.env = dict(
            os.environ,
            PATH=str(self.bin),
            HOME=str(self.root),
            TMPDIR=str(self.root),
            WORK=str(self.root),
            TEAM="A1234",
            PYTHONPATH=str(self.bin),
            FAIL="",
            PAUSE="",
            MISSING="",
        )
        self.devices = self.root / "devices"
        self.devices.write_text(json.dumps({"result": {"devices": [device()]}}))
        self.manifest = self.root / "project"
        self.manifest.write_text(json.dumps(project()))
        self.command = self.checkout("one")

    def checkout(self, name):
        destination = self.root / name / "Stuff"
        repo = repository_root(__file__)
        for file in (
            WHERE / "install",
            WHERE / "Tools/install.py",
            WHERE / "Tools/audiences.py",
            "Tools/Environments/worktree_cleanup.py",
            "Tools/Environments/device_selection.py",
            "Tools/Apple/xcode.py",
            "Tools/identifiers.py",
            "Tools/repository.py",
            "Tools/process_group.py",
            "Tools/Testing/test_targets.py",
        ):
            (destination / file).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(repo / file, destination / file)
        (destination / ".git").touch()
        (destination / "xcode").write_text(TOOLS)
        (destination / "xcode").chmod(0o755)
        return destination / WHERE / "install"

    def invoke(self, *args, command=None, **env):
        self.events.write_text("")
        return subprocess.run(
            [command or self.command, *args],
            cwd=self.root,
            env={**self.env, **env},
            text=True,
            capture_output=True,
            timeout=15,
            stdin=subprocess.DEVNULL,
        )

    def commands(self):
        return [json.loads(line) for line in self.events.read_text().splitlines()]

    def test_dry_run_reads_each_audience_and_a_private_inventory_without_building(self):
        for name, scheme, bundle in (
            ("Debug", "Dev Scheme", "com.example.debug"),
            ("Beta", "Test Scheme", "com.example.staging"),
            ("Release", "Store Scheme", "com.example.public"),
        ):
            result = self.invoke(
                "--dry-run", "--configuration", name, "--device", PHONE
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            for text in (scheme, bundle, PHONE, "phone"):
                self.assertIn(text, result.stdout)
            commands = self.commands()
            self.assertEqual([c[0] for c in commands], ["sh", "tuist", "list"])
            self.assertFalse(Path(commands[-1][-1]).exists())
            self.assertFalse((self.root / "Library").exists())

    def test_install_then_optional_launch_uses_project_values_and_requested_flags(self):
        # Two phones share the same display name. Only the requested hardware ID
        # distinguishes the install and launch target.
        self.devices.write_text(
            json.dumps({"result": {"devices": [device("other"), device()]}})
        )
        result = self.invoke("--cloudkit", "--device", "PHONE-udid")
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = self.commands()
        self.assertEqual(
            [c[0] for c in commands],
            ["sh", "tuist", "xcode", "xcodebuild", "list", "install", "launch"],
        )
        build = commands[3]
        self.assertIn("Dev Scheme", build)
        self.assertIn("SWIFT_OPTIMIZATION_LEVEL=-O", build)
        self.assertIn(
            "SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) WHERE_CLOUDKIT_VALIDATION",
            build,
        )
        self.assertEqual(
            commands[-2][1:-1],
            ["devicectl", "device", "install", "app", "--device", "phone"],
        )
        self.assertEqual(
            commands[-1][1:],
            [
                "devicectl",
                "device",
                "process",
                "launch",
                "--device",
                "phone",
                "--terminate-existing",
                "com.example.debug",
            ],
        )
        result = self.invoke(
            "--configuration",
            "Beta",
            "--no-optimize",
            "--no-launch",
            "--yes",
            "--device",
            "phone",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        commands = self.commands()
        self.assertEqual(commands[-1][0], "install")
        self.assertIn("Test Scheme", commands[3])
        self.assertFalse(
            any("OPTIMIZATION" in part or "CLOUDKIT" in part for part in commands[3])
        )

    def test_invalid_configuration_missing_team_or_product_stops_the_run(self):
        result = self.invoke("--configuration", "Other")
        self.assertEqual(result.returncode, 1)
        self.assertIn("unsupported Where configuration", result.stderr)
        self.assertFalse(self.commands())
        for env, last, text in (
            ({"TEAM": ""}, "sh", "team"),
            ({"MISSING": "1"}, "xcodebuild", "app not found"),
        ):
            result = self.invoke(**env)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(text, result.stderr)
            self.assertEqual(self.commands()[-1][0], last)

    def test_project_must_match_each_configuration_to_one_visible_app_scheme_and_primary(
        self,
    ):
        for error in (
            "unresolved",
            "conditional",
            "hidden",
            "private",
            "duplicate",
            "duplicate-name",
            "hidden-name",
            "wrong-build",
            "wrong-run",
            "missing",
            "icons",
        ):
            data = project()
            scheme = data["schemes"][0]
            settings = data["targets"][0]["settings"]["configurations"][0]["settings"]
            if error == "unresolved":
                for key in (
                    "WHERE_PRIMARY_APP_ICON_NAME",
                    "ASSETCATALOG_COMPILER_APPICON_NAME",
                ):
                    settings[key] = {"string": {"_0": "$(ICON)"}}
            elif error == "conditional":
                settings["ASSETCATALOG_COMPILER_APPICON_NAME[sdk=iphoneos*]"] = {
                    "string": {"_0": "Another"}
                }
            elif error == "hidden":
                scheme["hidden"] = True
            elif error == "private":
                scheme["shared"] = False
            elif error == "duplicate":
                data["schemes"].append(dict(scheme, name="Another"))
            elif error == "duplicate-name":
                data["schemes"].append(dict(scheme, runAction=None))
            elif error == "hidden-name":
                scheme["name"] = "Café"
                data["schemes"][-1]["name"] = "Cafe\u0301"
            elif error == "wrong-build":
                scheme["buildAction"]["targets"] = [{"targetName": "Other"}]
            elif error == "wrong-run":
                scheme["runAction"]["executable"] = {
                    "executable": {"_0": {"targetName": "Other"}}
                }
            elif error == "missing":
                del settings["PRODUCT_BUNDLE_IDENTIFIER"]
            elif error == "icons":
                settings["WHERE_PRIMARY_APP_ICON_NAME"] = {"string": {"_0": "Wrong"}}
            with self.subTest(error=error):
                self.manifest.write_text(json.dumps(data))
                result = self.invoke()
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual([c[0] for c in self.commands()], ["sh", "tuist"])

    def test_ambiguous_and_malformed_devices_fail_without_install(self):
        for data in (
            "",
            "{",
            '{"result":{"devices":{}}}',
            json.dumps({"result": {"devices": [device(), device("other")]}}),
        ):
            self.devices.write_text(data)
            result = self.invoke("--dry-run")
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(self.commands()[-1][0], "list")
            self.assertNotIn("Traceback", result.stderr)

    def test_each_child_failure_keeps_its_status_and_stops(self):
        for stage in (
            "sh",
            "tuist",
            "xcode",
            "xcodebuild",
            "list",
            "install",
            "launch",
        ):
            with self.subTest(stage=stage):
                result = self.invoke(FAIL=stage)
                self.assertEqual(result.returncode, 38, result.stderr)
                self.assertIn("failed " + stage, result.stderr)
                self.assertEqual(self.commands()[-1][0], stage)

    def test_confirmation_eof_cancels_before_install(self):
        master, slave = pty.openpty()
        try:
            with subprocess.Popen(
                [self.command],
                cwd=self.root,
                env=self.env,
                stdin=slave,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            ) as process:
                os.write(master, b"\x04")
                _, err = process.communicate(timeout=15)
                self.assertNotEqual(process.returncode, 0)
                self.assertIn("cancelled", err)
                self.assertEqual(self.commands()[-1][0], "list")
        finally:
            os.close(slave)
            os.close(master)

    def test_same_named_checkouts_install_their_own_builds(self):
        second = self.checkout("two")
        with subprocess.Popen(
            [self.command],
            cwd=self.root,
            env=dict(self.env, PAUSE="yes"),
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        ) as first:
            try:
                progress = b""
                while b"built\n" not in progress:
                    self.assertTrue(select.select([first.stdout], [], [], 10)[0])
                    block = os.read(first.stdout.fileno(), 4096)
                    self.assertTrue(block)
                    progress += block
                result = self.invoke(command=second)
                self.assertEqual(result.returncode, 0, result.stderr)
            finally:
                _, err = first.communicate("continue\n", timeout=15)
            self.assertEqual(first.returncode, 0, err)
        installs = [Path(c[-1]) for c in self.commands() if c[0] == "install"]
        self.assertEqual(len(set(installs)), 2)
        # Checkout two ran first. The real metadata-based cleaner should
        # find only its app even when the checkout names are identical.
        cleanup = subprocess.run(
            [
                sys.executable,
                "-B",
                "-E",
                "-S",
                "-m",
                "Tools.Environments.worktree_cleanup",
                "--cleanup",
            ],
            cwd=self.root / "two/Stuff",
            env=self.env,
            text=True,
            capture_output=True,
            timeout=15,
        )
        self.assertEqual(cleanup.returncode, 0, cleanup.stderr)
        self.assertFalse(installs[0].exists())
        self.assertTrue(installs[1].is_dir())
