# 01 — Build one account of the year

- Status: blocked
- Depends on: None within the series. [#739](https://github.com/kyleve/Stuff/pull/739) must land and [Q-05](README.md#q-05) must be resolved in a plan revision.
- Shared context: [Overview](README.md)

## Deliverable

Each primary region gets a passport stamp with a tick for every date recorded there. When someone corrects a June visit, the next review should show that change in the calendar, the ring of ticks and the closing total together. A review already on screen keeps its original story. This phase supplies the read-only WhereCore facts behind those screens and a way to find reviewable years. The native experience follows in [02](02-review.md).

## Review focus

- [Counting movement](#when-is-a-change-clear) Could a day in two regions inflate the number of moves? Compare a crossing with a possible return.
- [Flight evidence](#what-must-wait-for-739) Can the same journey appear twice, or light up a day with no evidence?
- [Surprises](#which-fact-deserves-a-chapter) Could a gap in recording turn into a personal record?

## How it works

### Worked year

Reproduce this fictional 2026 history in tests. Start in California. Each entry gives the first date in the next region. Credit both places on that date, then only the new one until the next entry. Record every day through December 31. A star means a separate completed flight supported on just that day. California and New York are the configured primaries.

```text
Jan 01 CA    Feb 18 NV    Feb 25 CA    Apr 03 OR*   Apr 15 WA
May 03 CA*   Jun 01 NY*   Aug 02 CA*   Sep 08 NY*   Sep 27 CA*
Oct 12 NV    Oct 22 CA    Nov 24 WA*   Dec 06 CA*
```

Expect 365 recorded dates, 5 named regions, 13 changes and 8 flights. California has 231 days, New York 83, Washington 32, Nevada 19 and Oregon 13. The sum is 378 because 13 dates belong to two places. California appears every month except July. On December 18 the same history stops at 352 dates and 218 California days.

### When is a change clear?

Where records a set of places on a date. It cannot order two visits within that set. Count a change once when consecutive days with a single known place establish different endpoints. Allow one intervening day containing exactly those two places. The anchors establish the change, even though the crossing time is unknown.

| Consecutive dates, in order | Changes | Reason |
| --- | ---: | --- |
| CA → NY → CA | 2 | Two distinct boundaries |
| CA → CA + NY → NY | 1 | A single crossing is supported |
| CA → CA + NY → CA | 0 | A round trip is possible but unproven |
| CA → missing → NY | 0 | No continuity |
| CA → CA + NY → CA + NY → NY | 0 | Multiple mixed dates |
| CA → unknown + NY → OR | 0 | Unresolved evidence breaks the sequence |

Scan pairs of successive single-place anchors once. Reject longer spans, an extra name, unknowns, or a missing date. Restart at the next unambiguous anchor. Never bridge the start or end of the review. A flight is independent evidence. A flight between airports in one region can add a flight and zero changes.

### What must wait for 739?

Today a [flight assessment](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/FlightAssessment.swift) belongs to a recording source. Two phones on one plane can yield two assessments. [#739](https://github.com/kyleve/Stuff/pull/739) changes the unit used for completed history. The owner asked to wait for that work. No fallback count or matching policy has been selected here.

After merge, follow a completed journey from raw observations to the history consumer in the merged code. Record the revision, APIs, evidence window and tests in this plan. Use that same result for count, dates and details. Check agreeing and conflicting phones, two legs in a day, missing endpoints, pending arrivals, changed matches and a December 31 crossing. Resolve any remaining ambiguity with the owner before readiness.

The proposed year rule assigns a completed journey once by local departure day and marks supported dates within each displayed year. A flight leaving December 31 and landing January 1 could mark both days while adding one to December's year. In January's detail, label the flight as departing the previous year. Retain any uncertainty in arrival timing and keep supported travel distinct from later ground observations. [Calendar history](../../Apple/Apps/Where/WhereUI/Sources/Year/AGENTS.md) stays independent of dismissals in Resolve. Compare this rule with the merged history before adoption. Never infer a route from the order of two region names or count an open wait, a notice, a correction or an unsupported gap.

### Which fact deserves a chapter?

Proposed editorial rule for [02](02-review.md#give-one-fact-room-to-surprise). Offer at most one extra chapter. Use the first qualifying fact below. Reserve the highlight before choosing captions. Skip ties for a superlative. The thresholds are starting points for reviewing fixtures.

1. **A long run.** Find the unique longest run of at least 14 consecutive calendar dates with recorded presence in the same named region. A shared date can extend it. A missing date breaks it. Say “63 days in a row with a record in New York, June 1–August 2.” Avoid claiming exclusive or continuous residence. Skip a run that merely repeats the entire review.
2. **A busy month.** Compare the distinct named regions recorded in each finished month. Require one leader with at least three, and at least two finished months with evidence. Name the measure, for example “April brought you to three regions.” One region visited twice still counts once.
3. **A first in Where.** Compare with effective visits through the previous December 31. Require a successful comparison covering all available earlier history with at least one prior named visit. Find the first date this year with a name absent from that history. Omit this fact if there are multiple new names that day or unresolved observations before that date. A read failure must never appear as an empty history. Say “First recorded in Where” and give the date. Never claim a lifetime first.

For example, reserve the 63 days for the surprise and give New York a different caption about the September return. Remove July 1 and the June 1–August 2 run becomes stretches of 30 and 32 days. Recompute the leader across all regions. The old claim must disappear from both chapter and captions.

Return candidates with supporting dates, names and counts. The UI makes the selection once per opening and avoids repetition. A single-region leap year can simply end with “All 366 days recorded.”

## Context and constraints

[ReportReader](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift) reads year details and scan inputs in separate snapshots today. An import between those reads could give the stamp and flights different histories. [DataIssueScanner](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/DataIssueScanner.swift) also owns mutable scan publication. Opening an old review must leave that live state alone.

Follow the [WhereCore rules](../../Apple/Apps/Where/WhereCore/AGENTS.md), [day identity](../../Apple/Apps/Where/WhereCore/Sources/Days/AGENTS.md), [device rules](../../Apple/Apps/Where/WhereCore/Sources/Devices/AGENTS.md), [resolution](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md), [flight evidence](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md) and [test fixtures](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md). Use [Swift conventions](../../.agents/references/swift-conventions.md) and [running-tests](../../.agents/skills/running-tests/SKILL.md).

## Steps

1. **Reconcile #739 before writing code.** Perform the [flight review above](#what-must-wait-for-739). Update the shared requirements, fixture expectations and downstream chapters. Repeat both plan reviews. Wait for execution authorization.
2. **Capture one opening.** Extend the existing reader in `Apple/Apps/Where/WhereCore/Sources/Reporting`. Propose `review(for:asOf:)` returning an immutable, Sendable year value or no recorded year. Bind the existing resolver through [WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift). Use an injected clock and a fresh Gregorian calendar in the current zone for each availability query and opening. Pass it into the review aggregation as part of `asOf`. The [scope](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereScope.swift) may predate a zone change. Freeze that calendar and instant for the viewing.

   Capture the [store opening identity](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift) and use one `store.readSnapshot` with generation, pinned attribution, tracked membership, manual entries and removal-filtered [history](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift). Reuse the year details construction in `yearReportDetails(for:)` inside this single read. Retain surrounding flight evidence only for the merged detector. Clip review dates to January 1 through the earlier of today and December 31. Exclude future observations and forecasts. For an eligible year, capture prior comparison inputs here as described in step 4.
3. **Derive dates and totals.** Apply corrections and manual overrides through the normal aggregate. Use `YearReportDetails.report.days` as date keys. Preserve gaps, unknowns and excluded transit separately. Count dates with recorded presence once, including unresolved Other, excluding empty region sets. Use configured primary membership and join [Elsewhere](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift) by each parent region and child date. Children retain original report values. An unresolved Other stays unknown. For each date, union its configured primaries with its resolved Elsewhere names. Rank positive primaries by days, then catalog order. Keep every named region for the finale. Use `CalendarDay` arithmetic through leap days and zone changes.
4. **Build the remaining facts.** Evaluate the approved flight history against captured observations with the existing raw evidence rules. Resolve catalog names outside the store lock. For firsts, factor the earlier-history read out of `regionVisitHistory(through:resolvingWith:)`. Capture its inputs in step 2 whenever a first could be possible. Only resolve those earlier names after the snapshot is released and both stronger candidates have been ruled out. Reuse the traversal behind `visitedRegions`. It currently drops unresolved Other, so retain a separate uncertainty flag. Measure the cost on a large archive.

   Return dated membership, totals, flight facts, clear changes, eligible highlights, year, cutoff, opening identity and generation. Revalidate the request, opening and generation after asynchronous resolution before publishing. Separate stores can share the initial generation. Keep raw observations, endpoints without support and localized copy out of the public value.
5. **Find years without building stories.** Provide a bounded check for the [most recently completed year](README.md#q-08) and a separate historical years query for Settings. The invitation never falls back to older history. Use the same effective presence rule on date-bearing history and manual records. Avoid running a detector or resolving the catalog once per archived year. Deduplicate and order newest first. Recheck eligibility on open. A named Elsewhere visit alone qualifies. A plan, excluded-only year or flight marker alone does not. Pass failures through for retry. Document these read semantics in the [module README](../../Apple/Apps/Where/WhereCore/README.md).

## Acceptance and verification

Run from the repository root. Add deterministic tests under `Apple/Apps/Where/WhereCore/Tests` using `WhereServices.forTesting`, fake stores, fixed calendars and synthetic evidence.

| Scope | Procedure | Expected evidence |
| --- | --- | --- |
| R-01, R-02, R-04 | `./test WhereCoreTests` with the worked year, older manual-only, Elsewhere-only, unknown, empty, planned, leap and zone-change histories | Eligible years and exact dated totals agree. GPS rebuckets at read time. Manual dates stay fixed. Shared days retain both names. |
| R-01, R-02, R-07 | Keep the service alive while the injected local zone crosses January 1 at the same instant. Gate name resolution after the snapshot, then separately replace the store with one at the same generation and rotate the generation in place. | The next check uses the new local year without relaunch. Neither retired request can publish a value. Verify that no viewer or progress save follows in 03–04. |
| R-02, R-07, X-02 | Same suite with additive and authoritative edits, removal, a gated concurrent import, cancellation and a read failure | One coherent result or a retryable failure. An old value stays fixed. Reopening shows the correction. No mutation of report, scan state or history. |
| R-05, R-06 | Parameterize the movement table, tie, gap, baseline, unresolved history and quiet cases in the same suite | Independent change counts, a verifiable fact or no candidate. Test candidate eligibility here and final selection in 02. |
| R-05, X-03 | Add the merged journey cases from Q-05 to that suite. Pin expected counts and marked dates independently of the implementation. | Shared recordings agree with completed history. Calendar markers preserve evidence. No approval until cross-year and ambiguous results are specified. |
| X-01, X-02 | Inspect public values and data flow. Run `./swiftformat --lint` and `./test --architecture-only` for the service integration. | No new collection, stored annual report, SwiftUI dependency in Core or writes from review reads. Checks pass. |

## Recovery

Discard the entire value on snapshot conflict, cancellation or scope retirement. Stop cancelled or retired work. Surface and log read failures and let the person retry the whole opening against the current scope. A failed comparison cannot support a first. No partial review, scan publication, saved progress or history repair is needed from this phase.

## User stories and requirements

[US-01, US-02, US-03](README.md#user-stories) depend on [R-01, R-02, R-04–R-07](README.md#requirements) for eligible years, dated facts, movement, trivia and rebuilding. [Q-02](README.md#q-02), [Q-04](README.md#q-04) and [Q-05](README.md#q-05) govern the result.

## Not required and explicitly avoided

[X-01–X-03](README.md#not-required-and-explicitly-avoided) exclude extra tracking, report writes and a separate flight matcher. The movement and trivia rules above are conservative implementation proposals.

## Decisions and revisions

2026-12-18 — The owner chose a fresh read per opening and conservative changes. The request to await #739 supersedes choosing a local fallback for duplicate flights.

## Progress

- [ ] Resolve Q-05 and review the revision.
- [ ] Deliver coherent year facts, candidates and availability.
- [ ] Verify acceptance, review and publish.

## Execution record

Not started.

## Resume point

After #739 merges, inspect its merged history path and fill in [Q-05](README.md#q-05). Reconcile the review against that revision before seeking readiness. Execution awaits a new request.

## Outcome

Not started.
