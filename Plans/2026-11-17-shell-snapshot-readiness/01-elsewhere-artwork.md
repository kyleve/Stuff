# Load Elsewhere card artwork before checking the final pixels

Status: complete

Dependencies: none

Scope: [US-01, R-01–R-03 and X-01](README.md#outcome-and-constraints)

## Summary

Elsewhere snapshots waited for the cards to stop changing twice, once before their outlines had even loaded.

1. **Measure only after the region list is known.** The number of cards determines the page height.
2. **Load the outlines before the final stability check.** The renderer can skip the earlier wait for unfinished cards.

## Why outlines can wait until after sizing

Elsewhere needs its list of regions before the renderer can measure the page. A different list can change the number of cards and the height of the image. Once the list is known, loading the outline inside each card changes only what the card draws.

That distinction let us remove a wait. The old fixture used `onReadyToSnapshot` for the outlines. That callback is useful when an action needs a settled screen. The renderer waits for stable pixels before the callback, then checks them again in case the action changed the image. The outlines only need the resolved regions and the cache the view reads.

## Which work belongs before measurement?

[ElsewhereView](../../Where/WhereUI/Sources/Elsewhere/ElsewhereView.swift) still refreshes the model in `onReadyToMeasure`. It passes the same regions and injected cache to `loadCardArtwork` in `prepareForCapture`. This existing callback runs after the renderer has hosted and laid out the view, has a time limit and supports cancellation. The renderer can now check the finished cards without first waiting for cards that may lack their outlines.

The November 17 review at `49712814b` established that this ordering was possible. The existing renderer tests covered the callback contract. To keep the change we also needed faster captures and a comparison against every [Elsewhere reference](../../Where/WhereUI/SnapshotTests/__Snapshots__/ElsewhereViewSnapshotTests).

## Execution evidence

All 18 images matched their references exactly in the baseline and the focused trial. The names, dimensions, 93,109,392 pixels and 18 tiles agreed. No references changed.

| Elsewhere only | Before | Focused trial |
| --- | ---: | ---: |
| Total capture time | 21.891 s | 15.685 s |
| Callback after settling, including the second wait | 6.212 s | 0 s |
| Preparation before settling | 0 s | 0.074 s |
| Passes checking for stable pixels | 204 | 132 |

The focused trial saved **6.206 seconds (28.3%)**. Loading the outlines took only 74 milliseconds in the new position. The old callback timing included waiting for the resulting pixels to settle, which explains why moving a small amount of work could save several seconds. The [combined comparison](02-main-tabs-activation.md#execution-evidence) measured nearly the same saving at 6.200 seconds.

The baseline at `49712814b` ran both suites and passed 79 captures without retries. The focused run then isolated Elsewhere. Both used the same local diagnostics and disabled recording.

```sh
TEST_WORKDIR=/private/tmp/stuff-shell-readiness-baseline-20261117 ./test \
  --only WhereUISnapshotTests/ElsewhereViewSnapshotTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --no-generate --timings --review --record never

TEST_WORKDIR=/private/tmp/stuff-shell-readiness-elsewhere-20261117 ./test \
  --only WhereUISnapshotTests/ElsewhereViewSnapshotTests \
  --no-generate --timings --review --record never
```

Architecture and applicable host checks passed, as did `./swiftformat --lint` and `./sf-symbols --lint`. [PR #520](https://github.com/kyleve/Stuff/pull/520) merged the reviewed callback change at `e74357058`. The same ordering remains at `e7f6b738b`. No work remains in this step.
