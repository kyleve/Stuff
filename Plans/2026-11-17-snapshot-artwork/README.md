# Shared snapshot artwork

A welcome card draws New York twice. It needs a detailed outline for the watermark and a much simpler one for the tiny shapes around the border. Another snapshot can reuse both paths. Yet each fixture could build them again, and the renderer waited for the card to stop changing *before* it ran the fixture's artwork callback. Then it waited again.

[PR #515](https://github.com/kyleve/Stuff/pull/515) shared the paths and moved that request earlier. We measured the changes separately. Sharing paths alone showed no speedup. With the earlier request, **the same 63 captures took about 37 seconds instead of 66**, a 43.1% reduction in two runs.

## Planning checkpoint

Both steps are complete. The user asked to reuse immutable artwork and avoid unnecessary waits after [the adaptive snapshot work](../2026-11-16-adaptive-snapshots/README.md). The changes merged on November 17, 2026, as [`ef24487d8`](https://github.com/kyleve/Stuff/commit/ef24487d818fdae92102555f63cbb709e3fc9d3f). No implementation or CI check remains in this series.

The December 2 review compared the merge with the code, tests and image references at `e7f6b738b`. The timings are from November. [STU-121](https://linear.app/kve/issue/STU-121) covers the wider performance investigation.

## Context and decisions

RegionKit already remembered decoded outlines. Where still had to simplify each outline for its display size and project it into a SwiftUI path. A path depends only on the region and resolution. A view's decision to show it depends on which request is still current. That distinction let fixtures reuse the expensive drawing data while keeping cancellation and updates with the views.

An earlier full profile found 26.342 seconds in artwork callbacks across five groups. That timer included the second wait for the view to settle. We estimated that moving the work could save 20–25 seconds. We needed separate runs to see how much time either change actually saved.

## Execution order and questions

1. [Share the path cache](01-shared-cache.md). Keep the old callback order and check which cache the mounted views actually receive.
2. [Prepare artwork earlier](02-preparation-hooks.md). Keep the cache, move six callbacks, repeat the comparison and check the full suite.

All three questions closed on November 17.

| ID | Question | Evidence and decision |
| --- | --- | --- |
| Q-01 | Can fixtures reuse paths without coupling their views? | The user approved sharing geometry. Hosted tests showed that separately supplied models can still update independently. |
| Q-02 | Which change saves time? | The baseline took 65.589 s. Sharing alone took 66.223 s. Moving preparation as well took 37.346 s and 37.319 s. |
| Q-03 | Would a warm cache or earlier load change the images? | Sizes and all 22 focused diagnostics matched. The full suite passed the existing comparisons for 938 captures. |

## Outcome and requirements

**US-01.** A maintainer should get the same feedback on the same artwork sooner, even when many cases draw the same region.

| ID | What the change had to do | Plan |
| --- | --- | --- |
| R-01 | Reuse paths by region and resolution within each snapshot process. Load them on demand. | 01 |
| R-02 | Preserve ownership of reports, fixture worlds, navigation and artwork models. Keep cancellation and tests that need an empty cache. | 01, 02 |
| R-03 | Prepare decorations before settling when they cannot change height. Keep minimum waits, timeouts, pixel checks and accessibility passes. | 02 |
| R-04 | Keep cases, capture identities, dimensions, references and tolerances. | 01, 02 |
| R-05 | Measure the changes separately and publish above [PR #514](https://github.com/kyleve/Stuff/pull/514). | 01, 02 |

**X-01.** This work ruled out a production singleton, loading the whole catalog, changing geometry algorithms or sharing any more mutable fixture state.

**X-02.** It also ruled out shorter minimum waits, new measurement policies, recording references or changing the renderer for everyone.

## Plan review

The November 17 review started from `c5cd82626`. It checked the cache key, what can happen while the actor waits for geometry, and how cancellation prevents stale updates. It also identified a risk in the order of SwiftUI modifiers. A nested Broadway root could silently replace the injected cache. That is why plan 01 tests mounted views.

Independent review through `78de9918c` checked the two changes separately, the focused logs and the full inventory. It caught a Swift 6 warning in a test helper and narrowed the claim about model independence. Both corrections are recorded in [plan 01](01-shared-cache.md). No source finding remained.

## Review and delivery

The branch `perf/snapshot-artwork-cache` followed #514 in [stack #513](https://github.com/kyleve/Stuff/stack/513). On the first published revision, `2736e1a7f`, [GitHub Actions](https://github.com/kyleve/Stuff/actions/runs/44084021756) passed. GitHub recorded errors for three jobs in the [initial CircleCI run](https://app.circleci.com/workflow/2f5a0a2d-23da-4756-a5d7-c93a641832be).

Both [GitHub Actions](https://github.com/kyleve/Stuff/actions/runs/44095170400) and [CircleCI](https://app.circleci.com/workflow/0f16bd8b-9004-4de4-9d72-fc9c50772288) passed on the final PR revision, `e00362818`. The two published revisions and the merge have the same Git tree, `86e70b572`.

## What still applies

At `e7f6b738b`, the shared cache and all six early callbacks remain. The forecast [summary](../../Where/WhereUI/Sources/Forecasting/LocationForecastSummary.swift) and [panel](../../Where/WhereUI/Sources/Forecasting/LocationForecastPanel.swift) still create an artwork model outside the closure that builds each theme. That existing isolation question belongs to [STU-114](https://linear.app/kve/issue/STU-114/isolate-models-captured-outside-snapshot-builders).

The inputs have changed. [PR #563](https://github.com/kyleve/Stuff/pull/563) introduced display outlines and cached projections by region. [PR #625](https://github.com/kyleve/Stuff/pull/625) added a helper to load selected paths ahead of time. The [Locations background](../../Where/WhereUI/Sources/Primary/LocationsBackground.swift) now uses it for small silhouettes. [PR #624](https://github.com/kyleve/Stuff/pull/624) changed the welcome card itself.

The five suites have the same 41 reference filenames at the merge and at the reviewed revision, but 25 files differ. Some references combine separately captured theme panels, which is why the November profile counted 63 captures. Use a fresh baseline to measure another change.
