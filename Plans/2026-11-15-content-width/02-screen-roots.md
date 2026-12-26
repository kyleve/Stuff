# 02 — Screen roots and broader adoption

- Status: complete
- Depends on: [01 — Content width](01-content-width.md)
- Shared context: [Requirements, exclusions and delivery](README.md)
- Issue: [STU-331](https://linear.app/kve/issue/STU-331/center-main-screen-content-with-inherited-width-policies)

## Summary

Applying the same scrolling wrapper to every page would give Settings two scroll views.

1. **Give ordinary pages one scroller with a centered column.**
2. **Keep forms and lists in control of scrolling.** Their indicators stay at the edge of the pane.

## Why forms and ordinary pages need different roots

A Settings form already scrolls and knows how to lay out sections. A license
page just needs somewhere to scroll. Both should read comfortably on an
iPad. Wrapping both in a narrower scroll view would give the form two
scrollers and pull its indicator away from the edge.

The user approved an expansion after five review comments on
[PR #506](https://github.com/kyleve/Stuff/pull/506). We reviewed the request
against `d8d3c3eb5f0317c407eeff69140caad816399450`, with main then at
`ff3f9ec8`. [R-06 and R-07](README.md#user-stories-and-requirements) cover
the new helpers and callers. [X-01 through X-03](README.md#exclusions)
explain which surfaces stayed with their existing layout.

## Choose the helper by who owns scrolling

[WhereScreenRoot](../../Where/WhereUI/Sources/Shared/WhereScreenRoot.swift)
gives an ordinary page one vertical scroll view. It pads the page before
applying the column, so the standard 16 points on each side fit inside the
limit. A caller can supply custom insets or keep its own padding. An omitted
width inherits the surrounding choice.

```swift
// Three examples from the API that shipped.
content.whereScreenRoot()
content.whereScreenRoot(.wide, padding: .none)
Form { rows }.whereFormRoot()
```

The modifier and `WhereScreenRoot { … }` use the same implementation.
For simple pages, [WhereScreen](../../Where/WhereUI/Sources/Shared/WhereScreen.swift)
supplies the default body. License text and the region appearance editor
use it. Calendar and Timeline kept their specialized scrollers from step 01.

A pushed screen or a sheet can start a column of its own even when the
presenting view already has one. [whereScreenBoundary](../../Where/WhereUI/Sources/Shared/WhereScreenBoundary.swift)
clears the nesting marker at that destination and preserves the width.
Within a single scrolling surface, an accidentally nested screen helper
passes the content through without adding scrolling or padding in release.

## Why forms add space at the sides

[WhereFormRoot](../../Where/WhereUI/Sources/Shared/WhereFormRoot.swift)
keeps the native `Form` or `List`. Settings pages, the region picker and
Explore Features can then keep system backgrounds, section styling and a
full-width viewport. Review exposed two ways the margins could go wrong.

1. Replacing the native content margins made rows jump as the viewport
   crossed the limit. The adapter now adds half the excess width to each
   side as safe-area padding. At 600 points it adds nothing. At 601 it adds
   half a point per side. The system keeps its usual row margins inside.
2. The proposed width already excludes the caller's safe-area padding.
   Subtracting those insets a second time made the extra margins too small,
   so rows could exceed the limit. The adapter uses the proposed width
   directly and offsets the scroll indicator by only the extra margin.

[WhereFormRootTests](../../Where/WhereUI/Tests/WhereFormRootTests.swift)
checks 600 against 601 points and 900 against 901 in both horizontal size
classes. It covers Form and automatic, plain and sidebar lists. A separate
case applies unequal left and right insets and checks the viewport,
indicator insets, resizing, overrides and scroll identity.

[WhereScreenRootTests](../../Where/WhereUI/Tests/WhereScreenRootTests.swift)
checks padding, inherited and explicit widths, retained scroll state and
independent navigation and sheet destinations. A debug testing hook
replaces the assertion reporter so a nested screen can continue through
the fallback. The checks did not trigger the real debug trap, run an
optimized release binary or inspect indicators on a physical device.

## Why onboarding needed an interaction check

The first rollout had added four sets of landscape cases. The user agreed
that hosted measurements and the existing screen fixtures covered the
width decision (Q-09). Commit `e82f0e1b7` removed those loops, their helper
and all 18 new references. The retained files stayed identical. With
recording disabled, two Flyover catalog tests and six image tests passed
across 183 Calendar, Elsewhere, Locations and Timeline captures.

The helpers followed in `ee7197314`. During adoption, landscape onboarding
exposed a different problem. At the largest accessibility text size
(AX5), the last line could fall below the available height. Constraining
width alone could make wrapping worse. Each intro page gained vertical
scrolling and space above the page indicator. The footer stayed outside
that scroller. A hosted test failed before the fix and then showed the last
line could be reached. [Step 05](05-onboarding-test-review.md) records why
we later removed that test.

## Verification selection

Independent review covered the helpers, callers, presentation boundaries,
full-content measurement and final onboarding change. No actionable finding
remained. The checks below belong to the adoption work published at
`8ffba7b465bde1a445c020ba11b46c06c927b016`.

| Stage | Recorded evidence |
| --- | --- |
| First image review | 52 intentional iPad updates across ten existing suites matched the reviewed bytes. The other 131 captures in that selection passed unchanged. |
| Before the final onboarding fix | The command below passed 26 image tests with 366 captures in 24 suites. |
| After the fix | All 13 onboarding captures passed again with recording disabled. One iPhone AX5 update brought this step to 53 changed references. |
| Final helpers and screens | All 723 WhereUI tests in 156 suites passed, along with formatting, symbol lint, architecture and default host checks. |

Alerts, Report Year and the region-picker list lacked dedicated image
fixtures in this selection. Their shared native adapter had hosted coverage.

```sh
./test --no-generate --no-build \
  --only WhereUISnapshotTests/AboutSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/AppearanceSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/DataSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/DevicesSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/PrivacyDiagnosticsSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/SettingsViewSnapshotTests \
  --only WhereUISnapshotTests/EstimatedTimeFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/InsightsAccuracyFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/PersonalizationFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/PlacesYearFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/PrivacyBackupsFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/RecordingFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/ShareEvidenceFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/SiriFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/WidgetFeaturesViewSnapshotTests \
  --only WhereUISnapshotTests/LicenseViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingThemeSelectionViewSnapshotTests \
  --only WhereUISnapshotTests/RegionCustomizeViewSnapshotTests \
  --only WhereUISnapshotTests/RegionsSettingsViewSnapshotTests \
  --only WhereUISnapshotTests/CalendarContentViewSnapshotTests \
  --only WhereUISnapshotTests/ElsewhereViewSnapshotTests \
  --only WhereUISnapshotTests/LocationsViewSnapshotTests \
  --only WhereUISnapshotTests/PresenceTimelineListSnapshotTests \
  --record never --review --timings
```

## Review and publication

The team replied to all five review comments, updated STU-331 and refreshed
24 screen comments and the PR description. Browser inspection was
unavailable. GitHub's rendered markup and the revision hashes for all
26 linked PNGs matched the intended publication.

## Resume point

The helpers and rollout merged in #506. [Step 03](03-main-integration.md)
records what changed when main reduced the existing image selections.
