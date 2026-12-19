# Motion in Where

## Outcome and scope

A traveler switches from Calendar to Timeline. They can follow October’s colors into the ribbon and spot the particular visit they’re reading. When editing a trip, they can tell that changing New York’s last day also moved California’s arrival. Finishing the last correction gets a single, satisfying stamp.

These six changes extend the care already given to the flight banner, arrivals, changing day counts and location card order. The biggest gesture belongs to a change of perspective. A finger lifting off a date needs only a small response.

## Four motion principles

[Phase 00](00-motion-principles.md) puts the four rules in [building-ui](../../.agents/skills/building-ui/SKILL.md#motion-principles) and the examples in [Where’s presentation guide](../../Where/Guidance/presentation.md#motion-in-where). Here is how the proposed app changes apply them.

| Principle | Application in Where |
| --- | --- |
| Match the motion to the meaning | A date outline settles on release. The All clear seal presses only after a correction succeeds. |
| Keep the person in control | A third color choice replaces the second ink spread. Save never waits for a flourish. |
| Design the still version too | Brackets identify a stay even when their position updates instantly. The linked destination stays named. |
| Preserve framing when the same data changes form | A shared travel day moves from its month to the same date on the ribbon. A planned day with no recorded counterpart fades with the grid. |

## Execution order

[STU-383](https://linear.app/kve/issue/STU-383/use-motion-to-keep-dates-in-view-and-confirm-changes-in-where) tracks the series. The audit numbers preserve the original selection. The plan numbers give a suggested delivery order.

| Plan | Audit | Outcome | Work |
| --- | --- | --- | --- |
| [00 · Motion principles](00-motion-principles.md) | — | Give contributors shared rules and concrete Where examples. | [STU-383](https://linear.app/kve/issue/STU-383/use-motion-to-keep-dates-in-view-and-confirm-changes-in-where) |
| [01 · Region ink and seal](01-region-ink.md) | 2 | Try ink on the card and a glyph in the seal. | [STU-384](https://linear.app/kve/issue/STU-384/show-region-appearance-changes-in-the-card-ink-and-arrival-seal) |
| [02 · Linked stays](02-linked-stays.md) | 3 | See the other stay affected by an edit. | [STU-385](https://linear.app/kve/issue/STU-385/show-which-neighboring-stay-moves-with-an-edited-travel-day) |
| [03 · Day inspection](03-day-inspection.md) | 8 | Feel the date pin once when lifting a finger. | [STU-386](https://linear.app/kve/issue/STU-386/mark-the-date-pinned-when-a-calendar-scrub-ends) |
| [04 · All clear](04-all-clear.md) | 4 | Recognize the final successful correction. | [STU-387](https://linear.app/kve/issue/STU-387/stamp-all-clear-after-the-last-issue-is-resolved) |
| [05 · Timeline position](05-timeline-position.md) | 6 | Locate the displayed visit in the year. | [STU-388](https://linear.app/kve/issue/STU-388/mark-the-stay-in-view-on-the-pinned-year-ribbon) |
| [06 · Calendar ↔ Timeline](06-calendar-timeline.md) | 1 | Follow recorded days between representations. | [STU-389](https://linear.app/kve/issue/STU-389/carry-recorded-days-between-calendar-and-timeline) |

## Review focus

- [Choosing the right motion](00-motion-principles.md#what-a-contributor-should-be-able-to-decide) Can someone outside Where decide when to stay quiet, add a flourish or carry a mark between views? The shared guidance must stand on its own.
- [Shared dates and gaps](06-calendar-timeline.md#which-marks-can-move-together) Can someone follow the shared 15th without making a plan look recorded? The grid contains more information than the ribbon.
- [Two paths to All clear](04-all-clear.md#what-earns-a-stamp) Could a failed correction or late scan stamp the wrong opening? The screen can look empty before confirmation.
- [Reading position](05-timeline-position.md#which-dates-count) Does leaving a short edge row unmarked make the midpoint rule predictable? Selecting a nearby row could highlight the wrong visit.

## Planning checkpoint

- December 18, 2026 · the owner requested all six ready app phases, one PR per step. [Phase 00](00-motion-principles.md#execution-record) is complete. This delivery order replaces the original single-PR plan.
- Published through [06](06-calendar-timeline.md#execution-record). Use the six PRs for the remaining hands-on checks.
- December 18, 2026 · Device review of [#753](https://github.com/kyleve/Stuff/pull/753) showed the month strips losing their connection to the dates. The owner requested a refinement in that PR. [Phase 06](06-calendar-timeline.md#device-review) now starts from the weekday cells. Recheck the handoff in both directions on the updated build.
- December 18, 2026 · After reviewing the weekday transition, the owner chose the [spring fold](06-calendar-timeline.md#spring-fold) for #753. Recheck the fold and the ribbon’s landing in both directions on the new build.
- Codex integrated the six steps in the original checkout with independent reviews. Each PR has a separate implementation commit and a record of the checks against its parent. See the [delivery record](#review-and-delivery).

## Planning horizon

[Phase 00](00-motion-principles.md) comes first at the owner’s request. All six [app plans](#execution-order) retain their numbers and implementation detail. For those phases, start with local changes, exercise the shared year geometry in 05 and then use it in 06. Only 06 depends on another delivery. Recheck the remaining assumptions after each phase, especially the measured ribbon before 06 and any changes to the Year host before resuming.

## User stories

| ID | As someone using Where, I want to… |
| --- | --- |
| US-01 | See how my choices will look on my card and at arrival before saving. |
| US-02 | Know when editing one stay changes its neighbor. |
| US-03 | Tell which date stayed open when I lifted my finger. |
| US-04 | Know when I’ve finished the last correction. |
| US-05 | Distinguish this visit from other trips to the same place. |
| US-06 | Keep track of the same dates when switching views. |

## Requirements

| ID | Observable result | Story and owner |
| --- | --- | --- |
| R-01 | Both appearance editors show the selected ink and glyphs without replaying an arrival. | US-01 · [Region ink and seal](01-region-ink.md) |
| R-02 | Duration, travel date and the neighbor whose switch is on agree with the current draft, including opt-out. | US-02 · [Linked stays](02-linked-stays.md) |
| R-03 | A successful scrub release settles once on the last valid day. | US-03 · [Day inspection](03-day-inspection.md) |
| R-04 | Only a successful Resolve action with a fresh, empty result can stamp the visible All clear screen once. | US-04 · [All clear](04-all-clear.md) |
| R-05 | The pinned ribbon and rail identify the same displayed recorded stay. | US-05 · [Timeline position](05-timeline-position.md) |
| R-06 | Eligible overview switches carry the same recorded dates both ways, preserving lanes, gaps and independent scroll positions. | US-06 · [Calendar ↔ Timeline](06-calendar-timeline.md) |
| R-07 | Contributors find the four principles in shared UI guidance and concrete applications in Where. | All stories · [Motion principles](00-motion-principles.md) |
| R-08 | Interruptions leave the latest state usable. Passive updates stay quiet. Static and accessible presentations convey the same outcome. | All stories · [01–06](#execution-order) |

## Not required and explicitly avoided

- **X-01 · Outside scope.** Other audit ideas, a Year in Review experience, changes to existing flight, arrival, count and ordering effects, and a general animation framework are unnecessary.
- **X-02 · Preserve behavior.** No new persisted motion history, domain calculations, scan protocol, write, preference, navigation destination or forced scroll. No change to save, cancel or correction semantics.
- **X-03 · Preserve agency.** Never block input or delay a data change for motion. No extra accessibility stops, haptics per scrubbed day or queued celebrations after an interruption.
- **X-04 · Preserve style ownership.** Avoid duplicate rendering of interactive surfaces, ad hoc theme checks and new raw system motion reads in feature views.

## Discovery and evidence

On December 18 the owner chose the six experiences from a motion audit. The examples illustrate intent. Source inspection at the checkpoint revision and existing fixtures establish the current owners. Timing and perceptual quality still require live checks.

| Observation | Consequence for the design |
| --- | --- |
| The [region editor](../../Where/WhereUI/Sources/Regions/RegionAppearanceEditor.swift) previews a normal card. The [arrival stamp](../../Where/WhereUI/Sources/Primary/RegionWelcomeStamp.swift) uses a different drawing. | A small sample beside the controls makes a glyph choice visible without simulating an arrival. |
| The [stay editor](../../Where/WhereUI/Sources/Forecasting/PlannedStayEditor.swift) exposes candidates separately from enabled moves. [Inspection](../../Where/WhereUI/Sources/Primary/CalendarInspection.swift) distinguishes dragging from pinned state. | Observe the user action where its meaning is known. A view appearing or a date changing is ambiguous. |
| [ResolveModel](../../Where/WhereUI/Sources/Resolution/ResolveModel.swift) removes dismissed rows locally. The [scene scan](../../Where/WhereUI/Sources/Model/YearReportModel.swift) also reacts to other changes. | Correlate one local result and one fresh scan. Exclusive causation during concurrent sync cannot be proven. |
| [YearView](../../Where/WhereUI/Sources/Year/YearView.swift) switches live branches. The [band](../../Where/WhereUI/Sources/Primary/YearRibbonBand.swift) draws by day and lane. | Share measured positions. Preserve independent restoration and drop the drawing when a match is unavailable. |

The [inspection series](../2026-12-04-where-calendar-tooltips/README.md) established the existing gesture. [Year in Review](https://github.com/kyleve/Stuff/pull/744) is a separate proposal. The repository's [pinned Xcode](../../.xcode-version) is 27.2. Local presentation code, tests and contracts suffice for this design. It makes no new external API or availability claim.

### Ordering and cancellation

These visual effects can be discarded. They own no write, navigation transition, retry or resource handoff. The existing [Where specifications](../../Where/Specifications/) retain their guarantees. For 04, a presentation token records intervening invalidations at publication. Test both completion orders, invalidation between redraws and reentry against controlled inputs. For 06, test late geometry and superseded switches. No new protocol model is needed for these local observations. Reassess before changing coordination outside the view layer.

## Shared decisions

The selection and guidance scope come from the owner’s December 18 request and answers. After the guidance phase, the app delivery order, midpoint rule, timing, geometry and feedback mechanics are design proposals. Tune them against the acceptance examples. The draft and report remain authoritative even if the animation never runs.

Keep motion local to its component and resolve style values in [WhereStylesheet](../../Where/WhereUI/Sources/Shared/WhereStylesheet.swift). Follow the [shared presentation contract](../../Where/WhereUI/Sources/Shared/AGENTS.md) and [MotionIsStatic](../../Where/WhereUI/Sources/Shared/MotionIsStatic.swift). Respect system feedback settings. Use a single light impact only for successful release and final resolution, independent of spatial movement. Keep captures silent and settled. Flat retains its matte treatment. Standard shares the existing surfaces and tilt work.

## Implementation checks

For guidance checks, see [phase 00](00-motion-principles.md#acceptance-and-verification). For app phases 01–06, read the [Where](../../Where/AGENTS.md), [WhereUI](../../Where/WhereUI/AGENTS.md), affected source and [test](../../Where/WhereUI/Tests/AGENTS.md) contracts. Follow [building-ui](../../.agents/skills/building-ui/SKILL.md), [running-tests](../../.agents/skills/running-tests/SKILL.md) and [Swift conventions](../../.agents/references/swift-conventions.md). Keep affected module documentation and previews current.

- Run the numbered commands from the repository root. Extend the named suites with the stated cases. Use mounted Swift Testing fixtures and observable conditions for transitions. Avoid fixed sleeps. Run `./swiftformat --lint` for Swift changes, `./sf-symbols --lint` for symbol changes and `./xcstrings --lint` for catalog changes.
- For R-08 and X-01 through X-04, compare matched fixtures before and after in Standard and Flat, light and dark, with large text, Reduce Motion and Differentiate Without Color. Check VoiceOver labels, order, focus and actions. Interrupt each effect, leave and reopen. Confirm the latest state is correct and no input or duplicate feedback is pending.
- Review snapshots for layout and settled states. Record matched normal and reduced-motion runs with the same device, data, scale and framing for motion review. Check haptics on device. Document settings, revisions, results and remaining gaps in the numbered record. Review the completed diff and publish one PR for each application phase.

## Questions and resolutions

- **Q-01 · closed.** Which plans need implementation detail now? This blocked the horizon. On December 18 the owner chose all six. Integrated into the [planning horizon](#planning-horizon) and each [numbered plan](#execution-order), covering R-01 through R-08. Closed after [both reviews](#plan-review) on December 18.
- **Q-02 · closed.** Where should the four principles live? This blocked R-07. On December 18 the owner chose repository-wide guidance with examples in Where. Integrated into the [principles](#four-motion-principles) and originally assigned to 01. Closed after [both reviews](#plan-review) on December 18. The owner subsequently requested a separate first phase, so [00](00-motion-principles.md) now owns R-07.

## Plan review

December 18, 2026 · source `ed870e06b` · overview and all six detailed plans.

- An independent reader reviewed each page before consulting the overview. Clarified the two editor hosts, switch state, date outline, first accepted scan, midpoint and eligible tiles. Added a stay-versus-flight comparison and the August figure. A second read confirmed the explanations and figure at 760 and 380 pixels. Simplified the remaining timing sentence in 02 to specify one emphasis per edit.
- A separate technical reviewer traced the stories, dependencies, exclusions, source, acceptance checks and figure. A second reviewer checked Resolve ordering. Rechecked the in-memory save fixture in 02, the accepted-result token and same-turn failure cases in 04, and scroll offsets in 05. The reader also rechecked 04. Verified the final card measurement against the padding in `PresenceJourneyRow` and added checks for a gap and a joined plan.
- Verified local links, review targets, suite references and the acyclic dependency from 06 to 05. All six passed the initial review. No open questions or deferred requirements.
- This is a plan review. Timing, native rendering, scrolling performance, VoiceOver and tactile feedback remain to be verified during implementation.

### December 18 guidance split

An independent reader prompted a direct comparison of recorded and planned visits in 00. The card and seal distinction now precedes the editor example in 01. A separate technical reviewer confirmed the guidance routes and R-07 ownership. Rechecked the examples and corrected the entry stamp’s fallback against `EntryStamp` and `RegionSummaryCard`. Verified links and dependencies at `091c6cbd9` with this revision. Both phases passed the revised plan review. Phases 02–06 retain the original review.

## Review and delivery

[Planning PR #745](https://github.com/kyleve/Stuff/pull/745) introduces plans 01–06 at [`d94352dc890164ad06b4a3e8d4a4048587568625`](https://github.com/kyleve/Stuff/commit/d94352dc890164ad06b4a3e8d4a4048587568625). The [revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63) separates phase 00 from 01 and guides the first delivery. The PR includes phase 00 in [`847aa7ee4`](https://github.com/kyleve/Stuff/commit/847aa7ee47813f6aa0a4c2e13f83d37549fe79df). On December 18 the owner requested one PR per application step. Each delivery builds on the prior branch, starting above #745.

- [01 · Region ink and seal](01-region-ink.md#execution-record) · [PR #746](https://github.com/kyleve/Stuff/pull/746) · [`7afcb3766`](https://github.com/kyleve/Stuff/commit/7afcb376616dfc9fb7cde13b7e7aca673d0eed5f) from [the revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).
- [02 · Linked stays](02-linked-stays.md#execution-record) · [PR #748](https://github.com/kyleve/Stuff/pull/748) · [`221b48039`](https://github.com/kyleve/Stuff/commit/221b48039e0fb5240975151b58b54f55df3d2e92) from [the revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).
- [03 · Day inspection](03-day-inspection.md#execution-record) · [PR #749](https://github.com/kyleve/Stuff/pull/749) · [`7e5f24a9f`](https://github.com/kyleve/Stuff/commit/7e5f24a9f8507e4c74479b8d6174451f1b3a4e21) from [the revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).
- [04 · All clear](04-all-clear.md#execution-record) · [PR #750](https://github.com/kyleve/Stuff/pull/750) · [`702257f3e`](https://github.com/kyleve/Stuff/commit/702257f3e493d9ba54a364c0349b171bb4347d23) from [the revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).
- [05 · Timeline position](05-timeline-position.md#execution-record) · [PR #751](https://github.com/kyleve/Stuff/pull/751) · [`c021d274b`](https://github.com/kyleve/Stuff/commit/c021d274be942d1b0f4c55ddc77c2024ebf8b0c4) from [the revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).
- [06 · Calendar ↔ Timeline](06-calendar-timeline.md#execution-record) · [PR #753](https://github.com/kyleve/Stuff/pull/753) · [`12998c95f`](https://github.com/kyleve/Stuff/commit/12998c95f5200ee16dc58a8f1ef325f25ca3b147) from [the revised plan](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

## Outcome

Phase 00 delivered the shared guidance. The linked application phases describe the behavior, simulator results and remaining device checks for each PR.
