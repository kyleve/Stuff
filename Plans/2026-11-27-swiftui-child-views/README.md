# Give SwiftUI children names and predictable homes

A maintainer looking for the region picker's tap behavior used to find a long
button inside the file for the entire picker. Pulling out just the label would
leave the hit area, selection animation and accessibility state behind. The
[region row](../../Where/WhereUI/Sources/Regions/RegionPickerRegionRow.swift)
now has its own file. Someone selecting a region still taps the same row and
edits the same draft.

[PR #593](https://github.com/kyleve/Stuff/pull/593) merged the migration on
November 28, 2026. **The code landed. One acceptance check remains.** The
maintainer deferred trying the interactive day-count card through Siri or
Shortcuts on a physical iPhone. [Plan 04](04-where-composition.md#resume-on-a-test-iphone)
explains how to finish [STU-352](https://linear.app/kve/issue/STU-352).

## Planning checkpoint

On November 27 the maintainer requested an audit of the rule introduced in
[PR #576](https://github.com/kyleve/Stuff/pull/576), clarified how to count
buttons and authorized fixing all confirmed findings. The Installer pilot
tested both size thresholds. After that, the three remaining groups could
proceed independently. The individual PRs linked from the plans preserve the
review and test records. Most closed when the combined change landed through
#593. No further extraction is planned in this series.

| Order | Status | Where to look |
| --- | --- | --- |
| [01 · Installer pilot](01-installer-pilot.md) | complete | Why the button moved and its sheet stayed on the page |
| [02 · Shared modules](02-shared-modules.md) | complete | Navigation, drawing, capture fixtures and shared controls |
| [03 · Where features](03-where-features.md) | complete | Pickers, editors, Settings, galleries and widget rendering |
| [04 · Where screens and system hosts](04-where-composition.md) | blocked | State across layout changes, app launch, extensions and the device check |

On December 2 we repeated the [declaration counts](#implementation-audit)
at the baseline, merge and later main revision `e7f6b738b`. The app test
results below come from the migration runs.

## How to decide where a child belongs

Start with the component someone sees or interacts with. Count the nonblank,
non-comment lines inside its formatted body, including branches and attached
modifiers. The [UI guidance](../../.agents/skills/building-ui/SKILL.md#swiftui-view-extraction)
owns the ongoing rule.

| Body size | Decision | Example after extraction |
| --- | --- | --- |
| Under 5 lines | No extraction required | The four-line icon helper stays in [FeatureShareSource](../../Where/WhereUI/Sources/Settings/FeaturePreviews/Evidence/FeatureShareSource.swift). |
| 5–19 lines | Name the child and keep it beside its parent | The seven-line Other Builds button lives with [UpdatePage](../../Shared/InstallerKitUI/Sources/UpdatePage.swift). |
| 20 lines or more | Give the named child its own file | [FeatureShareSource](../../Where/WhereUI/Sources/Settings/FeaturePreviews/Evidence/FeatureShareSource.swift) is exactly 20 lines. |

A count alone cannot tell who owns a view. Two branches of one layout can
share a private child. A public screen, a reusable control or a snapshot
entry point can need its own file even when its body is short. Check callers
and measure the parent again once its children have moved.

Keep state where its lifetime makes sense. A button can ask a page to open
a sheet. The page can then keep the sheet open even if the button
disappears. A system dialog can also depend on seeing native actions
directly in its builder. [Privacy confirmation](03-where-features.md#why-privacy-confirmation-stays-native)
shows what can go wrong there.

## Stories and requirements

**US-01.** A maintainer can find a child by name and predict where to edit it.

**US-02.** People using an app, widget, snippet or shared screen see the same
content and can still interact with it, including through accessibility.

All four plans apply the same requirements and exclusions.

- **R-01** serves US-01. Name each qualifying child. Count the complete
  control, including an action or intent, and use the final body for placement.
- **R-02** serves US-02. Keep public entry points, state, bindings,
  environment, modifier order, identity, accessibility, navigation and the
  lifetime of work and cancellation intact.
- **R-03** serves both stories. Review every confirmed finding, including
  previews and fixtures. Resolve overlapping hits to the same component,
  explain retained boundaries and verify changes in the owning tests or host.
- **X-01** excludes product changes, public API redesign, state migrations
  and replacing reference images to hide unintended differences.
- **X-02** excludes permanent lint or CI enforcement and repository-wide
  formatter changes.

## Questions and review

**Q-01 · closed November 27. Does every long closure need a view?** The
merged rule applies to rendered children. A toolbar builder can contain
several items and a drawing callback can contain no child at all. Checking
their callers led to retaining framework methods, typed builders and
modifier APIs while reviewing the views inside them. The [audit](audit.md)
uses this distinction for R-01 and R-03.

**Q-02 · closed November 27. Should we extract nested labels first?** The
maintainer corrected the initial approach. Start with the whole button.
For example, the region row already had a name. Its 23-line label sits
inside a 34-line button, and the complete body measures 39 lines with setup.
Moving the row intact resolved all three observations. The
[button inventory](buttons.md), pilot and R-01 reflect that decision. R-03
also records the request to address every confirmed finding.

The November 27 review checked both thresholds, traced representative
callers and matched the pilot to hosted and image tests. SwiftFormat lint
passed. The declaration and builder totals from `51d7cbfbf` held after
[PR #592](https://github.com/kyleve/Stuff/pull/592) landed. Review of the
next three plans used the pilot measurements, checked suite names and
identified overlapping changes. The inventories below use the newer
[baseline](https://github.com/kyleve/Stuff/tree/5b1747d01ddb5a3392d5b0499d6f5e3784613f01).

## Implementation audit

The [original migration records](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-27-swiftui-child-views) list the commands used to select, record and compare snapshots as each group of views moved.

The [source index](audit.md) starts with 194 helpers in 88 files. Of these,
124 measured 5–19 lines and 70 measured at least 20. WhereUI accounted for
150, shared packages for 40 and the intent and share extensions for four.
The scan also located 1,206 builder closures, 335 branch expressions, local
values and 30 direct siblings. These overlap. Adding their counts would
overstate the number of children.

The source, [button](buttons.md) and [small named view](small-named-views.md)
tables identify 320 distinct files as review subjects. That count excludes
extra links to callers, examples and the separate list of preserved APIs.
The review grouped 81 shared paths,
116 for Settings, Developer, widgets and snippets, 83 for composition,
extensions and feature flows, and 40 for the remaining region, resolution,
presentation, recovery and fixture work. The numbered plans summarize
decisions by owner. The indexes preserve the original locations.

| Measurement | Before · `5b1747d01` | Merged · `46cd3ca1d` | Later main · `e7f6b738b` |
| --- | ---: | ---: | ---: |
| Tracked Swift files | 1,615 | 1,687 | 1,730 |
| Qualifying helpers explicitly returning `some View` | 194 | 0 | 0 |
| Large named bodies flagged by filename | 34 | 0 | 1 |
| Retained modifier and protocol declarations | 14 | 14 | 14 |
| Small named bodies in matching files, for caller review | 113 | 117 | 134 |
| Explicit buttons of at least five lines, measured separately | 111 | 90 | No later count |

The [declaration recount](recount.md) reproduced the first five rows. The
November 28 merge audit also matched the button count at the last source
change, `7827acd18`. Some callers now share a button. Of the 90 remaining
expressions, 86 directly render a named view's button. The
[other four](buttons.md#what-happened-to-the-buttons) serve two mutually
exclusive Inspector actions and two native confirmations.

The later flag is `OnboardingRecordingSettings`. Its
[11-line body at merge](https://github.com/kyleve/Stuff/blob/46cd3ca1de603d7df964422ff208f65ad8a9d6c9/Where/WhereUI/Sources/Onboarding/OnboardingRecordingChoice.swift#L59)
fit beside its parent. The [onboarding redesign](https://github.com/kyleve/Stuff/pull/418)
added styling. [Device naming](https://github.com/kyleve/Stuff/pull/575)
added a name field and error display. By `e7f6b738b` the
[same body](../../Where/WhereUI/Sources/Onboarding/OnboardingRecordingChoice.swift)
took 31 lines and still shared its parent's file. That change followed
this migration. The scan cannot certify every inline child or decide
ownership on its own.

### Verification

The [execution record](https://github.com/kyleve/Stuff/pull/618) and
[merged PR](https://github.com/kyleve/Stuff/pull/593)
record 429 passing behavior tests and 53 passing snapshot tests in the
broad run. Images were compared with recording disabled. Focused runs
covered Inspector and Periscope interactions, gallery focus, image export
and pixel placement. SwiftFormat and architecture checks passed. The
Periscope formatting repair passed the Swift layout checks.

[Plan 02](02-shared-modules.md) records the native shared-tool interactions.
[Plan 03](03-where-features.md) covers the privacy dialog.
[Plan 04](04-where-composition.md) separates the Photos, WidgetKit and
RegionViewer results from the unverified device path.

After merge, [PR #619](https://github.com/kyleve/Stuff/pull/619) added the
region row to the shared guidance and documented the revision carried by the
[Settings confirmation](../../Where/WhereUI/Sources/Settings/AGENTS.md).
Guidance sync, its check and skill validation passed. That follow-up is complete.
