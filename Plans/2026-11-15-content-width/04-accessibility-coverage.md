# 04 — Restore accessibility annotation coverage

- Status: complete
- Depends on: [03 — Main integration](03-main-integration.md)
- Shared context: [Requirements, exclusions and delivery](README.md)
- Issue: [STU-331](https://linear.app/kve/issue/STU-331/center-main-screen-content-with-inherited-width-policies)

## Summary

Large-text snapshots alone cannot show which elements an iPad exposes to accessibility tools.

1. **Restore the five iPad annotation checks.** Each screen runs against its original reference again.
2. **Keep the other coverage reductions and the production layout intact.**

## What a large-text image misses

A large-text image shows where text wraps. An accessibility annotation
shows which elements the system exposes and where they sit. An iPad can
arrange those elements differently from a phone even when both show the
same words. Keeping the large-text examples alone would leave that
question unanswered on the tablet.

On November 16, 2026, the user asked us to retain the five iPad annotations
that [step 03](03-main-integration.md) had just removed
([Q-11](README.md#questions-and-decisions)). This correction left the other
coverage choices and production rendering alone.

## What we restored

A reference file alone would never run. In
`bf561d1a38d9c7f3366b6d0e3fdd11353d4ce63d` we put `.accessibility` back
in each screen's configuration list and restored its PNG from
`cdbdf62cf`, before the reduction in `9d5ab08b9`. This preserved each
name, reference group and frame, including the fixed onboarding viewport.
The phone annotations stayed selected throughout.

| Suite | After step 03 | After restoring its iPad annotation |
| --- | ---: | ---: |
| Appearance | 8 | 9 |
| Settings | 16 | 17 |
| Widgets | 8 | 9 |
| Onboarding | 10 | 11 |
| Theme selection | 11 | 12 |
| **Total** | **53** | **58** |

That left 13 removals from the original 71 cases. None of those removals
was an annotation. Theme choices, large-text and right-to-left cases,
previews and Flyover catalog identities were unchanged by this correction.

## Verification and review

On Xcode 27.2 the capture log included all five restored cases and all 53
retained ones. All 58 comparisons and both Flyover catalog tests passed.

```sh
./test --no-generate --only WhereUITests/WhereFlyoverCatalogTests \
  --only WhereUISnapshotTests/AppearanceSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/SettingsViewSnapshotTests \
  --only WhereUISnapshotTests/WidgetFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingThemeSelectionViewSnapshotTests \
  --record never --review --timings
```

The five restored hashes matched `cdbdf62cf`. All 53 other files were
byte-identical to the preceding revision. The independent reviewer
(`merge_coverage_review`) checked the configurations, images, hashes and
plan changes against `af8199887` and found no remaining issue. Swift
formatting, symbol lint, architecture and default host checks passed.
The team updated and verified [PR #506](https://github.com/kyleve/Stuff/pull/506),
the existing review reply and STU-331.

## Resume point

The restoration merged. All five iPad annotation configurations and
references still exist at `e7f6b738b`. The original hashes describe this
correction only. [#539](https://github.com/kyleve/Stuff/pull/539) later
updated the annotation tooling and all five images. [Step 05](05-onboarding-test-review.md)
explains the separate decision about testing interaction.
