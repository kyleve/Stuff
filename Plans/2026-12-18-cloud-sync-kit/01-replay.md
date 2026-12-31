# 01. Can versioned objects preserve an atomic save?

**Status** `complete` · **Depends on** None · [CloudSyncKit for Where](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

## Summary

A tablet can receive the two halves of a trip change separately, and choosing the newest whole stay can erase an independent edit.

1. **Field revisions preserved independent edits.** The phone’s Spain and the tablet’s March 12 both survived. Choosing a whole stay lost Spain.
2. **All edits can arrive and still leave a trip stuck.** Two corrections were valid together, but the reader tried them separately. Each attempt reversed the dates.
3. **Remembering concurrent edits matters.** After a clock rollback, keeping only the winner gave the wrong destination in four of six orders. Keeping the alternatives recovered Portugal in all six.
4. **Size grew slowly for one repeatedly edited stay.** The settled JSON grew from 1,393 to 1,413 bytes between one and 100,000 saves. The [measurement](experiment-results.md#revision-cost) excludes a real database and the later proposal to transfer whole commits.

This test replica and bounded model establish no production guarantee. The separate [date and deletion conflicts](experiment-results.md#two-unresolved-outcomes) also predate Where’s policy decisions.

## Which states can a reader see?

Illustrative March dates. Each pair shows the first stay's departure and the second stay's arrival. Each move updates both endpoints in one save.

| What the tablet receives | Calendar | Reason |
| --- | --- | --- |
| Original pair | 10 / 10 | Last complete result |
| Departure from the first move to the 12th | 10 / 10 | Its matching arrival is missing |
| Restart, then arrival from the second move to the 14th | 10 / 10 | 12 / 14 was never saved |
| Departure from the second move | **14 / 14** | The arrival from that save is already staged |
| Late arrival from the first move | **14 / 14** | No regression |

Both revisions naming the 14th identify the same save and list both required endpoints. Each supersedes its own earlier revision for the 12th. This lets the reader skip the 12th even if the missing arrival never comes.

Also deliver both halves of the first move before the second. Publishing 12 / 12 in between is valid. For a fresh reader with no safe pair, withhold results until the fixture supplies a verified baseline. A production baseline is a separate [open question](README.md#q-04).

Keeping references to the other dates used for validation fixed [one four-date example](experiment-results.md#why-a-valid-save-can-get-stuck). It failed in a [simpler replay](experiment-results.md#one-stay-and-a-clock-rollback). Here each pair is one stay’s **arrival–departure**. Both runs use the same four saves. The phone’s final range should win.

| How the changes arrive | After delivery and restart |
| --- | --- |
| Combine overwritten edits first | **March 2–3** in all six orders |
| Send the edits separately in the failing order | **March 4–5** with three edits still waiting |

The tablet saved arrival 4 at 10:00, later than the phone’s 09:30 save of 2–3. The tablet then replaced 4 with 8 after its clock went back to 08:00. That leaves the phone’s 2 ahead of 8.

From 4–5, applying the tablet’s replacement alone would give 8–5. Applying the phone’s pair alone keeps the 10:00 arrival and gives 4–3. Both reverse the dates. The reader needed to consider the corrections together.

## Build the local experiment

1. In [CloudSyncKitReplayTests](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift), use [Swift Testing](../../Apple/Apps/Where/WhereCore/Tests/AGENTS.md), [Where's isolation rules](../../Apple/Apps/Where/Guidance/testing.md) and [Swift conventions](../../.agents/references/swift-conventions.md). Use [exact-date fixtures](../../Apple/Apps/Where/WhereCore/Tests/PlannedStayTestSupport.swift), fixed IDs, UTC times, two distinct authors and [PlannedStayEdit](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift) for the linked preview. Keep the candidate private to tests.
2. Start a phone and tablet with independent copies. Give a third, empty reader only the latest transmitted records and explicit baseline evidence. Use a scripted queue of copied values and a separate test oracle with hand-written expectations. Reuse [#626](https://github.com/kyleve/Stuff/pull/626) if available. That harness is separate work under [STU-355](https://linear.app/kve/issue/STU-355).
3. Reproduce the [France example](README.md#what-should-survive-a-save) with [Where's whole-stay ordering](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift). Both start in France through March 10. The phone selects Spain and the disconnected tablet later extends the same trip to March 12. Picking the later whole stay loses Spain. A field merge must keep Spain and March 12 with the phone and tablet authors respectively. If the control fails to expose the loss, repair the fixture before interpreting results.

### What does the candidate store?

Compare a draft with its observed values. Give one outer save a stable commit ID. In these small cases try attaching the list of required edits to each changed value's revision. Each entry names the object, field and edit ID. A later edit to another field must leave this evidence intact.

Save current values, their authors, original edit times, compatibility requirements and pending work together. Bind work to the account, physical store and generation. Keep a tombstone for deliberate deletion. Use stable IDs for retries and reject the same ID with different contents.

For each field try retaining the latest observed sequence per writer and the concurrent candidates still needed to decide a winner. A writer advances its own sequence. A later edit records which earlier edits it observed. Drop superseded candidates, then choose the latest original UTC time among concurrent edits, breaking exact ties by the original stable commit ID shared by all edits in that save. Try the lexicographically greater ID first. Combining or retransmitting saves must never replace this ID. Compare this with keeping only the current winner and its revision. This extra evidence needs justification in the [clock test](#when-a-newer-edit-has-an-earlier-timestamp). Keep the full event sequence only in the test harness.

Stage partial imports separately. A required edit is covered by the matching revision or by explicit evidence of a successor that observed it. Check the successor's group and required references too. Validate all surviving effects together before replacing visible rows and notifying observers. If evidence is insufficient, keep the last authorized snapshot and request missing data. A timeout cannot establish completeness. Record any case where this rule cannot make progress even with all current data.

### Challenge consolidation and retries

For each small case, compare separate delivery with a combined upload of the surviving values and evidence. Keep the expected values independent of both paths. Try both delivery orders for pairs, all six orders for three edits, the linked schedules above and their reversed member orders. Redeliver each payload once. Inspect all three readers after delivery and restart. Limit each fixture to two linked stays or one synthetic region and simulated v6 and v7 readers.

For the [combined upload](README.md#what-survives-many-saves), start with the same French stay. The phone chooses Spain at 09:00, Italy and March 12 at 10:00, then Portugal at 11:00. At 10:30 the offline tablet changes only the departure to March 14. Use UTC throughout.

Repeat without the tablet edit, which could mask a missing March 12. In the test queue split the phone's latest state by field to stress the coverage rule. Stage the March 12 departure first and restart. Keep showing France through March 10 until Portugal arrives with evidence that it replaces Italy from the same save as March 12. Then show Portugal through March 12 with the phone's original 11:00 and 10:00 revisions. No earlier destination has to arrive.

| Schedule | Expected outcome |
| --- | --- |
| Change France to Spain and back before Save. Save twice. Repeat with a save between edits. | The first run emits nothing. The second produces a new France revision that can beat an intervening offline edit. An explicit clear also differs from omission. |
| Run the timed example above. As a negative control, stamp both phone fields 11:00. | The control loses March 14. Both valid paths yield Portugal from the phone and March 14 from the tablet with their original times. |
| Save the first linked move, then change only the first stay's region. Deliver only the latest two objects. | Both endpoints become 12 together and the new region survives. Waiting for identical whole-object commit IDs would stall. |
| Begin with a [departure window](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L19-L41) of March 10–14. The phone saves 11–14. The disconnected tablet later saves 10–15. | Keep the tablet's entire 10–15 window. Combining individual bounds would invent 11–15. |
| Lose an upload acknowledgement, edit again and retry. Deliver the old acknowledgement after a restart. | No duplicate effect, rollback or loss of newer pending work. Retire only the specific work proven complete or superseded. |
| Add an unfamiliar optional badge to New York. A compatible older writer changes only its color. | A newer reader recovers the exact bytes and revision. An incompatible requirement blocks unsafe use before filtering or decoding. |
| Race a v6 delete with a v7 edit. Repeat a delete after recreation under a new identity. | Keep the v7 payload and minimum inseparable. Never erase the replacement. Repeat [the actual local race](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) on disk in [02](02-local-contexts.md). |
| Combine individually valid edits into reversed dates or race an edit with deletion. | Publish no invalid stay. Save the trace for [Q-02](README.md#q-02) without choosing the unresolved domain outcome. |

### When two moves tie

From 10 / 10, have the phone move both endpoints to 12 / 12 and the tablet independently move both to 14 / 14 at the same UTC instant. Give the tablet the greater commit ID. Choose individual edit IDs that favor the phone's departure and the tablet's arrival. Using those IDs alone would invent 12 / 14.

Deliver the four members in all 24 orders. Require 14 / 14 on all three readers once complete under the proposed tie-break. No reader may ever publish a mixed pair. Only fields in conflict consult the tie-break. An independent region edit still survives.

### When a newer edit has an earlier timestamp

A pairwise comparison can produce different winners depending on delivery order. In this illustrative schedule the phone's clock moves backward. All three original edit times are UTC on the same day.

| Edit | Destination | Observed before editing |
| --- | --- | --- |
| A · phone at 16:10 | Spain | Original stay |
| B · tablet at 16:05 | Portugal | Original stay |
| C · phone at 16:00 | Italy | A |

C deliberately replaces A. A beats B by time, B beats C by time, and C supersedes A by observation. Remove A before comparing B and C. The [six delivery orders](experiment-results.md#when-a-lost-edit-matters) give a direct check on whether the reader remembered enough.

| Same delivery | Keep only the winner | Keep concurrent candidates |
| --- | --- | --- |
| A, then B, then C | Italy. B was forgotten when it lost to A. | **Portugal**. C removes A, then B beats C. |

Also deliver C before A. Test equal-time pairs separately for a repeatable winner. Preserve the counterexample if a smaller representation loses information.

## What grows with each save?

Use a second suite, [CloudSyncKitRevisionCostTests](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitRevisionCostTests.swift), beside the replay tests. Hold field sizes and writer count fixed, alternate real edits and take samples after 1, 100, 10,000 and 100,000 saves to one stay. Use prompt simulated acknowledgements. Compare against the same value without revision metadata. Separately vary these dimensions one at a time.

| Workload | What to compare |
| --- | --- |
| 100,000 distinct stays, one save each | Scaling with object count versus repeated updates to one ID |
| 10,000 offline edits to one stay, then to 10,000 distinct stays | Pending count and bytes before combining, after combining, after retry and after draining |
| One synthetic object with 3 then 1,000 scalar fields | Single-field edit cost versus width |
| One field, 10,000 edits from 1, 2 then 8 simulated writers | Revision evidence and merge cost as the number of writers grows |

**What ran.** [The benchmark](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitRevisionCostTests.swift#L44-L61) used the stay for repeated edits and a single scalar per object for the distinct-ID and offline runs. This isolates object count but leaves the cost of many complete stays open. Repeat with realistic stays [when comparing local stores](02-local-contexts.md#measure-local-costs).

Use a fixed test encoding such as sorted-key JSON. Count current payload, revision and group evidence, tombstones, pending bytes and bookkeeping separately without double counting. Report encoded upload bytes and versions retained after draining. Keep the oracle outside the measurement. Show whether settled storage or lookup work grows with obsolete edits at fixed object, field and writer counts. Investigate any growth before recommending this design.

Prepare fixtures outside the timer. Use `ContinuousClock` for 100 lookups and 100 one-field saves on equivalent, independently prepared states per checkpoint. Report median and p95 in milliseconds, peak memory for the workload where measurable, fixture seed, build, hardware and OS. Treat low single-digit milliseconds as a goal. These are in-memory costs. [02](02-local-contexts.md) measures disk and durable latency, [03](03-transport.md) actual transfers.

## Can an interruption expose half a move?

[Store serialization](../../Specifications/Where/StorePerformSerialization/README.md) covers a single owner. Use the [bounded PlusCal model](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md) following the [verification skill](../../.agents/skills/tla-verify-protocol/SKILL.md). Map saving, combining pending work, receiving each member, checking coverage, durable application, acknowledgement, notification and restart to separate actions. State which writes are assumed atomic. Model one and two moves of two members with one interruption and one retry.

Require complete visible pairs, no uncommitted publication and no duplicate effects on retry. An acknowledged save must remain recoverable after restart through durable state or evidence of supersession. Witness partial receipt, restart, skipped intermediate state and successful application. With all required records supplied and processing finished, require the latest complete pair. Do not assume eventual network delivery. Publishing members immediately must fail the pair check. Acknowledging before persistence must expose a lost save. Translate failures into deterministic Swift schedules.

## Acceptance and recovery

Run from the repository root. See [the combined invocation and limits](experiment-results.md#reproducing-the-result).

| Requirement | Procedure and evidence |
| --- | --- |
| [US-01–03, R-02–04](README.md#requirements) | `./test --only WhereCoreTests/CloudSyncKitReplayTests` · Record expected and actual values, authors, IDs, unknown bytes, queue contents and every visible pair. |
| [US-01, US-04, R-05](README.md#requirements) | `TEST_RUNNER_CLOUD_SYNC_BENCHMARK=1 ./test --only WhereCoreTests/CloudSyncKitRevisionCostTests` · Report the comparisons above, including raw counts, sampling conditions and limits. |
| [US-02, R-03](README.md#requirements) | `./tla-check --list` then `./tla-check CloudSyncKitCommitVisibility StorePerformSerialization` · Record bounds, controls, witnesses, verdicts and unverified assumptions. |
| [X-01–04](README.md#exclusions) | Inspect the diff for test and specification isolation. No backend commitment, live sync, new package or production change. |

Interrupt before and after saving, combining, applying and acknowledging. Discard volatile state and resume from that reader's simulated durable data alone. Never repair from the oracle. Start independent runs from the fixture. Retain minimized traces, model inputs, measurements and the decision in Git. Release temporary test resources after each run.

One counterexample rejects a candidate for that guarantee. A supported negative result can complete the experiment. An inconclusive result may also complete it if the trace, limits, missing evidence and next decision are recorded. Neither permits adoption. If versioned objects fail with both the winner alone and the added evidence, propose a separate comparison of the [immutable fallback](README.md#what-survives-many-saves) on the smallest failing case.

## Decisions and revisions

The [December 19 design](README.md#q-05) let the tablet skip an intermediate save. This experiment therefore tried consolidating pending edits by field. The later decision to exchange immutable outer commits keeps the result useful for local reads and [changes the transport cost to measure](03-transport.md#send-one-outer-commit).

December 26 · The owner requested a branch review. [One stay after clock rollback](experiment-results.md#one-stay-and-a-clock-rollback) is enough to reject the grouping rule. The negative result satisfies the [experiment criterion](#acceptance-and-recovery). Use those four authored saves to compare the [immutable alternative](03-transport.md#compare-the-same-outcomes) before choosing a representation. Keeping a whole save alone does not establish convergence.

## Progress and resume point

December 19 · the owner requested this experiment. Checked [#754](https://github.com/kyleve/Stuff/pull/754) at `bc1ba008c` at 20:22 UTC with no review feedback. [#626](https://github.com/kyleve/Stuff/pull/626) at `f7013aae0` contains plans only, so use an isolated queue. [#738](https://github.com/kyleve/Stuff/pull/738) at `3a34c6525` retains its local delete counterexample. The experiment follows [this design](README.md#q-05) and named revision `b2d66a41-a0be-467d-b64a-c32b55220c82` in [implementation PR #754](https://github.com/kyleve/Stuff/pull/754).

December 19 · The test-only Swift [replays](https://github.com/kyleve/Stuff/commit/8b3c4a44aca5ee0c34d00b1a6242b2e11d9274b8) and [cost suite](https://github.com/kyleve/Stuff/commit/d2a87d29929cd0dd44f74247c3279705d4e983da) and the [bounded model](https://github.com/kyleve/Stuff/commit/843ec63e3cc83f3a2ec876f846de6d2ea895d718) are in #754. [All 18 focused tests](experiment-results.md#reproducing-the-result) passed, including the opt-in workloads. All nine visibility cases and both existing store cases matched. The full WhereCore bundle passed.

Review exposed a stall with all four dates present. The corrected replica reached **21–22 and 22–25** in all 24 orders of the four current edits. Regression checks also cover a replacement losing a required field, a changed retry of an incompatible packet and independently authored reversed dates.

December 26 · [#754](https://github.com/kyleve/Stuff/pull/754) revision `6d3efced-9c1c-4325-96f0-017eb22ac442`. The [focused rerun](experiment-results.md#reproducing-the-result) passed 23 tests, including the two new counterexamples. The candidate can now reconsider a staged import after a local correction. The stored byte counts were unchanged.

Retain the test replica, deterministic cases, model inputs and measurements. [Q-02](README.md#q-02) now records the later policy decisions. [02](02-local-contexts.md#refinement-and-resume-point) and [03](03-transport.md#refinement-and-resume-point) still need to check those policies on disk and in transit under [Q-06](README.md#q-06).
