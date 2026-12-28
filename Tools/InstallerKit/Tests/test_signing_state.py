"""Recovery after partial setup and changes to files owned by the job."""

import json
import os
from pathlib import Path
import shutil
import tempfile
import unittest

from Tools.InstallerKit.signing_state import MARKER, SigningError, SigningState


class SigningStateTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="archive ü ")
        self.addCleanup(temporary.cleanup)
        self.runner = Path(temporary.name)
        self.directory = self.runner / "installer-signing-job"
        self.profiles = self.runner / "Provisioning Profiles"
        self.profile = (
            self.profiles / "1A111111-1111-1111-1111-111111111111.mobileprovision"
        )
        self.marker = self.directory / MARKER
        self.calls = []
        self.fail_on = None
        self.previous = b'"/original/login keychain-db"\n"/second"\n'
        self.state = SigningState(
            self.runner, self.directory, self.profiles, self.security
        )

    def security(self, action, *args):
        self.calls.append((action, *args))
        if action == self.fail_on:
            raise SigningError("Injected failure")
        if action == "create-keychain":
            args[-1].touch()
        if action == "delete-keychain":
            args[-1].unlink()
        return self.previous

    def test_read_failure_or_bad_paths_cannot_change_keychains(self):
        self.fail_on = "list-keychains"
        with self.assertRaises(SigningError):
            self.state.prepare("key")
        self.fail_on = None
        for malformed in (b'"relative path"', b'"/first""/second"'):
            self.previous = malformed
            with self.assertRaises(SigningError):
                self.state.prepare("key")
        self.state.cleanup()
        self.assertEqual(self.calls, [("list-keychains", "-d", "user")] * 3)
        self.assertFalse(self.directory.exists())
        self.assertFalse(self.profiles.exists())

    def test_failed_restore_still_deletes_owned_files_and_can_retry(self):
        self.state.prepare("key")
        self.profile.touch()
        self.fail_on = "list-keychains"
        with self.assertRaisesRegex(SigningError, "restore search list"):
            self.state.cleanup()
        self.assertEqual(list(self.directory.iterdir()), [self.marker])
        self.assertEqual(list(self.profiles.iterdir()), [])
        self.fail_on = None
        self.state.cleanup()
        self.assertEqual(
            self.calls[-1],
            (
                "list-keychains",
                "-d",
                "user",
                "-s",
                "/original/login keychain-db",
                "/second",
            ),
        )
        self.assertFalse(self.directory.exists())

    def test_empty_search_list_is_restored_even_when_claim_is_already_released(self):
        self.previous = b""
        self.state.prepare("key")
        next(self.profiles.iterdir()).unlink()
        self.state.cleanup()
        self.assertIn(("list-keychains", "-d", "user", "-s"), self.calls)
        self.assertFalse(self.directory.exists())

    def test_existing_profiles_and_competing_job_are_preserved(self):
        self.profiles.mkdir()
        self.profile.touch()
        with self.assertRaises(SigningError):
            self.state.prepare("key")
        self.state.cleanup()
        self.assertTrue(self.profile.exists())
        self.assertEqual(self.calls, [])

        self.profile.unlink()
        self.state.prepare("key")
        other = SigningState(
            self.runner,
            self.runner / "installer-signing-other",
            self.profiles,
            self.security,
        )
        self.calls.clear()
        with self.assertRaises(SigningError):
            other.prepare("other")
        other.cleanup()
        self.assertEqual(self.calls, [])
        self.assertTrue(self.marker.exists())
        self.state.cleanup()

    def test_unowned_or_copied_signing_directory_stops_all_cleanup(self):
        self.directory.mkdir()
        with self.assertRaises(SigningError):
            self.state.prepare("key")
        with self.assertRaises(FileNotFoundError):
            self.state.cleanup()
        self.directory.rmdir()
        self.state.prepare("key")
        self.profile.touch()
        self.calls.clear()
        original = self.directory.rename(self.runner / "original")
        shutil.copytree(original, self.directory)
        with self.assertRaises(SigningError):
            self.state.cleanup()
        self.assertEqual(self.calls, [])
        self.assertTrue(self.profile.exists())
        self.assertTrue((self.directory / "repository-key").exists())

    def test_invalid_or_linked_record_blocks_secret_removal(self):
        self.state.prepare("key")
        self.calls.clear()
        contents = self.marker.read_text()
        record = json.loads(contents)
        del record["original"]
        for damaged in (
            json.dumps(record),
            json.dumps(dict(record, original=["/invalid\ud800"])),
            contents[:-1] + ', "original": []}',
        ):
            self.marker.write_text(damaged)
            with self.assertRaises(SigningError):
                self.state.cleanup()
        self.marker.write_text(contents)
        os.link(self.marker, self.runner / "extra-link")
        with self.assertRaisesRegex(SigningError, "linked"):
            self.state.cleanup()
        self.assertEqual(self.calls, [])
        self.assertTrue((self.directory / "keychain-password").is_file())

    def test_replaced_profile_directory_only_blocks_profile_cleanup(self):
        self.state.prepare("key")
        original = self.profiles.rename(self.runner / "original")
        self.profiles.mkdir()
        self.profile.touch()
        with self.assertRaisesRegex(SigningError, "directory changed"):
            self.state.cleanup()
        self.assertTrue(self.profile.exists())
        self.assertEqual(list(self.directory.iterdir()), [self.marker])
        self.profiles.rename(self.runner / "replacement")
        original.rename(self.profiles)
        self.state.cleanup()

    def test_validate_every_profile_before_deleting_any(self):
        self.state.prepare("key")
        claim = next(self.profiles.iterdir())
        self.profile.touch()
        moved = claim.rename(self.runner / "moved")
        with self.assertRaises(SigningError):
            self.state.cleanup()
        self.assertTrue(self.profile.exists())
        self.assertTrue(self.marker.exists())
        moved.rename(claim)
        unexpected = self.profiles / "unexpected"
        unexpected.touch()
        with self.assertRaises(SigningError):
            self.state.cleanup()
        self.assertTrue(self.profile.exists())
        self.assertTrue(unexpected.exists())
        unexpected.unlink()
        link = self.profiles / "22222222-aaaa-1111-1111-111111111111.mobileprovision"
        link.symlink_to(self.marker)
        with self.assertRaises(SigningError):
            self.state.cleanup()
        self.assertTrue(self.profile.exists())
        self.assertTrue(link.is_symlink())
        link.unlink()
        self.state.cleanup()

    def test_only_owned_regular_files_are_removed(self):
        self.state.prepare("key")
        key = self.directory / "repository-key"
        external = key.rename(self.runner / "other")
        key.symlink_to(external)
        unexpected = self.directory / "unknown"
        unexpected.touch()
        with self.assertRaises(SigningError):
            self.state.cleanup()
        self.assertTrue(key.is_symlink())
        self.assertEqual(external.read_text(), "key")
        self.assertFalse((self.directory / "keychain-password").exists())
        key.unlink()
        with self.assertRaises(SigningError):
            self.state.cleanup()
        self.assertTrue(unexpected.exists())
        self.assertTrue(self.marker.exists())
        unexpected.unlink()
        self.state.cleanup()
