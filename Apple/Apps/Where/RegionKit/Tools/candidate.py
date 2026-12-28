"""Prepare a North American candidate. Installed data informs the review report only."""

from dataclasses import dataclass
import json
import sys

from . import bundle
from . import release_format as fmt


@dataclass(frozen=True)
class Baseline:
    publisher_hashes: dict
    parents: dict


def _parents(catalog):
    return {node["id"]: node.get("parentID") for node in fmt.read_json(catalog)}


def baseline(root):
    """Called under the install lock, before beginning conversion."""
    lock = root / "Tools/source/release" / fmt.LOCK
    catalog = root / "Sources/Resources/regions.json"
    pins = fmt.read_json(lock)["inputs"] if fmt.present(lock) else []
    return Baseline(
        {pin["url"]: pin["sha256"] for pin in pins},
        _parents(catalog) if fmt.present(catalog) else {},
    )


def _finish(root, stage, previous):
    resources = stage / "resources"
    lock = bundle.build(root, stage, resources)
    (stage / "bundle-report.json").write_text(
        json.dumps(bundle.inventory(resources), indent=2) + "\n"
    )
    current = _parents(resources / "regions.json")
    old = previous.parents
    print("Added IDs:", ", ".join(code for code in current if code not in old))
    print("Removed IDs:", ", ".join(code for code in old if code not in current))
    print(
        "Changed parents:",
        ", ".join(
            code for code in current if code in old and old[code] != current[code]
        ),
    )
    return lock


def refresh(root, stage, previous, cache, us_year, us_display_year, ca_year):
    from .gis import north_america

    north_america.refresh(cache, stage, us_year, us_display_year, ca_year)
    lock = _finish(root, stage, previous)
    for pin in lock["inputs"]:
        old = previous.publisher_hashes.get(pin["url"])
        if old and old != pin["sha256"]:
            print(
                f"Changed publisher bytes for {pin['url']}: {old} -> {pin['sha256']}",
                file=sys.stderr,
            )


def replay(root, stage, previous, cache, lock):
    from .gis import north_america

    north_america.replay(cache, stage, lock)
    _finish(root, stage, previous)
