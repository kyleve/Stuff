"""The public tree must contain both sites and none of the private inputs."""

import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch

from Tools.InstallerKit.Examples.installer_update_fixtures import (
    FEED_URL,
    REPO,
    catalog,
)
from Tools.InstallerKit.github_catalog import GitHubUpdateFeed
from Tools.Pages.stage import stage


class PagesStagingTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        self.snapshot = root / "catalog.json"
        self.output = root / "site"

    def test_first_use_builds_both_sites_under_the_configured_base(self):
        transport = Mock(side_effect=[None, None, {"object": {"sha": "a" * 40}}])
        feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
        feed.load_for_deployment().write(self.snapshot)

        with (
            patch.dict(
                os.environ, GH_TOKEN="fixture-token", GITHUB_TOKEN="fixture-token"
            ),
            patch("subprocess.Popen", wraps=subprocess.Popen) as processes,
        ):
            stage(
                self.snapshot,
                REPO,
                "https://example.org/projects/demo/updates.json",
                self.output,
            )

        for call in processes.call_args_list:
            self.assertIsNotNone(call.kwargs.get("env"))
            self.assertNotIn("fixture-token", str(call))
        self.assertEqual(
            json.loads((self.output / "updates.json").read_bytes()),
            {"schemaVersion": 3, "apps": []},
        )
        self.assertIn(
            "No builds are available yet", (self.output / "apps/index.html").read_text()
        )
        self.assertFalse((self.output / "manifests").exists())
        self.assertFalse((self.output / "catalog.json").exists())
        editor = (self.output / "subway-tile/index.html").read_text()
        self.assertIn('href="/projects/demo/subway-tile/tile.svg"', editor)
        self.assertTrue((self.output / "subway-tile/tile.svg").is_file())

    def test_mismatched_or_unverified_input_stops_before_building(self):
        published = {"repository": REPO, "catalog": catalog(), "revision": "c" * 40}
        for record in (
            {**published, "repository": "other/repo"},
            {**published, "revision": None},
            {**published, "revision": "short"},
            {"repository": REPO, "catalog": catalog(), "firstUse": True},
        ):
            self.snapshot.write_text(json.dumps(record))
            with (
                self.subTest(keys=record.keys()),
                patch("Tools.Pages.stage.build_installer") as build,
                self.assertRaises(ValueError),
            ):
                stage(self.snapshot, REPO, FEED_URL, self.output)
            build.assert_not_called()
            self.assertFalse(self.output.exists())

    def test_a_partial_or_overlapping_result_never_exposes_the_site(self):
        self.snapshot.write_text(
            json.dumps({"repository": REPO, "catalog": catalog(), "revision": "a" * 40})
        )
        installer = {"apps/index.html": b"apps"}
        editor = {"index.html": b"editor"}
        for apps, station in (
            ({}, editor),
            (installer, {}),
            ({**installer, "subway-tile/index.html": b"old"}, editor),
        ):
            with (
                self.subTest(apps=apps, station=station),
                patch("Tools.Pages.stage.build_installer", return_value=apps),
                patch("Tools.Pages.stage.build_editor", return_value=station),
                self.assertRaises(ValueError),
            ):
                stage(self.snapshot, REPO, FEED_URL, self.output)
            self.assertFalse(self.output.exists())
