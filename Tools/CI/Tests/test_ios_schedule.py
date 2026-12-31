"""Missing clocks change placement alone. Every candidate prices the same work."""

from copy import deepcopy
from datetime import datetime, timezone
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from uuid import uuid4

from Tools.Apple import artifacts
from Tools.CI import ios_plan, ios_provider, ios_schedule, ios_scope, ios_timings


UNIT = "SampleTests"
IMAGE = "ArtSnapshotTests"
ART = IMAGE + "/Gallery"
SCOPE = ios_scope.Scope(
    {"Tests/Host"},
    set(),
    {"Tests/" + UNIT},
    {"Tests/" + IMAGE},
    set(),
    install_npm=False,
)
ASSIGNED = {
    "units": {UNIT},
    "snapshots-0": {ART},
    "snapshots-1": set(),
    "snapshots-2": set(),
    "snapshots-3": set(),
}


def sample(revision, *, images=30, other=300):
    jobs = {}
    for name, count in (("build-ios-tests", 1), ("test-ios", 1), ("snapshot", 4)):
        large = name == "build-ios-tests"
        jobs[name] = {
            "id": name,
            "wall": 200 if large else 150,
            "transfers": [10] * count,
            "class": "m4pro-large" if large else "m4pro-medium",
        }
    jobs["test-web"] = {"id": "web", "wall": other, "class": "m4pro-medium"}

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
            "setupWorkflow": "preparation",
            "setupJob": "route",
            "createdAt": "2026-10-01T01:00:00Z",
        },
        "workflow": revision,
        "mode": "full",
        "layout": "sharded",
        "toolchain": "pinned",
        "inventory": "inventory",
        "unitProducts": 1,
        "products": {name: {} for name in SCOPE.products},
        "setup": {"id": "route"},
        "jobs": jobs,
        "build": dict(wall=111, build=90, bytes=800000, generate=11, npm=10),
        "workers": workers,
    }


