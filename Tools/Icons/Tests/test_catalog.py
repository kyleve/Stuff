"""Use independent manifest examples to probe catalog decisions and rollback."""

from contextlib import redirect_stderr
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.file_transaction import InterruptedAfterCommit, RecoveryError
from Tools.Icons.catalog import Catalog
from Tools.Testing.png_fixture import png_fixture


def snapshot(root):
    return {
        str(path.relative_to(root)): path.read_bytes() if path.is_file() else None
        for path in root.rglob("*")
    }


def resize(command, **kwargs):
    _, flag, pixels, source, output, destination = command
    assert (flag, pixels, output) == ("-Z", "840", "--out")
    destination.write_bytes(png_fixture(840, 840, int("-Dark" in source.name)))


class CatalogTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="catalog ü ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.catalog = Catalog(
            app=self.root / "app",
            previews=self.root / "previews",
            manifest=self.root / "icons.json",
        )
        self.original = {
            "formatVersion": 3,
            "icons": [
                {
                    "id": "classic",
                    "displayName": "Classic",
                    "assetName": "AppIcon",
                    "previewImageName": "AppIconClassic",
                    "extra": {"contrast": "high"},
                },
                {
                    "id": "sea",
                    "displayName": "Pacific",
                    "assetName": "AppIconSea",
                    "previewImageName": "OceanPreview",
                },
            ],
        }
        for icon in self.original["icons"]:
            app = self.catalog.app / (icon["assetName"] + ".appiconset")
            app.mkdir(parents=True)
            name = icon["assetName"] + ".png"
            (app / name).write_bytes(png_fixture(1024, 1024))
            (app / "Contents.json").write_text(
                json.dumps({"images": [{"filename": name}]})
            )
            preview = self.catalog.previews / (icon["previewImageName"] + ".imageset")
            preview.mkdir(parents=True)
            (preview / "previous").write_text("old")
        self.catalog.manifest.write_text(json.dumps(self.original))
        self.sea = self.catalog.app / "AppIconSea.appiconset"
        self.ocean = self.catalog.previews / "OceanPreview.imageset"
        self.image = self.root / "night sky.png"
        self.image.write_bytes(png_fixture(1024, 1024, 1))

    def remove(self, name, *, dry_run=False):
        self.catalog.remove(name, primaries={"AppIcon"}, dry_run=dry_run)

    def test_remove_uses_both_manifest_names_and_preserves_unrelated_metadata(self):
        before = snapshot(self.root)
        self.remove("pACIFIC", dry_run=True)
        self.assertEqual(snapshot(self.root), before)
        self.remove("APPICONsea")
        self.assertFalse(self.sea.exists())
        self.assertFalse(self.ocean.exists())
        self.original["icons"].pop()
        self.assertEqual(json.loads(self.catalog.manifest.read_bytes()), self.original)

    def test_neither_classic_nor_ambiguous_matches_can_be_removed(self):
        self.original["icons"].append(
            {
                "id": "red",
                "displayName": "Sea",
                "assetName": "Red",
                "previewImageName": "Ruby",
            }
        )
        self.catalog.manifest.write_text(json.dumps(self.original))
        before = snapshot(self.root)
        for query, reason in (
            ("Sea", "Ambiguous"),
            ("APPICON", "Classic"),
            ("classic", "Classic"),
            ("unknown", "No icon"),
        ):
            with self.subTest(query=query), self.assertRaisesRegex(ValueError, reason):
                self.remove(query)
        self.assertEqual(snapshot(self.root), before)

    def test_rejects_unsafe_paths_and_ambiguous_fields_before_staging(self):
        for key, value in (
            ("id", "CLASSIC"),
            ("assetName", "appicon"),
            ("previewImageName", "appiconclassic"),
            ("displayName", "cLassic"),
            ("assetName", "../outside"),
            ("previewImageName", "/tmp"),
        ):
            icon = dict(self.original["icons"][1], **{key: value})
            self.catalog.manifest.write_text(
                json.dumps({"icons": [self.original["icons"][0], icon]})
            )
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, key):
                self.catalog.refresh(dry_run=True)

    def test_repeated_manifest_fields_cannot_silently_replace_the_catalog(self):
        self.catalog.manifest.write_text('{"icons": [{"id": "classic"}], "icons": []}')
        before = snapshot(self.root)
        with self.assertRaisesRegex(ValueError, "[Dd]uplicate"):
            self.catalog.refresh(dry_run=False)
        self.assertEqual(snapshot(self.root), before)

    def test_add_preserves_metadata_and_uses_swift_string_identity_for_ids(self):
        with patch("Tools.Icons.catalog.process_group.run", resize):
            self.catalog.add(self.image, identifier="Café", dry_run=False)
        actual = json.loads(self.catalog.manifest.read_bytes())
        self.assertEqual(actual["icons"][-1]["id"], "Café")
        self.assertEqual(actual["icons"][:-1], self.original["icons"])
        self.assertEqual(actual["formatVersion"], 3)
        with self.assertRaisesRegex(ValueError, "Duplicate icon id"):
            self.catalog.add(
                self.image, name="Other", identifier="Cafe\u0301", dry_run=True
            )
        self.remove("CAFE\u0301")
        self.assertEqual(json.loads(self.catalog.manifest.read_bytes()), self.original)

    def test_canonical_ordering_precedes_case_folding_for_combining_letters(self):
        for icon, name in zip(
            self.original["icons"], ("α\u0345\u0301", "α\u0301\u0345")
        ):
            icon["id"] = name
        self.catalog.manifest.write_text(json.dumps(self.original))
        with self.assertRaisesRegex(ValueError, "Duplicate icon id"):
            self.catalog.entries()

    def test_invalid_optional_artwork_cannot_change_the_catalog(self):
        bad = self.root / "bad.png"
        for variant in ("dark", "tinted"):
            for data in (
                b"not a png",
                png_fixture(1024, 1024)[:-12],
                png_fixture(1024, 100),
            ):
                bad.write_bytes(data)
                before = snapshot(self.root)
                with (
                    self.subTest(variant=variant),
                    self.assertRaisesRegex(ValueError, "PNG"),
                ):
                    self.catalog.add(self.image, dry_run=False, **{variant: bad})
                self.assertEqual(snapshot(self.root), before)

    def test_add_dry_run_validates_every_output_without_mutating(self):
        before = snapshot(self.root)
        with patch("Tools.Icons.catalog.process_group.run", resize):
            self.catalog.add(self.image, dry_run=True)

        def wrong_size(command, **kwargs):
            command[-1].write_bytes(png_fixture(1, 1))

        with (
            patch("Tools.Icons.catalog.process_group.run", wrong_size),
            self.assertRaisesRegex(ValueError, "840"),
        ):
            self.catalog.add(self.image, dry_run=True)
        self.assertEqual(snapshot(self.root), before)

    def test_rejects_a_linked_catalog_even_for_a_preview(self):
        original = self.catalog.previews.rename(self.root / "original")
        self.catalog.previews.symlink_to(original)
        before = snapshot(original)
        with self.assertRaises(ValueError):
            self.remove("sea", dry_run=True)
        self.assertEqual(snapshot(original), before)

    def test_failed_staging_write_keeps_every_destination(self):
        before = snapshot(self.root)
        with (
            patch.object(Path, "write_text", side_effect=PermissionError("write")),
            self.assertRaisesRegex(PermissionError, "write"),
        ):
            self.catalog.add(self.image, dry_run=False)
        self.assertEqual(snapshot(self.root), before)

    def test_mid_commit_failure_restores_catalogs_and_manifest(self):
        original = os.rename
        before = snapshot(self.root)

        def fail(source, target):
            if target == self.catalog.manifest and source.parent != self.root:
                raise PermissionError("install manifest")
            original(source, target)

        with (
            patch("os.rename", fail),
            patch("Tools.Icons.catalog.process_group.run", resize),
        ):
            for operation in ("add", "remove"):
                with self.subTest(operation=operation):
                    with self.assertRaisesRegex(PermissionError, "install manifest"):
                        if operation == "add":
                            self.catalog.add(self.image, dry_run=False)
                        else:
                            self.remove("sea")
                    self.assertEqual(snapshot(self.root), before)

    def test_cleanup_interrupt_distinguishes_installed_changes_from_failed_recovery(
        self,
    ):
        rename = os.rename

        def fail(source, destination):
            if destination == self.catalog.manifest:
                raise PermissionError("blocked manifest")
            rename(source, destination)

        for outcome in (InterruptedAfterCommit, RecoveryError):
            with (
                self.subTest(outcome=outcome),
                redirect_stderr(io.StringIO()) as errors,
            ):
                with (
                    patch("os.rename", fail if outcome is RecoveryError else rename),
                    patch("Tools.Icons.catalog.process_group.run", resize),
                    patch("shutil.rmtree", side_effect=KeyboardInterrupt),
                    self.assertRaises(outcome) as caught,
                ):
                    self.catalog.add(self.image, name=outcome.__name__, dry_run=False)
                self.assertIn(".icons-stage-", errors.getvalue())
                if outcome is RecoveryError:
                    self.assertIn("original saved", str(caught.exception))
                else:
                    self.assertIn("Changes installed", str(caught.exception))
                    self.assertEqual(
                        self.catalog.entries()[-1]["displayName"], outcome.__name__
                    )

    def test_refresh_uses_every_preview_name_and_leaves_app_and_index_alone(self):
        dark = self.sea / "Ocean-Dark.png"
        contents = self.sea / "Contents.json"
        data = json.loads(contents.read_bytes())
        data["images"].append(
            {
                "filename": dark.name,
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
            }
        )
        contents.write_text(json.dumps(data))
        dark.write_bytes(png_fixture(1024, 1024, 1))
        before = snapshot(self.root)
        with patch("Tools.Icons.catalog.process_group.run", resize):
            self.catalog.refresh(dry_run=True)
            self.assertEqual(snapshot(self.root), before)
            self.catalog.refresh(dry_run=False)
        after = snapshot(self.root)
        for key in before.keys() | after.keys():
            if not key.startswith("previews/"):
                self.assertEqual(before[key], after[key])
        classic = self.catalog.previews / "AppIconClassic.imageset"
        self.assertEqual(
            (classic / "AppIconClassic.png").read_bytes(), png_fixture(840, 840)
        )
        self.assertEqual(
            (self.ocean / "OceanPreview-Dark.png").read_bytes(),
            png_fixture(840, 840, 1),
        )
        self.assertFalse((self.ocean / "previous").exists())

    def test_unreadable_later_image_preserves_all_previous_previews(self):
        (self.sea / "AppIconSea.png").write_bytes(b"bad")
        before = snapshot(self.root)
        with (
            patch("Tools.Icons.catalog.process_group.run", resize),
            self.assertRaises(ValueError),
        ):
            self.catalog.refresh(dry_run=False)
        self.assertEqual(snapshot(self.root), before)
