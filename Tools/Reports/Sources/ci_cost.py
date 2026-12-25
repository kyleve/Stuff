"""Refresh the weekly CircleCI compute and GitHub Actions runtime tables."""

import argparse
from collections import Counter
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from math import ceil
from pathlib import Path
import re
from statistics import median
import subprocess
import sys
import tempfile

from Tools.Reports.Sources import ci_cost_actions, ci_cost_circleci, ci_cost_trends
from Tools.repository import repository_root


BEGIN = "<!-- weekly-ci:start -->"
END = "<!-- weekly-ci:end -->"
RATE = Decimal("0.0006")
WEEK = timedelta(days=7)


@dataclass
class Week:
    runs: Counter = field(default_factory=Counter)
    amount: Counter = field(default_factory=Counter)
    unsuccessful: int = 0
    unfinished: int = 0

    def add(self, name, value):
        if value is None:
            self.unfinished += 1
        else:
            self.runs[name] += 1
            self.amount[name] += value

    @property
    def total(self):
        return sum(self.amount.values())

    @property
    def count(self):
        return sum(self.runs.values())


def dollars(credits):
    value = Decimal(str(credits)) * RATE
    return f"${value:.4f}" if 0 < value < Decimal("0.01") else f"${value:,.2f}"


def hours(seconds):
    return f"{seconds / 3600:,.1f} h"


def minutes(seconds):
    return f"{seconds / 60:,.2f} min"


def change(value, prior):
    if not prior:
        return "—"
    return f"{(value / prior - 1):+.1%}"


