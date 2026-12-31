"""Price placements for an already frozen request. No coverage decisions here."""

from __future__ import annotations

from statistics import median

from Tools.Apple.artifacts import SNAPSHOTS
from Tools.CI import ios_scope, ios_timings
from Tools.CI.ios_timings import seconds


# Full main builds always use a large Mac. Use the two matched
# comparisons in 08.5 and 08.6 for focused builds and handoff costs.
FOCUSED_BUILD = {"serial": 84, "sharded": 65}
VERIFY = {"serial": 13, "sharded": 30}
MAC = 200
LINUX = 10
CREDIT_USD = 0.0006
HISTORY_SIZE = 3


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
    products = len(scope.unit_products)

    def listing(sample):
        # One large unit bundle took over a third of the full listing time.
        # Count both the number of modules and their share of the work.
        worker = sample["workers"]["units"]
        share = max(
            products / sample["unitProducts"], units / max(1, units, sum_groups(worker))
        )
        return sum(
            min(8 * len(scope.images), seconds(entry["seconds"]))
            if entry["scheme"] == SNAPSHOTS
            else share * seconds(entry["seconds"])
            for entry in worker["enumeration"]
            if entry["phase"] == "enumerate"
        )

    def unit_launch(sample):
        worker = sample["workers"]["units"]
        overhead = max(0, timing(worker, "test") - sum_groups(worker))
        return min(14 * products, overhead)

    return {
        "units": units,
        "images": image_work,
        "unitLaunch": typical(unit_launch),
        "imageLaunch": on_images(
            lambda row: max(0, timing(row, "test") - sum_groups(row))
        ),
        "hydrate": on_images(lambda row: row["prepare"]),
        "boot": on_images(lambda row: timing(row, "simulator")),
        "list": typical(listing),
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
        # Both focused workspaces took about half the full transfer time.
        "upload": typical(lambda s: s["jobs"]["build-ios-tests"]["transfers"][0]) / 2,
        "restore": typical(averaged_transfer) / 2,
        "otherWait": max(other.values()),
        "otherCredits": sum(
            wall * (LINUX if name in ("lint-web", "models") else MAC) / 60
            for name, wall in other.items()
        ),
    }


def estimate(load, layout, planner, queue):
    """Wall time follows the slowest dependency. All allocations accrue charges."""
    build = load["buildSetup"] + FOCUSED_BUILD[layout]
    verify = VERIFY[layout]
    units = load["boot"] + load["list"] + load["unitLaunch"] + load["units"]
    images = load["images"]
    overhead = load["imageLaunch"] + load["hydrate"]
    if layout == "serial":
        native = build + units + overhead + sum(filter(None, images))
        seconds_billed = native
    else:
        build += load["upload"]
        start = load["workerSetup"] + load["restore"]
        times = [start + units] + [
            start + (load["boot"] + overhead + s if s is not None else 0)
            for s in images
        ]
        native = build + max(times)
        seconds_billed = 2 * build + sum(times)
    credits = (
        (seconds_billed + planner) * MAC / 60 + load["otherCredits"] + verify * 5 / 60
    )
    return {
        "iosSeconds": round(native),
        "prSeconds": round(queue + planner + max(native, load["otherWait"]) + verify),
        "computeUSD": round(credits * CREDIT_USD, 3),
    }


def choose(options):
    fast, slow = sorted(options, key=lambda name: options[name]["prSeconds"])
    target = options[fast]["prSeconds"]
    if target > 900:
        return fast, "Both layouts exceed 15 minutes. Use the fastest."
    if options[slow]["prSeconds"] > min(900, target + 120):
        return fast, "Only layout within 15 minutes and two minutes of the fastest"
    for cheaper, other in ((fast, slow), (slow, fast)):
        if options[cheaper]["rangeUSD"][1] < options[other]["rangeUSD"][0]:
            return cheaper, "Lowest compute within the wait target"
    return "serial", "Costs overlap within the wait target. Use fewer Macs."


def fixed_for_apps(apps):
    """A test host alone does not count as a second product build."""
    if sum(app.startswith("Apps/") for app in apps) > 1:
        return {
            "layout": "sharded",
            "reason": "Multiple apps need the full worker layout",
        }
    return None


def insufficient_history():
    return {
        "layout": "sharded",
        "reason": "Fewer than three compatible full main runs",
    }


def decide(scope, partition, samples, planner, queue):
    """Only focused requests with images admit more than one placement."""
    fallback = "sharded"
    if placement := fixed_for_apps(scope.apps):
        return placement
    if (
        len(samples) != HISTORY_SIZE
        or len({s["source"]["merge"] for s in samples}) != HISTORY_SIZE
    ):
        return insufficient_history()
    try:
        costs = median_costs(samples, scope, partition)
        loads = [median_costs([s], scope, partition) for s in samples]
        options = {}
        for name in ("serial", "sharded"):
            option = estimate(costs, name, seconds(planner), seconds(queue))
            prices = [
                estimate(load, name, planner, queue)["computeUSD"] for load in loads
            ]
            prices.append(option["computeUSD"])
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
    # Focused measurements reached 152 seconds of image cases in 08.5
    # and the matched 08.6 request reached 188 seconds of unit cases.
    if sum(filter(None, costs["images"])) > 155 or costs["units"] > 190:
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
