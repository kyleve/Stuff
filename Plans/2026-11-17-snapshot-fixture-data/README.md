# Reusable snapshot data

A snapshot of a year report can start with 285 days of travel already laid out in memory. A snapshot of the running demo needs a store, a session and a report built from recorded trips. When we repeat either test at a different screen size, we can reuse some of its travel data. How much time does that actually save?

We kept the fixed report and its map points in memory because the factories could return those values directly. The demo still had to write every trip into a fresh store. Generating the trips took less than half a millisecond per world at the median. Eliminating that work would have saved only about **0.02 seconds across 39 worlds**. We left the demo builder alone.

## Planning checkpoint

After [sharing artwork](../2026-11-17-snapshot-artwork/README.md), the owner asked us to try both kinds of data reuse on November 17, 2026. We measured the [fixed reports](01-fixed-report-values.md) first and used the same instrumentation to investigate the [demo inputs](02-demo-seed-inputs.md). Both experiments are complete. [PR #516](https://github.com/kyleve/Stuff/pull/516) merged that day as [`e07e95cee`](https://github.com/kyleve/Stuff/commit/e07e95ceeed560fb2de44361ec527ea2f7dfc34b).

The December 2 review compared the merge, tests and later code at `e7f6b738b`. All measurements here come from the November runs. No work remains in this series. [STU-121](https://linear.app/kve/issue/STU-121) tracks the broader investigation.

## Outcome and requirements

**US-01.** A maintainer should be able to run snapshots faster and still trust that changing one test's preferences or history cannot affect the next test.

| ID | What the experiments had to preserve or establish | Plan |
| --- | --- | --- |
| R-01 | Reuse fixed days and locations while keeping dates and time zone behavior intact. | 01 |
| R-02 | Find out whether preparing demo trips once would help. Give every world fresh records, services, sessions, preferences and models. | 02 |
| R-03 | Time generation separately from writes and the work they trigger. Keep a change only if the saving justifies its cost. | Both |
| R-04 | Keep the same captures, content, references, tolerances and readiness rules. Remove the probes. | Both |
| R-05 | Review and publish above [PR #515](https://github.com/kyleve/Stuff/pull/515). Leave broader profiling with STU-121. | Both |

**X-01.** These experiments excluded sharing mutable worlds, stores, model containers or preferences. Reuse belonged in the existing debug fixtures. We ruled out a production singleton or general cache registry.

**X-02.** Each image still needed the full scenario and the same range of layouts. Writing directly to the store would skip work the app does after a journal change, so we kept the ordinary write path.

## Execution and questions

The initial review at `bc02a4595` traced who owns the calendar, record identities and mutable state. The following questions closed on November 17.

| Question | Evidence and decision |
| --- | --- |
| Q-01. What stays the same across calls? | The [report dates and points](01-fixed-report-values.md#why-the-calendar-stays-local) are fixed. The resolver reads the current time zone. Demo records also depend on the scenario, clock, calendar and destination device. |
| Q-02. How much work does report reuse avoid? | Time for [3,000 factory calls](01-fixed-report-values.md#what-the-factory-timers-measured) fell from 872.482 to 4.922 ms. The image runs did not establish a suite speedup. |
| Q-03. Does the demo need a way to reuse prepared inputs? | [Ten fresh worlds](02-demo-seed-inputs.md#how-much-could-reuse-save) showed that nearly all the cost would remain. We stopped before adding an API. |

## What changed later

The [earlier profile](../2026-11-16-adaptive-snapshots/02-preparation-costs.md) spent 24.776 seconds creating and seeding 39 demo scopes. Most of that work still had to happen even if the trips were ready. Two later changes addressed it directly.

- [Sharing a demo world](../2026-11-17-shared-snapshot-world/README.md) made a separately approved exception to X-01 for selected noninteractive images. Those tests can skip building most of the worlds altogether.
- [Batching journal writes](../2026-11-20-ios-test-performance/01-demo-journal-batch.md) reduced how often the app refreshes derived data when it does build a world.

The [fixed report](../../Where/WhereUI/Sources/Preview/PreviewSupport.swift) still initializes once per process. Neither later change introduced a demo input cache.

## Review and delivery

Independent review checked the raw timings, isolation, calendar construction, removal of probes and both image inventories. It found no actionable issue. The local runs used Xcode 27.2 and an iPhone 17 simulator on iOS 27.2.

The branch `perf/snapshot-fixture-data` moved with [stack #513](https://github.com/kyleve/Stuff/stack/513). The tree comparisons explain which results survived the rebases.

| Revisions | What matched |
| --- | --- |
| `2736e1a7f`, `bc02a4595`, `d3f012395` | Same parent tree for the earlier image run and the factory baseline before instrumentation. |
| `5808c576f`, `9005c92f0`, `ca81d0b7c` | Same tested tree, `f6f5b30a643ad4619ee1489c550dbf3d691bbd31`. The report change moved from `50a138520` to `15d174587`. The demo findings moved from `9005c92f0` to `ca81d0b7c`. |
| `d366fd1cf`, final head `2c24c3415`, merge `e07e95cee` | Identical trees. Only these three plan files changed after local verification. |

At the first handoff, CI was still running. On `d366fd1cf`, the [manual GitHub run](https://github.com/kyleve/Stuff/actions/runs/44094021024) passed and [CircleCI](https://app.circleci.com/workflow/d2cf18af-c583-4f79-9c5c-8719b7f19731) was cancelled. On the final head, both [GitHub Actions](https://github.com/kyleve/Stuff/actions/runs/44097829801) and [CircleCI](https://app.circleci.com/workflow/121f2298-65c2-4a92-856f-e3fbc59701a1) passed.
