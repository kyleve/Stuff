# Adopt and verify single-mount capture

**Status** — `complete`. [PR #541](https://github.com/kyleve/Stuff/pull/541) merged as `dd612e9c4`. This was the only step for [US-01 and R-01 through R-03](README.md#scope-and-evidence). It used the [prototype results](README.md#why-tests-opt-in) and had no prerequisite code merge.

## Summary

Remounting a measured view can repeat work, but a correctly sized view can still contain empty previews.

1. **Reuse the measured view for eligible captures.** The compact Flyover canvas first waits for all three visible previews.
2. **Keep standard capture available when reuse is unsafe.** The iPad Flyover list stays on that path.

## How a test chooses when to draw

The [Calendar test](../../Where/WhereUI/SnapshotTests/CalendarContentViewSnapshotTests.swift) chooses a mode per case. Simple components already allow immediate capture. A month with planned-stay hatching can use the view that went through measurement.

```swift
await assertSnapshots(of: MeasuredCalendarSnapshots.self, captureMode: { snapshotCase, _ in
    snapshotCase.settle == .immediate ? .immediateComponent : .afterMeasurement
})
```

The renderer checks the request for each view or comparison panel. For example, an annotated calendar still needs standard capture to draw the accessibility overlay. The diagram omits retries and cleanup.

```mermaid
flowchart TD
    Mode{Mode requested by the test}
    Mode -->|Standard| Normal[Use the standard renderer]
    Mode -->|After measurement| Measured{Can we keep the measured view?}
    Measured -->|Yes| Keep[Resize and check insets before drawing]
    Measured -->|No| Normal
    Mode -->|Immediate component| Fit{Can the component fit and draw directly?}
    Fit -->|Yes| Direct[Use the native component draw]
    Fit -->|No| Normal
    Keep --> PNG[Normalize the PNG]
    Direct --> PNG
    Normal --> PNG
    PNG --> Compare[Compare the view or panel as usual]
```

[Configured capture](../../Shared/SnapshotKitTesting/Sources/CaptureConfiguredSnapshot.swift) keeps each attempt under the existing capture lock and preserves retry and cancellation behavior. Timings record the path that produced the image. A request for a faster mode can still produce a standard capture.

- **`.afterMeasurement`** keeps the [measurement host](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) through the draw. Measurement still runs its readiness checks and hooks. Fixed viewports, annotated images, explicit minimum waits and final capture hooks use standard capture.
- **`.immediateComponent`** lets a [small view of known width](../../Shared/SnapshotKitTesting/Sources/ImmediateComponentCapture.swift) fit and draw directly when measurement and capture are both immediate. The renderer yields around sizing so SwiftUI tasks can run. If it cannot verify the fit or finish the draw, the standard renderer starts with a fresh controller.

## Execution

Independent review found two ways that layout could mislead the renderer. Both affected when it was safe to draw.

**A scroll view can report the same clipped height twice.** The [component regression](../../Shared/SnapshotKitTesting/Tests/ImmediateComponentCaptureTests.swift) puts 240 points of content behind a viewport that can report 60. General sizing measures the full scroll content and restores the top offset. The test checks the colors at both ends. The same suite checks that an eligible component appears once and gets the height set by its SwiftUI task.

**Resizing can change the safe area.** The first implementation waited for pixels to settle after every initial inset correction. Of the first 38 measured captures, 33 spent at least 200 milliseconds in that wait. The team stopped the run after 197 images to investigate.

On a live window scene, native controls can keep moving after a correction, so the renderer still waits there. A detached host can apply its synthetic insets during layout. It yields and checks again. Both paths wait if another correction is needed. The [hosted tests](../../Shared/SnapshotKitTesting/Tests/AsyncContentCaptureTests.swift) exercise both kinds of inset change, count attachments and check which cases fall back to standard capture.

## Result

The rollout had to shorten the full suite, cover all three trial groups and pass the existing comparisons without replacing references. These are the original local runs of `./test --snapshots --timings --review --record never` on the same iPhone 17 simulator running iOS 27.2. Both passed all 80 tests with zero capture retries.

| Elapsed time | Main `e19c63f77` | Candidate `259c5f496` |
| --- | ---: | ---: |
| Full test phase | 762.848 s | 646.973 s |
| Sum of capture timers | 698.99 s | 581.95 s |
| Time within capture spent waiting for final pixels to settle | 347.64 s | 225.73 s |

The test phase saved **115.875 seconds (15.2%)**. Almost all the gain came from drawing on the measurement host. The table groups both runs by the path taken on the candidate. Capture timers exclude work such as comparing the finished sheets.

| Candidate path | References | Native draws | Main | Candidate |
| --- | ---: | ---: | ---: | ---: |
| After measurement | 404 | 410 | 265.24 s | 149.79 s |
| Immediate component | 74 | 74 | 4.31 s | 2.90 s |
| Standard | 424 | 495 | 429.45 s | 429.26 s |
| **All** | **902** | **979** | **698.99 s** | **581.95 s** |

A sheet has a separate draw for each panel, and one reference was compared twice. Two independent audits matched all 979 timing rows by suite, test, configuration and panel. Each draw took the expected path and had the baseline pixel count. The [inventory](README.md#decisions-and-review) accounts for all three groups and the 25 newer files that stayed on standard capture.

All 20 Banner, 26 widget and 28 immediate calendar images matched the reference PNG bytes. Of the 404 measured images, 333 matched the decoded reference pixels exactly.

To separate new differences from existing ones, reviewers also compared each run's report against the same checked-in references. Only 40 measured images changed their review summaries. Each was within 2/255 per channel of its reference. Larger differences already present on main had identical metrics in both runs. All comparisons passed without changing thresholds or reference files.

The original verification also passed all 163 hosted tests with `./test --no-generate --skip-architecture --skip-host-tests SnapshotKitTestingTests --record never`. Architecture checks (`./test --architecture-only`), SwiftFormat and `./sync-agents --check` passed.

## What changed before merge

CI caught the compact iPhone Flyover canvas drawing before its three visible previews loaded. A temporary two-second loading delay reproduced the failure. The [fixture](../../Shared/Flyover/SnapshotTests/FlyoverSnapshotTests.swift) now waits for its own model's visible previews **before measurement**. That lets it keep the same view for the picture. The separate iPad list still uses standard capture.

[PR #541](https://github.com/kyleve/Stuff/pull/541) records that all five Flyover images passed with delayed and normal loading. The timing trace confirmed reuse of the compact view, and its comparison summary matched the main control. The final focused check at [`3fb6e316b`](https://github.com/kyleve/Stuff/commit/3fb6e316b122798baf406153220ba5d434528817) used the following command.

```sh
./test --only FlyoverSnapshotTests/FlyoverSnapshotTests --record never \
  --no-generate --skip-architecture --skip-host-tests --review --timings
```

That revision has the same Git tree as the merge. The full timing comparison used one local run per revision **before** the Flyover fix. CI splits the suite across workers, so its elapsed time can differ. The rollout is complete.
