"""Best-effort build and test hot-spot reports for the public ``./profile``."""

from collections import defaultdict
import re
from typing import Mapping, Sequence

from Tools.Testing.xcode_results import test_cases


def build_report(log: str, typecheck_threshold: int) -> str:
    phase_pattern = re.compile(r"^(.+?) \((\d+) tasks?\) \| ([\d.]+) seconds$", re.M)
    phases = [
        (match.group(1).strip(), int(match.group(2)), float(match.group(3)))
        for match in phase_pattern.finditer(log)
    ]
    lines: list[str] = []
    if phases:
        total = sum(phase[2] for phase in phases)
        lines.extend(
            [
                "Build phases (summed task-time across cores; wall is lower thanks to",
                "parallelism — use the shares, not the absolute seconds):",
            ]
        )
        for name, count, seconds in sorted(phases, key=lambda phase: -phase[2]):
            share = 100 * seconds / total if total else 0
            lines.append(f"  {seconds:8.2f}s  {share:4.0f}%  {name} ({count})")
    else:
        lines.append(
            "  (no build-timing summary found — was this a no-op incremental build?)"
        )

    typechecks = re.findall(
        r"((?:^Apple/|/)[^:\n]+:\d+:\d+): warning: (.*?took (\d+)ms to type-check.*)$",
        log,
        re.M,
    )
    lines.append("")
    if typechecks:
        lines.append(f"Slow type-check sites (limit {typecheck_threshold}ms):")
        for location, _message, milliseconds in sorted(
            typechecks, key=lambda item: -int(item[2])
        ):
            # A checkout can itself live in /Users/Shared. Resolve current
            # module roots first, then shorten paths from older compiler logs.
            apple = re.search(r"(?:^|/)(Apple/(?:Apps|Shared)/.*)", location)
            short = (
                apple[1]
                if apple
                else re.sub(r"^.*?/((?:Where|Shared)/)", r"\1", location)
            )
            lines.append(f"  {int(milliseconds):6d}ms  {short}")
    else:
        lines.extend(
            [
                f"Slow type-check sites (limit {typecheck_threshold}ms): none — no expression or",
                "function body exceeded the threshold.",
            ]
        )
    return "\n".join(lines)


def test_report(
    documents: Sequence[Mapping[str, object]],
    *,
    top: int,
    threshold: float,
) -> str:
    cases = []
    for document in documents:
        cases.extend(case for case in test_cases(document) if case.result != "skipped")

    total = sum(case.duration_seconds for case in cases)
    lines = [f"{len(cases)} tests, summed execution time {total:.2f}s", ""]
    lines.append(f"Slowest {top} tests:")
    for case in sorted(cases, key=lambda item: -item.duration_seconds)[:top]:
        flag = "  <== over threshold" if case.duration_seconds >= threshold else ""
        lines.append(
            f"  {case.duration_seconds:7.3f}s  {case.bundle} / {case.name}{flag}"
        )

    by_bundle: dict[str, list[float]] = defaultdict(lambda: [0.0, 0])
    for case in cases:
        by_bundle[case.bundle][0] += case.duration_seconds
        by_bundle[case.bundle][1] += 1
    lines.extend(["", "Per-bundle summed execution time:"])
    for bundle, (duration, count) in sorted(
        by_bundle.items(), key=lambda item: -item[1][0]
    ):
        lines.append(f"  {duration:7.3f}s  {bundle} ({int(count)} tests)")

    over = [case for case in cases if case.duration_seconds >= threshold]
    lines.append("")
    if over:
        lines.append(
            f"{len(over)} test(s) at/over the {threshold}s threshold (flagged above)."
        )
    else:
        lines.append(f"No tests at/over the {threshold}s threshold.")
    return "\n".join(lines)
