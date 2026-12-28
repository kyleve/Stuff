"""A confirmed deployment protects every live capture, including quiet apps."""

from contextlib import redirect_stderr
from datetime import datetime, timedelta, timezone
import io
import json
import os
import unittest
from unittest.mock import patch

from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_retention import main, prune
from Tools.Flyover.Tests.Support.flyover_release_fixtures import (
    ReleaseStore,
    WHERE,
    REVIEW,
)


NOW = datetime(2026, 12, 26, 12, tzinfo=timezone.utc)


class FlyoverRetentionTests(unittest.TestCase):
    def setUp(self):
        self.github = ReleaseStore()
        apps = patch(
            "Tools.Flyover.flyover_retention.load_apps", return_value=[WHERE, REVIEW]
        )
        apps.start()
        self.addCleanup(apps.stop)

    def add(self, app, age):
        capture = Capture(app, f"{len(self.github.rows) + 1:040x}")
        return self.github.add(
            capture, b"zip", published=(NOW - timedelta(days=age)).isoformat()
        )

    def test_keeps_a_week_the_deployed_and_the_newest_capture_for_each_app(self):
        removed = self.add("where", 8)
        self.add("where", 7)
        where = self.add("where", 0)
        expired = self.add("mrreview", 50)
        live = self.add("mrreview", 29)
        self.add("mrreview", 22)
        self.github.add(Capture("mrreview", "a" * 40), b"draft", published=None)
        self.github.rows[40] = {"tag_name": "flyover-atlas-32-1"}
        self.github.rows[41] = {"tag_name": "installer-release"}
        tags = self.github.refs.copy()
        prune(
            self.github, {"where": where["tag_name"], "mrreview": live["tag_name"]}, NOW
        )
        self.assertEqual(self.github.deleted, [removed["id"], expired["id"]])
        self.assertEqual(self.github.refs, tags)

    def test_invalid_or_empty_deployment_never_deletes_a_release(self):
        self.add("where", 40)
        tag = self.add("where", 0)["tag_name"]
        for selection in (
            {"where": tag},
            {"where": None, "mrreview": None},
            {"mrreview": tag, "where": None},
            {"where": Capture("where", "b" * 40).tag, "mrreview": None},
        ):
            with self.subTest(selection=selection), self.assertRaises(ValueError):
                prune(self.github, selection, NOW)
        self.assertEqual(self.github.deleted, [])

    def test_a_repeated_key_cannot_erase_the_live_release_before_pruning(self):
        live = self.add("where", 40)["tag_name"]
        self.add("where", 0)
        other = self.add("mrreview", 0)["tag_name"]
        deployed = f'{{"where":"{live}","where":null,"mrreview":"{other}"}}'
        with (
            patch.dict(os.environ, GITHUB_REPOSITORY="owner/repo"),
            patch("Tools.Flyover.flyover_retention.GitHub", return_value=self.github),
            redirect_stderr(io.StringIO()),
        ):
            self.assertEqual(main(["--deployed", deployed]), 1)
        self.assertEqual(self.github.deleted, [])

    def test_bad_final_record_stops_all_deletions(self):
        self.add("where", 20)
        newest = self.add("where", 1)
        tag = newest["tag_name"]
        selection = {"where": tag, "mrreview": None}
        for overrides in (
            {"id": 1},
            {"published_at": "2026-01-10"},
            {"assets": []},
            {"prerelease": False},
            {"prerelease": "false"},
            {"body": json.dumps({"tag": tag, **newest["assets"][0]})},
        ):
            with (
                self.subTest(overrides=overrides),
                patch.dict(newest, overrides),
                self.assertRaises(ValueError),
            ):
                prune(self.github, selection, NOW)
        self.assertEqual(self.github.deleted, [])
