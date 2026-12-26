# Store daily presence, visited regions and GPS region attribution in Where

A traveler asking how many days they spent in California currently waits for Where to read a year of individual locations. Choosing a destination for a planned stay can read every location since recording began. Save the results that these questions actually need. After a correction, the answers must still agree with calculating them again from the original records.

## Execution order

| Phase | What changes | Linear |
| --- | --- | --- |
| [01 · Daily Presence](01-daily-presence.md) | One record per logged day serves counts, widget snapshots and date queries. | [STU-202](https://linear.app/kve/issue/STU-202) |
| [02 · Visited Regions](02-visited-regions.md) | One record per named region and year links to the days visited. The destination picker reads those links. | [STU-411](https://linear.app/kve/issue/STU-411) |
| [03 · GPS Region Attribution](03-gps-region-attribution.md) | A recorded GPS point can reuse its automatic region match when a reader needs individual locations. | [STU-412](https://linear.app/kve/issue/STU-412) |

Each phase works before the next one ships. Start with daily records calculated from today’s location history reader. Once 03 lands, the same reader can reuse GPS matches when calculating days and visits. All three tables sync when iCloud is enabled. They can arrive in any order.

## Why three tables?

Suppose the only two observations are in Las Vegas on June 1 and July 5 of the same year. Nevada is outside the tracked set. Where credits **Other** on both days, but Elsewhere can identify Nevada. Now a correction arrives that explicitly assigns Other to the June point. The report still counts two days of Other. The traveler has one named Nevada day left, and none through June 30.

![Illustration. Correcting June 1 to explicit Other drops Nevada’s June 1 link. The July 5 link, both reported days and both automatic GPS misses survive.](illustrations/nevada.svg)

The June day still exists. Only its link from Nevada disappears. A newer reset restores that link. Inferring visits from the report alone would miss both changes. The example uses the behavior in [ElsewhereResolverTests](../../Apple/Apps/Where/WhereCore/Tests/ElsewhereResolverTests.swift#L93-L127) and the [picker tests](../../Apple/Apps/Where/WhereCore/Tests/ReportReaderTests.swift#L48-L134).

## Review focus

- [Which day owns a point?](01-daily-presence.md#which-day-owns-a-point) Can an east-coast phone and a west-coast tablet sync without shifting a manual entry?
- [When is a saved result safe?](01-daily-presence.md#when-is-a-saved-result-safe) Can a stale row or a missing day change an answer before a sync notification arrives?
- [What if the correction is already being read?](01-daily-presence.md#what-if-the-correction-is-already-being-read) Can the picker recover without waiting for another edit or starting another round of saves?
- [Which days belong to Nevada?](02-visited-regions.md#which-days-belong-to-nevada) Does an edit remove exactly the unsupported links, including when the reported day stays equal?
- [What is the cost of a hit?](03-gps-region-attribution.md#what-is-the-cost-of-a-hit) Does a second point lookup save enough work once the first two tables are in use?

## Planning checkpoint

- 2026-12-25 · The user requested a separate phased plan on `main` for these three tables, Daily Presence first. Based on `04ee600398a170de52c5b326573f2a8fbb910a63`, independent of [the flight plan](https://github.com/kyleve/Stuff/pull/825).
- 2026-12-25 · At the user’s request, merged `main` at `6b5c2a776` into the planning branch and applied [PR #826’s summary format](https://github.com/kyleve/Stuff/pull/826) to all three phases. [Summary review](#phase-summaries) is complete.
- Handoff · [PR #827](https://github.com/kyleve/Stuff/pull/827) contains the [reviewed proposal](#review-and-delivery). All [decisions](#questions-and-resolutions) are integrated and [both reviews](#plan-review) are complete. Await an implementation request, then [start 01](01-daily-presence.md#resume-point).

## User stories

- **US-01** As a traveler, I want a count or a single date without loading every point in that year.
- **US-02** As someone choosing a destination, I want previously visited places to reflect my corrections, including places outside my tracked list.
- **US-03** As someone reviewing a map, I want the correct locations and edits even if my set of tracked regions changes.
- **US-04** As someone with two devices, I want syncing or restoring data to preserve the answers I would get directly from my records.

## Requirements

| ID | Story | Required outcome | Phase |
| --- | --- | --- | --- |
| R-01 | US-01 | Reuse final daily region sets for simple reads. Preserve multi-region days, logged transit, missing days, manual precedence and totals. | [01](01-daily-presence.md) |
| R-02 | US-01, US-04 | Bucket instants in the reader’s Gregorian time zone. Keep asserted calendar dates stable. Qualify day identities and links accordingly. | [01](01-daily-presence.md), [02](02-visited-regions.md) |
| R-03 | US-02 | Group named visits by region and year. Link stable daily IDs, derive distinct counts and honor inclusive cutoffs and Elsewhere rules. | [02](02-visited-regions.md) |
| R-04 | US-03 | Reuse the automatic tracked match or miss for a GPS observation. Preserve overrides, evidence, order in overlaps and live confidence rules. | [03](03-gps-region-attribution.md) |
| R-05 | US-01–04 | Sync each model with device attribution. For any local snapshot, return the result or failure of replaying that snapshot. Converge when the original records give one unambiguous result. | All |
| R-06 | US-01–04 | Bound routine refresh work to affected inputs. Measure reads, writes, storage and sync traffic against the preceding phase. | All |
| R-07 | US-03, US-04 | Keep original observations, edits, device cutoffs, user backups and existing compatibility protections intact. | All |

## Not required and explicitly avoided

- **X-01 · Not required.** No new screens, new trip or flight rules, reporting-zone preference, polygon optimization, or persisted annual totals, stays, suggestions or issues.
- **X-02 · Explicitly avoided.** No replacement of original evidence, manual history or correction revisions with calculated values. No inferred name becomes primary presence. No new GPS acquisition, current-location authority or arrival notifications from history.
- **X-03 · Explicitly avoided.** No second local-only database, rebuildable tables in backups, direct UI access to SwiftData, repair writes from readers, or reliance on the order of sync delivery. Keep personal locations and device identifiers out of fixtures, logs and review artifacts.

## Discovery

[ReportReader](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift#L37-L86) and [WidgetDataReader](../../Apple/Apps/Where/WhereCore/Sources/Widgets/WidgetDataReader.swift#L91-L115) independently fetch and aggregate a year. [WhereIntentReader](../../Apple/Apps/Where/WhereIntents/Sources/WhereIntentReader.swift#L20-L44) does so even for a single date when it needs the report. [The main year view](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift#L727-L754) needs map points too. A faster count alone cannot replace its detailed read.

Early independent architecture review followed a late correction through [LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift#L29-L78) and [ElsewhereResolver](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift#L89-L136). Both choose a winning revision. Keeping that choice together with the effective sample lets the resolver tell automatic Other from an explicit correction. Share report selection in 01 and revision selection in 02. A generic table framework would still leave each calculation responsible for different inputs, cutoffs and failure behavior.

### Shared decisions

The user chose three synced tables, stable links from each region-year to its recorded days and measurements for each phase on 2026-12-25. Keep the existing rules for deciding presence. Distinguish the installation that publishes a computed row from the recorder, original author and editor. A combined day has no single recorder.

The [planned flight changes](https://github.com/kyleve/Stuff/blob/d2faaea6af46f3010b3c7e31a8ea10d1be7eee45/Plans/2026-12-25-where-visit-flight-evidence/02-visit-presence.md) are independent. Use the implementation on the execution base. Whichever series lands second must reuse the store’s history access and maintenance scheduling, with separate verification for each result. If flight eligibility is active, feed the same assessed history into both day and visit calculations. Invalidate all changed dates, including earlier years, when a flight opens, closes, is superseded or is reclassified. Include changes caused by time passing or the clock moving back. An airborne point can still have a geometric match. Neither its match nor an arbitrary lookback decides presence.

### Planning horizon

Detail all three phases now. Their keys and ownership constrain the first delivery. Execute in order, verifying each on its own. After each phase, recheck the next one's callers and cost assumptions against the measured result. No dependency on an unmerged branch. Recheck the store boundary if [offline access work](https://github.com/kyleve/Stuff/pull/738) lands first.

## Research and evidence

A prior standalone test at `04ee60039` used an on-disk synthetic SwiftData store on a Mac. Two warm-ups preceded 15 alternating timed fetches per path with fresh contexts. Median fetch and decode took 120.71 ms for 8,419 observations and 4.51 ms for 359 precomputed day records. The generated daily sets matched. This comparison omitted fetching manual entries, applying corrections, checking freshness, writes, CloudKit and display. It motivates the order. It does not predict app latency.

The pinned [Xcode version](../../.xcode-version) is 27.2. Its SwiftData interface exposes transaction tokens, store identifiers, changed model IDs and updated properties. [Apple’s history guidance](https://developer.apple.com/documentation/swiftdata/fetching-and-filtering-time-based-model-changes) explains why missing history and lost deletion attributes require recovery. [Apple’s sync constraints](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) rule out relying on uniqueness and atomic relationship delivery. These contracts inform [verification](01-daily-presence.md#when-is-a-saved-result-safe). Real import timing and costs remain to be measured.

### How to measure each delivery

Use the last verified implementation without the new table as the control, starting from the execution base for 01. Use matching [optimized Where Development builds](../../Apple/Apps/Where/Guidance/installation.md) with the same hardware, zone, tracked set and deterministic source records. Include a sparse year, a dense year with 10,000 points, and ten years with old corrections. Keep generated inputs and expected answers identical across arms. Record revisions, device, OS, row counts, query and warm-up procedure.

For the sync trial use dedicated devices, a test account and clean Development App Groups containing only synthetic data. Follow [the installation matrix](../../Apple/Apps/Where/Where/README.md#L137-L153). Local installation defaults to local storage. Verify Development signing and environment before using `./Apple/Apps/Where/install --cloudkit`. Switching the same App Group can upload its existing history. Do not use the personal store or a production account.

| Compare | Record separately for each table |
| --- | --- |
| Reads | First open and first query, verified reopen, 30 alternating warm pairs after two warm-ups, first read after an append or a past edit. Report median and p95 elapsed time, fetched rows, geometry calls and competing work. |
| Maintenance | Time to rebuild and to save one change, source-write latency, peak memory, rows inserted, updated or deleted and transaction count. Repeat a no-op and a same-answer correction. |
| Storage | Compare settled store, side files, history and local verification bytes before and after backfill, a second zone, an edit and cleanup. Keep the same checkpoint conditions. |
| Sync | Measure initial backfill, one edit, an offline merge and an idle repeat. Compare CloudKit Console record changes and retry diagnostics with directional device network traces over the same isolated windows. Subtract an idle control. Label device-wide traffic and payload estimates separately. If per-table transfers cannot be isolated, report the gap. |

Check each result against the expected fixture and against forced source replay on each device. A warm query must remove its targeted work. Require a reproducible improvement for the intended read with no unexplained regressions or ongoing writes at rest. If the added costs outweigh that gain, keep the previous reader active, report the paired results and revise the affected step before rollout. Keep the selected table in scope. Existing [span budgets](../../Apple/Apps/Where/Guidance/logging.md) help diagnose slow paths. Passing a budget alone establishes no speedup.

## Questions and resolutions

All four questions closed on 2026-12-25 after the [review and rechecks](#plan-review). No unanswered decision blocks implementation.

| ID | Status | Decision and affected work | Where to verify it |
| --- | --- | --- | --- |
| [Q-01](#q-01) | closed | Which days and counts should a named visit retain? R-02, R-03 | [Cutoffs and links](02-visited-regions.md#acceptance-and-verification) |
| [Q-02](#q-02) | closed | What does the GPS table represent? R-04 | [Matches and corrections](03-gps-region-attribution.md#acceptance-and-verification) |
| [Q-03](#q-03) | closed | How can out-of-order rows be trusted? R-05, R-07 | [Save ordering and recovery](01-daily-presence.md#acceptance-and-verification) |
| [Q-04](#q-04) | closed | Should all three sync? R-05, R-06 | [Costs](#how-to-measure-each-delivery) and [rollout](01-daily-presence.md#rollout-checks) |

### Q-01

On 2026-12-25 the user questioned one row per region per day, proposed grouping by year and then linking the daily records. The user chose [stable day IDs](02-visited-regions.md#which-days-belong-to-nevada) over a direct SwiftData relationship or a list of dates. Count the distinct links. An earliest date and a count alone lose the other days after a correction. Retain the existing [date contract](../../Apple/Apps/Where/WhereCore/Sources/Days/AGENTS.md).

### Q-02

On 2026-12-25 the original request and [current attribution policy](../../Apple/Apps/Where/WhereCore/Sources/RegionAttribution.swift#L92-L102) led to [automatic tracked geometry](03-gps-region-attribution.md#what-a-match-means). Storing effective credit would duplicate user decisions and make a reset depend on repairing the lookup first.

### Q-03

On 2026-12-25 source inspection and early review identified the need to verify both saved rows and the gaps between them. A notification alone cannot prove either. [Phase 01](01-daily-presence.md#when-is-a-saved-result-safe) owns the protocol. Later phases apply it to their own inputs.

### Q-04

On 2026-12-25 the user confirmed sync for all three tables, including GPS, and requested [read, storage and sync measurements](#how-to-measure-each-delivery). Keep only disposable verification metadata specific to the local store in preferences.

## Plan review

2026-12-25 · Reviewed the whole series and all three executable phases against `04ee60039`.

- **Readability.** An independent reader had to infer when a day disappears, why Other can lose a name and whether corrections override saved matches. Added the tablet sequence, explained catalog eligibility, ordered the GPS cases and clarified the distinction between a fresh request and an automatic refresh. The reader confirmed the revised examples and recovery flow.
- **Technical review.** Independent correctness and lifecycle reviewers flagged incomplete geometry, conflicting manual assertions, validation outside one date, Development signing, coalesced notifications and retirement during a save. Revised the checks and worker ownership. A second pass found a summary could interrupt a correction already being read. Added recovery for affected readers and an interrupted-picker test. Both reviewers rechecked the changes and found no remaining blocker.
- **Readiness.** 01, 02 and 03 are ready in order. Checked requirements, exclusions, focus links, dependency order, suite names, model inventory and source ranges. Inspected the illustration at 390 and 1120 pixels. Runtime behavior, protocol checks for the proposed design, device sync and cost measurements still require implementation.

### Phase summaries

2026-12-25 · Checked the new openings against the examples and limits at `9b3aca3e1`, including stale daily results, corrections that change a named visit without changing totals, and the risk that fetching a saved GPS match could cost more than calculating it. Rendered all three summaries and verified the nine linked outcomes. The phase metadata and everything after each summary match the previous revision byte for byte. The implementation order and validation limits are unchanged.

## Review and delivery

[Planning PR #827](https://github.com/kyleve/Stuff/pull/827) proposes [revision `d70cf2a2f89fc2726f944f9afefe2d37b0105d9f`](https://github.com/kyleve/Stuff/tree/d70cf2a2f89fc2726f944f9afefe2d37b0105d9f/Plans/2026-12-25-where-derived-presence) for phases 01, 02 and 03. It adds [phase summaries](#phase-summaries) to the [original proposal](https://github.com/kyleve/Stuff/tree/6f11857d34d3f08227b9cc142269eb72a936980c/Plans/2026-12-25-where-derived-presence). Implementation has not started. Continue on that PR while it is open.

## Outcome

The three phases are ready for review and later execution. No app changes have been made.
