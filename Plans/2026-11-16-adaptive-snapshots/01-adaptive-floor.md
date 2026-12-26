# 01 — Remeasure adaptive MainTabs settling

- Status: complete
- Depends on: None
- Covers Q-01 and Q-03 under [R-01–R-04 and X-01–X-03](README.md#outcome-and-requirements).

## Summary

MainTabs can look stable before UIKit finishes adjusting the tab bar glass.

1. **Cut the adaptive minimum from 1.5 seconds to half a second.** At a quarter second, 13 images drifted more and comparisons erased the saving.

## Why a loaded view still needs time

The fixture waits for the demo world and its region outlines. UIKit can then spend another fraction of a second adjusting the tab bar glass. A few identical frames early in that interval can make the view look ready before the adjustment starts.

[MainTabs at merge](https://github.com/kyleve/Stuff/blob/7908ae719494d0f29ff614c6b415284b34855724/Where/WhereUI/Sources/MainTabs.swift) therefore kept `.settledAtLeast`. The minimum gives late work time to start. The [stability check](../../Shared/SnapshotKitTesting/Sources/SnapshotRenderingSupport.swift) also compares samples to the first frame of a quiet interval spanning at least 120 ms. That catches gradual fades where adjacent frames look identical but the last frame differs from the first.

Three of the 39 adaptive cases also showed accessibility annotations. Inserting the content into the annotation renderer can itself start native appearance work. The [renderer](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) parses once, lets the view settle again, then parses the annotations for the image. We kept both passes. Across 39 images, the renderer therefore waited at least 42 times. Cutting a second from each minimum could save roughly 42 seconds.

## How we chose the duration

We tested 0.5 seconds against the existing references first. We would try 0.25 seconds only if that first run also held up under closer pixel review. To keep a change, we wanted a repeatable saving without retries, new drift or a change to any image identity, dimensions, pixel count, tile count or tolerance. Otherwise we would restore 1.5 seconds.

All four November runs passed one test with 61 captures each, without retries. [The overview](README.md#context-and-evidence) records the common simulator and diagnostic settings.

| Minimum wait | All 61 captures | Adaptive settling | What the diagnostics showed |
| --- | ---: | ---: | --- |
| 1.5 s baseline | 165.948 s | 65.605 s | Starting point with temporary preparation timers |
| 0.5 s trial | 125.385 s | 25.352 s | Two regions shrank by 21 and 62 differing pixels. Their peak channel differences stayed the same. |
| 0.25 s trial | 130.584 s | 19.117 s | 13 images gained differences above one channel step. New peak differences ranged from 2 to 6. |
| 0.5 s repeat | 126.227 s | 25.424 s | All larger differences matched a successful run of the parent in CI. |

Cutting the wait from 0.5 to 0.25 seconds saved 6.235 seconds of settling, but comparison grew from 12.758 to 23.818 seconds. We rejected 0.25 seconds on both image quality and total time.

We removed the timers, callback recorder and temporary probes before repeating 0.5 seconds. The trial saved 40.563 seconds (24.44%) and the repeat saved 39.721 seconds (23.94%). The 22 cases outside the change took 35.215 seconds in the baseline and 35.190 seconds in the repeat.

## Why the book image was acceptable

Four regions in the repeat differed from the local baseline by −39, −21, −62 and +27 pixels. The increase was in the book posture. All 18 repeat diagnostics above one channel step, including that one, matched the successful parent CI job 4427, execution 3.

A temporary test also alternated waits of 1.5 and 0.5 seconds across six fresh worlds for the book image. Independent review inspected the image. All six 2853 × 2007 PNGs were byte-identical, with SHA-256 `eb2a2a95c4136be4ed2d0561a95bc865fea43bb5c717d566eb174f795d96926f`. That exact comparison covered the book probe alone. The matrix still used its original tolerances.

## Review correction: derived timeout

The original plan promised unchanged timeouts. Independent review caught a coupling in [SnapshotSettleTimeoutPolicy](../../Shared/SnapshotKitTesting/Sources/SnapshotSettleTimeoutPolicy.swift). For these cases it adds 2.5 seconds to the minimum, then applies the runner multiplier. Shortening the minimum also gives the fixture less time to finish preparation. A preparation timeout aborts without a retry.

| Limit per phase | Old local | New local | Old CI (2×) | New CI (2×) |
| --- | ---: | ---: | ---: | ---: |
| Preparation or observed motion | 4 s | 3 s | 8 s | 6 s |
| Hard stop if too few samples establish stability | 16 s | 12 s | 32 s | 24 s |

The second limit allows a slow runner to collect enough samples when it sees no motion. It remains four times the first limit. Neither the shared formula nor the global defaults changed.

We accepted the smaller budgets. Maximum local preparation took 1.376 seconds in the baseline, 1.308 seconds in the first 0.5-second trial and 1.313 seconds in the repeat. The [manual CI runs](README.md#review-and-delivery) subsequently passed. If preparation starts timing out on slower runners, check this coupling before attributing a failure to moving pixels.

## Execution record

These commands describe the November checkout. The first run included applicable host checks. The second command ran separately for each candidate and the clean repeat. Recording stayed disabled.

```sh
./test --no-generate --only WhereUISnapshotTests/MainTabsSnapshotTests --timings --review --record never
./test --no-generate --skip-host-tests --only WhereUISnapshotTests/MainTabsSnapshotTests --timings --review --record never
```

The removed PNG probe passed one temporary test with six captures under this selection.

```sh
./test --no-generate --skip-host-tests --only 'WhereUISnapshotTests/MainTabsSnapshotTests/bookPixelProbe()' --record never
```

Architecture checks through the runner, `./swiftformat --lint Where/WhereUI/Sources/MainTabs.swift`, `./sf-symbols --lint` and `git diff --check` passed. Raw logs stayed outside Git.

## Resume point

[PR #514](https://github.com/kyleve/Stuff/pull/514) merged the duration and its explanation in `7908ae719`. The [current matrix](README.md#what-still-applies) still uses this minimum for adaptive cases. No experiment remains open here.
