# Adopt AccessibilitySnapshot 0.13.1

Status: complete. This follows the [dependency trial](01-dependency-trial.md) and finishes the compatibility checks for [R-02](README.md#scope-and-questions).

## Summary

The new accessibility labels and marker positions made approved images differ even where the app was unchanged.

1. **Refresh all 99 annotations for AccessibilitySnapshot 0.13.1.** Six images grew taller as their legends wrapped.
2. **Leave all 803 ordinary references byte-for-byte unchanged.**

## Why the references changed

An accessibility reference shows the screen with numbered regions and a legend describing what VoiceOver reads. Moving a number or wrapping a label changes the image even when the app is identical. After the user reviewed the 0.13 design and approved it, we needed to check that the new references still described the same controls.

[PR 539](https://github.com/kyleve/Stuff/pull/539) merged the update as [`e19c63f77`](https://github.com/kyleve/Stuff/commit/e19c63f7709320bd5d2e677d56f1ab44496b216c). Relative to the maintenance trial, only the AccessibilitySnapshot pin and its development-tool credit changed among dependencies. SwiftPM and Xcode both resolved 0.13.1 alongside swift-snapshot-testing 1.19.7.

## Reference review

We selected the 99 tracked `*_accessibility.png` files across 46 suites and used `--record missing`. Leaving the other 803 references in place let ordinary assertions catch unrelated changes. Recording produced exactly 99 expected notices. The merged diff replaced 88 WhereUI images and 11 InstallerKitUI images. Every ordinary reference kept its original bytes.

All 99 annotations changed pixels. Of those, 93 kept their dimensions and six grew by 38–205 pixels as legends wrapped. The taller images covered two Flight Status Banner cases, Privacy Passport, Region Welcome and two Year Totals widget cases.

| What we checked | What the review found |
| --- | --- |
| Single images and comparison sheets | The set contained 88 single images and 11 sheets. Every sheet kept its panel identities, labels and order. The two taller sheets still had valid panel bounds with no overlaps. |
| Year Totals | The [old widget](https://github.com/kyleve/Stuff/blob/1678df6123dc49946284ae1de99b8c2c74050a06/Where/WhereUI/SnapshotTests/__Snapshots__/YearTotalsWidgetViewSnapshotTests/yearTotalsWidget.Ranked_accessibility.png) and [updated widget](https://github.com/kyleve/Stuff/blob/e19c63f7709320bd5d2e677d56f1ab44496b216c/Where/WhereUI/SnapshotTests/__Snapshots__/YearTotalsWidgetViewSnapshotTests/yearTotalsWidget.Ranked_accessibility.png) illustrate the badge placement and wrapped legend. |
| Day Relabel | Compared with the [original tall image](https://github.com/kyleve/Stuff/blob/1678df6123dc49946284ae1de99b8c2c74050a06/Where/WhereUI/SnapshotTests/__Snapshots__/DayRelabelViewSnapshotTests/dayRelabel.Default_iPhone_accessibility.png), the [merged image](https://github.com/kyleve/Stuff/blob/e19c63f7709320bd5d2e677d56f1ab44496b216c/Where/WhereUI/SnapshotTests/__Snapshots__/DayRelabelViewSnapshotTests/dayRelabel.Default_iPhone_accessibility.png) keeps the highlights aligned on the 3,426-point view and retains all 65 legend entries. |

### Why Locations changed so much

The largest difference appeared in the standard iPhone Locations annotation. Its Estimated Time card gained region-outline artwork. The ordinary iPhone image and both iPad annotations already showed that artwork, so we compared both package versions against the same old reference.

The 0.12.1 control had already passed with 22.63% of pixels differing. The new image differed in 22.83%. Only the bands containing badges exceeded the control's largest change in any color channel. The legend matched pixel for pixel. With recording disabled, the new iPhone and iPad annotations reproduced byte for byte. That evidence supported keeping the artwork.

## Verification and performance baseline

The delivery run used the iPhone 17 simulator with iOS 27.2. Each panel of a comparison sheet counts as a capture, even though the sheet occupies one reference file. That is why the suite reported more captures than files.

| Check | Recorded result |
| --- | --- |
| `./test --no-generate --only SnapshotKitTestingTests` with normal recording defaults | All 159 tests in 29 suites passed with seven expected issues. Architecture and host checks passed. |
| `./test --no-generate --no-build --skip-architecture --skip-host-tests --snapshots --timings --review --record never` | All 80 tests and 979 captures passed in 764.075 seconds with zero retries. All 99 annotations reproduced pixel for pixel. Eleven differed only in encoded bytes. |
| Manifest formatting, attribution drift, diff checks and independent review | All passed. |

The full run measured the cost of the approved images. Since those images changed, subtracting the maintenance run's duration would give a misleading estimate of the package's effect.

| Stage | Time in the 0.13.1 run |
| --- | ---: |
| Settling at capture size, half of summed capture time | 350.650 s |
| Measuring content size, including its own wait | 110.358 s |
| Parsing accessibility | 9.321 s |

Locations and MainTabs spent the most time settling at capture size, 35.663 and 35.134 seconds respectively. These figures and the 99-image inventory describe the merge. By `e7f6b738b`, the repository contained 115 accessibility references among 975 tracked snapshot PNGs.

## What happened to the Timeline proposal

Four Timeline fixtures stood out because seven neighboring fixtures already measured immediately. Across 18 captures, `InterruptedStay`, `Flights`, `UncertainArrival` and `Itinerary` spent 6.408 seconds measuring and another 5.722 seconds waiting at the final size. The proposed experiment would have skipped the first wait, kept the second, and checked height, scroll position and pixels on cold and delayed captures.

At `e7f6b738b`, those four [fixture declarations](../../Where/WhereUI/Sources/Primary/PresenceTimelineList.swift) still use the default measurement policy. The later [single-mount work](../2026-11-18-production-snapshot-capture/README.md) instead lets the [Timeline test](../../Where/WhereUI/SnapshotTests/PresenceTimelineListSnapshotTests.swift) request drawing on the measured host when eligible. The populated `WithData` case at the largest accessibility text size keeps the standard path because its toolbar symbol can still resize. Any future trial of earlier measurement would need a fresh baseline under that policy.
