"""Trusted registrations for native Flyover capture adapters."""

from __future__ import annotations

from dataclasses import dataclass
import json
from pathlib import Path
import os
import re
import sys

from Tools.repository import repository_root


DEFAULT_PROFILES = ("phone-light", "phone-dark")
PROFILES = (
    *DEFAULT_PROFILES,
    "tablet-light",
    "phone-landscape",
    "phone-small",
    "phone-xxxl",
    "phone-ax3",
    "phone-contrast",
    "phone-rtl",
    "phone-bold",
    "phone-voiceover",
)


@dataclass(frozen=True)
class FlyoverApp:
    app_id: str
    title: str
    test_identifier: str


def load_apps(path: Path | None = None) -> tuple[FlyoverApp, ...]:
    source = (
        path
        if path is not None
        else repository_root(__file__) / ".github/flyover-apps.json"
    )
    rows = json.loads(source.read_text())
    if not isinstance(rows, list) or not rows:
        raise ValueError("Flyover requires at least one registered app")
    apps = []
    for row in rows:
        if not isinstance(row, dict) or set(row) != {"id", "title", "testIdentifier"}:
            raise ValueError("Invalid Flyover app registration")
        if (
            not isinstance(row["id"], str)
            or not re.fullmatch(r"[a-z][a-z0-9-]*", row["id"])
            or not isinstance(row["title"], str)
            or not row["title"].strip()
            or not isinstance(row["testIdentifier"], str)
            or not re.fullmatch(
                r"[A-Za-z][A-Za-z0-9_]*/[A-Za-z][A-Za-z0-9_]*/[A-Za-z][A-Za-z0-9_]*\(\)",
                row["testIdentifier"],
            )
        ):
            raise ValueError("Invalid Flyover app identity or capture test")
        apps.append(FlyoverApp(row["id"], row["title"], row["testIdentifier"]))
    if len({app.app_id for app in apps}) != len(apps):
        raise ValueError("Duplicate Flyover app identity")
    if len({app.test_identifier for app in apps}) != len(apps):
        raise ValueError("Duplicate Flyover capture test")
    return tuple(apps)


def load_app(app_id: str) -> FlyoverApp:
    for app in load_apps():
        if app.app_id == app_id:
            return app
    raise ValueError(f"Unknown Flyover app: {app_id}")


def recording_bundle(identifier: str) -> str:
    """Resolve the registered adapter, leaving project membership to ./test."""
    if not any(app.test_identifier == identifier for app in load_apps()):
        raise ValueError(f"Unregistered Flyover test: {identifier}")
    if not os.environ.get("FLYOVER_EXPORT_DIRECTORY"):
        raise ValueError("Flyover recording requires FLYOVER_EXPORT_DIRECTORY")
    profiles = os.environ.get("FLYOVER_EXPORT_PROFILES", "").split(",")
    if any(p not in PROFILES for p in profiles) or len(profiles) != len(set(profiles)):
        raise ValueError(
            "Flyover recording requires explicit, unique FLYOVER_EXPORT_PROFILES"
        )
    return identifier.partition("/")[0]


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("expected a registered Flyover test identifier")
    try:
        print(recording_bundle(sys.argv[1]))
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
