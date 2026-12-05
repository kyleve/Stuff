# 01 — Present a moving tooltip above clipped content

- Status: ready
- Depends on: None
- [Overview and decisions](README.md#questions-and-resolutions) · Q-05, Q-06

## Deliverable

A developer can put `.tooltipContainer()` around a view hierarchy and present interactive content from a descendant.
A button in a clipped, scrolling child can display a larger card outside its bounds.
Moving the target slides the same card.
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

Proposed Swift usage, omitting style and layout overrides.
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

The proposed optional bound target carries caller data and a rectangle in the modified view's local coordinates.
An optional point inside it can steer the tip during a drag.
Clearing the target dismisses.
The caller can derive the rectangle from the selected descendant's measured bounds.
For a single control, allow the source to use its own bounds.
Keep the local selection authoritative.
For a measured descendant, derive placement from the latest bounds separately from any pending request to reveal an offscreen selection.
Use typed source data.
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
Let outside interaction reach underlying controls and scroll gestures.
A simultaneous dismissal must ignore taps inside the card and respect a newly selected target in the same interaction.

### 3. Fit the card after measuring it

Use the host's safe bounds by default.
Allow a caller to supply a smaller usable rectangle for the target point in host coordinates, so Where can apply its pane rules.
Measure at the bounded width, prefer above, flip below if necessary, then use the roomier side with a bounded scrolling body.
Reserve space for the tip and outer margins.
Clamp the body horizontally, slide the tip along its edge clear of the corners and aim back into the source.
When neither side of a tall tile fits, allow partial overlap.
Aim at a visible strip within the tile and lay the card toward the larger free area.
Keep the target identifiable and controls reachable.
Keep the pointer off the user's finger when space allows.
Recompute on size, content, direction and anchor changes.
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

- [ ] Land the host, rendering, usage and tests as verified groundwork.
- [ ] Record checks, review the diff and publish.

**Execution record and outcome.** Not started.

**Resume point.** On execution request, start with the clipped hosted case. Pass its proven coordinate and dismissal contract to [02](02-day-inspection.md).
