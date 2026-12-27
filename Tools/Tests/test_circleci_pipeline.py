import io
import unittest
from unittest.mock import Mock
from urllib.error import HTTPError

from Tools.circleci_pipeline import (
    ArchiveTimeout,
    CircleCI,
    wait_for_archive,
)
from Tools.Tests.Fixtures.circleci_distribution_fixtures import (
    PROJECT,
    PIPELINE,
    CircleCIServer,
    ARTIFACT_URL,
    WORKFLOW,
)


class CircleCIPipelineTests(unittest.TestCase):
    def test_workflow_can_appear_between_polls(self):
        server = CircleCIServer()
        pending = server.workflows.pop()

        def publish_workflow(_):
            server.workflows.append(pending)

        self.assertEqual(
            wait_for_archive(
                self.client(server),
                PIPELINE,
                sleep=publish_workflow,
                clock=Mock(side_effect=[0, 0, 15]),
            ),
            ARTIFACT_URL,
        )

    def test_workflow_job_and_artifact_are_configured_by_consumer(self):
        server = CircleCIServer()
        server.workflows[0]["name"] = "Flyover Export"
        server.jobs[0]["name"] = "Export Flyover"
        server.artifacts[0]["path"] = "flyover/atlases.zip"
        client = CircleCI(
            PROJECT,
            "token",
            server,
            workflow="Flyover Export",
            job="Export Flyover",
            artifact="flyover/atlases.zip",
        )
        self.assertEqual(client.artifact(PIPELINE), ARTIFACT_URL)

    def client(self, transport):
        return CircleCI(
            PROJECT,
            "token",
            transport,
            workflow="Installer Archive",
            job="Archive App",
            artifact="installer/app.ipa",
        )

    def test_discovery_404_retries_the_same_pipeline_without_retriggering(self):
        for path in (f"pipeline/{PIPELINE}", f"pipeline/{PIPELINE}/workflow"):
            with self.subTest(path=path):
                server = CircleCIServer()
                missing = True
                error = HTTPError(
                    "https://circleci.com/discovery", 404, "not ready", {}, io.BytesIO()
                )
                self.addCleanup(error.close)

                def transport(request):
                    nonlocal missing
                    if missing and request.full_url.endswith(path):
                        missing = False
                        raise error
                    return server(request)

                sleep = Mock()
                self.assertEqual(
                    wait_for_archive(
                        self.client(transport), PIPELINE, clock=lambda: 0, sleep=sleep
                    ),
                    ARTIFACT_URL,
                )
                sleep.assert_called_once_with(15)
                self.assertTrue(error.closed)
                self.assertTrue(all(call.method == "GET" for call in server.requests))

    def test_persistent_discovery_404_reaches_the_polling_deadline(self):
        for path in (f"pipeline/{PIPELINE}", f"pipeline/{PIPELINE}/workflow"):
            with self.subTest(path=path):
                server = CircleCIServer()

                def transport(request):
                    if request.full_url.endswith(path):
                        raise HTTPError(
                            request.full_url, 404, "not ready", {}, io.BytesIO()
                        )
                    return server(request)

                ticks = iter([0, 0, 15, 30])
                sleep = Mock()
                with self.assertRaisesRegex(ValueError, "timed out"):
                    wait_for_archive(
                        self.client(transport),
                        PIPELINE,
                        timeout=30,
                        clock=lambda: next(ticks),
                        sleep=sleep,
                    )
                self.assertEqual(sleep.call_count, 2)

    def test_timeout_reports_the_last_observation_without_echoing_workflow_data(self):
        server = CircleCIServer()
        server.workflows[0]["status"] = "on_hold"

        def hide_workflow(_):
            server.workflows[0]["name"] = "private workflow data"

        with self.assertRaises(ArchiveTimeout) as raised:
            wait_for_archive(
                self.client(server),
                PIPELINE,
                clock=Mock(side_effect=[0, 0, 15, 3600]),
                sleep=hide_workflow,
            )
        diagnostic = str(raised.exception)
        self.assertIn("timed out after 3600 seconds", diagnostic)
        self.assertIn("did not list the requested workflow", diagnostic)
        self.assertNotIn("private workflow data", diagnostic)

    def test_other_http_failures_propagate_without_retry(self):
        cases = [
            (path, code)
            for path in (f"pipeline/{PIPELINE}", f"pipeline/{PIPELINE}/workflow")
            for code in (401, 403, 429, 500)
        ] + [
            (f"workflow/{WORKFLOW}/job", 404),
            (f"project/{PROJECT}/7/artifacts", 404),
        ]
        for path, code in cases:
            with self.subTest(path=path, code=code):
                server = CircleCIServer()
                error = HTTPError(
                    "https://circleci.com/secret", code, "secret", {}, io.BytesIO()
                )
                self.addCleanup(error.close)

                def transport(request):
                    if request.full_url.endswith(path):
                        raise error
                    return server(request)

                sleep = Mock()
                with self.assertRaises(HTTPError) as raised:
                    wait_for_archive(
                        self.client(transport), PIPELINE, clock=lambda: 0, sleep=sleep
                    )
                self.assertIs(raised.exception, error)
                self.assertFalse(error.closed)
                sleep.assert_not_called()
