import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.InstallerKit.catalog_project import installed_python
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.InstallerKit.Tests.Support.release_catalogs import swift_feed_catalog
from Tools.repository import repository_root
from Tools.Web.astro_site import build_environment
from Tools.Web.site_files import read_tree
from Tools.InstallerKit.Examples.installer_update_fixtures import (
    site_scenarios,
    example_branding,
)
from Tools.InstallerKit.Examples.releases import FEED_URL, REPO


class InstallerSiteDataTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        examples = site_scenarios()
        names = ("preparing", "failed", "rebuilding", "unpublished", "retired")
        catalogs = [examples[name] for name in names]
        with prepared_sites(
            catalogs, REPO, FEED_URL, branding=example_branding(), install=True
        ) as sites:
            cls.outputs = {
                name: (
                    json.loads((site.web / "site.json").read_bytes()),
                    read_tree(site.install),
                )
                for name, site in zip(names, sites)
            }

    def lantern_pr(self, scenario):
        data, install = self.outputs[scenario]
        lantern = next(app for app in data["apps"] if app["id"] == "lantern")
        channel = next(
            channel for channel in lantern["channels"] if channel["name"] == "pr-42"
        )
        return channel, install

    def test_channels_without_an_install_offer_show_the_reason(self):
        for state in ("preparing", "failed", "unpublished", "retired"):
            with self.subTest(state=state):
                channel, install = self.lantern_pr(state)
                expected = {"name": "pr-42", "state": state}
                if state in ("preparing", "failed"):
                    expected["runURL"] = (
                        f"https://github.com/{REPO}/actions/runs/3/attempts/1"
                    )
                self.assertEqual(channel, expected)
                self.assertFalse(
                    any(path.startswith("manifests/lantern/pr-42/") for path in install)
                )

    def test_rebuilding_keeps_the_previous_build_installable(self):
        channel, install = self.lantern_pr("rebuilding")
        self.assertEqual(channel["state"], "active")
        self.assertEqual(channel["buildStatus"]["state"], "preparing")
        self.assertIn("manifests/lantern/pr-42/2-1.plist", install)


class FeedCompatibilityTests(unittest.TestCase):
    def test_public_feed_matches_the_reviewed_example_bundled_with_swift_tests(self):
        fixture = (
            repository_root(__file__)
            / "Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json"
        )
        with prepared_sites(
            [swift_feed_catalog()], REPO, FEED_URL, branding=None, install=True
        ) as (site,):
            self.assertEqual(
                (site.install / "updates.json").read_bytes(), fixture.read_bytes()
            )

    def test_a_duplicate_commit_in_an_older_release_prevents_both_outputs(self):
        value = swift_feed_catalog()
        example = next(app for app in value["apps"] if app["id"] == "example")
        main = next(
            channel for channel in example["channels"] if channel["name"] == "main"
        )
        self.assertGreater(len(main["releases"]), 1)
        commits = main["releases"][-1]["commits"]
        commits.append(dict(commits[0]))

        with tempfile.TemporaryDirectory() as temporary, installed_python() as python:
            root = Path(temporary)
            catalogs = root / "catalogs.json"
            catalogs.write_text(json.dumps([swift_feed_catalog(), value]))
            command = [
                python,
                "-I",
                "-m",
                "installer_catalog",
                "--catalogs",
                catalogs,
                "--repository",
                REPO,
                "--feed-url",
                FEED_URL,
                "--artwork-root",
                root,
                "--web",
                root / "web",
            ]
            for outputs in ([], ["--install", root / "install"]):
                with self.subTest(outputs=outputs):
                    result = subprocess.run(
                        [*command, *outputs],
                        cwd=root,
                        env=build_environment(),
                        capture_output=True,
                        text=True,
                    )
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("Duplicate commit", result.stderr)
                    self.assertFalse((root / "install").exists())
                    self.assertFalse((root / "web").exists())
