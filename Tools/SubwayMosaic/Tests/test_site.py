"""Exercise Station Type's production command and the files linked from its page."""

from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.SubwayMosaic.site import check_editor, editor_url
from Tools.Web.site_files import read_tree


class StationTypeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.url = "https://xn--fa-hia.example/subway-tile/"
        with tempfile.TemporaryDirectory(prefix="site ü ") as directory:
            output = Path(directory) / "editor"
            subprocess.run(
                [
                    sys.executable,
                    "-B",
                    "-m",
                    "Tools.SubwayMosaic.site",
                    "--site-url",
                    "https://faß.example/subway-tile/",
                    "--output",
                    str(output),
                ],
                check=True,
                capture_output=True,
                text=True,
            )
            cls.files = read_tree(output)

    def test_public_page_and_external_previews_share_the_deployed_url(self):
        html = self.files["index.html"].decode()
        self.assertIn('href="/subway-tile/tile.svg"', html)
        self.assertIn('src="/subway-tile/_astro/', html)
        self.assertTrue(self.files["station-type.jpg"].startswith(b"\xff\xd8\xff"))
        self.assertTrue(
            any(name.startswith("_astro/paint.worker-") for name in self.files)
        )
        self.assert_editor_preview(html, self.url)

    def assert_editor_preview(self, html, url):
        # Link unfurlers read the published head before the editor runs.
        head = html.split("</head>", 1)[0]
        self.assertIn(f'rel="canonical" href="{url}"', head)
        self.assertIn(f'property="og:url" content="{url}"', head)
        self.assertIn('property="og:title" content="Station Type', head)
        self.assertRegex(head, r'property="og:description" content="[^"]+"')
        self.assertIn(f'property="og:image" content="{url}station-type.jpg"', head)
        self.assertIn('name="twitter:card" content="summary_large_image"', head)
        self.assertIn(f'name="twitter:image" content="{url}station-type.jpg"', head)

    def test_missing_local_asset_or_mismatched_site_stops_the_build(self):
        for name in (
            "tile.svg",
            "station-type.jpg",
            next(n for n in self.files if n.endswith(".css")),
        ):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, name):
                check_editor(
                    {n: data for n, data in self.files.items() if n != name}, self.url
                )
        with self.assertRaisesRegex(ValueError, "canonical"):
            check_editor(self.files, "https://example.org/other/")


class EditorURLTests(unittest.TestCase):
    def test_invalid_public_base_is_rejected(self):
        for url in (
            "http://site.test/",
            "https://site.test/subway-tile",
            "https://site.test/../",
            "https://user@site.test/",
            "https://site.test/?q=/",
        ):
            with self.subTest(url=url), self.assertRaises(ValueError):
                editor_url(url)
