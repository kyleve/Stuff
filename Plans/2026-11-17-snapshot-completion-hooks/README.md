# Snapshot completion hooks

A full Calendar screenshot needs room for the whole year. If the renderer measures before Calendar has set up its months, it can choose a frame that cuts off the bottom. Waiting for the pixels to stop changing *after* choosing that frame cannot recover the missing rows.

The renderer used to watch for stable pixels twice, once before measuring and again before drawing. Calendar already knew when it had set up the months. Waiting for that event saved **22.025 seconds across 63 captures** in the November comparison. A separate experiment explained why a UIKit update callback could not do the same job for every screen.

## Planning checkpoint

The user asked whether completion hooks could shorten either wait and authorized one change if the images supported it. The [experiment and Calendar change](01-readiness-experiment.md) are complete. [PR #518](https://github.com/kyleve/Stuff/pull/518) merged as `161650d49` on November 17, 2026. No step remains here. [STU-121](https://linear.app/kve/issue/STU-121) covers the broader snapshot performance work.

The December 2 review checked the merge, the archived November measurements and the code and tests at `e7f6b738b`. Later changes reduced the number of full calendars and changed when the renderer draws. The November timings describe the original workload.

## Outcome and constraints

**US-01.** A maintainer should be able to tell which work a screenshot is waiting for and remove a delay when the screen can report that work directly.

| ID | What plan 01 had to establish |
| --- | --- |
| R-01 | Explain what each signal guarantees, which view produced it and what could still change afterward. |
| R-02 | Preserve capture identities, dimensions, references, tolerances and final pixel checks. A cancelled attempt must release its wait and leave the next attempt independent. |
| R-03 | Compare runs with the same diagnostics and keep the evidence even if a proposed hook proves unsuitable. |
| X-01 | Leave global minimum waits and native effects intact. Avoid private UIKit state and manually driving the run loop. Leave the owner's auto-merge on [PR #517](https://github.com/kyleve/Stuff/pull/517) undisturbed. |

## Evidence and questions

All three questions closed in plan 01 on November 17.

**Q-01. Can UIKit tell every capture when to proceed? (R-01)** No. In the [passive probe](01-readiness-experiment.md#what-uikit-could-report), 188 of 221 waits ran in windows detached from a scene. None received the callback. In the other 33, the callback described one update. Later work could still change the picture.

**Q-02. Which Calendar should the hook wait for? (R-01, R-02)** The one mounted in the current hosting controller. A retry can reuse the same SwiftUI view value in a new controller. The [corrected implementation](01-readiness-experiment.md#reviewed-correction-own-readiness-at-mounting) gives each mount its own presentation and observes the year on that instance. A forced retry exercises the mistake the first image run missed.

**Q-03. Was the change worth keeping? (R-03)** Yes. Including the time spent in the hook, measurement fell from 32.230 to 10.345 seconds. Total capture work fell from 75.626 to 53.601 seconds (29.1%). The [matched comparison](01-readiness-experiment.md#validation-and-outcome) kept the dimensions and reproduced the same small pixel differences from the references.

## Which hook belongs where?

At the time of the experiment, the general pixel check compared samples to a fixed image, required 120 ms of stability and waited at least 250 ms. Some native controls needed longer. A [previous experiment](../../Shared/SnapshotKitTesting/Guidance/experiments.md) that checked the run loop, layout and animation keys had already called eight loaded screens ready too soon.

The renderer offered three places to wait for specific work. The choice depends on what would go wrong if the work finished late.

| Hook | When it runs | Example |
| --- | --- | --- |
| `onReadyToMeasure` | While the view is mounted, before deciding its size | Wait for Calendar to set up the content that determines its height. |
| `prepareForCapture` | After sizing and layout, before checking the final pixels | Finish artwork that fits in space already reserved for it. |
| `onReadyToSnapshot` | After the initial pixel check | Focus a field that needs the settled view. The renderer checks the effects again. |

## What still uses the Calendar hook?

At `e7f6b738b`, [Calendar's image cases](../../Where/WhereUI/Sources/Primary/CalendarContentView.swift) still wait for the mounted presentation in `FullYear` and the year overviews. The task that sets the year now lives in [CalendarScrollView](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift). The [debug wrapper](../../Where/WhereUI/Sources/Primary/CalendarSnapshotCases.swift) still owns the handoff to measurement.

Three later decisions explain why a run today looks different.

1. [PR #521](https://github.com/kyleve/Stuff/pull/521) narrowed most detail images to [one month](../2026-11-17-snapshot-reviewability/02-calendar-months.md). Those fixtures build the month synchronously and have no mounted year to await. Full-screen scenario previews and Flyover kept their broader subjects.
2. [PR #535](https://github.com/kyleve/Stuff/pull/535) let [verified components](../2026-11-18-settlement-clocks/README.md) draw immediately. Months with planned-stay hatching kept their declared settled policy.
3. [PR #541](https://github.com/kyleve/Stuff/pull/541) let tests [draw on the same host used for measurement](../2026-11-18-production-snapshot-capture/README.md).

The [Calendar image test](../../Where/WhereUI/SnapshotTests/CalendarContentViewSnapshotTests.swift) now requests `.immediateComponent` for immediate cases and `.afterMeasurement` for the rest. Where eligible, the [renderer](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) can reuse the measured view and skip another sampled wait. It still runs the measurement hook where declared. Fixed frames and accessibility annotations, for example, cannot reuse the measurement wrapper.

## Execution order and review

There was one step. [Plan 01](01-readiness-experiment.md) tested the general callback first, then tried Calendar because the screen already exposed the event needed for sizing. The [next investigation](../2026-11-17-shell-snapshot-readiness/README.md) applied the same question to Elsewhere and MainTabs.

## Research and review evidence

Review at `445375f86` checked the renderer, Calendar task, fixture isolation and Xcode 27.2 headers. Apple's [update phase](https://developer.apple.com/documentation/uikit/uiupdateactionphase/afterupdatecomplete) describes a single update. Swift [Observations](https://developer.apple.com/documentation/observation/observations) lets a caller follow changes to a particular observable value. Calendar supplied the meaning of that value.

Independent review caught the retry bug and checked the corrected source, cancellation tests and raw comparisons. No finding remained. The original branch `perf/snapshot-completion-hooks` followed #517 in [stack #519](https://github.com/kyleve/Stuff/stack/519), continuing the work from stack #513. The merge has the same implementation and tests as `cde3fb37c` and the same full tree as the final branch revision `49712814b`.
