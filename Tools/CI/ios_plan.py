"""Run the target's planner, before any project generation or test job."""

from __future__ import annotations

from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from functools import partial
from pathlib import Path
import json
import os
import subprocess
import sys

from Tools.Apple import artifacts
from Tools.CI import ios, ios_provider, ios_schedule, ios_scope, ios_timings
from Tools.CI.ios_request import ROOT, canonical, git


def install():
    """Use a clean machine. No executable cache from a contributor's workflow."""
    subprocess.run(["brew", "install", "mise"], check=True)
    prefix = subprocess.check_output(["brew", "--prefix", "mise"], text=True).strip()
    os.environ["PATH"] = prefix + "/bin:" + os.environ["PATH"]
    os.environ["MISE_TRUSTED_CONFIG_PATHS"] = str(ROOT)
    subprocess.run(["mise", "install", "tuist"], check=True)


def plan(request):
    return ios.predict(
        ROOT,
        request["base"],
        request["merge"],
        prepare=lambda: prepare(request),
        swift_checks=True,
    )


def prepare(request):
    # Materialize both trees before the local clones share the filtered
    # object store. Only the trusted base runs as the planner.
    base, merge = request["base"], request["merge"]
    git(ROOT, "-c", "core.hooksPath=/dev/null", "checkout", "-q", "--detach", merge)
    git(ROOT, "-c", "core.hooksPath=/dev/null", "checkout", "-q", "--detach", base)
    install()


def compatible_with(root, source):
    assigned = source.assignments(root, "sharded")
    return partial(
        ios_timings.compatible,
        scope=source,
        inventory_id=ios_timings.inventory(root, source, assigned),
        tool=ios_timings.toolchain(artifacts.environment_metadata()),
        assigned=assigned,
        now=datetime.now(timezone.utc),
    )


def history(candidates, ancestors, compatible):
    """Read the newest compatible run for each distinct main revision."""

    def sample(workflow):
        try:
            baseline = ios_provider.full_run(workflow)
            if baseline["revision"] not in ancestors:
                return None
            [value] = ios_provider.artifacts(baseline["verifier"], "ios-timings.json")
            if value and compatible(value, proof=baseline):
                return value
        except ios_provider.UNAVAILABLE as error:
            print(f"Skipping timings from {workflow} ({type(error).__name__})")
        return None

    goal = ios_schedule.HISTORY_SIZE
    samples = {}
    with ThreadPoolExecutor(max_workers=goal) as pool:
        while len(samples) < goal <= len(samples) + len(candidates):
            count = goal - len(samples)
            for value in pool.map(sample, candidates[:count]):
                if value:
                    samples.setdefault(value["source"]["merge"], value)
            candidates = candidates[count:]
    return list(samples.values())


def place(request):
    work = request["work"]
    if placement := ios_schedule.fixed_for_apps(work["apps"]):
        return placement
    try:
        candidates = ios_provider.recent_full_runs()
    except ios_provider.UNAVAILABLE:
        return {"layout": "sharded", "reason": "Timing lookup unavailable"}
    if len(candidates) < ios_schedule.HISTORY_SIZE:
        return ios_schedule.insufficient_history()
    with ios.checkout(ROOT, request["merge"]) as root:
        source = ios_scope.inventory(root)
        scope = ios_scope.resolve(source, work, "sharded")
        try:
            # A burst of selected pushes can hide the latest full runs. Use Git
            # to check ancestry, not to limit discovery to the last few commits.
            revisions = git(root, "rev-list", "--first-parent", request["base"])
            samples = history(
                candidates, set(revisions.splitlines()), compatible_with(root, source)
            )
            if len(samples) < ios_schedule.HISTORY_SIZE:
                return ios_schedule.insufficient_history()
            started, queue = ios_provider.planner_start(request)
        except (*ios_provider.UNAVAILABLE, subprocess.CalledProcessError):
            return {"layout": "sharded", "reason": "Timing lookup unavailable"}
        elapsed = datetime.now(timezone.utc) - started
        return ios_schedule.decide(
            scope,
            scope.assignments(root, "sharded"),
            samples,
            elapsed.total_seconds(),
            queue,
        )


def main():
    action, request_file, output = sys.argv[1:]
    request = json.loads(Path(request_file).read_bytes())
    if git(ROOT, "rev-parse", "HEAD").strip() != request["base"]:
        raise ValueError("Only the verified target can plan reductions")
    if action == "plan":
        work = plan(request)
        Path(request_file).write_bytes(canonical(dict(request, work=work)))
        Path(output).write_text("\n".join(ios.explain(work)) + "\n")
    elif action == "place":
        Path(output).write_bytes(canonical(place(request)))
    else:
        raise ValueError("Unexpected planning operation")


if __name__ == "__main__":
    main()
