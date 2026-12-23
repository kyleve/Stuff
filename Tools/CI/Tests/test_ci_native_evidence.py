from copy import deepcopy
import unittest
from unittest.mock import Mock

from Tools.CI.Sources.ci_native_evidence import validated_native_run


HEAD = "a" * 40
BASE = "b" * 40
WORKFLOW = "https://app.circleci.com/workflow/445a225a-8ba2-4e89-8aba-04ae1698d77e"
PIPELINE = "8883c1e8-657c-4bc6-8562-50510a52b8b6"
CONFIG = {
    "workflow": "Device validation",
    "jobs": ["Compile", "Run tests", "Snapshots", "Verify iOS coverage"],
    "skipped_job": "Skip validation",
    "mr_review_job": "Mr Review (iOS)",
}


class NativeEvidenceTests(unittest.TestCase):
    def setUp(self):
        self.statuses = [
            {
                "context": f"ci/circleci: {job}",
                "state": "success",
                "creator": {"id": 127350680, "login": "circleci-app[bot]"},
                "target_url": f"{WORKFLOW}/job/0992afbb-abdb-459b-b528-{index:012x}",
            }
            for index, job in enumerate(CONFIG["jobs"], 1)
        ]
        ids = [status["target_url"].rsplit("/", 1)[1] for status in self.statuses]
        self.items = [
            {
                "id": job_id,
                "name": name,
                "status": "success",
                "dependencies": parents,
                **({"requires": {p: ["success"] for p in parents}} if parents else {}),
            }
            for job_id, name, parents in zip(
                ids, CONFIG["jobs"], [[], ids[:1], ids[:1], ids[1:3]]
            )
        ]
        self.workflow = {
            "id": WORKFLOW.rsplit("/", 1)[1],
            "status": "success",
            "name": CONFIG["workflow"],
            "pipeline_id": PIPELINE,
        }
        self.setup = {
            "id": "7217c144-998f-4963-8c74-04caeecb4b65",
            "status": "success",
            "pipeline_id": PIPELINE,
            "name": "Select workflows",
            "tag": "setup",
        }
        self.attempts = {"items": [self.setup, self.workflow]}
        self.values = {
            "pipeline.id": PIPELINE,
            "pipeline.project.git_url": "https://github.com/kyleve/Stuff",
            "pipeline.git.repo_url": "https://github.com/kyleve/Stuff",
            "pipeline.git.revision": HEAD,
            "pipeline.config.repository.url": "https://github.com/kyleve/Stuff",
            "pipeline.config.file_path": ".circleci/config.yml",
            "pipeline.config.sha": HEAD,
            "pipeline.event.name": "pull_request",
            "pipeline.event.github.pull_request.base.ref": "main",
            "pipeline.event.github.pull_request.base.sha": BASE,
            "pipeline.event.github.pull_request.head.sha": HEAD,
            "pipeline.event.github.pull_request.number": 542,
        }

    def evidence(
        self,
        statuses,
        *,
        config=CONFIG,
        workflow=None,
        values=None,
        skip_native=False,
        mr_review_only=False,
        base_sha=BASE,
        job_page=None,
    ):
        from Tools.CI.Sources.ci_native_evidence import WebAttempt
        from unittest.mock import patch

        job = {
            "run_id": 1,
            "run_attempt": 2,
            "steps": [
                dict(
                    name="Verified web pipeline "
                    + getattr(self, "web_pipeline", PIPELINE),
                    status="completed",
                    conclusion="success",
                )
            ],
        }
        web = WebAttempt(None, HEAD, HEAD, "c" * 40, "native", job)
        get = Mock(return_value=statuses)
        circle = {
            f"workflow/{self.workflow['id']}": self.workflow
            if workflow is None
            else workflow,
            f"pipeline/{PIPELINE}/values": self.values if values is None else values,
            f"pipeline/{PIPELINE}/workflow": self.attempts,
        }
        if job_page is None:
            job_page = {"items": self.items}
        circle[f"workflow/{self.workflow['id']}/job"] = job_page
        with (
            patch("Tools.CI.Sources.ci_routing.web_plan"),
            patch("Tools.CI.Sources.ci_web_verifier.verify_pipeline") as self.verified,
        ):
            result = validated_native_run(
                get,
                HEAD,
                "kyleve/Stuff",
                542,
                config,
                web=web,
                circle_get=circle.__getitem__,
                skip_native=skip_native,
                mr_review_only=mr_review_only,
                base_sha=base_sha,
            )
        if config["jobs"] and len(set(config["jobs"])) == len(config["jobs"]):
            get.assert_called_once_with(f"commits/{HEAD}/statuses?per_page=100")
        else:
            get.assert_not_called()
        return result

    def test_latest_successes_all_belong_to_the_proven_pr_workflow(self):
        older_pending = {**self.statuses[0], "state": "pending"}
        self.assertEqual(self.evidence([*self.statuses, older_pending]), WORKFLOW)

    def test_web_and_native_must_share_the_verified_pipeline(self):
        self.assertEqual(self.evidence(self.statuses), WORKFLOW)
        self.assertEqual(self.verified.call_args.kwargs["pipeline"], PIPELINE)
        self.web_pipeline = "99999999-9999-9999-9999-999999999999"
        self.assertIsNone(self.evidence(self.statuses))
        self.verified.assert_not_called()

    def test_reusing_an_earlier_commit_requires_the_same_pr_base(self):
        field = "pipeline.event.github.pull_request.base.sha"
        values = {**self.values, field: BASE}
        self.assertEqual(
            self.evidence(self.statuses, base_sha=BASE, values=values), WORKFLOW
        )
        del self.values[field]
        self.assertIsNone(self.evidence(self.statuses, base_sha=BASE))
        self.assertIsNone(
            self.evidence(self.statuses, base_sha="c" * 40, values=values)
        )

    def test_reuse_requires_one_successful_setup_and_matching_continuation(self):
        for items in (
            [self.workflow],
            [self.setup],
            [self.setup, self.workflow, self.workflow],
            [self.setup, self.setup, self.workflow],
            [{**self.setup, "status": "canceled"}, self.workflow],
            [{**self.setup, "pipeline_id": "stale"}, self.workflow],
            [self.setup, {**self.workflow, "id": "stale"}],
        ):
            with self.subTest(items=items):
                self.attempts["items"] = items
                self.assertIsNone(self.evidence(self.statuses))

    def test_skipped_or_partial_pr_run_has_no_proof(self):
        for missing in range(len(self.statuses)):
            with self.subTest(missing=missing):
                remaining = self.statuses[:missing] + self.statuses[missing + 1 :]
                self.assertIsNone(self.evidence(remaining))

    def test_skipped_status_only_proves_the_matching_pr_validation_mode(self):
        status = {**self.statuses[0], "context": "ci/circleci: Skip validation"}
        job = {
            "id": status["target_url"].rsplit("/", 1)[-1],
            "name": CONFIG["skipped_job"],
            "status": "success",
        }
        self.assertEqual(
            self.evidence([status], skip_native=True, job_page={"items": [job]}),
            WORKFLOW,
        )
        self.assertIsNone(self.evidence([status], skip_native=True))
        self.assertIsNone(self.evidence([status]))
        self.assertIsNone(self.evidence(self.statuses, skip_native=True))
        self.assertIsNone(
            self.evidence([{**status, "state": "pending"}, status], skip_native=True)
        )
        self.assertIsNone(
            self.evidence([{**status, "creator": None}], skip_native=True)
        )
        self.assertIsNone(
            self.evidence(
                [status],
                skip_native=True,
                values={**self.values, "pipeline.event.name": "push"},
            )
        )

    def test_empty_or_duplicate_configured_jobs_cannot_prove_workflow(self):
        for jobs in [[], ["Compile", "Compile"]]:
            with self.subTest(jobs=jobs):
                self.assertIsNone(
                    self.evidence(self.statuses, config={**CONFIG, "jobs": jobs})
                )

    def test_mr_review_needs_one_matching_native_job_and_the_same_pr(self):
        self.assert_scoped_proof(CONFIG["mr_review_job"], mr_review_only=True)

    def assert_scoped_proof(self, name, **scope):
        status = {**self.statuses[0], "context": f"ci/circleci: {name}"}
        job = {
            "id": status["target_url"].rsplit("/", 1)[1],
            "name": name,
            "status": "success",
        }
        # CircleCI omits the token on the last page.
        page = {"items": [job]}

        def scoped(statuses, *, jobs=page, values=None):
            return self.evidence(statuses, job_page=jobs, values=values, **scope)

        self.assertEqual(scoped([status]), WORKFLOW)
        self.assertIsNone(scoped([status, *self.statuses]))
        self.assertIsNone(scoped([*self.statuses, status]))
        self.assertIsNone(self.evidence([status, *self.statuses]))
        self.assertIsNone(self.evidence([status], skip_native=True))
        self.assertIsNone(scoped(self.statuses))
        self.assertIsNone(scoped([{**status, "state": "pending"}, status]))
        self.assertIsNone(scoped([{**status, "creator": None}]))
        self.assertIsNone(
            scoped([status], values={**self.values, "pipeline.event.name": "api"})
        )
        for jobs in (
            {**page, "next_page_token": "more"},
            {**page, "items": []},
            {**page, "items": [job, job]},
            {**page, "items": [{**job, "id": PIPELINE}]},
            {**page, "items": [{**job, "name": CONFIG["skipped_job"]}]},
            {**page, "items": [{**job, "status": "failed"}]},
        ):
            with self.subTest(jobs=jobs):
                self.assertIsNone(scoped([status], jobs=jobs))

    def test_conflicting_scopes_never_read_provider_evidence(self):
        get = Mock()
        self.assertIsNone(
            validated_native_run(
                get,
                HEAD,
                "kyleve/Stuff",
                542,
                CONFIG,
                skip_native=True,
                mr_review_only=True,
                web=None,
                base_sha=BASE,
            )
        )
        get.assert_not_called()

    def test_late_old_success_cannot_clear_a_newer_attempt(self):
        self.workflow["created_at"] = "2026-12-01T10:01:00.000Z"
        other = {
            **self.statuses[0],
            "state": "failure",
            "target_url": self.statuses[0]["target_url"].replace(
                "445a225a", "445a225b"
            ),
            "created_at": "2026-12-01T10:01:01Z",
        }
        self.assertIsNone(self.evidence([*self.statuses, other]))
        other["created_at"] = "2026-12-01T10:00:59Z"
        self.assertEqual(self.evidence([*self.statuses, other]), WORKFLOW)

    def test_newer_setup_cannot_hide_behind_green_workers(self):
        self.workflow["created_at"] = "2026-12-01T10:01:00.61Z"
        setup = {
            **self.statuses[0],
            "context": "ci/circleci: select-workflows",
            "target_url": self.statuses[0]["target_url"].replace(
                "445a225a", "445a225b"
            ),
            "created_at": "2026-12-01T10:01:01Z",
        }
        start = {**setup, "state": "pending", "created_at": "2026-12-01T10:00:59Z"}
        original = [*self.statuses, setup, start]
        self.assertEqual(self.evidence(original), WORKFLOW)
        ambiguous = {**start, "created_at": "2026-12-01T10:01:00Z"}
        self.assertIsNone(self.evidence([*original, ambiguous]))
        for state in ("pending", "failure", "error"):
            with self.subTest(state=state):
                self.assertIsNone(self.evidence([{**setup, "state": state}, *original]))

    def test_full_evidence_requires_every_real_successful_job_and_id(self):
        items = self.items
        for jobs in (
            items[:-1],
            items + [items[0]],
            [items[0], {**items[1], "status": "failed"}, *items[2:]],
            [items[0], {**items[1], "name": "WhereCore Tests (iOS)"}, *items[2:]],
            [
                {**items[0], "id": items[1]["id"]},
                {**items[1], "id": items[0]["id"]},
                *items[2:],
            ],
            [*items[:-1], {**items[-1], "status": "failed"}],
        ):
            with self.subTest(jobs=jobs):
                self.assertIsNone(
                    self.evidence(self.statuses, job_page={"items": jobs})
                )

    def test_legacy_jobs_do_not_prove_coverage_even_with_the_old_config(self):
        old = {**CONFIG, "jobs": CONFIG["jobs"][:-1]}
        self.assertIsNone(
            self.evidence(
                self.statuses[:-1], config=old, job_page={"items": self.items[:-1]}
            )
        )

    def test_verifier_and_workers_require_success_of_the_exact_parent_ids(self):
        self.items[-1]["dependencies"].reverse()
        self.items.reverse()
        self.assertEqual(self.evidence(self.statuses), WORKFLOW)
        for index in (0, 1, 2):
            for field, value in (
                ("dependencies", [PIPELINE]),
                ("dependencies", []),
                ("requires", {PIPELINE: ["success"]}),
                ("requires", {}),
                (
                    "requires",
                    {
                        p: ["success", "failed"]
                        for p in self.items[index]["dependencies"]
                    },
                ),
            ):
                with self.subTest(job=index, field=field, value=value):
                    items = deepcopy(self.items)
                    items[index][field] = value
                    self.assertIsNone(
                        self.evidence(self.statuses, job_page={"items": items})
                    )

    def test_rerun_cannot_hide_a_different_worker_or_failed_verifier(self):
        for old in (
            {**self.statuses[1], "target_url": f"{WORKFLOW}/job/{PIPELINE}"},
            {**self.statuses[-1], "state": "failure"},
        ):
            with self.subTest(old=old):
                self.assertIsNone(self.evidence([*self.statuses, old]))

    def test_newer_failure_pending_or_untrusted_status_supersedes_success(self):
        for changed in [
            {"state": "failure"},
            {"state": "pending"},
            {"creator": {"id": 123, "login": "circleci-app[bot]"}},
            {"creator": None},
        ]:
            with self.subTest(changed=changed):
                statuses = [{**self.statuses[0], **changed}, *self.statuses]
                self.assertIsNone(self.evidence(statuses))

    def test_later_rerun_mixed_jobs_or_unexpected_target_cannot_prove_workflow(self):
        url = self.statuses[0]["target_url"]
        for changed_url in [
            url.replace("445a225a", "545a225a"),
            self.statuses[1]["target_url"],
            url.replace("app.circleci.com", "example.com"),
            url.replace("/workflow/", "/different-path/"),
            url + "/unexpected",
            None,
        ]:
            with self.subTest(changed_url=changed_url):
                statuses = [
                    {**self.statuses[0], "target_url": changed_url},
                    *self.statuses,
                ]
                self.assertIsNone(self.evidence(statuses))

    def test_requires_the_successful_native_workflow(self):
        for changed in [
            {"status": "running"},
            {"status": "failed"},
            {"id": PIPELINE},
            {"name": "Installer Archive"},
            {"pipeline_id": "../../other"},
        ]:
            with self.subTest(changed=changed):
                self.assertIsNone(
                    self.evidence(self.statuses, workflow={**self.workflow, **changed})
                )

    def test_manual_other_pr_and_unmatched_checkout_or_config_are_ineligible(self):
        for changed in [
            {"pipeline.id": "unknown"},
            {"pipeline.event.name": "api"},
            {"pipeline.event.name": "push"},
            {"pipeline.event.github.pull_request.number": 543},
            {"pipeline.event.github.pull_request.base.ref": "stacked"},
            {"pipeline.event.github.pull_request.head.sha": "b" * 40},
            {"pipeline.project.git_url": "https://github.com/another/Stuff"},
            {"pipeline.git.repo_url": "https://github.com/another/Stuff"},
            {"pipeline.git.revision": "b" * 40},
            {"pipeline.config.sha": "b" * 40},
            {"pipeline.config.repository.url": "https://github.com/another/Stuff"},
            {"pipeline.config.file_path": ".circleci/other.yml"},
        ]:
            with self.subTest(changed=changed):
                self.assertIsNone(
                    self.evidence(self.statuses, values={**self.values, **changed})
                )
