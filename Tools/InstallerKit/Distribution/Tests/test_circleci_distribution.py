from contextlib import redirect_stderr, redirect_stdout
from functools import partial
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile
from unittest.mock import Mock, patch
from urllib.error import HTTPError
from urllib.request import Request

from Tools.Shared.CircleCI.Sources.circleci_pipeline import PendingArchive
from Tools.InstallerKit.Distribution.Sources.circleci_distribution import (
    ArtifactRedirects,
    CircleCI,
    SUPERSEDED_MAIN,
    artifact_url,
    download_ipa,
    main,
    wait_for_archive,
)
from Tools.repository import repository_root
from Tools.Tests.Fixtures.circleci_distribution_fixtures import (
    ARTIFACT_URL,
    DEFINITION,
    PIPELINE,
    PROJECT,
    CircleCIServer,
    setup_workflow,
)
from Tools.InstallerKit.Distribution.Tests.Fixtures.archives import (
    archive_request,
    write_archive,
)


class CircleCIDistributionTests(unittest.TestCase):
    def setUp(self):
        self.server = CircleCIServer()
        self.client = CircleCI(PROJECT, "fixture-api-token", self.server)

    def test_shared_server_import_does_not_load_installer_or_archives(self):
        result = subprocess.run(
            [
                sys.executable,
                "-B",
                "-c",
                """
import sys
from Tools.Tests.Fixtures.circleci_distribution_fixtures import CircleCIServer

CircleCIServer()
print([name for name in sys.modules if name.startswith("Tools.InstallerKit")
    or name == "Tools.Tests.Fixtures.where_distribution_fixtures"])
""",
            ],
            text=True,
            capture_output=True,
            cwd=repository_root(__file__),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "[]")

    def test_command_uses_default_transport_to_retry_discovery_until_its_deadline(self):
        for path, observation in (
            (f"pipeline/{PIPELINE}", "The pipeline lookup returned HTTP 404."),
            (f"pipeline/{PIPELINE}/workflow", "The workflow lookup returned HTTP 404."),
        ):
            for recovers in (True, False):
                with (
                    self.subTest(path=path, recovers=recovers),
                    tempfile.TemporaryDirectory() as temporary,
                ):
                    root = Path(temporary)
                    fixture = root / "fixture.ipa"
                    write_archive(fixture)
                    output = root / "output/app.ipa"
                    outputs = root / "outputs"
                    server = CircleCIServer()
                    lookups = 0
                    downloads = []

                    def open_request(request, **kwargs):
                        nonlocal lookups
                        if request.full_url.endswith(path):
                            lookups += 1
                            if lookups == 1 or not recovers:
                                raise HTTPError(
                                    request.full_url, 404, "secret", {}, io.BytesIO()
                                )
                        if request.full_url == ARTIFACT_URL:
                            downloads.append(request)
                            return io.BytesIO(fixture.read_bytes())
                        response = io.BytesIO(json.dumps(server(request)).encode())
                        response.status = 200
                        return response

                    ticks = iter([0, 0, 15, 30])
                    sleep = Mock()

                    def wait(client, pipeline):
                        return wait_for_archive(
                            client,
                            pipeline,
                            timeout=30,
                            clock=lambda: next(ticks),
                            sleep=sleep,
                        )

                    request = archive_request()
                    with (
                        patch.dict(
                            "os.environ",
                            CIRCLECI_TOKEN="fixture-token",
                            GITHUB_ACTIONS="true",
                        ),
                        patch(
                            "urllib.request.OpenerDirector.open",
                            side_effect=open_request,
                        ),
                        patch(
                            "Tools.InstallerKit.Distribution.Sources.circleci_distribution.wait_for_archive",
                            side_effect=wait,
                        ),
                        patch("sys.stdout", new_callable=io.StringIO) as stdout,
                        patch("sys.stderr", new_callable=io.StringIO) as stderr,
                    ):
                        result = main(
                            [
                                "--project",
                                PROJECT,
                                "--definition",
                                DEFINITION,
                                "--repository",
                                request.repository,
                                "--app",
                                request.app_id,
                                "--sha",
                                request.sha,
                                "--channel",
                                request.channel,
                                "--run",
                                request.run,
                                "--attempt",
                                request.attempt,
                                "--feed-url",
                                request.feed_url,
                                "--output",
                                str(output),
                                "--github-output",
                                str(outputs),
                            ]
                        )
                    self.assertEqual(result, 0 if recovers else 1)
                    if recovers:
                        self.assertEqual(outputs.read_text(), "outcome=archived\n")
                    else:
                        self.assertFalse(outputs.exists())
                    self.assertEqual(lookups, 2)
                    self.assertEqual(sleep.call_count, 1 if recovers else 2)
                    self.assertEqual(
                        sum(call.method == "POST" for call in server.requests), 1
                    )
                    self.assertIn(PIPELINE, stdout.getvalue())
                    self.assertNotIn("secret", stderr.getvalue())
                    self.assertNotIn("fixture-token", stderr.getvalue())
                    if recovers:
                        self.assertEqual(stderr.getvalue(), "")
                        self.assertIn("Retrieved and validated", stdout.getvalue())
                        self.assertEqual(output.read_bytes(), fixture.read_bytes())
                        self.assertEqual(len(downloads), 1)
                    else:
                        diagnostic = stderr.getvalue()
                        self.assertTrue(diagnostic.startswith("::error::CircleCI"))
                        self.assertIn("timed out after 30 seconds", diagnostic)
                        self.assertIn(observation, diagnostic)
                        self.assertIn(
                            f"https://app.circleci.com/pipeline/{PIPELINE}", diagnostic
                        )
                        self.assertIn("rerunning this GitHub workflow", diagnostic)
                        self.assertEqual(downloads, [])
                        self.assertFalse(output.parent.exists())

    def test_default_transport_preserves_http_failures_outside_discovery(self):
        for code in (401, 403, 429, 500):
            with self.subTest(code=code):
                error = HTTPError(
                    "https://circleci.com/secret", code, "secret", {}, io.BytesIO()
                )
                self.addCleanup(error.close)
                with patch("urllib.request.OpenerDirector.open", side_effect=error):
                    with self.assertRaises(HTTPError) as raised:
                        CircleCI(PROJECT, "fixture-token").artifact(PIPELINE)
                self.assertIs(raised.exception, error)

    def test_trigger_uses_trusted_main_and_passes_only_build_metadata(self):
        request = archive_request()
        self.assertEqual(self.client.start(DEFINITION, request), PIPELINE)
        call = self.server.requests[0]
        self.assertEqual(
            json.loads(call.data),
            {
                "definition_id": DEFINITION,
                "config": {"branch": "main"},
                "checkout": {"branch": "main"},
                "parameters": request.parameters,
            },
        )
        self.assertEqual(call.get_header("Circle-token"), "fixture-api-token")
        self.assertNotIn(b"fixture-api-token", call.data)

    def test_only_the_successful_pipeline_job_supplies_the_archive(self):
        self.assertEqual(self.client.artifact(PIPELINE), ARTIFACT_URL)
        self.assertTrue(
            all(call.host == "circleci.com" for call in self.server.requests)
        )

    def test_failed_cancelled_and_unauthorized_workflows_never_fetch_artifacts(self):
        for status in ("failed", "canceled", "unauthorized", "error", "not_run"):
            with self.subTest(status=status):
                self.server.workflows[0]["status"] = status
                self.server.requests.clear()
                with self.assertRaisesRegex(ValueError, status):
                    self.client.artifact(PIPELINE)
                self.assertFalse(
                    any(
                        call.full_url.endswith("/artifacts")
                        for call in self.server.requests
                    )
                )

    def test_wrong_project_configuration_and_ambiguous_workflows_fail_closed(self):
        for changes in (
            {"project_slug": "other/project"},
            {"errors": [{"message": "invalid config"}]},
        ):
            with self.subTest(changes=changes):
                server = CircleCIServer()
                server.pipeline.update(changes)
                with self.assertRaises(ValueError):
                    CircleCI(PROJECT, "token", server).artifact(PIPELINE)
        self.server.workflows *= 2
        with self.assertRaisesRegex(ValueError, "ambiguous"):
            self.client.artifact(PIPELINE)

    def test_missing_wrong_and_duplicate_artifacts_are_rejected(self):
        original = self.server.artifacts[0]
        for artifacts in (
            [],
            [{**original, "path": "other/Where.ipa"}],
            [original, original],
            [{**original, "url": "https://evil.example/app.ipa"}],
        ):
            with self.subTest(artifacts=artifacts):
                self.server.artifacts = artifacts
                with self.assertRaises(ValueError):
                    self.client.artifact(PIPELINE)

    def test_only_a_confirmed_main_supersession_skips_the_signed_handoff(self):
        request = archive_request()
        marker = {"path": SUPERSEDED_MAIN, "url": ARTIFACT_URL}
        ipa = self.server.artifacts[0]
        for channel, head, artifacts, success in (
            ("main", "b" * 40, [marker], True),
            ("main", request.sha, [marker], False),
            ("main", None, [marker], False),
            ("main", "b" * 40, [], False),
            ("main", "b" * 40, [marker, ipa], False),
            ("main", "b" * 40, [marker, marker], False),
            ("pr-42", "b" * 40, [marker], False),
        ):
            with (
                self.subTest(channel=channel, head=head, artifacts=artifacts),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict("os.environ", {"CIRCLECI_TOKEN": "fixture-token"}),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.CircleCI",
                    return_value=self.client,
                ),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.public_github_fetch",
                    return_value={"object": {"sha": head}},
                ),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.download_ipa"
                ) as download,
                redirect_stderr(io.StringIO()),
                redirect_stdout(io.StringIO()),
            ):
                self.server.artifacts = artifacts
                ipa_path = Path(temporary) / "app.ipa"
                outputs = Path(temporary) / "outputs"
                code = main(
                    [
                        "--project",
                        PROJECT,
                        "--definition",
                        DEFINITION,
                        "--repository",
                        request.repository,
                        "--app",
                        request.app_id,
                        "--sha",
                        request.sha,
                        "--channel",
                        channel,
                        "--run",
                        request.run,
                        "--attempt",
                        request.attempt,
                        "--feed-url",
                        request.feed_url,
                        "--output",
                        str(ipa_path),
                        "--github-output",
                        str(outputs),
                    ]
                )
                self.assertEqual(code, 0 if success else 1)
                if success:
                    self.assertEqual(outputs.read_text(), "outcome=superseded\n")
                else:
                    self.assertFalse(outputs.exists())
                self.assertFalse(ipa_path.exists())
                download.assert_not_called()

    def test_polling_waits_for_completion_and_has_a_deadline(self):
        client = Mock()
        client.artifact.side_effect = [PendingArchive.RUNNING, ARTIFACT_URL]
        sleep = Mock()
        self.assertEqual(
            wait_for_archive(client, PIPELINE, clock=lambda: 0, sleep=sleep),
            ARTIFACT_URL,
        )
        sleep.assert_called_once_with(15)
        ticks = iter([0, 0, 16])
        client.artifact.side_effect = None
        client.artifact.return_value = PendingArchive.RUNNING
        with self.assertRaisesRegex(ValueError, "timed out"):
            wait_for_archive(
                client, PIPELINE, timeout=15, clock=lambda: next(ticks), sleep=Mock()
            )

    def test_pagination_escapes_tokens_and_detects_repeated_pages(self):
        transport = Mock(
            side_effect=[{"items": [1], "next_page_token": "a/b?c"}, {"items": [2]}]
        )
        self.assertEqual(CircleCI(PROJECT, "token", transport).items("fixture"), [1, 2])
        self.assertTrue(
            transport.call_args.args[0].full_url.endswith("?page-token=a%2Fb%3Fc")
        )
        transport = Mock(return_value={"items": [], "next_page_token": "repeated"})
        with self.assertRaisesRegex(ValueError, "repeated"):
            CircleCI(PROJECT, "token", transport).items("fixture")

    def test_download_authenticates_only_to_circleci_and_validates_before_publication(
        self,
    ):
        with tempfile.TemporaryDirectory(prefix="archive ü ") as temporary:
            root = Path(temporary)
            fixture = root / "fixture.ipa"
            write_archive(fixture)
            with patch(
                "Tools.InstallerKit.Distribution.Sources.circleci_distribution.build_opener"
            ) as opener:
                opener.return_value.open.return_value = io.BytesIO(fixture.read_bytes())
                download_ipa(
                    ARTIFACT_URL,
                    root / "output/Where.ipa",
                    archive_request(),
                    "fixture-token",
                )
                request = opener.return_value.open.call_args.args[0]
                self.assertEqual(request.get_header("Circle-token"), "fixture-token")
                redirected = ArtifactRedirects().redirect_request(
                    request,
                    None,
                    302,
                    "",
                    {},
                    "https://bucket.s3.amazonaws.com/archive?signature=fixture",
                )
                self.assertEqual(redirected.header_items(), [])
            self.assertEqual(
                (root / "output/Where.ipa").read_bytes(), fixture.read_bytes()
            )

    def test_bad_or_oversized_download_leaves_no_partial_archive(self):
        for contents in (b"not an IPA", b"x" * 21):
            with (
                self.subTest(contents=contents),
                tempfile.TemporaryDirectory() as temporary,
            ):
                destination = Path(temporary) / "Where.ipa"
                with (
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.circleci_distribution.build_opener"
                    ) as opener,
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.circleci_distribution.MAX_IPA_BYTES",
                        20,
                    ),
                ):
                    opener.return_value.open.return_value = io.BytesIO(contents)
                    with self.assertRaises((ValueError, zipfile.BadZipFile)):
                        download_ipa(
                            ARTIFACT_URL,
                            destination,
                            archive_request(),
                            "fixture-token",
                        )
                self.assertEqual(list(Path(temporary).iterdir()), [])

    def test_artifact_urls_and_redirects_reject_http_and_unrelated_hosts(self):
        for url in (
            "http://output.circle-artifacts.com/file",
            "https://circle-artifacts.com.evil.example/file",
            "https://token@output.circle-artifacts.com/file",
            "https://api.github.com/file",
        ):
            with self.subTest(url=url), self.assertRaises(ValueError):
                artifact_url(url)
        with self.assertRaises(ValueError):
            ArtifactRedirects().redirect_request(
                Request(ARTIFACT_URL), None, 302, "", {}, "http://127.0.0.1/file"
            )

    def test_public_command_help_needs_no_credentials_from_an_unrelated_directory(self):
        with tempfile.TemporaryDirectory(prefix="help ü ") as temporary:
            result = subprocess.run(
                [
                    sys.executable,
                    "-m",
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution",
                    "--help",
                ],
                cwd=temporary,
                env={
                    "PATH": "/usr/bin:/bin",
                    "PYTHONPATH": str(repository_root(__file__)),
                    "PYTHONDONTWRITEBYTECODE": "1",
                },
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("--definition", result.stdout)

    def test_command_rejects_missing_token_before_network_or_output(self):
        request = archive_request()
        with (
            tempfile.TemporaryDirectory() as temporary,
            patch.dict("os.environ", {}, clear=True),
            redirect_stderr(io.StringIO()) as stderr,
            patch(
                "Tools.InstallerKit.Distribution.Sources.circleci_distribution.CircleCI.start"
            ) as start,
        ):
            output = Path(temporary) / "Where.ipa"
            self.assertEqual(
                main(
                    [
                        "--project",
                        PROJECT,
                        "--definition",
                        DEFINITION,
                        "--repository",
                        request.repository,
                        "--app",
                        request.app_id,
                        "--sha",
                        request.sha,
                        "--channel",
                        request.channel,
                        "--run",
                        request.run,
                        "--attempt",
                        request.attempt,
                        "--feed-url",
                        request.feed_url,
                        "--output",
                        str(output),
                    ]
                ),
                1,
            )
            self.assertIn(
                "ValueError; archive retrieval did not complete", stderr.getvalue()
            )
            start.assert_not_called()
            self.assertFalse(output.exists())

    def test_command_reports_setup_failure_without_waiting_or_downloading(self):
        request = archive_request()
        for status in ("failed", "canceled"):
            sleep = Mock()
            self.server.pipeline["state"] = "setup"
            self.server.workflows = [setup_workflow(status)]
            with (
                self.subTest(status=status),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict("os.environ", {"CIRCLECI_TOKEN": "fixture-api-token"}),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.CircleCI",
                    return_value=self.client,
                ),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.wait_for_archive",
                    wraps=partial(
                        wait_for_archive,
                        clock=Mock(side_effect=[0, 0, 3601]),
                        sleep=sleep,
                    ),
                ),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.download_ipa"
                ) as download,
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                output = Path(temporary) / "Where.ipa"
                self.assertEqual(
                    main(
                        [
                            "--project",
                            PROJECT,
                            "--definition",
                            DEFINITION,
                            "--repository",
                            request.repository,
                            "--app",
                            request.app_id,
                            "--sha",
                            request.sha,
                            "--channel",
                            request.channel,
                            "--run",
                            request.run,
                            "--attempt",
                            request.attempt,
                            "--feed-url",
                            request.feed_url,
                            "--output",
                            str(output),
                        ]
                    ),
                    1,
                )
                self.assertEqual(
                    stdout.getvalue(),
                    f"Waiting for CircleCI archive pipeline {PIPELINE}\n",
                )
                self.assertEqual(
                    stderr.getvalue(),
                    "error: ValueError; archive retrieval did not complete\n",
                )
                sleep.assert_not_called()
                download.assert_not_called()
                self.assertFalse(output.exists())

    def test_second_app_uses_same_trusted_controller_with_its_own_identity(self):
        from dataclasses import replace

        request = replace(archive_request(), app_id="throw")
        self.client.start(DEFINITION, request)
        payload = json.loads(self.server.requests[0].data)
        self.assertEqual(payload["parameters"]["installer_app"], "throw")
        self.assertEqual(payload["config"], {"branch": "main"})
        self.assertEqual(self.client.artifact(PIPELINE), ARTIFACT_URL)

    def test_command_does_not_echo_transport_headers_or_response_data(self):
        from http.client import BadStatusLine

        request = archive_request()
        body = io.BytesIO()
        for error, diagnostic in (
            (HTTPError("https://host/secret", 403, "secret", {}, body), "HTTP 403"),
            (ValueError("Authorization: secret"), "ValueError"),
            (BadStatusLine("secret"), "BadStatusLine"),
            (OSError("secret"), "OSError"),
        ):
            with (
                self.subTest(error=type(error).__name__),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict("os.environ", {"CIRCLECI_TOKEN": "fixture-token"}),
                redirect_stderr(io.StringIO()) as stderr,
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_distribution.CircleCI.start",
                    side_effect=error,
                ),
            ):
                output = Path(temporary) / "Where.ipa"
                self.assertEqual(
                    main(
                        [
                            "--project",
                            PROJECT,
                            "--definition",
                            DEFINITION,
                            "--repository",
                            request.repository,
                            "--app",
                            request.app_id,
                            "--sha",
                            request.sha,
                            "--channel",
                            request.channel,
                            "--run",
                            request.run,
                            "--attempt",
                            request.attempt,
                            "--feed-url",
                            request.feed_url,
                            "--output",
                            str(output),
                        ]
                    ),
                    1,
                )
                self.assertNotIn("secret", stderr.getvalue())
                self.assertNotIn("fixture-token", stderr.getvalue())
                self.assertIn(diagnostic, stderr.getvalue())
                self.assertFalse(output.exists())
        self.assertTrue(body.closed)
