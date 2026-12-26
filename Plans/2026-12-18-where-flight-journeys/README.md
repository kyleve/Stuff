# One flight across recording devices

A traveler carries two phones on one flight. One phone confirms arrival. The other stops recording just short of the required ground observations. When that phone records again days later, Where shows the same wait on several dates. Opening the travel day reveals two different answers about arrival.

The traveler should see **one journey with a confirmed arrival**, including on the Locations banner of either phone while it is eligible. They can still inspect what each phone recorded. Arrival on one phone never makes the other phone's GPS points eligible for correction.

## What changes at each phase

This example uses invented days and phones. Both record a Monday flight and agree on locations near both ends. A has enough evidence to match the journey but too few slow readings to confirm arrival. Only B confirms arrival. Its readings reach A on Monday while the banner is still eligible. B records on Tuesday. A resumes on Wednesday. Assume there are no proposed edits.

| Same observation | Today | After 01 | After 02 | After 03 |
| --- | --- | --- | --- | --- |
| Monday in Resolve | Waiting, two statuses in detail | Same | Same | One confirmed journey, two recording details |
| Tuesday and Wednesday in Resolve | Waiting on both dates | Neither date shows this flight | Same | Same |
| A's Locations banner on Monday after sync | Waiting | Waiting | Waiting | Arrival supported |
| A's GPS points | Protected | Protected | Protected | Protected |

Phase 02 makes the match available to the app. Phase 03 uses it. If both phones later confirm arrival, the timeline still shows one flight. If they took different trips, a completed trip must never hide an unrelated wait.

## Review focus

