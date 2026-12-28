"""Capture inventory, fetch failures and versioned viewer images."""

import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_manifest import validate_artifact
from Tools.Flyover.flyover_pages import fetch
from Tools.Flyover.flyover_render import version_images
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA
from Tools.Flyover.Tests.Support.flyover_release_fixtures import (
    ReleaseStore,
    WHERE,
    REVIEW,
)
from Tools.Testing.png_fixture import png_fixture
from Tools.Flyover.Tests.Support.flyover_test_support import (
    create_flyover_artifact,
)


class FlyoverPagesTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.source = self.root / "input"
        self.github = ReleaseStore()

    def selection(self):
        with patch(
            "Tools.Flyover.flyover_apps.load_apps", return_value=[WHERE, REVIEW]
        ):
            fetch(self.source, self.github)
        return json.loads((self.source / "captures.json").read_bytes())

    def test_first_deploy_ignores_old_bundles_and_drafts(self):
        self.github.add(Capture("where", SHA), b"draft", published=None)
        self.github.rows[21] = {"tag_name": "flyover-atlas-345-1"}
        self.assertEqual(self.selection(), {"where": None, "mrreview": None})

    def test_latest_per_app_uses_publication_time_then_release_id(self):
        self.github.add(Capture("where", "f" * 40), b"old")
        fresh = Capture("where", "b" * 40)
        self.github.add(fresh, b"fresh")
        self.github.add(
            Capture("where", "c" * 40), b"older", published="2026-12-02T12:00:00Z"
        )
        retained = Capture("mrreview", SHA)
        self.github.add(retained, b"quiet", published="2026-10-10T00:00:00Z")
        self.assertEqual(
            self.selection(), {"where": fresh.tag, "mrreview": retained.tag}
        )

    def test_a_damaged_release_leaves_no_selection_or_fallback(self):
        self.github.add(Capture("where", SHA), b"first")
        self.github.add(Capture("mrreview", SHA), b"old")
        newest = Capture("mrreview", "b" * 40)
        row = self.github.add(newest, b"newest")
        with patch.dict(self.github.refs, {newest.tag: SHA}):
            with self.assertRaisesRegex(ValueError, "tag"):
                self.selection()
        self.assertFalse((self.source / "captures.json").exists())
        self.github.assets[row["assets"][0]["id"]] = b"broken"
        self.source = self.root / "second"
        with self.assertRaisesRegex(ValueError, "does not match"):
            self.selection()
        self.assertFalse((self.source / "captures.json").exists())


class ImageVersionTests(unittest.TestCase):
    def test_image_urls_change_with_bytes_and_match_variant_references(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            paths = []
            for index, content in enumerate(
                (png_fixture(value=0), png_fixture(value=1), png_fixture(value=0))
            ):
                atlas = create_flyover_artifact(root / str(index))
                manifest = json.loads((atlas / "manifest.json").read_text())
                original = manifest["images"][0]["relativePath"]
                (atlas / original).write_bytes(content)
                version_images(validate_artifact(atlas))
                manifest = json.loads((atlas / "manifest.json").read_text())
                updated = manifest["images"][0]["relativePath"]
                paths.append(updated)
                self.assertFalse((atlas / original).exists())
                self.assertEqual((atlas / updated).read_bytes(), content)
                self.assertEqual(
                    manifest["screens"][0]["variants"][0]["imagesByProfile"][
                        "phone-light"
                    ],
                    updated,
                )
            self.assertNotEqual(paths[0], paths[1])
            self.assertEqual(paths[0], paths[2])

    def test_versions_smaller_thumbnails_and_preserves_their_dimensions(self):
        with tempfile.TemporaryDirectory() as temporary:
            atlas = create_flyover_artifact(Path(temporary) / "atlas")
            manifest = json.loads((atlas / "manifest.json").read_text())
            manifest["images"][0].update(
                thumbnailRelativePath="images/large.png",
                thumbnailPixelWidth=512,
                thumbnailPixelHeight=1024,
                thumbnailVariants=[
                    {
                        "relativePath": "images/small.png",
                        "pixelWidth": 64,
                        "pixelHeight": 128,
                    }
                ],
            )
            content = png_fixture(64, 128)
            (atlas / "images/large.png").write_bytes(png_fixture(512, 1024))
            (atlas / "images/small.png").write_bytes(content)
            (atlas / "manifest.json").write_text(json.dumps(manifest))
            version_images(validate_artifact(atlas))
            thumbnail = json.loads((atlas / "manifest.json").read_text())["images"][0][
                "thumbnailVariants"
            ][0]
            self.assertEqual(
                thumbnail,
                {
                    "relativePath": f"images/small-{hashlib.sha256(content).hexdigest()}.png",
                    "pixelWidth": 64,
                    "pixelHeight": 128,
                },
            )
            self.assertEqual((atlas / thumbnail["relativePath"]).read_bytes(), content)
            self.assertFalse((atlas / "images/small.png").exists())
