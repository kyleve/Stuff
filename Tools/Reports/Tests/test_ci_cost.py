"""Exercise the weekly report and the CLI without provider or checkout access."""

from contextlib import redirect_stderr, redirect_stdout
from datetime import date
from io import StringIO
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools import ci_cost as command
from Tools.Reports.Sources import ci_cost as cost
from Tools.Reports.Sources.ci_cost_circleci import Check
from Tools.repository import repository_root


END = date(2026, 12, 21)
START = date(2026, 11, 16)


def fixtures():
    mondays = [START + i * cost.WEEK for i in range(5)]
    circle = [(day, "iOS CI", 1000, "success", str(day)) for day in mondays]
    actions = [(day, "CI", 1800) for day in mondays]
    return circle, actions


class CostTests(unittest.TestCase):
    def test_totals_means_volume_and_non_successful_runs(self):
        circle, actions = fixtures()
        sunday = date(2026, 12, 20)
        circle.extend(
            [
                (sunday, "iOS CI", 500, "canceled", "retry"),
                (sunday, "Archive", 1500, "failed", "archive"),
            ]
        )
        actions.extend([(sunday, "CI", 3600), (sunday, "Queued", None)])
        report = cost.render(END, circle, actions, [])
        self.assertIn("Week ending 2026-12-20", report)
        self.assertIn("preceding four weeks averaged **$0.60**", report)
        self.assertIn(
            "| 2026-12-14 | 3 | 3,000 | $1.80 | +200.0% | $0.60 | +0.0% | $1.20 |",
            report,
        )
        self.assertLess(report.index("<code>Archive"), report.index("<code>iOS CI"))
        self.assertIn(
            "iOS CI</code> | 2 | +1 | $0.90 | +$0.30 | $0.60 | $0.45 |", report
        )
        self.assertIn("| 2026-12-14 | 2 | 1.5 h | +200.0% | 45.00 min | 1 |", report)
        self.assertEqual(
            report, cost.render(END, reversed(circle), reversed(actions), [])
        )

    def test_means_count_repeat_checks_and_distinct_prs_within_each_week(self):
        monday = END - cost.WEEK
        checks = [
            Check(monday - cost.WEEK, 7, 1000, 240, 240, "Full"),
            Check(monday, 7, 2000, 360, 300, "Full", canceled=600),
            Check(monday, 8, 1000, 180, None, "Unknown", failed=1000),
            Check(date(2026, 12, 20), 7, 3000, 420, 420, "Full"),
        ]
        report = "\n".join(cost.pr_summary(START, checks))
        self.assertIn("**$1.20 per PR check** and **$1.80 per active PR**", report)
        self.assertIn(
            "| 2026-12-14 | 2 | 3 | $3.60 | $1.20 | +100.0% | $1.80 | +200.0% |", report
        )
        self.assertIn("| 2026-12-07 | 1 | 1 | $0.60 | $0.60 | — | $0.60 | — |", report)
        self.assertIn(
            "[#7](https://github.com/kyleve/Stuff/pull/7) · $3.00 across 2 checks",
            report,
        )
        self.assertLess(report.index("[#7]"), report.index("[#8]"))
        self.assertIn(
            "| 2026-12-14 | 1.50 | $1.80 | $1.20 | $1.80 | $0.36 (10.0%) | $0.60 (16.7%) |",
            report,
        )
        self.assertIn(
            "| 2026-12-14 | 66.7% | 0.0% | 0.0% | 0.0% | 33.3% | 2 | 6.00 min | 7.00 min |",
            report,
        )
        self.assertIn(
            "| Full | 2 | $3.00 | $0.60 | $1.50 | 4.00 min | 6.50 min |", report
        )
        self.assertIn("| Unknown | 1 | $0.60 | — | $0.60 | — | 3.00 min |", report)
        self.assertEqual(report, "\n".join(cost.pr_summary(START, reversed(checks))))

    def test_no_checks_and_a_free_check_have_different_means(self):
        report = "\n".join(
            cost.pr_summary(START, [Check(END - 2 * cost.WEEK, 3, 0, 0, 0, "Skipped")])
        )
        self.assertIn("No PR checks ran this week.", report)
        self.assertNotIn("Highest PR costs", report)
        self.assertIn("| 2026-12-14 | 0 | 0 | $0.00 | — | — | — | — |", report)
        self.assertIn("| 2026-12-07 | 1 | 1 | $0.00 | $0.00 | — | $0.00 | — |", report)

        self.assertIn("| 2026-12-14 | — | — | — | — | — | 0 | — | — |", report)
        self.assertIn(
            "| 2026-12-07 | 0.0% | 0.0% | 100.0% | 0.0% | 0.0% | 1 | 0.00 min | 0.00 min |",
            report,
        )
        self.assertIn("No verified affected checks", report)

    def test_nearest_rank_and_concentration_use_checks_and_distinct_prs(self):
        checks = [
            Check(END - cost.WEEK, i, 1000 * i, 60 * i, 60 * i, "Full")
            for i in range(1, 11)
        ]
        report = "\n".join(cost.pr_summary(START, checks))
        self.assertIn("Highest PR costs this week (49.1% of PR spend)", report)
        self.assertIn("| 2026-12-14 | 1.00 | $3.30 | $3.30 | $5.40 |", report)
        self.assertIn("| 10 | 5.50 min | 9.00 min |", report)

    def test_only_matched_affected_checks_have_savings_and_regressions_are_visible(
        self,
    ):
        day = END - cost.WEEK
        checks = [Check(day, 1, 5000, 180, 180, "Affected")]
        self.assertIn(
            "Savings estimate unavailable", "\n".join(cost.pr_summary(START, checks))
        )
        checks += [
            Check(day, 2, 1000, 180, 180, "Affected", control=2000),
            Check(day, 2, 2000, 240, 240, "Affected", control=3000),
            Check(day - cost.WEEK, 3, 3000, 240, 240, "Affected", control=2000),
        ]
        report = "\n".join(cost.pr_summary(START, checks))
        self.assertIn("| 2026-12-14 | 2 of 3 | $3.00 | $1.80 | $1.20 (40.0%) |", report)
        self.assertIn(
            "| 2026-12-07 | 1 of 1 | $1.20 | $1.80 | −$0.60 (-50.0%) |", report
        )

    def test_workflow_names_cannot_insert_markdown_links_or_code(self):
        circle, actions = fixtures()
        actions.append(
            (END - cost.WEEK, "[CI](https://example.org) **changed** `code`", 10)
        )
        report = cost.render(END, circle, actions, [])
        self.assertIn(
            "&#91;CI&#93;&#40;https&#58;&#47;&#47;example&#46;org&#41;", report
        )
        self.assertNotIn("**changed**", report)
        self.assertNotIn("`code`", report)

    def test_no_division_by_zero_missing_week_or_table_injection(self):
        circle, actions = fixtures()
        circle[-2] = (date(2026, 12, 7), "<old>|\nname", 0, "success", "old")
        report = cost.render(END, circle, actions, [])
        self.assertIn("&#60;old&#62;&#124; name</code> | 0 | -1", report)
        self.assertIn("| 2026-12-14 | 1 | 1,000 | $0.60 | — |", report)
        with self.assertRaisesRegex(ValueError, "Missing"):
            cost.render(END, circle[1:], actions, [])
        with self.assertRaisesRegex(ValueError, "Missing"):
            cost.render(END, circle, actions[1:], [])


class CommandTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="weekly audit ü ")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.path = self.root / "CI_COST.md"
        self.original = f"Title\n{cost.BEGIN}\nold\n{cost.END}\nEvidence\n"
        self.path.write_text(self.original)

    def invoke(self, *args):
        stdout, stderr = StringIO(), StringIO()
        with (
            patch.object(cost, "repository_root", return_value=self.root),
            patch.object(sys, "argv", ["ci_cost", *args]),
            redirect_stdout(stdout),
            redirect_stderr(stderr),
        ):
            status = cost.main()
        return status, stdout.getvalue(), stderr.getvalue()

    def test_help_without_network_or_repository(self):
        self.assertIs(command.main, cost.main)
        env = {
            "PYTHONPATH": str(repository_root(__file__)),
            "PATH": os.devnull,
        }
        result = subprocess.run(
            [sys.executable, "-m", "Tools.ci_cost", "--help"],
            env=env,
            cwd=self.root,
            capture_output=True,
            text=True,
            check=True,
        )
        self.assertIn("--write", result.stdout)
        self.assertEqual(result.stderr, "")

    def test_preview_monday_cutoff_and_idempotent_refresh(self):
        circle, actions = fixtures()
        with (
            patch.object(cost, "datetime") as clock,
            patch.object(
                cost.subprocess, "check_output", return_value="circleci/org/repo\n"
            ),
            patch.object(
                cost.ci_cost_circleci, "workflows", return_value=circle
            ) as read,
            patch.object(
                cost.ci_cost_circleci,
                "pr_checks",
                return_value=[Check(START, 7, 1000, 240, 240, "Full")],
            ) as checks,
            patch.object(cost.ci_cost_actions, "workflows", return_value=actions),
        ):
            clock.now.return_value.date.return_value = date(2026, 12, 27)
            status, output, error = self.invoke()
            self.assertEqual((status, error), (0, ""))
            read.assert_called_once_with(START, END, "circleci/org/repo")
            checks.assert_called_once_with(
                START, END, "circleci/org/repo", circle, proofs=[]
            )
            self.assertIn("| 2026-11-16 | 1 | 1 | $0.60 |", output)
            self.assertEqual(self.path.read_text(), self.original)
            self.assertEqual(self.invoke("--write"), (0, "", ""))
            self.assertEqual(
                self.path.read_text(), self.original.replace("old\n", output)
            )
            with patch.object(Path, "replace", side_effect=AssertionError):
                self.assertEqual(self.invoke("--write"), (0, "", ""))

    def test_broken_markers_provider_and_write_failures_preserve_report(self):
        with patch.object(cost, "collect") as collect:
            for text in ("", cost.END + cost.BEGIN, self.original + cost.BEGIN):
                self.path.write_text(text)
                self.assertEqual(self.invoke("--write")[0], 1)
                self.assertEqual(self.path.read_text(), text)
            collect.assert_not_called()
            self.path.write_text(self.original)
            collect.side_effect = subprocess.CalledProcessError(1, "gh")
            status, output, error = self.invoke("--write")
            self.assertEqual((status, output), (1, ""))
            self.assertIn("Cannot update CI costs", error)
            self.assertEqual(self.path.read_text(), self.original)
            collect.side_effect = None
            collect.return_value = "new report"
            with patch.object(Path, "replace", side_effect=OSError("disk full")):
                self.assertEqual(self.invoke("--write")[0], 1)
            self.assertEqual(self.path.read_text(), self.original)

    def test_preserve_an_edit_made_during_collection(self):
        with patch.object(
            cost, "collect", side_effect=lambda end: self.path.write_text("new")
        ):
            self.assertIn("changed during collection", self.invoke("--write")[2])
        self.assertEqual(self.path.read_text(), "new")


