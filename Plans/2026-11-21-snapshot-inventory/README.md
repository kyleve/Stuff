# Reuse the unit simulator for snapshot inventory validation

A snapshot suite can disappear from CI even when every worker reports success. Imagine Xcode builds a new suite but our source scanner misses it. Each worker runs only the suites on its list. Even the worker that picks up new suites gets its list from the same scanner. Nobody runs the missing tests, so nobody reports a failure.

We catch this by asking Xcode to list every suite in the compiled snapshot scheme and comparing the names with the source inventory. That check used to hold up every iOS test worker while the large Mac that built both schemes started a simulator. In [the installer fixture trial](../2026-11-21-installer-snapshot-fixture/README.md), it took longer than the work we had just saved by caching the fixture.

[PR #558](https://github.com/kyleve/Stuff/pull/558) moved the check to the unit worker. It already has both schemes and a running simulator. The [two measured runs](01-unit-worker.md#results) kept the same test coverage and saved about **580 compute credits each** on the check. Only runs that need compiled discovery benefit.

## Why the check runs after unit tests

**Q-01. Could we just combine the snapshot reports?** Closed. A worker's JUnit report tells us whether it ran its assignment. Combining those reports still leaves the blind spot above. We kept Xcode discovery independent of every shard filter, including the one for new suites.

**Q-02. Can the unit worker take over without losing results?** Closed. We traced the [CircleCI handoff](../../.circleci/continue.yml). The builder publishes both schemes together, and the unit simulator stays booted after testing. Exporting unit results first keeps them available if discovery fails. The required unit job still fails in that case and collects diagnostics.

The diagram shows the order in a successful full iOS run. The builder used to check the inventory before either branch could start. Only the unit branch now waits for discovery. Setup and failure handling are omitted.

```mermaid
flowchart TD
    B[Build and share both schemes] --> U[Run unit tests and export results]
    B --> S[Run each snapshot shard and verify its results]
    U --> G{Did inventory inputs change?}
    G -->|Yes| X[List all compiled suites on the unit simulator]
    X --> C[Compare names with the source inventory]
    G -->|No| D[Finish the unit job]
    C --> D
```

## What the trial had to prove

**US-01.** A CI maintainer wants a missing or unexpected suite to fail a required check while letting both test jobs start as soon as the build is available. [Step 01](01-unit-worker.md) covered the entire trial.

| ID | Acceptance condition |
| --- | --- |
| R-01 | Compare the full scheme when the project, snapshot Swift sources or the check itself changes. Reject differences in either direction. |
| R-02 | Release the builder after compilation. Reuse the unit worker's products and simulator, preserve its report and surface failures there. |
| R-03 | On a real affected PR, match test identities and outcomes. Price discovery on each machine and measure the whole workflow separately. |
| X-01 | Keep shard assignments, intake of new suites, reference images, test coverage and public test commands unchanged. |

## Checkpoint

The owner selected this investigation for [STU-347](https://linear.app/kve/issue/STU-347) after [PR #557](https://github.com/kyleve/Stuff/pull/557). The trial started independently from `327b3f58e` on `perf/snapshot-inventory-validation`. On November 21, 2026, independent review checked both scheme paths, result directories and failure ordering. It also recomputed the four baseline timings and how early the unit workers finished. The change merged as `151061e6a`.

The suite count has changed since the trial. For example, [PR #631](https://github.com/kyleve/Stuff/pull/631) assigned eight more suites to regular shards. The comparison reads the current inventory each time. The December 2 review confirmed the same worker and ordering at `e7f6b738b` and after the CI setup change in `4b3469c8e`. This series is complete.
