"""The catalog decides what to offer using only the supplied values."""

from copy import deepcopy
import unittest
from unittest.mock import patch

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import BuildStatus
from Tools.InstallerKit.catalog_manager import (
    ClearPreparing,
    apply_change,
    channel_in,
    latest_release,
    retire_pr,
)
from Tools.InstallerKit.distribution_policy import Retirement
from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
    APP,
    THROW,
    empty,
    release,
    release_record,
)
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import SHA


class CatalogManagerTests(unittest.TestCase):
    def test_progress_preserves_releases_and_cannot_regress_a_newer_attempt(self):
        previous = apply_change(empty(), APP, "main", release(1, channel="main"))
        preparing = BuildStatus("preparing", {"run": 2, "attempt": 1}, SHA)
        catalog = apply_change(previous, APP, "pr-42", preparing)
        channel = catalog["apps"][0]["channels"][1]
        self.assertFalse(channel["active"])
        self.assertEqual(channel["releases"], [])
        self.assertEqual(channel["buildStatus"], preparing.metadata())
        self.assertEqual(
            catalog["apps"][0]["channels"][0], previous["apps"][0]["channels"][0]
        )
        failed = apply_change(
            catalog, APP, "pr-42", BuildStatus("failed", preparing.identifier, SHA)
        )
        self.assertEqual(apply_change(failed, APP, "pr-42", preparing), failed)
        retry = BuildStatus("preparing", {"run": 2, "attempt": 2}, SHA)
        retrying = apply_change(failed, APP, "pr-42", retry)
        self.assertEqual(
            apply_change(
                retrying, APP, "pr-42", BuildStatus("failed", preparing.identifier, SHA)
            ),
            retrying,
        )
        published = apply_change(retrying, APP, "pr-42", release(2, attempt=2))
        self.assertNotIn("buildStatus", published["apps"][0]["channels"][1])
        self.assertEqual(
            apply_change(
                published, APP, "pr-42", BuildStatus("failed", retry.identifier, SHA)
            ),
            published,
        )
        rebuilding = apply_change(
            published,
            APP,
            "pr-42",
            BuildStatus("preparing", {"run": 3, "attempt": 1}, SHA),
        )
        self.assertTrue(rebuilding["apps"][0]["channels"][1]["active"])
        self.assertEqual(
            rebuilding["apps"][0]["channels"][1]["releases"],
            [release_record(2, attempt=2)],
        )
        retired = apply_change(rebuilding, APP, "pr-42", Retirement(42))
        self.assertFalse(retired["apps"][0]["channels"][1]["active"])
        self.assertNotIn("buildStatus", retired["apps"][0]["channels"][1])
        self.assertEqual(
            catalog["apps"][0]["channels"][1]["buildStatus"], preparing.metadata()
        )

    def test_clearing_a_superseded_run_protects_other_commits_runs_and_later_attempts(
        self,
    ):
        identity = {"run": 2, "attempt": 1}
        pending = BuildStatus("preparing", identity, SHA)
        stale = ClearPreparing(identity, SHA)
        published = apply_change(empty(), APP, "main", release(1, channel="main"))
        preparing = apply_change(published, APP, "main", pending)
        self.assertEqual(apply_change(preparing, APP, "main", stale), published)
        self.assertIsNone(apply_change(empty(), APP, "main", stale))
        for other in (
            apply_change(preparing, APP, "main", BuildStatus("failed", identity, SHA)),
            apply_change(
                preparing, APP, "main", BuildStatus("preparing", identity, "b" * 40)
            ),
            apply_change(
                preparing,
                APP,
                "main",
                BuildStatus("preparing", {"run": 2, "attempt": 2}, SHA),
            ),
            apply_change(preparing, APP, "main", stale),
            apply_change(preparing, APP, "main", release(3, channel="main")),
            apply_change(published, APP, "pr-42", pending),
        ):
            self.assertIsNone(apply_change(other, APP, "main", stale))

    def test_newer_main_run_can_replace_oversized_legacy_progress(self):
        published = apply_change(empty(), APP, "main", release(1, channel="main"))
        failed = BuildStatus("failed", {"run": 2, "attempt": 2**64}, SHA)
        with self.assertRaisesRegex(ValueError, "UInt64"):
            apply_change(published, APP, "main", failed)

        legacy = deepcopy(published)
        channel_in(legacy, "where", "main")["buildStatus"] = failed.metadata()
        for change in (
            BuildStatus("preparing", {"run": 3, "attempt": 1}, SHA),
            release(3, channel="main"),
        ):
            with self.subTest(change=change):
                self.assertEqual(
                    apply_change(legacy, APP, "main", change),
                    apply_change(published, APP, "main", change),
                )

    def test_publishing_an_older_success_preserves_newer_build_progress(self):
        preparing = BuildStatus("preparing", {"run": 3, "attempt": 1}, SHA)
        catalog = apply_change(empty(), APP, "pr-42", preparing)
        published = apply_change(catalog, APP, "pr-42", release(2))
        self.assertTrue(published["apps"][0]["channels"][0]["active"])
        self.assertEqual(
            published["apps"][0]["channels"][0]["buildStatus"], preparing.metadata()
        )

    def test_publication_keeps_the_latest_100_builds_and_preserves_other_channels(self):
        catalog = apply_change(empty(), APP, "main", release(1, channel="main"))
        catalog["apps"][0]["channels"].append(
            {
                "name": "pr-42",
                "active": True,
                "releases": [release_record(run) for run in range(100, 0, -1)],
            }
        )

        published = apply_change(catalog, APP, "pr-42", release(101))
        self.assertEqual(
            channel_in(published, "where", "main")["releases"],
            [release_record(1, channel="main")],
        )
        self.assertEqual(
            channel_in(published, "where", "pr-42")["releases"],
            [release_record(run) for run in range(101, 1, -1)],
        )

    def test_older_reruns_cannot_replace_newer_builds_and_retirement_keeps_history(
        self,
    ):
        catalog = apply_change(empty(), APP, "pr-42", release(10))
        self.assertEqual(
            apply_change(catalog, APP, "pr-42", release(9, attempt=20)), catalog
        )
        rerun = apply_change(catalog, APP, "pr-42", release(10, attempt=2))
        self.assertEqual(
            rerun["apps"][0]["channels"][0]["releases"][0]["id"]["attempt"], 2
        )
        retired = apply_change(rerun, APP, "pr-42", Retirement(42))
        self.assertFalse(retired["apps"][0]["channels"][0]["active"])
        self.assertEqual(
            retired["apps"][0]["channels"][0]["releases"],
            rerun["apps"][0]["channels"][0]["releases"],
        )

    def test_same_channel_and_run_are_isolated_between_apps(self):
        other = {
            "id": "example",
            "name": "Example Dev",
            "bundleIdentifier": "com.example.development",
        }
        catalog = apply_change(empty(), APP, "pr-42", release(2))
        other_release = release(2, app_id="example")
        catalog = apply_change(catalog, other, "pr-42", other_release)
        retired = apply_change(catalog, APP, "pr-42", Retirement(42))
        by_id = {app["id"]: app for app in retired["apps"]}
        self.assertFalse(by_id["where"]["channels"][0]["active"])
        self.assertTrue(by_id["example"]["channels"][0]["active"])
        self.assertEqual(
            by_id["example"]["channels"][0]["releases"],
            [release_record(2, app_id="example")],
        )
        with self.assertRaisesRegex(ValueError, "cannot change"):
            apply_change(
                catalog,
                dict(APP, bundleIdentifier="com.other.app"),
                "main",
                release(3),
            )

    def test_acceptance_and_retirement_need_only_values_and_leave_inputs_intact(self):
        plan = Retirement(42)
        start = apply_change(empty(), APP, "main", release(200, channel="main"))
        for app in (APP, THROW):
            start = apply_change(start, app, "pr-42", release(100, app_id=app["id"]))
            start = apply_change(
                start,
                app,
                "pr-42",
                BuildStatus("preparing", {"run": 103, "attempt": 1}, SHA),
            )
        before = deepcopy(start)
        incoming = release(102)
        failed = BuildStatus("failed", {"run": 103, "attempt": 1}, SHA)
        with (
            patch("builtins.open", side_effect=AssertionError),
            patch("io.open", side_effect=AssertionError),
            patch("time.time", side_effect=AssertionError),
            patch("subprocess.Popen", side_effect=AssertionError),
            patch("socket.socket", side_effect=AssertionError),
        ):
            accepted = apply_change(start, APP, "pr-42", incoming)
            replacement = apply_change(accepted, APP, "pr-42", failed)
            one = apply_change(start, APP, "pr-42", plan)
            both = retire_pr(start, plan)
        self.assertEqual(start, before)
        self.assertEqual(
            channel_in(accepted, "where", "pr-42")["buildStatus"]["state"], "preparing"
        )
        self.assertEqual(
            channel_in(replacement, "where", "pr-42")["buildStatus"], failed.metadata()
        )
        self.assertEqual(
            latest_release(replacement, "where", "pr-42"), release_record(102)
        )
        incoming.build["id"]["run"] = 0
        failed.identifier["run"] = 0
        self.assertEqual(
            latest_release(replacement, "where", "pr-42")["id"]["run"], 102
        )
        self.assertEqual(
            channel_in(replacement, "where", "pr-42")["buildStatus"]["id"]["run"], 103
        )
        self.assertEqual(
            channel_in(one, "throw", "pr-42"), channel_in(start, "throw", "pr-42")
        )
        for catalog, app_id in ((one, "where"), (both, "where"), (both, "throw")):
            channel = channel_in(catalog, app_id, "pr-42")
            self.assertFalse(channel["active"])
            self.assertNotIn("buildStatus", channel)
            self.assertEqual(
                channel["releases"], channel_in(start, app_id, "pr-42")["releases"]
            )
            self.assertEqual(
                channel_in(catalog, "where", "main"), channel_in(start, "where", "main")
            )

    def test_a_serialized_failure_cannot_be_accepted_as_a_release(self):
        failure = BuildStatus("failed", {"run": 1, "attempt": 1}, SHA)
        with self.assertRaisesRegex(ValueError, "Unsupported catalog change"):
            apply_change(empty(), APP, "pr-42", failure.metadata())

    def test_app_cannot_reuse_a_retained_bundle_identifier(self):
        catalog = apply_change(empty(), APP, "main", release(1, channel="main"))
        with self.assertRaisesRegex(
            ValueError, "Duplicate installer app or bundle identifier"
        ):
            apply_change(catalog, dict(APP, id="renamed"), "pr-42", Retirement(42))
