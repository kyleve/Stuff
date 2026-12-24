"""Check the final join independently of Astro or GitHub access."""

from html import escape
import json
from pathlib import Path
import tempfile
import unittest

from Tools.InstallerKit.installer_files import assemble, join_files, read_tree
from Tools.InstallerKit.installer_installation import install_url
from Tools.Tests.Fixtures.installer_update_fixtures import FEED_URL


class InstallerFilesTests(unittest.TestCase):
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

    def test_rendered_links_have_to_resolve_inside_this_product(self):
        install = {"updates.json": b'{"schemaVersion":3,"apps":[]}'}
        for tag in (
            '<a href="/Stuff/apps/missing/">',
            '<link href="/Stuff/_astro/deleted.css">',
            '<img src="/elsewhere/apps/">',
            '<source srcset="/Stuff/assets/missing.png">',
            '<a href="itms-services://?action=download-manifest&amp;url=other">',
        ):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                assemble({"apps/index.html": tag.encode()}, install, FEED_URL)

    def test_join_rejects_private_inputs_and_missing_historical_manifests(self):
        root = FEED_URL.removesuffix("updates.json")
        names = ["manifests/sample/main/2-1.plist", "manifests/sample/main/1-1.plist"]
        releases = [{"manifestURL": root + name} for name in names]
        app = {"channels": [{"active": True, "releases": releases}]}
        feed = json.dumps({"schemaVersion": 3, "apps": [app]}).encode()
        install = {"updates.json": feed, names[0]: b"new", names[1]: b"old"}

        def pages(name):
            action = escape(install_url(root + name))
            return {"apps/index.html": f'<a href="{action}">Install</a>'.encode()}

        rendered = pages(names[0])
        self.assertIn(".nojekyll", assemble(rendered, install, FEED_URL))
        for web, files in (
            (rendered, {"updates.json": feed, names[0]: b"new"}),
            (rendered, {**install, "site.json": b"private"}),
            ({**rendered, "assets/site.json": b"private"}, install),
            ({**rendered, "updates.json": b"replacement"}, install),
            (pages(names[1]), install),
        ):
            with self.subTest(web=web, files=files), self.assertRaises(ValueError):
                assemble(web, files, FEED_URL)
