import copy
import unittest
from unittest.mock import Mock

from Tools.ci_actions_evidence import ActionsRun, validated_actions_run


class ActionsEvidenceTests(unittest.TestCase):
    def setUp(self):
        self.head = "a" * 40
        self.tree = "b" * 40
        self.run = {
            "id": 123,
            "run_attempt": 2,
            "path": ".github/workflows/ci.yml",
            "event": "pull_request",
            "status": "completed",
            "conclusion": "success",
            "head_sha": self.head,
            "pull_requests": [],
            "repository": {"id": 3, "full_name": "owner/repo"},
            "head_repository": {"id": 3},
        }
        self.marker = f"Check agent guidance for PR #42 on tree {self.tree}"
        self.config = {
            "classifier": "Inspect",
            "workers": ["Compile", "Test"],
            "mr_review_step": "Validate Mr Review scope",
            "mr_review_skipped_workers": ["Test"],
            "subway_mosaic_step": "Validate Subway Mosaic scope",
            "subway_mosaic_skipped_workers": ["Compile"],
        }
        self.jobs = {
            name: {
                "name": name,
                "status": "completed",
                "conclusion": "success",
                "run_id": 123,
                "run_attempt": 2,
                "head_sha": self.head,
                "steps": [],
            }
            for name in ("Inspect", "Compile", "Test")
        }
        self.jobs["Inspect"]["steps"].append(
            {"name": self.marker, "status": "completed", "conclusion": "success"}
        )

    def select(self, run=None, jobs=None, total_count=None, config=None):
        jobs = list(self.jobs.values()) if jobs is None else jobs
        self.get = Mock(
            side_effect=[
                {"workflow_runs": [self.run if run is None else run]},
                {
                    "total_count": len(jobs) if total_count is None else total_count,
                    "jobs": jobs,
                },
            ]
        )
        return validated_actions_run(
            self.get,
            42,
            self.head,
            self.tree,
            self.config if config is None else config,
        )

    def test_uses_actual_checkout_tree_even_after_pr_association_disappears(self):
        self.assertEqual(
            self.select(),
            ActionsRun(
                "https://github.com/owner/repo/actions/runs/123/attempts/2", False
            ),
        )
        self.assertEqual(
            [call.args[0] for call in self.get.call_args_list],
            [
                f"actions/workflows/ci.yml/runs?event=pull_request&head_sha={self.head}&per_page=1",
                "actions/runs/123/attempts/2/jobs?per_page=100",
            ],
        )

    def test_documentation_run_requires_all_workers_skipped_and_guidance_passed(self):
        for name in self.config["workers"]:
            self.jobs[name]["conclusion"] = "skipped"
        self.assertEqual(
            self.select(),
            ActionsRun(
                "https://github.com/owner/repo/actions/runs/123/attempts/2", True
            ),
        )
        self.jobs["Inspect"]["conclusion"] = "skipped"
        self.assertIsNone(self.select())
        self.jobs["Inspect"]["conclusion"] = "success"
        self.jobs["Inspect"]["steps"][0]["name"] = "Agent guidance check"
        self.assertIsNone(self.select())

    def test_requires_successful_same_repository_ci_pull_request_run(self):
        for overrides in (
            {"event": "push"},
            {"path": ".github/workflows/custom.yml"},
            {"head_sha": self.tree},
            {"head_repository": {"id": 4}},
            {"status": "in_progress"},
            {"conclusion": "cancelled"},
            {"pull_requests": [{"number": 41, "head": {"sha": self.head}}]},
        ):
            with self.subTest(overrides=overrides):
                self.assertIsNone(self.select(run={**self.run, **overrides}))
                self.assertEqual(self.get.call_count, 1)

    def test_mr_review_requires_the_exact_partial_run_and_both_classifier_steps(self):
        self.jobs["Test"]["conclusion"] = "skipped"
        steps = self.jobs["Inspect"]["steps"]
        marker = {**steps[0], "name": self.config["mr_review_step"]}
        self.assertIsNone(self.select())
        steps.append(marker)
        evidence = self.select()
        self.assertTrue(evidence.mr_review_only)
        self.assertFalse(evidence.documentation_only)
        for change in (
            {"status": "queued"},
            {"conclusion": "skipped"},
            {"conclusion": "failure"},
            {"name": marker["name"] + " suffix"},
        ):
            with self.subTest(change=change):
                steps[1] = {**marker, **change}
                self.assertIsNone(self.select())
        steps[1] = marker
        for compile_result, test_result in (
            ("success", "success"),
            ("skipped", "skipped"),
            ("skipped", "success"),
            ("cancelled", "skipped"),
        ):
            with self.subTest(compile_result=compile_result, test_result=test_result):
                self.jobs["Compile"]["conclusion"] = compile_result
                self.jobs["Test"]["conclusion"] = test_result
                self.assertIsNone(self.select())
        self.jobs["Compile"]["conclusion"] = "success"
        self.jobs["Test"]["conclusion"] = "skipped"
        steps.append(marker)
        self.assertIsNone(self.select())
        steps[:] = [marker]
        self.assertIsNone(self.select())

    def test_subway_mosaic_requires_matching_workers_and_one_successful_scope(self):
        steps = self.jobs["Inspect"]["steps"]
        mosaic = {**steps[0], "name": self.config["subway_mosaic_step"]}
        reader = {**steps[0], "name": self.config["mr_review_step"]}
        self.jobs["Compile"]["conclusion"] = "skipped"
        self.assertIsNone(self.select())
        steps.extend([mosaic, {**reader, "conclusion": "skipped"}])
        evidence = self.select()
        self.assertTrue(evidence.subway_mosaic_only)
        self.assertFalse(evidence.documentation_only)
        self.assertFalse(evidence.mr_review_only)
        for extra in (mosaic, reader):
            steps[-1] = extra
            self.assertIsNone(self.select())
        steps.pop()
        self.jobs["Test"]["conclusion"] = "skipped"
        self.assertIsNone(self.select())
        self.jobs["Compile"]["conclusion"] = "success"
        self.assertIsNone(self.select())

    def test_unselected_scope_step_keeps_full_and_documentation_runs_eligible(self):
        self.jobs["Inspect"]["steps"].append(
            {
                "name": self.config["mr_review_step"],
                "status": "completed",
                "conclusion": "skipped",
            }
        )
        self.assertFalse(self.select().mr_review_only)
        for name in self.config["workers"]:
            self.jobs[name]["conclusion"] = "skipped"
        self.assertTrue(self.select().documentation_only)

    def test_rejects_skipped_missing_or_mixed_attempt_jobs(self):
        remaining = [job for job in self.jobs.values() if job["name"] != "Test"]
        self.assertIsNone(self.select(jobs=remaining))
        self.assertIsNone(self.select(jobs=remaining + [remaining[0]]))
        self.assertIsNone(self.select(total_count=len(self.jobs) + 1))
        for changes in (
            {"conclusion": "skipped"},
            {"status": "queued"},
            {"run_attempt": 1},
            {"run_id": 124},
            {"head_sha": self.tree},
        ):
            with self.subTest(changes=changes):
                self.assertIsNone(
                    self.select(jobs=remaining + [{**self.jobs["Test"], **changes}])
                )

    def test_requires_configured_worker_set_and_classifier_role(self):
        for config in (
            {"classifier": "Inspect", "workers": ["Compile"]},
            {"classifier": "Inspect", "workers": ["Compile", "Publish"]},
            {"classifier": "Compile", "workers": ["Inspect", "Test"]},
        ):
            with self.subTest(config=config):
                self.assertIsNone(self.select(config=config))

    def test_only_completed_classifier_step_can_attest_pr_and_tree(self):
        for marker in (
            None,
            self.marker.replace("#42", "#24"),
            self.marker.replace(self.tree, self.head),
            self.marker + " suffix",
        ):
            with self.subTest(marker=marker):
                jobs = copy.deepcopy(self.jobs)
                steps = jobs["Inspect"]["steps"]
                jobs["Compile"]["steps"] = copy.deepcopy(steps)
                if marker:
                    steps[0]["name"] = marker
                else:
                    steps[0]["conclusion"] = "skipped"
                self.assertIsNone(self.select(jobs=list(jobs.values())))
