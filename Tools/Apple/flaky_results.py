"""Interpret only observed answers from repeated Xcode test runs."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Iterable

from Tools.Testing.xcode_results import TestCase, relative_test_identifier, test_cases


@dataclass(frozen=True)
class Counts:
    failed: int = 0
    passed: int = 0

    @property
    def total(self) -> int:
        return self.failed + self.passed

    def __add__(self, other: Counts) -> Counts:
        return Counts(self.failed + other.failed, self.passed + other.passed)

    def __str__(self) -> str:
        return f"{self.failed}/{self.total}" if self.total else "n/a"


def outcomes(values: Iterable[str]) -> Counts:
    values = list(values)
    return Counts(values.count("failed"), values.count("passed"))


@dataclass(frozen=True)
class SuiteResults:
    observed: dict[str, Counts]
    incomplete: bool


def _has_identity(case: TestCase) -> bool:
    return (
        case.bundle != "?"
        and case.name != "?"
        and case.node_identifier != ""
        and all(part.strip() for part in case.only_testing_identifier.split("/"))
    )


def suite_results(document: dict) -> SuiteResults:
    """One observation per logical test per suite run, even for parameterized tests."""
    observed = {}
    incomplete = False
    for case in test_cases(document):
        if case.result in ("skipped", "expected failure"):
            continue
        if not _has_identity(case) or case.result not in ("passed", "failed"):
            incomplete = True
            continue
        identifier = case.only_testing_identifier
        # A failure and a pass for different arguments is one failed execution.
        if case.result == "failed" or identifier not in observed:
            observed[identifier] = outcomes([case.result])
    return SuiteResults(observed, incomplete)


def retry_results(document: dict, identifier: str, limit: int) -> Counts | None:
    """Prefer individual repetitions. None means we need the isolated summary."""
    cases = list(test_cases(document))
    if any(
        not _has_identity(case) or case.only_testing_identifier != identifier
        for case in cases
    ):
        raise ValueError(f"unexpected test in isolated run of {identifier}")
    if not cases:
        return None
    if len(cases) == 1 and limit > 1:
        case = cases[0]
        if (
            not case.repetitions
            and not case.parameterized
            and case.result in ("passed", "failed")
        ):
            # Some versions expose only the parent's aggregate result.
            return None
    results = [value for case in cases for value in case.repetitions or (case.result,)]
    if len(results) > limit:
        raise ValueError(f"more than {limit} repetitions for {identifier}")
    counts = outcomes(results)
    if not counts.total and any(
        value not in ("skipped", "expected failure") for value in results
    ):
        return None
    return counts


def summary_results(
    summary: dict, identifier: str, limit: int, *, document: dict
) -> Counts:
    """Accept counts only from the same isolated result bundle."""
    values = [
        summary.get("failedTests"),
        summary.get("passedTests"),
        summary.get("skippedTests", 0),
        summary.get("expectedFailures", 0),
    ]
    if any(type(n) is not int or n < 0 for n in values):
        raise ValueError("invalid retry counts")
    total = summary.get("totalTestCount", sum(values))
    if type(total) is not int or total != sum(values) or not 0 < total <= limit:
        raise ValueError("inconsistent retry total")
    # An aggregate cannot erase a known failure or turn a clean run into a
    # mixed one. An unreadable tests tree has no parent to compare.
    parents = {case.result for case in test_cases(document)}
    expected = "Failed" if values[0] else "Passed"
    if (
        ("failed" in parents and not values[0])
        or (parents == {"passed"} and values[0])
        or summary.get("result", expected) != expected
    ):
        raise ValueError("retry counts contradict the result")
    failures = summary.get("testFailures", [])
    if not isinstance(failures, list) or (failures and not values[0]):
        raise ValueError("inconsistent retry failures")
    for failure in failures:
        if not isinstance(failure, dict):
            raise ValueError("invalid retry failure")
        target = failure.get("targetName")
        test = failure.get("testIdentifierString")
        if (
            not isinstance(target, str)
            or not isinstance(test, str)
            or f"{target}/{relative_test_identifier(target, test)}" != identifier
        ):
            raise ValueError(f"retry summary does not match {identifier}")
    return Counts(values[0], values[1])


@dataclass(frozen=True)
class Flake:
    identifier: str
    suite: Counts
    retries: Counts

    @property
    def rate(self) -> float:
        rates = [
            group.failed / group.total
            for group in (self.suite, self.retries)
            if group.total
        ]
        return sum(rates) / len(rates)


def flaky_rows(suite: dict[str, Counts], retries: dict[str, Counts]) -> list[Flake]:
    if not any(counts.total for counts in suite.values()):
        raise ValueError("no usable test observations")
    rows = []
    for name, counts in suite.items():
        retry = retries.get(name, Counts())
        combined = counts + retry
        if combined.passed and combined.failed:
            rows.append(Flake(name, counts, retry))
    return sorted(rows, key=lambda row: (-row.rate, -row.suite.failed, row.identifier))


def console_report(rows: list[Flake], top: int) -> str:
    if not rows:
        return "No flaky tests detected."
    qualifier = f" (showing top {top})" if len(rows) > top else ""
    lines = [f"{len(rows)} flaky test(s) detected{qualifier}", ""]
    for row in rows[:top]:
        lines.append(
            f"  {row.rate:6.1%}  suite {row.suite}  tight {row.retries}  {row.identifier}"
        )
    return "\n".join(lines)


def markdown_report(
    rows: list[Flake],
    *,
    top: int,
    suite_runs: int,
    iterations: int,
    relaunch: str,
    device: str,
    os_version: str,
    generated_at: datetime,
    partial: bool,
) -> str:
    now = generated_at.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    lines = [
        "# Flaky tests",
        "",
        "<!-- Generated by ./flaky — do not hand-edit. Re-run ./flaky to refresh. -->",
        "",
        f"_Run at {now} · {suite_runs} suite runs requested · up to {iterations} retries · "
        f"relaunch {relaunch} · {device} / iOS {os_version}._",
        "",
    ]
    if partial:
        lines.extend(
            [
                "**Partial results.** Some tests or repetitions could not be observed.",
                "",
            ]
        )
    lines.extend(
        [
            "Each listed test both passed and failed. Counts include only observed passes and failures.",
            "The flake rate averages the suite and isolated failure rates when both are available.",
            "",
            "## Detected flaky tests",
            "",
        ]
    )
    if rows:
        lines.extend(
            [
                "| Test | Bundle | Suite fails | Tight-loop fails | Flake rate |",
                "|------|--------|-------------|------------------|------------|",
            ]
        )
        for row in rows[:top]:
            bundle = row.identifier.partition("/")[0]
            lines.append(
                f"| `{row.identifier}` | {bundle} | {row.suite} | {row.retries} | {row.rate:.0%} |"
            )
        if len(rows) > top:
            lines.extend(
                ["", f"Increase `--top` to show the remaining {len(rows) - top} tests."]
            )
    else:
        lines.append("None detected among the observed results.")
    return "\n".join([*lines, ""])
