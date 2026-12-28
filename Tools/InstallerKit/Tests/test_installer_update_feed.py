import base64
from http.client import BadStatusLine
import io
import json
import os
from pathlib import Path
import plistlib
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import Mock, patch
from urllib.error import HTTPError

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import BuildStatus
from Tools.InstallerKit.catalog_manager import apply_change
from Tools.InstallerKit.catalog_writer import (
    publish_receipt,
    publish_status,
    retire_pull_request,
)
from Tools.InstallerKit.distribution_policy import Retirement
from Tools.InstallerKit.catalog_snapshot import CatalogSnapshot
from Tools.InstallerKit.github_catalog import GitHubUpdateFeed, main as catalog_command
from Tools.InstallerKit.installer_update_feed import main
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import SHA
from Tools.InstallerKit.Examples.installer_update_fixtures import catalog as app_catalog
from Tools.InstallerKit.installer_installation import asset_url, manifest_url
from Tools.InstallerKit.installer_update_site import build_installer

from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
    APP,
    REPO,
    FEED_URL,
    FeedServer,
    pull_request,
    receipt,
    empty,
    release,
    release_record,
)


class GitHubCatalogTests(unittest.TestCase):
    def verify(self, transport, source, public):
        with (
            tempfile.TemporaryDirectory() as temporary,
            patch(
                "Tools.InstallerKit.github_catalog.GitHubUpdateFeed",
                return_value=GitHubUpdateFeed(REPO, "fixture-token", transport),
            ),
            redirect_stderr(io.StringIO()) as error,
        ):
            path = Path(temporary) / "updates.json"
            path.write_text(json.dumps(public, sort_keys=True, indent=2))
            status = catalog_command(
                ["--repository", REPO, "--verify-source", source, "--feed", str(path)]
            )
            if status:
                self.assertIn("fresh App Install Site", error.getvalue())
            return status

    def test_verification_requires_both_the_accepted_blob_and_the_decoded_feed(self):
        server = FeedServer(app_catalog())
        revision = f"{1:040x}"
        self.assertEqual(self.verify(server, revision, app_catalog()), 0)
        self.assertEqual(self.verify(server, SHA, app_catalog()), 1)
        changed = app_catalog()
        changed["apps"][0]["channels"][0]["active"] = 1
        self.assertEqual(changed, server.catalog)  # Python treats True as 1.
        self.assertEqual(self.verify(server, revision, changed), 1)
        self.assertEqual(server.writes, [])
        self.assertEqual(server.dispatches, 0)

    def test_first_use_requires_a_fresh_confirmation_even_for_an_empty_feed(self):
        for replies, expected in (
            ([None, None, {"object": {"sha": SHA}}], 0),
            ([None, {"object": {"sha": SHA}}], 1),
            ([None, None, ValueError("api.github.com: HTTP 403")], 1),
        ):
            with self.subTest(replies=replies):
                self.assertEqual(
                    self.verify(Mock(side_effect=replies), "first-use", empty()),
                    expected,
                )
        self.assertEqual(self.verify(FeedServer(empty()), "first-use", empty()), 1)

    def test_incomplete_or_conflicting_commands_fail_before_a_read(self):
        with patch("Tools.InstallerKit.github_api.build_opener") as opener:
            for options in (
                ["--verify-source", SHA],
                ["--feed", "updates.json"],
                ["--output", "snapshot", "--feed", "updates.json"],
                [
                    "--output",
                    "snapshot",
                    "--verify-source",
                    SHA,
                    "--feed",
                    "updates.json",
                ],
            ):
                with (
                    self.subTest(options=options),
                    redirect_stderr(io.StringIO()),
                    self.assertRaises(SystemExit) as error,
                ):
                    catalog_command(["--repository", REPO, *options])
                self.assertEqual(error.exception.code, 2)
            opener.assert_not_called()
        transport = Mock()
        self.assertEqual(self.verify(transport, "", empty()), 1)
        transport.assert_not_called()

    def test_deployment_before_first_publication_reads_an_empty_catalog_without_writing(
        self,
    ):
        transport = Mock(side_effect=[None, None, {"object": {"sha": SHA}}])
        feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "snapshot.json"
            feed.load_for_deployment().write(path)
            self.assertEqual(
                CatalogSnapshot.read(path, REPO), CatalogSnapshot(REPO, empty(), None)
            )
        requests = [call.args[0] for call in transport.call_args_list]
        self.assertEqual(
            [request.method for request in requests], ["GET", "GET", "GET"]
        )
        self.assertEqual(
            [request.full_url for request in requests],
            [
                f"https://api.github.com/repos/{REPO}/contents/updates.json?ref=installer-update-feed",
                f"https://api.github.com/repos/{REPO}/git/ref/heads/installer-update-feed",
                f"https://api.github.com/repos/{REPO}/git/ref/heads/main",
            ],
        )
        self.assertEqual(
            [call.kwargs["allow_missing"] for call in transport.call_args_list],
            [True, True, False],
        )

    def test_deployment_preserves_the_published_catalog_without_writing(self):
        published = app_catalog()
        published["apps"] += app_catalog(
            "example", "Example Dev", "com.example.development"
        )["apps"]
        published["apps"][0]["channels"][1]["active"] = False
        published["apps"][1]["channels"].append(
            {
                "name": "pr-43",
                "active": False,
                "releases": [],
                "buildStatus": {
                    "state": "failed",
                    "id": {"run": 3, "attempt": 1},
                    "sha": SHA,
                },
            }
        )
        transport = Mock(
            return_value={
                "sha": SHA,
                "encoding": "base64",
                "content": base64.b64encode(json.dumps(published).encode()).decode(),
            }
        )
        feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "snapshot.json"
            feed.load_for_deployment().write(path)
            self.assertEqual(
                CatalogSnapshot.read(path, REPO), CatalogSnapshot(REPO, published, SHA)
            )
        transport.assert_called_once()
        self.assertEqual(transport.call_args.args[0].method, "GET")

    def test_deployment_does_not_replace_a_missing_file_on_an_existing_branch_with_empty_catalog(
        self,
    ):
        transport = Mock(side_effect=[None, {"object": {"sha": SHA}}])
        feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
        with self.assertRaisesRegex(
            ValueError, "updates.json is missing from installer-update-feed"
        ):
            feed.load_for_deployment()
        self.assertTrue(
            all(call.args[0].method == "GET" for call in transport.call_args_list)
        )

    def test_deployment_propagates_catalog_and_branch_read_failures(self):
        for code in (401, 403, 429, 500):
            for missing_catalog in (False, True):
                with self.subTest(code=code, missing_catalog=missing_catalog):
                    failure = ValueError(f"api.github.com: HTTP {code}")
                    transport = Mock(
                        side_effect=([None] if missing_catalog else []) + [failure]
                    )
                    feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
                    with self.assertRaisesRegex(ValueError, f"HTTP {code}"):
                        feed.load_for_deployment()
                    self.assertTrue(
                        all(
                            call.args[0].method == "GET"
                            for call in transport.call_args_list
                        )
                    )

    def test_failed_reads_keep_headers_and_private_responses_out_of_diagnostics(self):
        for token, failure in (
            ("fixture-token\n", AssertionError("invalid token reached transport")),
            (
                "fixture-token",
                ValueError("Invalid header value b'Bearer fixture-token'"),
            ),
            ("fixture-token", BadStatusLine("private response line")),
        ):
            with (
                self.subTest(failure=type(failure).__name__),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict(os.environ, GH_TOKEN=token),
                patch("Tools.InstallerKit.github_api.build_opener") as opener,
                redirect_stderr(io.StringIO()) as error,
            ):
                opener.return_value.open.side_effect = failure
                output = Path(temporary) / "snapshot.json"
                self.assertEqual(
                    catalog_command(["--repository", REPO, "--output", str(output)]), 1
                )
                self.assertFalse(output.exists())
                self.assertNotIn("fixture-token", error.getvalue())
                self.assertNotIn("private response line", error.getvalue())

    def test_unverified_source_never_leaves_a_deployable_snapshot(self):
        contents = {
            "encoding": "base64",
            "content": base64.b64encode(json.dumps(empty()).encode()).decode(),
        }
        for replies in (
            [contents],
            [{**contents, "sha": None}],
            [{**contents, "sha": "revision"}],
            [{**contents, "sha": SHA, "content": "bad!encoded!body"}],
            [None, None, {}],
            [None, None, ValueError("api.github.com: HTTP 404")],
        ):
            feed = GitHubUpdateFeed(REPO, "fixture-token", Mock(side_effect=replies))
            with (
                self.subTest(replies=replies),
                tempfile.TemporaryDirectory() as temporary,
                patch(
                    "Tools.InstallerKit.github_catalog.GitHubUpdateFeed",
                    return_value=feed,
                ),
                patch.dict(os.environ, GH_TOKEN="fixture-token"),
                redirect_stderr(io.StringIO()) as error,
            ):
                output = Path(temporary) / "snapshot.json"
                status = catalog_command(
                    ["--repository", REPO, "--output", str(output)]
                )
                self.assertEqual(status, 1)
                self.assertNotIn("fixture-token", error.getvalue())
                self.assertNotIn("bad!encoded!body", error.getvalue())
                self.assertFalse(output.exists())

    def test_deployment_rejects_malformed_or_unsupported_catalogs(self):
        for content in (b"not json", b'{"schemaVersion":2,"apps":[]}'):
            with self.subTest(content=content):
                transport = Mock(
                    return_value={
                        "sha": SHA,
                        "encoding": "base64",
                        "content": base64.b64encode(content).decode(),
                    }
                )
                feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
                with self.assertRaises(ValueError):
                    feed.load_for_deployment()
                transport.assert_called_once()

    def test_first_publication_creates_branch_at_main_and_writes_without_a_revision(
        self,
    ):
        transport = Mock(side_effect=[None, None, {"object": {"sha": SHA}}, {}, {}])
        feed = GitHubUpdateFeed(REPO, "fake", transport)
        catalog, revision = feed.load_for_update()
        self.assertEqual(catalog, empty())
        self.assertTrue(
            feed.replace(catalog, revision=revision, message="First release")
        )
        requests = [call.args[0] for call in transport.call_args_list]
        self.assertTrue(requests[2].full_url.endswith("/git/ref/heads/main"))
        self.assertEqual(requests[3].method, "POST")
        self.assertEqual(
            json.loads(requests[3].data),
            {"ref": "refs/heads/installer-update-feed", "sha": SHA},
        )
        self.assertEqual(requests[4].method, "PUT")
        self.assertNotIn("sha", json.loads(requests[4].data))

    def test_concurrent_branch_creation_requires_a_successful_lookup(self):
        with HTTPError("fixture", 422, "already exists", {}, io.BytesIO()) as conflict:
            rejected = ValueError("HTTP 422")
            rejected.__cause__ = conflict
            branch = {"object": {"sha": SHA}}
            transport = Mock(
                side_effect=[None, None, branch, rejected, ValueError("missing branch")]
            )
            feed = GitHubUpdateFeed(REPO, "fake", transport)
            catalog, revision = feed.load_for_update()
            with self.assertRaisesRegex(ValueError, "missing branch"):
                feed.replace(catalog, revision=revision, message="First release")
        lookup = transport.call_args
        self.assertEqual(lookup.args[0].method, "GET")
        self.assertTrue(
            lookup.args[0].full_url.endswith("/git/ref/heads/installer-update-feed")
        )
        self.assertFalse(lookup.kwargs["allow_missing"])

    def test_size_limit_counts_encoded_bytes_before_sending_the_catalog(self):
        transport = Mock()
        feed = GitHubUpdateFeed(REPO, "fake", transport)
        with self.assertRaisesRegex(ValueError, "too large"):
            feed.replace({"large": "é" * 450_000}, revision="before", message="Too big")
        transport.assert_not_called()


