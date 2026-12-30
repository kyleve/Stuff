# Where Year in Review

## Outcome and scope

Where can tell you how many days you spent in a region. It takes some work to see the rhythm of the year. On January 1, open last year's review at the top of Locations. Watch the months unfold, with planes on flight dates. Advance once and the days you spent in your first primary region lift off the calendar and gather around a passport stamp.

![Illustrative 2026 calendar with eight flight days. Its 231 California dates gather around a passport stamp, leaving July gray.](illustrations/calendar-to-stamp.svg)

Tap the stamp to send each mark back to its date. Explore your other primary regions, a surprise drawn from your history when one stands out, and detected flights. Finish with every named region stamped together. The [illustrative itinerary](01-year-facts.md#worked-year) explains the picture. The middle frame illustrates the path. The [motion sequence](02-review.md#the-calendar-becomes-the-first-stamp) describes the timing.

Close midway and Continue takes you to the furthest chapter reached across your synced devices. Each January only the new review appears on Locations. Older years keep their progress in Settings → Report year, where you can also replay a finished or dismissed review. Each December you can also look at this year so far. Corrections appear the next time you open the review.

## Review focus

- [From grid to ring](02-review.md#the-calendar-becomes-the-first-stamp) Can someone recognize the same dates in both views? This is the moment that ties a passport stamp to their own year.
- [A worthwhile surprise](01-year-facts.md#which-fact-deserves-a-chapter) Would the evidence support the wording if recording stopped for a day?
- [Flight history](01-year-facts.md#what-must-wait-for-739) What must be true after #739 for an overnight journey to count once?
- [Returning on a second device](03-progress.md#two-devices-offline) Can late progress undo a deliberate dismissal?

## Planning checkpoint

- Planned 2026-12-18 on `codex/where-year-in-review` against [b6fffd1be](https://github.com/kyleve/Stuff/commit/b6fffd1be7bd90cc9271e72ce584b0ba8417a833). Planning only. [STU-382](https://linear.app/kve/issue/STU-382/add-a-cinematic-year-in-review-to-where) tracks the owner's December 18 request for the combined experience, including trivia.
- Updated 2026-12-22 after merging [63f7d273f](https://github.com/kyleve/Stuff/commit/63f7d273fb8ccb5e9b7f1701e26ae1a843180a1c). Refreshed source and test paths, shared library links and protocol references. The design and implementation hold are unchanged.
- Handoff in [draft PR #744](https://github.com/kyleve/Stuff/pull/744). Both plan reviews and the follow-up checks on progress and rollover are complete. The only [deferred decision](#q-05) concerns shared flights.
- Implementation is on hold by request. After [#739](https://github.com/kyleve/Stuff/pull/739) lands, [revise 01](01-year-facts.md#resume-point) against the merged history and [revisit 02](02-review.md#resume-point). A new request is needed to implement.

## User stories

| ID | As someone who uses Where, I want to… |
| --- | --- |
| US-01 | Discover my year on January 1, see where my time went and check the dates behind a surprising number. |
| US-02 | Pause, continue on another device and put the invitation away without losing access. |
| US-03 | Revisit older years after fixing my records and see this year taking shape each December. |

## Requirements

| ID | Required outcome | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | Offer only the most recently completed year's review at the top of Locations from January 1, including before the first new-year fix. | US-01 | [01](01-year-facts.md), [04](04-entry-points.md) |
| R-02 | List all eligible past years with their progress under Settings → Report year. Add the current year through today only from December 1 through 31. Keep the report selection unchanged. | US-03 | [01](01-year-facts.md), [03](03-progress.md), [04](04-entry-points.md) |
| R-03 | Let people advance, go back, inspect a month, replay, close or finish at their own pace. Return to the originating screen. | US-01, US-02 | [02](02-review.md), [04](04-entry-points.md) |
| R-04 | Unfold the whole calendar with flight markers. Move the first primary region's actual dates into its stamp. Open each primary in passport mode with a reversible calendar. End with all named stamps and consistent totals. | US-01 | [01](01-year-facts.md), [02](02-review.md) |
| R-05 | Distinguish recorded days, named regions, clear changes and detected flights. Respect gaps, overlaps and incomplete evidence. Show flight dates. | US-01 | [01](01-year-facts.md), [02](02-review.md) |
| R-06 | Occasionally reveal a personal fact grounded in the records. Skip weak or repetitive trivia. | US-01 | [01](01-year-facts.md), [02](02-review.md) |
| R-07 | Rebuild on each opening. Keep an open review stable across normal edits, imports and sync. Discard retired account data. | US-02, US-03 | [01](01-year-facts.md), [02](02-review.md), [03](03-progress.md), [04](04-entry-points.md) |
| R-08 | Preserve Where's themes, region artwork and readability. Choreograph haptics with motion. Make the whole experience usable with VoiceOver, large type and Reduce Motion. | US-01, US-02 | [02](02-review.md), [04](04-entry-points.md) |
| R-09 | Sync the furthest reached chapter, completion and card dismissal. Early close keeps Continue, even after Back or offline use. Finish or explicit dismissal retires the invitation and preserves Settings access. | US-02 | [02](02-review.md), [03](03-progress.md), [04](04-entry-points.md) |

## Not required and explicitly avoided

| ID | Category | Boundary and reason |
| --- | --- | --- |
| X-01 | Not required | Sharing, audio, notifications, new sensors, distance and hours. The story can be told through existing records. |
| X-02 | Explicitly avoided | Changing the active report year, editing history, counting future plans or saving a frozen annual report. People expect their corrections on reopening. |
| X-03 | Explicitly avoided | A review-specific flight detector, deduplicator or guessed route. The history and review need to agree. |
| X-04 | Explicitly avoided | Timed page turns, progress tied to animation frames and treating early close as completion. Reading time belongs to the viewer. |

## Context and discovery

The December 18 design discussion combined a calendar-led story with passport chapters. The owner especially valued the transition from the whole year to the first region. Preserve the moving marks as the link between when and where. The interactive example used synthetic dates. Its counts, timings and layouts are reproduced here as design inputs. They establish the intended experience, with native performance and feel still to verify.

Opening a year is a read. Continuing a story is a separate choice about where in it to start. This lets the same newly corrected year open at a familiar chapter on another device without syncing a copy of its contents.

## Research and evidence

Source inspection at `b6fffd1be`, with [Xcode 27.2](../../.xcode-version) and [Tuist 4.200.5](../../.mise.toml) pinned in the repository. These decisions concern the owner's design and Where's own contracts. No external API behavior or research is needed to justify them.

| Observed today | Design consequence |
| --- | --- |
| [DayPresence](../../Apple/Apps/Where/WhereCore/Sources/Days/DayPresence.swift) stores a set. [YearReportDetails](../../Apple/Apps/Where/WhereCore/Sources/Reporting/YearReportDetails.swift) includes configured primaries and the input for Elsewhere. | Preserve shared dates, use [local day rules](../../Apple/Apps/Where/Guidance/dates.md) and avoid ordering a set. Use the owner's configured regions in place of a fixed top two. |
| [Calendar zoom](../../Apple/Apps/Where/WhereUI/Sources/Primary/CalendarZoomTransitionState.swift) pairs measured targets. [EntryStamp](../../Apple/Apps/Where/WhereUI/Sources/Primary/EntryStamp.swift) already draws Where's seal. | Reuse the drawing vocabulary and measure each date for this transition. Calendar zoom alone moves whole tiles. |
| [Locations](../../Apple/Apps/Where/WhereUI/Sources/Primary/LocationsScreen.swift) has distinct empty and loaded paths. [Report year](../../Apple/Apps/Where/WhereUI/Sources/Settings/VisibleYearSettingsView.swift) controls the shared year. | Cover both paths and give the archive its own eligible years query. |
| [#739 at b99a706](https://github.com/kyleve/Stuff/tree/b99a706774bd83bc9fdbc52b9b19f49e41a03d55/Plans/2026-12-18-where-flight-journeys) proposed shared journeys. The PR was open during discovery. | The merged source and tests must settle [Q-05](#q-05). Its draft behavior is insufficient evidence for a counting rule. |

### Ordering and cancellation

An obsolete read cannot replace a new opening. A retired transition cannot play feedback or move focus. Exercise these bounded viewer cases with controlled completions. No store coordination changes are needed for 01 or 02.

[Store serialization](../../Specifications/Where/StorePerformSerialization/README.md) covers transactions and [post-write reconciliation](../../Specifications/Where/PostWriteReconcile/README.md) covers journal effects. Neither establishes that two disconnected devices converge. In [03](03-progress.md#refinement-trigger) check that terminal actions dominate late progress and that retired writes fail. If deterministic merging under existing store rules suffices, exercise every ordering of the small examples. If a modeled guarantee changes or correctness depends on a new retry or handoff protocol, use [protocol verification](../../.agents/skills/tla-verify-protocol/SKILL.md) before deciding. No models changed or ran here.

## Execution order

1. [Build one account of the year](01-year-facts.md) for dated totals, evidence, eligibility and possible highlights.
2. [Turn the calendar into a passport](02-review.md) with a testable full-screen viewer, native motion and haptics.
3. [Continue on another device](03-progress.md) with minimal synced progress and explicit terminal actions.
4. [Invite people in January](04-entry-points.md) and connect the archive, rollover and replay.

## Planning horizon

Detail 01 and 02 together. Their shared example makes the motion and the arithmetic reviewable before integration. Both remain blocked until the post-#739 revision. Refine [03](03-progress.md#refinement-trigger) when real viewer events exist, then [04](04-entry-points.md#refinement-trigger) when sync behavior is demonstrable. Keep these files and the same open planning PR for subsequent work.

## Shared decisions

The owner's December 18 choices appear in the register below. The calendar replaces a separate title page and the passport becomes an interactive chapter. Refreshed history takes precedence over a frozen archive. Cross-device continuity rules out a device-only preference. The movement examples, highlight thresholds, native timings and storage approach are proposals to check against fixtures and the refinement triggers.

## Questions and resolutions

All owner answers below come from the December 18, 2026 design and planning discussion. The [review record](#plan-review) covers their integration. Closed entries were answered, integrated and rechecked on December 18. An open or deferred question remains blocking for the indicated work.

| Question | Status | Affected outcome | Impact and next action |
| --- | --- | --- | --- |
| [Q-01](#q-01) Which experience? | closed | R-03–R-06, R-08 | Integrated in 02. |
| [Q-02](#q-02) Which history? | closed | R-07 | Stable opening and refresh in 01–04. |
| [Q-03](#q-03) When does the card leave? | closed | R-01, R-09 | Exit behavior in 02–04. |
| [Q-04](#q-04) What counts as movement? | closed | R-05 | Movement cases in 01. |
| [Q-05](#q-05) How do shared flights count? | deferred | R-04, R-05 | Blocks implementation across the series. Revisit on merge. |
| [Q-06](#q-06) Where does progress live? | closed | R-07, R-09 | Sync requirements in 03–04. |
| [Q-07](#q-07) Which unfinished chapter wins? | closed | R-09 | Furthest progress in 02–04. |
| [Q-08](#q-08) What happens next January? | closed | R-01, R-02, R-09 | Single invitation and archive in 01, 03 and 04. |

### Q-01

The owner selected a [calendar opening, reversible stamps, flights and a stamped finale](02-review.md#how-it-works), singled out the first transition and requested occasional [trivia](01-year-facts.md#which-fact-deserves-a-chapter). This combines the two original directions. Keep the full interaction accessible with reduced motion.

### Q-02

The owner chose [current history on each opening](01-year-facts.md#steps) with the open story held steady. Store [continuation separately](03-progress.md#known-design-and-assumptions) so an import can change the next replay.

### Q-03

The owner chose [Continue after early close](02-review.md#when-the-viewer-changes-course). Finish or dismiss the card to retire it. The [archive remains available](04-entry-points.md#one-year-at-a-time).

### Q-04

The owner chose [clear region changes](01-year-facts.md#when-is-a-change-clear), skipping gaps and ambiguous sequences. Show detected flights separately. The examples translate that choice into test cases.

### Q-05

The owner identified [#739](https://github.com/kyleve/Stuff/pull/739) while considering overlapping detections. Wait for the merged implementation instead of selecting a fallback such as flight days or a lower bound now. On merge [compare completed history and calendar dates](01-year-facts.md#what-must-wait-for-739), record the cases and revise [flight presentation](02-review.md#flights-and-the-last-page). If the PR closes without landing, reopen this question with the owner. Recheck both reviews before readiness.

### Q-06

The owner chose [synced progress and dismissal](03-progress.md#two-devices-offline). Include completion across devices. Never let progress updates dislodge the open review.

### Q-07

Two disconnected devices can stop on different pages. The owner chose [the furthest chapter reached](03-progress.md#two-devices-offline) over the last deliberately viewed page. Going Back does not reduce progress. Check [settled chapter events](02-review.md#steps) and [merging after a correction](03-progress.md#questions-and-learning-needed) against that rule.

### Q-08

The owner chose [one new invitation each January](04-entry-points.md#one-year-at-a-time) over stacking unfinished years. Keep [earlier progress](03-progress.md#two-devices-offline) and offer Continue for those years in Settings. [01](01-year-facts.md#steps) checks just the most recently completed year for Locations.

## Plan review

Reviewed 2026-12-18 against `b6fffd1be`. Both independent reviewers started without the author’s conversation. The scope includes the whole series, the illustration and detailed steps for 01–02.

- Readability — A fresh reader read the four numbered pages separately before the overview. A plane obscured the example date, caption priority was unclear and the rollover link led to the offline conflict. Switched to February 18, showed how a missing July day breaks the run and separated the two scenarios. The reader rechecked these passages and the revised date, snapshot and preview explanations.
- Technical review — A second fresh reviewer traced the source contracts, example, failure paths and delivery order. Revised prior-history capture, multi-region dates, Flyover registration and checks. A time zone change can cross January 1 without a relaunch and two stores can share a generation. Added fresh date inputs, opening and generation guards and distinct test cases. Both readers rechecked the affected passages. No remaining material findings within the reviewed scope.
- Follow-up — Both reviewers rechecked the answers on furthest progress and one January invitation. Separated the case where only one device reached Flights from the case where someone went Back. Both examples keep Flights, even when the earlier chapter syncs last. The older review keeps its place in Settings at rollover.
- Verification — Checked relative links, heading targets, status and dependency order. Parsed the SVG and inspected 420 px and 1152 px renders. Recomputed the five region totals, all 365 tick positions, eight flight badges and the December cutoff from the worked year.
- Readiness — No executable plan is ready. [01](01-year-facts.md#resume-point) and [02](02-review.md#resume-point) are blocked by Q-05. [03](03-progress.md#resume-point) and [04](04-entry-points.md#resume-point) are outlines. Only the shared flight question is deferred.
- Limits — The drawing uses a fictional itinerary. Neither a still nor the interactive example verifies SwiftUI, motion on hardware, VoiceOver, haptics, performance or sync.

## Review and delivery

- [Planning PR #744](https://github.com/kyleve/Stuff/pull/744) proposes phases 01–04 at named revision [`c9e85eaa328fc824801ce7c1003dfa6e2edc8bfc`](https://github.com/kyleve/Stuff/tree/c9e85eaa328fc824801ce7c1003dfa6e2edc8bfc/Plans/2026-12-18-where-year-in-review). See [review focus](#review-focus).
- Implementation has not started. Keep revisions on #744 while it is open. [STU-382](https://linear.app/kve/issue/STU-382/add-a-cinematic-year-in-review-to-where) links to this plan. This revision records the sync and rollover decisions made after the issue was filed.

## Outcome

The design is documented for review. No app behavior has changed.
