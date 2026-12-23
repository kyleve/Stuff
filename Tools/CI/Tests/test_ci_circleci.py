import base64
import contextlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

from Tools.CI import ci_circleci, ci_circleci_policy, web_evidence
from Tools.repository import repository_root
from Tools.CI.ci_changes import Decision
from Tools.CI.Tests.ci_test_support import GitRepository
from Tools.Tests.model_fixture import write_model


PIPELINE_ID = "207b800f-996b-4496-a121-3a17d71f6e9e"
PUSH_SHA = "1" * 40
FULL = {"validation_scope": "full"}
SKIP = {"validation_scope": "skip"}
MR_REVIEW = {"validation_scope": "mr_review"}
CANDIDATE = {"validation_scope": "candidate"}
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
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory(prefix="CI continuation ü ")
        cls.addClassCleanup(temporary.cleanup)
        cls.seed = GitRepository(temporary.name)
        cls.seed.write("README.md", "Revised docs\n")
        cls.head = cls.seed.commit()

    def setUp(self):
        # Native fixtures have no merge ref or workspace catalog. They also
        # exercise continuation when web assignment evidence is unavailable.
        web = patch.object(ci_circleci, "web_assignment", side_effect=ValueError)
        web.start()
        self.addCleanup(web.stop)
        self.repo = self.seed.copy_for(self)
        self.environment = {
            "CI_PIPELINE_ID": PIPELINE_ID,
            "CIRCLE_WORKFLOW_ID": "6c4e414d-eff1-4249-af40-1344ebb18b79",
            "CIRCLE_WORKFLOW_JOB_ID": "9145782f-b226-4301-a77e-28382c993b2b",
            "CI_EVENT": "pull_request",
            "CI_BASE_REF": "main",
            "CI_BASE_SHA": self.repo.base,
            "CI_HEAD_SHA": self.head,
            "CI_REPOSITORY": "example/Stuff",
            "CI_PR_NUMBER": "754",
            "CI_CHECKOUT_SHA": self.head,
            "CIRCLE_CONTINUATION_KEY": "synthetic-secret",
        }

    def test_fresh_setup_and_two_file_skip_checkouts(self):
        self.request()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        subprocess.run(
            [sys.executable, "-E", "-s", "-c", "import Tools.CI.ci_circleci"],
            cwd=self.repo.root,
            check=True,
        )
        with tempfile.TemporaryDirectory() as directory:
            tools = Path(directory) / "Tools/CI"
            tools.mkdir(parents=True)
            for name in ("ci_circleci_policy.py", "ci_decision.py"):
                shutil.copyfile(self.repo.root / "Tools/CI" / name, tools / name)
            command = [
                sys.executable,
                "-E",
                "-s",
                "-m",
                "Tools.CI.ci_circleci_policy",
                "skip",
            ]
            env = {**self.continuation, "CIRCLECI": "true"}
            subprocess.run(command, cwd=directory, env=env, check=True)
            result = subprocess.run(
                command,
                cwd=directory,
                env={**env, "CI_HEAD_SHA": self.repo.base},
                capture_output=True,
            )
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(b"Stale or invalid", result.stderr)

    def request(self, **environment):
        requests = []
        if "CI_HEAD_SHA" in environment:
            environment.setdefault("CI_CHECKOUT_SHA", environment["CI_HEAD_SHA"])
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
        payload = json.loads(request.data)
        params = payload["parameters"]
        event = environment.get("CI_EVENT", self.environment["CI_EVENT"])
        active = (
            event in ("pull_request", "push")
            or environment.get("CI_MANUAL_FULL_GATE") == "true"
        )
        self.assertEqual(params.pop("web_scope"), "run" if active else "skip")
        self.continuation = {
            **self.environment,
            **environment,
            "CI_OWNERSHIP_RESULT": params.pop("ownership_result"),
            "CI_VALIDATION_SCOPE": params["validation_scope"],
        }
        self.setup = ci_circleci_policy.setup_result(self.continuation)
        diagnostic = self.repo.root / "ci-setup-decision.json"
        self.diagnostic = json.loads(diagnostic.read_text())
        diagnostic.unlink()
        return payload

    def test_shortcuts_require_the_checked_decision_for_this_exact_route(self):
        self.request()
        env = {**self.continuation, "CIRCLECI": "true"}
        ci_circleci_policy.verify_shortcut(env, "skip")
        for scope in ("skip", "mr_review"):
            for token in (
                "",
                env["CI_OWNERSHIP_RESULT"],
                ci_circleci_policy.handoff(
                    env, "full", "violation", env["CIRCLE_WORKFLOW_JOB_ID"]
                ),
            ):
                if scope == "skip" and token == env["CI_OWNERSHIP_RESULT"]:
                    continue
                with (
                    self.subTest(scope=scope, token=token),
                    self.assertRaises(ValueError),
                ):
                    ci_circleci_policy.verify_shortcut(
                        {
                            **env,
                            "CI_VALIDATION_SCOPE": scope,
                            "CI_OWNERSHIP_RESULT": token,
                        },
                        scope,
                    )

    def test_setup_violation_and_unavailable_evidence_are_distinct_full_requests(self):
        self.repo.write("Guides/.ciconfig", '{"version":1,"skip":true}')
        head = self.repo.commit()
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], FULL)
        self.assertEqual(self.setup["result"], "violation")
        self.assertEqual(self.diagnostic["reason"], "invalid_policy")
        self.assertEqual(self.diagnostic["checkout"], head)
        for key in (
            "CI_PIPELINE_ID",
            "CI_CHECKOUT_SHA",
            "CI_PR_NUMBER",
            "CI_EVENT",
            "CI_REPOSITORY",
            "CI_BASE_SHA",
            "CI_HEAD_SHA",
            "CI_OWNERSHIP_RESULT",
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                ci_circleci_policy.setup_result({**self.continuation, key: ""})
        token = self.continuation["CI_OWNERSHIP_RESULT"]
        with self.assertRaises(ValueError):
            ci_circleci_policy.setup_result(
                {
                    **self.continuation,
                    "CI_OWNERSHIP_RESULT": token.replace("violation", "checked"),
                }
            )
        with patch.object(
            ci_circleci, "classify_changes", side_effect=TimeoutError("secret")
        ):
            self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], FULL)
        self.assertEqual(self.setup["result"], "unavailable")
        self.assertEqual(self.diagnostic["reason"], "unavailable_evidence")
        self.assertNotIn("secret", json.dumps(self.diagnostic))

    def test_non_pr_handoff_survives_circleci_missing_pr_fields(self):
        fields = ("CI_PR_NUMBER", "CI_BASE_SHA", "CI_HEAD_SHA")
        for event in ("push", "api", "schedule"):
            with self.subTest(event=event):
                self.request(
                    CI_EVENT=event,
                    CI_MANUAL_FULL_GATE="true" if event == "api" else "false",
                    CI_CHECKOUT_SHA=self.environment["CI_CHECKOUT_SHA"],
                    **dict.fromkeys(fields, "<nil>"),
                )
                worker = {**self.continuation, **dict.fromkeys(fields, "")}
                self.assertEqual(ci_circleci_policy.setup_result(worker), self.setup)
                self.assertEqual(self.diagnostic["pr"], "")
                self.assertEqual(self.diagnostic["base"], "")
                self.assertEqual(self.diagnostic["head"], worker["CI_CHECKOUT_SHA"])
                for key in (*fields, "CI_CHECKOUT_SHA", "CI_EVENT", "CI_PIPELINE_ID"):
                    with self.subTest(key=key), self.assertRaises(ValueError):
                        ci_circleci_policy.setup_result({**worker, key: "changed"})

    def test_pr_handoff_never_normalizes_a_missing_pr_identity(self):
        self.request()
        for key in ("CI_BASE_SHA", "CI_HEAD_SHA", "CI_PR_NUMBER"):
            malformed = {**self.continuation, key: "<nil>"}
            malformed["CI_OWNERSHIP_RESULT"] = ci_circleci_policy.handoff(
                malformed, "skip", "checked", malformed["CIRCLE_WORKFLOW_JOB_ID"]
            )
            with self.subTest(key=key), self.assertRaises(ValueError):
                ci_circleci_policy.setup_result({**malformed, key: ""})

    def test_manual_gate_is_an_intentional_control(self):
        self.assertEqual(self.request(CI_MANUAL_FULL_GATE="true")["parameters"], FULL)
        self.assertEqual(self.setup["result"], "control")
        self.assertEqual(self.diagnostic["reason"], "intentional_full")

    def test_documentation_passes_only_validation_parameters(self):
        payload = self.request()
        self.assertEqual(payload["parameters"], SKIP)
        self.assertEqual(payload["configuration"], "version: 2.1\n")
        self.assertEqual(payload["continuation-key"], "synthetic-secret")

    def test_reports_and_tool_tests_skip_macs_until_a_shared_input_changes(self):
        self.repo.write("Tools/Reports/ci_cost.py", "# report")
        self.repo.write("Tools/Reports/Tests/test_ci_cost.py", "# test")
        head = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], SKIP)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )
        self.repo.write("Tools/Tests/Fixtures/installer_update_fixtures.py", "# HTML")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], CANDIDATE
        )

    def test_independent_workers_skip_ios_but_never_hide_another_input(self):
        for path in (
            "Web/Flyover/src/app.ts",
            ".bumper/Tests/Rules.swift",
            ".circleci/Tests/test_worker.py",
        ):
            with self.subTest(path=path):
                self.repo.write(path, "input")
                self.assertEqual(
                    self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], SKIP
                )
                self.repo.write("Apple/Shared/Flyover/Sources/View.swift", "native")
                self.assertEqual(
                    self.request(CI_HEAD_SHA=self.repo.commit())["parameters"],
                    CANDIDATE,
                )
                self.repo.git("rm", path, "Apple/Shared/Flyover/Sources/View.swift")
                self.repo.commit()

    def test_subway_mosaic_requires_no_mac_until_another_input_changes(self):
        self.repo.write("Web/SubwayMosaic/src/sign.ts", "sign")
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
        self.assertEqual(self.diagnostic["reason"], "global_input")

    def test_mr_review_and_docs_select_one_mac_until_another_input_changes(self):
        self.repo.write(
            "Apple/Apps/MrReview/MrReviewUI/Sources/Reader.swift", "// reader\n"
        )
        head = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertFalse(
            (self.repo.root / "Apple/Apps/MrReview/Tools/test.rb").exists()
        )
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], MR_REVIEW)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )
        self.repo.write("app.py", "mixed = True\n")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], CANDIDATE
        )

    def test_native_edits_with_or_without_models_select_a_candidate(self):
        self.repo.write(
            "Apple/Apps/Where/WhereCore/Tests/ReconcileTests.swift", "// test\n"
        )
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], CANDIDATE
        )
        write_model(self.repo.root, "LogRouting")
        head = self.repo.commit()
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], CANDIDATE)
        self.assertEqual(
            self.request(CI_HEAD_SHA=head, CI_MANUAL_FULL_GATE="true")["parameters"],
            FULL,
        )
        self.repo.write(
            "Apple/Apps/Where/WhereCore/Sources/Reconcile.swift", "// code\n"
        )
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], CANDIDATE
        )

    def test_models_need_no_mac_in_the_sparse_setup_checkout(self):
        write_model(self.repo.root, "LogRouting")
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

    def test_incomplete_event_empty_diff_or_broken_preflight_prohibits_a_candidate(
        self,
    ):
        self.repo.write("Apple/Apps/Where/WhereUI/Tests/Example.swift", "Test")
        head = self.repo.commit()
        self.assertEqual(self.request(CI_HEAD_SHA=head)["parameters"], CANDIDATE)
        for override in (
            {"CI_PR_NUMBER": "0"},
            {"CI_REPOSITORY": ""},
            {"CI_CHECKOUT_SHA": self.repo.base},
            {"CI_BASE_SHA": head},
            {"CI_BASE_SHA": "1" * 40},
            {"CI_MANUAL_FULL_GATE": "true"},
        ):
            with self.subTest(override=override):
                self.assertEqual(
                    self.request(CI_HEAD_SHA=head, **override)["parameters"], FULL
                )
        self.repo.write("Specifications/Where/Model/manifest.json", "{}")
        self.assertEqual(
            self.request(CI_HEAD_SHA=self.repo.commit())["parameters"], FULL
        )

    def test_reused_proof_cannot_override_invalid_event_or_checkout(self):
        with patch.object(
            ci_circleci, "classify_changes", return_value=Decision("reused", "verified")
        ):
            for override in (
                {"CI_CHECKOUT_SHA": self.repo.base},
                {"CI_PR_NUMBER": ""},
                {"CI_BASE_SHA": "unknown"},
                {"CI_REPOSITORY": ""},
                {"CI_MANUAL_FULL_GATE": "true"},
                {"CI_EVENT": "api"},
                {"CI_EVENT": "push", "CI_BRANCH": "main"},
            ):
                with self.subTest(override=override):
                    self.assertEqual(self.request(**override)["parameters"], FULL)

    def test_internal_classification_failure_still_continues_full_once(self):
        with patch.object(
            ci_circleci, "classify_changes", side_effect=TimeoutError("failed")
        ):
            self.assertEqual(self.request()["parameters"], FULL)

    def test_stale_sparse_checkout_prohibits_a_skip(self):
        self.repo.git("checkout", "--detach", self.repo.base)
        self.assertEqual(self.request()["parameters"], FULL)

    def test_pull_request_number_reaches_the_shared_classifier(self):
        with patch.object(ci_circleci, "classify_changes") as classify:
            classify.return_value = Decision("reused", "verified earlier PR run")
            self.assertEqual(self.request(CI_PR_NUMBER="754")["parameters"], SKIP)
        self.assertEqual(classify.call_args.kwargs["pr_number"], "754")

    def test_main_push_classifies_the_revision_and_force_flag_from_the_provider(self):
        sha = self.environment["CI_CHECKOUT_SHA"]
        values = {**PUSH_VALUES, "pipeline.git.revision": sha}
        with (
            patch.object(
                ci_circleci, "public_circleci_get", return_value=values
            ) as get,
            patch.object(ci_circleci, "classify_changes") as classify,
        ):
            classify.return_value = Decision("reused", "verified merge")
            payload = self.request(**{**MAIN_PUSH, "CI_CHECKOUT_SHA": sha})
        get.assert_called_once_with(f"pipeline/{PIPELINE_ID}/values")
        classify.assert_called_once_with(
            self.repo.root,
            event="push",
            push_forced="false",
            branch="main",
            base="",
            head=sha,
            repository="kyleve/Stuff",
            pr_number="754",
            force=False,
            prospective_merge=None,
        )
        self.assertEqual(payload["parameters"], SKIP)

    def test_mismatched_main_checkout_cannot_reuse_a_passing_pr(self):
        with (
            patch.object(ci_circleci, "public_circleci_get", return_value=PUSH_VALUES),
            patch.object(ci_circleci, "classify_changes") as classify,
        ):
            self.assertEqual(self.request(**MAIN_PUSH)["parameters"], FULL)
            classify.assert_not_called()
        self.assertEqual(self.diagnostic["reason"], "checkout_mismatch")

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
                raw = (self.repo.root / "ci-setup-decision.json").read_text()
                self.assertEqual(json.loads(raw)["stage"], "continuation")
                self.assertNotIn("synthetic-secret", raw)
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


class CircleWebSetupTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="Web merge ü ")
        self.addCleanup(temp.cleanup)
        self.repo = GitRepository(temp.name)
        self.repo.git("remote", "add", "origin", str(self.repo.root))
        self.source = repository_root(__file__)
        self.repo.write(
            ".circleci/continue.yml",
            (self.source / ".circleci/continue.yml").read_text(),
        )
        self.repo.write(
            "package.json", '{"workspaces":["Web/Flyover","Web/InstallerKit"]}'
        )
        for site, name in (
            ("Flyover", "stuff-flyover-site"),
            ("InstallerKit", "stuff-installer-site"),
        ):
            self.repo.write(
                f"Web/{site}/package.json",
                json.dumps(
                    dict(name=name, scripts={"check": "check", "test:unit": "test"})
                ),
            )
        self.repo.write(
            ".github/installer-apps.json",
            '[{"id":"where","name":"Where","bundleIdentifier":"com.stuff.where"}]',
        )
        self.repo.write("Web/Flyover/src/app.ts", "// old")
        self.base = self.repo.commit()
        self.repo.write("Web/Flyover/src/app.ts", "// Flyover")
        self.head = self.repo.commit()
        self.tree = self.repo.git("rev-parse", "HEAD^{tree}")
        self.merge = self.repo.git(
            "commit-tree",
            self.tree,
            "-p",
            self.base,
            "-p",
            self.head,
            "-m",
            "prospective merge",
        )
        self.repo.git("update-ref", "refs/pull/754/merge", self.merge)
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.env = {
            "CI_PIPELINE_ID": PIPELINE_ID,
            "CIRCLE_WORKFLOW_ID": "6c4e414d-eff1-4249-af40-1344ebb18b79",
            "CIRCLE_WORKFLOW_JOB_ID": "9145782f-b226-4301-a77e-28382c993b2b",
            "CI_EVENT": "pull_request",
            "CI_BASE_REF": "main",
            "CI_BASE_SHA": self.base,
            "CI_HEAD_SHA": self.head,
            "CI_REPOSITORY": "example/Stuff",
            "CI_PR_NUMBER": "754",
            "CI_CHECKOUT_SHA": self.head,
            "CI_MANUAL_FULL_GATE": "false",
            "CIRCLE_CONTINUATION_KEY": "synthetic-secret",
        }

    def continued(self, selection=None):
        requests = []
        with contextlib.redirect_stderr(io.StringIO()):
            if selection:
                with patch.object(
                    ci_circleci, "classify_changes", return_value=selection
                ):
                    ci_circleci.continue_pipeline(
                        self.repo.root, self.env, requests.append
                    )
            else:
                ci_circleci.continue_pipeline(self.repo.root, self.env, requests.append)
        [request] = requests
        payload = json.loads(request.data)
        config = json.loads(
            subprocess.check_output(
                [
                    "ruby",
                    "-ryaml",
                    "-rjson",
                    "-e",
                    "puts JSON.generate(YAML.load(STDIN.read))",
                ],
                input=payload["configuration"],
                text=True,
            )
        )
        job = config["jobs"]["test-web"]
        self.assertEqual(job["executor"], "m4-pro-medium")
        self.assertEqual(
            config["workflows"][web_evidence.WORKFLOW]["jobs"],
            [{"test-web": {"name": web_evidence.JOB}}],
        )
        self.assertEqual(job["steps"][1]["run_with_timeout"]["seconds"], 1800)
        self.worker_command = job["steps"][1]["run_with_timeout"]["command"]
        artifact = self.repo.root / "ci-web-assignment.json"
        plan = json.loads(artifact.read_text())
        web_evidence.validate_assignment(plan)
        self.assertEqual(
            plan,
            json.loads(
                base64.b64decode(job["environment"]["CI_WEB_ASSIGNMENT"], validate=True)
            ),
        )
        self.assertEqual(plan["setup_job_id"], self.env["CIRCLE_WORKFLOW_JOB_ID"])
        self.assertEqual(plan["pipeline_id"], self.env["CI_PIPELINE_ID"])
        self.assertEqual(plan["revision"], self.head)
        self.assertEqual(plan["tree"], self.tree)
        params = payload["parameters"]
        self.assertEqual(params["web_scope"], "run" if plan["expected"] else "skip")
        return params, plan

    def test_sparse_web_pr_skips_ios_but_assigns_one_site(self):
        self.assertFalse((self.repo.root / "Web").exists())
        params, plan = self.continued()
        self.assertEqual(params["validation_scope"], "skip")
        self.assertEqual(plan["sites"], ["stuff-flyover-site"])
        self.assertEqual(plan["base"], self.base)
        self.assertEqual(plan["pr"], "754")

    def test_reuse_requires_an_explicit_empty_web_assignment(self):
        params, plan = self.continued(Decision("reused", "verified"))
        self.assertEqual(params["validation_scope"], "skip")
        self.assertEqual(plan["expected"], [])
        self.assertTrue(plan["inventory"])

    def make_stack(self):
        # Trunk adds an independent site after the bottom PR branches. The
        # upper two merges each use the preceding merge as their first parent.
        repo = self.repo
        repo.git("sparse-checkout", "disable")
        heads = [self.head]
        for name in ("middle", "top"):
            repo.write("Web/Flyover/src/app.ts", "// " + name)
            heads.append(repo.commit())
        repo.git("switch", "-C", "main", self.base)
        repo.write("Web/InstallerKit/trunk.ts", "// moved trunk")
        self.trunk = repo.commit()
        self.layers = []
        parent = base = self.trunk
        branch = "main"
        for number, head in zip(("752", "753", "754"), heads):
            tree = repo.git("merge-tree", "--write-tree", parent, head)
            merge = repo.git(
                "commit-tree", tree, "-p", parent, "-p", head, "-m", "merge"
            )
            repo.git("update-ref", f"refs/pull/{number}/merge", merge)
            repo.git("update-ref", f"refs/pull/{number}/head", head)
            self.layers.append((number, branch, base, head, merge, tree))
            branch = f"feature/{number}"
            repo.git("branch", branch, head)
            parent, base = merge, head
        repo.git("checkout", "--detach", heads[-1])

    def test_stack_web_assignment_follows_each_published_merge_after_main_moves(self):
        self.make_stack()
        for number, branch, base, head, merge, tree in self.layers:
            with self.subTest(number=number):
                self.repo.git("checkout", "--detach", head)
                self.env.update(
                    CI_PR_NUMBER=number,
                    CI_BASE_REF=branch,
                    CI_BASE_SHA=base,
                    CI_CHECKOUT_SHA=head,
                    CI_HEAD_SHA=head,
                )
                self.head, self.tree = head, tree
                params, plan = self.continued()
                self.assertEqual(plan["base"], base)
                self.assertEqual(
                    plan.get("stack_merge"), None if branch == "main" else merge
                )
                if branch == "main":
                    self.assertEqual(params["validation_scope"], "skip")
                    self.assertEqual(plan["sites"], ["stuff-flyover-site"])
                else:
                    self.assertEqual(params["validation_scope"], "full")
                    self.assertEqual(
                        plan["sites"], ["stuff-flyover-site", "stuff-installer-site"]
                    )
                (self.repo.root / "ci-web-assignment.json").unlink()

        # Only the commit identity changed. Running a different merge even
        # once would load its code before the worker can verify its result.
        self.merge = merge
        other = self.repo.git(
            "commit-tree", tree, "-p", self.layers[1][4], "-p", head, "-m", "recreated"
        )
        self.check_worker_checkout(other)

    def test_entire_stack_must_match_the_current_refs_and_event(self):
        self.make_stack()
        number, branch, base, head, merge, tree = self.layers[-1]
        event = dict(
            pr=number, base_ref=branch, base=base, revision=head, trunk=self.trunk
        )
        verified = web_evidence.pull_merge(self.repo.root, merge, **event)
        self.assertEqual(verified.tree, tree)
        for changed in (
            {"trunk": self.base},
            {"base": self.base},
            {"revision": base},
            {"pr": "753"},
            {"base_ref": "other"},
        ):
            with self.subTest(changed=changed), self.assertRaises(ValueError):
                web_evidence.pull_merge(self.repo.root, merge, **(event | changed))

        # Publish the right pair at the top, but with an unrelated first parent.
        wrong = self.repo.git(
            "commit-tree", tree, "-p", self.layers[0][4], "-p", head, "-m", "unrelated"
        )
        self.repo.git("update-ref", "refs/pull/754/merge", wrong)
        with self.assertRaisesRegex(ValueError, "Wrong lower PR"):
            web_evidence.pull_merge(self.repo.root, wrong, **event)
        self.repo.git("update-ref", "refs/pull/754/merge", merge)
        self.repo.git("update-ref", "refs/pull/752/head", base)
        with self.assertRaisesRegex(ValueError, "Unverified stack parent"):
            web_evidence.pull_merge(self.repo.root, merge, **event)

    def test_advanced_merge_ref_is_rejected_before_loading_worker_code(self):
        self.continued()
        # A follow-up can change the PR head while keeping the same tree.
        followup = self.repo.git(
            "commit-tree", self.tree, "-p", self.head, "-m", "follow-up"
        )
        advanced = self.repo.git(
            "commit-tree",
            self.tree,
            "-p",
            self.base,
            "-p",
            followup,
            "-m",
            "later merge",
        )
        self.check_worker_checkout(advanced)

    def check_worker_checkout(self, advanced):
        # Run the generated checkout under the system Bash. macOS Bash 3.2
        # can continue past a failing [[ ... ]] even with errexit enabled.
        command = self.worker_command
        checkout = command[command.index("git clone") : command.index("brew install")]
        checkout = checkout.replace("<< pipeline.git.repo_url >>", "$OFFLINE_REPO")
        for revision in (self.merge, advanced):
            self.repo.git("update-ref", "refs/pull/754/merge", revision)
            with self.subTest(revision=revision), tempfile.TemporaryDirectory() as root:
                result = subprocess.run(
                    ["/bin/bash", "-eu", "-c", checkout],
                    cwd=root,
                    env=dict(self.env, OFFLINE_REPO=str(self.repo.root)),
                    capture_output=True,
                    text=True,
                    timeout=20,
                )
                expected = revision == self.merge
                self.assertEqual(result.returncode == 0, expected, result.stderr)
                self.assertEqual((Path(root) / "Tools").exists(), expected)

    def test_manual_gate_forces_every_workflow_on_the_source_revision(self):
        self.env.update(CI_EVENT="api", CI_MANUAL_FULL_GATE="true")
        params, plan = self.continued()
        self.assertEqual(params["validation_scope"], "full")
        self.assertEqual(plan["base"], "")
        self.assertEqual(plan["pr"], "")
        self.assertEqual(plan["sites"], ["stuff-flyover-site", "stuff-installer-site"])
        self.assertEqual(plan["inventory"], plan["expected"])

    def test_unavailable_selection_keeps_full_web_at_the_pinned_push(self):
        self.env.update(CI_EVENT="push", CI_BRANCH="main")
        params, plan = self.continued()
        self.assertEqual(params["validation_scope"], "full")
        self.assertEqual(plan["event"], "push")
        self.assertEqual(plan["inventory"], plan["expected"])

    def test_wrong_merge_parents_cannot_publish_an_assignment(self):
        self.repo.git("update-ref", "refs/pull/754/merge", self.head)
        with (
            patch.object(ci_circleci.time, "sleep"),
            self.assertRaisesRegex(ValueError, "Wrong PR parents"),
        ):
            ci_circleci.web_assignment(self.repo.root, self.env, "web")

    def test_publication_and_daily_jobs_have_no_web_validation(self):
        for event in ("api", "schedule"):
            with self.subTest(event=event):
                self.env.update(CI_EVENT=event)
                self.assertEqual(
                    ci_circleci.web_configuration(
                        self.repo.root,
                        self.env,
                        "configuration",
                        "full",
                        "unavailable_evidence",
                    ),
                    ("configuration", "skip"),
                )
                self.assertFalse((self.repo.root / "ci-web-assignment.json").exists())
