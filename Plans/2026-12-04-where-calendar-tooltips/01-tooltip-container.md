# 01 — Present a moving tooltip above clipped content

- Status: complete
- Depends on: None
- [Overview and decisions](README.md#questions-and-resolutions) · Q-05–07

## Deliverable

A developer can put `.tooltipContainer()` around a view hierarchy and present interactive content from a descendant.
A button in a clipped, scrolling child can display a larger card outside its bounds.
When the control moves or the caller selects a nearby control in the same grid, the card slides into place and shows the current action.
This is independently testable groundwork for both calendar scales.

This delivers [R-01, R-02 and the shared part of R-07](README.md#requirements) for US-01–04.
[X-02](README.md#scope-boundaries) applies.
Broadway has no calendar dependency.
No global presenter or cross-window routing is needed.

## Host contract

Extend [BroadwayUI](../../Shared/Broadway/BroadwayUI/AGENTS.md) alongside [BScrollRestorationScope](../../Shared/Broadway/BroadwayUI/Sources/BScrollRestorationScope.swift).
A developer chooses the overlay layer by modifier placement.
A host above a scroll clip can draw past it.
A host inside a clip still respects ancestors above it.

Proposed Swift usage, omitting style and geometry inputs.
Only the container spelling is fixed.

```swift
NavigationStack {
    ScrollView {
        GridContent()
            .tooltip(target: $target) { target in
                Inspector(selection: target.selection)
            }
    }
}
.tooltipContainer()
```

The proposed optional bound target carries typed caller data, the full target rectangle and an optional point to steer the tip during a drag.
Measure a selected descendant in the modified view's local coordinates or use the control's own bounds.
Clearing the target dismisses the card.

Suppose only the last row of a month is visible in a short scroll view.
The tip must point to that row, even though the card itself can extend above the scroll view.
For a clipped source, also supply the visible viewport in the same coordinates, accounting for enclosing clips and controls that obscure the source.
The host resolves both rectangles together. It can use its own safe bounds when there is no inner clip.

The caller owns any pending scroll to an offscreen selection.
It can present a fresh target once the selection becomes visible, as in [day inspection](02-day-inspection.md#revealing-a-day-with-voiceover).
Erase heterogeneous content only at the shared host boundary if needed.

The host owns placement and transient animation.
The source owns selection, actions and their lifetime.
Render the current content at the host, explicitly passing any source-only environment values needed there.
Document the environment boundary, absence of a host (no presentation), nested hosts (nearest wins), and replacement (latest active source wins, displaced selection clears).

## Steps

### 1. Prove the boundary first

In BroadwayUI Sources and Tests mount a clipped scroll child inside a navigation stack and tab, with an actionable tooltip and a moving target.
Use a container-scoped coordinate space and resolve a live source anchor at the overlay.
Verify scrolling and resizing with the inner clip smaller than the card.
If native containers drop preferences or offsets, report the converted live rect through the nearest host's environment handle instead.
Retain only the approach that passes the mounted checks.
Include content updates with unchanged bounds.
Do not cache an action captured for the first target.

### 2. Own one presentation per host

Associate updates and teardown with a stable source lifetime.
Replacing a day in the same source updates in place.
A disappearing old source or finishing exit cannot dismiss a replacement.
Clear the binding on external dismissal.
During exit, keep the last visible geometry and content just long enough to animate out, immediately disable input and accessibility, then remove the view.
Handle loss of source, clipped-away anchors, nested containers and independent scenes.
Keep decorative layers inert.
Present the card as a partial overlay. Leave the underlying views mounted and updating.
Let outside interaction reach underlying controls and scroll gestures.
A simultaneous dismissal must ignore taps inside the card and respect a newly selected target in the same interaction.

### 3. Fit the card after measuring it

Intersect the target with the source viewport and the host's visible bounds to find where the tip can point.
If the intersection has no area, remove the card even if the full target is still inside the host.
Otherwise use the center of the visible portion or clamp the drag point to it.

Fit the **card** within the host's safe bounds.
Allow a caller to restrict these bounds to the unobstructed pane around the target point in host coordinates.
Keep the tip within the visible part of that pane. The source viewport limits the tip alone.
Measure at the bounded width, prefer above, flip below if necessary, then use the roomier side with a bounded scrolling body.
Reserve space for the tip and outer margins.
Clamp the body horizontally, slide the tip along its edge clear of the corners and aim back into the source.
When neither side of a tall tile fits, allow partial overlap.
Aim at a visible strip within the tile and lay the card toward the larger free area.
Keep the target identifiable and controls reachable.
Keep the pointer off the user's finger when space allows.
Recompute on size, content, direction, viewport and anchor changes.
Never resize the underlying scroll layout.

### 4. Draw and animate one shape

Provide a style input with sensible defaults for fill, corner and pointer geometry, spacing, outside stroke, two shadows and motion.
Join the chevron to the rounded rectangle in a single outline.
Support an opaque fill and a frosted backdrop with a caller-supplied tint color and opacity.
Use the same shape for the live material and tint, including the pointer.
Place the content above both layers. Applying the tint opacity to the whole tooltip would also fade its buttons.
Keep theme selection and the two Where opacity values in the caller.
Ensure the shadow pass leaves the interior clear so an opaque shadow mask cannot hide the backdrop.
Stroke wholly outside the fill, including the tip.
Cast a tight contact shadow and a wider, softer shadow from the silhouette.
Avoid a seam, a shadow on the text or clipping the stroke.
Use the actual tip as the scale origin.
Spring from smaller to full size while fading in, reverse on dismissal.
Animate placement, tip and size from the current presentation while moving.
Keep shell identity stable across targets.
Update data and actions immediately.
Reduce Motion uses opacity and immediate repositioning.
Allow a deterministic settled state for image capture.

### 5. Document and exercise the API

Add a preview beside the component.
Document usage and clipping limitations in the [module README](../../Shared/Broadway/BroadwayUI/README.md).
Follow [building-ui](../../.agents/skills/building-ui/SKILL.md), including accessible close/escape support and trait-aware defaults.
Use the existing shared host and TestHostSupport.
Keep the calendar and its theme matrix in 02.

## Acceptance and verification

Run from the repository root with the pinned Xcode and [running-tests](../../.agents/skills/running-tests/SKILL.md).

| Coverage | Procedure and observable pass condition |
| --- | --- |
| R-01, X-02 | Run `./test BroadwayUITests`. Hosted tests move the container inside and outside the clip and verify the visible and tappable extent changes. Exercise nesting, no host, two independent roots, rapid replacement, stale teardown and dismissal. One activation invokes the current action exactly once. |
| R-01, R-02, R-07 | In a small inner scroll view leave one row of the target visible. The tip stays on that row while a button outside the clip remains tappable. Scroll the target just outside the inner viewport but still inside the host. The card and its actions disappear. |
| R-02, R-07 | In the same bundle check geometry at all edges, supplied restricted bounds, right-to-left layout, size changes and oversized text. Check the tip still addresses the target, the body fits and long content remains reachable. Verify motion policy under trait changes. |
| R-02, R-07 | Move a mounted card over contrasting bands. The frosted fill picks up the changing backdrop through the body and pointer. The opaque fill blocks it. Change tint in place and verify the label, controls, stroke and both shadows retain their own opacity. |
| R-01, R-02, R-07 | Exercise the mounted example. Record opening, repeated movement, reversal during exit and dismissal at normal and reduced motion. Inspect the border and both shadows on light and dark surroundings. Outside scroll, another target and inside buttons must work without an extra tap. Verify that a clipped descendant's visible overflow is actually tappable. Verify VoiceOver escape and that dismissed controls disappear. Retain a clip or explicit observations. |
| Integration | Run `./swiftformat --lint` and `./test` against the actual implementation base. Inspect affected image changes. Plan 02 adds Where-specific visual references. |

## Recovery and progress

If the mounted case fails, reduce it to the failing boundary and repeat step 1 there.
Do not compensate with screen offsets or ship a second global path.
Keep the public API and tests together.
Record any interface adjustment in 02 before integration.

The December 4 user decision Q-05 sets the module boundary.
The same day's Q-06 adds a configurable glass fill within that boundary.
The source API above is a design proposal.

- [x] Land the host, rendering, usage and tests as verified groundwork.
- [x] Record checks, review the diff and publish.

**Execution record and outcome.** Implemented and reviewed in [PR #656](https://github.com/kyleve/Stuff/pull/656). The source passes the selection to the builder and owns the optional target binding. The host resolves the live anchor, measures the card at its final width and animates the same shell between selections. The caller supplies a scrolling fallback for long content.

On December 14, `./test --no-generate --skip-architecture --skip-host-tests --only BroadwayUITests --only WhereUITests/CalendarAttachmentTests --only WhereUITests/CalendarDayInspectionTests` passed on iPhone 17, iOS 27.2. The hosted checks include a button outside the scroll clip, selection changes with identical geometry, clipping away the target, replacement, nesting and an absent host. The geometry checks include a sliver at the edge of a pane. Review caught the need to lean the pointer near corners. A failing mounted check also showed that geometry can precede the binding observer. Dismissal now compares against the request that supplied the geometry.

**Resume point.** The host is available to [02](02-day-inspection.md). Its calendar snapshots exercise the theme and scrolling fallback. Physical gesture and assistive technology checks remain separate from the mounted checks.
