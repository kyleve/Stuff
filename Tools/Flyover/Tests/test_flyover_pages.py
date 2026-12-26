import hashlib
import json
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

from Tools.Flyover.flyover_bundle import pack_bundle
from Tools.Flyover.flyover_pages import compose, latest_release, main
from Tools.Flyover.flyover_render import version_images
from Tools.Flyover.flyover_manifest import validate_artifact
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA, create_bundle
from Tools.Flyover.Tests.Support.flyover_test_support import png_fixture


class FlyoverPagesTests(unittest.TestCase):
    def test_cli_exports_only_successfully_composed_release(self):
        for result in (None, "flyover-atlas-10-1", ValueError("invalid bundle")):
            with (
                self.subTest(result=result),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict(
                    "os.environ",
                    {
                        "GITHUB_REPOSITORY": "owner/repo",
                        "GITHUB_OUTPUT": str(Path(temporary) / "outputs"),
                    },
                ),
                patch("Tools.Flyover.flyover_pages.compose") as compose_mock,
            ):
                destination = Path(temporary) / "outputs"
                destination.write_text("existing=value\n")
                if isinstance(result, Exception):
                    compose_mock.side_effect = result
                    with self.assertRaises(ValueError):
                        main(["--output", temporary])
                else:
                    compose_mock.return_value = result
                    main(["--output", temporary])
                compose_mock.assert_called_once_with(Path(temporary), "owner/repo")
                expected = "existing=value\n"
                if isinstance(result, str):
                    expected += f"release={result}\n"
                self.assertEqual(destination.read_text(), expected)

    def test_image_urls_change_with_bytes_and_match_variant_references(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            paths = []
            for index, content in enumerate(
                (png_fixture(value=0), png_fixture(value=1), png_fixture(value=0))
            ):
                atlas = create_bundle(root / str(index), ("where",)) / "where"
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
            atlas = create_bundle(Path(temporary) / "bundle", ("where",)) / "where"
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

    def test_selects_latest_complete_run_not_latest_edited_release(self):
        releases = [
            {"tag_name": tag, "draft": draft}
            for tag, draft in (
                ("v100", False),
                ("flyover-atlas-10-1", False),
                ("flyover-atlas-9-9", False),
                ("flyover-atlas-11-1", True),
                ("flyover-atlas-10-2", False),
            )
        ]
        self.assertEqual(latest_release(releases)["tag_name"], "flyover-atlas-10-2")
        self.assertIsNone(latest_release([]))

    def test_first_deploy_keeps_installer_and_has_empty_index(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "apps").mkdir()
            (root / "apps/index.html").write_text("installer")
            with patch(
                "Tools.Flyover.flyover_pages.subprocess.check_output",
                return_value="[[]]",
            ):
                self.assertIsNone(compose(root, "owner/repo"))
            self.assertEqual((root / "apps/index.html").read_text(), "installer")
            index = (root / "flyover/index.html").read_text()
            self.assertIn("No published", index)
            self.assertIn('href="../apps/"', index)
            self.assertFalse((root / "index.html").exists())

    def test_compose_validates_digest_and_preserves_installer(self):
        for valid in (True, False):
            with self.subTest(valid=valid), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                source = create_bundle(root / "source", ("where",))
                archive = root / "atlases.zip"
                pack_bundle(source, archive, SHA)
                release = {
                    "tag_name": "flyover-atlas-10-1",
                    "draft": False,
                    "target_commitish": SHA,
                    "assets": [
                        {
                            "name": "atlases.zip",
                            "size": archive.stat().st_size,
                            "digest": "sha256:"
                            + (
                                hashlib.sha256(archive.read_bytes()).hexdigest()
                                if valid
                                else "0" * 64
                            ),
                        }
                    ],
                }
                output = root / "output"
                (output / "apps").mkdir(parents=True)
                (output / "apps/index.html").write_text("installer")

                def download(arguments, **kwargs):
                    shutil.copyfile(archive, Path(arguments[-1]) / "atlases.zip")

                with (
                    patch(
                        "Tools.Flyover.flyover_pages.subprocess.check_output",
                        return_value=json.dumps([[release]]),
                    ),
                    patch(
                        "Tools.Flyover.flyover_pages.subprocess.run",
                        side_effect=download,
                    ),
                ):
                    if valid:
                        self.assertEqual(
                            compose(output, "owner/repo"), "flyover-atlas-10-1"
                        )
                        self.assertTrue((output / "flyover/where/index.html").is_file())
                    else:
                        with self.assertRaisesRegex(ValueError, "digest"):
                            compose(output, "owner/repo")
                        self.assertFalse((output / "flyover").exists())
                self.assertEqual((output / "apps/index.html").read_text(), "installer")
