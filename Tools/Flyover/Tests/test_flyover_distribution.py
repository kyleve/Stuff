"""Exercise commit admission, the shared poller and the release state transitions."""

from contextlib import redirect_stderr, redirect_stdout
from functools import partial
import io
import json
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

from Tools.Flyover import flyover_distribution as daily
from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_distribution import download
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA, make_archive
from Tools.Flyover.Tests.Support.flyover_release_fixtures import (
    ReleaseStore,
    WHERE,
    REVIEW,
)
from Tools.Testing.circleci_distribution_fixtures import (
    PROJECT,
    DEFINITION,
    CircleCIServer,
    ARTIFACT_URL,
)

RUN_TAG = "flyover-run-" + SHA


class FlyoverDistributionTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.github = ReleaseStore()
        self.apps = [WHERE, REVIEW]
        self.server = CircleCIServer(
            workflow="Flyover Export", job="Export Flyover", artifact=""
        )
        self.server.artifacts = []
        self.files = {}
        for app in self.apps:
            url = f"{ARTIFACT_URL}/{app.app_id}"
            self.files[url] = make_archive(
                self.root / app.app_id, Capture(app.app_id, SHA)
            )
            self.server.artifacts.append(
                {"path": f"flyover/{app.app_id}/capture.zip", "url": url}
            )
        self.logs = io.StringIO()

    def run_daily(self, *args, transport=None, run_sha=SHA):
        environment = {
            "CIRCLECI_PROJECT": PROJECT,
            "CIRCLECI_PIPELINE": DEFINITION,
            "GITHUB_REPOSITORY": "owner/repo",
            "GITHUB_RUN_ID": "12",
            "GITHUB_RUN_ATTEMPT": "1",
            "GITHUB_SHA": run_sha,
            "CIRCLECI_TOKEN": "fixture-api-token",
        }
        with (
            patch.dict("os.environ", environment),
            patch.object(daily, "GitHub", return_value=self.github),
            patch.object(daily, "load_apps", return_value=self.apps),
            patch.object(
                daily,
                "CapturePipeline",
                partial(daily.CapturePipeline, transport=transport or self.server),
            ),
            patch.object(
                daily,
                "download",
                side_effect=lambda url, path, token: shutil.copyfile(
                    self.files[url], path
                ),
            ),
            redirect_stderr(self.logs),
            redirect_stdout(self.logs),
        ):
            return daily.main(["--sha", SHA, *args])

    def test_reservation_survives_a_lost_start_and_late_success(self):
        def lose_reply(request):
            self.server(request)
            raise TimeoutError("signed-url fixture-api-token")

        self.assertEqual(self.run_daily(transport=lose_reply), 1)
        self.assertEqual(self.github.refs, {RUN_TAG: SHA})
        self.assertEqual(self.run_daily(), 0)
        self.assertEqual(len(self.server.requests), 1)
        self.assertNotIn("signed-url", self.logs.getvalue())
        self.assertNotIn("fixture-api-token", self.logs.getvalue())
        self.assertEqual(self.github.pages, 0)

    def test_only_a_proven_rejection_releases_the_reservation(self):
        def reject(request):
            raise HTTPError("signed-url", 403, "secret", {}, io.BytesIO())

        self.assertEqual(self.run_daily(transport=reject), 1)
        self.assertEqual(self.github.refs, {})
        self.assertEqual(self.run_daily(), 0, self.logs.getvalue())
        self.assertEqual(self.github.pages, 1)
        self.assertEqual(
            json.loads(self.server.requests[0].data)["parameters"],
            {"flyover_export": "true", "flyover_sha": SHA},
        )
        self.assertEqual(len(self.github.rows), 2)
        self.assertEqual(self.run_daily(), 0)
        self.github.rows.clear()
        # A retained app tag is sufficient evidence even after pruning the release.
        del self.github.refs[RUN_TAG]
        self.assertEqual(self.run_daily(), 0)
        self.github.add(Capture("where", SHA), b"draft", published=None)
        self.github.refs.clear()
        self.assertEqual(self.run_daily(), 0)
        self.assertEqual(sum(r.method == "POST" for r in self.server.requests), 1)
        self.assertEqual(self.github.pages, 1)

    def test_conflicting_app_tag_blocks_dispatch_even_with_an_existing_reservation(
        self,
    ):
        self.github.refs[Capture("where", SHA).tag] = "b" * 40
        self.assertEqual(self.run_daily(), 1)
        self.github.refs[RUN_TAG] = SHA
        self.assertEqual(self.run_daily(), 1)
        self.assertFalse(self.server.requests)

    def test_stale_run_cannot_reserve_a_later_checkout(self):
        self.assertEqual(self.run_daily(run_sha="b" * 40), 1)
        self.assertFalse(self.github.refs)
        self.assertFalse(self.server.requests)

    def test_publish_while_new_drafts_are_missing_from_the_release_list(self):
        with patch.object(self.github, "releases", return_value=[]):
            self.assertEqual(self.run_daily(), 0, self.logs.getvalue())
        self.assertCountEqual(
            [r.capture for r in self.github.releases() if r.published],
            [Capture(app.app_id, SHA) for app in self.apps],
        )
        self.assertEqual(self.github.pages, 1)

    def test_upload_rejects_a_draft_returned_for_a_different_capture(self):
        self.apps = [WHERE]
        api = self.github.api

        def wrong_capture(path, *options):
            response = api(path, *options)
            if path == "releases":
                response["tag_name"] = Capture(REVIEW.app_id, SHA).tag
            return response

        with patch.object(self.github, "api", side_effect=wrong_capture):
            self.assertEqual(self.run_daily(), 1)
        self.assertFalse(self.github.assets)
        self.assertEqual(self.github.pages, 0)

    def test_lost_upload_does_not_retry_if_the_draft_ceases_to_be_a_prerelease(self):
        self.apps = [WHERE]

        def change_draft(draft, archive):
            self.github.rows[draft.identifier]["prerelease"] = False
            raise TimeoutError()

        with patch.object(self.github, "upload", side_effect=change_draft) as upload:
            self.assertEqual(self.run_daily(), 1)
        upload.assert_called_once()
        self.assertEqual(self.github.pages, 0)

    def test_failed_pages_request_reports_the_published_apps_and_recovery(self):
        with patch.object(self.github, "request_pages", side_effect=OSError("secret")):
            self.assertEqual(self.run_daily(), 1)
        self.assertTrue(all(row.published for row in self.github.releases()))
        self.assertIn("Published where, mrreview", self.logs.getvalue())
        self.assertIn("Start App Install Site on main", self.logs.getvalue())
        self.assertNotIn("secret", self.logs.getvalue())

    def test_failed_workflow_hands_off_nothing(self):
        self.server.workflows[0]["status"] = "failed"
        self.assertEqual(self.run_daily(), 1)
        self.assertEqual(self.github.refs, {RUN_TAG: SHA})
        self.assertEqual(self.github.rows, {})
        self.assertEqual(self.github.pages, 0)

    def test_bad_result_does_not_suppress_a_sibling_or_hide_daily_failure(self):
        for problem in ("missing", "duplicate", "corrupt", "upload"):
            with self.subTest(problem=problem):
                self.github = ReleaseStore()
                items = self.server.artifacts.copy()
                if problem == "missing":
                    items.pop()
                elif problem == "duplicate":
                    items.append(items[-1])
                elif problem == "corrupt":
                    items[-1] = dict(items[-1], url=items[0]["url"])

                def upload(draft, path):
                    if problem == "upload" and draft.capture.app_id == "mrreview":
                        raise OSError("signed-url")
                    ReleaseStore.upload(self.github, draft, path)

                with (
                    patch.object(self.server, "artifacts", items),
                    patch.object(self.github, "upload", side_effect=upload),
                ):
                    self.assertEqual(self.run_daily(), 1)
                self.assertEqual(self.github.pages, 1, self.logs.getvalue())
                self.assertEqual(
                    [r.capture.app_id for r in self.github.releases() if r.published],
                    ["where"],
                )
                self.assertIn("mrreview", self.logs.getvalue())
                self.assertNotIn("signed-url", self.logs.getvalue())
                self.apps.reverse()

    def test_retry_only_the_missing_upload_and_reconcile_both_lost_replies(self):
        self.apps = [WHERE]
        uploads = []

        def upload(draft, archive):
            uploads.append(archive.read_bytes())
            if len(uploads) == 2:
                ReleaseStore.upload(self.github, draft, archive)
            raise TimeoutError()

        def finish(draft):
            ReleaseStore.publish(self.github, draft)
            raise TimeoutError()

        with (
            patch.object(self.github, "upload", side_effect=upload),
            patch.object(self.github, "publish", side_effect=finish) as publish,
        ):
            self.assertEqual(self.run_daily(), 0, self.logs.getvalue())
        self.assertEqual(len(uploads), 2)
        self.assertEqual(uploads[0], uploads[1])
        publish.assert_called_once()
        self.assertEqual(self.github.pages, 1)

    def test_manual_recovery_of_a_complete_draft_checks_origin_and_keeps_the_sibling(
        self,
    ):
        with patch.object(self.github, "main", side_effect=[SHA, SHA, "b" * 40]):
            self.assertEqual(self.run_daily(), 1)
        self.assertEqual(self.github.pages, 1)
        before = self.github.releases()
        self.assertIsNotNone(before[0].published)
        self.assertIsNone(before[1].published)
        for override in ({"head_branch": "feature"}, {"head_sha": "b" * 40}):
            with patch.dict(self.github.run, override):
                self.assertEqual(self.run_daily("--recover", "mrreview"), 1)
        self.assertEqual(
            self.run_daily("--recover", "mrreview"), 0, self.logs.getvalue()
        )
        self.assertEqual(self.github.pages, 2)
        self.assertEqual(before[0], self.github.releases()[0])
        self.assertEqual(sum(r.method == "POST" for r in self.server.requests), 1)
        self.assertEqual(self.run_daily("--recover", "mrreview"), 1)
        self.assertEqual(self.github.pages, 2)

    def test_download_is_bounded_and_does_not_redirect_credentials(self):
        with (
            tempfile.TemporaryDirectory() as temporary,
            patch("Tools.Flyover.flyover_distribution.build_opener") as opener,
            patch("Tools.Flyover.flyover_distribution.MAX_BYTES", 2),
        ):
            opener.return_value.open.return_value = io.BytesIO(b"123")
            with self.assertRaisesRegex(ValueError, "size budget"):
                download(
                    "https://output.circle-artifacts.com/atlas",
                    Path(temporary) / "atlas.zip",
                    "token",
                )
            request = opener.return_value.open.call_args.args[0]
            self.assertEqual(request.headers, {})
            self.assertEqual(request.get_header("Circle-token"), "token")
