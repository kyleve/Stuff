"""Exercise failure paths against fake jobs and ordinary temporary files."""

from contextlib import ExitStack, redirect_stderr
import io
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import Mock, call, patch

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent.parent / "MacUpdates"))
import switch


class SwitchTest(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        folder = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        self.plist = folder / "login.plist"
        self.plist.write_bytes(b"old agent")
        self.destination = folder / "Server.app"
        self.stage = folder / "Stage.app"
        self.stage.mkdir()
        self.home = folder / "library"
        self.home.mkdir()
        self.certificate = self.home / "registration/identity.pem"
        self.certificate.parent.mkdir()
        self.certificate.write_bytes(b"first certificate")
        self.private = self.home / "progress"
        self.private.write_bytes(b"original")
        self.legacy = {"Label": "legacy"}
        self.signed = {"Label": switch.service.SERVER_LABEL}
        self.service = stack.enter_context(patch.object(switch, "service"))
        self.service.SERVER_LABEL = self.signed["Label"]
        self.service.SERVER_APP = self.destination
        self.service.JOB = self.plist
        self.service.installed_job.side_effect = self.installed
        self.service.owns_store.return_value = False
        self.service.storage.return_value = self.home
        stack.enter_context(patch.object(switch.publish, "HOME", folder))
        self.actions = Mock()
        for name in ("stop", "start", "manager", "inventory", "verify"):
            stack.enter_context(patch.object(switch, name, getattr(self.actions, name)))

    def installed(self):
        if self.plist.exists():
            self.assertFalse(self.destination.exists())
            return self.legacy
        self.assertTrue(self.destination.is_dir())
        return self.signed

    def test_rejected_bundle_never_runs(self):
        def validate():
            if self.destination.exists():
                raise ValueError("invalid signature")
            return self.installed()

        self.service.installed_job.side_effect = validate
        with self.assertRaisesRegex(ValueError, "invalid signature"):
            switch.replace_server(self.stage, self.legacy, "same")
        self.actions.manager.assert_not_called()
        self.actions.start.assert_called_once_with(self.legacy)
        self.assertEqual(self.plist.read_bytes(), b"old agent")

    def test_failed_read_restores_job_but_keeps_newer_revocation(self):
        def read(job, api, expected):
            if job == self.signed:
                self.private.write_bytes(b"revoked")
                raise ValueError("unreadable library")

        self.actions.verify.side_effect = read
        with self.assertRaisesRegex(ValueError, "unreadable library"):
            switch.replace_server(self.stage, self.legacy, "same")
        self.actions.manager.assert_called_once_with("--unregister")
        self.assertEqual(
            self.actions.start.call_args_list, [call(self.signed), call(self.legacy)]
        )
        self.assertEqual(self.private.read_bytes(), b"revoked")
        self.assertEqual(
            list(self.home.parent.glob(f"server-backup-*/{switch.BACKUP_RECEIPT}")), []
        )
        self.assertEqual(
            next(
                self.home.parent.glob("server-backup-*/registration/progress")
            ).read_bytes(),
            b"original",
        )

    def test_occupied_owner_lock_blocks_second_start(self):
        self.service.wait_for_owner.side_effect = TimeoutError()
        self.service.owns_store.return_value = True
        with self.assertRaisesRegex(ValueError, "original job"):
            switch.replace_server(self.stage, self.legacy, "same")
        self.actions.start.assert_not_called()
        self.assertTrue(self.plist.exists())

    def test_app_update_keeps_the_previous_bundle(self):
        self.plist.unlink()
        self.destination.mkdir()
        (self.destination / "old").touch()
        switch.replace_server(self.stage, self.signed, "same")
        self.assertFalse((self.destination / "old").exists())
        self.assertEqual(
            len(list(self.home.parent.glob("server-backup-*/previous.bundle/old"))), 1
        )
        self.actions.start.assert_called_once_with(self.signed)

    def install_next(self, version):
        self.private.write_text(version)
        self.stage.mkdir(exist_ok=True)
        (self.stage / "version").write_text(version)
        switch.replace_server(self.stage, self.installed(), "same")
        return next(
            folder
            for folder in self.home.parent.glob("server-backup-*")
            if (folder / "registration/progress").is_file()
            and (folder / "registration/progress").read_text() == version
        )

    def test_rotation_keeps_three_verified_switches_and_excludes_unowned_data(self):
        legacy = self.home.parent / "server-backup-legacy"
        legacy.mkdir()
        (legacy / "manual").touch()
        first = self.install_next("one")
        changed = self.install_next("two")
        (changed / "registration/progress").write_text("private changes")
        unmarked = self.install_next("three")
        (unmarked / switch.BACKUP_RECEIPT).unlink()
        alias = self.home.parent / "server-backup-alias"
        alias.symlink_to(legacy, target_is_directory=True)
        fourth = self.install_next("four")
        fifth = self.install_next("five")
        self.assertTrue(first.exists())
        latest = self.install_next("six")
        self.assertFalse(first.exists())
        for folder in (fourth, fifth, latest):
            self.assertTrue((folder / "previous.bundle/version").is_file())
            self.assertTrue((folder / switch.BACKUP_RECEIPT).is_file())
        self.assertTrue((legacy / "manual").is_file())
        self.assertTrue(alias.is_symlink())
        self.assertTrue(unmarked.is_dir())
        self.assertEqual(
            (changed / "registration/progress").read_text(), "private changes"
        )

    def test_trust_recovery_at_same_path_preserves_the_previous_registration(self):
        previous = self.install_next("previous")
        self.certificate.write_bytes(b"replacement certificate")
        self.assertIsNone(switch.verified_at(previous, self.home))
        current = [self.install_next(name) for name in ("one", "two", "three")]
        self.assertTrue(previous.is_dir())
        self.assertTrue(all(folder.is_dir() for folder in current))
        fourth = self.install_next("four")
        self.assertFalse(current[0].exists())
        self.assertTrue(all(folder.is_dir() for folder in [*current[1:], fourth]))
        self.assertEqual(
            (previous / "registration/registration/identity.pem").read_bytes(),
            b"first certificate",
        )

    def test_missing_or_linked_certificates_cannot_authorize_rotation(self):
        folder = self.install_next("one")
        copied = folder / "registration/registration/identity.pem"
        self.certificate.unlink()
        self.assertIsNone(switch.verified_at(folder, self.home))
        self.certificate.symlink_to(copied)
        self.assertIsNone(switch.verified_at(folder, self.home))
        self.certificate.unlink()
        self.certificate.write_bytes(copied.read_bytes())
        self.assertIsNotNone(switch.verified_at(folder, self.home))
        copied.unlink()
        receipt = folder / switch.BACKUP_RECEIPT
        receipt.unlink()
        for path in (None, self.certificate):
            if path:
                copied.symlink_to(path)
            with redirect_stderr(io.StringIO()):
                switch.rotate_backups(self.home, completed=folder)
            self.assertFalse(receipt.exists())

    def test_pending_or_incomplete_upgrade_does_not_rotate_compatible_backups(self):
        first = self.install_next("one")
        self.install_next("two")
        self.install_next("three")
        release = self.home.parent / "releases" / "pending"
        release.mkdir(parents=True)
        next_backup = release / "server-backup-upgrade"
        next_backup.mkdir(mode=0o700)
        switch.backup(self.signed, next_backup)
        (next_backup / "previous.bundle").mkdir()
        pending = self.home.parent / "pending-switch"
        pending.write_text("pending")
        receipt = release / "release.json"
        receipt.write_text('{"complete":false}')
        switch.rotate_backups(self.home, completed=next_backup)
        self.assertTrue(first.exists())
        receipt.write_text('{"complete":true}')
        switch.rotate_backups(self.home)
        self.assertTrue(first.exists())
        receipt.write_text('{"complete":false}')
        pending.unlink()
        switch.rotate_backups(self.home)
        self.assertTrue(first.exists())
        receipt.write_text('{"complete":true}')
        switch.rotate_backups(self.home)
        self.assertFalse(first.exists())
        self.assertTrue(next_backup.exists())
        self.assertTrue(receipt.exists())

    def test_replaced_or_wrong_installation_receipts_never_authorize_removal(self):
        first = self.install_next("one")
        second = self.install_next("two")
        (first / switch.BACKUP_RECEIPT).write_bytes(
            (second / switch.BACKUP_RECEIPT).read_bytes()
        )
        self.assertIsNone(switch.verified_at(first, self.home))
        other_home = self.home.parent / "second-home"
        (other_home / "registration").mkdir(parents=True)
        (other_home / "registration/identity.pem").write_bytes(
            self.certificate.read_bytes()
        )
        self.assertIsNone(switch.verified_at(second, other_home))
        (second / switch.BACKUP_RECEIPT).write_text("damaged")
        self.assertIsNone(switch.verified_at(second, self.home))

    def test_receipt_failure_does_not_roll_back_a_verified_switch(self):
        output = io.StringIO()
        with (
            patch.object(switch.publish, "replace_file", side_effect=OSError()),
            redirect_stderr(output),
        ):
            folder = self.install_next("one")
        self.assertIn("Backup rotation stopped", output.getvalue())
        self.assertTrue((folder / "previous.plist").exists())
        self.assertEqual((self.destination / "version").read_text(), "one")
        self.actions.start.assert_called_once_with(self.signed)

    def test_unsafe_permissions_leave_the_verified_switch_in_place(self):
        first = self.install_next("one")
        first.chmod(0o755)
        output = io.StringIO()
        with redirect_stderr(output):
            self.install_next("two")
        self.assertIn("Backup rotation stopped", output.getvalue())
        self.assertTrue(first.exists())
        self.assertEqual((self.destination / "version").read_text(), "two")
        self.actions.manager.assert_not_called()
