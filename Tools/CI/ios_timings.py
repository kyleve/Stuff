"""Compact, verified timing reports. A bad clock never changes coverage."""

from __future__ import annotations

from datetime import datetime, timedelta
import json
import math
from xml.etree import ElementTree as ET

from Tools.CI import ios_scope
from Tools.CI.ios import digest

VERSION = 1


def seconds(value):
    if type(value) not in (int, float) or not math.isfinite(value) or value < 0:
        raise ValueError("Expected a measured nonnegative duration")
    return value


def groups(path, worker):
    """Only execution leaves supply durations. A missing clock invalidates its group."""
    rows = {}
    for case in ET.parse(path).iter("testcase"):
        key = case.attrib["file"]
        if worker == "units":
            key = key.partition("/")[0]
        row = rows.setdefault(key, {"executed": 0, "skipped": 0, "seconds": 0.0})
        if case.find("skipped") is not None:
            row["skipped"] += 1
            continue
        row["executed"] += 1
        if row["seconds"] is not None:
            try:
                row["seconds"] = round(
                    row["seconds"] + seconds(float(case.get("time", "nan"))), 3
                )
            except ValueError:
                row["seconds"] = None
    return rows


def inventory(root):
    source = ios_scope.inventory(root)
    partition = source.assignments(root, "sharded")
    return digest(
        {
            "version": VERSION,
            "products": sorted(source.products),
            "grouped": sorted(source.members),
            "workers": {name: sorted(rows) for name, rows in partition.items()},
            "xcode": (root / ".xcode-version").read_text(),
            "pins": (root / ".mise.toml").read_text(),
        }
    )


def report(root, directory, request, layout, receipts, *, workflow, jobs, setup):
    build = receipts.get("build", {})
    workers = {}
    for name, record in receipts.items():
        if name == "build":
            continue
        rows = groups(directory / "results" / (name + ".xml"), name)
        workers[name] = {
            "job": record["job"],
            "groups": rows,
            "empty": not rows,
            **record["metrics"],
        }
    return {
        "version": VERSION,
        "inventory": inventory(root),
        "source": {
            key: value for key, value in request.items() if key not in ("work", "proof")
        },
        "request": digest(request),
        "mode": request["work"]["mode"],
        "layout": layout,
        "workflow": workflow,
        "jobs": jobs,
        "setup": setup,
        "toolchain": build.get("toolchain"),
        "products": build.get("products", {}),
        "unitProducts": len(
            ios_scope.resolve(root, request["work"], layout).unit_products
        ),
        "build": build.get("metrics"),
        "workers": workers,
    }


def write(path, *args, **kwargs):
    """Only called after independent verification succeeds."""
    try:
        value = report(*args, **kwargs)
        path.write_text(json.dumps(value, sort_keys=True, allow_nan=False) + "\n")
    except (ValueError, TypeError, KeyError, OverflowError, OSError) as error:
        print(f"No timing sample available ({type(error).__name__})")


def toolchain(metadata):
    return {
        k: metadata[k]
        for k in ("architecture", "configuration", "xcodeBuild", "sdkBuild")
    }


def compatible(
    sample, *, revision, workflow, pipeline, job_ids, inventory_id, tool, assigned, now
):
    """Reject old, partial, unmeasured or unrelated samples before estimating."""
    source = sample["source"]
    at = datetime.fromisoformat(source["createdAt"].replace("Z", "+00:00"))
    if not (
        timedelta(0) <= now - at <= timedelta(days=30)
        and source["event"] == "push"
        and source["merge"] == source["config"] == revision
        and source["pipeline"] == pipeline
        and sample["workflow"] == workflow
        and sample["version"] == VERSION
        and sample["inventory"] == inventory_id
        and sample["toolchain"] == tool
        and sample["mode"] == "full"
        and sample["layout"] == "sharded"
        and sample["workers"].keys() == assigned.keys()
        and {name: j["id"] for name, j in sample["jobs"].items()} == job_ids
    ):
        return False
    for role, count in ios_scope.roles("sharded").items():
        item = sample["jobs"][role]
        expected = "m4pro-large" if role == "build-ios-tests" else "m4pro-medium"
        if (
            item["class"] != expected
            or len(item["transfers"]) != count
            or not seconds(item["wall"])
            or not all(seconds(s) for s in item["transfers"])
        ):
            return False
    build = sample["build"]
    if not all(seconds(build[name]) for name in ("bytes", "generate", "build", "wall")):
        return False
    for worker, expected in assigned.items():
        record = sample["workers"][worker]
        rows = record["groups"]
        job = "test-ios" if worker == "units" else "snapshot"
        if (
            record["job"] != job_ids[job]
            or rows.keys() != expected
            or record["empty"] != (not expected)
            or not seconds(record["wall"])
        ):
            return False
        seconds(record["prepare"])
        if worker == "units":
            checks = [
                item for item in record["enumeration"] if item["phase"] == "enumerate"
            ]
            if len(checks) != 2 or not all(
                seconds(p["seconds"]) and p["status"] == 0 for p in checks
            ):
                return False
        for row in rows.values():
            if (
                type(row["executed"]) is not int
                or row["executed"] < 1
                or type(row["skipped"]) is not int
                or row["skipped"] < 0
            ):
                return False
        if expected:
            if sum(seconds(row["seconds"]) for row in rows.values()) > record["wall"]:
                return False
            if not all(seconds(phase(record, name)) for name in ("simulator", "test")):
                return False
    return True


def phase(record, name):
    [value] = [
        item["seconds"]
        for item in record["phases"]
        if item["phase"] == name and item["status"] == 0
    ]
    return value
