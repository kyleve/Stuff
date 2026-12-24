from copy import deepcopy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.InstallerKit.catalog_project import build_environment, installed_python
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.repository import repository_root
from Tools.InstallerKit.installer_files import read_tree
from Tools.Tests.Fixtures.installer_update_fixtures import (
    catalog,
    multiple_apps,
    site_scenarios,
    FEED_URL,
    REPO,
)


def prepare(value):
    with prepared_sites([value], REPO, FEED_URL, install=True) as (site,):
        return json.loads((site.web / "site.json").read_bytes()), read_tree(
            site.install
        )


class InstallerSiteDataTests(unittest.TestCase):
    def test_public_feed_matches_the_reviewed_example_bundled_with_swift_tests(self):
        fixture = (
            repository_root(__file__)
            / "Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json"
        )
        _, install = prepare(site_scenarios()["full"])
        self.assertEqual(install["updates.json"], fixture.read_bytes())

    def test_a_duplicate_commit_in_an_older_release_prevents_both_outputs(self):
        value = site_scenarios()["full"]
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
            catalogs.write_text(json.dumps([catalog(), value]))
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

    def test_preparing_and_failed_channels_link_the_exact_run_without_install_manifests(
        self,
    ):
        for state in ("preparing", "failed"):
            data, install = prepare(site_scenarios()[state])
            channel = next(app for app in data["apps"] if app["id"] == "where")[
                "channels"
            ][1]
            self.assertEqual(
                channel,
                {
                    "name": "pr-42",
                    "state": state,
                    "runURL": f"https://github.com/{REPO}/actions/runs/3/attempts/1",
                },
            )
            self.assertFalse(
                any(path.startswith("manifests/where/pr-42/") for path in install)
            )

    def test_rebuilding_keeps_the_previous_build_installable_and_legacy_empty_is_not_retired(
        self,
    ):
        data, install = prepare(site_scenarios()["rebuilding"])
        channel = next(app for app in data["apps"] if app["id"] == "where")["channels"][
            1
        ]
        self.assertEqual(channel["state"], "active")
        self.assertEqual(channel["buildStatus"]["state"], "preparing")
        self.assertIn("manifests/where/pr-42/2-1.plist", install)
        unpublished, _ = prepare(site_scenarios()["unpublished"])
        channel = next(app for app in unpublished["apps"] if app["id"] == "where")[
            "channels"
        ][1]
        self.assertEqual(channel, {"name": "pr-42", "state": "unpublished"})

    def test_progress_rejects_untrusted_run_identity_before_constructing_workflow_links(
        self,
    ):
        for invalid in ("../other", 0, True):
            value = site_scenarios()["preparing"]
            value["apps"][0]["channels"][1]["buildStatus"]["id"]["run"] = invalid
            with self.assertRaises(ValueError):
                prepare(value)

    def test_duplicate_out_of_order_or_empty_active_channels_fail(self):
        original = catalog()
        duplicates = deepcopy(original)
        duplicates["apps"][0]["channels"] += duplicates["apps"][0]["channels"]
        unordered = deepcopy(original)
        unordered["apps"][0]["channels"][0]["releases"].reverse()
        empty = deepcopy(original)
        empty["apps"][0]["channels"][0]["releases"] = []
        for value in (duplicates, unordered, empty):
            with self.assertRaises(ValueError):
                prepare(value)

    def test_rejects_app_collisions_and_cross_app_manifest_urls(self):
        duplicate = multiple_apps()
        duplicate["apps"][1]["id"] = "where"
        duplicate_bundle = multiple_apps()
        duplicate_bundle["apps"][1]["bundleIdentifier"] = duplicate_bundle["apps"][0][
            "bundleIdentifier"
        ]
        wrong_manifest = multiple_apps()
        wrong_manifest["apps"][1]["channels"][0]["releases"][0]["manifestURL"] = (
            wrong_manifest["apps"][0]["channels"][0]["releases"][0]["manifestURL"]
        )
        for value in (duplicate, duplicate_bundle, wrong_manifest):
            with self.assertRaises(ValueError):
                prepare(value)

    def test_retired_channel_carries_no_install_action_but_preserves_public_history(
        self,
    ):
        value = catalog()
        value["apps"][0]["channels"][1]["active"] = False
        data, install = prepare(value)
        retired = data["apps"][0]["channels"][1]
        self.assertEqual(retired, {"name": "pr-42", "state": "retired"})
        self.assertNotIn("manifests/where/pr-42/2-1.plist", install)
        self.assertIn(b"pr-42", install["updates.json"])

    def test_commit_links_reject_invalid_identity_and_subject_before_rendering(self):
        for changes in ({"sha": "../../bad"}, {"subject": {"html": "bad"}}):
            value = catalog()
            value["apps"][0]["channels"][0]["releases"][0]["commits"][0].update(changes)
            with (
                self.subTest(changes=changes),
                self.assertRaisesRegex(ValueError, "Invalid commit"),
            ):
                prepare(value)
