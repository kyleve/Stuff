"""Run the target's planner, before any project generation or test job."""

from __future__ import annotations

from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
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
    """Return a reason for full validation if the target cannot authorize a reduction."""
    base, merge = request["base"], request["merge"]

    try:
        with ios_provider.lookup_budget(20):
            request["proof"] = ios_provider.baseline(base)
    except ios_provider.UNAVAILABLE as error:
        return f"No verified full main push at {base} ({type(error).__name__})"

    # Materialize the filtered clone's new blobs before the two local clones
    # use its object store. Only the trusted base ever runs as the planner.
    git(ROOT, "-c", "core.hooksPath=/dev/null", "checkout", "-q", "--detach", merge)
    git(ROOT, "-c", "core.hooksPath=/dev/null", "checkout", "-q", "--detach", base)
    install()
    return None


def history(root, source, proof):
    """Bound discovery to five first parents. The setup process also bounds time."""
    assigned = source.assignments(root, "sharded")
    inventory = ios_timings.inventory(root, source, assigned)
    tool = ios_timings.toolchain(artifacts.environment_metadata())
    now = datetime.now(timezone.utc)

    def sample(revision):
        try:
            baseline = (
                proof
                if revision == proof["revision"]
                else ios_provider.baseline(revision)
            )
            [value] = ios_provider.artifacts(baseline["verifier"], "ios-timings.json")
            if value and ios_timings.compatible(
                value,
                proof=baseline,
                scope=source,
                inventory_id=inventory,
                tool=tool,
                assigned=assigned,
                now=now,
            ):
                return value
        except ios_provider.UNAVAILABLE as error:
            print(f"Skipping timings at {revision} ({type(error).__name__})")
        return None

    commits = git(
        root, "rev-list", "--first-parent", "--max-count=5", proof["revision"]
    ).splitlines()
    # Avoid waiting for a fourth or fifth slow response when the three most
    # recent reports are complete. Keep the order of main's first parents.
    samples = []
    with ThreadPoolExecutor(max_workers=3) as pool:
        while len(samples) < 3 <= len(samples) + len(commits):
            count = 3 - len(samples)
            samples.extend(filter(None, pool.map(sample, commits[:count])))
            commits = commits[count:]
    return samples


def place(request):
    work = request["work"]
    if placement := ios_schedule.fixed_for_apps(work["apps"]):
        return placement
    with ios.checkout(ROOT, request["merge"]) as root:
        source = ios_scope.inventory(root)
        scope = ios_scope.resolve(source, work, "sharded")
        try:
            samples = history(root, source, request["proof"])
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
