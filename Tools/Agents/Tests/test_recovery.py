"""Exercise the real multi-file layout at the failure boundaries that affect retries."""

from contextlib import nullcontext
import json
import os
import shutil
from unittest.mock import patch

from Tools.Agents import installation
from Tools.Agents.skills import InvalidSkill
from Tools.Agents.Tests.Support.checkout import AgentCheckout, skill, write
from Tools.file_transaction import CleanupError, RecoveryError


class RecoveryTests(AgentCheckout):
    def setUp(self):
        super().setUp()
        self.source = self.base / "source"
        skill(self.source, "one", "new")
        self.pin = {"repo": "owner/one", "ref": "old", "path": "one"}
        self.pins(one=self.pin)
        self.entry = skill(self.skills, "one", "old")
        self.ignore = write(self.skills / ".gitignore", "previous")
        self.installer = installation.Installer(self.root, {"one": self.pin})
        fetch = patch.object(
            installation, "checkout", return_value=nullcontext((self.source, "new"))
        )
        fetch.start()
        self.addCleanup(fetch.stop)

    def assert_originals(self):
        self.assertEqual(json.loads(self.manifest.read_text()), {"one": self.pin})
        self.assertEqual(self.ignore.read_text(), "previous")
        self.assertTrue(self.entry.read_text().endswith("old"))
        self.assertEqual(list(self.skills.glob(".skill-stage-*")), [])

    def test_failed_copy_special_file_and_mismatched_name_leave_originals(self):
        with (
            patch("shutil.copy2", side_effect=OSError("out of space")),
            self.assertRaisesRegex(OSError, "out of space"),
        ):
            self.installer.refresh(update=True)
        self.assert_originals()
        special = self.source / "one/pipe"
        os.mkfifo(special)
        with self.assertRaisesRegex(InvalidSkill, "special file"):
            self.installer.refresh(update=True)
        special.unlink()
        self.assert_originals()
        write(
            self.source / "one/SKILL.md", "---\nname: other\ndescription: Test\n---\n"
        )
        with self.assertRaisesRegex(InvalidSkill, "declares"):
            self.installer.refresh(update=True)
        self.assert_originals()

    def test_failure_publishing_ignore_restores_skill_manifest_and_ignore(self):
        rename = os.rename

        def fail(source, target):
            if target == self.ignore and source.name == self.ignore.name:
                raise OSError("ignore busy")
            rename(source, target)

        with patch("os.rename", fail), self.assertRaisesRegex(OSError, "ignore busy"):
            self.installer.refresh(update=True)
        self.assert_originals()

    def test_retry_never_links_checks_or_cleans_an_unrestored_backup(self):
        write(
            self.entry.parent / "CLAUDE.md",
            "<!-- Generated from AGENTS.md — do not edit directly -->\n",
        )
        write(self.entry.parent / "AGENTS.md", "x" * 30000)
        original = {p.name: p.read_bytes() for p in self.entry.parent.iterdir()}
        rename = os.rename

        def fail(source, target):
            if target == self.manifest and source.name == self.manifest.name:
                raise OSError("manifest busy")
            if target == self.entry.parent and ".backup-" in source.name:
                raise OSError("restore failed")
            rename(source, target)

        with patch("os.rename", fail), self.assertRaises(RecoveryError) as caught:
            self.installer.refresh(update=True)
        (backup,) = self.skills.glob(".one.backup-*")
        self.assertIn(str(backup), str(caught.exception))
        self.assertIn("manifest busy", str(caught.exception))
        self.assertIn("restore failed", str(caught.exception))
        self.command()
        self.command("--check")
        self.assertEqual([p.name for p in self.links.iterdir()], ["one"])
        self.assertEqual({p.name: p.read_bytes() for p in backup.iterdir()}, original)

    def test_sync_preserves_recovery_trees_left_by_the_ruby_installer(self):
        copies = []
        for label in ("backup", "rollback"):
            backup = self.skills / f".one.{label}-1234-abcdef012345"
            copies.append(
                write(
                    backup / "CLAUDE.md",
                    "<!-- Generated from AGENTS.md — do not edit directly -->\n",
                )
            )
        before = [p.read_bytes() for p in copies]
        self.command()
        self.command("--check")
        self.assertEqual([p.name for p in self.links.iterdir()], ["one"])
        self.assertEqual([p.read_bytes() for p in copies], before)

    def test_cleanup_failure_reports_the_backup_and_keeps_the_new_pin(self):
        remove = shutil.rmtree

        def fail(path, **kwargs):
            if ".one.backup-" in str(path):
                raise OSError("busy")
            remove(path, **kwargs)

        with patch("shutil.rmtree", fail), self.assertRaises(CleanupError) as caught:
            self.installer.refresh(update=True)
        (backup,) = self.skills.glob(".one.backup-*")
        self.assertIn(str(backup), str(caught.exception))
        self.assertTrue(self.entry.read_text().endswith("new"))
        self.assertTrue((backup / "SKILL.md").read_text().endswith("old"))
        self.assertEqual(json.loads(self.manifest.read_text())["one"]["ref"], "new")
        self.assertIn("/one/", self.ignore.read_text())
