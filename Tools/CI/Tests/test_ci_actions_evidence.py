import copy
import json
import unittest
from unittest.mock import Mock

from Tools.CI.Sources.ci_actions_evidence import (
    matches_validation,
    validated_actions_run,
)
from Tools.CI.Sources.ci_changes import Decision
from Tools.repository import repository_root


class ActionsEvidenceTests(unittest.TestCase):
    def setUp(self):
        self.head = "a" * 40
        self.tree = "b" * 40
        self.base = "c" * 40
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
        self.config = json.loads(
            (repository_root(__file__) / "Tools/CI/ci-validation-jobs.json").read_text()
        )["github_actions"]
        self.marker = f"Check agent guidance for PR #42 on tree {self.tree}"
        self.classifier = self.config["classifier"]
        self.populate(Decision("native", ""))

    def populate(self, decision):
        self.decision = decision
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
            for name in (
                self.classifier,
                *self.config["workers"],
                *self.config["nightly_jobs"].values(),
            )
        }
        for name in self.config["nightly_jobs"].values():
            self.jobs[name]["conclusion"] = "skipped"
        self.steps = self.jobs[self.classifier]["steps"]

        def step(name, required=True):
            return {
                "name": name,
                "status": "completed",
                "conclusion": "success" if required else "skipped",
            }

        self.steps.extend(
            [
                step(self.marker),
                step("PR base " + self.base),
                step(self.config["selection_step"] + " " + decision.selection),
                step(
                    self.config["tla_check_step"] + " " + " ".join(decision.tla_specs),
                    bool(decision.tla_specs),
                ),
            ]
        )
        ordinary = decision.selection == "native"
        reader = decision.selection == "review"
        web = decision.selection == "web"
        architecture = decision.selection == "architecture"
        tools = decision.selection == "tools" or web or architecture
        active = set(self.config["workers"]) if ordinary else set()
        if reader:
            active.update(
                ["Lint & Formatting", "Build & Test (macOS)", "Bumper Bowling"]
            )
        active.add("Web Checks & Tests")
        if architecture:
            active.add("Bumper Bowling")
        if tools:
            active.update(["Lint & Formatting", "Tool Tests"])
        for job in set(self.config["workers"]) - active:
            self.jobs[job]["conclusion"] = "skipped"
        selected = {
            "run_lint": ordinary or reader or tools,
            "run_web": True,
            "run_architecture": ordinary or architecture or reader,
            "run_native": ordinary or reader,
            "run_tools": ordinary or tools,
            "run_architecture_rules": ordinary or architecture,
            "run_host_tests": ordinary,
            "run_review_tests": decision.review_available,
            "run_review_architecture": reader,
            "run_boundary_tests": decision.run_boundary_tests,
            "run_region_check": decision.run_region_check,
            "run_installer_preflight": decision.run_installer_preflight,
        }
        for name, declaration in self.config["steps"].items():
            if declaration["job"] in active:
                self.jobs[declaration["job"]]["steps"].append(
                    step(name, selected[declaration["flag"]])
                )

        self.jobs["Web Checks & Tests"]["steps"].append(
            step("Verified web pipeline 11111111-1111-1111-1111-111111111111")
        )
        if "Tool Tests" in active:
            self.jobs["Tool Tests"]["steps"].append(
                step("Verified tool groups " + decision.tool_groups)
            )

    def test_skipped_reader_checks_need_a_native_mac_proof_in_the_same_attempt(self):
        for mode in ("native", "review"):
            self.populate(Decision(mode, "", review_available=True))
            steps = self.jobs["Build & Test (macOS)"]["steps"]
            reader = [step for step in steps if "Mr Review" in step["name"]]
            self.assertEqual(len(reader), 2)
            for step in reader:
                step["conclusion"] = "skipped"
            self.assertIsNone(self.select())
            proof = dict(
                name="Verified unaffected Mr Review inputs",
                status="completed",
                conclusion="success",
            )
            steps.append(proof)
            self.assertEqual(self.select() is not None, mode == "native")
            reader[0]["conclusion"] = "success"
            self.assertIsNone(self.select())
            reader[0]["conclusion"] = "skipped"
            steps.append(proof)
            self.assertIsNone(self.select())

    def test_green_wrapper_and_group_marker_do_not_replace_child_verification(self):
        self.populate(Decision("tools", "", tool_groups="Testing"))
        self.assertIsNotNone(self.select())
        for job, gate in (
            ("Tool Tests", "Verify tool suites"),
            ("Lint & Formatting", "Verify lint suites"),
        ):
            step = next(
                step for step in self.jobs[job]["steps"] if step["name"] == gate
            )
            step["conclusion"] = "failure"
            self.assertIsNone(self.select())
            step["conclusion"] = "success"

    def test_reuse_rejects_another_group_or_invalid_pipeline(self):
        self.populate(Decision("tools", "", tool_groups="Reports Testing"))
        self.assertIsNotNone(self.select())
        self.assertIsNone(
            self.select(decision=Decision("tools", "", tool_groups="Reports"))
        )
        self.jobs["Web Checks & Tests"]["steps"][-1]["name"] = (
            "Verified web pipeline stale"
        )
        self.assertIsNone(self.select())

    def select(
        self, run=None, jobs=None, total_count=None, base_sha=None, decision=None
    ):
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
            self.config,
            base_sha=base_sha or self.base,
            decision=decision or self.decision,
        )

    def test_uses_actual_checkout_tree_even_after_pr_association_disappears(self):
        self.assertEqual(
            self.select()[0],
            "https://github.com/owner/repo/actions/runs/123/attempts/2",
        )
        self.assertEqual(
            [call.args[0] for call in self.get.call_args_list],
            [
                f"actions/workflows/ci.yml/runs?event=pull_request&head_sha={self.head}&per_page=1",
                "actions/runs/123/attempts/2/jobs?per_page=100",
            ],
        )

    def test_historical_run_has_old_job_sha_but_current_pr_association(self):
        self.run["pull_requests"] = [{"number": 42, "head": {"sha": "d" * 40}}]
        self.assertIsNotNone(self.select())
        self.assertIsNone(self.select(base_sha=self.tree))
        self.run["pull_requests"][0]["number"] = 43
        self.assertIsNone(self.select())
        self.run["pull_requests"][0]["number"] = 42
        self.jobs["Tool Tests"]["head_sha"] = "d" * 40
        self.assertIsNone(self.select())

    def test_requires_successful_same_repository_ci_pull_request_run(self):
        for overrides in (
            {"event": "push"},
            {"event": "schedule"},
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

    def test_each_selection_requires_its_actual_workers_and_steps(self):
        for decision in (
            Decision("documentation", ""),
            Decision("independent", "", ("Run",)),
            Decision("tools", "", ("Run",)),
            Decision("web", "", ("Run",)),
            Decision("architecture", ""),
            Decision("native", ""),
            Decision(
                "native",
                "",
                ("Run",),
                run_boundary_tests=True,
                run_installer_preflight=True,
                review_available=True,
            ),
            Decision("mosaic", "", ("Run",)),
            Decision("review", "", ("Run",), review_available=True),
        ):
            self.populate(decision)
            self.assertIsNotNone(self.select())
            for job in self.jobs.values():
                with self.subTest(decision=decision, job=job["name"]):
                    original = job["conclusion"]
                    job["conclusion"] = (
                        "success" if original == "skipped" else "skipped"
                    )
                    self.assertIsNone(self.select())
                    job["conclusion"] = original
                    for check in job["steps"]:
                        expected = check["conclusion"]
                        for result in ("success", "skipped", "failure", "cancelled"):
                            if result != expected:
                                check["conclusion"] = result
                                self.assertIsNone(self.select(), check["name"])
                        check["conclusion"] = expected

    def test_reused_attempt_explains_a_skip_but_cannot_prove_execution(self):
        skipped = Decision("reused", "")
        self.populate(skipped)
        self.assertTrue(matches_validation(self.jobs, self.config, skipped))
        self.assertIsNone(self.select())
        self.assertIsNone(self.select(decision=Decision("native", "")))
        self.jobs["Tool Tests"]["conclusion"] = "failure"
        self.assertFalse(matches_validation(self.jobs, self.config, skipped))

    def test_a_successful_wrapper_requires_the_child_gate_for_reuse(self):
        checks = self.jobs["Build & Test (macOS)"]["steps"]
        host = next(s for s in checks if s["name"] == "Host-side regression tests")
        gate = next(
            s for s in checks if s["name"] == "Verify host suites and ownership"
        )
        self.assertEqual(host["conclusion"], "success")
        self.assertIsNotNone(self.select())
        for status in ("skipped", "failure", "cancelled"):
            gate["conclusion"] = status
            self.assertIsNone(self.select())
        checks.remove(gate)
        self.assertIsNone(self.select())

    def test_missing_or_duplicate_steps_do_not_count_as_successful_checks(self):
        for job in self.jobs.values():
            steps = job["steps"]
            for index, original in enumerate(steps.copy()):
                with self.subTest(name=original["name"]):
                    steps.pop(index)
                    self.assertIsNone(self.select())
                    steps.insert(index, original)
                    steps.append(original)
                    self.assertIsNone(self.select())
                    steps.pop()
                    steps[index] = {**original, "status": "in_progress"}
                    self.assertIsNone(self.select())
                    steps[index] = original

    def test_models_require_the_exact_sorted_names_in_one_step(self):
        self.populate(Decision("native", "", ("A-1", "B_2")))
        check = self.steps[-1]
        self.assertIsNotNone(self.select())
        for suffix in (
            "",
            " ",
            "A",
            " A",
            " A-1  B_2",
            " A-1 B_2 ",
            " A-1 A-1",
            " B_2 A-1",
            " ../A",
            " --list",
        ):
            with self.subTest(suffix=suffix):
                self.steps[-1] = {
                    **check,
                    "name": self.config["tla_check_step"] + suffix,
                }
                self.assertIsNone(self.select())
        self.steps[-1] = check
        self.assertIsNone(self.select(decision=Decision("native", "", ("A-1",))))
        self.assertIsNone(self.select(decision=Decision("native", "")))

    def test_skipped_workers_cannot_claim_successful_steps(self):
        self.populate(Decision("documentation", ""))
        self.jobs["Tool Tests"]["steps"] = [
            {
                "name": "Python and Ruby tool tests",
                "status": "completed",
                "conclusion": "success",
            }
        ]
        self.assertIsNone(self.select())

    def test_nightly_jobs_must_be_present_and_skipped_on_pr_attempts(self):
        for name in self.config["nightly_jobs"].values():
            with self.subTest(job=name):
                self.assertIsNone(
                    self.select(
                        jobs=[j for j in self.jobs.values() if j["name"] != name]
                    )
                )
                self.jobs[name]["steps"] = [{"conclusion": "success"}]
                self.assertIsNone(self.select())
                self.jobs[name]["steps"] = []

    def test_a_reused_or_legacy_run_cannot_stand_in_for_the_original_checks(self):
        self.populate(Decision("reused", ""))
        self.assertIsNone(self.select(decision=Decision("native", "")))
        self.assertIsNone(self.select(decision=Decision("documentation", "")))
        self.steps[2]["name"] = "Validate WhereCore test scope"
        self.assertIsNone(self.select(decision=Decision("documentation", "")))

    def test_rejects_missing_or_mixed_attempt_jobs(self):
        remaining = [job for job in self.jobs.values() if job["name"] != "Tool Tests"]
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
                    self.select(
                        jobs=remaining + [{**self.jobs["Tool Tests"], **changes}]
                    )
                )

    def test_only_completed_classifier_step_can_attest_pr_and_tree(self):
        for marker in (
            None,
            self.marker.replace("#42", "#24"),
            self.marker.replace(self.tree, self.head),
            self.marker + " suffix",
        ):
            with self.subTest(marker=marker):
                jobs = copy.deepcopy(self.jobs)
                steps = jobs[self.classifier]["steps"]
                jobs["Tool Tests"]["steps"].extend(copy.deepcopy(steps))
                if marker:
                    steps[0]["name"] = marker
                else:
                    steps[0]["conclusion"] = "skipped"
                self.assertIsNone(self.select(jobs=list(jobs.values())))
