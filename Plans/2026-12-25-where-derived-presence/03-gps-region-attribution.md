# 03 · GPS Region Attribution

- Status: ready
- Depends on: [01 · Daily Presence](01-daily-presence.md) for safe reuse and [02 · Visited Regions](02-visited-regions.md) for shared correction handling and the performance baseline
- [Overview](README.md) · [STU-412](https://linear.app/kve/issue/STU-412)

## Summary

Maps and correction reviews still need individual GPS points, so Where can repeat the same boundary checks on every read.

1. **[Remember whether a GPS point matched a tracked region.](#what-a-match-means)** Recheck the coordinate when the point, tracked regions or boundaries change.
2. **[Honor the traveler’s corrections.](#2-join-verified-results-in-batches)** Reset to GPS uses the current tracked regions. Elsewhere can still name a place outside them.
3. **[Keep direct matching unless the full read gets faster.](#what-is-the-cost-of-a-hit)** Fetching and checking a saved match can take longer than testing the coordinate directly.

## What a match means

A Las Vegas point misses the tracked regions when the traveler tracks only California and New York. Its saved result is a known miss. A correction can assign Other explicitly and a reset can return to automatic attribution without changing that geometric result. Adding Nevada to the tracked set changes the question being asked. The old miss can no longer answer it.

First apply visibility and the winning correction. Only a visible GPS point that still needs automatic attribution reaches the lookup. Read the following cases in order.

| Input to the historical reader | Action |
| --- | --- |
| Manual or evidence-derived coordinate | Keep the existing direct attribution path. |
| Winning GPS correction, including an empty replacement | Use the correction. A reset makes the automatic result eligible again. |
| Verified match for this GPS point and current tracked boundaries | Use the single winning region for automatic attribution. |
| Verified miss under the same conditions | Use Other. The lazy Elsewhere lookup may still find a name. |
| Missing, stale, incompatible or disputed row | Use direct geometry for this observation. Do not interpret missing information as Other. |

[RegionKit’s overlap test](../../Apple/Apps/Where/RegionKit/Tests/RegionAttributorTests.swift#L120-L129) demonstrates why a single full-catalog match cannot be filtered down to a smaller set. Either France or Italy can win at the same point. Use the exact ordered geometry in [the snapshot](../../Apple/Apps/Where/WhereCore/Sources/RegionAttribution.swift#L92-L102). The app uses canonical region order, independent of the picker’s display order.

## Steps

### 1. Define the lookup and its inputs

Add `SDGPSRegionAttribution` through [the store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) and the [phase 01 contract](01-daily-presence.md#2-add-the-day-table-and-verify-the-write-protocol). Use one logical record per generation, recording device and GPS sample ID. Include the publisher separately. Bind the result to the precise point inputs, ordered tracked IDs, geometry revision and matching algorithm version. Keep the automatic value typed as a named match or an evaluated miss. Absence of a valid record requires calculation.

Use the actual [sample source](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationSample.swift#L10-L48), timestamp and exact coordinate values to verify identity. A [same-ID update](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1349-L1379) can move a point. Do not use rounded coordinates, a process-local hash or the sample ID alone. Confirm the recorder exists on both visits and fixes. A divergent duplicate must never lend a result to another copy. Preserve the original records and conflict handling. Never persist point edits, visibility, inferred flight status, a device nickname or boundary confidence as geometry.

Give matching a version tied to the bundled tracking geometry, catalog priority and algorithm. Add a regression check that changes to these inputs require refreshing the version and downstream day and visit coverage. Keep polygon loading in [RegionKit](../../Apple/Apps/Where/RegionKit/AGENTS.md). Bypass reuse for unversioned or custom matchers. Apply [the completeness check](01-daily-presence.md#what-must-be-true-before-reuse) to both hits and misses. Skipping an earlier polygon could select the wrong winner.

### 2. Join verified results in batches

Integrate inside [`LocationHistoryReader.projection`](../../Apple/Apps/Where/WhereCore/Sources/Devices/LocationHistoryReader.swift#L29-L78). Preserve the snapshot, removal cutoffs, deterministic ordering, revision validation, decisions and original evidence. Only use saved matches where the existing projection requests automatic GPS attribution. Group candidate fetches by generation and bounded sample batches. Keep the direct [`region(at:)`](../../Apple/Apps/Where/RegionKit/Sources/RegionAttributor.swift#L97-L104) path for comparison and missing results. Never issue a separate store fetch per point.

Keep `matchWithBoundaryDistance`, drift checks, live confidence, planned-stay verification and arrival decisions on their existing geometry and evidence paths. Keep full-catalog lookup lazy in Elsewhere. Neither a map nor a repair may drive location acquisition. An explicit correction can change a visit link without rewriting the matching GPS record.

### 3. Publish only verified geometry

Use [the existing phase 01 worker](01-daily-presence.md#save-order) with independent verification of point results. Start with requested history and newly recorded points. Batch backfill for older history, preserving bounded work and cancellation between commits. Calculate candidates from source coordinates with direct geometry, never by reading this table recursively. Confirm a peer’s result against the same local input before admitting it. Reuse it on subsequent reads under the unchanged verification record.

On a moved point invalidate its previous and new dates for both earlier tables. Reconsider all occurrences when a disputed ID appears or clears. A changed tracking set invalidates automatic matches and both dependent calculations immediately, even before the live observer runs. A zone change alone can reuse geometry. A removal cutoff changes which points may contribute. Retire unsupported copies under the [same cleanup rules](01-daily-presence.md#how-far-to-recompute). On year clear, remove matching rows even if the point was deleted first. Include timestamp bounds in the query or widen cleanup when necessary.

A late copy of a stale geometry row cannot invalidate a correctly computed report into a wrong answer. Source replay bypasses **all three** tables. Keep data flow one way from verified geometry or direct lookup to effective observations to the day and visit calculations. Document the distinction in [WhereCore](../../Apple/Apps/Where/WhereCore/README.md).

## What is the cost of a hit?

[STU-341](https://linear.app/kve/issue/STU-341) recorded a median 0.983 microseconds per optimized lookup for New York and California city queries on a Mac at `9dd17d9b5`. That older geometry-only measurement gives a reason to test the extra read on the target device. A map needs the original point even on a hit. A second SwiftData fetch can cost more than a polygon test, particularly when a point lies outside every bounding box. Compare the same already-optimized 01 and 02 installation with and without this table. Attribute savings only to work still done by that installation.

Measure direct geometry, fetching and decoding the extra records, joining them and validating history separately, then time the whole operation. Include a small tracked set, an overlap, many tracked regions and mostly misses. Count per-point storage and bytes transferred on first sync and after changing the tracked set on one of two devices. Check a reset that changes the effective result but leaves geometry unchanged. Avoid rewriting every point to record a new read time.

## Acceptance and verification

Run from the repository root.

- **R-04.** Run `./test --only RegionKitTests/RegionAttributorTests --only WhereCoreTests/RegionAttributionTests --only WhereCoreTests/LocationHistoryReaderTests --only WhereCoreTests/ElsewhereResolverTests`. Compare known answers and direct geometry for overlaps, edges, a miss, a missing record, a visit and a fix, an injected matcher, manual samples, evidence, explicit replacements and newer resets. Test a missing higher-priority polygon, then a healthy reopen at the same version. A verified batch performs no repeated tracked polygon tests on hits.
- **R-05, R-07.** Run `./test --only WhereCoreTests/SwiftDataStoreTests --only WhereCoreTests/SampleCorrectionCoordinatorTests --only WhereCoreTests/DataIssueScannerTests --only WhereCoreTests/CurrentRegionResolverTests --only WhereCoreTests/RegionArrivalsTests`. Move a point across a year under the same ID, import two disagreeing copies, retire its recorder, change tracked membership and simulate a geometry upgrade. Hold back change notifications. Exercise the [ordering check](01-daily-presence.md#check-the-race-before-switching-readers) with a match arriving before its point and a policy change during save. A stale or unsupported answer must never be admitted.
- **R-06.** Run [the paired measurements](README.md#how-to-measure-each-delivery) for historical maps, details, edit review and a day rebuild. Compare with 02 and repeat the series against the original baseline. Confirm 01 and 02 hits perform no point fetches. Record where a slower join needs work before activation.
- **X-01–03.** Repeat [rollout checks](01-daily-presence.md#rollout-checks). Verify identical map coordinates, correction eligibility, annual totals, named visits, widget results and backup contents before and after a rebuild. No new live welcomes or confirmation from imported history.

## Recovery

On a failed fetch or interrupted backfill, use direct geometry for uncovered points while retaining verified work. Propagate failures to read the original records. Resume missing batches under the current generation and tracked context. If costs or compatibility prevent activation, keep the 02 readers and report what remains unverified.

## User stories and requirements

[US-03, US-04](README.md#user-stories) drive [R-04–07](README.md#requirements). Recheck the earlier stories across all three phases. [X-01–03](README.md#not-required-and-explicitly-avoided) apply. [STU-341](https://linear.app/kve/issue/STU-341) addresses separate geometry algorithm work.

## Decisions and revisions

2026-12-25 · [Q-02](README.md#q-02) keeps the automatic match independent of the user’s decision. [Q-03](README.md#q-03) and [Q-04](README.md#q-04) require checking peer results and measuring the cost of syncing a row per point.

## Progress

- [ ] Define identity, geometry validity and store lookups.
- [ ] Verify batched reads, backfill and invalidation.
- [ ] Measure, activate, reassess all three phases and publish after review.

## Execution record

Not started. No runtime results for this phase.

## Resume point

Await implementation authorization and verified 01 and 02. Capture the 02 measurements before step 1.

## Outcome

Pending implementation.
