import unittest
from unittest.mock import Mock

from Tools.ci_native_evidence import validated_native_run


HEAD = "a" * 40
WORKFLOW = "https://app.circleci.com/workflow/445a225a-8ba2-4e89-8aba-04ae1698d77e"
PIPELINE = "8883c1e8-657c-4bc6-8562-50510a52b8b6"
CONFIG = {
    "workflow": "Device validation",
    "jobs": ["Compile", "Run tests"],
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
        self.workflow = {
            "id": WORKFLOW.rsplit("/", 1)[1],
            "status": "success",
            "name": CONFIG["workflow"],
            "pipeline_id": PIPELINE,
        }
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
        documentation_only=False,
        mr_review_only=False,
        job_page=None,
    ):
        get = Mock(return_value=statuses)
        circle = {
            f"workflow/{self.workflow['id']}": self.workflow
            if workflow is None
            else workflow,
            f"pipeline/{PIPELINE}/values": self.values if values is None else values,
        }
        if job_page is not None:
            circle[f"workflow/{self.workflow['id']}/job"] = job_page
        result = validated_native_run(
            get,
            HEAD,
            "kyleve/Stuff",
            542,
            config,
            circle_get=circle.__getitem__,
            documentation_only=documentation_only,
            mr_review_only=mr_review_only,
        )
        get.assert_called_once_with(f"commits/{HEAD}/statuses?per_page=100")
        return result

    def test_latest_successes_all_belong_to_the_proven_pr_workflow(self):
        older_pending = {**self.statuses[0], "state": "pending"}
        self.assertEqual(self.evidence([*self.statuses, older_pending]), WORKFLOW)

    def test_documentation_only_or_partial_pr_run_has_no_proof(self):
        for missing in range(len(self.statuses)):
            with self.subTest(missing=missing):
                remaining = self.statuses[:missing] + self.statuses[missing + 1 :]
                self.assertIsNone(self.evidence(remaining))

    def test_documentation_status_only_proves_the_matching_pr_validation_mode(self):
        status = {**self.statuses[0], "context": "ci/circleci: Skip validation"}
        self.assertEqual(self.evidence([status], documentation_only=True), WORKFLOW)
        self.assertIsNone(self.evidence([status]))
        self.assertIsNone(self.evidence(self.statuses, documentation_only=True))
        self.assertIsNone(
            self.evidence(
                [{**status, "state": "pending"}, status], documentation_only=True
            )
        )
        self.assertIsNone(
            self.evidence([{**status, "creator": None}], documentation_only=True)
        )
        self.assertIsNone(
            self.evidence(
                [status],
                documentation_only=True,
                values={**self.values, "pipeline.event.name": "push"},
            )
        )

    def test_empty_or_duplicate_configured_jobs_cannot_prove_workflow(self):
        for jobs in [[], ["Compile", "Compile"]]:
            with self.subTest(jobs=jobs):
                self.assertIsNone(
                    self.evidence(self.statuses, config={**CONFIG, "jobs": jobs})
                )

    def test_scoped_proof_needs_one_matching_native_job_and_the_same_pr(self):
        status = {**self.statuses[0], "context": "ci/circleci: Mr Review (iOS)"}
        job = {
            "id": status["target_url"].rsplit("/", 1)[1],
            "name": CONFIG["mr_review_job"],
            "status": "success",
        }
        # CircleCI omits the token on the last page.
        page = {"items": [job]}

        def scoped(statuses, *, jobs=page, values=None):
            return self.evidence(
                statuses, mr_review_only=True, job_page=jobs, values=values
            )

        self.assertEqual(scoped([status]), WORKFLOW)
        self.assertEqual(scoped([status, *self.statuses]), WORKFLOW)
        self.assertIsNone(scoped([*self.statuses, status]))
        self.assertIsNone(self.evidence([status, *self.statuses]))
        self.assertIsNone(self.evidence([status], documentation_only=True))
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
