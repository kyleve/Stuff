"""Stop after real renames and verify the resulting state on disk."""

from contextlib import redirect_stderr
import io
from pathlib import Path
import shutil
import subprocess
from unittest.mock import patch

from Apple.Apps.Where.RegionKit.Tools import bundle, installer
from Apple.Apps.Where.RegionKit.Tools import release_format as fmt
from Apple.Apps.Where.RegionKit.Tools.Tests.Support import fixtures


class InstallationTests(fixtures.Checkout):
    def setUp(self):
        super().setUp()
        self.index = self.resources / "regions.json"
        self.index.write_text("old index")
        (self.resources / "Regions").mkdir()
        (self.resources / "Regions/old").touch()

    def candidate(self):
        self.install_release()
        candidate = self.work / "candidate"
        fixtures.north_america(candidate)
        bundle.build(self.root, candidate, candidate / "resources")
        return candidate

    def interrupt(self, operation, after):
        rename = Path.rename

        def stop(source, destination):
            result = rename(source, destination)
            if source == after or destination == after:
                raise KeyboardInterrupt
            return result

        with self.assertRaises(KeyboardInterrupt), patch.object(Path, "rename", stop):
            operation()

    def test_restart_from_all_saved_files_even_when_the_live_release_is_missing(self):
        candidate = self.candidate()
        expected = fmt.digest(self.release)
        installed = {
            name: fmt.digest(candidate / "resources" / name)
            for name in fmt.BUNDLE_FILES
        }
        (self.release / fmt.REPORT).write_text("old report")
        self.interrupt(lambda: installer.adopt(self.root, candidate), self.release)
        self.assertFalse(self.release.exists())
        shutil.rmtree(candidate)
        (self.tools / "aliases.json").write_text("{")
        before = fmt.digest(self.root)
        for args in (
            ("check",),
            ("generate",),
            ("north-america", "adopt", "missing"),
            ("north-america", "replay", "unknown", "--output", "new"),
        ):
            self.invoke(*args, error="./regions recover")
        self.assertEqual(before, fmt.digest(self.root))

        # Losing one more attempt cannot invalidate the saved files.
        self.interrupt(lambda: installer.recover(self.root), self.index)
        self.assertFalse(self.index.exists())
        shutil.rmtree(self.tools / "bundle")
        results = [
            subprocess.Popen(
                [self.launcher, "recover"],
                cwd=self.work,
                env=self.env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
            for _ in range(2)
        ]
        outputs = []
        for process in results:
            out, err = process.communicate(timeout=30)
            self.assertEqual(process.returncode, 0, err)
            outputs.append(out)
        self.assertEqual(sum("No pending" in out for out in outputs), 1)
        self.assertFalse(self.journal.exists())
        self.assertEqual(fmt.digest(self.release), expected)
        for name, digest in installed.items():
            self.assertEqual(fmt.digest(self.resources / name), digest)

    def test_recovery_validates_even_the_last_saved_file_before_touching_live_data(
        self,
    ):
        self.install_release()
        self.interrupt(
            lambda: installer.generate(self.root), self.resources / "Regions"
        )
        self.assertFalse((self.resources / "Regions").exists())
        geometries = fmt.digest(self.journal / "resources/Regions")
        inventory = self.journal / "inventory.json"
        manifest = inventory.read_bytes()
        inventory.write_bytes(b"{")
        self.invoke("recover", error=str(inventory))
        self.assertFalse((self.resources / "Regions").exists())
        inventory.write_bytes(manifest)
        saved = self.journal / "resources/regions.json"
        original = saved.read_bytes()
        saved.write_bytes(b"bad")
        self.invoke("recover", error="Damaged saved target")
        self.assertFalse((self.resources / "Regions").exists())
        self.assertEqual(self.index.read_text(), "old index")
        saved.write_bytes(original)
        extra = self.journal / "resources/notes"
        extra.write_text("keep")
        self.invoke("recover", error=str(extra))
        self.assertEqual(extra.read_text(), "keep")
        self.assertFalse((self.resources / "Regions").exists())
        extra.unlink()
        # Generation never owns the release, even on retry with broken current inputs.
        (self.release / fmt.REPORT).write_text("independent edit")
        self.invoke("recover")
        self.assertEqual((self.release / fmt.REPORT).read_text(), "independent edit")
        self.assertEqual(self.index.read_bytes(), original)
        self.assertEqual(fmt.digest(self.resources / "Regions"), geometries)

    def test_never_follows_links_to_a_journal_or_an_install_destination(self):
        self.journal.symlink_to(self.work / "missing")
        self.invoke("recover", error=str(self.journal))
        self.invoke("generate", error="./regions recover")
        self.assertTrue(self.journal.is_symlink())
        self.journal.unlink()
        other = self.work / "outside"
        self.resources.rename(other)
        self.resources.symlink_to(other)
        self.invoke("generate", error=str(self.resources))
        self.assertEqual((other / "regions.json").read_text(), "old index")
        self.assertFalse(self.journal.exists())

    def test_changed_geometry_in_the_reviewed_bundle_stops_adoption(self):
        candidate = self.candidate()
        (candidate / "resources/Regions/ca-ON/tracking.twkb").write_bytes(b"damaged")
        with self.assertRaisesRegex(ValueError, "differs"):
            installer.adopt(self.root, candidate)
        self.assertFalse(self.journal.exists())
        self.assertEqual(self.index.read_text(), "old index")

    def test_adoption_uses_the_verified_copy_even_if_the_candidate_changes(self):
        candidate = self.candidate()
        expected = (candidate / fmt.REPORT).read_bytes()
        copy = shutil.copyfile

        def edit_after_copy(source, destination, **kwargs):
            result = copy(source, destination, **kwargs)
            if source == candidate / fmt.REPORT:
                source.write_text("changed after copy")
            return result

        with patch.object(shutil, "copyfile", edit_after_copy):
            installer.adopt(self.root, candidate)
        self.assertNotEqual((candidate / fmt.REPORT).read_bytes(), expected)
        self.assertEqual((self.release / fmt.REPORT).read_bytes(), expected)

    def test_failed_write_restores_prior_install_and_cleanup_failure_cannot_undo_commit(
        self,
    ):
        self.install_release()
        before = fmt.digest(self.resources)
        rename = Path.rename

        def fail_index(source, destination):
            if destination == self.index and source.name == "regions.json":
                raise OSError("disk full")
            return rename(source, destination)

        with (
            patch.object(Path, "rename", fail_index),
            self.assertRaisesRegex(RuntimeError, "disk full"),
        ):
            installer.generate(self.root)
        self.assertEqual(fmt.digest(self.resources), before)
        expected = fmt.digest(self.journal / "resources/Regions")
        warning = io.StringIO()
        with (
            redirect_stderr(warning),
            patch.object(shutil, "rmtree", side_effect=OSError("cleanup interrupted")),
        ):
            installer.recover(self.root)
        self.assertIn("cleanup interrupted", warning.getvalue())
        self.assertFalse(self.journal.exists())
        self.assertEqual(fmt.digest(self.resources / "Regions"), expected)
        self.invoke("check")

    def test_rollback_failure_keeps_the_backup_and_reports_both_failures(self):
        self.install_release()
        rename = Path.rename

        def stop(source, destination):
            if destination == self.index:
                raise OSError(
                    "restore failed"
                    if source.name.startswith("old-")
                    else "install failed"
                )
            return rename(source, destination)

        with (
            patch.object(Path, "rename", stop),
            self.assertRaisesRegex(
                RuntimeError, "install failed.*restore failed"
            ) as error,
        ):
            installer.generate(self.root)
        (backup,) = self.journal.glob("apply-*/old-regions.json")
        self.assertEqual(backup.read_text(), "old index")
        self.assertIn(str(backup), str(error.exception))
        self.invoke("recover")
        self.invoke("check")
