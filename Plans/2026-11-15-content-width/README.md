# Content width

On a wide iPad, a Locations card could stretch across the whole pane. Calendar
months grew just as wide. Narrowing the whole screen would also pull in the
background, scroll indicator and navigation bar. We wanted people to keep
scrolling anywhere in the pane while reading a shorter line of text.

Where now centers the padded content in a column that normally stops growing
at 600 points. In a 1,200-point pane that leaves 300 points on each side. In a
320-point pane the column can use all 320 points. Each pane makes that
calculation independently, so the same screen works in a split layout.

[PR #506](https://github.com/kyleve/Stuff/pull/506) merged all five steps on
November 16, 2026, in [`7a253841d`](https://github.com/kyleve/Stuff/commit/7a253841d6de9edcf5438ee7b2af07c80364e265).
The PR shows the same Appearance settings fixture before and after the change.

## Planning checkpoint

The user requested the original layout change, expanded the rollout during
review and then asked for two corrections to test coverage. All five steps are
complete. There is no pending implementation or review in this series.

On December 2, 2026, we checked the record against the merge and main at
`e7f6b738b` as part of the requested documentation revision. The test results
below belong to the original work on `codex/content-width`. The revision
compared source, tests and Git history without running the app.

[STU-331](https://linear.app/kve/issue/STU-331/center-main-screen-content-with-inherited-width-policies)
tracks the request. The original search covered 328 issues including archives.
The last recorded issue update was In Review before merge. This history does
not establish its current Linear status.

## Outcome and scope

The choice of helper depends on who already owns scrolling.

| Screen | Where the limit belongs |
| --- | --- |
| Calendar, Elsewhere, Locations and the full Timeline | Apply `.whereContentRoot()` to padded content inside the existing scroll view. These screens keep their positions, measurements and gestures. |
| A simple scrolling page, such as license text | Use `.whereScreenRoot()` to supply scrolling and padding. A screen can also adopt `WhereScreen` for the same default body. |
| A native Settings form or region list | Apply `.whereFormRoot()` to the container. Extra space goes into the side margins so native sections and scrolling still work. |

The [WhereUI guide](../../Where/WhereUI/README.md#content-width) documents the
current API. The [stylesheet](../../Where/WhereUI/Sources/Shared/ContentRootStyle.swift)
keeps the limits fixed across themes and text sizes. Padding counts toward
each limit. A native row can be narrower still because the system adds its
own margins inside the column.

## User stories and requirements

**US-01.** A reader on a wide device can follow a calendar or a stack of cards
without scanning the full width.

**US-02.** A screen author can choose a width once and let descendants
inherit it without wrapping their existing content in another closure.

| ID | Agreed behavior | Story | Step |
| --- | --- | --- | --- |
| R-01 | Center and limit existing padded content with `.whereContentRoot()`. | US-01 | [01](01-content-width.md) |
| R-02 | Offer regular (600 points, default), wide (900) and fluid (available width) through `.whereContentWidth(_:)`. | US-02 | [01](01-content-width.md) |
| R-03 | Use the nearest width override. Keep view identity and scroll position when it changes. | US-02 | [01](01-content-width.md) |
| R-04 | Use regular width on the four main screens. Preserve Calendar zoom and align Timeline's header with its rows. | US-01 | [01](01-content-width.md) |
| R-05 | Diagnose nested roots with a debug assertion. Pass inner content through in release. Keep siblings independent. | US-02 | [01](01-content-width.md) |
| R-06 | Supply a scrolling helper with configurable padding. Keep the native scroller for forms and lists. | US-02 | [02](02-screen-roots.md) |
| R-07 | Extend the limit to selected screens and check them with existing images and focused layout tests. | US-01 | [02](02-screen-roots.md) |

## Exclusions

- **X-01.** The first rollout left Settings, onboarding, sheets, maps and
  Timeline excerpts alone. Review added selected Settings and onboarding
  views, Explore Features, region editing and picking, and licenses. A new
  sheet can start an independent column. There was no blanket change to
  sheets, maps, media previews, excerpts, other data editors, the app icon
  grid or the shared InstallerKitUI layout in App Updates.
- **X-02.** The basic content modifier adds no scrolling, padding, clipping,
  height limit or navigation. Only the separate screen convenience supplies
  scrolling and padding.
- **X-03.** The feature needed no new dependency, persistence change or
  public layout API. A debug-only testing hook lets hosted tests observe the
  nesting diagnostic.

## Discovery and evidence

Calendar illustrated why a single frame around the screen would fail.
Its zoom overlay positions each month relative to a content origin. If that
origin moves inward with the column, the overlay loses the left margin.
[CalendarScrollView](../../Where/WhereUI/Sources/Primary/CalendarScrollView.swift)
therefore measures the outer frame. The month stays in the narrower frame.

Timeline had the opposite problem. Its year ribbon can sit above the scroll
view. Narrowing only the rows would leave the ribbon wider than the dates it
summarizes. [PresenceTimelineScroll](../../Where/WhereUI/Sources/Primary/PresenceTimelineScroll.swift)
applies the same limit to the pinned ribbon. When the ribbon scrolls with the
rows, they share one column.

Locations already kept navigation above the choice of panes. That let us
limit cards and empty states inside each pane. Later,
[#622](https://github.com/kyleve/Stuff/pull/622) sized the panes to the Duo
fold. The pane still determines the space available to its content.
[Step 05](05-onboarding-test-review.md) traces the later onboarding redesign.

## Questions and decisions

The user settled Q-01 through Q-10 on November 15, 2026, and Q-11 and Q-12
on November 16. All are closed. The last two changed which tests we kept.

| ID | Status | Decision and effect |
| --- | --- | --- |
| Q-01 | closed | Start with the four main screens (R-04, X-01). |
| Q-02 | closed | Put the column inside each existing scroller (R-01, X-02). |
| Q-03 | closed | Cap wide at 900 points and let fluid use all available space (R-02). |
| Q-04 | closed | Pass width choices down to descendant roots (R-03). |
| Q-05 | closed | Offer a modifier so callers can keep their existing content structure (R-01). |
| Q-06 | closed | During implementation the user asked for a diagnostic or a safe fallback on nesting. We used both, depending on the build (R-05). |
| Q-07 | closed | Accept the reviewed one-pixel shifts in Locations and keep the two frames ([01](01-content-width.md)). |
| Q-08 | closed | Add screen helpers, configurable padding and native containers, then expand adoption (R-06, R-07). |
| Q-09 | closed | Remove the four new sets of landscape images. Keep existing images and hosted measurements ([02](02-screen-roots.md)). |
| Q-10 | closed | Integrate main and drop repeated variants while keeping distinct layout cases ([03](03-main-integration.md)). |
| Q-11 | closed | Restore the five iPad accessibility annotations removed in that reduction ([04](04-accessibility-coverage.md)). |
| Q-12 | closed | Drop the hosted onboarding landscape test after review. Keep scrolling and the images, and state the resulting gap ([05](05-onboarding-test-review.md)). |

## Execution order and horizon

Each step is complete. Counts describe the revision checked at that step.
The selections overlap and changed during review.

| Step | What we learned or changed | Recorded checks |
| --- | --- | --- |
| [01. Center the main screens](01-content-width.md) | Two frames preserve the origin Calendar needs. | 717 WhereUI tests and 325 captures passed. |
| [02. Extend the policy](02-screen-roots.md) | Native rows need additive gutters. Large onboarding text needs vertical scrolling. | 723 WhereUI tests passed. The 366 captures preceded the last scrolling fix, then all 13 onboarding captures passed again. |
| [03. Integrate main](03-main-integration.md) | A shell image caught a Settings change outside the screen fixtures. The team narrowed five suites from 71 captures to 53. | 684 WhereUI tests and 220 distinct captures passed across the selections. |
| [04. Restore annotations](04-accessibility-coverage.md) | Five iPad annotations answered a different question from large text. | All 58 captures in the five suites and both catalog tests passed. |
| [05. Remove a fragile test](05-onboarding-test-review.md) | The remaining images cannot prove that a landscape reader can scroll to the last line. | Both catalog tests and 11 onboarding captures passed. |

## Initial plan review

The November 15 review checked the requirements, exclusions, layout ownership
and proposed checks against `2193072f6a1c988f797c77c14c3b6cf0923d8ca0`.
Repository source was enough to identify the Calendar origin problem. The
plan was ready with that constraint and no open product decisions. Hosted
measurements and image review followed during implementation.

## Review and delivery

The [original review notes](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-15-content-width) include the commands used to compare the image changes and run the layout checks at each step.

The merge is the easiest way to see the final scope. Compared with its
parent `6676b36bc`, it updated 84 PNG references, deleted 13 and added none.
The 18 new landscape references from step 01 disappeared in step 02. The
separate reduction in step 03 removed 18 existing images, of which step 04
restored five. Main had already removed 65 others.

Only plan text changed between the final reviewed source `8404606da` and
the merge. The step records preserve the original commands, review findings
and limits. Later changes to the annotation renderer and onboarding fixtures
mean those counts and image hashes apply to the recorded revisions.