def drivers(current, previous, unit, average, count_label):
    def delta(name):
        return current.amount[name] - previous.amount[name]

    names = current.runs.keys() | previous.runs.keys()
    rows = [
        f"| Workflow | {count_label} | Count change | Total | Change in total | Mean before | Mean now |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for name in sorted(names, key=lambda n: (-abs(delta(n)), n)):
        # Workflow names come from the providers and may contain Markdown.
        label = "".join(
            c if c.isalnum() or c == " " else f"&#{ord(c)};"
            for c in " ".join(name.split())
        )
        before, now = previous.runs[name], current.runs[name]
        old_mean = average(previous.amount[name] / before) if before else "—"
        new_mean = average(current.amount[name] / now) if now else "—"
        sign = "+" if delta(name) >= 0 else "−"
        rows.append(
            f"| <code>{label}</code> | {now:,} | {now - before:+,} | {unit(current.amount[name])} "
            f"| {sign}{unit(abs(delta(name)))} | {old_mean} | {new_mean} |"
        )
    return rows


SELECTIONS = ("Full", "Affected", "Skipped", "Mr Review", "Unknown")


def _distribution(values, unit):
    if not values:
        return "— | —"
    # Nearest rank keeps P90 at an observed result, even for small samples.
    ordered = sorted(values)
    return f"{unit(median(ordered))} | {unit(ordered[ceil(0.9 * len(ordered)) - 1])}"


def _share(amount, total):
    return f"{amount / total:.1%}" if total else "—"


def _means_by_selection(checks, name):
    selected = [c for c in checks if c.selection == name]
    total = sum(c.credits for c in selected)
    count = len(selected)
    if not count:
        return count, total, "—", "—"
    return (
        count,
        total,
        dollars(total / count),
        minutes(sum(c.elapsed for c in selected) / count),
    )


def _pr_details(start, weeks, groups):
    economics = [
        "### PR economics",
        "",
        "| Week starting | Checks per PR | Median per PR | Median per check | P90 per check | Canceled | Failed |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    selection = [
        "### Test selection and time to success",
        "",
        "| Week starting | Full | Affected | Skipped | Mr Review | Unknown | Passed | Median | P90 |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    savings = []
    for i in reversed(range(len(weeks))):
        monday, week, checks = start + i * WEEK, weeks[i], groups[i]
        rates = (
            f"{week.count / len(week.runs):.2f} | {dollars(median(week.amount.values()))}"
            if checks
            else "— | —"
        )
        canceled = sum(c.canceled for c in checks)
        failed = sum(c.failed for c in checks)
        economics.append(
            f"| {monday} | {rates} | {_distribution([c.credits for c in checks], dollars)} "
            f"| {dollars(canceled)} ({_share(canceled, week.total)}) "
            f"| {dollars(failed)} ({_share(failed, week.total)}) |"
        )
        counts = Counter(c.selection for c in checks)
        shares = " | ".join(_share(counts[key], week.count) for key in SELECTIONS)
        passed = [c.success for c in checks if c.success is not None]
        selection.append(
            f"| {monday} | {shares} | {len(passed):,} | {_distribution(passed, minutes)} |"
        )
        matched = [c for c in checks if c.control is not None]
        if matched:
            baseline = sum(c.control for c in matched)
            actual = sum(c.credits for c in matched)
            delta = baseline - actual
            saved = ("−" if delta < 0 else "") + dollars(abs(delta))
            savings.append(
                f"| {monday} | {len(matched)} of {counts['Affected']} | {dollars(baseline)} "
                f"| {dollars(actual)} | {saved} ({_share(delta, baseline)}) |"
            )

    selection += [
        "",
        "#### Cost and elapsed time by selection",
        "",
        "| Selection | Checks this week | Total this week | Mean cost before | Mean cost now | Mean time before | Mean time now |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for name in SELECTIONS:
        _, _, old_cost, old_time = _means_by_selection(groups[-2], name)
        count, total, cost, elapsed = _means_by_selection(groups[-1], name)
        selection.append(
            f"| {name} | {count:,} | {dollars(total)} | {old_cost} | {cost} | {old_time} | {elapsed} |"
        )

    affected = [
        entry for group in groups for entry in group if entry.selection == "Affected"
    ]
    if affected:
        unmatched = sum(entry.control is None for entry in affected)
        selection += [
            "",
            f"No comparable manual control for {unmatched:,} of {len(affected):,} affected checks.",
        ]
    if savings:
        selection += [
            "",
            "#### Estimated savings for matched checks only",
            "",
            "| Week starting | Matched affected checks | Full baseline | Affected cost | Estimated savings |",
            "| --- | ---: | ---: | ---: | ---: | ---: |",
            *savings,
        ]
    else:
        selection += [
            "",
            "Savings estimate unavailable. No affected check had a comparable successful full run on the same commit in these five weeks."
            if affected
            else "No verified affected checks in these five weeks. Savings cannot be estimated yet.",
        ]
    return [*economics, "", *selection]


def _pr_means(week):
    if not week or not week.count:
        return None, None
    return week.total / week.count, week.total / len(week.runs)


def pr_summary(start, checks):
    weeks = [Week() for _ in range(5)]
    groups = [[] for _ in weeks]
    for check in checks:
        index = (check.day - start) // WEEK
        groups[index].append(check)
        weeks[index].add(check.number, check.credits)

    latest = weeks[-1]
    if latest.count:
        per_check, per_pr = _pr_means(latest)
        headline = (
            f"CircleCI validation averaged **{dollars(per_check)} per PR check** and "
            f"**{dollars(per_pr)} per active PR** "
            f"across {latest.count:,} checks on {len(latest.runs):,} PRs."
        )
    else:
        headline = "No PR checks ran this week."
    rows = [
        headline,
        "",
        "### CircleCI PR validation",
        "",
        "| Week starting | PRs | Checks | Estimate | Mean per check | Change | Mean per PR | Change |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for i in reversed(range(5)):
        week = weeks[i]
        prior = weeks[i - 1] if i else None
        row = f"| {start + i * WEEK} | {len(week.runs):,} | {week.count:,} | {dollars(week.total)} |"
        for mean, before in zip(_pr_means(week), _pr_means(prior)):
            row += (
                " — | — |"
                if mean is None
                else f" {dollars(mean)} | {change(mean, before)} |"
            )
        rows.append(row)
    if latest.count:
        top = sorted(latest.amount, key=lambda n: (-latest.amount[n], n))[:3]
        share = _share(sum(latest.amount[n] for n in top), latest.total)
        rows += [
            "",
            f"Highest PR costs this week ({share} of PR spend)"
            if latest.total
            else "Highest PR costs this week",
            "",
            *(
                f"- [#{n}](https://github.com/kyleve/Stuff/pull/{n}) · "
                f"{dollars(latest.amount[n])} across {latest.runs[n]} "
                f"{'checks' if latest.runs[n] != 1 else 'check'}"
                for n in top
            ),
        ]
    return [*rows, "", *_pr_details(start, weeks, groups)]


def render(end, circle, github, checks, observations=()):
    start = end - 5 * WEEK
    checks = list(checks)
    circle_weeks = [Week() for _ in range(5)]
    actions = [Week() for _ in range(5)]
    for day, name, credits, status, _ in circle:
        week = circle_weeks[(day - start) // WEEK]
        week.add(name, credits)
        if status != "success":
            week.unsuccessful += credits
    for day, name, seconds in github:
        actions[(day - start) // WEEK].add(name, seconds)
    if not all(w.count for w in circle_weeks + actions):
        raise ValueError("Missing a complete week of provider history")

    latest, previous = circle_weeks[-1], circle_weeks[-2]
    active = actions[-1]
    lines = [
        f"## Week ending {end - timedelta(days=1)}",
        "",
        *pr_summary(start, checks),
        "",
        *ci_cost_trends.rows(start, checks, observations, dollars, minutes),
        "",
        "### All workflows",
        "",
        f"CircleCI used **{dollars(latest.total)}** in estimated compute "
        f"({change(latest.total, previous.total)} from the previous week). "
        f"The preceding four weeks averaged **{dollars(sum(w.total for w in circle_weeks[:-1]) / 4)}** per week. "
        f"GitHub Actions recorded **{hours(active.total)}** across completed attempts "
        f"({change(active.total, actions[-2].total)}).",
        "",
        "### CircleCI compute",
        "",
        "| Week starting | Runs | Credits | Estimate | Weekly change | Mean per run | Mean change | Unsuccessful |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for i in reversed(range(5)):
        week = circle_weeks[i]
        mean = week.total / week.count
        prior = circle_weeks[i - 1] if i else None
        lines.append(
            f"| {start + i * WEEK} | {week.count:,} | {week.total:,} | {dollars(week.total)} "
            f"| {change(week.total, prior.total) if prior else '—'} | {dollars(mean)} "
            f"| {change(mean, prior.total / prior.count) if prior else '—'} "
            f"| {dollars(week.unsuccessful)} |"
        )
    lines += [
        "",
        "#### What changed in CircleCI",
        "",
        *drivers(latest, previous, dollars, dollars, "Runs"),
        "",
        "### GitHub Actions elapsed time",
        "",
        "| Week starting | Completed attempts | Total | Weekly change | Mean per attempt | Unfinished |",
        "| --- | ---: | ---: | ---: | ---: | ---: |",
    ]
    for i in reversed(range(5)):
        week = actions[i]
        lines.append(
            f"| {start + i * WEEK} | {week.count:,} | {hours(week.total)} "
            f"| {change(week.total, actions[i - 1].total) if i else '—'} "
            f"| {minutes(week.total / week.count)} | {week.unfinished:,} |"
        )
    lines += [
        "",
        "#### What changed in GitHub Actions",
        "",
        *drivers(active, actions[-2], hours, minutes, "Attempts"),
    ]
    return "\n".join(lines)


def collect(end):
    start = end - 5 * WEEK
    project = subprocess.check_output(
        ["gh", "variable", "get", "INSTALLER_CIRCLECI_PROJECT"], text=True, timeout=30
    ).strip()
    if not re.fullmatch(r"circleci/[\w-]+/[\w-]+", project):
        raise ValueError("Invalid INSTALLER_CIRCLECI_PROJECT")
    workflows = list(ci_cost_circleci.workflows(start, end, project))
    observations = []
    github = list(ci_cost_actions.workflows(start, end, observations))
    proofs = [a.web for a in observations if a.web]
    checks = list(
        ci_cost_circleci.pr_checks(start, end, project, workflows, proofs=proofs)
    )
    return render(end, workflows, github, checks, observations)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="replace only the weekly section in CI_COST.md",
    )
    args = parser.parse_args()
    try:
        path = repository_root(__file__) / "CI_COST.md"
        original = path.read_text()
        if (
            original.count(BEGIN) != 1
            or original.count(END) != 1
            or original.index(END) < original.index(BEGIN)
        ):
            raise ValueError("Expected one pair of weekly CI report markers")
        today = datetime.now(timezone.utc).date()
        report = collect(today - timedelta(days=today.weekday()))
        if not args.write:
            print(report)
            return 0
        prefix = original.split(BEGIN)[0]
        suffix = original.split(END)[1]
        updated = f"{prefix}{BEGIN}\n{report}\n{END}{suffix}"
        if original != path.read_text():
            raise ValueError("CI_COST.md changed during collection")
        if updated != original:
            with tempfile.TemporaryDirectory(dir=path.parent) as tmp:
                staged = Path(tmp) / path.name
                staged.write_text(updated)
                staged.replace(path)
        return 0
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        subprocess.SubprocessError,
    ) as error:
        print(f"Cannot update CI costs. {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
