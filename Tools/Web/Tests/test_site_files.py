"""Check paths and publication of a complete static directory."""

from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Web.site_files import join_files, read_tree, write_site


class SiteFilesTests(unittest.TestCase):
    def test_unsafe_or_overlapping_names_cannot_replace_other_outputs(self):
        for name in (
            "",
            "/app",
            "a//b",
            "a/../b",
            "./a",
            "a\\b",
            "apps",
            "apps/index.html",
            "Apps/Index.html",
            "Apps/another.html",
            "apps/index.html/data",
        ):
            first = {"apps/index.html": b"html"}
            second = {name: b"replacement"}
            for groups in ((first, second), (second, first)):
                with self.subTest(name=name), self.assertRaises(ValueError):
                    join_files(*groups)

    def test_output_symlinks_are_never_followed(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "linked").symlink_to(root)
            with self.assertRaisesRegex(ValueError, "Linked output"):
                read_tree(root)

    def test_failed_file_write_leaves_no_partial_deployment_and_preserves_existing_site(
        self,
    ):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "site"
            with (
                patch.object(Path, "write_bytes", side_effect=OSError("disk full")),
                self.assertRaises(OSError),
            ):
                write_site({"updates.json": b"{}"}, output)
            self.assertEqual(list(Path(temporary).iterdir()), [])
            output.mkdir()
            (output / "index.html").write_text("existing")
            with self.assertRaisesRegex(ValueError, "must not exist"):
                write_site({"index.html": b"replacement"}, output)
            self.assertEqual((output / "index.html").read_text(), "existing")
