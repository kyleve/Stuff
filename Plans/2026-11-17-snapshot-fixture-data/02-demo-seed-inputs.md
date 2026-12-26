# 02 — Try reusable demo seed inputs

Status: complete. There was no implementation dependency on [plan 01](01-fixed-report-values.md). We used its two measurement runs to answer Q-03 under [R-02 through R-05 and both exclusions](README.md#outcome-and-requirements).

## Summary

Rebuilding the same travel script for each demo looked like a possible source of slow snapshots.

1. **Keep generating fresh inputs for each world.** Eliminating script generation entirely would save at most about 0.02 seconds across 39 builds.
2. **Preserve separate records and device identities without adding another way to seed the app.**

## What a second world can share

Two demo worlds can tell exactly the same travel story. Each still needs its own records. For example, a GPS fix has a new identity and belongs to the device that recorded it in that world. We considered keeping just the coordinates, times and manual history so each new world could replay the same trips.

## What could a prepared script skip?

In the [November builder](https://github.com/kyleve/Stuff/blob/e07e95ceeed560fb2de44361ec527ea2f7dfc34b/Where/WhereCore/Sources/Demo/DemoDataBuilder.swift), `makeScript()` chose the trips, created samples and described which gaps to fill and which recorded days to correct. The builder then marked each sample with the destination device, imported GPS in bulk and submitted each manual change separately. Those journal calls also refreshed data derived from the history.

We allowed at most one design for reusing the script. The debug fixture would keep the scenario, reference date and calendar together so a caller could not accidentally replay a different year. Each use would still need fresh IDs, the correct device and all the usual journal work. Ordinary demo callers would keep generating their own inputs.

Before adding an API, we timed the entire script, including ID creation. Even perfect reuse could save less than that, since some of the work must run again. We agreed to stop if that upper bound was too small to justify the extra ownership rules.

## How much could reuse save?

Two simulator processes each built five fresh worlds in sequence. The probe separated script generation from store and service setup, journal calls, log store creation, session startup and report activation.

| November measurement | First process | Second process |
| --- | ---: | ---: |
| Median time to build one world | 0.936 s | 0.922 s |
| Median time to generate its script | 0.439 ms | 0.466 ms |
| Script generation across five worlds | 2.275 ms | 2.432 ms |
| Estimated ceiling across 39 worlds | 17.748 ms | 18.970 ms |

The last row scales each process's mean generation time to the [39 fresh worlds in the earlier investigation](../2026-11-16-adaptive-snapshots/02-preparation-costs.md). Independent review recomputed it from the two raw logs of 66 rows each. The displayed totals are rounded. The estimate assumes generation becomes free, including the first call, and ignores lookup cost.

**We stopped without building the proposed API.** Saving at most about 0.02 seconds in that scenario gave us little reason to introduce another way to seed the app. The decision would be worth revisiting if generating a different scenario became appreciably more expensive.

## Where did the time go?

Across five worlds in the first process, writing corrections alone took 602 ms. Generating all five scripts took 2.275 ms. Creating a store typically took about 3 ms per world after the first cold start.

| Selected work across five worlds | Total |
| --- | ---: |
| Import GPS and reconcile | 1.289 s |
| Write manual backfills and reconcile | 0.913 s |
| Write corrections and reconcile | 0.602 s |
| Start sessions | 1.265 s |
| Activate reports | 0.644 s |

The team left those costs with [STU-121](https://linear.app/kve/issue/STU-121) at handoff. The table describes the separate writes in November. Applying those numbers to today's builder would overstate how many times it refreshes data.

[PR #549](https://github.com/kyleve/Stuff/pull/549) later [combined the day writes](../2026-11-20-ios-test-performance/01-demo-journal-batch.md). At `e7f6b738b`, [DemoDataBuilder](../../Where/WhereCore/Sources/Demo/DemoDataBuilder.swift) still generates a script for each seed. [DayJournal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) now records device attribution, writes the samples and manual days together, then reconciles once. [WhereServicesTests](../../Where/WhereCore/Tests/WhereServicesTests.swift) checks that only the completed year is published and a failed correction rolls back the day writes.

A separate [snapshot fixture](../2026-11-17-shared-snapshot-world/README.md) lets selected images reuse an initialized world. This also changes how often the builder runs.

## Checks on the code we kept

[PR #516](https://github.com/kyleve/Stuff/pull/516) left Core and world construction unchanged. A prepared script would have needed tests across separate stores for equivalent reports and issues, correct device attribution and fresh IDs. We dropped that design, so the additional checks planned for it in `DemoDataBuilderTests`, `WhereFlyoverWorldTests` and `DemoModeTests` did not apply. The existing [builder tests](../../Where/WhereCore/Tests/DemoDataBuilderTests.swift) cover dates across the year and configured issue categories.

After removing the probes, we checked the retained report change with the [33 unit tests and 63 focused images](01-fixed-report-values.md#did-the-same-images-still-pass), then ran the full WhereUI image bundle.

```sh
./test --no-generate --skip-host-tests --only WhereUISnapshotTests --timings --record never
```

All **67 tests in 62 suites** passed without retries. All 801 captures met the existing reference tolerances. Names, sizing, 4,414,294,494 pixels and 902 tiles matched the parent inventory. Those assertions allow differences within tolerance, so they cannot prove pixel equality.

Captures took 677.761 seconds and the runner took 732.243 seconds. The single earlier parent run spent 677.170 seconds in capture. We used this comparison to check coverage. It gives no reliable estimate of a speed change.

Architecture checks, `./swiftformat --lint`, `./sf-symbols --lint` and `git diff --check` passed. The first structured probe invocation covered the host checks, including the backup upgrader. Later runs skipped them. Project generation inputs stayed unchanged.

## Resume point

Complete. Independent review checked that the timer enclosed the whole script and that no probe or alternate seeding path remained. The [delivery record](README.md#review-and-delivery) links the merged findings and final CI results.
