# 01. Publish the completed demo dataset once

Status: complete. [PR 549](https://github.com/kyleve/Stuff/pull/549) merged as `88e17d8fb` ([STU-203](https://linear.app/kve/issue/STU-203)). The [original plan](https://github.com/kyleve/Stuff/blob/26745d86c/Plans/2026-11-20-ios-test-performance/01-demo-journal-batch.md) was reviewed against `798c61cc4` on November 20. It could land independently of [Calendar zoom](02-calendar-zoom-layout.md).

## Summary

Demo setup rebuilt the widget’s year after every correction, exposing unfinished travel history.

1. **Publish the completed year once.** The final days, authors and audit records stay the same.
2. **Roll back the day writes if a correction fails.** The widget receives nothing from the failed batch.

## How an intermediate result could reach the widget

When Where opens a demo, it can first put someone in New York from a GPS sample and then correct that same day to California. The widget used to rebuild the year's history after importing the samples and again after each manual entry. Nobody opening the finished demo needed the intermediate versions.

## Which writes belong together?

The goal was to open demo mode and run its fixtures faster while preserving the same days, device attribution, audit records and final widget (US-01, R-01). The GPS import already used a batch. The repeated work came from sending the subsequent manual entries through individual journal calls.

[DemoDataBuilder](../../Where/WhereCore/Sources/Demo/DemoDataBuilder.swift) still sets the primary regions first, outside the day transaction. It then sends the whole script to [DayJournal](../../Where/WhereCore/Sources/Journal/DayJournal.swift). Order matters. Backfills add regions to what GPS found. Corrections replace the day's reported regions while retaining the underlying samples.

```mermaid
flowchart TD
    Seed[DemoDataBuilder sets primary regions] --> Journal[DayJournal receives the script]
    Journal --> Write[Write GPS, backfills and corrections in one transaction]
    Write -->|Commit succeeds| Refresh[Reconcile issues and publish the finished widget once]
    Write -->|A write fails| Rollback[Roll back day data and skip publication]
```

The store ties this transaction to the current generation. The journal waits for it to commit before refreshing derived data. This left the persistence format and individual write paths intact, and tests continued to use production services (X-01).

Device attribution changed owners later. In PR 549 the builder stamped GPS samples before calling the journal. [PR 573](https://github.com/kyleve/Stuff/pull/573) moved that responsibility into the journal. [PR 577](https://github.com/kyleve/Stuff/pull/577) also records the device that changed a manual day. Both kept the single commit and refresh.

## How much work disappeared?

In the initial local survey, 12 demo tests seeded 51 stores in 30.194 seconds. The 233 widget publications took 16.26 seconds. A separate Time Profiler capture found 4.672 seconds of sample weight in polygon containment under widget publication. That overlap helps explain the cost of rebuilding history.

The matched comparison below ran without profiling on the same iPhone 17 simulator, iOS 27.2 and Xcode 27.2. The isolated suite saved **15.745 seconds (48.4%)**. Two further runs with batching took 16.824 and 18.146 seconds.

| Local measurement | Separate manual writes | One batch |
| --- | ---: | ---: |
| All 12 demo tests | 32.510 s | 16.765 s |
| Issue test, 16 category combinations on each of two dates | 18.772 s | 9.678 s |
| Widget publications across 51 seeds | 233 | 51 |
| Time inside those publications | 17.455 s | 2.510 s |

## What protected the stored data?

[WhereServicesTests](../../Where/WhereCore/Tests/WhereServicesTests.swift) compares the sole published snapshot with the completed year. It also forces a correction to fail after earlier writes. No samples or manual days survive and nothing reaches the widget. On the original code those tests caught intermediate publications and partial writes.

Independent review identified a gap. A correct report could still hide an incorrect audit trail. [DemoDataBuilderTests](../../Where/WhereCore/Tests/DemoDataBuilderTests.swift) now checks the timestamp, note and location of every manual entry, alongside the report and issue combinations. The final standalone runs included those assertions.

The implementation was recorded at `1d1183c66`. The following selection passed 96 tests, along with the wrapper's architecture and host checks. SwiftFormat lint and diff checks passed.

```sh
./test --no-generate \
  --only WhereCoreTests/DemoDataBuilderTests \
  --only WhereCoreTests/DayJournalTests \
  --only WhereCoreTests/WhereServicesTests \
  --only WhereCoreTests/WidgetSnapshotPublisherTests
```
