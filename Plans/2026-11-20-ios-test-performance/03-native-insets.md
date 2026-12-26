# 03. Capture the native safe-area test immediately

Status: complete. [PR 552](https://github.com/kyleve/Stuff/pull/552) merged independently as `299b73b27` ([STU-339](https://linear.app/kve/issue/STU-339)). Independent review compared `62911f814` with `9dd17d9b5` and traced containment, inset adjustment, the readiness callback and teardown.

## Summary

A safe-area test spent about seven seconds waiting for pixels in an image it discarded.

1. **Check the child’s insets as soon as layout applies them.** The test can skip waiting for stable pixels.
2. **Keep checking for stable geometry over successive frames in the navigation bar test.**

## Why immediate capture is sufficient here

The [renderer](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) can wait for content to settle before and after a readiness callback. The second wait gives a callback that changes the view time to affect the image. Here the callback only reads geometry from a plain, mounted child controller. Neither wait contributes evidence.

[SnapshotImageRenderingTests](../../Shared/SnapshotKitTesting/Tests/SnapshotImageRenderingTests.swift) now passes `.immediate` in `fixedViewportPropagatesInsetsToNativeChildren`. It still checks the child's insets while mounted, then checks that the host regained its original frame and detached from both its parent and superview.

The faster test still covers all twelve configurations (US-03, R-03). The test requests zero or asymmetric insets with the host unattached, attached as a child controller or attached by view alone. Each of those six cases runs in both compact and regular horizontal size classes.

X-03 kept production rendering and image references unchanged. The neighboring navigation-bar test still waits for stable geometry at both accessibility settings. Its assertion depends on what happens over successive frames.

## Timing evidence

The [CI baseline](https://app.circleci.com/workflow/865a46d1-c504-4ec7-9956-50af96876b4b/job/8c138db7-cde0-41c7-8b4b-28b79719cf1a) spent 8.410 seconds on the inset test. Locally, two runs with settling bracketed two runs with immediate capture on one iPhone 17 simulator running iOS 27.2. All four unprofiled runs passed the same 90 selected tests.

| Inset test, all twelve configurations | Two local runs | Mean |
| --- | ---: | ---: |
| Wait for visual stability | 8.086, 7.952 s | 8.019 s |
| Capture after layout | 0.726, 0.698 s | 0.712 s |

The mean saving was **7.307 seconds** per run.

At review, a fresh simulator of the same configuration passed all five rendering tests in 13.143 seconds with `./test --skip-architecture --only SnapshotKitTestingTests/SnapshotImageRenderingTests`. The inset test took 1.035 seconds and the navigation-bar test took 9.757 seconds. Architecture checks had passed on the first invocation. Host checks and SwiftFormat lint also passed.
