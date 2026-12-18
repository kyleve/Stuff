# 01 — Try a new ink and see the arrival seal

- Status: ready
- Depends on: None
- Shared context: [Overview](README.md) · [STU-384](https://linear.app/kve/issue/STU-384/show-region-appearance-changes-in-the-card-ink-and-arrival-seal) · Audit idea 2

## What changes in the editor

In onboarding or Settings, choose a new color for California. The selection ring moves immediately and the new ink spreads from the stamp across the sample card. Its 128 days stay put. Scroll down and pick an emoji. A small seal in the emoji section heading presses just that detail into place. The symbol section has its own sample even when the card has scrolled away.

Today [RegionAppearanceEditor](../../Where/WhereUI/Sources/Regions/RegionAppearanceEditor.swift) animates the preview for any appearance change. The ordinary [entry stamp](../../Where/WhereUI/Sources/Primary/EntryStamp.swift) shows the region outline. The chosen glyphs appear on the [arrival seal](../../Where/WhereUI/Sources/Primary/RegionWelcomeStamp.swift), so animating the ordinary card alone leaves the glyph choice hard to judge.

## What belongs in shared guidance

Put the [four principles](README.md#four-motion-principles) in the repository's [building-ui skill](../../.agents/skills/building-ui/SKILL.md) so a contributor outside Where can use them. Put their concrete applications in [Where presentation guidance](../../Where/Guidance/presentation.md). Show how to match feedback to significance, interrupt an effect, design a still alternative and move shared data between known positions. Include the Calendar example where a day has no reliable destination. Distinguish proposed examples from behavior that already ships. Keep one definition of each rule.

## Steps

1. Land the guidance as a focused groundwork commit. Follow [agent maintenance](../../.agents/references/agent-maintenance.md) and the [guidance contract](../../.agents/AGENTS.md). Check that contributors reach the principles from the UI skill and examples from Where's existing guidance path. Run `./sync-agents` then `./sync-agents --check` and inspect the generated diff and size checks.
2. In a second commit, use the editor's explicit user choices to update the existing draft binding synchronously. Compare old and new values by field and region. Pass an editor-only presentation input into [RegionSummaryCard](../../Where/WhereUI/Sources/Primary/RegionSummaryCard.swift). Card Designer also supplies a style override, so that override cannot identify this editor. Keep one card surface, tilt subscription, artwork request and layout. Replace the broad fade with a radial mask between old and new security print colors, sharing the existing paths. Measure the stamp center in card coordinates and expand to the farthest corner in about 330 ms. Missing art or geometry shows the selected color immediately.
3. Extract the inert seal drawing from the welcome stamp for reuse. Leave its replay control, burst, cancellation lines and arrival lifecycle in place. Size the entire drawing proportionally, including fixed offsets. Reserve a small, noninteractive sample in each glyph section heading. Allow the heading to wrap above the grid at large text sizes. Use the same draft ink and glyphs as the arrival. Animate only the newly selected detail with one brief press and release. Hide decorative copies from accessibility. Keep the choice controls' labels and selected traits.
4. Keep sizing and motion in the region picker style. On rapid picks replace the effect with the latest choice. A new region, disappearance or static motion drops any old ink immediately. Loading artwork, picking the same value, going Back and reopening stay still. Preserve [onboarding](../../Where/WhereUI/Sources/Onboarding/OnboardingView.swift) and [Settings](../../Where/WhereUI/Sources/Regions/RegionsSettingsView.swift) commit and cancel behavior.

## Acceptance and verification

R-07 passes when both guidance routes work and the shared text is usable without knowing Where. For R-01 and R-08, mount each host, change color A → B → C, repeat C, change each glyph and move to the next region mid-press. The last draft wins, the sample matches a real arrival and the card count never rolls. Cancel and reopen Settings, then save and reopen. Only saved changes persist. Repeat in static mode and verify the selections remain evident.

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

If old ink survives or tilt work doubles, disable the editor effect at its input and check draft changes with the single live card first. Keep the guidance commit intact and rerun the interruption and unchanged-arrival checks before enabling the effect.

## Scope and decisions

[US-01](README.md#user-stories) · [R-01, R-07 and R-08](README.md#requirements) · [X-01 through X-04](README.md#not-required-and-explicitly-avoided). Apply the [shared checks](README.md#implementation-checks) alongside the checks above.

The owner selected idea 2 on December 18, 2026. [Q-01 and Q-02](README.md#questions-and-resolutions) cover the horizon and guidance placement. The mechanics here are proposed [design decisions](README.md#shared-decisions).

## Progress

- [ ] Publish the principles and examples in their respective guides.
- [ ] Connect the editor-only ink and seal to both hosts.
- [ ] Verify acceptance, record evidence, review and publish.

## Execution record

No implementation or runtime checks yet.

## Resume point

When implementation is requested, start with the two guidance paths in step 1.

## Outcome

Pending implementation.
