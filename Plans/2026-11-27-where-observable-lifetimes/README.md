# Where observable lifetimes

If you leave Data halfway through a backup, the share sheet should never open over the next screen. If you leave Alerts just after changing tomorrow’s reminder, the new time should still take effect. Both screens need fresh state when they reopen. The work they start has different lifetimes.

The November 27 audit looked at 56 observable models in Where. The owner selected six changes. [PR #578](https://github.com/kyleve/Stuff/pull/578) merged five at [`fd274c719`](https://github.com/kyleve/Stuff/commit/fd274c719a185c222f021108111389e0eb98fcf3). The sixth model stayed on the scene report because both the Elsewhere tab and a Settings gallery use the same resolved visits. Sharing that work also preserves the place-name cache.

## Planning checkpoint

The December 2, 2026 documentation review compared the requested changes with the merge and the source and tests at `e7f6b738b`. Both phases are finished. No implementation or product decision remains in this series.

[STU-350](https://linear.app/kve/issue/STU-350/tie-where-presentation-observables-to-their-owning-views) tracks acceptance. The [November module audit](https://github.com/kyleve/Stuff/blob/e7f6b738b03000bbdce0b38473bdf13a990708da/MODULE_AUDIT.md#linear-reconciliation) records the merge. The implementation runs did not cover sharing on a physical device or a full interactive Flyover walkthrough. Record those results on the issue if performed.

## Design and execution order

| Phase | Plan | Result |
| --- | --- | --- |
| 1 | [01 — Settings destinations](01-settings-destinations.md) | Data owns the export request. Alerts saves preferences and hands scheduling to the session. |
| 1 | [02 — Elsewhere flow](02-elsewhere-flow.md) | Withdrawn after implementation. The scene still shares visits and place names. |
| 2 | [03 — Picker, editor, and confirmation](03-picker-editor-confirmation.md) | A Home search, a stay draft and an unconfirmed diagnostics choice each live with their presentation. |

## How to choose an owner

At the original audit revision, `c41708712`, opening Settings constructed both editing models even for someone who only wanted Appearance. The planner also loaded a Home picker before anyone opened it. Tying an unsaved stay to one layout would lose the draft when the device folded.

The [WhereUI ownership guidance](../../Where/WhereUI/AGENTS.md#observable-ownership) asks which screens need the same state, and for how long. A sheet can own one draft while the scene keeps the saved forecast. A view can stop showing progress while the session finishes applying a saved choice.

[ObservableHostingView](../../Where/WhereUI/Sources/Shared/ObservableHostingView.swift) creates a model after SwiftUI mounts the host. Rebuilding the view with a different factory keeps the existing model for that identity. The host therefore belongs inside the route that should start fresh and above any layout branches that should share the draft.

The host can show an empty first frame. Once the screen settles, a screenshot can check appearance. To check how long state survives, a test needs to mount a destination, leave and reopen it, or change its layout while work is pending. When a test fixture prepares artwork, progress or an error in advance, it passes that same model to the screen.

## User stories

| ID | Experience |
| --- | --- |
| US-01 | I can leave Data and retry an export. My saved alerts still take effect when I leave Settings. |
| US-02 | I see consistent visits in Elsewhere cards, days and maps as evidence changes. The proposed ownership change for this story was withdrawn. |
| US-03 | I can start a fresh Home search or diagnostics confirmation and keep an active stay draft when the layout changes. |
| US-04 | I can trace a screen to the code that creates its model and reproduce the same state in Flyover or a test. |

## Requirements

| ID | Story | What the plan called for | Plan |
| --- | --- | --- | --- |
| R-01 | US-01 | Cancel a dismissed Data export, suppress late results and allow a retry. | [01](01-settings-destinations.md) |
| R-02 | US-01 | Reload saved choices and authorization in Alerts. Apply reminders, summaries, issue alerts and the badge after dismissal. | [01](01-settings-destinations.md) |
| R-03 | US-02 | Transfer visit resolution and optional labels to the Elsewhere flow. Withdrawn under X-04. | [02](02-elsewhere-flow.md) |
| R-04 | US-03 | Give each Home picker fresh search, loading and error state. Keep saved Home in the shared forecast and tracked regions available to the editor. | [03](03-picker-editor-confirmation.md) |
| R-05 | US-03 | Create one draft per sheet. Keep it through nested navigation and preserve an active save across layout changes. | [03](03-picker-editor-confirmation.md) |
| R-06 | US-03 | Keep the pending diagnostics prompt local. The process applies and discloses the effective policy. | [03](03-picker-editor-confirmation.md) |
| R-07 | US-04 | Preserve identity through redraws and adaptive layouts. Reuse production entry points or inject the prepared model for deterministic captures. | [01](01-settings-destinations.md), [03](03-picker-editor-confirmation.md) |

## Exclusions

| ID | What stayed in place |
| --- | --- |
| X-01 | Archive and persistence formats, notification timing and permission policy, recording and reporting rules. |
| X-02 | Process, session and scene ownership of launch, compatibility checks, recording, the report and the forecast. Other screens and background work rely on them. |
| X-03 | Existing navigation, Settings, cards and maps. This work reused the existing host without a general state migration, new observation framework or launch performance target. |
| X-04 | After review, Elsewhere kept its scene owner and refresh behavior. [STU-228](https://linear.app/kve/issue/STU-228/make-locationnamer-cancellation-aware) covers cancellation when several callers share a geocoder lookup. |

## Questions and resolutions

During review the owner [kept the Elsewhere cache shared](02-elsewhere-flow.md) and asked for [cancellation when Data closes](01-settings-destinations.md). The [planner review](03-picker-editor-confirmation.md) also made the caller responsible for identifying each new sheet. All three decisions are reflected in the merged code.

## Plan review

On November 27 the initial review traced callers, recovery paths and fixtures. It readied Plans 01 and 02. Plan 03 began as an outline until the first phase showed how to test a mounted destination separately from a prepared capture. Plan 03 depended only on Plan 01, so its refinement at `41de638f0` still held after the owner withdrew Plan 02.

The original plan linked the [Swift conventions](../../.agents/references/swift-conventions.md) and [UI guidance](../../.agents/skills/building-ui/SKILL.md) for ownership, bindings and fixtures. The original planning checks covered 72 local links, 12 suite references, seven requirement mappings, dependency order and the structure of three proposed diagrams. They did not render those diagrams or exercise the app. The numbered plans describe the implementation that followed.

## Review and delivery

The [original test records](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-27-where-observable-lifetimes) include the suite selections and architecture checks used while the changes were under review.

These are the runs reported during [#578](https://github.com/kyleve/Stuff/pull/578). The runs overlap and describe different revisions. Snapshot recording was off. The December review inspected source and history without rerunning the app.

| Revision | Recorded evidence |
| --- | --- |
| Before withdrawal | 98 tests across 16 suites on iPhone 17 with iOS 27.2. Two snapshot runs passed 11 tests without changing reference images. Architecture passed 30 rule tests with no violations. SwiftFormat, SF Symbol lint and whitespace checks passed. |
| After restoring Elsewhere | 23 focused simulator tests, five snapshot tests and architecture checks passed. [Plan 02](02-elsewhere-flow.md#execution-record) separates the removed interaction test from current coverage. |
| After export and sheet review | 41 focused simulator tests and four snapshot tests passed. See [Settings](01-settings-destinations.md#execution-record) and [the planner and diagnostics](03-picker-editor-confirmation.md#execution-record) for what they exercised. |

The guidance update passed `./sync-agents` and `./sync-agents --check`. The WhereUI contract grew by 744 bytes. Validation covered 57 instruction files and 13 owned skills. The longest chain used 24,411 of 28,672 bytes.
