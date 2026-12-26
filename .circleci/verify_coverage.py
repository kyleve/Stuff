"""Verify the native builder and every worker report from one workflow."""

import json
import os
import subprocess
import sys

import selection
from Tools.Shared.CircleCI.Sources.circleci_pipeline import uuid


ISSUES = (
    "missing",
    "unexpected",
    "duplicate",
    "skipped_only",
    "failed",
    "omitted_failures",
)
WORKER_FIELDS = {
    "event",
    "worker",
    "index",
    "selection",
    "builder",
    "job",
    "url",
    "assigned",
    "candidate",
    "actual",
    "omitted",
    "cases",
    *ISSUES,
}


def assignments(data):
    groups = {
        ("units", 0): data["units"],
        **{("snapshots", i): sorted(suites) for i, suites in enumerate(data["shards"])},
    }
    names = [name for group in groups.values() for name in group]
    if len(names) != len(set(names)):
        raise ValueError("Overlapping native assignments")
    return groups


def worker_coverage(builder, digest, workers):
    """Check the exact assignments, retaining failed cases for offline diagnosis."""
    full = assignments(builder["full"])
    expected = assignments(builder["assignment"])
    proposed = assignments(builder["candidate"]) if builder["candidate"] else {}
    if expected.keys() != full.keys() or (proposed and proposed.keys() != full.keys()):
        raise ValueError("Inconsistent worker counts")

    failures = {}
    counts = {}
    for worker in workers:
        if worker.keys() != WORKER_FIELDS:
            raise ValueError("Missing or unknown field in worker report")
        key = worker["worker"], worker["index"]
        label = f"{key[0]}-{key[1]}"
        if key not in expected or type(worker["index"]) is not int:
            raise ValueError(f"Unexpected or duplicate report for {label}")
        assigned = expected.pop(key)
        candidate = proposed.get(key)
        omitted = (
            sorted(set(full[key]) - set(candidate)) if candidate is not None else None
        )
        if (
            worker["event"] != builder["event"]
            or type(worker["event"]["version"]) is not int
            or worker["selection"] != digest
            or worker["builder"] != builder["builder"]
            or not isinstance(worker["job"], str)
            or not worker["job"]
            or not isinstance(worker["url"], str)
            or not worker["url"]
            or type(worker["cases"]) is not int
            or worker["assigned"] != assigned
            or worker["candidate"] != candidate
            or worker["omitted"] != omitted
        ):
            raise ValueError(f"Stale or mismatched report for {label}")
        counts[label] = {
            "full": len(full[key]),
            "candidate": len(candidate) if candidate is not None else None,
            "actual": len(worker["actual"]),
            "omitted": len(omitted) if omitted is not None else None,
            "cases": worker["cases"],
            "url": worker["url"],
        }
        errors = {k: worker[k] for k in ISSUES if worker[k] != []}
        if (
            errors
            or worker["actual"] != assigned
            or worker["cases"] < len(assigned)
            or (not assigned and worker["cases"] != 0)
        ):
            failures[label] = errors or "Incomplete native results"
    if expected:
        failures["missing_reports"] = sorted(expected)
    return counts, failures


def verify(env):
    builder = selection.load_selection(env, mac=False)
    uuid(builder["event"]["workflow"])
    uuid(builder["event"]["pipeline"])
    digest = selection.digest(selection.BUILD / "selection.json")
    directory = selection.BUILD / "results"
    files = {
        f"{name}-{index}.json": (name, index)
        for name, index in assignments(builder["full"])
    }
    if directory.is_symlink() or not directory.is_dir():
        raise ValueError("Missing or invalid native worker directory")
    names = {path.name for path in directory.iterdir()}
    if names != files.keys():
        raise ValueError(
            f"Missing worker files {sorted(files.keys() - names)}, "
            f"unexpected files {sorted(names - files.keys())}"
        )

    # Parallel nodes share their CircleCI job ID. A retry can leave behind
    # files with correct indices but from a different job or workflow.
    jobs = {
        "builder": uuid(builder["builder"]),
        "verifier": uuid(env["CIRCLE_WORKFLOW_JOB_ID"]),
    }
    workers = []
    for filename, key in files.items():
        path = directory / filename
        if path.is_symlink() or not path.is_file():
            raise ValueError(f"Invalid worker file {filename}")
        report = selection.read_record(path)
        if (report["worker"], report["index"]) != key:
            raise ValueError(f"Incorrect worker for {filename}")
        job = uuid(report["job"])
        if jobs.setdefault(report["worker"], job) != job:
            raise ValueError("Mixed snapshot job attempts")
        workers.append(report)
    if (
        len(set(jobs.values())) != len(jobs)
        or builder["event"]["setup"]["job"] in jobs.values()
    ):
        raise ValueError("Native jobs must have distinct identities")

    counts, failures = worker_coverage(builder, digest, workers)
    if failures:
        raise ValueError(f"Incomplete native coverage {json.dumps(failures)}")
    # Full execution is still useful for a broken policy. It cannot prove
    # that the skipped work proposed for this input would have been safe.
    if builder["violation"]:
        raise ValueError("Ownership violation despite complete full coverage")
    suites = sorted(
        suite
        for worker in workers
        if worker["worker"] == "snapshots"
        for suite in worker["actual"]
    )
    units = next(worker["actual"] for worker in workers if worker["worker"] == "units")
    snapshots = sorted({suite.partition("/")[0] for suite in suites})
    if snapshots != builder["assignment"]["snapshots"]:
        raise ValueError("Snapshot bundle coverage disagrees with the assignment")
    return {
        "event": builder["event"],
        "violation": False,
        "audit_violation": builder["audit_violation"],
        "selection": digest,
        "requested": builder["requested"],
        "fallback": builder["fallback"],
        "jobs": jobs,
        "inventory": {
            "units": len(builder["full"]["units"]),
            "snapshots": len(builder["full"]["snapshots"]),
            "snapshot_suites": sum(map(len, builder["full"]["shards"])),
        },
        "units": units,
        "snapshots": snapshots,
        "snapshot_suites": suites,
        "coverage": counts,
    }


def main():
    try:
        # CI can upload artifacts even when the command fails. A retry must
        # not leave a previous success in its output directory.
        output = selection.BUILD / "coverage.json"
        output.unlink(missing_ok=True)
        summary = verify(os.environ)
        selection.save(output, summary)
    except (
        AttributeError,
        KeyError,
        OSError,
        TypeError,
        ValueError,
        subprocess.SubprocessError,
    ) as error:
        print(f"Native coverage verification failed. {error}", file=sys.stderr)
        return 1
    print(
        f"Verified {summary['requested']} native coverage for {summary['event']['head']}."
    )
    if summary["fallback"]:
        print("Full coverage reason:", json.dumps(summary["fallback"]))
    for label, counts in summary["coverage"].items():
        kind = "bundles" if label.startswith("units") else "suites"
        line = f"{label} ran {counts['actual']} of {counts['full']} {kind} ({counts['cases']} cases)."
        if counts["candidate"] is not None:
            line += f" The preview selected {counts['candidate']}."
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
