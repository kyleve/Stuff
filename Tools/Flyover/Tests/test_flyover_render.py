"""Exercise the local ZIP handoff without release services or signing credentials."""

import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_directory import write_directory
from Tools.Flyover.flyover_render import render
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA, make_archive
from Tools.Flyover.Tests.Support.flyover_test_support import write_viewer


class FlyoverRenderTests(unittest.TestCase):
    def test_complete_site_versions_the_copy_and_keeps_the_receipt_private(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            archive = make_archive(root, Capture("second-app", SHA))
            original = archive.read_bytes()
            with zipfile.ZipFile(archive) as bundle:
                self.assertEqual(
                    set(bundle.namelist()),
                    {
                        p.relative_to(root / "native").as_posix()
                        for p in (root / "native").rglob("*")
                        if p.is_file()
                    },
                )
            output = root / "sites/second-app"
            with patch("Tools.Flyover.flyover_render.build_shell", write_viewer):
                record = render("second-app", archive.parent, output, viewer="b" * 40)
            self.assertEqual(record["viewer"], "b" * 40)
            self.assertEqual(archive.read_bytes(), original)
            self.assertEqual(record["tag"], "flyover-capture-second-app-" + SHA)
            self.assertEqual(
                record["digest"], "sha256:" + hashlib.sha256(original).hexdigest()
            )
            self.assertEqual(
                set(record["files"]),
                {
                    p.relative_to(output).as_posix()
                    for p in output.rglob("*")
                    if p.is_file()
                },
            )
            self.assertEqual(
                set(p.name for p in output.iterdir()),
                {"manifest.json", "images", "index.html", "assets", "web-assets.json"},
            )
            self.assertEqual(list(output.parent.iterdir()), [output])
            manifest = json.loads((output / "manifest.json").read_text())
            self.assertEqual(manifest["build"]["commit"], SHA)
            for image in manifest["images"]:
                for field in ("relativePath", "thumbnailRelativePath"):
                    path = output / image[field]
                    self.assertIn(
                        hashlib.sha256(path.read_bytes()).hexdigest(), path.name
                    )

    def test_mismatched_handoff_stops_before_building_the_viewer(self):
        for field, wrong in [
            ("tag", Capture("other", SHA).tag),
            ("tag", Capture("where", "b" * 40).tag),
            ("digest", "sha256:" + "0" * 64),
            ("size", 1),
        ]:
            with (
                self.subTest(field=field, wrong=wrong),
                tempfile.TemporaryDirectory() as temporary,
            ):
                root = Path(temporary)
                source = make_archive(root).parent
                receipt = source / "capture.json"
                receipt.write_text(
                    json.dumps({**json.loads(receipt.read_text()), field: wrong})
                )
                with patch("Tools.Flyover.flyover_render.build_shell") as build:
                    with self.assertRaises(ValueError):
                        render("where", source, root / "out", viewer="b" * 40)
                    build.assert_not_called()
                self.assertFalse((root / "out").exists())

    def test_a_missing_script_even_with_a_matching_inventory_fails_the_build(self):
        def broken(staging):
            write_viewer(staging)
            (staging / "assets/app.js").unlink()
            (staging / "web-assets.json").write_text('["assets/styles.css"]')

        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            with patch("Tools.Flyover.flyover_render.build_shell", broken):
                with self.assertRaisesRegex(ValueError, "linked asset"):
                    render(
                        "where",
                        make_archive(root).parent,
                        root / "out",
                        viewer="b" * 40,
                    )
            self.assertFalse((root / "out").exists())

    def test_directory_lists_only_included_sites(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            write_directory(output, {"reviews": "Reviews & <QA>"})
            index = (output / "index.html").read_text()
            self.assertIn('<a href="./reviews/">Reviews &amp; &lt;QA&gt;</a>', index)
            self.assertNotIn("where/", index)
            self.assertIn("../apps/", index)
