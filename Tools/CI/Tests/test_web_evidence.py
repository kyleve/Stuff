"""Mutate the proposed web assignment, observed children and provider pages."""

from copy import deepcopy
from pathlib import Path
import subprocess
import tempfile
import unittest
from uuid import uuid4

from Tools.CI.Sources import web_evidence as web
from Tools.CI.Sources.ci_native_evidence import CIRCLECI_BOT_ID
from Tools.CI.Sources.web_selection import web_comparison
from Tools.repository import repository_root


def identifier():
    return str(uuid4())


class WebProofTests(unittest.TestCase):
    def setUp(self):
        self.root = repository_root(__file__)
        self.identity = {
            "repository": "owner/repo",
            "event": "pull_request",
            "pr": "53",
            "base": "a" * 40,
            "revision": "b" * 40,
            "tree": "c" * 40,
            "policy": "compare-v1",
            "config": "b" * 40,
            "pipeline_id": identifier(),
            "setup_job_id": identifier(),
        }
        self.preview = web_comparison(self.root, {}, {}, full=True)
        self.setup = web.assignment(self.preview, **self.identity)
        self.workflow, self.job = identifier(), identifier()
        self.initial = {
            "id": identifier(),
            "tag": "setup",
            "status": "success",
            "pipeline_id": self.setup["pipeline_id"],
        }
        self.web = {
            "id": self.workflow,
            "name": web.WORKFLOW,
            "status": "success",
            "pipeline_id": self.setup["pipeline_id"],
        }
        self.jobs = {"items": [{"id": self.job, "name": web.JOB, "status": "success"}]}
        self.selector = {
            "items": [
                {
                    "id": self.setup["setup_job_id"],
                    "name": "select-workflows",
                    "status": "success",
                }
            ]
        }
        identity = web.worker_identity(self.setup, self.workflow, self.job)
        self.results = [
            {"attempt": identity, "suite": suite, "status": "success"}
            for suite in self.setup["expected"]
        ]
        worker = web.worker_record(
            self.setup, self.workflow, self.job, reversed(self.results)
        )
        self.inputs = {
            "expected": self.setup,
            "setup": self.setup,
            "worker": worker,
            "workflows": {"items": [self.web, self.initial]},
            "setup_jobs": self.selector,
            "jobs": self.jobs,
            "run": "105",
            "attempt": "2",
        }

    def test_synthetic_github_identity_is_not_circleci_evidence(self):
        identity = self.results[0]["attempt"]
        self.assertEqual(
            identity, web.observed_identity(dict(identity, CIRCLECI="true"))
        )
        for env in (
            identity,
            dict(identity, CIRCLECI="true", GITHUB_ACTIONS="true"),
            dict(identity, CIRCLECI="true", CI_WEB_TREE=""),
        ):
            with self.assertRaises(ValueError):
                web.observed_identity(env)

    def test_matching_worker_and_verifier_are_distinct_proofs(self):
        record = web.verify_attempt(**self.inputs)
        web.validate_verification(
            self.setup, record, "105", "2", self.workflow, self.job
        )
        with self.assertRaises(ValueError):
            web.validate_verification(
                self.setup, record, "105", "3", self.workflow, self.job
            )
        with self.assertRaises(ValueError):
            web.validate_worker(self.setup, record, self.workflow, self.job)
        self.inputs["workflows"]["items"].reverse()
        self.assertEqual(web.verify_attempt(**self.inputs), record)

    def test_historical_export_is_readable_but_cannot_prove_current_work(self):
        legacy = dict(self.setup, version=1)
        legacy.pop("integrations")
        for key in ("inventory", "expected"):
            legacy[key] = sorted(
                (set(legacy[key]) - {"python:group:Pages"})
                | {"flyover:load-atlas", *web.LEGACY_PUBLICATION}
            )
        web.validate_assignment(legacy)
        with self.assertRaisesRegex(ValueError, "Stale web assignment version"):
            web.verify_attempt(**{**self.inputs, "expected": legacy, "setup": legacy})
        for changes in (
            {"integrations": []},
            {"integrations": ["flyover:command"] * 2},
        ):
            with self.assertRaises(ValueError):
                web.validate_assignment(dict(self.setup, **changes))

    def test_empty_requires_matching_explicit_empty_setup_and_no_worker(self):
        empty = dict(self.setup, sites=[], integrations=[], expected=[])
        inputs = dict(
            self.inputs,
            expected=empty,
            setup=empty,
            workflows={"items": [self.initial]},
            jobs=None,
            worker=None,
        )
        verified = web.verify_attempt(**inputs)
        web.validate_verification(empty, verified, "105", "2", "", "")
        for override in (
            {"setup": None},
            {"setup": self.setup},
            {"worker": self.inputs["worker"]},
            {"jobs": self.jobs},
            {"workflows": {"items": [self.initial, self.web]}},
            {"setup": dict(empty, expected=None)},
        ):
            with self.assertRaises(ValueError):
                web.verify_attempt(**dict(inputs, **override))

    def test_failed_second_browser_repeated_skipped_and_stale_children(self):
        second = next(
            row for row in self.results if "subway-mosaic:test:browser" in row["suite"]
        )
        remaining = [row for row in self.results if row != second]
        for bad in (
            remaining,
            [*self.results, second],
            [*remaining, dict(second, status="failure")],
            [*remaining, dict(second, status="skipped")],
            [*remaining, dict(second, attempt={"GITHUB_JOB": "test-web"})],
            [
                *remaining,
                dict(
                    second,
                    attempt=dict(
                        second["attempt"], CIRCLE_WORKFLOW_JOB_ID=identifier()
                    ),
                ),
            ],
        ):
            with self.assertRaises(ValueError):
                web.worker_record(self.setup, self.workflow, self.job, bad)

    def test_stale_failed_or_ambiguous_attempts_are_rejected(self):
        worker = self.inputs["worker"]
        failed = dict(self.web, id=identifier(), status="failed")
        for change in (
            {"setup": dict(self.setup, version=True)},
            {"setup": dict(self.setup, revision="d" * 40, config="d" * 40)},
            {"setup": dict(self.setup, tree="d" * 40)},
            {"setup": dict(self.setup, policy="previous")},
            {"worker": dict(worker, pipeline_id=identifier())},
            {"worker": dict(worker, workflow_id=identifier())},
            {"worker": dict(worker, verified=1)},
            {"worker": dict(worker, executed=worker["executed"][:-1])},
            {"worker": None},
            {"setup_jobs": {"items": []}},
            {
                "setup_jobs": {
                    "items": [dict(self.selector["items"][0], id=identifier())]
                }
            },
            {"workflows": {"items": [self.web, dict(self.initial, status="failed")]}},
            {"workflows": {"items": [self.initial, failed, self.web]}},
            {"workflows": {"items": [self.initial, self.web, failed]}},
            {
                "workflows": {
                    "items": [self.initial, dict(self.web, pipeline_id=identifier())]
                }
            },
            {"jobs": dict(self.jobs, next_page_token="another")},
            {"jobs": {"items": [dict(self.jobs["items"][0], status="canceled")]}},
            {"jobs": {"items": self.jobs["items"] * 2}},
        ):
            with self.subTest(keys=list(change)), self.assertRaises(ValueError):
                web.verify_attempt(**dict(self.inputs, **change))

    def test_both_manual_and_nightly_api_controls_require_full_web(self):
        gate = dict(self.setup, event="api", pr="", base="")
        web.validate_assignment(gate)
        with self.assertRaises(ValueError):
            web.validate_assignment(dict(gate, sites=[], expected=[]))
        for field, value in (
            ("provider", "github_actions"),
            ("environment", "Linux"),
            ("expected", gate["expected"][1:]),
            ("config", "d" * 40),
            ("setup_job_id", gate["pipeline_id"]),
        ):
            with self.assertRaises(ValueError):
                web.validate_assignment(dict(gate, **{field: value}))

    def test_dropped_project_repeated_work_or_other_provider_blocks_assignment(self):
        rows = self.preview["proposed"]
        for invalid in (
            rows[1:],
            [*rows, rows[0]],
            [dict(rows[0], provider="github_actions"), *rows[1:]],
            [row for row in rows if "test:browser:renderings" not in row["suite"]],
        ):
            with self.assertRaises(ValueError):
                web.assignment(dict(self.preview, proposed=invalid), **self.identity)

    def test_old_green_status_cannot_replace_newer_failure(self):
        since = "2026-12-22T12:00:00Z"
        job = self.setup["setup_job_id"]
        pending = {
            "creator": {"id": CIRCLECI_BOT_ID},
            "context": "ci/circleci: select-workflows",
            "target_url": f"https://app.circleci.com/workflow/{self.initial['id']}/job/{job}",
            "created_at": since,
            "state": "pending",
        }
        green = dict(pending, state="success")
        self.assertEqual(
            web.fresh_setup([green, pending], since), (self.initial["id"], job)
        )
        for statuses in (
            [green],
            [green, dict(pending, creator={"id": 5})],
            [green, pending, dict(pending, state="failure")],
            [
                green,
                pending,
                dict(
                    pending, target_url=pending["target_url"].replace(job, identifier())
                ),
            ],
            [green, dict(pending, created_at="2026-12-22T11:59:58Z")],
        ):
            with self.assertRaises(ValueError):
                web.fresh_setup(statuses, since)

    def test_playwright_case_id_and_expected_skip_are_part_of_parity(self):
        def spec(case, status):
            return {
                "id": case,
                "tests": [
                    {
                        "projectName": "phone",
                        "results": [{"status": status, "retry": 0}],
                    }
                ],
            }

        report = {"suites": [{"specs": [spec("a", "passed"), spec("b", "skipped")]}]}
        expected = web.browser_cases(report)
        web.browser_cases(report, expected=expected)
        retry = deepcopy(spec("a", "passed"))
        retry["tests"][0]["results"][0]["retry"] = 1
        for first, second in (
            (retry, spec("b", "skipped")),
            (spec("a", "passed"), spec("b", "passed")),
            (spec("a", "passed"), spec("c", "skipped")),
            (spec("a", "passed"), spec("a", "passed")),
            (spec("a", "skipped"), spec("b", "skipped")),
        ):
            with self.assertRaises(ValueError):
                web.browser_cases({"specs": [first, second]}, expected=expected)

    def test_checkout_must_match_the_requested_parents(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)

            def git(*args):
                return subprocess.check_output(
                    [
                        "git",
                        "-c",
                        "user.name=Tests",
                        "-c",
                        "user.email=test@example.com",
                        "-c",
                        "commit.gpgsign=false",
                        "-c",
                        "core.hooksPath=/dev/null",
                        *args,
                    ],
                    cwd=root,
                    text=True,
                ).strip()

            git("init", "-q")
            tree = git("write-tree")
            base = git("commit-tree", tree, "-m", "base")
            head = git("commit-tree", tree, "-p", base, "-m", "head")
            merge = git("commit-tree", tree, "-p", base, "-p", head, "-m", "merge")
            self.assertEqual(web.checkout_tree(root, merge, head, base), tree)
            self.assertEqual(web.checkout_tree(root, head, head), tree)
            with self.assertRaises(ValueError):
                web.checkout_tree(root, merge, base, head)
            with self.assertRaises(ValueError):
                web.checkout_tree(root, merge, head)
