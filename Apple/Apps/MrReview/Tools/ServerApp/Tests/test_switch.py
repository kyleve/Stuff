"""Exercise failure paths against fake jobs and ordinary temporary files."""

from contextlib import ExitStack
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
