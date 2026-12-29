"""Missing clocks change placement alone. Every candidate prices the same work."""

from copy import deepcopy
from datetime import datetime, timezone
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Apple import artifacts
from Tools.CI import ios_schedule, ios_scope, ios_timings


UNIT = "SampleTests"
IMAGE = "ArtSnapshotTests"
ART = IMAGE + "/Gallery"
SCOPE = ios_scope.Scope(
    {"Tests/Host"}, set(), {"Tests/" + UNIT}, {"Tests/" + IMAGE}, set()
)
ASSIGNED = {
    "units": {UNIT},
    "snapshots-0": {ART},
    "snapshots-1": set(),
    "snapshots-2": set(),
    "snapshots-3": set(),
}
WORK = {"mode": "focused", "images": ["Tests/" + IMAGE]}


def sample(revision, *, images=30, other=300):
    jobs = {}
    for name, count in ios_scope.roles("sharded").items():
        large = name == "build-ios-tests"
        jobs[name] = {
            "id": name,
            "wall": 200 if large else 150,
            "transfers": [10] * count,
            "class": "m4pro-large" if large else "m4pro-medium",
        }
    jobs["test-web"] = {"id": "web", "wall": other}

    def phase(name, elapsed):
        return dict(phase=name, seconds=elapsed, status=0)

    workers = {}
    for worker, items in ASSIGNED.items():
        units = worker == "units"
        duration = 0 if units else images
        workers[worker] = {
            "job": "test-ios" if units else "snapshot",
            "wall": duration + 60,
            "groups": {
                name: dict(executed=3, skipped=1, seconds=duration) for name in items
            },
            "empty": not items,
            "prepare": 20 if units else 3,
            "enumeration": [
                dict(phase("enumerate", 5), scheme=s)
                for s in (artifacts.UNIT, artifacts.SNAPSHOTS)
            ]
            if units
            else [],
            "phases": [phase("simulator", 20), phase("test", duration + 5)]
            if items
            else [],
        }
    return {
        "version": ios_timings.VERSION,
        "source": {
            "merge": revision,
            "config": revision,
            "event": "push",
            "pipeline": "pipeline",
            "createdAt": "2026-10-01T01:00:00Z",
        },
        "workflow": revision,
        "mode": "full",
        "layout": "sharded",
        "toolchain": "pinned",
        "inventory": "inventory",
        "unitProducts": 1,
        "jobs": jobs,
        "build": dict(wall=101, build=90, bytes=800000, generate=11),
        "workers": workers,
    }


class SchedulingTests(unittest.TestCase):
    def test_blank_and_zero_durations_and_skips_are_distinct(self):
        with tempfile.TemporaryDirectory() as temp:
            xml = Path(temp) / "units.xml"
            xml.write_text("""<testsuites>
                <testcase file="Fast/One" time="0.000"/>
                <testcase file="Fast/Two"><skipped/></testcase>
                <testcase file="Slow/One" time="17.0"/>
                <testcase file="Slow/Two"/>
                <testcase file="Invalid/One" time="nan"/>
                </testsuites>""")
            rows = ios_timings.groups(xml, "units")
            self.assertEqual(rows["Fast"], dict(executed=1, skipped=1, seconds=0))
            self.assertIsNone(rows["Slow"]["seconds"])
            self.assertIsNone(rows["Invalid"]["seconds"])

    def test_only_current_complete_full_main_samples_are_eligible(self):
        valid = sample("rev")

        def compatible(record):
            return ios_timings.compatible(
                record,
                revision="rev",
                workflow="rev",
                pipeline="pipeline",
                job_ids={n: j["id"] for n, j in valid["jobs"].items()},
                inventory_id="inventory",
                tool="pinned",
                assigned=ASSIGNED,
                now=datetime(2026, 10, 12, tzinfo=timezone.utc),
            )

        self.assertTrue(compatible(valid))
        for path, value in [
            (["source", "event"], "api"),
            (["source", "createdAt"], "2026-09-01T01:00:00Z"),
            (["jobs", "snapshot", "class"], "other"),
            (["toolchain"], "old"),
            (["workers", "snapshots-0", "groups"], {}),
            (["workers", "units", "wall"], 0),
            (["workers", "units", "job"], "retried"),
        ]:
            with self.subTest(path):
                changed = deepcopy(valid)
                container = changed
                for key in path[:-1]:
                    container = container[key]
                container[path[-1]] = value
                self.assertFalse(compatible(changed))

    def decide(self, samples):
        with (
            patch.object(ios_scope, "resolve", return_value=SCOPE),
            patch.object(ios_scope.Scope, "assignments", return_value=ASSIGNED),
        ):
            return ios_schedule.decide(Path("."), WORK, samples, 60)

    def test_repeated_partial_and_short_histories_use_the_fixed_layout(self):
        a, b, c = map(sample, "abc")
        del c["workers"]["snapshots-0"]["groups"][ART]
        for history in ([], [a, b], [a, a, b], [a, b, c]):
            self.assertEqual(self.decide(history)["layout"], "sharded")
        self.assertEqual(ios_schedule.fixed(dict(mode="focused", images=[])), "serial")
        self.assertEqual(ios_schedule.fixed(dict(mode="full")), "sharded")
        self.assertEqual(ios_schedule.fixed(dict(mode="empty")), "none")

    def test_a_single_outlier_cannot_turn_a_small_request_into_a_large_one(self):
        decision = self.decide(
            [sample("a"), sample("b", images=31), sample("c", images=1000)]
        )
        self.assertEqual(decision["layout"], "serial")
        self.assertEqual(decision["estimates"]["images"], [31, None, None, None])
        self.assertEqual(
            self.decide([sample(s, images=700) for s in "abc"])["layout"], "sharded"
        )

    def test_overlapping_workers_still_cost_money_behind_slow_web_tests(self):
        decision = self.decide([sample(s, other=600) for s in "abc"])
        alternatives = decision["options"]
        self.assertEqual({v["prSeconds"] for v in alternatives.values()}, {685})
        self.assertEqual(decision["layout"], "serial")
        self.assertLess(
            alternatives["serial"]["computeUSD"], alternatives["sharded"]["computeUSD"]
        )
