"""Shared models and traversal for ``xcresulttool ... tests`` JSON.

The Apple commands invoke ``xcresulttool``.
This module owns the schema-tolerant tree walk used by their reports.
"""

from collections import Counter
from dataclasses import dataclass
import json
import math
from pathlib import Path
import re
from typing import Iterable, Iterator, Mapping, Optional, Sequence, Tuple


DURATION_COMPONENT = re.compile(r"(?P<value>\d+(?:\.\d+)?)\s*(?P<unit>ms|h|m|s)")
SECONDS_PER_UNIT = {"ms": 0.001, "s": 1.0, "m": 60.0, "h": 3600.0}


def test_duration(node: Mapping[str, object]) -> float:
    """Local summaries tolerate a missing clock. Scheduling needs the distinction."""
    return measured_duration(node, missing=0.0) or 0.0


def measured_duration(
    node: Mapping[str, object], *, missing: Optional[float] = None
) -> Optional[float]:
    """Sum executed arguments/repetitions; Xcode's parent duration is a mean.

    Keep one logical test identity for reports and reruns. Prefer precise
    numeric seconds over the rounded display string on each execution leaf.
    """
    if str(node.get("result", "")).lower() == "skipped":
        return 0.0
    executions = [
        child
        for child in _children(node)
        if child.get("nodeType") in ("Arguments", "Repetition")
    ]
    if executions:
        total = 0.0
        for child in executions:
            duration = measured_duration(child, missing=missing)
            if duration is None:
                return None
            total += duration
        return total if math.isfinite(total) else None
    for key in ("durationInSeconds", "duration"):
        value = node.get(key)
        if value is None or isinstance(value, bool):
            continue
        try:
            seconds = float(value)
        except (TypeError, ValueError, OverflowError):
            if key != "duration":
                continue
            text = str(value).strip()
            components = list(DURATION_COMPONENT.finditer(text))
            if not components or DURATION_COMPONENT.sub("", text).strip():
                continue
            seconds = sum(
                float(part.group("value")) * SECONDS_PER_UNIT[part.group("unit")]
                for part in components
            )
        if math.isfinite(seconds) and seconds >= 0:
            return seconds
    return missing


def _children(node: Mapping[str, object]) -> Iterator[Mapping[str, object]]:
    children = node.get("children", [])
    if isinstance(children, Sequence) and not isinstance(children, (str, bytes)):
        yield from (child for child in children if isinstance(child, Mapping))


def relative_test_identifier(bundle: str, identifier: str) -> str:
    # Suite/test() can start with the bundle name when a suite shares it.
    if identifier.count("/") >= 2:
        return identifier.removeprefix(bundle + "/")
    return identifier


@dataclass(frozen=True)
class TestCase:
    """One test-case node with the bundle and suite ancestry needed by reports."""

    bundle: str
    suites: Tuple[str, ...]
    name: str
    node_identifier: Optional[str]
    result: str
    duration_seconds: float
    repetitions: Tuple[str, ...]
    parameterized: bool

    @property
    def suite_name(self) -> str:
        return self.suites[-1] if self.suites else "?"

    @property
    def display_identifier(self) -> str:
        return "/".join((self.bundle, self.suite_name, self.name))

    @property
    def suite_identifier(self) -> str:
        return "/".join((self.bundle, self.suite_name))

    @property
    def only_testing_identifier(self) -> str:
        relative = (
            relative_test_identifier(self.bundle, self.node_identifier)
            if self.node_identifier
            else "/".join((*self.suites, self.name))
        )
        if self.bundle in ("", "?"):
            return relative
        return f"{self.bundle}/{relative}"


def test_cases(document: Mapping[str, object]) -> Iterator[TestCase]:
    """Yield every test case in document order, tolerating unknown node kinds."""

    if not isinstance(document, Mapping):
        return
    nodes = document.get("testNodes", [])
    if not isinstance(nodes, Sequence) or isinstance(nodes, (str, bytes)):
        return
    for node in nodes:
        if isinstance(node, Mapping):
            yield from _walk(node, bundle="?", suites=())


def load_test_cases(paths: Iterable[Path]) -> Iterator[TestCase]:
    for path in paths:
        with path.open() as stream:
            document = json.load(stream)
        yield from test_cases(document)


def _repetition_results(
    node: Mapping[str, object], arguments: Sequence[Mapping[str, object]]
) -> Tuple[str, ...]:
    groups = [
        [child for child in _children(parent) if child.get("nodeType") == "Repetition"]
        for parent in arguments or (node,)
    ]
    # A single unnumbered list needs no matching across inputs.
    if not arguments or (
        len(groups) == 1 and all("nodeIdentifier" not in child for child in groups[0])
    ):
        return tuple(str(child.get("result") or "").lower() for child in groups[0])

    # Xcode nests repetitions under each input. Duplicate inputs can even
    # share the same number. A logical retry only passes if every input did.
    attempts: dict[str, list[str]] = {}
    for group in groups:
        previous = set(attempts)
        counts = Counter()
        for child in group:
            number = child.get("nodeIdentifier")
            if not isinstance(number, str) or not number.strip():
                return ()
            counts[number] += 1
            attempts.setdefault(number, []).append(
                str(child.get("result") or "").lower()
            )
        # If the inputs can't be aligned, keep only the test's overall result.
        if (previous and counts.keys() != previous) or len(set(counts.values())) != 1:
            return ()
    return tuple(
        "failed"
        if "failed" in results
        else "passed"
        if set(results) == {"passed"}
        else "incomplete"
        for results in attempts.values()
    )


def _walk(
    node: Mapping[str, object],
    bundle: str,
    suites: Tuple[str, ...],
) -> Iterator[TestCase]:
    node_type = node.get("nodeType")
    name = node.get("name")
    if not isinstance(name, str) or not name.strip():
        name = ""
    if node_type == "Unit test bundle":
        bundle = name or bundle
    elif node_type == "Test Suite":
        suites = (*suites, name)
    elif node_type == "Test Case":
        identifier = node.get("nodeIdentifier")
        # An omitted identifier can fall back to the suite and case names.
        # An explicitly damaged identifier must not select a different test.
        if "nodeIdentifier" in node and not isinstance(identifier, str):
            identifier = ""
        arguments = [
            child for child in _children(node) if child.get("nodeType") == "Arguments"
        ]
        yield TestCase(
            bundle=bundle,
            suites=suites,
            name=name or "?",
            node_identifier=identifier,
            result=str(node.get("result") or "").lower(),
            duration_seconds=test_duration(node),
            repetitions=_repetition_results(node, arguments),
            parameterized=bool(arguments),
        )

    for child in _children(node):
        yield from _walk(child, bundle=bundle, suites=suites)
