"""Readable weekly rates from verified results. Previews cannot earn avoidance."""

from collections import Counter, defaultdict
from datetime import timedelta
from statistics import median

from Tools.Reports.Sources.ci_cost_records import VIOLATIONS


WEEK = timedelta(days=7)


def _rate(numerator, denominator):
    return f"{numerator / denominator:.1%}" if denominator else "—"


def _measure(samples):
    if not samples:
        return "— | —"
    executed = sum(actual for actual, _ in samples)
    total = sum(count for _, count in samples)
    return f"{executed / len(samples):.1f} | {_rate(total - executed, total)}"


def _escape(value):
    return "".join(
        char if char.isalnum() or char in " /._-" else f"&#{ord(char)};"
        for char in value
    )


def _reasons(check):
    for item in check.decisions:
        if not item.fallback:
            continue
        # A Mac preview can find an unsafe file mode on an already required
        # full run. Keep proven violations, but do not infer a second widening.
        if (
            item.stage == "preview"
            and item.reason not in VIOLATIONS
            and any(
                d.stage == "classification"
                and d.reason in {"global_input", "declared_consumer"}
                for d in check.decisions
            )
        ):
            continue
        if item.stage == "builder" and any(
            d.stage == "setup" and d.reason == item.reason for d in check.decisions
        ):
            continue
        yield item


def _signals(entries):
    failures = sum(any(_reasons(entry)) for entry in entries)
    blocked = sum(
        any(d.reason in VIOLATIONS for d in entry.decisions) for entry in entries
    )
    unknown = sum(not entry.complete and not any(_reasons(entry)) for entry in entries)
    if unknown == len(entries):
        return f"— | — | {unknown}"
    return f"{failures} of {len(entries)} ({_rate(failures, len(entries))}) | {blocked} | {unknown}"


def _drivers(checks, cost, *, github=False):
    groups = defaultdict(dict)
    for entry in checks:
        for item in _reasons(entry):
            # A retry can repeat a diagnosis. Charge the pipeline once to each
            # cause, even if several jobs or example paths report that cause.
            identity = (entry.run, entry.attempt) if github else entry.pipeline
            for path in item.examples or ("",):
                key = (item.stage, item.reason, path)
                groups[key][identity] = entry, item.url
    if not groups:
        return []
    ranked = []
    for key, matches in groups.items():
        total = sum(
            entry.seconds if github else entry.credits for entry, _ in matches.values()
        )
        link = min(url for _, url in matches.values())
        ranked.append((-len(matches), -total, key, link))
    rows = [
        "#### GitHub fallback reasons over five weeks"
        if github
        else "#### CircleCI fallback reasons over five weeks",
        "",
        "| Stage | Cause | Example path | Attempts | Elapsed | Evidence |"
        if github
        else "| Stage | Cause | Example path | Checks | Associated cost | Evidence |",
        "| --- | --- | --- | ---: | ---: | --- |",
    ]
    for count, total, (stage, reason, path), url in sorted(ranked)[:5]:
        label = f"<code>{_escape(path)}</code>" if path else "—"
        rows.append(
            f"| {stage} | {reason} | {label} | {-count} | {cost(-total)} | [Example]({url}) |"
        )
    return [*rows, ""]


def _sample(entries):
    if not entries:
        return "—"
    check = min(entries, key=lambda c: c.pipeline)
    return f"[#{check.number}](https://app.circleci.com/pipeline/{check.pipeline})"


def rows(start, checks, attempts, dollars, minutes):
    signals = [
        "### Selection diagnostics",
        "",
        "| Week starting | CircleCI fallbacks | Blocked | Unknown | Required full | GitHub fallbacks | Blocked | Unknown |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    native = [
        "### Verified native execution",
        "",
        "| Week starting | Verified checks | Mean unit bundles | Avoided | Mean snapshot suites | Avoided | Example |",
        "| --- | ---: | ---: | ---: | ---: | ---: | --- |",
    ]
    web = [
        "### Verified web execution",
        "",
        "| Week starting | Sites selected × checks | Full | Excluded | Mean suites | Avoided | Both browsers | Median time | Web credits | Example |",
        "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
    ]
    for index in reversed(range(5)):
        day = start + index * WEEK
        group = [c for c in checks if day <= c.day < day + WEEK]
        actions = [a for a in attempts if day <= a.day < day + WEEK]
        required = sum(
            c.selection == "Full"
            and c.complete
            and not any(_reasons(c))
            and any(
                d.reason
                in {"global_input", "declared_consumer", "declaration", "global"}
                for d in c.decisions
            )
            for c in group
        )
        signals.append(
            f"| {day} | {_signals(group)} | {required} | {_signals(actions)} |"
        )
        qualified = [c for c in group if c.native]
        records = [c.native.coverage for c in qualified]
        measures = [
            _measure(
                [(len(record[key]), record["inventory"][key]) for record in records]
            )
            for key in ("units", "snapshot_suites")
        ]
        native.append(
            f"| {day} | {len(records)} of {len(group)} | {measures[0]} | {measures[1]} | {_sample(qualified)} |"
        )
        verified = [c for c in group if c.web]
        plans = [c.web.assignment for c in verified]
        represented = Counter(len(p["sites"]) for p in plans)
        selected = (
            ", ".join(
                f"{count} × {represented[count]}" for count in sorted(represented)
            )
            or "—"
        )
        full = sum(c.web.full for c in verified)
        both = [c.web.seconds for c in verified if len(c.web.browsers) >= 2]
        measured = _measure([(len(p["expected"]), len(p["inventory"])) for p in plans])
        duration = minutes(median(both)) if both else "—"
        credits = sum(c.web_credits for c in group)
        web.append(
            f"| {day} | {selected} | {full} | {len(group) - len(plans)} | {measured} | {len(both)} | {duration} | {credits:,} | {_sample(verified)} |"
        )
    return [
        *signals,
        "",
        *_drivers(checks, dollars),
        *_drivers(attempts, minutes, github=True),
        *native,
        "",
        *web,
    ]
