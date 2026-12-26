import json
from pathlib import Path
import stat
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from Tools.Flyover.flyover_bundle import Capture, pack_capture, unpack_capture
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA
from Tools.Flyover.Tests.Support.flyover_test_support import write_capture


class FlyoverBundleTests(unittest.TestCase):
    def test_only_complete_daily_captures_can_be_packed(self):
        for change in (
            "sha",
            "dirty",
            "app",
            "extra",
            "missing-thumbnail",
            "undeclared",
            "one-profile",
        ):
            with (
                self.subTest(change=change),
                tempfile.TemporaryDirectory() as temporary,
            ):
                root = Path(temporary)
                source = root / "recording"
                manifest = write_capture(
                    source,
                    commit=SHA,
                    profiles=("phone-light",)
                    if change == "one-profile"
                    else ("phone-light", "phone-dark"),
                )
                if change == "sha":
                    manifest["build"]["commit"] = "b" * 40
                elif change == "dirty":
                    manifest["build"]["dirty"] = True
                elif change == "app":
                    manifest["application"]["id"] = "other"
                elif change == "extra":
                    (source / "index.html").write_text("not public")
                elif change in ("missing-thumbnail", "undeclared"):
                    image = manifest["images"][0]
                    (source / image["thumbnailRelativePath"]).unlink()
                    if change == "undeclared":
                        for field in (
                            "thumbnailRelativePath",
                            "thumbnailPixelWidth",
                            "thumbnailPixelHeight",
                        ):
                            del image[field]
                (source / "manifest.json").write_text(json.dumps(manifest))
                with self.assertRaises(ValueError):
                    pack_capture(source, root / "result.zip", Capture("where", SHA))

    def test_zip_paths_links_duplicates_and_size_are_rejected_before_extraction(self):
        for name in (
            "../escape",
            "/absolute",
            "one/../escape",
            "one\\escape",
            "one//escape",
            "link",
            "duplicate",
            "large",
            "expanded",
        ):
            with self.subTest(name=name), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                archive = root / "bad.zip"
                with zipfile.ZipFile(archive, "w") as output:
                    info = zipfile.ZipInfo(name)
                    if name == "link":
                        info.external_attr = (stat.S_IFLNK | 0o777) << 16
                    if name == "expanded":
                        output.writestr(
                            info, b"0" * 1500, compress_type=zipfile.ZIP_DEFLATED
                        )
                    else:
                        output.writestr(info, b"123")
                    if name == "duplicate":
                        with self.assertWarnsRegex(
                            UserWarning, "^Duplicate name: 'duplicate'$"
                        ):
                            output.writestr(name, b"123")
                destination = root / "destination"
                destination.mkdir()
                with patch(
                    "Tools.Flyover.flyover_bundle.MAX_BYTES",
                    2 if name == "large" else 1000,
                ):
                    with archive.open("rb") as stream, self.assertRaises(ValueError):
                        unpack_capture(
                            stream, destination, Capture("where", SHA), expected=None
                        )
                self.assertEqual(list(destination.iterdir()), [])

    def test_file_budget_fails_before_writing(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            write_capture(root / "recording", commit=SHA)
            with (
                patch("Tools.Flyover.flyover_bundle.MAX_FILES", 1),
                self.assertRaises(ValueError),
            ):
                pack_capture(
                    root / "recording", root / "capture.zip", Capture("where", SHA)
                )
            self.assertFalse((root / "capture.zip").exists())
