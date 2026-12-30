"""Check the bootstrap without loading scripts from a contributor's checkout."""

from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
from uuid import uuid4

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import setup


class SetupTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        root = Path(directory.name)
        self.request = root / "request.json"
        self.schedule = root / "schedule.json"
        files = patch.multiple(
            setup,
            REPO=root,
            REQUEST=self.request,
            EXPLANATION=root / "why.txt",
            SCHEDULE=self.schedule,
        )
        files.start()
        self.addCleanup(files.stop)
        self.event = dict(
            CI_EVENT="pull_request",
            CI_PR_NUMBER="4",
            CI_BASE_REF="main",
            CI_CONFIG_SHA="a" * 40,
            CI_CHECKOUT_SHA="a" * 40,
            CI_HEAD_SHA="a" * 40,
            CI_PIPELINE=str(uuid4()),
            CIRCLE_WORKFLOW_ID=str(uuid4()),
            CIRCLE_WORKFLOW_JOB_ID=str(uuid4()),
        )

    def test_bootstrap_without_a_planner_and_override_both_require_full(self):
        merge = "c" * 40
        for override, reason in ((False, "No planner"), (True, "override")):
            replies = ["b" * 40, "", f"{merge} {'b' * 40} {'a' * 40}", ""]
            if not override:
                replies.append("")
            replies.append("Plans/new.md\0")
            with (
                self.subTest(override=override),
                patch.dict(os.environ, self.event),
                patch.object(setup, "FULL_OVERRIDE", override),
                patch.object(setup, "git", side_effect=replies),
            ):
                self.request.parent.mkdir(exist_ok=True)
                with patch.object(
                    setup, "REQUEST", self.request.parent / "ios" / "request.json"
                ):
                    setup.plan()
                    setup.place()
                    request = json.loads(setup.REQUEST.read_bytes())
                    self.assertEqual(request["base"], "b" * 40)
                    work = request["work"]
                    self.assertEqual(work["mode"], "full")
                    self.assertIn(reason, work["reason"])
                    self.assertEqual(setup.parameters()["ios_layout"], "sharded")
                    setup.REQUEST.unlink()
                    setup.REQUEST.parent.rmdir()

    def test_changed_merge_or_configuration_cannot_run(self):
        for parents, delta in (
            (f"{'d' * 40} {'a' * 40}", ""),
            (f"{'a' * 40} {'b' * 40}", ""),
            (f"{'b' * 40} {'a' * 40}", ".circleci/config.yml"),
        ):
            with (
                patch.object(
                    setup,
                    "git",
                    side_effect=["b" * 40, "", f"{'c' * 40} {parents}", delta],
                ),
                self.assertRaises(ValueError),
            ):
                setup.pins(self.event)

    def test_planner_cannot_forward_the_key_or_modify_shell_startup(self):
        module = self.request.parent / "Tools/CI"
        module.mkdir(parents=True)
        # Simulate a manifest trying to copy the setup job's environment.
        (module / "ios_plan.py").write_text(
            "import json,os,sys\n"
            "with open(sys.argv[-1], 'w') as f: json.dump(dict(os.environ),f)\n"
        )
        with patch.dict(
            os.environ, CIRCLE_CONTINUATION_KEY="example", BASH_ENV="/tmp/ignored"
        ):
            setup.planner("plan", self.schedule, 10)
        child = json.loads(self.schedule.read_bytes())
        self.assertNotIn("CIRCLE_CONTINUATION_KEY", child)
        self.assertNotIn("BASH_ENV", child)

    def test_timing_timeout_keeps_the_original_obligation(self):
        for work, expected in [
            ({"mode": "empty"}, "none"),
            ({"mode": "focused", "images": []}, "serial"),
            (
                {"mode": "focused", "images": ["Tests/Art"], "apps": ["Tests/Host"]},
                "sharded",
            ),
        ]:
            self.request.write_bytes(setup.canonical({"work": work, "merge": "a" * 40}))
            with (
                patch.object(
                    setup, "planner", side_effect=subprocess.TimeoutExpired("place", 30)
                ) as planner,
                patch.dict(os.environ, self.event),
            ):
                setup.place()
                self.assertEqual(planner.called, bool(work.get("images")))
                self.assertEqual(setup.parameters()["ios_layout"], expected)
                self.assertEqual(json.loads(self.request.read_bytes())["work"], work)

    def test_a_broken_scheduler_is_not_a_timing_timeout(self):
        self.request.write_bytes(
            setup.canonical({"work": {"mode": "focused", "images": ["Tests/Art"]}})
        )
        marker = b'{"layout":'
        self.schedule.write_bytes(marker)
        with patch.object(setup, "planner") as planner:
            with self.assertRaises(json.JSONDecodeError):
                setup.place()
            planner.side_effect = subprocess.CalledProcessError(1, "place")
            with self.assertRaises(subprocess.CalledProcessError):
                setup.place()
        self.assertEqual(self.schedule.read_bytes(), marker)

    def test_push_plans_the_range_and_freezes_the_pushed_commit(self):
        before = "b" * 40
        after = self.event["CI_CHECKOUT_SHA"]
        path = self.request.parent / "ios" / "request.json"

        def plan_range(action, explanation, timeout):
            request = json.loads(path.read_bytes())
            self.assertEqual((request["base"], request["merge"]), (before, after))
            request["work"] = {"mode": "focused", "images": []}
            path.write_bytes(setup.canonical(request))
            explanation.write_text("Run selected units")

        with (
            patch.dict(os.environ, self.event, CI_EVENT="push", CI_BRANCH="main"),
            patch.object(setup, "REQUEST", path),
            patch.object(setup, "git", side_effect=["", before, "planner", "", ""]),
            patch.object(subprocess, "check_output", return_value=before),
            patch.object(setup, "planner", side_effect=plan_range),
        ):
            setup.plan()
            setup.place()
            params = setup.parameters()
            self.assertEqual(
                (params["ios_mode"], params["ios_layout"]), ("focused", "serial")
            )
            self.assertEqual(params["ios_merge"], after)

    def test_unchanged_schedule_needs_an_explicit_matching_success(self):
        event = dict(
            self.event, CI_EVENT="schedule", CI_BRANCH="main", CI_PR_NUMBER="<nil>"
        )
        workflow = str(uuid4())
        with (
            patch.dict(os.environ, event),
            patch.object(
                setup, "REQUEST", self.request.parent / "ios" / "request.json"
            ),
            patch.object(setup, "git"),
            patch.object(subprocess, "check_output", return_value=workflow) as lookup,
        ):
            setup.plan()
            setup.place()
            self.assertEqual(setup.parameters(), {"ios_mode": "covered"})
            self.assertEqual(
                lookup.call_args.args[0][-3:],
                ["schedule", event["CI_PIPELINE"], event["CI_CHECKOUT_SHA"]],
            )
            with (
                patch.dict(os.environ, CIRCLE_WORKFLOW_JOB_ID=str(uuid4())),
                self.assertRaisesRegex(ValueError, "coverage"),
            ):
                setup.parameters()
            # A replacement file with all the right pins cannot authorize a skip.
            request = json.loads(setup.REQUEST.read_bytes())
            request["work"] = {"mode": "covered", "workflow": str(uuid4())}
            setup.REQUEST.write_bytes(setup.canonical(request))
            with self.assertRaisesRegex(ValueError, "coverage"):
                setup.parameters()
            setup.REQUEST.unlink()
            with self.assertRaisesRegex(ValueError, "Missing validation decision"):
                setup.parameters()

    def test_main_runs_in_full_on_missing_or_inconsistent_evidence(self):
        for index, (event, reply) in enumerate(
            (
                ("schedule", ""),
                ("schedule", subprocess.TimeoutExpired("lookup", 20)),
                ("push", "b" * 40),
                ("push", ""),
            )
        ):
            path = self.request.parent / str(index) / "request.json"
            with (
                self.subTest(event=event, reply=reply),
                patch.dict(os.environ, self.event, CI_EVENT=event, CI_BRANCH="main"),
                patch.object(setup, "REQUEST", path),
                patch.object(setup, "git", return_value="c" * 40),
                patch.object(subprocess, "check_output", side_effect=[reply]),
            ):
                setup.plan()
                setup.place()
                params = setup.parameters()
                self.assertEqual(
                    (params["ios_mode"], params["ios_layout"]), ("full", "sharded")
                )
                self.assertEqual(params["ios_merge"], self.event["CI_CHECKOUT_SHA"])
                self.assertIsNone(json.loads(path.read_bytes())["base"])

    def test_a_failed_evidence_checkout_cannot_suppress_daily_validation(self):
        request = setup.pins(dict(self.event, CI_EVENT="schedule", CI_BRANCH="main"))
        with patch.object(
            setup, "git", side_effect=subprocess.CalledProcessError(1, "git")
        ):
            self.assertIsNone(setup.main_evidence(request))

    def test_lost_continuation_response_never_resubmits(self):
        with (
            patch.dict(os.environ, self.event, CI_BASE_REF="parent"),
            patch.object(setup, "git", return_value="pinned config") as git,
            patch.object(setup, "build_opener") as opener,
        ):
            post = opener.return_value.open
            post.side_effect = TimeoutError()
            with self.assertRaises(TimeoutError):
                setup.submit("single-use")
            git.assert_called_once_with("show", "a" * 40 + ":.circleci/continue.yml")
            post.assert_called_once()
            self.assertEqual(
                json.loads(post.call_args.args[0].data),
                {
                    "configuration": "pinned config",
                    "continuation-key": "single-use",
                    "parameters": {},
                },
            )
