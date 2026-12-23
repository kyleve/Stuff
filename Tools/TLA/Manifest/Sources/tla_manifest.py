"""Parse the same TLA+ manifest contract for pinned selection and local execution."""

from __future__ import annotations

from dataclasses import dataclass
import json
from pathlib import Path


class TlaCheckError(Exception):
    """A manifest, fixture, translation, or TLC result failed validation."""


@dataclass(frozen=True)
class TlaCase:
    name: str
    config: str
    expectation: str
    output_contains: str | None


@dataclass(frozen=True)
class TlaManifest:
    source: str
    module: str
    cases: tuple[TlaCase, ...]


def _required_string(value: object, field: str, manifest_path: Path) -> str:
    if not isinstance(value, str) or not value:
        raise TlaCheckError(
            f"error: {manifest_path}: {field} must be a non-empty string"
        )
    return value


def load_manifest(manifest_path: Path) -> TlaManifest:
    try:
        payload = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise TlaCheckError(
            f"error: could not read {manifest_path}: {error}"
        ) from error

    return parse_manifest(payload, manifest_path)


def parse_manifest(payload: object, manifest_path: Path) -> TlaManifest:
    """Validate a manifest read from a checkout or a pinned Git tree."""
    if not isinstance(payload, dict):
        raise TlaCheckError(f"error: {manifest_path}: root must be an object")
    source = _required_string(payload.get("source"), "source", manifest_path)
    if source not in ("pluscal", "tla"):
        raise TlaCheckError(
            f"error: {manifest_path}: source must be 'pluscal' or 'tla'"
        )
    module = _required_string(payload.get("module"), "module", manifest_path)
    raw_cases = payload.get("cases")
    if not isinstance(raw_cases, list) or not raw_cases:
        raise TlaCheckError(f"error: {manifest_path}: cases must be a non-empty array")

    cases: list[TlaCase] = []
    names: set[str] = set()
    for index, raw_case in enumerate(raw_cases):
        if not isinstance(raw_case, dict):
            raise TlaCheckError(
                f"error: {manifest_path}: case {index} must be an object"
            )
        name = _required_string(
            raw_case.get("name"), f"case {index} name", manifest_path
        )
        if name in names:
            raise TlaCheckError(f"error: {manifest_path}: duplicate case name {name!r}")
        names.add(name)
        config = _required_string(
            raw_case.get("config"), f"case {name!r} config", manifest_path
        )
        expectation = _required_string(
            raw_case.get("expect"), f"case {name!r} expect", manifest_path
        )
        if expectation not in ("pass", "fail"):
            raise TlaCheckError(
                f"error: {manifest_path}: case {name!r} has unknown expect {expectation!r}"
            )
        output_contains = raw_case.get("outputContains")
        if output_contains is not None and not isinstance(output_contains, str):
            raise TlaCheckError(
                f"error: {manifest_path}: case {name!r} outputContains must be a string"
            )
        cases.append(TlaCase(name, config, expectation, output_contains))

    return TlaManifest(source, module, tuple(cases))
