# Sharing the demo world across snapshots

A Locations snapshot can show California on a folded phone or on a tablet. Each image needs its own navigation and layout. Both can start with exactly the same travel history. Building that history took about a second each time, even when the only change was which device displayed it.

[PR #517](https://github.com/kyleve/Stuff/pull/517) let 44 images reuse one initialized demo world per test process. The two affected suites saved **42.478 seconds (27.7%)** in a matched local run. Three narrow windows still start from scratch. Reusing the world there moved the native tab bar down by about 33 pixels.

## Planning checkpoint

The user approved trying reuse in the MainTabs and Device Layout Lab image tests on November 17, 2026. This was a limited exception to the earlier decision to keep mutable fixtures separate. The only step, [share initialization and check the images](01-shared-world.md), is complete. It merged that day as [`e92bcb39a`](https://github.com/kyleve/Stuff/commit/e92bcb39a1595e33229e5b547f47fc2f39ea3abb). Both manual CI runs passed.

The December 2 documentation review checked the merge, the saved November results and the fixtures at `e7f6b738b`. No implementation remains here. The narrow layout problem and further timing work were recorded under [STU-121](https://linear.app/kve/issue/STU-121).

## Which images share a world?

The [adaptive preparation experiment](../2026-11-16-adaptive-snapshots/02-preparation-costs.md) found that a single caller still spent most of its preparation time building the world. The [fixture data work](../2026-11-17-snapshot-fixture-data/README.md) had already looked at cheaper inputs. Here we kept the standard scenario, fixed date and real setup path, and changed how often the tests called the builder.

A world includes a session, report, services and preferences. Even displaying Locations can [save the last day counts seen](../../Where/WhereUI/Sources/Primary/LocationCardsPresentationModel.swift). We therefore tried changing the capture order to see whether an earlier image could affect a later one. Both orders passed for the cases we kept. A test that edits a location or resets the demo still needs its own world.

| Capture | When #517 merged | At `e7f6b738b` |
| --- | ---: | ---: |
| Adaptive MainTabs using the shared world | 36 | 34 |
| Device Layout Lab using the shared world | 8 | 8 |
| **Total using the shared world** | **44** | **42** |
| Narrow MainTabs building fresh worlds | 3 | 3 |
| Other MainTabs images using their own fixtures | 22 | 22 |
| Separate tablet check using a fresh world | 1 | 1 |

The tablet check loads a fresh model before mounting it and compares the result with the ordinary cold-start reference. That extra capture explains why the original timing run covered 70 images and the reversed order covered 69.

[PR #521](https://github.com/kyleve/Stuff/pull/521) removed three right-to-left variants. [PR #588](https://github.com/kyleve/Stuff/pull/588) then added a selected location in outer portrait. That last case accounts for the difference between the 33 shared MainTabs cases listed in the [WhereUI README](../../Where/WhereUI/README.md) at the reviewed revision and the 34 in the [factory](../../Where/WhereUI/Sources/MainTabs.swift) and [references](../../Where/WhereUI/SnapshotTests/__Snapshots__/MainTabsSnapshotTests/). The November timings describe the original set.

## Outcome and constraints

**US-01.** A maintainer running several layouts wanted to pay for common demo data once per process and still trust each image on its own.

| ID | What [plan 01](01-shared-world.md) had to establish |
| --- | --- |
| R-01 | Limit reuse to compatible images in the two approved suites. Keep the three narrow starts fresh after the failed trial. |
| R-02 | Give each case independent presentation state. Check cancellation, retry and capture order. |
| R-03 | Keep the data, configurations, references, tolerances, settling policy and cold-start coverage. |
| R-04 | Measure preparation and capture time, review the change above [PR #516](https://github.com/kyleve/Stuff/pull/516) and run both manual CI checks. |
| X-01 | Keep interactive Flyover, mutation tests and lifecycle tests independent of the shared fixture. No smaller dataset, persistence shortcut, change to the world builder or renderer adjustment. |

## Evidence and questions

Both questions closed on November 17 after the trials and independent review.

- **Q-01. Where is reuse safe (R-01–R-03)?** The [narrow-window trial](01-shared-world.md#why-three-windows-still-start-fresh) ruled out sharing across all 47 candidates. Separate views and loading models passed the reference checks in both orders for the remaining 44. That evidence covers the tested interactions only.
- **Q-02. How much time did we save (R-04)?** The [matched runs](01-shared-world.md#what-the-matched-runs-measured) cut runner time by 41.177 seconds (24.9%). The full runs used different pixel diagnostics, so they cannot establish a full-suite speedup. We did not measure a CI saving.

## Plan review

The initial review at `9af57f369` traced ordinary providers, previews and tests to their own builders. It added cancellation and retry checks because the shared task can outlive any one caller. The reviewer inspected the design diagram in source. The design needed no new platform API.

Independent review against parent `2c24c3415` flagged the narrow regression. Two further trials reproduced it. Keeping fresh worlds there addressed the finding within the approved scope. The final review checked the fallback, capture inventory, timing limits and tested trees. It found no remaining defect in this change.

## Review and delivery

The branch `perf/snapshot-shared-world` started from #516 at `d366fd1cf` in [stack #513](https://github.com/kyleve/Stuff/stack/513). When #516 merged as `e07e95cee`, rebasing `ce78104d7` to `6e3ec2062` preserved the complete tested tree `034a8fc97630f57672500e4af2a01d077393718a`. Only these two plan documents changed between that implementation and the merge.

[GitHub Actions](https://github.com/kyleve/Stuff/actions/runs/44105664514) and [CircleCI](https://app.circleci.com/workflow/fa4418d3-71f7-4c01-b8b2-bcf4971e258f), including the [iOS snapshot job](https://app.circleci.com/workflow/fa4418d3-71f7-4c01-b8b2-bcf4971e258f/job/326462b3-d1a3-4da5-bf65-bfbb59c21400), succeeded on the published revision `445375f86`. Its tree matches the merge.