class TrendTests(unittest.TestCase):
    day = END - cost.WEEK

    def table(self, checks, actions=()):
        return "\n".join(
            cost.ci_cost_trends.rows(START, checks, actions, cost.dollars, cost.minutes)
        )

    def test_counts_each_retry_once_and_escapes_fallback_examples(self):
        from Tools.Reports.Sources.ci_cost_records import Decision
        from Tools.Reports.Sources.ci_cost_actions import Attempt

        failure = Decision(
            "setup",
            "full",
            "invalid_policy",
            ("x| [bad](url)\n#heading",),
            "https://example.com/a",
        )
        echo = Decision(
            "builder", "full", "invalid_policy", (), "https://example.com/b"
        )
        host = Decision(
            "preview", "full", "unsafe_omission", (), "https://example.com/run/1"
        )
        checks = [
            Check(
                self.day,
                1,
                200,
                240,
                240,
                "Unknown",
                failed=100,
                pipeline="first",
                decisions=(failure, echo, echo),
                complete=True,
            ),
            Check(self.day, 1, 50, 120, None, "Unknown", pipeline="second"),
        ]
        actions = [Attempt(self.day, 240, 1, 1, host.url, (host,), True)]
        table = self.table(checks, actions)
        self.assertIn(
            "| 2026-12-14 | 1 of 2 (50.0%) | 1 | 1 | 0 | 1 of 1 (100.0%) | 1 | 0 |",
            table,
        )
        self.assertIn("| 1 | $0.12 | [Example](https://example.com/a)", table)
        self.assertIn("| preview | unsafe_omission | — | 1 | 4.00 min |", table)
        self.assertNotIn("builder", table)
        self.assertNotIn("[bad]", table)
        self.assertNotIn("<code>x|", table)
        self.assertIn("x&#124;", table)
        self.assertLess(
            table.index("CircleCI fallback reasons"),
            table.index("GitHub fallback reasons"),
        )

    def test_avoidance_is_weighted_by_inventory_with_verified_empty_assignments(self):
        from Tools.Reports.Sources.ci_cost_records import Decision
        from Tools.Reports.Sources.ci_cost_selection import Native
        from Tools.Reports.Sources.ci_cost_web import Web

        def coverage(full, count):
            return Native(
                "Full" if full else "Affected",
                dict(
                    inventory=dict(units=count, snapshot_suites=count * 2),
                    units=list(range(count)) if full else [],
                    snapshot_suites=list(range(count * 2)) if full else [],
                ),
            )

        expected = [
            "npm:flyover:test:browser:webkit",
            "npm:mosaic:test:browser:chromium",
        ]
        plan = {
            "sites": ["flyover", "mosaic"],
            "expected": expected,
            "inventory": expected,
        }
        checks = [
            Check(
                self.day,
                1,
                120,
                180,
                180,
                "Full",
                native=coverage(True, 2),
                pipeline="aaa",
                complete=True,
                decisions=(Decision("setup", "full", "global_input", (), "example"),),
                web=Web(plan, 150, 20, "workflow", "job"),
                web_credits=20,
            ),
            Check(
                self.day,
                2,
                240,
                240,
                240,
                "Affected",
                native=coverage(False, 6),
                pipeline="bbb",
                web=Web(dict(plan, sites=[], expected=[]), 0, 0, "", ""),
            ),
            Check(self.day, 3, 25, 60, None, "Unknown", pipeline="ccc", web_credits=25),
        ]
        table = self.table(checks)
        self.assertIn("| 2026-12-14 | 2 of 3 | 1.0 | 75.0% | 2.0 | 75.0% |", table)
        self.assertIn(
            "| 2026-12-14 | 0 × 1, 2 × 1 | 1 | 1 | 1.0 | 50.0% | 1 | 2.50 min | 45 |",
            table,
        )
        self.assertIn("| 2026-12-14 | 0 of 3 (0.0%) | 0 | 2 | 1 |", table)
        self.assertEqual(table, self.table(list(reversed(checks))))
