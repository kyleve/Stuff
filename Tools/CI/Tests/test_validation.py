"""The workflow must fail if any successful-looking evidence belongs to another run."""

import json
from pathlib import Path
import tempfile
import unittest
from uuid import uuid4

from Tools.CI import validation


class ValidationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.directory = Path(temp.name)
        ids = {name: str(uuid4()) for name in validation.JOBS}
        self.items = {
            name: {"name": f"{name} (pull_request)", "id": job, "status": "success"}
            for name, job in ids.items()
        }
        self.items[validation.VERIFIER]["status"] = "running"
        self.workflow = str(uuid4())
        self.verifier = ids[validation.VERIFIER]
        self.native = {"units": ids["test-ios"], "snapshots": ids["snapshot"]}
        for name, checks in validation.CHECKS.items():
            for check in checks:
                (self.directory / check).write_text(
                    f"{self.workflow} {ids[name]} merge config\n"
                )
        self.passed = self.directory / f"{ids['test-tools']}.json"
        self.passed.write_text(json.dumps(sorted(validation.GUARDS)))

    def verify(self, items):
        validation.verify(
            self.directory,
            items,
            self.native,
            workflow=self.workflow,
            verifier=self.verifier,
            commit="merge",
            config="config",
            event="pull_request",
        )

    def test_current_verifier_and_successful_predecessors_across_pages(self):
        url = f"https://circleci.com/api/v2/workflow/{self.workflow}/job"
        items = list(self.items.values())
        pages = {
            url: {"items": items[:5], "next_page_token": "/+"},
            f"{url}?page-token=%2F%2B": {"items": items[5:]},
        }
        self.verify(validation.jobs(self.workflow, pages.pop))
        self.assertFalse(pages)
        with self.assertRaisesRegex(ValueError, "repeated"):
            list(
                validation.jobs(
                    self.workflow, lambda _: {"items": [], "next_page_token": "loop"}
                )
            )

    def test_only_native_jobs_can_disappear(self):
        for layout, omitted in [
            ("none", {"build-ios-tests", "test-ios", "snapshot"}),
            ("serial", {"test-ios", "snapshot"}),
            ("sharded", set()),
        ]:
            with self.subTest(layout):
                items = [
                    item for name, item in self.items.items() if name not in omitted
                ]
                validation.job_ids(items, self.verifier, "pull_request", layout)
                with self.assertRaisesRegex(ValueError, "Missing CircleCI jobs"):
                    validation.job_ids(
                        [i for i in items if i != self.items["models"]],
                        self.verifier,
                        "pull_request",
                        layout,
                    )

    def test_filtered_job_cancellation_and_mixed_attempts_cannot_pass(self):
        items = list(self.items.values())
        for name, changes in (
            ("test-tools", {"status": "canceled"}),
            ("snapshot", {"id": str(uuid4())}),
            ("models", {"id": str(uuid4())}),
            (validation.VERIFIER, {"id": str(uuid4())}),
            ("architecture", {"name": "architecture (api)"}),
        ):
            with self.subTest(name), self.assertRaises(ValueError):
                self.verify(
                    [
                        dict(item, **changes) if role == name else item
                        for role, item in self.items.items()
                    ]
                )
        for incomplete in (items[1:], items + [items[0]]):
            with self.assertRaises(ValueError):
                self.verify(incomplete)

    def test_green_jobs_still_need_a_passing_guard_and_both_controllers(self):
        incomplete = sorted(validation.GUARDS)[1:] + ["other.passing.case"]
        self.passed.write_text(json.dumps(incomplete))
        with self.assertRaisesRegex(ValueError, "configuration check"):
            self.verify(self.items.values())
        self.passed.write_text(json.dumps(sorted(validation.GUARDS)))
        (self.directory / "deployed-controller").unlink()
        with self.assertRaisesRegex(ValueError, "deployed-controller"):
            self.verify(self.items.values())
