from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools.Flyover.Sources import flyover_pages
from Tools.Flyover.Sources.flyover_bundle import pack_bundle
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA, create_bundle
from Tools.Pages.Sources import build
from Tools.Pages.Sources.sites import publication_sites
from Tools.repository import repository_root
from Tools.InstallerKit.Tests.Fixtures.installer_update_fixtures import (
    FEED_URL,
    REPO,
    catalog,
)

ROOT = repository_root(__file__)
EMPTY = {"schemaVersion": 3, "apps": []}
GUIDE = {
    "name": "fixture-guide",
    "pages": "guide/",
    "scripts": {"build": "node build.mjs"},
}


class RegistrationTests(unittest.TestCase):
    def test_only_standalone_workspace_builds_may_publish(self):
        site = {**GUIDE, "path": "Web/Guide"}
        for scripts in (
            {},
            {"build": "npm test"},
            {"build": "npm publish"},
            {"build": "node build.mjs && npm test"},
            {"build": "node build.mjs", "prebuild": "npm test"},
            {"build": "node build.mjs", "postbuild": "npm publish"},
        ):
            with (
                self.subTest(scripts=scripts),
                self.assertRaisesRegex(ValueError, "build script"),
            ):
                publication_sites({"guide": {**site, "scripts": scripts}})

    def test_unsafe_and_overlapping_directories_fail_registration(self):
        site = {**GUIDE, "path": "Web/Guide"}
        for mount in (
            None,
            "",
            "/",
            "/notes/",
            "../notes/",
            "notes/../",
            "notes%2f/",
            "guide/",
            "guide/chapter/",
            "apps/",
            "assets/",
            "manifests/",
            "_astro/",
            "flyover/",
        ):
            with (
                self.subTest(mount=mount),
                self.assertRaisesRegex(ValueError, "directory"),
            ):
                publication_sites(
                    {
                        "guide": site,
                        "other": {**site, "path": "Web/Notes", "pages": mount},
                    }
                )


