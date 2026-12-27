"""A flake needs observations of the same test with different outcomes."""

from datetime import datetime, timezone
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Apple.flaky import replace_report
from Tools.Apple.flaky_results import (
    Counts,
    console_report,
    flaky_rows,
    markdown_report,
    retry_results,
    suite_results,
    summary_results,
)

ID = "CoreTests/ValueTests/works()"


def document(*results, children=()):
    cases = [
        {
            "nodeType": "Test Case",
            "name": "works()",
            "nodeIdentifier": "ValueTests/works()",
            "result": result,
            "children": list(children),
        }
        for result in results
    ]
    return {
        "testNodes": [
            {"nodeType": "Unit test bundle", "name": "CoreTests", "children": cases}
        ]
    }


class FlakyResultsTests(unittest.TestCase):
    def test_missing_test_identity_cannot_replace_the_report(self):
        for value in (["bad"], "", " ", "/wrong/identifier"):
            malformed = document("Passed")
            malformed["testNodes"][0]["children"][0]["nodeIdentifier"] = value
            with self.subTest(value=value):
                run = suite_results(malformed)
                self.assertTrue(run.incomplete)
                self.assertFalse(run.observed)

    def test_failure_rate_weights_suite_and_isolated_rates_equally(self):
        suite = {ID: Counts(failed=1, passed=1)}
        rows = flaky_rows(suite, {ID: Counts(failed=1, passed=3)})
        self.assertIn("37.5%  suite 1/2  tight 1/4", console_report(rows, top=1))
        report = markdown_report(
            rows,
            top=1,
            suite_runs=4,
            iterations=4,
            relaunch="YES",
            device="iPhone 17",
            os_version="27.2",
            generated_at=datetime(2026, 8, 17, 12, tzinfo=timezone.utc),
            partial=True,
        )
        self.assertIn("Partial results", report)
        self.assertIn("2026-08-17T12:00:00Z", report)
        self.assertIn(f"| `{ID}` | CoreTests | 1/2 | 1/4 | 38% |", report)

    def test_one_failure_and_a_skip_are_not_a_flake(self):
        counts = retry_results(document("Failed", "Skipped"), ID, 2)
        self.assertEqual(counts, Counts(failed=1))
        self.assertEqual(
            flaky_rows(
                {ID: Counts(failed=1), "passing": Counts(passed=1)}, {ID: counts}
            ),
            [],
        )
        with self.assertRaisesRegex(ValueError, "no usable"):
            flaky_rows(suite_results(document("Skipped")).observed, {})

    def test_repetitions_override_the_parent_but_argument_variants_do_not(self):
        def repetition(number, result):
            return {
                "nodeType": "Repetition",
                "nodeIdentifier": number,
                "result": result,
            }

        first = repetition("1", "Failed")
        second = repetition("2", "Passed")
        repeated = document("Failed", children=[first, second])
        self.assertEqual(retry_results(repeated, ID, 2), Counts(failed=1, passed=1))

        unnumbered = [
            {"nodeType": "Repetition", "result": result}
            for result in ("Failed", "Passed")
        ]
        single = document(
            "Failed", children=[{"nodeType": "Arguments", "children": unnumbered}]
        )
        self.assertEqual(retry_results(single, ID, 2), Counts(failed=1, passed=1))

        # The same argument can occur twice in one invocation. The other
        # argument always passes, even on the first (failed) invocation.
        duplicate = {
            "nodeType": "Arguments",
            "result": "Failed",
            "children": [first, first, second, second],
        }
        passing = {
            "nodeType": "Arguments",
            "result": "Passed",
            "children": [second, repetition("1", "Passed")],
        }
        arguments = document("Failed", children=[duplicate, passing])
        self.assertEqual(retry_results(arguments, ID, 2), Counts(failed=1, passed=1))
        self.assertEqual(suite_results(arguments).observed, {ID: Counts(failed=1)})

        passing["children"] = [second]
        self.assertEqual(retry_results(arguments, ID, 2), Counts(failed=1))

    def test_summary_requires_consistent_counts_for_the_isolated_test(self):
        aggregate = document("Failed")
        self.assertIsNone(retry_results(aggregate, ID, 5))
        missing = document("Failed", children=[{"nodeType": "Repetition"}])
        self.assertIsNone(retry_results(missing, ID, 5))
        summary = {"failedTests": 2, "passedTests": 3, "totalTestCount": 5}
        self.assertEqual(
            summary_results(summary, ID, 5, document=aggregate),
            Counts(failed=2, passed=3),
        )
        for change in (
            {"failedTests": -1},
            {"failedTests": 0, "passedTests": 5},
            {"result": "Passed"},
            {"passedTests": True},
            {"totalTestCount": 9},
            {
                "testFailures": [
                    {"targetName": "CoreTests", "testIdentifierString": "Other/wrong()"}
                ]
            },
        ):
            with self.subTest(change=change), self.assertRaises(ValueError):
                summary_results({**summary, **change}, ID, 5, document=aggregate)
        for status in ("Failed", "Cancelled"):
            with self.subTest(status=status), self.assertRaises(ValueError):
                summary_results(
                    {"result": status, "failedTests": 0, "passedTests": 2},
                    ID,
                    2,
                    document={},
                )
        with self.assertRaisesRegex(ValueError, "unexpected"):
            retry_results(document("Passed"), "CoreTests/Other/wrong()", 5)

    def test_failed_replacement_preserves_the_last_report(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "FLAKY_TESTS.md"
            output.write_bytes(b"last report\n")
            with (
                patch.object(Path, "replace", side_effect=OSError("rename failed")),
                self.assertRaises(OSError),
            ):
                replace_report(output, "new report")
            self.assertEqual(output.read_bytes(), b"last report\n")
            self.assertEqual(list(output.parent.iterdir()), [output])
