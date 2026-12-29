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


def inventory(root, source, partition):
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
    source = ios_scope.inventory(root)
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
        "inventory": inventory(root, source, source.assignments(root, "sharded")),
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


def compatible(sample, *, proof, inventory_id, scope, tool, assigned, now):
    """Reject old, partial, unmeasured or unrelated samples before estimating."""
    source = sample["source"]
    job_ids = proof["jobs"]
    at = datetime.fromisoformat(source["createdAt"].replace("Z", "+00:00"))
    if not (
        timedelta(0) <= now - at <= timedelta(days=30)
        and source["event"] == "push"
        and source["merge"] == source["config"] == proof["revision"]
        and source["pipeline"] == proof["pipeline"]
        and source["setupWorkflow"] == proof["setupWorkflow"]
        and source["setupJob"] == sample["setup"]["id"]
        and sample["workflow"] == proof["workflow"]
        and sample["products"].keys() == scope.products
        and sample["unitProducts"] == len(scope.unit_products)
        and sample["version"] == VERSION
        and sample["inventory"] == inventory_id
        and sample["toolchain"] == tool
        and sample["mode"] == "full"
        and sample["layout"] == "sharded"
        and sample["workers"].keys() == assigned.keys()
        and {name: j["id"] for name, j in sample["jobs"].items()} == job_ids
    ):
        return False
    roles = ios_scope.roles("sharded")
    expected_classes = {
        "lint-web": "medium",
        "models": "medium",
        "build-ios-tests": "m4pro-large",
    }
    for role, item in sample["jobs"].items():
        if role == "verify-validation":
            continue  # Still running when the verifier writes this report.
        if item["class"] != expected_classes.get(role, "m4pro-medium") or not seconds(
            item["wall"]
        ):
            return False
        count = len(assigned.keys() - {"units"}) if role == "snapshot" else 1
        if role in roles and (
            len(item["transfers"]) != count
            or not all(0 < seconds(s) <= item["wall"] for s in item["transfers"])
        ):
            return False
    build = sample["build"]
    if not all(
        seconds(build[name]) for name in ("bytes", "npm", "generate", "build", "wall")
    ):
        return False
    # Only add phases that cannot overlap. Rounded phase clocks can differ
    # from their enclosing measurement by a few milliseconds.
    builder = sample["jobs"]["build-ios-tests"]
    if (
        build["npm"] + build["generate"] + build["build"] > build["wall"] + 0.01
        or build["wall"] + builder["transfers"][0] > builder["wall"] + 0.01
    ):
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
            or record["wall"] > sample["jobs"][job]["wall"] + 0.01
            or seconds(record["prepare"]) > record["wall"]
        ):
            return False
        if worker == "units":
            checks = [
                item for item in record["enumeration"] if item["phase"] == "enumerate"
            ]
            if (
                len(checks) != len(scope.schemes)
                or {p["scheme"] for p in checks} != scope.schemes.keys()
                or not all(seconds(p["seconds"]) and p["status"] == 0 for p in checks)
                or sum(p["seconds"] for p in checks) > record["prepare"] + 0.01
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
            phases = [seconds(phase(record, name)) for name in ("simulator", "test")]
            if (
                not all(phases)
                or record["prepare"] + sum(phases) > record["wall"] + 0.01
            ):
                return False
    return True


def phase(record, name):
    [value] = [
        item["seconds"]
        for item in record["phases"]
        if item["phase"] == name and item["status"] == 0
    ]
    return value
