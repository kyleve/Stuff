"""Archive integrity and destination ownership. No app or real backup is needed."""

import json
import os
from pathlib import Path
import shutil
import stat
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from Apple.Apps.Where.Tools.backup import BackupError, save_backup
from Apple.Apps.Where.Tools.Tests.backup_examples import manifest


class ArchiveTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.folder = self.root / "source"
        self.folder.mkdir()
        self.name = "assets/[1]*?.bin"
        self.data = manifest(assets=[{"filename": self.name}])
        self.write_manifest()
        self.attachment = self.folder / self.name
        self.attachment.parent.mkdir()
        self.attachment.write_bytes(bytes(range(256)) * 513)
        self.output = self.root / "new.zip"

    def write_manifest(self):
        (self.folder / "manifest.json").write_text(json.dumps(self.data))

    def test_current_zip_and_folder_retain_literal_members_and_bytes(self):
        (self.folder / "assets/1a.bin").write_bytes(b"other")
        saved = save_backup(self.folder, self.output, regions=set())
        self.assertEqual(saved.counts["assets"], 1)
        second = self.root / "second.zip"
        save_backup(self.output, second, regions=set())
        for archive in (self.output, second):
            self.assertEqual(stat.S_IMODE(archive.stat().st_mode), 0o600)
            with zipfile.ZipFile(archive) as result:
                self.assertEqual(json.loads(result.read("manifest.json")), self.data)
                self.assertEqual(result.read(self.name), self.attachment.read_bytes())
                self.assertEqual(result.read("assets/1a.bin"), b"other")

    def test_rejects_unsafe_or_missing_references_before_writing(self):
        for name in (
            "absent",
            "manifest.json",
            "../outside",
            "/absolute",
            "assets\\bad",
            "assets/../other",
            "D:secret",
        ):
            with self.subTest(name=name), self.assertRaises(BackupError):
                self.data["assets"][0]["filename"] = name
                self.write_manifest()
                save_backup(self.folder, self.output, regions=set())
        self.assertFalse(self.output.exists())

    def test_archive_entries_cannot_escape_or_collide_on_extraction(self):
        source = self.root / "source.zip"
        link = zipfile.ZipInfo("redirect")
        link.external_attr = (stat.S_IFLNK | 0o777) << 16
        for name in (
            "../outside",
            "/absolute",
            "MANIFEST.json",
            "α\u0301\u0345",
            self.name + "/inside",
            link,
        ):
            with self.subTest(name=name):
                with zipfile.ZipFile(source, "w") as z:
                    z.write(self.folder / "manifest.json", "manifest.json")
                    z.write(self.attachment, self.name)
                    z.writestr("α\u0345\u0301", b"extra")
                    z.writestr(name, b"outside")
                with self.assertRaises(BackupError):
                    save_backup(source, self.output, regions=set())
        self.assertFalse(self.output.exists())

    def test_links_and_output_aliases_leave_source_intact(self):
        alias = self.root / "alias"
        alias.symlink_to(self.folder, target_is_directory=True)
        for path in (
            self.attachment,
            alias / "new.zip",
            self.folder / "assets/out.zip",
        ):
            with self.subTest(path=path), self.assertRaises(BackupError):
                save_backup(self.folder, path, regions=set())
        alternate = self.root / "SOURCE"
        if alternate.exists() and alternate.samefile(self.folder):
            with self.assertRaises(BackupError):
                save_backup(self.folder, alternate / "new.zip", regions=set())
        (self.folder / "out").symlink_to(self.root)
        with self.assertRaises(BackupError):
            save_backup(self.folder, self.output, regions=set())
        self.assertEqual(self.attachment.read_bytes(), bytes(range(256)) * 513)
        self.assertFalse(self.output.exists())

    def test_damage_during_staging_never_installs_a_zip(self):
        def corrupt(source, destination):
            destination.write(source.read()[:-1] + b"x")

        with (
            patch.object(shutil, "copyfileobj", corrupt),
            self.assertRaisesRegex(BackupError, "bytes"),
        ):
            save_backup(self.folder, self.output, regions=set())

        write = zipfile.ZipFile.writestr

        def drop_record(archive, name, data):
            altered = json.loads(data)
            altered["assets"] = []
            write(archive, name, json.dumps(altered))

        with (
            patch.object(zipfile.ZipFile, "writestr", drop_record),
            self.assertRaisesRegex(BackupError, "assets"),
        ):
            save_backup(self.folder, self.output, regions=set())
        self.assertEqual(list(self.root.iterdir()), [self.folder])

    def test_an_attachment_cannot_be_redirected_after_enumeration(self):
        outside = self.root / "outside"
        outside.mkdir()
        (outside / self.attachment.name).write_bytes(b"private")
        write = zipfile.ZipFile.writestr

        def swap(archive, name, data):
            write(archive, name, data)
            self.attachment.parent.rename(self.root / "moved")
            self.attachment.parent.symlink_to(outside)

        with (
            patch.object(zipfile.ZipFile, "writestr", swap),
            self.assertRaises(OSError),
        ):
            save_backup(self.folder, self.output, regions=set())
        self.assertFalse(self.output.exists())

    def test_a_writer_arriving_at_the_last_moment_keeps_its_file(self):
        link = os.link

        def claim_first(stage, destination):
            self.output.write_bytes(b"winner")
            link(stage, destination)

        with (
            patch.object(os, "link", claim_first),
            self.assertRaisesRegex(BackupError, "writer"),
        ):
            save_backup(self.folder, self.output, regions=set())
        self.assertEqual(self.output.read_bytes(), b"winner")
        self.assertEqual(set(self.root.iterdir()), {self.folder, self.output})
