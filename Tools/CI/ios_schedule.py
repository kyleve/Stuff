"""Price placements for an already frozen request. No coverage decisions here."""

from __future__ import annotations

from statistics import median

from Tools.Apple.artifacts import SNAPSHOTS
from Tools.CI import ios_scope, ios_timings
from Tools.CI.ios_timings import seconds


# Seconds from 08.5's matched focused builds. Calibrate the class difference
# on the same work, never by treating a full main build as a serial sample.
FOCUSED_BUILD = {"serial": 67, "parallel": 53}
VERIFY = 37
MAC = 200
LINUX = 10
CREDIT_USD = 0.0006


def median_costs(samples, scope, shards):
    """Keep unit and suite clocks separate until applying the actual assignment."""

    def typical(measure):
        return median(seconds(measure(s)) for s in samples)

    def sum_groups(row):
        return sum(g["seconds"] for g in row["groups"].values())

    def images(sample):
        return [
            row
            for name, row in sample["workers"].items()
            if name.startswith("snapshots-") and not row["empty"]
        ]

    def on_images(measure):
        return typical(lambda sample: median(measure(row) for row in images(sample)))

    def timing(row, name):
        return ios_timings.phase(row, name)

    def averaged_transfer(sample):
        return median(sample["jobs"]["snapshot"]["transfers"])

    def groups(sample):
        return {
            key: row["seconds"]
            for worker in sample["workers"].values()
            for key, row in worker["groups"].items()
        }

    values = [groups(sample) for sample in samples]
    weights = {key: median(row[key] for row in values) for key in values[0]}
    native = ios_scope.roles("sharded")
    other = {
        job: typical(lambda s: s["jobs"][job]["wall"])
        for job in samples[0]["jobs"]
        if job not in native and job != "verify-validation"
    }
    units = sum(weights[name] for name in shards["units"])
    image_work = [
        sum(weights[name] for name in shard) if shard else None
        for name, shard in shards.items()
        if name != "units"
    ]
    # A full host launches every test module. Only charge this request for
    # the launches it can use. Listing still boots once for images alone.
    ratio = len(scope.unit_products) / samples[0]["unitProducts"]
    return {
        "units": units,
        "images": image_work,
        "unitLaunch": ratio
        * typical(
            lambda s: max(
                0,
                timing(s["workers"]["units"], "test")
                - sum_groups(s["workers"]["units"]),
            )
        ),
        "imageLaunch": on_images(
            lambda row: max(0, timing(row, "test") - sum_groups(row))
        ),
        "hydrate": on_images(lambda row: row["prepare"]),
        "boot": on_images(lambda row: timing(row, "simulator")),
        "list": typical(
            lambda s: sum(
                seconds(p["seconds"]) * (ratio if p["scheme"] != SNAPSHOTS else 1)
                for p in s["workers"]["units"]["enumeration"]
                if p["phase"] == "enumerate"
            )
        ),
        "buildSetup": typical(
            lambda s: (
                s["jobs"]["build-ios-tests"]["wall"]
                - s["build"]["build"]
                - (0 if scope.install_npm else s["build"]["npm"])
                - s["jobs"]["build-ios-tests"]["transfers"][0]
            )
        ),
        "workerSetup": typical(
            lambda s: max(
                0,
                s["jobs"]["test-ios"]["wall"]
                - s["workers"]["units"]["wall"]
                - s["jobs"]["test-ios"]["transfers"][0],
            )
        ),
        "upload": typical(lambda s: s["jobs"]["build-ios-tests"]["transfers"][0]),
        "restore": typical(averaged_transfer),
        "otherWait": max(other.values()),
        "otherCredits": sum(
            wall * (LINUX if name in ("lint-web", "models") else MAC) / 60
            for name, wall in other.items()
        ),
    }


def estimate(load, layout, planner, queue):
    """Wall time follows the slowest dependency. All allocations accrue charges."""
    serial = layout == "serial"
    build = load["buildSetup"] + FOCUSED_BUILD["serial" if serial else "parallel"]
    units = load["boot"] + load["list"] + load["unitLaunch"] + load["units"]
    image = (
        load["images"] if layout == "sharded" else [sum(filter(None, load["images"]))]
    )
    workers = [
        load["imageLaunch"] + load["hydrate"] + s if s is not None else None
        for s in image
    ]
    if serial:
        native = build + units + workers[0]
        seconds_billed = native
    else:
        build += load["upload"]
        start = load["workerSetup"] + load["restore"]
        times = [start + units] + [
            start + (load["boot"] + w if w is not None else 0) for w in workers
        ]
        native = build + max(times)
        seconds_billed = 2 * build + sum(times)
    credits = (
        (seconds_billed + planner) * MAC / 60 + load["otherCredits"] + VERIFY * 5 / 60
    )
    return {
        "iosSeconds": round(native),
        "prSeconds": round(queue + planner + max(native, load["otherWait"]) + VERIFY),
        "computeUSD": round(credits * CREDIT_USD, 3),
    }


def choose(options):
    fastest = min(item["prSeconds"] for item in options.values())
    limit = min(900, fastest + 120)
    if fastest > 900:
        name = min(options, key=lambda key: options[key]["prSeconds"])
        return name, "All layouts exceed 15 minutes. Use the fastest."
    viable = [name for name, value in options.items() if value["prSeconds"] <= limit]
    if len(viable) == 1:
        return viable[0], "Only layout within 15 minutes and two minutes of the fastest"
    # Prefer the smaller fleet when the savings disappear between samples.
    chosen = viable[0]
    for name in viable[1:]:
        if options[name]["rangeUSD"][1] < options[chosen]["rangeUSD"][0]:
            chosen = name
    if any(
        options[name]["rangeUSD"][0] <= options[chosen]["rangeUSD"][1]
        for name in viable
        if name != chosen
    ):
        return chosen, "Costs overlap within the wait target. Use fewer Macs."
    return chosen, "Lowest compute within the wait target"


def fixed_for_apps(apps):
    """A test host alone does not count as a second product build."""
    if sum(app.startswith("Apps/") for app in apps) > 1:
        return {
            "layout": "sharded",
            "reason": "Multiple apps need the full worker layout",
        }
    return None


def decide(scope, partition, samples, planner, queue):
    """Only focused requests with images admit more than one placement."""
    fallback = "sharded"
    if placement := fixed_for_apps(scope.apps):
        return placement
    if len(samples) != 3 or len({s["source"]["merge"] for s in samples}) != 3:
        return {
            "layout": fallback,
            "reason": "Fewer than three compatible full main runs",
        }
    try:
        costs = median_costs(samples, scope, partition)
        loads = [median_costs([s], scope, partition) for s in samples]
        options = {}
        for name in ("serial", "split", "sharded"):
            option = estimate(costs, name, seconds(planner), seconds(queue))
            prices = [
                estimate(load, name, planner, queue)["computeUSD"] for load in loads
            ]
            options[name] = dict(option, rangeUSD=[min(prices), max(prices)])
    except (
        TypeError,
        ValueError,
        KeyError,
        OverflowError,
        IndexError,
        ZeroDivisionError,
    ):
        return {"layout": fallback, "reason": "Incomplete timing observations"}
    choice, reason = choose(options)
    if sum(filter(None, costs["images"])) > 90 or costs["units"] > 210:
        choice = fallback
        reason = "Outside measured range for a smaller layout"
    return {
        "layout": choice,
        "plannerSeconds": round(planner),
        "queueSeconds": round(queue),
        "reason": reason,
        "options": options,
        "samples": [s["workflow"] for s in samples],
        "estimates": costs,
    }
