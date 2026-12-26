# Remove the six right-to-left image cases

Status: complete

Dependencies: none.

Scope: [R-01, R-04 and X-01](README.md#requirements-and-scope).

## Summary

Six explicit Where configurations produced right-to-left images the team no longer wanted in the regular suite.

1. **Remove the six cases and their matching references.** No shared default selected them.
2. **Keep explicit right-to-left exports available in Flyover.**

## Where the six cases came from

A developer can ask Flyover to export a screen right to left. That option is useful even when the ordinary image suite has no right-to-left (RTL) references. The November 17 review traced every RTL image to an explicit configuration on a Where screen. No shared preset or default export selected one.

That made the change small. Remove those configurations and their matching PNGs, document the defaults and leave the app and the explicit direction APIs alone. The unit tests still check that asking for RTL affects the configuration identifier and that a caller can request both directions.

## Evidence

The [implementation](https://github.com/kyleve/Stuff/commit/fdb86b6bd9c95368430b72ba420b3844874d5bc0) (`fdb86b6bd`) removed only the six references below. The last column counts the captures left in the November run.

| Screen | RTL references removed | Captures left |
| --- | --- | ---: |
| MainTabs | Locations, Settings and Year on the open Duo in portrait | 58 |
| Settings | Default phone | 16 |
| Onboarding theme selection | Standard phone and tablet | 10 |

Independent review matched the remaining configurations to their files and found no missing reference. The assertion run passed 26 configuration tests and eight image test functions across five suites. It included 63 unchanged CalendarContentView captures and 12 YearView captures to establish the [calendar baseline](02-calendar-months.md#execution-evidence).

Across all five suites the run captured 159 images, 1,205,599,602 pixels and 205 tiles with no retries. Architecture, applicable host checks, `./swiftformat --lint` and `./sf-symbols --lint` passed. The final run in plan 02 checked the same 84 retained captures from the three screens again.

```sh
TEST_WORKDIR=/private/tmp/stuff-snapshot-reviewability-baseline-20261117 ./test \
  --only SnapshotKitTests/SnapshotConfigurationTests \
  --only WhereUISnapshotTests/MainTabsSnapshotTests \
  --only WhereUISnapshotTests/SettingsViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingThemeSelectionViewSnapshotTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --only WhereUISnapshotTests/YearViewSnapshotTests \
  --no-generate --timings --review --record never
```

## What remains available

[PR #521](https://github.com/kyleve/Stuff/pull/521) merged this step. At `e7f6b738b`, WhereUI still has no explicit RTL image provider or RTL reference. [SnapshotKit](../../Shared/SnapshotKit/README.md) still defaults to left-to-right layouts and [tests explicit directions](../../Shared/SnapshotKit/Tests/SnapshotConfigurationTests.swift). [Flyover](../../Shared/Flyover/Sources/FlyoverCaptureProfile.swift) still accepts `phone-rtl` and defaults to light and dark phone exports.

MainTabs now has 59 reference files. [PR #588](https://github.com/kyleve/Stuff/pull/588) added a selected Locations case on the outer portrait display. Settings and onboarding still have 16 and 10 files respectively. No work remains in this step.
