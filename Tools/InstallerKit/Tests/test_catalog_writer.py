"""Exercise retries at the GitHub boundary, including the failure reporter."""

import io
import unittest
from unittest.mock import Mock
from urllib.error import HTTPError

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import BuildStatus
from Tools.InstallerKit.catalog_manager import apply_change, channel_in
from Tools.InstallerKit.catalog_writer import (
    publish_receipt,
    publish_status,
    retire_pull_request,
)
from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.github_catalog import GitHubUpdateFeed
from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
    APP,
    FEED_URL,
    REPO,
    FeedServer,
    empty,
    pull_request,
    receipt,
    release,
    release_record,
)
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import SHA


def failed(run):
    return BuildStatus("failed", {"run": run, "attempt": 1}, SHA)


class CatalogWriterTests(unittest.TestCase):
    def setUp(self):
        self.server = FeedServer(apply_change(empty(), APP, "pr-42", release(101)))
        self.feed = GitHubUpdateFeed(REPO, "fake", self.server)
        self.fetch = Mock(return_value=pull_request())

    def publish(self, run):
        # All builds in this fixture have the same source revision.
        def history(base, head):
            return {"baseSHA": base, "historyChanged": False, "commits": []}

        publish_receipt(receipt(run), self.feed, self.fetch, FEED_URL, history=history)

    def test_lost_label_before_first_progress_leaves_pages_on_the_empty_catalog(self):
        def transport(request, allow_missing=False):
            self.assertEqual(request.method, "GET", request.full_url)
            if request.full_url.endswith("/git/ref/heads/main"):
                return {"object": {"sha": SHA}}
            self.assertTrue(allow_missing)
            return None

        feed = GitHubUpdateFeed(REPO, "fake", transport)
        self.fetch.return_value = dict(pull_request(), labels=[])
        status = BuildStatus("preparing", {"run": 1, "attempt": 1}, SHA)
        publish_status("where", "pr-42", status, feed, self.fetch)
        self.assertEqual(feed.load_for_deployment().catalog, empty())
        self.fetch.assert_called_once_with(f"repos/{REPO}/pulls/42")

    def test_first_main_update_checks_freshness_after_reading_the_branch_base(self):
        heads = iter([SHA, "b" * 40])
        mutations = []

        def main_head(_):
            return {"object": {"sha": next(heads)}}

        def transport(request, allow_missing=False):
            if request.full_url.endswith("/git/ref/heads/main"):
                return main_head(request)
            if request.method == "GET":
                self.assertTrue(allow_missing)
                return None
            mutations.append(request.method)
            return {}

        feed = GitHubUpdateFeed(REPO, "fake", transport)
        status = BuildStatus("preparing", {"run": 1, "attempt": 1}, SHA)
        publish_status("where", "main", status, feed, main_head)
        self.assertEqual(mutations, [])

    def test_losing_a_branch_creation_race_reloads_before_writing_the_first_file(self):
        # The winning job has created only the ref. A PUT could still succeed
        # without a file revision even though the PR has since lost its label.
        reads = []
        mutations = []

        def transport(request, allow_missing=False):
            if request.full_url.endswith("/git/ref/heads/main"):
                return {"object": {"sha": SHA}}
            if request.full_url.endswith("/git/refs"):
                mutations.append("create ref")
                with HTTPError(
                    request.full_url, 422, "already exists", {}, io.BytesIO()
                ) as error:
                    raise ValueError("HTTP 422") from error
            if request.full_url.endswith("/git/ref/heads/installer-update-feed"):
                return {"object": {"sha": SHA}} if mutations else None
            if request.method == "GET":
                reads.append("catalog")
                return None
            mutations.append(request.method)
            return {}

        def fetch(_):
            reads.append("pr")
            return dict(pull_request(), labels=[]) if mutations else pull_request()

        feed = GitHubUpdateFeed(REPO, "fake", transport)
        publish_receipt(receipt(), feed, fetch, FEED_URL)
        self.assertEqual(mutations, ["create ref"])
        self.assertEqual(reads, ["catalog", "pr", "catalog", "pr"])

    def test_older_or_duplicate_builds_and_failure_reports_only_refresh_pages(self):
        original = apply_change(self.server.catalog, APP, "pr-42", release(102))
        self.server.catalog = original
        for run in (101, 102):
            for action in ("release", "failure"):
                with self.subTest(run=run, action=action):
                    before = self.server.dispatches
                    if action == "release":
                        self.publish(run)
                    else:
                        publish_status(
                            "where", "pr-42", failed(run), self.feed, self.fetch
                        )
                    self.assertEqual(self.server.catalog, original)
                    self.assertEqual(self.server.writes, [])
                    self.assertEqual(self.server.dispatches, before + 1)

    def test_recheck_each_conflict_and_give_up_after_five_writes(self):
        def conflicted(request, **options):
            if request.method == "PUT":
                self.server.rejected_write = (409, self.server.catalog)
            return self.server(request, **options)

        self.feed.transport = conflicted
        with self.assertRaisesRegex(ValueError, "changed repeatedly"):
            self.publish(102)
        self.assertEqual(len(self.server.writes), 5)
        self.assertEqual(self.fetch.call_count, 5)
        self.assertEqual(self.server.dispatches, 0)

    def test_failed_save_leaves_101_available_until_102_is_retried(self):
        self.server.rejected_write = (503, self.server.catalog)
        with self.assertRaisesRegex(ValueError, "HTTP 503"):
            self.publish(102)
        self.assertEqual(len(self.server.writes), 1)
        self.assertEqual(self.server.dispatches, 0)
        publish_status("where", "pr-42", failed(102), self.feed, self.fetch)
        channel = channel_in(self.server.catalog, "where", "pr-42")
        self.assertTrue(channel["active"])
        self.assertEqual(channel["releases"], [release_record(101)])
        self.assertEqual(channel["buildStatus"], failed(102).metadata())

        self.publish(102)
        channel = channel_in(self.server.catalog, "where", "pr-42")
        self.assertEqual([r["id"]["run"] for r in channel["releases"]], [102, 101])
        self.assertNotIn("buildStatus", channel)
        self.assertEqual(self.fetch.call_count, 3)
        self.assertEqual(self.server.dispatches, 2)

    def test_dispatch_conflict_does_not_retry_the_save_or_demote_102(self):
        def lost_dispatch(request, **options):
            response = self.server(request, **options)
            if request.method == "POST" and self.server.dispatches == 1:
                with HTTPError(
                    request.full_url, 409, "busy", {}, io.BytesIO()
                ) as error:
                    raise ValueError("Pages unavailable") from error
            return response

        self.feed.transport = lost_dispatch
        with self.assertRaisesRegex(ValueError, "Pages unavailable"):
            self.publish(102)
        self.assertEqual(self.server.dispatches, 1)
        saved = self.server.catalog
        self.assertEqual(
            channel_in(saved, "where", "pr-42")["releases"][0]["id"]["run"], 102
        )

        publish_status("where", "pr-42", failed(102), self.feed, self.fetch)
        self.assertEqual(self.server.writes, [saved])
        self.assertEqual(self.server.catalog, saved)
        self.assertEqual(self.server.dispatches, 2)

    def test_reject_undisplayable_builds_before_the_first_write(self):
        oversized = {"version": "1", "minimumOSVersion": "27", "sizeBytes": 2**53}
        for build in (
            receipt(2**64),
            receipt(2**53),
            dict(receipt(), buildDetails=oversized),
        ):
            with (
                self.subTest(build=build),
                self.assertRaisesRegex(ValueError, "UInt64|safe integer"),
            ):
                publish_receipt(
                    build,
                    self.feed,
                    self.fetch,
                    FEED_URL,
                    history=Mock(side_effect=AssertionError),
                )
        self.fetch.assert_not_called()
        for identifier in ({"run": 2**64, "attempt": 1}, {"run": 2, "attempt": 2**64}):
            with (
                self.subTest(identifier=identifier),
                self.assertRaisesRegex(ValueError, "UInt64"),
            ):
                publish_status(
                    "where",
                    "pr-42",
                    BuildStatus("preparing", identifier, SHA),
                    self.feed,
                    self.fetch,
                )
        self.assertEqual(self.server.writes, [])
        self.assertEqual(self.server.dispatches, 0)

    def test_retirement_can_clear_oversized_progress_in_an_old_catalog(self):
        channel = channel_in(self.server.catalog, "where", "pr-42")
        channel["buildStatus"] = failed(2**64).metadata()
        self.fetch.return_value = {"state": "closed"}
        publish_receipt(
            {"action": "retire", "appID": "where", "channel": "pr-42"},
            self.feed,
            self.fetch,
            FEED_URL,
        )
        retired = channel_in(self.server.catalog, "where", "pr-42")
        self.assertNotIn("buildStatus", retired)
        self.assertFalse(retired["active"])
        self.assertEqual(retired["releases"], channel["releases"])

    def test_eligible_publication_cannot_authorize_batch_retirement(self):
        with self.assertRaisesRegex(ValueError, "ineligible PR"):
            retire_pull_request(Publication(SHA, 42), self.feed, self.fetch)
        self.fetch.assert_not_called()
        self.assertEqual(self.server.writes, [])
        self.assertEqual(self.server.dispatches, 0)
