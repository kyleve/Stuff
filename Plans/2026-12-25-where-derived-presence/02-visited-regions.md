# 02 · Visited Regions

- Status: ready
- Depends on: [01 · Daily Presence](01-daily-presence.md) for stable day identity, verified ranges and maintenance
- [Overview](README.md) · [STU-411](https://linear.app/kve/issue/STU-411)

## Summary

Opening the destination picker can make Where reread every recorded location through the selected day.

1. **[Fill the picker from verified annual records.](#3-switch-the-destination-picker)** Include places named in Elsewhere and count only visits through the selected day.
2. **[Count each day once per region.](#the-relationship)** A region’s annual record links to distinct Daily Presence IDs. Several regions can share the same day.
3. **[Keep other visits intact after a correction.](#which-days-belong-to-nevada)** Nevada can disappear from June’s list while July’s visit still counts, even if both days still say Other.

## Which days belong to Nevada?

Take two Las Vegas observations, one on June 1 and one on July 5. The traveler tracks California and New York. The two **Daily Presence** rows each say Other. The **Nevada** row for that year points to both days because Elsewhere can name the locations. Where consults the wider catalog when a point automatically falls outside the tracked set. An explicit Other tells Where to leave the place unnamed. The same day can therefore lose a link while its reported regions stay the same.

| Same illustrative history | Links from Nevada | Days that year | Visited by June 30? |
| --- | --- | --- | --- |
| Automatic attribution | June 1, July 5 | 2 | Yes |
| Explicit Other for the June point | July 5 | 1 | No |
| Reset June to GPS | June 1, July 5 | 2 | Yes |

If a second eligible point supports Nevada on June 1, changing the first must leave the June link in place. If the traveler also visited California that day, both annual rows can refer to the **same** daily ID. An additional earlier year qualifies the person as a previous visitor even when the current year has no qualifying link.

### The relationship

Store one logical `SDVisitedRegion` per generation, reporting zone, year and named region ID. Store a canonical set of [stable Daily Presence IDs](01-daily-presence.md#which-day-owns-a-point) and the publisher, tracked context and policy versions. Do not store a parallel array of dates, editable count or earliest-visit flag. Compute the annual count from distinct validated links. For a cutoff, count only linked days through that date and include all earlier years for the picker. A region with no supported days has no annual record.

SwiftData can recreate a physical record during repair. Stable references survive that change and can be checked in batches using ordinary day queries. Validate the generation, zone, year, policy and presence of the referenced days. Resolve each logical day once even when two publishers supplied it. An empty, missing, contradictory or dangling set is a reason to recheck the relevant source history. Never drop a bad link and present a smaller count as complete. Never merge disagreeing annual copies by union. A stale copy could restore the June visit.

## Steps

### 1. Choose the winning correction once

[LocationHistoryReader](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift#L35-L68) applies device cutoffs and picks the latest revision per point. [ElsewhereResolver](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift#L89-L136) currently chooses again to distinguish two meanings of Other. Have the projection expose that same decision to both callers, keeping [all revisions](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryProjection.swift) for equality and review. Test that slicing a projection retains its decisions.

Adapt the resolver’s existing visit traversal to produce distinct named membership by logical day. Use it for the source-only picker and annual maintenance. Preserve the separate Elsewhere map output, coordinates and representative locations.

- Keep named primary, non-primary and manual contributions. Exclude the Other sentinel itself. A whole-day assertion replaces the day. An additive manual Other does not hide an eligible GPS place.
- Enrich automatic Other only when current rules allow, including eligible manual or evidence coordinates. Never relabel explicit Other or excluded points. A catalog match must not create new primary credit.
- Use the existing lazy [catalog owner](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift#L139-L156). Preparing a year of Daily Presence, launching the app and editing a planned stay must not cause a full catalog load on their own.

### 2. Maintain complete annual links on demand

Add year-range fetches, validated values, changed-only saves, clear and generation cleanup to [the store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift). Follow [the day publication protocol](01-daily-presence.md#save-order) with independent coverage for named visits. A day check cannot certify its links. Apply the [source validation rules](01-daily-presence.md#what-must-be-true-before-reuse) to named visits too. Conflicting authoritative entries keep the affected groups on replay. Require complete ordered loggable geometry when calculating catalog names. A failed Nevada polygon load cannot certify Nevada’s absence. In particular, an edit that leaves Other intact must still invalidate the named result.

Start coverage when [the destination picker](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlanningRegionSelectionModel.swift#L149-L179) requests history. Have `observePicker` register the destination request once through `WhereServices` when the picker opens and release it when observation ends. Keep reloads inside the change loop read-only. Recheck the requested cutoff when it moves to a new day. Home registers nothing. Use source replay for the first unverified request. Build missing daily targets and annual rows from the same input history, including previous years. Verify each completed year and the prefix searched for earlier records, including historical gaps and a completely empty history. A new earlier record invalidates that absence.

A June query must never truncate July. Maintain complete calendar years of recorded inputs and apply the cutoff when reading. Keep future **planned** stays out. If later evidence prevents building a whole year, answer the requested interval through the existing replay path. Commit only complete annual replacements under the guarded write. If a day and its references arrive separately, treat the affected year as unverified until both are checked.

For an ordinary change, recompute all contributors on the affected days. Remove each such ID from its previous memberships and add it to the newly supported groups. Keep untouched links from the verified baseline. Remove this publisher’s last unsupported row. On lost coverage, replay affected years instead. If the picker is closed, defer expensive enrichment until the next request. A visit-only import cannot initiate reciprocal publication.

### 3. Switch the destination picker

Keep [`regionVisitHistory(through:)`](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift#L153-L180) and the existing result type. Fetch the ordered primary choices and validated visit history for one snapshot. Query across years in batches. Return a region if at least one verified day qualifies. Check links against the day coverage in bulk, without fetching each day separately.

Keep the original read from the distant past up to the next local midnight for misses. Preserve [strict all-manual validation](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1931-L1949) before applying the cutoff, including errors in later records. For revision errors, preserve the original through-day visibility window even if maintenance built a complete year. Perform asynchronous catalog work on immutable inputs from the same snapshot. The picker still observes updates while mounted, cancels stale work and preserves its previous result on failure. The Home picker needs no visit history. Document this distinction in [WhereCore](../../Apple/Apps/Where/WhereCore/README.md).

## Acceptance and verification

Run from the repository root.

- **R-02, R-03.** Run `./test --only WhereCoreTests/ElsewhereResolverTests --only WhereCoreTests/ReportReaderTests --only WhereCoreTests/LocationHistoryReaderTests --only WhereUITests/PlanningRegionSelectionModelTests`. Assert each example independently and against source replay. Include corrections and resets with equal reports, two regions sharing a day, two years, last local second, next midnight, leap day, late import, empty history and a future manual day. Confirm no catalog load on a verified hit or a Home-only request. With no visible point through June and a malformed revision, a future July fix must not make the June picker fail. Query through July and require the original error.
- **R-05, R-07.** Run `./test --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/WhereServicesTests --only WhereUITests/YearReportModelTests`. Deliver an annual row before its days, delete a linked day, replace it under the same ID, and submit stale and duplicate copies. Change zones across December 31. Check empty-to-first and last-to-empty transitions, cancellation and reopening. Extend [the ordering check](01-daily-presence.md#check-the-race-before-switching-readers) for independently arriving days and links. Trusting an incomplete relationship must fail the same replay invariant.
- **R-05.** With a mounted picker and spies for notifications, widgets and recording, deliver an annual-only import and then a coalesced correction and annual update. The first must cause no reciprocal publication or new picker, recording, widget or notification work. Retain and measure independent compatibility checks. The second must refresh the picker and preserve source effects. Then [interrupt the correction read](01-daily-presence.md#what-if-the-correction-is-already-being-read) with a summary. With no further edits the mounted picker must recover. Dismissal must cancel the retry. Drop and restore Nevada geometry with unchanged versions. Check both orders of disputed whole-day assertions. No incomplete answer can become verified.
- **R-06.** Run [paired measurements](README.md#how-to-measure-each-delivery) on first open, warm reopen, an old correction while open and another after dismissal. A verified request skips raw observations and catalog lookup across all years. Confirm that a one-day change does not reread every earlier year. Record the cost of updating the largest annual link set.
- **X-01–03.** Apply [rollout checks](01-daily-presence.md#rollout-checks). Compare original report totals, raw mapping evidence, backup and Home behavior. No new visit-count UI.

## Recovery

If either side is missing, use the source calculation for the affected scope. After a partial rebuild, leave unchecked years unverified, retain verified independent years and resume from the first gap on demand. If source validation fails, propagate the failure. Never delete original day evidence to repair a link.

## User stories and requirements

[US-02 and US-04](README.md#user-stories) drive [R-02, R-03 and R-05–07](README.md#requirements). [X-01–03](README.md#not-required-and-explicitly-avoided) apply.

## Decisions and revisions

2026-12-25 · [Q-01](README.md#q-01) sets the annual relationship. [Q-03](README.md#q-03) and [Q-04](README.md#q-04) apply to both ends. Linking makes the visit count auditable without duplicating the daily record.

## Progress

- [ ] Share correction and visit decisions.
- [ ] Save and verify the annual relationships.
- [ ] Switch the picker, measure, reassess and publish after review.

## Execution record

Not started. No runtime results for this phase.

## Resume point

Await implementation authorization and verified 01. Confirm the day identity and reproduce the three Nevada outcomes in step 1.

## Outcome

Pending implementation.
