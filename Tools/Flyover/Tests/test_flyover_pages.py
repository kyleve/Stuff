"""Release selection, build isolation and the shared Pages budget."""

import hashlib
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_manifest import validate_artifact
from Tools.Flyover.flyover_pages import fetch, main
from Tools.Flyover.flyover_render import version_images
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA, make_archive
from Tools.Flyover.Tests.Support.flyover_release_fixtures import (
    ReleaseStore,
    WHERE,
    REVIEW,
)
from Tools.Flyover.Tests.Support.flyover_test_support import (
    create_flyover_artifact,
    png_fixture,
    write_viewer,
)


class FlyoverPagesTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.output = self.root / "pages"
        (self.output / "apps").mkdir(parents=True)
        (self.output / "apps/index.html").write_text("installer")
        self.records = self.root / "records"
        self.source = self.root / "input"
        self.github = ReleaseStore()

    def build(self, apps):
        result = self.root / "github-output"
        with (
            patch.dict(os.environ, GITHUB_OUTPUT=str(result)),
            patch("Tools.Flyover.flyover_apps.load_apps", return_value=apps),
            patch("Tools.Flyover.flyover_render.build_shell", write_viewer),
        ):
            fetch(self.source, self.github)
            main(
                [
                    "include",
                    "--input",
                    str(self.source),
                    "--output",
                    str(self.output),
                    "--records",
                    str(self.records),
                ]
            )
        outputs = dict(line.split("=", 1) for line in result.read_text().splitlines())
        captures = json.loads(outputs["captures"])
        self.assertEqual(outputs["has-captures"], json.dumps(any(captures.values())))
        return captures

    def add(self, capture, **kwargs):
        archive = make_archive(self.root / capture.tag, capture)
        return self.github.add(capture, archive.read_bytes(), **kwargs)

    def test_first_deploy_ignores_old_bundles_and_drafts(self):
        self.add(Capture("where", SHA), published=None)
        self.github.rows[21] = {"tag_name": "flyover-atlas-345-1"}
        self.assertEqual(self.build([WHERE, REVIEW]), {"where": None, "mrreview": None})
        index = (self.output / "flyover/index.html").read_text()
        self.assertIn("No published atlases yet", index)
        self.assertIn("../apps/", index)
        self.assertEqual(list(self.records.iterdir()), [])

    def test_latest_per_app_can_mix_commits_and_preserves_the_install_site(self):
        old = Capture("where", "f" * 40)
        fresh = Capture("where", "b" * 40)
        retained = Capture("mrreview", SHA)
        self.add(old)
        self.add(fresh)  # Tied publication times use the higher numeric release ID.
        self.add(Capture("where", "c" * 40), published="2026-12-02T12:00:00Z")
        self.add(retained, published="2026-10-10T00:00:00Z")
        self.assertEqual(
            self.build([WHERE, REVIEW]), {"where": fresh.tag, "mrreview": retained.tag}
        )
        index = (self.output / "flyover/index.html").read_text()
        for capture in (fresh, retained):
            self.assertIn(f"./{capture.app_id}/", index)
            manifest = json.loads(
                (self.output / "flyover" / capture.app_id / "manifest.json").read_text()
            )
            self.assertEqual(manifest["build"]["commit"], capture.commit)
            self.assertTrue((self.records / f"{capture.app_id}.json").exists())
        self.assertEqual((self.output / "apps/index.html").read_text(), "installer")
        self.assertEqual(
            set(p.name for p in (self.output / "flyover").iterdir()),
            {"index.html", "where", "mrreview"},
        )

    def test_missing_registration_retires_the_route_even_if_the_release_survives(self):
        self.add(Capture("where", SHA))
        self.assertEqual(self.build([REVIEW]), {"mrreview": None})
        self.assertFalse((self.output / "flyover/where").exists())
        self.assertNotIn("./where/", (self.output / "flyover/index.html").read_text())

    def test_no_fallback_when_the_newest_release_is_damaged(self):
        self.add(Capture("where", SHA))
        newest = Capture("where", "b" * 40)
        row = self.add(newest)
        with patch.dict(self.github.refs, {newest.tag: SHA}):
            with self.assertRaisesRegex(ValueError, "tag"):
                self.build([WHERE])
        self.github.assets[row["assets"][0]["id"]] = b"broken"
        with self.assertRaisesRegex(ValueError, "does not match"):
            with patch.object(self, "source", self.root / "second"):
                self.build([WHERE])
        self.assertFalse((self.output / "flyover").exists())

    def test_combined_size_includes_the_installer(self):
        with (self.output / "apps/large").open("wb") as file:
            file.truncate(1_000_000_000)
        with self.assertRaisesRegex(ValueError, "budget"):
            self.build([WHERE])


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