class InstallerUpdateFeedTests(unittest.TestCase):
    @staticmethod
    def clear_command(attempt):
        return main(
            [
                "--clear-superseded",
                "--app",
                "where",
                "--channel",
                "main",
                "--sha",
                SHA,
                "--run",
                "2",
                "--attempt",
                str(attempt),
                "--repository",
                REPO,
                "--feed-url",
                FEED_URL,
            ]
        )

    def test_clear_command_rechecks_main_before_resetting_progress(self):
        status = BuildStatus("preparing", {"run": 2, "attempt": 1}, SHA)
        catalog = apply_change(empty(), APP, "main", status)
        for head, success, clears in (
            ("b" * 40, True, True),
            (SHA, True, False),
            ("", False, False),
        ):
            with self.subTest(head=head):
                service = FeedServer(catalog)
                feed = GitHubUpdateFeed(REPO, "fake", service)
                with (
                    patch(
                        "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed",
                        return_value=feed,
                    ),
                    patch(
                        "Tools.InstallerKit.installer_update_feed.github_fetch",
                        return_value={"object": {"sha": head}},
                    ),
                    redirect_stderr(io.StringIO()),
                ):
                    code = self.clear_command(1)
                    self.assertEqual(code, 0 if success else 1)
                self.assertEqual(len(service.writes), int(clears))
                self.assertEqual(service.dispatches, int(clears))
                if clears:
                    self.assertNotIn(
                        "buildStatus", service.catalog["apps"][0]["channels"][0]
                    )

    def test_clear_command_does_not_dispatch_for_replaced_or_absent_progress(self):
        preparing = BuildStatus("preparing", {"run": 3, "attempt": 1}, SHA)
        for catalog in (
            empty(),
            apply_change(empty(), APP, "main", preparing),
            apply_change(empty(), APP, "main", release(3, channel="main")),
        ):
            feed = GitHubUpdateFeed(REPO, "fixture-token", Mock())
            with (
                self.subTest(catalog=catalog),
                patch.object(feed, "load", return_value=(catalog, "revision")),
                patch(
                    "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed",
                    return_value=feed,
                ),
                patch(
                    "Tools.InstallerKit.installer_update_feed.github_fetch",
                    return_value={"object": {"sha": "b" * 40}},
                ),
            ):
                for attempt in (1, 2):
                    self.assertEqual(self.clear_command(attempt), 0)
                feed.transport.assert_not_called()

    def test_rerun_recovers_a_failed_cleanup_write_or_deployment(self):
        preparing = BuildStatus("preparing", {"run": 2, "attempt": 1}, SHA)
        published = apply_change(empty(), APP, "main", release(1, channel="main"))
        for failing_method in ("PUT", "POST"):
            with self.subTest(failing_method=failing_method):
                catalog = apply_change(published, APP, "main", preparing)
                calls = []

                def transport(request, allow_missing=False):
                    nonlocal catalog
                    should_fail = (
                        request.method == failing_method and failing_method not in calls
                    )
                    calls.append(request.method)
                    if should_fail:
                        raise OSError("simulated service interruption")
                    if request.method == "PUT":
                        catalog = json.loads(
                            base64.b64decode(json.loads(request.data)["content"])
                        )
                    return {}

                feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
                with (
                    patch.object(
                        feed, "load", side_effect=lambda: (catalog, "revision")
                    ),
                    patch(
                        "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed",
                        return_value=feed,
                    ),
                    patch(
                        "Tools.InstallerKit.installer_update_feed.github_fetch",
                        return_value={"object": {"sha": "b" * 40}},
                    ),
                    redirect_stderr(io.StringIO()),
                ):
                    self.assertEqual(self.clear_command(1), 1)
                    if failing_method == "PUT":
                        self.assertEqual(
                            catalog["apps"][0]["channels"][0]["buildStatus"],
                            preparing.metadata(),
                        )
                    else:
                        self.assertEqual(catalog, published)
                    self.assertEqual(self.clear_command(2), 0)
                self.assertEqual(catalog, published)
                expected = (
                    ["PUT", "PUT", "POST"]
                    if failing_method == "PUT"
                    else ["PUT", "POST", "POST"]
                )
                self.assertEqual(calls, expected)

    def test_stale_progress_cannot_revive_closed_unlabeled_or_changed_prs(self):
        pr = {
            "state": "open",
            "labels": [{"name": "installable"}],
            "head": {"sha": SHA, "repo": {"full_name": REPO}},
            "base": {"repo": {"full_name": REPO}},
        }
        invalid = [
            {**pr, "state": "closed"},
            {**pr, "labels": []},
            {**pr, "head": {**pr["head"], "sha": "b" * 40}},
            {**pr, "head": {**pr["head"], "repo": {"full_name": "other/Stuff"}}},
        ]
        for value in invalid:
            service = FeedServer(empty())
            feed = GitHubUpdateFeed(REPO, "fake", service)
            publish_status(
                "where",
                "pr-42",
                BuildStatus("preparing", {"run": 2, "attempt": 1}, SHA),
                feed,
                lambda _: value,
            )
            self.assertEqual(service.writes, [])
            self.assertEqual(service.dispatches, 0)

    def test_status_command_publishes_progress_without_advertising_an_install(self):
        saved = []
        requests = []

        def transport(request, allow_missing=False):
            requests.append(request)
            if "/git/ref/" in request.full_url:
                return {"object": {"sha": SHA}}
            if request.method == "GET":
                return (
                    {
                        "sha": f"{len(saved):040x}",
                        "encoding": "base64",
                        "content": base64.b64encode(
                            json.dumps(saved[-1]).encode()
                        ).decode(),
                    }
                    if saved
                    else None
                )
            if request.method == "PUT":
                saved.append(
                    json.loads(base64.b64decode(json.loads(request.data)["content"]))
                )
            return {}

        feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
        for state in ("preparing", "failed"):
            args = [
                "--status",
                state,
                "--app",
                "where",
                "--channel",
                "main",
                "--sha",
                SHA,
                "--run",
                "2",
                "--attempt",
                "1",
                "--repository",
                REPO,
                "--feed-url",
                FEED_URL,
            ]
            with (
                patch(
                    "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed",
                    return_value=feed,
                ),
                patch(
                    "Tools.InstallerKit.installer_update_feed.github_fetch",
                    return_value={"object": {"sha": SHA}},
                ),
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(main(args), 0)
            self.assertEqual(stdout.getvalue(), "")
            self.assertEqual(stderr.getvalue(), "")
            channel = saved[-1]["apps"][0]["channels"][0]
            self.assertEqual(channel["buildStatus"]["state"], state)
            self.assertFalse(channel["active"])
            self.assertEqual(channel["releases"], [])
            self.assertTrue(
                requests[-1].full_url.endswith("installer-pages.yml/dispatches")
            )

    def test_invalid_progress_fails_before_feed_mutation(self):
        for state, identifier, sha in (
            ("ready", {"run": 1, "attempt": 1}, SHA),
            ("preparing", {"run": True, "attempt": 1}, SHA),
            ("preparing", {"run": 1, "attempt": 0}, SHA),
            ("preparing", {"run": 1, "attempt": 1}, "not-a-sha"),
        ):
            feed = Mock(repository=REPO)
            with self.assertRaises(ValueError):
                publish_status(
                    "where", "pr-42", BuildStatus(state, identifier, sha), feed, Mock()
                )
            self.assertEqual(feed.method_calls, [])

    def test_batch_retirement_keeps_history_and_recovers_a_missed_dispatch(self):
        catalog = apply_change(empty(), APP, "pr-42", release(1))
        catalog = apply_change(catalog, APP, "main", release(2, channel="main"))
        for name, state in (("removed", "failed"), ("disabled", "preparing")):
            catalog = apply_change(
                catalog,
                dict(APP, id=name, bundleIdentifier="com.example." + name),
                "pr-42",
                BuildStatus(state, {"run": 3, "attempt": 1}, SHA),
            )
        feed = GitHubUpdateFeed(REPO, "fake")
        feed.load = Mock(return_value=(catalog, "before"))
        feed.request = Mock()
        feed.deploy = Mock(side_effect=[ValueError("missed dispatch"), None])
        closed = Mock(return_value={"state": "closed"})
        with self.assertRaisesRegex(ValueError, "missed dispatch"):
            retire_pull_request(Retirement(42), feed, closed)
        feed.request.assert_called_once()
        method, _, body = feed.request.call_args.args
        self.assertEqual((method, body["sha"]), ("PUT", "before"))
        saved = json.loads(base64.b64decode(body["content"]))
        self.assertEqual(len(saved["apps"]), 3)
        for app in saved["apps"]:
            channel = app["channels"][-1]
            self.assertFalse(channel["active"])
            self.assertNotIn("buildStatus", channel)
        self.assertEqual(
            saved["apps"][-1]["channels"][0], catalog["apps"][-1]["channels"][0]
        )
        self.assertEqual(
            saved["apps"][-1]["channels"][1]["releases"], [release_record(1)]
        )
        feed.load.return_value = saved, "after"
        retire_pull_request(Retirement(42), feed, closed)
        retire_pull_request(Retirement(43), feed, closed, retry=True)
        feed.deploy.assert_called_once()
        retire_pull_request(Retirement(42), feed, closed, retry=True)
        self.assertEqual(feed.deploy.call_count, 2)
        feed.request.assert_called_once()

    def test_batch_retirement_rechecks_label_after_catalog_conflict(self):
        feed = GitHubUpdateFeed(REPO, "fake")
        feed.load = Mock(
            return_value=(apply_change(empty(), APP, "pr-42", release(1)), "before")
        )
        feed.deploy = Mock()
        with HTTPError("fixture", 409, "conflict", {}, io.BytesIO()) as conflict:
            error = ValueError("conflict")
            error.__cause__ = conflict
            feed.request = Mock(side_effect=error)
            repo = {"repo": {"full_name": REPO}}
            relabeled = {
                "state": "open",
                "labels": [{"name": "installable"}],
                "head": repo,
                "base": repo,
            }
            fetch = Mock(side_effect=[{"state": "closed"}, relabeled])
            retire_pull_request(Retirement(42), feed, fetch)
        self.assertEqual(fetch.call_count, 2)
        feed.request.assert_called_once()
        feed.deploy.assert_not_called()

    def test_cas_conflict_reloads_and_preserves_concurrent_app(self):
        other = app_catalog("example", "Example Dev", "com.example.development")
        service = FeedServer(empty())
        service.rejected_write = (409, other)
        feed = GitHubUpdateFeed(REPO, "fake", service)
        fetch = Mock(return_value=pull_request())
        progress = BuildStatus("preparing", {"run": 2, "attempt": 1}, SHA)
        publish_status(APP["id"], "pr-42", progress, feed, fetch)
        apps = service.catalog["apps"]
        self.assertEqual([app["id"] for app in apps], ["example", "where"])
        self.assertEqual(apps[0], other["apps"][0])
        self.assertEqual(apps[1]["channels"][0]["name"], "pr-42")
        self.assertEqual(apps[1]["channels"][0]["buildStatus"], progress.metadata())
        self.assertEqual(fetch.call_count, 2)
        self.assertEqual(service.dispatches, 1)

    def test_stale_receipt_never_changes_catalog_or_deploys(self):
        service = FeedServer(empty())
        feed = GitHubUpdateFeed(REPO, "fake", service)
        receipt = {
            "action": "publish",
            "appID": "where",
            "channel": "main",
            "sha": SHA,
            "run": "2",
            "attempt": "1",
            "manifestURL": manifest_url(
                FEED_URL, "where", "main", {"run": 2, "attempt": 1}
            ),
            "ipaURL": asset_url(REPO, "where", "main", {"run": 2, "attempt": 1}),
            "bundleVersion": "1",
        }
        publish_receipt(
            receipt, feed, lambda _: {"object": {"sha": "b" * 40}}, FEED_URL
        )
        self.assertEqual(service.writes, [])
        self.assertEqual(service.dispatches, 0)

    def test_pr_publication_uses_live_title_and_preserves_it_through_retirement(self):
        service = FeedServer(empty())
        feed = GitHubUpdateFeed(REPO, "fake", service)
        title = "Fix **refresh** & keep <older builds> working — 更新"
        fetch = Mock(return_value=pull_request(title))
        publish_receipt(receipt(), feed, fetch, FEED_URL)
        published = service.catalog["apps"][0]["channels"][0]["releases"][0]
        self.assertEqual(published["pullRequestTitle"], title)
        fetch.assert_called_once_with(f"repos/{REPO}/pulls/42")
        self.assertEqual(service.dispatches, 1)
        fetch.return_value = {"state": "closed"}
        publish_receipt(
            {"action": "retire", "appID": "where", "channel": "pr-42"},
            feed,
            fetch,
            FEED_URL,
        )
        retired = service.catalog["apps"][0]["channels"][0]
        self.assertFalse(retired["active"])
        self.assertEqual(retired["releases"][0], published)

    def test_receipt_uses_only_the_final_approved_title_after_each_wait(self):
        waiting = dict(pull_request("Pending"), mergeable=None)
        for final in (pull_request("Ready"), dict(pull_request(), labels=[])):
            with (
                self.subTest(final=final),
                patch("Tools.InstallerKit.distribution_checks.time.sleep") as sleep,
            ):
                fetch = Mock(side_effect=[waiting] * 4 + [final])
                service = FeedServer(empty())
                publish_receipt(
                    receipt(), GitHubUpdateFeed(REPO, "fake", service), fetch, FEED_URL
                )
                self.assertEqual(
                    [call.args[0] for call in sleep.call_args_list], [2, 4, 8, 16]
                )
                self.assertEqual(fetch.call_count, 5)
                if final["labels"]:
                    self.assertEqual(
                        service.catalog["apps"][0]["channels"][0]["releases"][0][
                            "pullRequestTitle"
                        ],
                        "Ready",
                    )
                    self.assertEqual(service.dispatches, 1)
                else:
                    self.assertEqual(service.writes, [])
                    self.assertEqual(service.dispatches, 0)

    def test_conflicted_receipt_discards_permission_and_title_before_reloading(self):
        other = app_catalog("example", "Example Dev", "com.example.development")
        missing = pull_request()
        del missing["title"]
        for code in (409, 422):
            for final in (
                pull_request("B"),
                dict(pull_request(), labels=[]),
                missing,
                pull_request(" "),
            ):
                with self.subTest(code=code, final=final):
                    service = FeedServer(empty())
                    service.rejected_write = (code, other)
                    feed = GitHubUpdateFeed(REPO, "fake", service)
                    fetch = Mock(side_effect=[pull_request("A"), final])
                    if not final.get("title", "").strip():
                        with self.assertRaises((KeyError, ValueError)):
                            publish_receipt(receipt(), feed, fetch, FEED_URL)
                    else:
                        publish_receipt(receipt(), feed, fetch, FEED_URL)
                    self.assertEqual(fetch.call_count, 2)
                    self.assertEqual(
                        service.writes[0]["apps"][0]["channels"][0]["releases"][0][
                            "pullRequestTitle"
                        ],
                        "A",
                    )
                    self.assertEqual(service.catalog["apps"][0], other["apps"][0])
                    if final.get("title") == "B":
                        self.assertEqual(len(service.writes), 2)
                        self.assertEqual(
                            service.catalog["apps"][1]["channels"][0]["releases"][0][
                                "pullRequestTitle"
                            ],
                            "B",
                        )
                        self.assertEqual(service.dispatches, 1)
                    else:
                        self.assertEqual(len(service.writes), 1)
                        self.assertEqual(service.dispatches, 0)

    def test_publication_command_saves_a_catalog_that_renders_the_exact_ipa_manifest(
        self,
    ):
        requests = []
        saved = []

        def transport(request, allow_missing=False):
            requests.append(request)
            if "/git/ref/" in request.full_url:
                return {"object": {"sha": SHA}}
            if request.method == "GET":
                return None
            if request.method == "PUT":
                saved.append(
                    json.loads(base64.b64decode(json.loads(request.data)["content"]))
                )
            return {}

        published = release_record(2, channel="main")
        published["buildDetails"] = {
            "version": "0.9.2",
            "minimumOSVersion": "27.0",
            "sizeBytes": 48300000,
        }
        receipt = {
            **published,
            "action": "publish",
            "appID": "where",
            "channel": "main",
            "run": "2",
            "attempt": "1",
        }
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "receipt.json"
            path.write_text(json.dumps(receipt))
            feed = GitHubUpdateFeed(REPO, "fixture-token", transport)
            with (
                patch(
                    "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed",
                    return_value=feed,
                ),
                patch(
                    "Tools.InstallerKit.installer_update_feed.github_fetch",
                    return_value={"object": {"sha": SHA}},
                ),
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(
                    main(
                        [
                            "--receipt",
                            str(path),
                            "--repository",
                            REPO,
                            "--feed-url",
                            FEED_URL,
                        ]
                    ),
                    0,
                )
            self.assertEqual(stdout.getvalue(), "")
            self.assertEqual(stderr.getvalue(), "")
        self.assertEqual(len(saved), 1)
        self.assertEqual(
            requests[-1].full_url,
            f"https://api.github.com/repos/{REPO}/actions/workflows/installer-pages.yml/dispatches",
        )
        files = build_installer(saved[0], REPO, FEED_URL)
        self.assertEqual(json.loads(files["updates.json"]), saved[0])
        self.assertEqual(
            saved[0]["apps"][0]["channels"][0]["releases"][0]["buildDetails"],
            published["buildDetails"],
        )
        self.assertNotIn(
            "pullRequestTitle", saved[0]["apps"][0]["channels"][0]["releases"][0]
        )
        item = plistlib.loads(files["manifests/where/main/2-1.plist"])["items"][0]
        self.assertEqual(item["assets"][0]["url"], published["ipaURL"])
        self.assertEqual(item["metadata"]["bundle-version"], published["bundleVersion"])

    def test_wrong_build_manifest_fails_before_catalog_or_deployment_mutation(self):
        receipt = {
            **release_record(2, channel="main"),
            "action": "publish",
            "appID": "where",
            "channel": "main",
            "run": "2",
            "attempt": "1",
        }
        receipt["manifestURL"] = manifest_url(
            FEED_URL, "where", "main", {"run": 1, "attempt": 1}
        )
        feed = Mock(repository=REPO)
        fetch = Mock()
        with self.assertRaisesRegex(ValueError, "Manifest URL"):
            publish_receipt(receipt, feed, fetch, FEED_URL)
        self.assertEqual(feed.method_calls, [])
        fetch.assert_not_called()

    def test_invalid_build_details_fail_before_catalog_or_deployment_mutation(self):
        valid = {"version": "0.9.2", "minimumOSVersion": "27.0", "sizeBytes": 48300000}
        invalid = [
            None,
            {},
            {**valid, "version": "<script>"},
            {**valid, "minimumOSVersion": 27},
            {**valid, "sizeBytes": True},
            {**valid, "sizeBytes": -1},
            {**valid, "sizeBytes": 1.5},
        ]
        for details in invalid:
            receipt = {
                **release_record(2, channel="main"),
                "action": "publish",
                "appID": "where",
                "channel": "main",
                "run": "2",
                "attempt": "1",
                "buildDetails": details,
            }
            feed = Mock(repository=REPO)
            fetch = Mock()
            with self.subTest(details=details), self.assertRaises(ValueError):
                publish_receipt(receipt, feed, fetch, FEED_URL)
            self.assertEqual(feed.method_calls, [])
            fetch.assert_not_called()

    def test_cli_missing_receipt_is_noop_and_failure_reports_nonzero(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "receipt.json"
            args = [
                "--receipt",
                str(path),
                "--repository",
                "fixture/Stuff",
                "--feed-url",
                FEED_URL,
            ]
            with (
                redirect_stdout(io.StringIO()) as stdout,
                patch(
                    "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed"
                ) as feed,
            ):
                self.assertEqual(main(args), 0)
                feed.assert_not_called()
                self.assertIn("unchanged", stdout.getvalue())
            path.write_text(
                json.dumps({"action": "retire", "appID": "where", "channel": "pr-42"})
            )
            with (
                patch(
                    "Tools.InstallerKit.installer_update_feed.GitHubUpdateFeed"
                ) as feed,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                feed.return_value.load_for_update.side_effect = ValueError(
                    "write rejected"
                )
                self.assertEqual(main(args), 1)
                self.assertIn("write rejected", stderr.getvalue())
                feed.return_value.deploy.assert_not_called()
