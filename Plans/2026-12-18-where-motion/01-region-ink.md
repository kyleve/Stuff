# 01 — Try a new ink and see the arrival seal

- Status: executing
- Depends on: None
- Shared context: [Overview](README.md) · [STU-384](https://linear.app/kve/issue/STU-384/show-region-appearance-changes-in-the-card-ink-and-arrival-seal) · Audit idea 2

## What changes in the editor

Today [RegionAppearanceEditor](../../Where/WhereUI/Sources/Regions/RegionAppearanceEditor.swift) animates the preview for any appearance change. The ordinary [entry stamp](../../Where/WhereUI/Sources/Primary/EntryStamp.swift) shows the region outline when available and the chosen symbol otherwise. Both the emoji and symbol appear on the [arrival seal](../../Where/WhereUI/Sources/Primary/RegionWelcomeStamp.swift), so animating the ordinary card alone leaves the glyph choice hard to judge.

In onboarding or Settings, choose a new color for California. The selection ring moves immediately and the new ink spreads from the stamp across the sample card. Its 128 days stay put. Scroll down and pick an emoji. A small seal in the emoji section heading presses just that detail into place. The symbol section has its own sample even when the card has scrolled away.

## Steps

1. Use the editor's explicit user choices to update the existing draft binding synchronously. Compare old and new values by field and region. Pass an editor-only presentation input into [RegionSummaryCard](../../Where/WhereUI/Sources/Primary/RegionSummaryCard.swift). Card Designer also supplies a style override, so that override cannot identify this editor. Keep one card surface, tilt subscription, artwork request and layout. Replace the broad fade with a radial mask between old and new security print colors, sharing the existing paths. Measure the stamp center in card coordinates and expand to the farthest corner in about 330 ms. Missing art or geometry shows the selected color immediately.
2. Extract the inert seal drawing from the welcome stamp for reuse. Leave its replay control, burst, cancellation lines and arrival lifecycle in place. Size the entire drawing proportionally, including fixed offsets. Reserve a small, noninteractive sample in each glyph section heading. Allow the heading to wrap above the grid at large text sizes. Use the same draft ink and glyphs as the arrival. Animate only the newly selected detail with one brief press and release. Hide decorative copies from accessibility. Keep the choice controls' labels and selected traits.
3. Keep sizing and motion in the region picker style. On rapid picks replace the effect with the latest choice. A new region, disappearance or static motion drops any old ink immediately. Loading artwork, picking the same value, going Back and reopening stay still. Preserve [onboarding](../../Where/WhereUI/Sources/Onboarding/OnboardingView.swift) and [Settings](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift) commit and cancel behavior.

## Acceptance and verification

For R-01 and R-08, mount each host, change color A → B → C, repeat C, change each glyph and move to the next region mid-press. The last draft wins, the sample matches a real arrival and the card count never rolls. Cancel and reopen Settings, then save and reopen. Only saved changes persist. Repeat in static mode and verify the selections remain evident.

Add focused tests of field changes, interrupted drafts and tilt lifetime. Review changed editor baselines, including large text. Ordinary cards, arrivals and Card Designer should keep their prior appearance and triggers (X-01, X-02). The customization fixture exercises the editor. Also try the actual Settings flow because its overview snapshot stops before editing.

```sh
./test --only WhereUITests/PrimaryRegionSelectionModelTests \
  --only WhereUITests/RegionSummaryCardTests \
  --only WhereUITests/TiltObservationModifierTests \
  --only WhereUITests/WhereStylesheetTests
./test --snapshots --only WhereUISnapshotTests/RegionCustomizeViewSnapshotTests \
  --only WhereUISnapshotTests/OnboardingViewSnapshotTests \
  --only WhereUISnapshotTests/RegionSummaryCardSnapshotTests \
  --only WhereUISnapshotTests/RegionWelcomeCardSnapshotTests --review
```

## Recovery

If old ink survives or tilt work doubles, disable the editor effect at its input and check draft changes with the single live card first. Rerun the interruption and unchanged-arrival checks before enabling the effect.

## Scope and decisions

[US-01](README.md#user-stories) · [R-01 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 2 on December 18, 2026. The owner subsequently moved the shared principles to [00](00-motion-principles.md). [Q-01](README.md#questions-and-resolutions) covers the horizon. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [x] Connect the editor-only ink and seal to both hosts.
- [x] Record simulator evidence, review and publish.
- [ ] Finish the hands-on acceptance checks below.

## Execution record

December 18, 2026 · implementing on `codex/motion-01-region-ink` from [the reviewed plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

- `./test --only WhereUITests/PrimaryRegionSelectionModelTests --only WhereUITests/RegionSummaryCardTests --only WhereUITests/TiltObservationModifierTests --only WhereUITests/WhereStylesheetTests --skip-rule-tests` — 43 tests passed on iPhone 17 with iOS 27.2.
- `./test --snapshots --only WhereUISnapshotTests/RegionCustomizeViewSnapshotTests --only WhereUISnapshotTests/OnboardingViewSnapshotTests --record failed --no-build --no-generate --skip-architecture --skip-host-tests` — Updated the ten reviewed editor and onboarding references for the new seal headings.
- `./test --snapshots --only WhereUISnapshotTests/RegionCustomizeViewSnapshotTests --only WhereUISnapshotTests/OnboardingViewSnapshotTests --only WhereUISnapshotTests/RegionSummaryCardSnapshotTests --only WhereUISnapshotTests/RegionWelcomeCardSnapshotTests --only WhereUISnapshotTests/PlannedStayEditorSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — All 151 images passed in the combined editor, card, arrival and linked-stay run.
- `./test --snapshots --only WhereUISnapshotTests/RegionCustomizeViewSnapshotTests --only WhereUISnapshotTests/OnboardingViewSnapshotTests --review --timings --record never --skip-architecture --skip-host-tests --no-generate` — 51 images passed after the missing-artwork guard and sample view extraction.
- `./test --only WhereUITests/PrimaryRegionSelectionModelTests --only WhereUITests/RegionSummaryCardTests --only WhereUITests/TiltObservationModifierTests --only WhereUITests/WhereStylesheetTests --skip-architecture --skip-host-tests --no-generate` — All 43 passed again, including the Broadway Reduce Motion override and rapid draft selections.
- `./swiftformat --lint (changed Swift files) and ./sf-symbols --lint` — Passed on the phase 01 changes.

The editor reuses the arrival seal and draws the two inks with complementary masks. Review found that missing artwork can produce non-nil but empty paths. The spread now requires both paths and respects Reduce Motion from SwiftUI and Broadway. The arrival card keeps its existing press.

Still to check by hand in Settings and onboarding are rapid glyph changes across regions, save and cancel, matched regular and reduced-motion recordings, and VoiceOver focus.

Reviewed the changes against `codex/where-motion-plan` and published [`7afcb3766`](https://github.com/kyleve/Stuff/commit/7afcb376616dfc9fb7cde13b7e7aca673d0eed5f) in [PR #746](https://github.com/kyleve/Stuff/pull/746). The linked issue remains in review.

## Resume point

Use [PR #746](https://github.com/kyleve/Stuff/pull/746) for the remaining hands-on checks above. Record the result here before marking the phase complete.

## Outcome

Choosing a color changes the region card immediately. A short ink spread starts at the stamp and reveals the new print while the count stays still. Small arrival seals beside the emoji and symbol grids show how those choices will look even after the card scrolls away.
