# 03 — Remeasure the prepared Locations capture floor

- Status: complete
- Depends on: None. The original outline listed [plan 02](02-synchronous-measurement.md) because its run needed to finish on the shared simulator first.
- Shared scope: [US-01, requirements and exclusions](README.md#what-counted-as-an-improvement)

## Summary

Locations still waited a full second for stability even when the fixture had already prepared its artwork.

1. **Lower the minimum to a quarter second for 37 prepared captures.** Repeated runs passed without retries.
2. **Keep checking that pixels settle.** The other 17 captures retain their previous timing.

## Which captures qualified for the trial

Locations used a one-second minimum wait before accepting stable pixels. The suite spent 64.266 of its 78.297 capture seconds settling. After [PR #511](https://github.com/kyleve/Stuff/pull/511) began preparing artwork explicitly, we could test a shorter minimum for the 37 of 54 captures that used `LocationsView.artworkSnapshot`.

## What could still change after the first frame?

**Counts and ranks.** A card can animate from a previously saved count. The fixture supplied its report up front and started with fresh in-memory preferences. With no saved count, the [presentation model](https://github.com/kyleve/Stuff/blob/0312c629439cc4e6f3cf8ab31bdf344078b63b7d/Where/WhereUI/Sources/Primary/LocationCardsPresentationModel.swift) already showed the current value. Later reconciliation saved the same value. Reusing that model and its preferences across configurations therefore introduced no new count or rank transition.

**Artwork.** A missing outline can leave a fallback symbol on screen long enough to look stable. The helper waited for the small, medium and micro paths for each relevant region. The cache kept them available when the accessibility renderer moved the content into its own hierarchy.

**Native controls.** Glass could still change after the app finished its work. We kept `.settledAtLeast` and changed only the minimum duration. For at least 120 milliseconds, the renderer still compared samples to the first image in the window. A slow fade can look unchanged between neighboring frames and still drift away from that first image. The minimum number of matches, timeouts and inset correction stayed intact.

That choice also mattered for accessibility. Moving the view during the first annotation pass can start more native drawing. The raised minimum tells the renderer to wait again and parse a second time for the actual image.

## How we chose a quarter second

On November 16 we tried half a second first. Only a passing result would justify trying a quarter second. We would keep the longer proven value if a shorter one changed the image or size, or return to one second if neither worked. We also required a separate repeat of the selected value.

| Run on Xcode 27.2 and iOS 27.2 | Minimum for prepared cases | Final settling across all 54 captures |
| --- | ---: | ---: |
| #511 full suite | 1.00 s | 64.266 s |
| First focused run | 0.50 s | 43.449 s |
| Second focused run | 0.25 s | 35.819 s |
| Separate repeat | 0.25 s | 35.585 s |
| #512 full suite | 0.25 s | 35.451 s |

Each candidate passed all 54 captures. The quarter-second run and repeat needed no retries. The two larger pixel differences matched successful baseline CI job 4413 exactly. The repeat passed all three tests with matching identities, dimensions and tile counts. We kept the original references and thresholds.

The focused runs used the command below. The repeat added `--no-build` in a separate invocation.

```sh
./test --no-generate --skip-host-tests \
  --only WhereUISnapshotTests/LocationsViewSnapshotTests \
  --timings --review --record never
```

In the [matched full runs](README.md#outcome), total Locations capture time fell from 78.297 to 49.481 seconds. That saved **28.816 seconds** while the other 17 captures kept their policies. The repeated evidence resolved Q-03 for this helper on the measured runtime. [PR #512](https://github.com/kyleve/Stuff/pull/512) shipped the change and left other candidates to [STU-121](https://linear.app/kve/issue/STU-121).

## Where the minimum still applies

This step is complete. At `e7f6b738b`, [LocationsView](../../Where/WhereUI/Sources/Primary/LocationsView.swift) still uses 0.25 seconds for prepared artwork. The [suite](../../Where/WhereUI/SnapshotTests/LocationsViewSnapshotTests.swift) separately gives adaptive loading states a full second. The original 37-of-54 split describes the measured suite.

The suite now requests `.afterMeasurement` for the provider. The [renderer](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) keeps the standard path for cases with explicit minimums or preparation hooks, so prepared cards still wait and annotated captures still parse twice. Remeasure if the simulator changes how native controls draw, or if the fixture starts with saved counts or artwork that can arrive later.