- [Which days should appear?](01-review-dates.md#which-days-should-appear) Can we remove a false review without enabling an edit on a protected point?
- [Which recordings belong together?](02-match-recordings.md#which-recordings-belong-together) Would two flights sharing an airport or a layover collapse into one?
- [Where does a match live?](02-match-recordings.md#where-does-a-match-live) If later evidence rules out the match, can both trips reappear without undoing a write?
- [What changes on Locations?](03-shared-journey.md#what-changes-on-locations) Can a late update restore a waiting message after another phone has confirmed arrival?

## Planning checkpoint

- **2026-12-18 · Initial plan** at `027da04aa`, tracking [STU-380](https://linear.app/kve/issue/STU-380). The owner requested three phases after reviewing the diagnosis, then chose shared arrival banners for participating phones. Planning only.
- **2026-12-18 · Revision from `8e8eb2c13`.** The owner asked how to preserve both recordings and whether to save matches. Integrated [Q-04 and Q-05](#questions-and-resolutions) into 02 and 03, clarified the example in 01 and [reviewed the revision](#reconciliation-revision) for [PR #739](https://github.com/kyleve/Stuff/pull/739).
- **2026-12-18 · Execution.** The owner approved all three phases on [PR #739](https://github.com/kyleve/Stuff/pull/739) at `58487e399`. No GitHub feedback pending. [01](01-review-dates.md#progress-and-execution-record) passed its regression and review. The lead owns integration, checks and publication on `codex/where-flight-journeys-plan`. Phase 01 shipped to the PR as [0be705274](https://github.com/kyleve/Stuff/commit/0be705274bf282a40daaed3bcbb8826421aa8666). The matcher and test helpers returned the [phase 02 implementation](02-match-recordings.md#progress-and-execution-record) to the lead in this worktree. The integrated matcher passed review and tests. Phase 02 reached the PR as [912ace8e8](https://github.com/kyleve/Stuff/commit/912ace8e821ee0f89eef876e0863e44e04ee48d3).
- **Phase 03 · Complete** at [ef72681a2](https://github.com/kyleve/Stuff/commit/ef72681a2e8a0ebb6f78a9ab3046ac187401a475). The history, detail and Resolve helpers returned their screens and tests to the lead on the same branch and worktree. The lead integrated Locations and scheduling, verified the mounted behavior, reviewed the complete changes and published to PR #739. [Checks and limitations](03-shared-journey.md#progress-and-execution-record).

## Execution order and planning horizon

| Phase | Deliverable | Depends on |
| --- | --- | --- |
| [01 · Review dates](01-review-dates.md) | Stop multiplying pending reviews when ordinary GPS readings resume. | None |
| [02 · Match recordings](02-match-recordings.md) | Derive journeys in memory during a scan. Keep doubtful trips separate. | 01 |
| [03 · Shared journey](03-shared-journey.md) | Show the same arrival in Resolve, Locations and history. Keep each recording inspectable. | 02 |

Detail all three now. The replay isolates the date bug, the owner chose the shared display, and the existing scanner exposes both inputs needed for matching. The first fix can ship alone. Recheck the proposed matching limits against the phase 02 cases before connecting the screens. Revisit this horizon after each delivery or a change to the scan or banner contracts.

## User stories

| ID | Need |
| --- | --- |
| US-01 | As a traveler I want Resolve to show the days I flew, including real overnight travel, so ordinary days stay clear. |
| US-02 | Carrying two phones, I want both to agree about arrival while keeping separate flights distinct. |
| US-03 | Reviewing my history, I want to understand the evidence and change only the points I reviewed. |

## Requirements

| ID | Outcome | Story | Phase |
| --- | --- | --- | --- |
| R-01 | Only supported travel can put a pending flight on a sampled local day. Keep valid overnight reviews and existing restoration access. | US-01 | [01](01-review-dates.md) |
| R-02 | Match distinct recorders conservatively using time and both ends of the route. Identical evidence gives the same groups in any delivery order. | US-02 | [02](02-match-recordings.md) |
| R-03 | Present one journey with the latest confirmed arrival on both participating phones. Preserve uncertainty, notice duration and independent trips. | US-02 | [02](02-match-recordings.md), [03](03-shared-journey.md) |
| R-04 | Keep per-device progress, routes and manual editing available. Show one historical event per completed journey and preserve supported days and regional totals. | US-01, US-03 | [02](02-match-recordings.md), [03](03-shared-journey.md) |
| R-05 | Every correction still needs the exact reviewed evidence on its own recording. Preserve pending protection, restoration, dismissal, counts and stale-write checks. | US-03 | [01](01-review-dates.md), [02](02-match-recordings.md), [03](03-shared-journey.md) |
| R-06 | A match lasts only as part of a scan result in memory. Rebuild it from the available evidence on a fresh scan. A mistaken match can split without either phone losing a recording or needing a repair. | US-02, US-03 | [02](02-match-recordings.md), [03](03-shared-journey.md) |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | Never store or sync inferred flights or matches. Reconciliation must never edit, delete or mark recordings as superseded. | Each phone can continue recording. No migration, new sync protocol, backup change or manual cleanup is needed. |
| X-02 | Never combine GPS tracks into a route, infer a landing from silence, relax ground tests or transfer correction authority. | A phone can stop recording or travel separately. |
| X-03 | No matching by date, region label or device name alone. No airport database, flight number or manual merge workflow required. | Two flights may share all those labels. |
| X-04 | Keep private archives, screenshots, identifiers, actual routes and replay files out of Git and GitHub. | Invented examples can exercise the same decisions. |
| X-05 | Keep reconciliation specific to flights. No generic matching framework, background cleanup service or separate cache. | Other kinds of evidence may have different rules for identity and freshness. |

## Discovery and evidence

The December 18 report asked why a completed flight also appeared pending on multiple days. A temporary simulator check at `5341c226f` replayed a transformed GPS window through the production analyzer and review logic. It reproduced two device assessments on the travel day and one repeated pending assessment on two later days. Omitting the later local readings removed both extra days. Omitting conflicting callbacks in a separate diagnostic replay allowed that recorder to confirm arrival. Deleting observations is never part of the fix.

This evidence establishes how the symptom arose. The replay used synthetic regional attribution and did not exercise live sync, phone hardware or any proposed change. Source inspection at `027da04aa` confirmed the same decision paths. These are app policies, so no external assumptions about aircraft or GPS hardware are needed.

| Current owner | Consequence |
| --- | --- |
| [Trajectory analyzer](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightTrajectoryAnalyzer.swift) and [assessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift) | Each recorder has its own departure identity, supported periods and last observation. That last observation can be much later than travel. |
| [Review assessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift) and [scanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) | A day with samples from any device can inherit an old wait. The same code also protects edits and suppresses overlapping suggestions. |
| [Year report](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift), [calendar](../../Apple/Apps/Where/WhereUI/Sources/Model/CalendarDayInspection.swift) and [timeline](../../Apple/Apps/Where/WhereUI/Sources/Model/PresenceJourneyItem.swift) | Live notices currently select the local recording. History removes repeated assessment IDs, so distinct recordings can survive as separate events. |

Keep [recording provenance](../2026-11-20-where-device-attribution/README.md) and [day inspection](../2026-12-04-where-calendar-tooltips/02-day-inspection.md) intact. Recheck the flight banner work in [PR #735](https://github.com/kyleve/Stuff/pull/735) before UI implementation. It is separate from this plan.

### What changes when sync arrives late?

Where stores observations and explicit [GPS corrections](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionCoordinator.swift). The [assessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift) infers each phone's flight again from the available observations. There is no stored flight to retire. A saved link between two inferences could outlive the evidence that justified it.

[Phase 02](02-match-recordings.md#where-does-a-match-live) makes the match part of the scanner’s existing in-memory result. Each phone can work offline. When both have the same visible evidence, rules, report context and evaluation time, they should derive the same journeys. A late pending reading cannot undo a confirmed arrival while the match holds. Contradictory evidence can split the journey on the next fresh scan, with both recordings still available.

[WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift) already connects store changes to scanner invalidation. It also refreshes derived data after imports. Keep that responsibility there. The new `MultiDeviceReconciliation` folder in WhereCore groups flight code only. Wait for a second concrete use case before deciding which rules other data could share.

Matching is a pure calculation on one snapshot. It adds no asynchronous owner, write, lock or retry. The existing foreground scheduler still handles status changes, including a deadline that passes during a scan. The existing [protocol specifications](../../Specifications/Where/README.md) cover separate coordination boundaries. Exercise reordered input, invalidated scans and stale actions with deterministic tests. Reassess model checking if implementation adds a coordination guarantee.

## Questions and resolutions

On December 18, 2026 the owner confirmed the outcomes below. Each answer was incorporated and closed after [review](#plan-review) the same day. None blocks execution. The matching limits remain engineering proposals to verify.

| ID | Status | Decision and impact |
| --- | --- | --- |
| Q-01 | closed | The owner accepted independent correction authority as a rule throughout. [R-05](#requirements) protects even a hidden pending recording. The protections appear in all three verification plans. |
| Q-02 | closed | The owner accepted overlapping travel and agreement at both ends. [Phase 02](02-match-recordings.md#which-recordings-belong-together) proposes conservative bounds and separate results on ambiguity. The examples check R-02 in both directions. |
| Q-03 | closed | The owner chose the same latest arrival on both phones over hiding the local wait or leaving contradictory banners. [Phase 03](03-shared-journey.md#what-changes-on-locations) revises the local-only display rule for R-03. |
| Q-04 | closed | The owner agreed to start with [flight-specific code in WhereCore](02-match-recordings.md#where-does-a-match-live). Keep both recordings intact even when they match (R-02, R-06, X-01, X-05). |
| Q-05 | closed | The owner chose [fresh scans and in-memory reuse](02-match-recordings.md#when-does-a-match-change). [Screens](03-shared-journey.md#what-if-the-evidence-changes) use one accepted result at a time (R-06). |

## Plan review

Reviewed against `027da04aa` on December 18, 2026. All three phases are in scope for executable detail.

- A fresh reader reviewed the numbered pages first. They identified ambiguity about restoration-only dates, observations outside supported travel and what survives dismissal. Revised the day examples, added a paired timing table and spelled out the surviving banner and review. The reader rechecked all four pages and found those points clear.
- A separate technical reviewer checked the revised design against the current scan, correction coordinator and UI callers. An accepted scan can change while Apply is suspended. Phase 03 now requires the latest dismissal-filtered result. It also carries journey identity through timeline anchors and handles the freshness deadline of a member outside the visible year. Rechecked the affected callers, guards, fixture sites and verification steps. The year-end test distinguishes a changing journey status from an unchanged device review.
- **Ready in sequence.** Checked relative links, review targets, dependencies and scope across all four pages. The proposed matcher and UI still need the synthetic tests, rendered examples and runtime checks specified in each phase. The Swift sketch illustrates ownership only.

### Reconciliation revision

Reviewed the four pages starting from `8e8eb2c13` on December 18, 2026.

- An independent reader could follow the match, later split and cold restart. They asked which phone qualifies across midnight and when sync occurs. Clarified the two banners at New Year, Monday’s sync, the completed-flight exception and what counts as supported travel. The reader rechecked those clarifications and the failure cases added during review.
- A separate technical reviewer traced scanner reuse, invalidation, restart and correction safety. They found that two departures can share an ID and that an active scene can miss a deadline during a slow scan. Phases 02 and 03 now distinguish departures by time and test a deadline that passes during a read. Phase 03 also covers failed saves with newer evidence and failed loads after switching years. Both reviewers rechecked the affected steps.
- Links, review targets and dependencies passed. These are source and plan checks. The new matching tests, simulated imports, UI checks and live sync remain unverified.

## Review and delivery

[PR #739](https://github.com/kyleve/Stuff/pull/739) contains the [initial proposal](https://github.com/kyleve/Stuff/tree/e78413b6df20ffefca08318acd7e9382cc1de4ef/Plans/2026-12-18-where-flight-journeys), the [approved revision](https://github.com/kyleve/Stuff/tree/58487e399ae9b3e59c2855db20ab02a2640065da/Plans/2026-12-18-where-flight-journeys) and the implementation of phases 01, 02 and 03. All three are complete. Each numbered page records its delivery and checks. [STU-380](https://linear.app/kve/issue/STU-380) remains in review while the PR is open.
