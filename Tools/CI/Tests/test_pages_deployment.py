"""The Pages queue serializes submissions, including interrupted and retried jobs."""

import json
import subprocess
import unittest

from Tools.CI.pages_deployment import check_previous
from Tools.repository import repository_root


class PagesDeploymentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.workflow = json.loads(
            subprocess.check_output(
                [
                    "ruby",
                    "-ryaml",
                    "-rjson",
                    "-e",
                    "puts JSON.generate(YAML.safe_load(File.read(ARGV.fetch(0)), aliases: true))",
                    str(
                        repository_root(__file__)
                        / ".github/workflows/installer-pages.yml"
                    ),
                ]
            )
        )

    def test_only_main_can_replace_a_pending_refresh(self):
        queue = self.workflow["concurrency"]
        self.assertEqual(
            queue["group"],
            "${{ github.ref == 'refs/heads/main' && 'installer-pages' || 'installer-pages-non-main' }}",
        )
        self.assertEqual(
            queue["queue"], "${{ github.run_attempt > 1 && 'max' || 'single' }}"
        )
        self.assertFalse(queue["cancel-in-progress"])

    def test_only_catalog_and_capture_fetches_receive_a_token(self):
        build = self.workflow["jobs"]["build"]
        for source in (self.workflow, build):
            self.assertNotIn("GH_TOKEN", source.get("env", {}))
        authenticated = [
            step["run"] for step in build["steps"] if "GH_TOKEN" in step.get("env", {})
        ]
        self.assertEqual(len(authenticated), 2)
        self.assertIn("Tools.InstallerKit.github_catalog", authenticated[0])
        self.assertIn("Tools.Flyover.flyover_pages fetch", authenticated[1])

    def test_deploy_and_cleanup_both_require_the_same_attempt_and_checkout(self):
        jobs = self.workflow["jobs"]
        self.assertEqual(
            jobs["build"]["outputs"]["build-attempt"], "${{ github.run_attempt }}"
        )
        self.assertEqual(
            jobs["build"]["env"]["PAGES_ARTIFACT"],
            "github-pages-${{ github.run_attempt }}",
        )
        self.assertEqual(
            jobs["build"]["outputs"]["build-sha"],
            "${{ steps.checkout.outputs.commit }}",
        )
        (upload,) = (
            step
            for step in jobs["build"]["steps"]
            if step.get("uses", "").startswith("actions/upload-pages-artifact@")
        )
        self.assertEqual(upload["with"]["name"], "${{ env.PAGES_ARTIFACT }}")
        self.assertEqual(upload["with"]["path"], "${{ env.PAGES_WORK }}/site")
        self.assertEqual(
            jobs["build"]["outputs"]["artifact-name"], "${{ env.PAGES_ARTIFACT }}"
        )
        self.assertEqual(
            jobs["deploy"]["steps"][-1]["with"]["artifact_name"],
            "${{ needs.build.outputs.artifact-name }}",
        )
        self.assertEqual(jobs["retain-flyover"]["needs"], ["build", "deploy"])
        self.assertEqual(
            jobs["retain-flyover"]["if"],
            "needs.deploy.outputs.page-url != '' && needs.build.outputs.has-captures == 'true'",
        )
        self.assertEqual(jobs["retain-flyover"]["permissions"], {"contents": "write"})
        self.assertNotEqual(jobs["deploy"]["permissions"].get("contents"), "write")
        for job in ("deploy", "retain-flyover"):
            guard, checkout = jobs[job]["steps"][:2]
            self.assertEqual(
                checkout["with"]["ref"], "${{ needs.build.outputs.build-sha }}"
            )
            self.assertEqual(
                guard["env"]["BUILD_ATTEMPT"],
                "${{ needs.build.outputs.build-attempt }}",
            )
            for attempt, expected in (("1", 1), ("2", 0)):
                result = subprocess.run(
                    ["bash", "-eu", "-c", guard["run"]],
                    env={"BUILD_ATTEMPT": attempt, "GITHUB_RUN_ATTEMPT": "2"},
                    text=True,
                    capture_output=True,
                )
                self.assertEqual(result.returncode, expected)
                if expected:
                    self.assertIn("App Install Site on main", result.stdout)
        commands = [step.get("run", "") for step in jobs["deploy"]["steps"]]
        deploy = next(
            i
            for i, step in enumerate(jobs["deploy"]["steps"])
            if step.get("name") == "Deploy install site"
        )
        self.assertIn("python3 -m Tools.CI.pages_deployment", commands[:deploy])

    def test_interrupted_attempt_at_the_same_sha_cannot_be_hidden_by_a_skipped_retry(
        self,
    ):
        jobs = {
            40: (9, 2, "pending"),
            30: (10, 2, "skipped"),
            20: (10, 1, "cancelled"),
            10: (8, 1, "success"),
        }

        def get(path):
            if path.startswith("deployments?"):
                return [{"id": identifier, "sha": "a" * 40} for identifier in jobs]
            if path.endswith("/statuses"):
                identifier = int(path.split("/")[1])
                run = jobs[identifier][0]
                return [
                    {
                        "log_url": f"https://github.com/owner/repo/actions/runs/{run}/job/{identifier}"
                    }
                ]
            if path.startswith("actions/jobs/"):
                identifier = int(path.split("/")[-1])
                run, attempt, conclusion = jobs[identifier]
                return {
                    "id": identifier,
                    "run_id": run,
                    "run_attempt": attempt,
                    "head_sha": "a" * 40,
                    "name": self.workflow["jobs"]["deploy"].get("name", "deploy"),
                    "head_branch": "main",
                    "workflow_name": self.workflow["name"],
                    "status": "in_progress" if identifier == 40 else "completed",
                    "steps": [{"name": "Deploy install site", "conclusion": conclusion}]
                    if conclusion
                    else [],
                }
            self.assertEqual(path, "pages/deployments/" + "a" * 40)
            return {"status": status}

        for status, confirmation in (
            ("deployment_in_progress", "20"),
            ("deployment_in_progress", "unsent-20"),
            ("unknown", "20"),
            ("", "20"),
            ("not_found", ""),
            ("succeed", ""),
            ("succeed", "30"),
        ):
            with (
                self.subTest(status=status, job=confirmation),
                self.assertRaisesRegex(ValueError, "job 20"),
            ):
                check_previous(get, 9, 2, confirmation)
        status = ""
        check_previous(get, 9, 2, "unsent-20")
        status = "succeed"
        check_previous(get, 9, 2, "20")

        # A job cancelled during setup never checked the preceding deployment.
        jobs[30] = (10, 2, None)
        with self.assertRaisesRegex(ValueError, "job 20"):
            check_previous(get, 9, 2, "unsent-30")
        check_previous(get, 9, 2, "unsent-30,20")
        jobs[30] = (10, 2, "skipped")
        jobs[20] = (10, 1, "success")
        status = "unknown"
        check_previous(get, 9, 2, "")
