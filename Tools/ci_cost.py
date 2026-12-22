"""Refresh the weekly CircleCI compute and GitHub Actions runtime tables."""

import argparse
from collections import Counter
from dataclasses import dataclass, field
from datetime import datetime, timedelta, timezone
from decimal import Decimal
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from Tools import ci_cost_actions, ci_cost_circleci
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


def render(end, circle, github):
    start = end - 5 * WEEK
    circle_weeks = [Week() for _ in range(5)]
    actions = [Week() for _ in range(5)]
    for day, name, credits, status in circle:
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
    return render(
        end,
        ci_cost_circleci.workflows(start, end, project),
        ci_cost_actions.workflows(start, end),
    )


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
