"""Exercise real renames and inject failures at the filesystem boundary."""

import os
from pathlib import Path
import shutil
import signal
import stat
import tempfile
import unittest
from unittest.mock import patch

from Tools.file_transaction import (
    CleanupError,
    InterruptedAfterCommit,
    RecoveryError,
    Remove,
    Replace,
    apply,
)


def file(path, content):
    path.write_text(content)
    return path


class FileTransactionTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="changes ü ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.stage = self.root / "stage"
        self.stage.mkdir()
        self.one = file(self.root / "one", "old one")
        self.two = file(self.root / "two", "old two")
        self.new_one = file(self.stage / "one", "new one")
        self.new_two = file(self.stage / "two", "new two")
        self.changes = [
            Replace(self.one, self.new_one),
            Replace(self.two, self.new_two),
        ]

    def test_directory_links_can_begin_resolving_only_after_installation(self):
        links = self.root / "links"
        links.mkdir()
        file(links / "old", "before")
        payload = self.stage / "links"
        payload.mkdir()
        (payload / "entry").symlink_to("../installed")
        target = self.root / "installed"
        apply(
            [Replace(links, payload), Replace(target, self.new_one), Remove(self.two)],
            dry_run=False,
        )
        self.assertEqual((links / "entry").read_text(), "new one")
        self.assertTrue((links / "entry").is_symlink())
        self.assertFalse((links / "old").exists())
        self.assertFalse(self.two.exists())
        self.assertFalse(list(self.root.glob(".*.backup-*")))

    def test_invalid_later_path_stops_the_whole_set_before_the_first_rename(self):
        link = self.root / "link"
        link.symlink_to(self.two)
        parent = self.root / "parent"
        parent.symlink_to(self.stage)
        (self.stage / "inner").mkdir()
        missing = self.root / "missing"
        for invalid in (
            Remove(self.one),
            Remove(self.new_one),
            Replace(self.two, self.new_one),
            Replace(self.two, self.two),
            Replace(self.two, self.stage),
            Replace(self.stage / "inner", self.stage),
            Replace(missing / "leaf", self.new_two),
            Replace(self.two, missing),
            Replace(link, self.new_two),
            Replace(self.two, link),
            Replace(parent / "inner" / "leaf", self.new_two),
            Replace(self.two, parent / "two"),
        ):
            with self.subTest(invalid=invalid), patch("os.rename") as rename:
                with self.assertRaises((OSError, ValueError)):
                    apply([self.changes[0], invalid], dry_run=False)
                rename.assert_not_called()

    def test_cross_filesystem_staging_is_rejected_even_for_dry_runs(self):
        original = Path.stat

        def other_volume(path, *args, **kwargs):
            result = original(path, *args, **kwargs)
            if path in (self.stage, self.new_two):
                fields = list(result)
                fields[stat.ST_DEV] += 1
                return os.stat_result(fields)
            return result

        with (
            patch.object(Path, "stat", other_volume),
            patch.object(Path, "lstat", other_volume),
            self.assertRaisesRegex(ValueError, "filesystem"),
        ):
            apply([self.changes[-1]], dry_run=True)

    def test_a_failed_install_restores_the_just_moved_original_and_prior_changes(self):
        removed = file(self.root / ("x" * 245), "keep")
        added = self.root / "added"
        changes = [
            Remove(removed),
            Replace(added, file(self.stage / "added", "new")),
            *self.changes,
        ]
        rename = os.rename

        def fail(source, destination):
            if source == blocked:
                raise PermissionError("blocked rename")
            rename(source, destination)

        for blocked in (self.one, self.new_two):
            with self.subTest(blocked=blocked):
                with (
                    patch("os.rename", fail),
                    self.assertRaisesRegex(PermissionError, "blocked rename"),
                ):
                    apply(changes, dry_run=False)
                self.assertEqual(removed.read_text(), "keep")
                self.assertFalse(added.exists())
                self.assertEqual(self.one.read_text(), "old one")
                self.assertEqual(self.two.read_text(), "old two")
                self.assertEqual(self.new_one.read_text(), "new one")
                self.assertEqual(self.new_two.read_text(), "new two")
                self.assertFalse(list(self.root.glob(".*.backup-*")))

    def test_surfaces_apply_and_rollback_failures_together(self):
        removed = file(self.root / ("x" * 245), "keep")
        rename = os.rename

        def fail(source, destination):
            if source == self.new_two:
                raise PermissionError("install two")
            if ".backup-" in source.name and destination in (self.one, self.two):
                raise PermissionError("restore " + destination.name)
            rename(source, destination)

        with patch("os.rename", fail), self.assertRaises(RecoveryError) as caught:
            apply([Remove(removed), *self.changes], dry_run=False)
        shutil.rmtree(self.stage)
        self.assertIn("install two", str(caught.exception))
        for target in (self.one, self.two):
            (backup,) = self.root.glob(f".{target.name}.backup-*")
            self.assertIn("restore " + target.name, str(caught.exception))
            self.assertIn(str(backup), str(caught.exception))
            self.assertEqual(backup.read_text(), "old " + target.name)
        self.assertEqual(self.one.read_text(), "new one")
        self.assertFalse(self.two.exists())
        self.assertEqual(removed.read_text(), "keep")

    def test_cleanup_failure_never_rolls_back_an_already_committed_value(self):
        with (
            patch.object(Path, "unlink", side_effect=PermissionError("busy")),
            self.assertRaises(CleanupError) as caught,
        ):
            apply(self.changes, dry_run=False)
        for target in (self.one, self.two):
            (backup,) = self.root.glob(f".{target.name}.backup-*")
            self.assertIn(str(backup), str(caught.exception))
            self.assertEqual(backup.read_text(), "old " + target.name)
            self.assertEqual(target.read_text(), "new " + target.name)

    def test_a_deep_directory_does_not_stop_cleanup_of_later_backups(self):
        directory = self.root / "folder"
        directory.mkdir()
        with (
            patch("shutil.rmtree", side_effect=RecursionError("too deep")),
            self.assertRaises(CleanupError) as caught,
        ):
            apply([Remove(directory), *self.changes], dry_run=False)
        (backup,) = self.root.glob(".*.backup-*")
        self.assertIn(str(backup), str(caught.exception))
        self.assertTrue(backup.is_dir())
        self.assertEqual(self.two.read_text(), "new two")

    def test_interrupt_between_renames_waits_for_commit_or_restoration(self):
        rename = os.rename

        def interrupt(source, destination):
            if source == self.new_two and reject:
                raise PermissionError("install two")
            rename(source, destination)
            if source == self.two:
                signal.raise_signal(number)

        for number in (signal.SIGINT, signal.SIGTERM):
            for reject in (True, False):
                with self.subTest(number=number, reject=reject):
                    for change in self.changes:
                        file(change.target, "original")
                        file(change.staged, "replacement")
                    previous = signal.getsignal(number)
                    error = PermissionError if reject else InterruptedAfterCommit
                    with (
                        patch("os.rename", interrupt),
                        self.assertRaises(error) as caught,
                    ):
                        apply(self.changes, dry_run=False)
                    if not reject:
                        self.assertEqual(caught.exception.number, number)
                    for target in (self.one, self.two):
                        self.assertEqual(
                            target.read_text(), "original" if reject else "replacement"
                        )
                    self.assertFalse(list(self.root.glob(".*.backup-*")))
                    self.assertEqual(signal.getsignal(number), previous)
