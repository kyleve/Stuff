"""Verify the trusted app matrix, release gates and archive graph handoff."""

from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit.Distribution.Sources import (
    installer_distribution as distribution,
)
from Tools.Tests.Fixtures.installer_source_fixtures import source_trees
from Tools.InstallerKit.Distribution.Sources.installer_dependencies import (
    ArchiveDependencies,
)
from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
    GitHubUpdateFeed,
)
from Tools.InstallerKit.Website.Fixtures.installer_update_fixtures import (
    catalog,
    FEED_URL,
    REPO,
)


class ArchivePlanTests(unittest.TestCase):
    def setUp(self):
        self.head = "a" * 40
        self.before = "b" * 40
        self.catalog = catalog()
        self.channel = self.catalog["apps"][0]["channels"][0]
        self.release = self.channel["releases"][0]
        self.release["sha"] = "c" * 40

    def plan(
        self,
        *,
        kind="push",
        forced=False,
        sha=None,
        feed_error=None,
        unaffected=True,
        include_throw=False,
    ):
        event = {
            "repository": {"full_name": REPO},
            "before": self.before,
            "after": self.head,
            "forced": forced,
        }
        variables = {"WHERE_DISTRIBUTION_ENABLED": "true"}
        if include_throw:
            variables["THROW_DISTRIBUTION_ENABLED"] = "true"
        trees = source_trees(self.head, "Apple/Apps/Where/App", "Throw")

        def fetch(path):
            if "/git/trees/" in path:
                return trees[path.rsplit("/", 1)[1]]
            return {"object": {"sha": self.head}}

        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(
                os.environ,
                GH_TOKEN="fixture",
                INSTALLER_FEED_URL=FEED_URL,
                INSTALLER_VARIABLES=json.dumps(variables),
            ),
            patch.object(distribution, "github_fetch", side_effect=fetch),
            patch.object(
                GitHubUpdateFeed,
                "load",
                side_effect=feed_error,
                return_value=(self.catalog, "version"),
            ) as load,
            patch.object(
                ArchiveDependencies, "unaffected", return_value=unaffected
            ) as check,
            redirect_stdout(io.StringIO()) as output,
            redirect_stderr(io.StringIO()) as errors,
        ):
            path = Path(tmp) / "event.json"
            path.write_text(json.dumps(event))
            result = distribution.main(
                [
                    "plan",
                    "--event",
                    str(path),
                    "--event-name",
                    kind,
                    "--repository",
                    REPO,
                    "--ref",
                    "refs/heads/main",
                    "--sha",
                    sha or self.head,
                ]
            )
            self.assertEqual(result, 0, errors.getvalue())
        self.load = load
        self.check = check
        self.errors = errors.getvalue()
        rows = dict(row.split("=", 1) for row in output.getvalue().splitlines())
        apps = json.loads(rows["apps"])
        self.assertEqual(rows["action"], "publish" if apps else "skip")
        self.assertEqual(rows["sha"], self.head if apps else "")
        self.assertEqual(rows["channel"], "main" if apps else "")
        return apps

    def test_release_and_push_comparisons_are_both_required(self):
        for unaffected in (True, False):
            with self.subTest(unaffected=unaffected):
                self.assertEqual(
                    self.plan(unaffected=unaffected), [] if unaffected else ["where"]
                )
                self.check.assert_called_once_with(
                    "where", self.before, self.release["sha"]
                )
        self.release["sha"] = self.before
        self.assertEqual(self.plan(), [])
        self.check.assert_called_once_with("where", self.before, self.before)

    def test_each_app_needs_its_own_release_before_it_can_skip(self):
        self.assertEqual(self.plan(include_throw=True), ["throw"])
        self.catalog["apps"].extend(
            catalog("throw", "Throw", "com.stuff.throw")["apps"]
        )
        self.assertEqual(self.plan(include_throw=True), [])
        self.load.assert_called_once()
        self.assertEqual(
            [call.args[0] for call in self.check.call_args_list], ["where", "throw"]
        )
        self.catalog["apps"][0]["bundleIdentifier"] = "com.stuff.changed"
        self.assertEqual(self.plan(include_throw=True), ["where"])

    def test_manual_forced_and_mismatched_pushes_do_not_evaluate_manifests(self):
        for options in (
            {"kind": "workflow_dispatch"},
            {"forced": True},
            {"forced": None},
            {"sha": "e" * 40},
        ):
            with self.subTest(options=options):
                self.assertEqual(self.plan(**options), ["where"])
                self.check.assert_not_called()
                self.load.assert_not_called()

    def test_feed_lookup_failure_retains_archive_without_logging_response(self):
        self.assertEqual(
            self.plan(feed_error=ValueError("private response")), ["where"]
        )
        self.assertNotIn("private response", self.errors)
        self.assertIn("Keeping the archive", self.errors)
        self.check.assert_not_called()

    def test_missing_failed_or_unverifiable_release_still_publishes(self):
        for changes in (
            {"active": False},
            {"releases": []},
            {"buildStatus": {"state": "preparing"}},
            {"buildStatus": {"state": "failed"}},
        ):
            with self.subTest(changes=changes), patch.dict(self.channel, changes):
                self.assertEqual(self.plan(), ["where"])
                self.check.assert_not_called()
        for changes in (
            {"sha": "C" * 40},
            {"publishedAt": "bad timestamp"},
            {"manifestURL": "wrong feed"},
        ):
            with self.subTest(changes=changes), patch.dict(self.release, changes):
                self.assertEqual(self.plan(), ["where"])
                self.check.assert_not_called()
        with patch.dict(self.channel, releases=[self.release, self.release]):
            self.assertEqual(self.plan(), ["where"])
        with patch.dict(self.catalog, apps=[]):
            self.assertEqual(self.plan(), ["where"])
