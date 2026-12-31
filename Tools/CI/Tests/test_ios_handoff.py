"""A green status or a self-consistent continuation cannot authorize a reduction."""

from http.client import IncompleteRead
from io import BytesIO
import json
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from uuid import uuid4

from Tools.CI import ios, ios_handoff, ios_plan, ios_provider, ios_request, validation


def key():
    return str(uuid4())


class MainProofTests(unittest.TestCase):
    def setUp(self):
        self.revision, workflow, pipeline = "b" * 40, key(), key()
        self.check = {
            "id": 101,
            "name": "Main validation - 5f599fdc",
            "app": {"id": 18001},
            "head_sha": self.revision,
            "conclusion": "success",
            "status": "completed",
            "started_at": "2026-01-01T01:00:00Z",
            "external_id": json.dumps({"workflow-id": workflow}),
            "details_url": f"https://app.circleci.com/workflow/{workflow}?tracking",
        }
        self.trigger = {
            "circleci": {"event_type": "push"},
            "git": {"branch": "main", "checkout_sha": self.revision},
        }
        owner = {
            "pipeline_id": pipeline,
            "status": "success",
            "project_slug": ios_provider.PROJECT,
        }
        self.workflows = [
            dict(owner, id=key(), name="Prepare workflow"),
            dict(owner, id=workflow, name="Main validation"),
        ]
        self.jobs = [
            dict(name=f"{role} (push)", job_number=index, id=key(), status="success")
            for index, role in enumerate(sorted(validation.JOBS), 1)
        ]
        api = ios_provider.API
        self.records = {
            f"{api}/workflow/{workflow}": self.workflows[1],
            f"{api}/pipeline/{pipeline}": dict(
                id=pipeline,
                trigger_parameters=self.trigger,
                project_slug=ios_provider.PROJECT,
            ),
            f"{api}/pipeline/{pipeline}/workflow": {"items": self.workflows},
            f"{api}/workflow/{workflow}/job": {"items": self.jobs},
        }

    def baseline(self):
        def read(url):
            if url.startswith(
                f"https://api.github.com/repos/kyleve/Stuff/commits/{self.revision}/check-runs?"
            ):
                return {"check_runs": [self.check], "total_count": 1}
            return self.records[url]

        return ios_provider.baseline(self.revision, read)

    def test_only_a_full_main_push_can_authorize_reductions(self):
        self.assertEqual(self.baseline()["jobs"].keys(), validation.JOBS)
        for obj, field, value in (
            (self.check, "app", {"id": 1}),
            (self.check, "conclusion", "failure"),
            (self.check, "details_url", None),
            (self.trigger["circleci"], "event_type", "api"),
            (self.trigger["git"], "checkout_sha", "old"),
            (self.workflows[0], "status", "running"),
            (self.workflows[0], "id", self.workflows[1]["id"]),
            (self.jobs[0], "status", "canceled"),
        ):
            with (
                self.subTest(field=field),
                patch.dict(obj, {field: value}),
                self.assertRaises(ValueError),
            ):
                self.baseline()
        self.jobs.pop()
        with self.assertRaisesRegex(ValueError, "Missing CircleCI jobs"):
            self.baseline()

    def test_partial_history_cannot_hide_a_newer_failure(self):
        rows = [{"name": "other", "id": i} for i in range(100)]
        rows[0] = dict(self.check, id=0, started_at="2026-01-01T00:00:00Z")
        first = dict(total_count=101, check_runs=rows)
        last = dict(total_count=101, check_runs=[self.check])

        def lookup(*pages):
            responses = iter(pages)
            return ios_provider.main_check(self.revision, lambda _: next(responses))

        self.assertEqual(lookup(first, last), self.workflows[1]["id"])
        for pages in (
            (first, dict(last, check_runs=[dict(self.check, conclusion="failure")])),
            (
                first,
                dict(
                    last,
                    check_runs=[dict(self.check, started_at=rows[0]["started_at"])],
                ),
            ),
            (dict(first, check_runs=[]), last),
            (first, dict(last, total_count=102, check_runs=[self.check, rows[0]])),
            (first, dict(last, check_runs=[dict(self.check, id=0)])),
        ):
            with self.assertRaises(ValueError):
                lookup(*pages)

    def test_ambiguous_attempts_never_qualify(self):
        self.workflows.append(dict(self.workflows[1], id=key()))
        with self.assertRaisesRegex(ValueError, "one setup"):
            self.baseline()

    def test_unavailable_proof_and_edited_manifests_avoid_project_evaluation(self):
        for name in ("Plans/example.md", "Apps/Project.swift"):
            with (
                patch.object(
                    ios, "files_at", side_effect=[{}, {name: "100644 blob new"}]
                ),
                patch.object(
                    ios_provider, "baseline", side_effect=IncompleteRead(b"")
                ) as lookup,
            ):
                work = ios_plan.plan({"base": "base", "merge": "merge"})
                self.assertEqual(work["mode"], "full")
                self.assertEqual(lookup.called, name.startswith("Plans/"))


