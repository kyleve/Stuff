"""A successful GitHub Actions attempt with the workers and steps for one decision."""

import json

from Tools.CI.Sources.ci_changes import Decision
from Tools.repository import repository_root


class ActionsEvidence:
    def __init__(self, decision: Decision):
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
        architecture = decision.selection == "architecture"
        tools = decision.selection == "tools" or architecture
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