class SchedulingTests(unittest.TestCase):
    def test_report_can_measure_workers_while_the_verifier_is_running(self):
        verifier = dict(
            id="verify",
            job_number=12,
            status="running",
            started_at="2026-01-01T00:01:30Z",
        )
        worker = dict(
            id="build",
            job_number=11,
            status="success",
            started_at="2026-01-01T00:00:00Z",
            stopped_at="2026-01-01T00:01:30Z",
        )
        jobs = ios_provider.durations(
            [worker, verifier],
            {"build-ios-tests": "build", "verify-validation": "verify"},
            "serial",
            fetch=lambda url: {"executor": {"resource_class": "m4pro-medium"}},
        )
        self.assertEqual(jobs["build-ios-tests"]["wall"], 90)
        self.assertIsNone(jobs["verify-validation"]["wall"])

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

    def test_history_uses_three_distinct_ancestors_after_selected_pushes(self):
        # Insights also contains a newer main tip, a retry and a missing report.
        revisions = {str(uuid4()): rev for rev in ("a", "b", "c", "c", "d", "e")}
        rows = [
            dict(id=key, status="success", created_at=f"2026-01-0{i}T00:00:00Z")
            for i, key in enumerate(revisions, 1)
        ]
        candidates = ios_provider.recent_full_runs(lambda url: {"items": rows})

        def run(key):
            rev = revisions[key]
            return {"revision": rev, "verifier": rev, "workflow": key}

        def report(revision, path):
            return [] if revision == "d" else [sample(revision)]

        with (
            patch.object(ios_provider, "full_run", side_effect=run),
            patch.object(ios_provider, "artifacts", side_effect=report),
        ):
            samples = ios_plan.history(
                candidates,
                {"a", "b", "c", "d"},
                lambda value, proof: value["source"]["merge"] == proof["revision"],
            )
        self.assertEqual([s["source"]["merge"] for s in samples], ["c", "b", "a"])
        self.assertEqual(self.decide(samples)["layout"], "serial")

    def test_only_current_complete_full_main_samples_are_eligible(self):
        valid = sample("rev")

        def compatible(record, event="push"):
            return ios_timings.compatible(
                record,
                proof=dict(
                    event=event,
                    revision="rev",
                    workflow="rev",
                    pipeline="pipeline",
                    setupWorkflow="preparation",
                    jobs={n: j["id"] for n, j in valid["jobs"].items()},
                ),
                scope=SCOPE,
                inventory_id="inventory",
                tool="pinned",
                assigned=ASSIGNED,
                now=datetime(2026, 10, 12, tzinfo=timezone.utc),
            )

        self.assertTrue(compatible(valid))
        daily = deepcopy(valid)
        daily["source"]["event"] = "schedule"
        self.assertTrue(compatible(daily, "schedule"))
        self.assertFalse(compatible(daily))
        for path, value in [
            (["mode"], "focused"),
            (["source", "event"], "api"),
            (["setup", "id"], "old"),
            (["unitProducts"], 99),
            (["products"], {}),
            (["workers", "units", "enumeration", 0, "scheme"], artifacts.SNAPSHOTS),
            (["workers", "units", "enumeration", 0, "seconds"], 120),
            (["source", "createdAt"], "2026-09-01T01:00:00Z"),
            (["jobs", "snapshot", "class"], "other"),
            (["jobs", "snapshot", "transfers"], [10]),
            (["jobs", "snapshot", "transfers"], [10, 10, 9999, 10]),
            (["build", "npm"], 90),
            (["jobs", "test-web", "wall"], 0),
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
        return ios_schedule.decide(SCOPE, ASSIGNED, samples, 60, 0)

    def test_repeated_partial_and_short_histories_use_the_fixed_layout(self):
        a, b, c = map(sample, "abc")
        del c["workers"]["snapshots-0"]["groups"][ART]
        for history in ([], [a, b], [a, a, b], [a, b, c]):
            self.assertEqual(self.decide(history)["layout"], "sharded")

    def test_a_single_outlier_cannot_turn_a_small_request_into_a_large_one(self):
        decision = self.decide(
            [sample("a"), sample("b", images=31), sample("c", images=1000)]
        )
        self.assertEqual(decision["layout"], "serial")
        self.assertEqual(decision["estimates"]["images"], [31, None, None, None])
        self.assertEqual(
            self.decide([sample(s, images=700) for s in "abc"])["layout"], "sharded"
        )

    def test_small_work_can_include_a_host_but_not_two_apps(self):
        scope = deepcopy(SCOPE)
        scope.apps.add("Apps/First")
        history = [sample(s) for s in "abc"]
        self.assertEqual(
            ios_schedule.decide(scope, ASSIGNED, history, 40, 0)["layout"], "serial"
        )
        scope.apps.add("Apps/Second")
        self.assertEqual(
            ios_schedule.decide(scope, ASSIGNED, history, 40, 0)["layout"], "sharded"
        )

    def test_overlapping_workers_still_cost_money_behind_slow_web_tests(self):
        decision = self.decide([sample(s, other=600) for s in "abc"])
        alternatives = decision["options"]
        for layout, cost in alternatives.items():
            self.assertEqual(cost["prSeconds"] - ios_schedule.VERIFY[layout], 660)
        self.assertEqual(decision["layout"], "serial")
        self.assertLess(
            alternatives["serial"]["computeUSD"], alternatives["sharded"]["computeUSD"]
        )

    def test_the_cheaper_run_must_fit_both_wait_limits(self):
        def layout(serial, sharded):
            choice, _ = ios_schedule.choose(
                {
                    "serial": {"prSeconds": serial, "rangeUSD": [3, 3.5]},
                    "sharded": {"prSeconds": sharded, "rangeUSD": [4, 5]},
                }
            )
            return choice

        self.assertEqual(layout(780, 670), "serial")
        self.assertEqual(layout(820, 670), "sharded")
        self.assertEqual(layout(920, 850), "sharded")

    def test_parallel_shards_share_the_wait_and_never_pay_for_omitted_tests(self):
        second = IMAGE + "/Preview"
        selected = {**ASSIGNED, "snapshots-1": {second}}
        records = [sample(name) for name in "abc"]
        for record in records:
            workers = record["workers"]
            units = workers["units"]["groups"]
            units[UNIT]["seconds"] = 4
            units["UnrelatedTests"] = dict(seconds=200)
            workers["snapshots-1"] = deepcopy(workers["snapshots-0"])
            workers["snapshots-1"]["groups"] = {second: dict(seconds=9)}
        choice = ios_schedule.decide(SCOPE, selected, records, 50, 0)
        self.assertEqual(choice["estimates"]["units"], 4)
        self.assertEqual(choice["estimates"]["images"], [30, 9, None, None])
        queued = ios_schedule.decide(SCOPE, selected, records, 50, 60)
        for layout, option in choice["options"].items():
            later = queued["options"][layout]
            self.assertEqual(later["prSeconds"], option["prSeconds"] + 60)
            self.assertEqual(later["computeUSD"], option["computeUSD"])
        first = ios_schedule.decide(SCOPE, ASSIGNED, records, 50, 0)["options"][
            "sharded"
        ]
        both = choice["options"]["sharded"]
        self.assertEqual(first["iosSeconds"], both["iosSeconds"])
        self.assertLess(first["computeUSD"], both["computeUSD"])