class PagesBuildTests(unittest.TestCase):
    def setUp(self):
        directory = ROOT / ".build"
        directory.mkdir(exist_ok=True)
        temporary = tempfile.TemporaryDirectory(dir=directory, prefix="Pages ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.output = self.root / "result"
        self.guide = self.root / "Web/Guide"
        self.guide.mkdir(parents=True)
        (self.root / "package.json").write_text(
            json.dumps(
                {"private": True, "workspaces": ["Web/Guide", "Web/SubwayMosaic"]}
            )
        )
        self.editor = self.root / "Web/SubwayMosaic"
        self.editor.mkdir()
        (self.editor / "package.json").write_text(
            json.dumps(
                {
                    **GUIDE,
                    "name": "stuff-subway-mosaic",
                    "pages": "subway-tile/",
                }
            )
        )
        (self.editor / "build.mjs").write_text("""
import { mkdirSync, writeFileSync } from 'node:fs';
const output = process.argv.at(-1);
mkdirSync(output);
writeFileSync(output + '/index.html', 'editor');
""")
        (self.guide / "package.json").write_text(json.dumps(GUIDE))
        (self.guide / "build.mjs").write_text("""
import { mkdirSync, writeFileSync } from 'node:fs';
const [base, url, output, directory] = process.argv.slice(2);
if (base !== '--base-url' || output !== '--output' || process.argv.length !== 6) throw Error('unexpected input');
if (Object.values(process.env).includes('fixture-secret')) throw Error('unexpected credential');
mkdirSync(directory);
writeFileSync(directory + '/guide.css', 'body {}');
writeFileSync(directory + '/index.html', '<link rel="stylesheet" href="' + new URL(url).pathname + 'guide.css">');
""")

    def invoke(self, value=EMPTY, feed=FEED_URL):
        source = self.root / "updates.json"
        source.write_text(json.dumps(value))
        with (
            patch.object(build, "repository_root", return_value=self.root),
            patch.dict(
                os.environ,
                {"GH_TOKEN": "fixture-secret", "OTHER_SECRET": "fixture-secret"},
            ),
            redirect_stdout(io.StringIO()) as stdout,
            redirect_stderr(io.StringIO()) as stderr,
        ):
            status = build.main(
                [
                    "--catalog",
                    str(source),
                    "--repository",
                    REPO,
                    "--feed-url",
                    feed,
                    "--output",
                    str(self.output),
                ]
            )
        return status, stdout.getvalue(), stderr.getvalue()

    def test_help_outside_the_checkout_needs_no_setup(self):
        result = subprocess.run(
            [sys.executable, "-m", "Tools.Pages.Sources.build", "--help"],
            cwd=self.root,
            env={"PYTHONPATH": str(ROOT), "PATH": "/usr/bin:/bin"},
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("--published-catalog", result.stdout)
        self.assertIn("--catalog", result.stdout)

    def test_registered_fourth_site_with_the_installer_editor_and_flyover(self):
        # Use the checkout's real installer and editor without modifying its registration.
        (self.root / "Tools").symlink_to(ROOT / "Tools")
        shutil.copyfile(
            ROOT / "Web/SubwayMosaic/package.json", self.editor / "package.json"
        )
        shutil.copyfile(ROOT / "Web/SubwayMosaic/build.py", self.editor / "build.py")
        for feed, value, prefix in (
            ("https://install.example/updates.json", EMPTY, "/"),
            (FEED_URL, catalog(), "/Stuff/"),
        ):
            with self.subTest(feed=feed):
                self.output = self.root / ("custom" if value == EMPTY else "nested")
                with patch("subprocess.run", wraps=subprocess.run) as run:
                    status, logs, errors = self.invoke(value, feed)
                self.assertEqual(status, 0, errors)
                self.assertEqual(errors, "")
                for name in ("InstallerKit", "stuff-subway-mosaic", "fixture-guide"):
                    self.assertRegex(logs, rf"{name} [0-9]+\.[0-9]+s")
                self.assertEqual(len(run.call_args_list), 3)
                for call in run.call_args_list:
                    self.assertNotIn("fixture-secret", call.kwargs["env"].values())
                self.assertEqual(
                    json.loads((self.output / "updates.json").read_text()), value
                )
                editor = (self.output / "subway-tile/index.html").read_text()
                self.assertIn(f'href="{prefix}subway-tile/tile.svg"', editor)
                self.assertTrue((self.output / "subway-tile/tile.svg").is_file())
                self.assertIn(
                    f'href="{prefix}guide/guide.css"',
                    (self.output / "guide/index.html").read_text(),
                )
                self.assertTrue((self.output / "guide/guide.css").is_file())
                self.assertFalse((self.output / "flyover").exists())
                if value == EMPTY:
                    with patch("subprocess.check_output", return_value="[[]]"):
                        self.assertIsNone(flyover_pages.compose(self.output, REPO))
                    self.assertIn(
                        "No published", (self.output / "flyover/index.html").read_text()
                    )
                else:
                    self.assertTrue(
                        (self.output / "manifests/where/main/2-1.plist").is_file()
                    )
                    self.compose_published_atlas()
                self.assertTrue((self.output / "guide/index.html").is_file())

    def compose_published_atlas(self):
        archive = self.root / "atlases.zip"
        pack_bundle(create_bundle(self.root / "bundle", ("where",)), archive, SHA)
        release = {
            "tag_name": "flyover-atlas-14-2",
            "target_commitish": SHA,
            "draft": False,
            "assets": [
                {
                    "name": archive.name,
                    "size": archive.stat().st_size,
                    "digest": "sha256:"
                    + hashlib.sha256(archive.read_bytes()).hexdigest(),
                }
            ],
        }

        def download(command, **kwargs):
            self.assertEqual(command[:3], ["gh", "release", "download"])
            shutil.copyfile(archive, Path(command[-1]) / archive.name)

        with (
            patch("subprocess.check_output", return_value=json.dumps([[release]])),
            patch("subprocess.run", side_effect=download),
        ):
            self.assertEqual(
                flyover_pages.compose(self.output, REPO), release["tag_name"]
            )
        self.assertTrue((self.output / "flyover/where/index.html").is_file())

    def test_oversized_fourth_site_stops_final_composition(self):
        (self.guide / "build.mjs").write_text("""
import { mkdirSync, writeFileSync, truncateSync } from 'node:fs';
const directory = process.argv.at(-1);
mkdirSync(directory);
writeFileSync(directory + '/index.html', 'guide');
writeFileSync(directory + '/payload.bin', '');
truncateSync(directory + '/payload.bin', 999999999);
""")
        status, _, errors = self.invoke()
        self.assertEqual(status, 0, errors)
        with (
            patch("subprocess.check_output", return_value="[[]]"),
            self.assertRaisesRegex(ValueError, "1 GB"),
        ):
            flyover_pages.compose(self.output, REPO)

    def test_removing_the_registered_editor_fails_before_assembly(self):
        (self.root / "package.json").write_text(
            json.dumps({"workspaces": ["Web/Guide"]})
        )
        with patch.object(build, "render_site") as render:
            status, _, errors = self.invoke()
            self.assertEqual(status, 1)
            self.assertIn("subway-tile/", errors)
            render.assert_not_called()
        self.assertFalse(self.output.exists())

    def test_linked_metadata_or_script_stops_before_any_build(self):
        for name in ("package.json", "build.mjs"):
            with self.subTest(name=name):
                path = self.guide / name
                destination = self.root / ("linked-" + name)
                path.rename(destination)
                path.symlink_to(destination)
                with patch.object(build, "render_site") as render:
                    status, _, errors = self.invoke()
                    self.assertEqual(status, 1)
                    self.assertIn("workspace input", errors)
                    render.assert_not_called()
                self.assertFalse(self.output.exists())
                destination.replace(path)

    def test_an_existing_destination_is_preserved_before_and_during_assembly(self):
        self.output.symlink_to(self.root / "missing")
        with patch.object(build, "render_site") as render:
            status, _, errors = self.invoke()
            self.assertEqual(status, 1)
            self.assertIn("must not exist", errors)
            render.assert_not_called()
        self.assertTrue(self.output.is_symlink())
        self.output.unlink()

        def replace_destination(root, name, url, private):
            private.mkdir()
            (private / "index.html").write_text(name)
            self.output.mkdir(exist_ok=True)
            (self.output / "prior").write_text("preserved")

        with (
            patch.object(
                build,
                "render_site",
                return_value={"apps/index.html": b"app", "updates.json": b"{}"},
            ),
            patch.object(build, "build_workspace", side_effect=replace_destination),
        ):
            status, _, errors = self.invoke()
        self.assertEqual(status, 1)
        self.assertIn("must not exist", errors)
        self.assertEqual((self.output / "prior").read_text(), "preserved")
        self.assertFalse((self.output / "apps").exists())

    def test_unsafe_output_or_process_failure_discards_every_contribution(self):
        for script, expected in (
            ("symlinkSync('.', dir)", "unlinked site"),
            ("mkdirSync(dir); symlinkSync('.', dir + '/folder')", "Linked"),
            ("mkdirSync(dir); symlinkSync('missing', dir + '/index.html')", "Linked"),
            ("mkdirSync(dir); linkSync('package.json', dir + '/index.html')", "Linked"),
            ("mkdirSync(dir); writeFileSync(dir + '/%2e%2e', 'x')", "Unsafe"),
            (
                "mkdirSync(dir); writeFileSync(dir + '/index.html', 'x'); process.exit(23)",
                "exit 23",
            ),
        ):
            with self.subTest(script=script):
                (self.guide / "build.mjs").write_text(
                    """
import { mkdirSync, writeFileSync, symlinkSync, linkSync } from 'node:fs';
const dir = process.argv.at(-1);
"""
                    + script
                )
                with patch.object(
                    build,
                    "render_site",
                    return_value={"apps/index.html": b"app", "updates.json": b"{}"},
                ):
                    status, logs, errors = self.invoke()
                self.assertEqual(status, 1)
                self.assertEqual(logs, "")
                self.assertIn(expected, errors)
                self.assertFalse(self.output.exists())
                self.assertEqual(list(self.root.glob("static-site-*")), [])

    def test_missing_or_misplaced_local_assets_abort_an_otherwise_successful_build(
        self,
    ):
        for asset in (
            '<script src="/Stuff/guide/missing.js"></script>',
            '<link rel="stylesheet" href="./missing.css?v=1">',
            '<img src="/guide/icon.svg">',
            '<img src="https://fixture.github.io/Stuff/guide/missing.png">',
            '<source srcset="icon.svg 1x, missing.svg 2x">',
        ):

            def render(root, name, url, output):
                output.mkdir()
                (output / "icon.svg").write_text("<svg/>")
                (output / "index.html").write_text(asset)

            with (
                self.subTest(asset=asset),
                patch.object(
                    build,
                    "render_site",
                    return_value={"apps/index.html": b"app", "updates.json": b"{}"},
                ),
                patch.object(build, "build_workspace", side_effect=render),
            ):
                status, _, errors = self.invoke()
                self.assertEqual(status, 1)
                self.assertIn("Missing or misplaced asset", errors)
                self.assertFalse(self.output.exists())

    def test_nested_pages_resolve_relative_assets_and_allow_external_links(self):
        def render(root, name, url, output):
            (output / "chapter").mkdir(parents=True)
            (output / "index.html").write_text('<a href="/Stuff/apps/">Apps</a>')
            (output / "icon.svg").write_text("<svg/>")
            (output / "chapter/index.html").write_text("""
<img src="../icon.svg?v=1#symbol" srcset="data:image/png;base64,AAA 1x, ../icon.svg 2x">
<link rel="stylesheet" href="https://cdn.example/site.css">
<script src="//assets.example/loader.js"></script>
""")

        with (
            patch.object(
                build,
                "render_site",
                return_value={"apps/index.html": b"app", "updates.json": b"{}"},
            ),
            patch.object(build, "build_workspace", side_effect=render),
        ):
            status, _, errors = self.invoke()
        self.assertEqual(status, 0, errors)
        self.assertTrue((self.output / "guide/chapter/index.html").exists())

    def test_missing_installer_stylesheet_stops_before_any_workspace(self):
        files = {
            "apps/index.html": b'<link rel="stylesheet" href="/Stuff/_astro/missing.css">',
            "updates.json": b"{}",
        }
        with (
            patch.object(build, "render_site", return_value=files),
            patch.object(build, "build_workspace") as render,
        ):
            status, _, errors = self.invoke()
        self.assertEqual(status, 1)
        self.assertIn("missing.css", errors)
        self.assertFalse(self.output.exists())
        render.assert_not_called()

    def test_installer_collision_is_detected_before_running_the_workspace(self):
        with (
            patch.object(
                build,
                "render_site",
                return_value={
                    "apps/index.html": b"app",
                    "updates.json": b"{}",
                    "guide/index.html": b"existing",
                },
            ),
            patch.object(build, "build_workspace") as render,
        ):
            status, _, errors = self.invoke()
        self.assertEqual(status, 1)
        self.assertIn("Conflicting", errors)
        self.assertFalse(self.output.exists())
        render.assert_not_called()
