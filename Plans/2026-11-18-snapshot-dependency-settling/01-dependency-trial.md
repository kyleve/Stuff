# Test the current snapshot releases

Status: complete. This was the first step for [R-01, R-02 and X-01](README.md#scope-and-questions). The [annotation refresh](02-annotation-refresh.md) records the versions that ultimately merged.

## Summary

New snapshot packages might reduce test time without changing when a view is safe to capture.

1. **Keep the existing waits.** The measured difference fell within the variation between control runs.
2. **Fix misplaced accessibility markers on tall screens.** Day Relabel exposed the benefit that the timing sample missed.

## Which part of a capture could get faster?

A faster test can mean several things. The view might become ready sooner, the accessibility parser might spend less time labeling it, or the comparison might finish faster. Only the first would let us take the picture earlier. We checked which stage each package could affect, then timed the waits separately.

## Upstream and local ownership

[SnapshotKitTesting](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) owns the order of operations. When a view needs sizing, we can wait for it to settle before measuring. The ordinary capture then waits at the final size. Our [UIKit loop](../../Shared/SnapshotKitTesting/Sources/SnapshotRenderingSupport.swift) lays out the view, draws it and checks for stable pixels. Its default minimum wait is 250 ms.

The two packages enter later in that sequence.

- Our [accessibility wrapper](../../Shared/SnapshotKitTesting/Sources/AccessibilitySnapshotViewController.swift) calls Cash App's parser after content settles. A fixture with a raised minimum can also get a preliminary parse and a separate preparation wait. [AccessibilitySnapshot 0.12.1](https://github.com/cashapp/AccessibilitySnapshot/pull/357) restores the view hierarchy after tiled drawing, which applies when either dimension exceeds 2,000 points. [The 0.13 series](https://github.com/cashapp/AccessibilitySnapshot/compare/0.12.0...0.13.1) also moves the numbered badges and resizes the legend.
- Our [reference assertion](../../Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift) gives Point-Free a finished image to compare or record. [Changes from 1.19.3 to 1.19.7](https://github.com/pointfreeco/swift-snapshot-testing/compare/1.19.3...1.19.7) cover recording API deprecations, diagnostics, watchOS compilation and perceptual comparison on macOS 27.

Neither package added a signal that our waits could use. We still measured the actual calls in case the cost of rendering changed.

## Compatibility evidence

We ran Settings, Developer Overlay, Planning Region Picker and the Installer Update Failure Card serially on the same iPhone 17 simulator running iOS 27.2. These exercise content sizing, native chrome, delayed content, annotations and a small component. Each run used `--timings --review --record never`. Xcode's build logs confirmed the versions.

| swift-snapshot-testing | AccessibilitySnapshot | Result against the original references |
| --- | --- | --- |
| 1.19.3 | 0.12.0 | The original pair provided the control. |
| 1.19.7 | 0.13.1 | The latest stable pair on November 18 changed all five annotated images. The other 36 matched byte for byte. |
| 1.19.7 | 0.12.1 | All 41 images matched byte for byte. We used this pair for the repeat timings. |

The failed assertions with 0.13.1 made sense on inspection. For example, the Installer card numbers moved from the left edges of controls to the right. Settings and Planning Region Picker changed too. We excluded this run from the speed comparison even though it recorded all 79 waits. Accepting those new images would have changed what the test compared.

## Timing result

We used the per-call tracing at [`e479fa140`](https://github.com/kyleve/Stuff/commit/e479fa140eeb3c543697ffce2aa2fbc9f6cb0666) from [PR 524](https://github.com/kyleve/Stuff/pull/524). That PR closed without merging. The dependency update went directly to `main` in a separate PR.

Every run below passed with the same 41 captures, 42 tiles and 213,850,962 pixels. All 38 measurement waits and 41 final content waits reached stability. We ran the original pair again at the end to see how much timings could vary with the same packages.

| Run, in order | Measurement wait | Content wait | Total wait | Suite bodies | Test phase |
| --- | ---: | ---: | ---: | ---: | ---: |
| Original, first | 11.381 s | 11.828 s | 23.209 s | 31.294 s | 44.647 s |
| Maintenance, first | 11.272 s | 11.663 s | 22.934 s | 30.788 s | 46.512 s |
| Maintenance, second | 11.371 s | 11.599 s | 22.970 s | 30.728 s | 46.100 s |
| Original, second | 11.272 s | 11.646 s | 22.918 s | 30.763 s | 44.009 s |

The maintenance pair averaged **0.111 seconds less waiting** across 41 captures. The two controls alone differed by **0.291 seconds**. Both maintenance runs fit inside that spread.

The four Swift Testing suite bodies together averaged 0.271 seconds less on the maintenance pair. Including both bundle launches and Xcode result handling, the test phase averaged 1.978 seconds longer. These runs give no reliable evidence of a speedup.

## Why we kept the update

Day Relabel exposed a bug outside those four suites. Its 3,426-point view crossed the tiling threshold. The ordinary image looked right, but the old annotation crowded the accessibility highlights at the origin. With the hierarchy restored after drawing, the markers lined up with their controls.

That correction changed 11,116,006 of 22,737,852 pixels in one annotation. The seven other Day Relabel images matched. Two independent attempts produced identical failure attachments. A separate `--record failed` run replaced only that LFS image, and its decoded pixels matched the first capture.

## Delivery checks

The [maintenance revision](https://github.com/kyleve/Stuff/commit/3d6b03b876a47283c948b2ea1d858aa112f9d20e) started from `main` at `1678df612`. SwiftPM changed just the two package pins. The regenerated attribution report changed the same two development-tool credits. Both Xcode builds resolved 1.19.7 and 0.12.1.

| Check at that revision | Recorded result |
| --- | --- |
| `./test --only SnapshotKitTestingTests` | All 159 tests in 29 suites passed with seven expected issues. Architecture and host checks passed. |
| `./test --no-generate --skip-architecture --skip-host-tests --snapshots --review --timings --record never` | All 80 tests and 979 captures passed in 768.419 seconds with zero retries. All eight Day Relabel images matched byte for byte. |
| `./attribution --check`, `./swiftformat --lint Package.swift`, `git diff --check` | All passed. |

Across the full run, 171 comparisons differed in encoded PNG bytes. Of those, 131 also differed in pixels within the existing tolerances. This wider check mattered because the 41 trial images alone had missed the tiled rendering bug.

The maintenance revision was an intermediate result. [PR 539](https://github.com/kyleve/Stuff/pull/539) ultimately moved straight from 0.12.0 to 0.13.1 on `main` after the user reviewed the new annotations.
