"""Exercise the unprivileged web check against independent provider records."""

from contextlib import redirect_stderr, redirect_stdout
from io import BytesIO, StringIO
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from uuid import uuid4

from Tools.CI import ci_web_verifier as verifier, web_evidence as web
from Tools.CI.ci_native_evidence import CIRCLECI_BOT_ID


class WebVerifierTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        catalog = self.root / "Tools/CI/ci-validation-jobs.json"
        catalog.parent.mkdir(parents=True)
        catalog.write_text(json.dumps({"circleci": {"workflow": "iOS CI"}}))
        self.use_event("pull_request")

    def use_event(self, event, *, empty=False):
        self.now = 0
        self.fired = "2026-12-22T19:22:03Z"
        self.pipeline, self.setup, self.worker, self.job, self.selector = (
            str(uuid4()) for _ in range(5)
        )
        revision, tree = "b" * 40, "c" * 40
        base, pr = ("a" * 40, "808") if event == "pull_request" else ("", "")
        self.checkout = "d" * 40 if pr else revision
        self.git_tree = f"{tree} {base} {revision}" if pr else f"{tree} {'e' * 40}"
        trigger = "api" if event in ("schedule", "workflow_dispatch") else event
        repository = "owner/repo"
        self.env = dict(
            GITHUB_EVENT_NAME=event,
            GITHUB_REPOSITORY=repository,
            GITHUB_RUN_ID="15",
            GITHUB_RUN_ATTEMPT="1",
            GITHUB_SHA=self.checkout,
            CI_BASE_SHA=base,
            CI_BASE_REF="main",
            CI_STACK_BASE_SHA="",
            CI_HEAD_SHA=revision,
            CI_PR_NUMBER=pr,
            CI_SELECTION="tools" if empty else "full",
            CI_PIPELINE_ID=self.pipeline if trigger == "api" else "",
        )
        self.attempt = dict(
            id=15,
            run_attempt=1,
            created_at=self.fired,
            event=event,
            repository={"full_name": repository},
            head_sha=revision,
        )
        url = f"https://github.com/{repository}"
        project = "circleci/owner/project"
        self.values = {
            "pipeline.id": self.pipeline,
            "pipeline.project.slug": project,
            "pipeline.git.repo_url": url,
            "pipeline.project.git_url": url,
            "pipeline.config.repository.url": url,
            "pipeline.config.file_path": ".circleci/config.yml",
            "pipeline.config.sha": revision,
            "pipeline.git.revision": revision,
            "pipeline.event.name": trigger,
            "pipeline.git.branch": "main",
            "pipeline.config.ref": "refs/heads/main",
            "pipeline.event.github.pull_request.base.ref": "main" if pr else "",
            "pipeline.event.github.pull_request.base.sha": base,
            "pipeline.event.github.pull_request.head.sha": revision if pr else "",
            "pipeline.event.github.pull_request.number": int(pr) if pr else None,
            "pipeline.parameters.manual_full_gate": "true"
            if trigger == "api"
            else "false",
        }
        status = dict(
            context="ci/circleci: select-workflows",
            target_url=f"https://app.circleci.com/workflow/{self.setup}/job/{self.selector}",
            created_at=self.fired,
            creator={"id": CIRCLECI_BOT_ID},
        )
        self.statuses = [dict(status, state="success"), dict(status, state="pending")]
        site = "stuff-flyover-site"
        suite = f"npm:{site}:check"
        self.preview = dict(
            version=1,
            inventory=[suite],
            sites=[] if empty else [site],
            assigned=[] if empty else [suite],
            proposed=[]
            if empty
            else [
                dict(
                    provider="circleci",
                    environment="macOS",
                    job=web.JOB,
                    step=site,
                    suite=suite,
                )
            ],
        )
        setup = web.assignment(
            self.preview,
            repository=repository,
            event=trigger,
            revision=revision,
            base=base,
            pr=pr,
            policy="ownership-v1",
            tree=tree,
            config=revision,
            pipeline_id=self.pipeline,
            setup_job_id=self.selector,
        )
        self.initial = dict(
            id=self.setup, pipeline_id=self.pipeline, status="success", tag="setup"
        )
        self.flows = [
            self.initial,
            dict(
                id=str(uuid4()),
                pipeline_id=self.pipeline,
                name="iOS CI",
                status="running",
            ),
        ]
        self.pages = {
            f"workflow/{self.setup}": self.initial,
            f"pipeline/{self.pipeline}": dict(id=self.pipeline, created_at=self.fired),
            f"pipeline/{self.pipeline}/workflow": {"items": self.flows},
            f"pipeline/{self.pipeline}/values": self.values,
        }
        self.artifacts = {}

        def job(flow, identifier, name, number, file, data):
            self.pages[f"workflow/{flow}/job"] = {
                "items": [
                    dict(
                        id=identifier,
                        name=name,
                        project_slug=project,
                        job_number=number,
                        status="success",
                    )
                ]
            }
            href = f"https://{number}.circle-artifacts.com/0/comparison/{file}"
            self.pages[f"project/{project}/{number}/artifacts"] = {
                "items": [{"path": "comparison/" + file, "url": href}]
            }
            self.artifacts[href] = data

        job(
            self.setup,
            self.selector,
            "select-workflows",
            81,
            "web-assignment.json",
            setup,
        )
        if not empty:
            self.flows.append(
                dict(
                    id=self.worker,
                    name=web.WORKFLOW,
                    status="success",
                    pipeline_id=self.pipeline,
                )
            )
            identity = web.worker_identity(setup, self.worker, self.job)
            worker = web.worker_record(
                setup,
                self.worker,
                self.job,
                [dict(attempt=identity, suite=suite, status="success")],
            )
            job(self.worker, self.job, web.JOB, 82, "web.json", worker)

    def github(self, path):
        if path.startswith("actions/runs/"):
            return self.attempt
        self.assertIn(f"commits/{self.env['CI_HEAD_SHA']}/statuses", path)
        return self.statuses

    def verify(self, *, get=None, sleep=None, git=None):
        def plan(root, *, revision, base, checkout, selection):
            self.assertEqual(revision, self.env["CI_HEAD_SHA"])
            self.assertEqual(base, self.env["CI_BASE_SHA"])
            self.assertEqual(checkout, self.checkout)
            self.assertEqual(selection, self.env["CI_SELECTION"])
            return self.preview

        def advance(seconds):
            self.now += seconds
            if sleep:
                sleep()

        self.progress = StringIO()
        with (
            patch(
                "subprocess.check_output",
                side_effect=git or [self.checkout, self.git_tree],
            ),
            redirect_stdout(self.progress),
        ):
            return verifier.verify(
                self.root,
                self.env,
                self.github,
                plan,
                clock=lambda: self.now,
                sleep=advance,
                get=get or self.pages.__getitem__,
                download=self.artifacts.__getitem__,
            )

    def test_stack_requires_the_same_branch_root_merge_and_attempt_even_when_empty(
        self,
    ):
        for empty in (False, True):
            with self.subTest(empty=empty):
                self.use_event("pull_request", empty=empty)
                branch = "feature/lower"
                trunk, lower = "1" * 40, "2" * 40
                base, head = self.env["CI_BASE_SHA"], self.env["CI_HEAD_SHA"]
                self.env.update(CI_BASE_REF=branch, CI_STACK_BASE_SHA=trunk)
                self.values["pipeline.event.github.pull_request.base.ref"] = branch
                self.values["pipeline.event.context.stack.base.ref"] = "main"
                for artifact in self.artifacts.values():
                    artifact["stack_merge"] = self.checkout
                refs = f"""{trunk} refs/heads/main
{base} refs/heads/{branch}
{base} refs/pull/807/head
{lower} refs/pull/807/merge
{head} refs/pull/808/head
{self.checkout} refs/pull/808/merge"""

                def verify():
                    git = [
                        self.checkout,
                        refs,
                        f"{'c' * 40} {lower} {head}",
                        f"{'a' * 40} {trunk} {base}",
                    ]
                    return self.verify(git=git)

                self.assertTrue(verify()["verified"])
                for key in (
                    "pipeline.event.github.pull_request.base.ref",
                    "pipeline.event.context.stack.base.ref",
                ):
                    with (
                        patch.dict(self.values, {key: "another"}),
                        self.assertRaises(ValueError),
                    ):
                        verify()
                for artifact in self.artifacts.values():
                    for field in ("stack_merge", "tree"):
                        with (
                            patch.dict(artifact, {field: "f" * 40}),
                            self.assertRaises(ValueError),
                        ):
                            verify()
                self.env["GITHUB_RUN_ATTEMPT"] = "2"
                with self.assertRaisesRegex(ValueError, "Wrong GitHub attempt"):
                    verify()

    def test_public_assignment_and_observed_worker_match(self):
        for event in ("pull_request", "push", "workflow_dispatch", "schedule"):
            with self.subTest(event=event):
                self.use_event(event)
                result = self.verify()
                self.assertEqual(result["pipeline_id"], self.pipeline)
                self.assertIn(f"pipeline/{self.pipeline}", self.progress.getvalue())
                self.assertEqual(result["job_id"], self.job)
                self.assertEqual(result["run"], "15")
                self.assertEqual(result["attempt"], "1")

    def test_publication_on_the_same_push_is_separate_but_a_second_push_is_ambiguous(
        self,
    ):
        self.use_event("push")
        workflow, pipeline, job = (str(uuid4()) for _ in range(3))
        self.pages[f"workflow/{workflow}"] = dict(
            self.initial, id=workflow, pipeline_id=pipeline
        )
        values = {**self.values, "pipeline.id": pipeline, "pipeline.event.name": "api"}
        self.pages[f"pipeline/{pipeline}/values"] = values
        url = f"https://app.circleci.com/workflow/{workflow}/job/{job}"
        self.statuses[:0] = [dict(row, target_url=url) for row in self.statuses]
        self.assertEqual(self.verify()["pipeline_id"], self.pipeline)
        values["pipeline.event.name"] = "push"
        with self.assertRaises(ValueError):
            self.verify()

    def test_empty_requires_explicit_assignment_on_that_setup(self):
        self.use_event("pull_request", empty=True)
        self.assertEqual(self.verify()["job_id"], "")
        next(iter(self.artifacts.values()))["tree"] = "a" * 40
        with self.assertRaises(ValueError):
            self.verify()
        self.pages["project/circleci/owner/project/81/artifacts"]["items"] = []
        with self.assertRaises(TimeoutError):
            self.verify()

    def test_native_may_appear_late_and_continue_after_web_verification(self):
        native = self.flows.pop(1)
        self.assertTrue(
            self.verify(sleep=lambda: self.flows.append(native))["verified"]
        )
        self.assertEqual(self.now, 15)
        self.assertEqual(native["status"], "running")

    def test_even_empty_web_requires_one_distinct_native_workflow_on_its_pipeline(self):
        self.use_event("pull_request", empty=True)
        native = self.flows.pop()
        with self.assertRaises(ValueError):
            self.verify()
        self.assertEqual(self.now, 180)
        self.flows.extend([native, dict(native, id=str(uuid4()))])
        with self.assertRaises(ValueError):
            self.verify()
        self.flows.pop()
        for mutation in (
            {"pipeline_id": str(uuid4())},
            {"id": self.setup},
            {"id": "invalid"},
        ):
            with (
                self.subTest(mutation=mutation),
                patch.dict(native, mutation),
                self.assertRaises(ValueError),
            ):
                self.verify()

    def test_native_identity_is_pinned_while_web_runs(self):
        self.flows[-1]["status"] = "running"

        def replace():
            self.flows[1]["id"] = str(uuid4())
            self.flows[-1]["status"] = "success"

        with self.assertRaises(ValueError):
            self.verify(sleep=replace)

    def test_final_read_rejects_native_retries_or_disappearance(self):
        for change in ("replace", "duplicate", "disappear", "other_pipeline"):
            self.use_event("pull_request")
            reads = 0

            def changed(path):
                nonlocal reads
                if path.endswith("/workflow"):
                    reads += 1
                    if reads == 2:
                        native = self.flows[1]
                        if change == "replace":
                            native["id"] = str(uuid4())
                        elif change == "duplicate":
                            self.flows.append(dict(native, id=str(uuid4())))
                        elif change == "disappear":
                            self.flows.pop(1)
                        else:
                            native["pipeline_id"] = str(uuid4())
                return self.pages[path]

            with self.subTest(change=change), self.assertRaises(ValueError):
                self.verify(get=changed)
            self.assertEqual(reads, 2)

    def test_attempt_time_belongs_to_the_trigger_and_reruns_are_fresh(self):
        event = self.root / "event.json"
        event.write_text(json.dumps({"pull_request": {"updated_at": self.fired}}))
        self.env["GITHUB_EVENT_PATH"] = str(event)
        self.attempt["created_at"] = "2026-12-22T19:22:06Z"
        self.assertTrue(self.verify()["verified"])
        self.attempt.update(run_attempt=2, run_started_at="2026-12-22T19:35:00Z")
        self.env["GITHUB_RUN_ATTEMPT"] = "2"
        with self.assertRaises(TimeoutError):
            self.verify()
        self.assertEqual(self.now, 180)

    def test_push_delivery_can_precede_actions_creation(self):
        self.use_event("push")
        event = self.root / "event.json"
        self.env["GITHUB_EVENT_PATH"] = str(event)
        self.attempt["created_at"] = "2026-12-22T19:22:06Z"
        event.write_text(json.dumps({"repository": {"pushed_at": self.fired}}))
        self.assertTrue(self.verify()["verified"])
        event.write_text(json.dumps({"repository": {}}))
        with self.assertRaises(TimeoutError):
            self.verify()

    def test_pipeline_id_alone_cannot_prove_full_manual_gate_or_freshness(self):
        for event in ("workflow_dispatch", "schedule"):
            self.use_event(event)
            self.values["pipeline.parameters.manual_full_gate"] = "false"
            with self.assertRaises(ValueError):
                self.verify()
            self.values["pipeline.parameters.manual_full_gate"] = "true"
            self.pages[f"pipeline/{self.pipeline}"]["created_at"] = (
                "2026-12-22T16:15:00Z"
            )
            with self.assertRaises(ValueError):
                self.verify()

    def test_checkout_status_trigger_config_and_worker_must_agree(self):
        for key in (
            "pipeline.event.name",
            "pipeline.git.revision",
            "pipeline.config.sha",
            "pipeline.event.github.pull_request.base.sha",
            "pipeline.config.repository.url",
            "pipeline.event.github.pull_request.number",
            "pipeline.project.slug",
        ):
            with (
                self.subTest(key=key),
                patch.dict(self.values, {key: "other"}),
                self.assertRaises(ValueError),
            ):
                self.verify()
        with patch.dict(self.env, GITHUB_SHA="e" * 40), self.assertRaises(ValueError):
            self.verify()
        with patch.dict(self.attempt, head_sha="1" * 40), self.assertRaises(ValueError):
            self.verify()
        winner = self.pages[f"workflow/{self.setup}/job"]["items"][0]
        with patch.dict(winner, id=str(uuid4())), self.assertRaises(ValueError):
            self.verify()
        self.flows[-1]["status"] = "canceled"
        with redirect_stderr(StringIO()) as errors, self.assertRaises(ValueError):
            self.verify()
        self.assertIn(f"workflow/{self.worker}/job/{self.job}", errors.getvalue())

    def test_delayed_status_continuation_and_artifact_are_retried(self):
        status = self.statuses.pop(0)
        path = "project/circleci/owner/project/82/artifacts"
        items = self.pages[path]["items"]
        artifact = items.pop()
        self.flows[-1]["status"] = "running"

        def publish():
            if self.now == 15:
                self.statuses.insert(0, status)
            elif self.now == 30:
                self.flows[-1]["status"] = "success"
            elif self.now == 45:
                items.append(artifact)

        self.assertTrue(self.verify(sleep=publish)["verified"])
        self.assertEqual(self.now, 45)

    def test_transient_reads_and_late_job_records_are_bounded(self):
        page = f"workflow/{self.worker}/job"
        attempts = [
            HTTPError("sensitive", 502, "sensitive", {}, BytesIO(b"secret")),
            TimeoutError("secret"),
        ]

        def delayed(path):
            if path == page:
                if attempts:
                    raise attempts.pop(0)
                if self.now == 30:
                    return {"items": []}
            return self.pages[path]

        with redirect_stderr(StringIO()) as errors:
            self.assertTrue(self.verify(get=delayed)["verified"])
        self.assertEqual(self.now, 45)
        self.assertIn("HTTP 502", errors.getvalue())
        self.assertNotIn("sensitive", errors.getvalue())
        self.assertNotIn("secret", errors.getvalue())

        def unavailable(path):
            raise ConnectionResetError("secret")

        with redirect_stderr(StringIO()), self.assertRaises(ConnectionResetError):
            self.verify(get=unavailable)
        self.assertEqual(self.now, 90)

    def test_setup_and_worker_share_one_deadline(self):
        status = self.statuses.pop(0)
        self.flows[-1]["status"] = "running"

        def publish():
            if self.now == 90:
                self.statuses.insert(0, status)

        with self.assertRaises(TimeoutError):
            self.verify(sleep=publish)
        self.assertEqual(self.now, 2400)

    def test_failed_worker_links_to_artifacts_even_when_it_produced_no_record(self):
        self.flows[-1]["status"] = "failed"
        self.artifacts.clear()
        with redirect_stderr(StringIO()) as errors, self.assertRaises(ValueError):
            self.verify()
        self.assertIn(f"workflow/{self.worker}/job/{self.job}", errors.getvalue())
        self.assertEqual(self.now, 0)

    def test_failed_or_ambiguous_retry_during_download_cannot_pass(self):
        for mutation in ("setup", "worker"):
            self.use_event("pull_request")

            def retry(path):
                if path.endswith("82/artifacts"):
                    if mutation == "setup":
                        self.statuses.insert(0, dict(self.statuses[0], state="failure"))
                    else:
                        self.flows.append(dict(self.flows[-1], id=str(uuid4())))
                return self.pages[path]

            with self.assertRaises(ValueError):
                self.verify(get=retry)

    def test_artifacts_are_bounded_unique_and_exact(self):
        items = self.pages["project/circleci/owner/project/82/artifacts"]["items"]
        items.append(items[0])
        with self.assertRaises(ValueError):
            self.verify()
        for data in (b'{"one":true,"one":false}', b" " * 300000):
            with patch.object(verifier, "build_opener") as opener:
                opener.return_value.open.return_value = BytesIO(data)
                with self.assertRaises(ValueError):
                    verifier.read_artifact(items[0]["url"])
        with self.assertRaises(ValueError):
            verifier.read_artifact("https://example.com/web.json")

    def test_denied_access_fails_without_logging_the_response(self):
        response = BytesIO(b"secret")
        error = HTTPError("https://example.com", 403, "secret", {}, response)
        with (
            patch.object(verifier, "verify", side_effect=error),
            redirect_stderr(StringIO()) as messages,
        ):
            with patch.dict(verifier.os.environ, self.env):
                self.assertEqual(verifier.main(), 1)
        self.assertIn("HTTP 403", messages.getvalue())
        self.assertNotIn("secret", messages.getvalue())
        self.assertTrue(response.closed)

    def test_export_for_the_current_attempt_includes_only_its_pipeline_id(self):
        result = self.verify()
        output = self.root / "output"
        path = self.root / "verification.json"
        env = dict(self.env, GITHUB_OUTPUT=str(output), CI_WEB_VERIFICATION=str(path))
        with (
            patch.object(verifier, "verify", return_value=result),
            patch.dict(verifier.os.environ, env),
            redirect_stdout(StringIO()),
        ):
            self.assertEqual(verifier.main(), 0)
        self.assertEqual(output.read_text(), f"pipeline_id={self.pipeline}\n")
        self.assertEqual(json.loads(path.read_text()), result)
