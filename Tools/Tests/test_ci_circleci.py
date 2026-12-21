import contextlib
import io
from itertools import combinations
import json
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

from Tools import ci_circleci
from Tools.ci_changes import Decision
from Tools.Tests.ci_test_support import GitRepository


PIPELINE_ID = "207b800f-996b-4496-a121-3a17d71f6e9e"
PUSH_SHA = "1" * 40
FULL = {"validation_scope": "full"}
SKIP = {"validation_scope": "skip"}
MR_REVIEW = {"validation_scope": "mr_review"}
WHERE_CORE = {"validation_scope": "where_core"}
MAIN_PUSH = {
    "CI_EVENT": "push",
    "CI_CHECKOUT_SHA": PUSH_SHA,
    "CI_BRANCH": "main",
    "CI_REPOSITORY": "kyleve/Stuff",
    "CIRCLE_PIPELINE_ID": PIPELINE_ID,
}
PUSH_VALUES = {
    "pipeline.id": PIPELINE_ID,
    "pipeline.event.name": "push",
    "pipeline.git.branch": "main",
    "pipeline.git.repo_url": "https://github.com/kyleve/Stuff",
    "pipeline.git.revision": PUSH_SHA,
    "pipeline.trigger_parameters.github_app.forced": "false",
}


class CICircleCITests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="CI continuation ü ")
        self.addCleanup(temporary.cleanup)
        self.repo = GitRepository(temporary.name)
        self.repo.write("README.md", "Revised docs\n")
        head = self.repo.commit()
        self.environment = {
            "CI_EVENT": "pull_request",
            "CI_BASE_SHA": self.repo.base,
            "CI_HEAD_SHA": head,
            "CIRCLE_CONTINUATION_KEY": "synthetic-secret",
        }

    def request(self, **environment):
        requests = []
        with contextlib.redirect_stderr(io.StringIO()):
            ci_circleci.continue_pipeline(
                self.repo.root, {**self.environment, **environment}, requests.append
            )
        self.assertEqual(len(requests), 1)
        request = requests[0]
        self.assertEqual(
            request.full_url, "https://circleci.com/api/v2/pipeline/continue"
        )
        self.assertEqual(request.method, "POST")
        self.assertEqual(request.get_header("Content-type"), "application/json")
        return json.loads(request.data)

    def test_documentation_passes_only_validation_parameters(self):
        payload = self.request()
        self.assertEqual(payload["parameters"], SKIP)
        self.assertEqual(payload["configuration"], "version: 2.1\n")
        self.assertEqual(payload["continuation-key"], "synthetic-secret")

    def test_subway_mosaic_requires_no_mac_until_another_input_changes(self):
        self.repo.write("SubwayMosaic/src/sign.ts", "sign")
        head = self.repo.commit()
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], SKIP)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )
        self.repo.write("package-lock.json", "shared")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], FULL
        )

    def test_mr_review_and_docs_select_one_mac_until_another_input_changes(self):
        self.repo.write("MrReview/MrReviewUI/Sources/Reader.swift", "// reader\n")
        head = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertFalse((self.repo.root / "MrReview/Tools/test.rb").exists())
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], MR_REVIEW)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )
        self.repo.write("app.py", "mixed = True\n")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], FULL
        )

    def test_where_core_tests_with_or_without_a_model_select_one_mac(self):
        self.repo.write("Where/WhereCore/Tests/ReconcileTests.swift", "// test\n")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], WHERE_CORE
        )
        self.repo.write("Where/Specifications/LogRouting/manifest.json", "{}")
        self.repo.write("Where/Specifications/LogRouting/LogRouting.tla", "model")
        head = self.repo.commit()
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], WHERE_CORE)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )
        self.repo.write("Where/WhereCore/Sources/Reconcile.swift", "// code\n")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], FULL
        )

    def test_tla_only_needs_no_mac_in_the_sparse_setup_checkout(self):
        self.repo.write("Where/Specifications/LogRouting/manifest.json", "{}")
        self.repo.write("Where/Specifications/LogRouting/LogRouting.tla", "model")
        head = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertFalse((self.repo.root / "Where").exists())
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], SKIP)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )

    def test_manual_unverified_push_and_publication_requests_keep_full_ci(self):
        for environment in (
            {"CI_MANUAL_FULL_GATE": "true"},
            {"CI_EVENT": "push"},
            {"CI_EVENT": "api"},
            {"CI_BASE_SHA": "<nil>"},
        ):
            with self.subTest(environment=environment):
                self.assertEqual(
                    self.request(**environment)["parameters"],
                    FULL,
                )

    def test_conflicting_shortcuts_keep_full_ci(self):
        flags = (
            "skip_validation",
            "mr_review_only",
            "subway_mosaic_only",
            "tla_only",
            "where_core_only",
        )
        with patch.object(ci_circleci, "classify_changes") as classify:
            for pair in combinations(flags, 2):
                with self.subTest(pair=pair):
                    classify.return_value = Decision(
                        reason="conflicting scopes",
                        **{flag: flag in pair for flag in flags},
                    )
                    self.assertEqual(self.request()["parameters"], FULL)

    def test_pull_request_number_reaches_the_shared_classifier(self):
        with patch.object(ci_circleci, "classify_changes") as classify:
            classify.return_value = Decision(True, "verified earlier PR run")
            self.assertEqual(self.request(CI_PR_NUMBER="754")["parameters"], SKIP)
        self.assertEqual(classify.call_args.kwargs["pr_number"], "754")

    def test_main_push_classifies_the_revision_and_force_flag_from_the_provider(self):
        with (
            patch.object(
                ci_circleci, "public_circleci_get", return_value=PUSH_VALUES
            ) as get,
            patch.object(ci_circleci, "classify_changes") as classify,
        ):
            classify.return_value = Decision(True, "verified merge")
            payload = self.request(**MAIN_PUSH)
        get.assert_called_once_with(f"pipeline/{PIPELINE_ID}/values")
        classify.assert_called_once_with(
            self.repo.root,
            event="push",
            push_forced="false",
            branch="main",
            base="",
            head=PUSH_SHA,
            repository="kyleve/Stuff",
            pr_number="",
            force=False,
        )
        self.assertEqual(payload["parameters"], SKIP)

    def test_incomplete_or_mismatched_push_evidence_cannot_establish_a_normal_push(
        self,
    ):
        for field in PUSH_VALUES:
            values = {k: v for k, v in PUSH_VALUES.items() if k != field}
            with (
                self.subTest(missing=field),
                patch.object(ci_circleci, "public_circleci_get", return_value=values),
            ):
                self.assertEqual(ci_circleci.push_forced(MAIN_PUSH), "")
        with patch.object(
            ci_circleci,
            "public_circleci_get",
            return_value={**PUSH_VALUES, "pipeline.git.revision": "2" * 40},
        ):
            self.assertEqual(ci_circleci.push_forced(MAIN_PUSH), "")
        with patch.object(
            ci_circleci,
            "public_circleci_get",
            return_value={
                **PUSH_VALUES,
                "pipeline.trigger_parameters.github_app.forced": "true",
            },
        ):
            self.assertEqual(ci_circleci.push_forced(MAIN_PUSH), "true")

    def test_lookup_failure_continues_full_validation(self):
        body = io.BytesIO()
        for error in (
            OSError("unavailable"),
            HTTPError("https://circleci.com", 403, "unavailable", {}, body),
        ):
            with (
                self.subTest(error=type(error).__name__),
                patch.object(ci_circleci, "public_circleci_get", side_effect=error),
            ):
                self.assertEqual(self.request(**MAIN_PUSH)["parameters"], FULL)
        self.assertTrue(body.closed)

    def test_only_normal_main_push_events_request_provider_evidence(self):
        for overrides in (
            {"CI_EVENT": "api"},
            {"CI_EVENT": "pull_request"},
            {"CI_BRANCH": "topic"},
            {"CI_MANUAL_FULL_GATE": "true"},
            {"CIRCLE_PIPELINE_ID": "../invalid"},
        ):
            with (
                self.subTest(overrides=overrides),
                patch.object(ci_circleci, "public_circleci_get") as get,
            ):
                self.assertEqual(
                    ci_circleci.push_forced({**MAIN_PUSH, **overrides}), ""
                )
                get.assert_not_called()

    def test_missing_key_or_configuration_never_posts(self):
        requests = []
        with contextlib.redirect_stderr(io.StringIO()):
            with self.assertRaises(ValueError):
                ci_circleci.continue_pipeline(self.repo.root, {}, requests.append)
            (self.repo.root / ".circleci/continue.yml").unlink()
            with self.assertRaises(FileNotFoundError):
                ci_circleci.continue_pipeline(
                    self.repo.root, self.environment, requests.append
                )
        self.assertEqual(requests, [])

    def test_command_failure_is_nonzero_and_never_discloses_transport_data(self):
        body = io.BytesIO()
        errors = (
            HTTPError("https://circleci.com", 403, "synthetic-secret", {}, body),
            OSError("synthetic-secret"),
            ValueError("synthetic-secret"),
        )
        for error in errors:
            with self.subTest(error=type(error).__name__):
                stdout, stderr = io.StringIO(), io.StringIO()
                with (
                    patch.object(
                        ci_circleci, "repository_root", return_value=self.repo.root
                    ),
                    patch.dict(ci_circleci.os.environ, self.environment, clear=True),
                    patch.object(ci_circleci, "request_json", side_effect=error),
                    contextlib.redirect_stdout(stdout),
                    contextlib.redirect_stderr(stderr),
                ):
                    status = ci_circleci.main()
                self.assertEqual(status, 1)
                self.assertEqual(stdout.getvalue(), "")
                self.assertIn("continuation failed", stderr.getvalue())
                self.assertNotIn("synthetic-secret", stderr.getvalue())
        self.assertTrue(body.closed)

    def test_command_reports_success_only_after_continuation(self):
        stdout, stderr = io.StringIO(), io.StringIO()
        with (
            patch.object(ci_circleci, "repository_root", return_value=self.repo.root),
            patch.dict(ci_circleci.os.environ, self.environment, clear=True),
            patch.object(ci_circleci, "request_json", return_value={}) as transport,
            contextlib.redirect_stdout(stdout),
            contextlib.redirect_stderr(stderr),
        ):
            status = ci_circleci.main()
        self.assertEqual(status, 0)
        self.assertEqual(transport.call_count, 1)
        self.assertEqual(stdout.getvalue(), "CircleCI pipeline continued.\n")
        self.assertNotIn("synthetic-secret", stderr.getvalue())
