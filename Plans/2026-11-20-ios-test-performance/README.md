# Reduce ordinary iOS test runtime

After the [snapshot performance work](../2026-11-18-snapshot-performance/README.md), developers could still spend a minute waiting for the ordinary iOS tests after the image comparisons finished. Two expensive tests did useful work. One zoomed a real Calendar through changes in width and motion settings. The other built demo years with every combination of data issues. We wanted the same failures to surface sooner.

Three passing CI runs put Calendar zoom first at 63–71 seconds and the demo issue test second at 24–25 seconds. In the [last of those runs](https://app.circleci.com/workflow/75b4d836-dd45-4a9b-87e3-86222eb101bc/job/3cd2c380-3c96-4784-8b45-627847f44c65), the unit worker consumed 1,792 credits. We started by looking for work the app repeated during those tests. A second survey found two cheaper ways to set up tests, and a final trial measured how much time went into launching separate test hosts.

## What merged

| Change | Measured result at the time | Delivery |
| --- | --- | --- |
| [01. Publish the finished demo year once](01-demo-journal-batch.md) | The local demo suite took 15.745 seconds less. | [PR 549](https://github.com/kyleve/Stuff/pull/549) · [STU-203](https://linear.app/kve/issue/STU-203) |
| [02. Keep each month mounted through zoom](02-calendar-zoom-layout.md) | The existing local Calendar suite saved 3.103 seconds on average. | [PR 548](https://github.com/kyleve/Stuff/pull/548) · [STU-338](https://linear.app/kve/issue/STU-338) |
| [03. Read native insets after layout](03-native-insets.md) | The local geometry test saved 7.307 seconds across twelve configurations. | [PR 552](https://github.com/kyleve/Stuff/pull/552) · [STU-339](https://linear.app/kve/issue/STU-339) |
| [04. Give demo lifecycle tests a January clock](04-demo-fixture-clock.md) | Eleven local cases saved a combined 8.375 seconds against a November clock. | [PR 553](https://github.com/kyleve/Stuff/pull/553) · [STU-340](https://linear.app/kve/issue/STU-340) |
| [05. Share one host across twelve libraries](05-group-library-test-host.md) | The CI unit test phase finished 58.042 seconds sooner. The full workflow cost 279 more credits in that pair. | [PR 554](https://github.com/kyleve/Stuff/pull/554) · [STU-342](https://linear.app/kve/issue/STU-342) |

These comparisons answer different questions. The CI worker also runs the local cases, so adding those savings together would count some work twice. The last comparison also included an extra inventory check on the builder. A [later experiment](../2026-11-21-snapshot-inventory/README.md) moved that check to the unit worker.

## Evidence and decisions

On November 20 the owner chose separate experiments for the two profile findings. We reviewed both plans against `798c61cc4` and ran all 22 tests locally on the same source tree. They passed. The implementation agents could work and land independently on `perf/demo-journal-batch` and `perf/calendar-zoom-layout`. The primary agent coordinated independent review and publication.

Both experiments kept CI scheduling, worker counts and parallelism fixed. Time Profiler suggested where to look. The decision to keep each change depended on correctness checks and elapsed time in comparable runs without profiling.

**Q-01 (closed). Why change the demo writer?** Each manual entry caused the widget to rebuild a history that the next entry would change again. We wanted faster demo setup (US-01, R-01) while preserving the data and its audit history (X-01). [Plan 01](01-demo-journal-batch.md) verified that each entry retained its own audit record and that a failed correction left no partial day data.

**Q-02 (closed). Where did Calendar spend its time?** SwiftUI layout appeared much more often in the trace than the test's element searches. We wanted faster zoom (US-02, R-02) while keeping the real interactions and images intact (X-02). The trace gave us a reason to look inside the renderer. The first drawing change shifted a visible pattern. [Plan 02](02-calendar-zoom-layout.md) explains why retaining the source months worked better.

## Planning checkpoint

The owner added the independent native inset and demo clock changes on November 20 after reviewing the remaining tests. The clock comparison includes the journal change in both versions. On November 21 the owner selected the shared host trial on top of the first four merges.

All five plans are complete. The December 2 documentation review traced the merges, source and regression tests through `e7f6b738b`. The numbers above come from the original runs. No implementation step remains. Estimating recurring whole-workflow savings from grouping alone would require another matched comparison.
