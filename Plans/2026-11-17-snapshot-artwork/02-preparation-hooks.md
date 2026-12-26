# 02 — Prepare artwork before settling

- Status: complete
- Depends on: none. We measured [plan 01](01-shared-cache.md) first to separate the two effects.
- This step covers [R-02 through R-05](README.md#outcome-and-requirements) and respects X-01 and X-02.

## Summary

A welcome card could look stable before its watermark arrived, costing the test a second wait.

1. **Prepare decorative paths before checking the final pixels.** Five providers avoid waiting for the unfinished image.
2. **Keep sizing and capture safeguards.** Anything that changes height must still be ready before measurement.

## Which work can move earlier?

[PR #511](https://github.com/kyleve/Stuff/pull/511) had already added `prepareForCapture`. It runs after the renderer measures and mounts the view, before it checks whether the pixels have settled. This is the right time to await a decoration that cannot change the measured height. The normal check then sees the result of the load.

Content that changes height needs to be ready for measurement. An action that needs settled controls, such as focusing a field, can still use `onReadyToSnapshot`. The renderer waits again after that action so the image includes its effects.

At `78de9918c` we changed six callback labels from `onReadyToSnapshot` to `prepareForCapture`. All five providers already allowed immediate measurement. We kept the bodies, final waits, timeouts and accessibility passes. For example, the default Appearance case still needed a 1.5-second minimum while native navigation adapted to the full form height.

| Provider | Work moved in [PR #515](https://github.com/kyleve/Stuff/pull/515) |
| --- | --- |
| [Appearance settings](../../Where/WhereUI/Sources/Settings/AppearanceSettingsView.swift) | Load California card paths in both the default and flat theme cases. |
| [Forecast summary](../../Where/WhereUI/Sources/Forecasting/LocationForecastSummary.swift) | Load the model's summary artwork for the primary regions. |
| [Forecast panel](../../Where/WhereUI/Sources/Forecasting/LocationForecastPanel.swift) | Load paths into the panel's artwork model. |
| [Locations background at merge](https://github.com/kyleve/Stuff/blob/ef24487d818fdae92102555f63cbb709e3fc9d3f/Where/WhereUI/Sources/Primary/LocationsBackground.swift) | Run the background loader to populate the cache for the requested regions. |
| [Welcome card](../../Where/WhereUI/Sources/Primary/RegionWelcomeCard.swift) | Request New York at medium resolution for the watermark and micro resolution for the border. |

Loading a path into the cache does not establish that a view has drawn it. The final comparison still matters. We agreed to investigate larger differences and move an unsupported callback back individually. No callback needed that fallback.

## Execution record

The [five-suite command](01-shared-cache.md#commands-used-in-november) ran sequentially in separate processes on an iPhone 17 simulator with iOS 27.2. The host had an 18-core Apple M5 Pro, 64 GiB of memory and Xcode 27.2 (27B52). Each run passed five tests and 63 captures without retries.

| Run | Total capture time | Settle passes | Time in the artwork callback phase |
| --- | ---: | ---: | --- |
| Parent `c5cd82626` | 65.589 s | 911 | 26.163 s including the second wait |
| Shared cache only, `c42e9456d` | 66.223 s | Unreported | Unreported |
| Earlier preparation too, `78de9918c` | 37.346 s | 445 | 0.455 s before settling |
| Fresh process, same code | 37.319 s | 444 | 0.465 s before settling |

The two combined runs saved **28.243 s and 28.270 s** against the parent, both 43.1%. The callback timers cover different work. Reading their difference as faster path construction would count the removed wait as drawing time. The large drop in settle passes and the separate cache result point to the change in order.

All four runs matched on identities, policies, dimensions, 189,934,578 pixels in total and 65 tiles. All 22 diagnostic payloads matched exactly. No case, reference or tolerance changed.

### Full image integration

At `78de9918c` we also ran the whole suite.

```sh
./test --no-generate --skip-host-tests --snapshots --timings --record never
```

All 76 tests and 938 captures passed without retries. Captures took 815.668 s and the test runner took 886.525 s. Names, sizes, 5,285,788,974 total pixels and 1,055 tiles agreed with the inventory from [PR #512](https://github.com/kyleve/Stuff/pull/512). That earlier run used different code, so only the focused comparison supports the percentage above.

The full run omitted `--review`. Passing establishes agreement within the configured tolerances. Exact pixel equality across the full suite remains unknown. Independent review checked the original logs, JSON summaries and inventory. The November session kept those files outside Git in `artwork-snapshot-results`.

## Resume point

Complete. [Delivery and final CI](README.md#review-and-delivery) cover both changes. At `e7f6b738b`, [the renderer](../../Shared/SnapshotKitTesting/Sources/SnapshotImageRendering.swift) still runs preparation before settling. Its later option to reuse the measurement host excludes cases with a preparation callback. [CapturePreparationTests](../../Shared/SnapshotKitTesting/Tests/CapturePreparationTests.swift) checks the ordering and probes the rendered pixel. See [what changed in the artwork](README.md#what-still-applies) before interpreting the historical timings.
