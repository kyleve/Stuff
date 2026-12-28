"""Portable attribution policy and public command behavior."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Apple.Shared.CreditKit.Tools.attribution import check_report
from Tools.repository import repository_root


class AttributionTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.config = self.root / "config.json"
        self.report = self.root / "credits.json"
        self.binary = {
            "type": "shippedBinaryPackages",
            "identities": ["updates"],
            "resolved": "pins.json",
        }
        pins = Path(__file__).resolve().parents[1] / "Fixtures/BinaryPins.json"
        self.pins = json.loads(pins.read_bytes())["pins"]
        self.configure(self.binary)

    def configure(self, *sources):
        (self.root / "pins.json").write_text(json.dumps({"pins": self.pins}))
        self.config.write_text(
            json.dumps({"output": self.report.name, "sources": sources})
        )

    def test_rejects_invalid_sources_before_reading_notices(self):
        for source, error in (
            ({"type": "imaginary"}, "unknown source type"),
            ({"type": "agentSkills", "kind": "developmentTool"}, "manifest"),
            (
                {"type": "developmentTools", "kind": "tool", "manifest": "tools.json"},
                "unknown kind",
            ),
            ({**self.binary, "identities": ["missing"]}, "linked but unresolved"),
        ):
            with self.subTest(source=source), self.assertRaisesRegex(ValueError, error):
                self.configure(source)
                check_report(self.root, self.config.name)
        self.pins.append(self.pins[0])
        self.configure(self.binary)
        with self.assertRaisesRegex(ValueError, "ambiguous pin"):
            check_report(self.root, self.config.name)

    def test_offline_check_requires_ordered_fields_and_readable_notices(self):
        (self.root / "tools.json").write_text(
            json.dumps({"Compiler": {"repo": "example/Compiler", "ref": "b" * 40}})
        )
        tools = {
            "type": "developmentTools",
            "manifest": "tools.json",
            "kind": "developmentTool",
        }
        self.configure(self.binary, tools)
        notice = {"name": "MIT", "text": "notice"}
        binary = {
            "name": "Updates",
            "kind": "library",
            "version": "1.2.3",
            "homepageURL": "https://github.com/example/Updates",
            "license": notice,
        }
        tool = {
            "name": "Compiler",
            "kind": "developmentTool",
            "version": "b" * 12,
            "homepageURL": "https://github.com/example/Compiler",
            "license": notice,
        }

        def check(*rows):
            self.report.write_text(json.dumps({"credits": rows}))
            check_report(self.root, self.config.name)

        check(binary, tool)
        for field in ("name", "kind", "version", "homepageURL"):
            with self.subTest(field=field), self.assertRaisesRegex(ValueError, "stale"):
                check({**binary, field: tool[field]}, tool)
        with self.assertRaisesRegex(ValueError, "stale"):
            check(tool, binary)
        for invalid in ({"name": "MIT", "text": " "}, {"text": "notice"}):
            with self.assertRaisesRegex(ValueError, "notice for Updates"):
                check({**binary, "license": invalid}, tool)
        self.configure(self.binary, self.binary)
        with self.assertRaisesRegex(ValueError, "duplicate credit name"):
            check(binary, binary)

    def prepare_command(self):
        checkout = repository_root(__file__)
        (self.root / ".git").mkdir()
        owner = Path("Apple/Shared/CreditKit/Tools")
        shutil.copytree(
            checkout / owner,
            self.root / owner,
            ignore=shutil.ignore_patterns("Tests", "__pycache__"),
        )
        (self.root / "Tools").mkdir()
        for path in (
            "attribution",
            "Tools/identifiers.py",
            "Tools/json_objects.py",
            "Tools/repository.py",
        ):
            shutil.copy2(checkout / path, self.root / path)
        commands = self.root / "bin"
        commands.mkdir()
        for name, path in (
            ("python3", sys.executable),
            ("dirname", shutil.which("dirname")),
        ):
            (commands / name).symlink_to(path)
        (commands / "Apple.py").write_text("raise AssertionError('foreign checkout')")
        self.commands = commands

    def invoke(self, *args, status=0):
        result = subprocess.run(
            [self.root / "attribution", *args, self.config.name],
            cwd=self.commands,
            env={"PATH": str(self.commands), "PYTHONPATH": str(self.commands)},
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, status, result.stderr)
        return result

    def test_rejects_ambiguous_links_and_stale_pins_before_fetching(self):
        self.prepare_command()
        self.configure(
            {
                "type": "swiftPackageManager",
                "manifest": "Package.swift",
                "resolved": "pins.json",
                "shippedFrom": ["App"],
            }
        )
        (self.root / "Package.swift").touch()
        self.assertIn("swift", self.invoke(status=1).stderr)
        swift = self.commands / "swift"
        remote = {
            "identity": "updates",
            "location": {
                "remote": [{"urlString": "https://github.com/fork/Updates.git"}]
            },
        }
        for links, message in (
            ([], "shippedFrom"),
            ([{"target": ["Missing", None]}], "unknown targets"),
            ([{"byName": ["Updates", None]}], "explicit .target"),
            ([{"product": ["Updates", "updates", None, None]}], "different repository"),
        ):
            with self.subTest(links=links):
                package = {
                    "dependencies": [{"sourceControl": [remote]}],
                    "targets": [
                        {
                            "name": "App" if links else "Other",
                            "type": "regular",
                            "dependencies": links,
                        }
                    ],
                }
                swift.write_text(f"#!/bin/sh\necho '{json.dumps(package)}'\n")
                swift.chmod(0o755)
                self.assertIn(message, self.invoke(status=1).stderr)

    def test_only_pinned_repositories_can_replace_a_report(self):
        self.prepare_command()
        gh = self.commands / "gh"
        gh.write_text("""#!/bin/sh
echo "$@" >> requests
case "$2" in repos/example/Other/*) exit 42;; esac
printf '%s\\n' '{"content":"YQ0K\\nYgo="}'
""")
        gh.chmod(0o755)

        pin = self.pins[0]
        pin["location"] = "git@github.com:example/Updates.git"
        self.configure(self.binary)
        self.invoke()
        requests = self.root / "requests"
        self.assertEqual(
            requests.read_text(),
            f"api repos/example/Updates/license?ref={pin['state']['revision']}\n",
        )
        generated = self.report.read_bytes()
        self.assertEqual(
            json.loads(generated)["credits"][0]["license"],
            {"name": "See notice", "text": "a\r\nb\n"},
        )
        first = self.root / "first.json"
        first.write_text(
            json.dumps({"output": "first-report.json", "sources": [self.binary]})
        )
        self.configure({**self.binary, "identities": ["other"]})
        error = self.invoke(first.name, status=42).stderr
        self.assertIn("Already written: first-report.json", error)
        self.assertEqual((self.root / "first-report.json").read_bytes(), generated)
        self.assertEqual(self.report.read_bytes(), generated)
        requests.unlink()
        self.configure(self.binary)
        gh.rename(self.root / "disabled")
        self.assertIn("up to date", self.invoke("--check").stdout)
        (self.root / "disabled").rename(gh)
        pin["location"] = "https://github.com/foo/bar?x=y"
        self.configure({**self.binary, "identities": ["other"]}, self.binary)
        self.assertIn("GitHub", self.invoke(status=1).stderr)
        pin["location"] = "https://github.com/example/Updates"
        pin["state"]["revision"] = "abcdef"
        self.configure(self.binary)
        self.assertIn("full Git revision", self.invoke(status=1).stderr)
        self.assertFalse(requests.exists())
        self.assertEqual(self.report.read_bytes(), generated)