class HandoffTests(unittest.TestCase):
    def setUp(self):
        self.setup, self.running = key(), key()
        self.job = {"name": "route", "id": key(), "job_number": 3, "status": "success"}
        self.request = dict(
            version=1,
            pipeline=key(),
            setupWorkflow=self.setup,
            setupJob=self.job["id"],
            event="pull_request",
            pr=3,
            base="base",
            head="head",
            merge="merge",
            config="head",
            work={"mode": "empty"},
            proof=dict(
                revision="base",
                jobs=dict.fromkeys(validation.JOBS),
                workflow=key(),
                pipeline=key(),
            ),
        )
        self.env = dict(
            VALIDATION_EVENT="pull_request",
            CI_PR_NUMBER="3",
            CI_HEAD_SHA="head",
            CI_BASE_REF="main",
            VALIDATION_CONFIG_SHA="head",
            CI_CHECKOUT_SHA="head",
            CI_PIPELINE=self.request["pipeline"],
            IOS_SETUP=self.setup,
            IOS_MERGE="merge",
            IOS_LAYOUT="none",
            IOS_EXECUTOR="m4-pro-large",
            IOS_REQUEST_DIGEST=ios_request.digest(self.request),
            CIRCLE_WORKFLOW_ID=self.running,
        )

    def test_discovery_waits_for_visibility_but_never_accepts_a_replacement(self):
        source = dict(status="success", id=self.setup)
        active = dict(status="running", id=self.running)
        attempts = [(None, active), (dict(source, status="running"), active)] + [
            (source, active)
        ] * 5
        with (
            patch.object(ios_handoff.time, "sleep"),
            patch.object(ios_provider, "workflows", side_effect=attempts),
            patch.object(
                validation,
                "jobs",
                side_effect=[
                    [],
                    [dict(self.job, status="running")],
                    [self.job],
                    [self.job],
                    [self.job],
                ],
            ),
            patch.object(
                ios_provider,
                "artifacts",
                side_effect=[
                    HTTPError(None, 404, "", {}, BytesIO()),
                    [],
                    [self.request, {"layout": "none"}],
                ],
            ),
            patch.object(
                ios_request, "git", side_effect=["merge", "base", "base head"]
            ),
        ):
            self.assertEqual(
                ios_handoff.load(ios_request.ROOT, self.env), (self.request, self.job)
            )
        with (
            patch.object(
                ios_provider, "workflows", return_value=(dict(source, id=key()), active)
            ),
            self.assertRaisesRegex(ValueError, "setup"),
        ):
            ios_handoff.load(ios_request.ROOT, self.env)

    def test_changed_scope_and_recomputed_digest_disagree_with_uploaded_original(self):
        rewritten = dict(
            self.request, work={"mode": "focused", "units": ["Tests/Fruit"]}
        )
        for edit in (
            dict(IOS_REQUEST_DIGEST=ios_request.digest(rewritten)),
            dict(CI_HEAD_SHA="other"),
            dict(IOS_LAYOUT="serial", IOS_EXECUTOR="m4-pro-medium"),
            dict(IOS_SETUP=key()),
        ):
            with (
                self.subTest(edit=edit),
                patch.object(
                    ios_request, "git", side_effect=["merge", "base", "base head"]
                ),
                self.assertRaises(ValueError),
            ):
                ios_handoff.validate(
                    ios_request.ROOT,
                    dict(self.env, **edit),
                    self.request,
                    {"layout": "none"},
                    self.job,
                )

    def test_a_handoff_needs_the_same_parents_and_merge(self):
        current = (
            "base refs/heads/main\nhead refs/pull/3/head\nmerge refs/pull/3/merge\n"
        )
        with patch.object(ios_request, "git", return_value=current):
            ios_request.recheck_refs(ios_request.ROOT, self.request)
        for value in ("base", "head", "merge"):
            with (
                patch.object(
                    ios_request,
                    "git",
                    return_value=current.replace(value + " ", "new "),
                ),
                self.assertRaisesRegex(ValueError, "moved"),
            ):
                ios_request.recheck_refs(ios_request.ROOT, self.request)
