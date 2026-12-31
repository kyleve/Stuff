# What a saved trip needs to carry

[Phase 01](01-replay.md) · [Design](README.md) · [Measurements](#revision-cost) · [Model checks](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md)

**Keep field revisions for comparison. Reject this replica’s rule for deciding which edits to apply together.** Tracking concurrent edits preserved Spain through March 12. Tracking the date used to validate an edit helped one linked move. [Two additional replays](#when-every-edit-has-arrived) still got stuck with every required record present.

The December 19, 2026 experiment used a [test replica](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift) and synthetic phone, tablet and new reader. A fixture explicitly tells the new reader when the current records are complete. It cannot establish when a real download is complete.

The December 26 review extended the replay tests. The dated measurements below describe the original run. Neither run includes a production store, sync engine or the [later choice of immutable commits](README.md#q-05).

## When a lost edit matters

The [replays](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift) use Where's whole-stay comparator and linked preview. Both devices start in France through March 10. Choosing one whole revision gives France through March 12 in both orders. With separate field revisions all readers keep **Spain from the phone at 09:00 and March 12 from the tablet at 10:00 UTC**.

The [clock rollback](01-replay.md#when-a-newer-edit-has-an-earlier-timestamp) is harder. A is Spain at 16:10 on the phone. B is Portugal at 16:05 on the disconnected tablet. C is Italy at 16:00 on the phone after seeing A. C replaces A even though the clock went backward. Of the remaining two, B wins by time.

| Arrival orders | Remember only the winner | Keep the concurrent candidates |
| --- | --- | --- |
| ABC, BAC | Italy. B was discarded before C replaced A. | Portugal |
| BCA, CBA | Spain. Dropping C lost the evidence that it replaced A. | Portugal |
| ACB, CAB | Portugal | Portugal |

The winner alone failed **four of six** orders. The candidate retains B and C plus each field's observed sequence per writer. It can forget A. The combined phone upload can send just C. Either order of B and C still gives B. This assumes a writer never forks or reuses its sequence. Restarting, restoring and retiring writer identities need separate evidence.

## Why a valid save can get stuck

This is the two-stay counterexample found in review. Each row is a valid March trip on the phone. Both devices begin with the first row.

| Phone save | First stay | Second stay | What the tablet needs |
| --- | --- | --- | --- |
| Baseline | 1–10 | 10–20 | Already present |
| Extend the second stay | 1–10 | 10–**24** | This departure may be replaced before upload. |
| Move the shared day | 1–**22** | **22**–24 | The phone checked that departure 24 allowed arrival 22. |
| Change the two outer dates | **21**–22 | 22–**25** | Departure 25 replaces 24. Arrival 21 depends on the new shared day. |

After combining saves, the tablet gets all four final dates. If it tries the middle dates first, the second stay would run from 22 to 20. If it tries the outer dates first, the first stay would run from 21 to 10. **Commit membership alone stalls with four fields staged and zero missing.** Restarting cannot supply a better answer.

The revised candidate records a reference to the revision of the opposite endpoint read during validation. It follows those requirements through replacements and validates the four dates together. Separate delivery and all 24 orders of the four current edits reached **21–22 and 22–25**, including after restart and on a fresh reader. This is one bounded fix. The amount of evidence needed for a long chain of changing neighbors is still unknown.

A related two-field control sent Portugal before the March 12 departure originally saved with Italy. Dropping the earlier save's other required field exposed Portugal through March 10. Carrying that requirement forward kept France through March 10 until both records arrived in either order. Without the tablet correction, all 24 orders of the four original phone edits reached Portugal through March 12.

## When every edit has arrived

In these December 26 replays, the replica has all the edits it asked for. It starts from one waiting edit and follows its recorded requirements. The resulting group would make a stay invalid. Another waiting group could repair the dates, but no requirement leads the replica to consider both together.

### One stay and a clock rollback

Both writers start at March 1–10. The phone saves **1–5** at 09:00 and **2–3** at 09:30 UTC. The tablet saves **4–10** at 10:00 and then **8–10** after its clock moves back to 08:00. The tablet’s 8 replaces its own 4. The phone’s 2 then wins by time against 8. Both current fields should come from the phone’s 09:30 save.

| Same authored saves | [Third reader after delivery](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L914-L957) |
| --- | --- |
| Send only the three surviving field edits, in any of six orders | **2–3**, with no edits waiting |
| Send departure 5, arrival 4, arrival 8, then the phone’s 2 and 3 | **4–5**, with three edits still waiting after restart |

From 4–5, the tablet’s replacement alone gives 8–5. Applying the phone’s pair alone leaves the 10:00 arrival of 4 ahead of 2 and gives 4–3. Both results fail validation. Consolidation changed the outcome even though every authored stay was valid.

### Two stays with ordered clocks

The tablet deliberately opens a gap. The phone edits the outer dates together and then adjusts the inner dates in two separate saves. Neither author requests a linked move. All times are UTC on one day.

| After each save | Phone | Offline tablet |
| --- | --- | --- |
| Starting dates in March | 1–10 and 10–20 | 1–10 and 10–20 |
| Tablet at 09:00 | 1–10 and 10–20 | 1–**7** and **16**–20 |
| Phone at 10:00 | **8**–10 and 10–**15** | 1–7 and 16–20 |
| Phone at 11:00 | 8–**9** and 10–15 | 1–7 and 16–20 |
| Phone at 12:00 | 8–9 and **11**–15 | 1–7 and 16–20 |
| Both receive all edits | **8–9 and 11–15** | **1–7 and 16–20** |

The phone wins every field by time. The [tablet stalled in all 24 orders](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L959-L1003) of the four phone edits. Applying the outer pair alone would give 8–7 and 16–15. Each later save brings in that pair and repairs only one stay. Four edits remain staged after restart with zero missing dependencies.

**Consequence for [Q-06](README.md#q-06).** Keeping the complete authored commits makes it possible to inspect what each writer validated. It does not by itself tell the reader when to reconsider related saves. Replay these schedules against the proposed local and transport rules before adopting them. Check every visible result, original authorship and unrelated work, including after a checkpoint. The [single-writer model](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md) excludes these races.

### A local correction must also retry waiting work

In the [correction replay](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L827-L856), two edits to March 1–10 would combine into 9–8. The phone has 9–10 with the tablet’s departure staged. It corrects arrival to 5. Before the fix, only a new incoming edit caused a retry. The phone stayed at 5–10 while the tablet reached 5–8. Restarting and retrying the same packet did not help.

The test replica now rechecks staged edits after a local change as well. The phone reaches **5–8** without another download. The tablet reaches **5–8** when it receives the phone’s correction. This result describes the December 19 selection rules. The [later rule for accepting displayed dates](02-local-contexts.md#when-a-hidden-arrival-can-return) requires separate checks of what the traveler saw.

## Other observed outcomes

| Schedule | Result |
| --- | --- |
| Edit then revert | Two unchanged saves produced zero revisions, including after a remote date change. Saving Spain first made the subsequent France a real edit that beat offline Italy. Clearing an optional field survived a restart. |
| [Timed merge](README.md#what-survives-many-saves) | The phone kept Portugal at 11:00 and March 12 at 10:00. The tablet's March 14 at 10:30 won against both separate and combined uploads. Retiming the departure to 11:00 lost March 14. |
| [Linked moves](01-replay.md#which-states-can-a-reader-see) | Either first member gave 10/10, 10/10, 14/14, 14/14 on the split schedule. Complete 12/12 could appear first. Changing region separately kept both the region and the paired move. |
| Concurrent moves at noon | Independent edit ranks produced 12/14. A shared commit ID chose writer 2's 14/14 in all 24 orders on all three readers. No mixed pair appeared. An unrelated region survived. |
| Window edits | The later 10–15 won intact over 11–14. No 11–15 window appeared. |
| Crash or retry | The [three broken schedules](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md#failure-schedules-for-swift-replay) exposed 12/10, an empty queue with 12/12 on the phone and 10/10 on the tablet, and two effects. The candidate applied a retry once. |
| Delayed receipt | Both newer edits stayed queued until their own receipt arrived. Receipts for other stores, accounts or generations could not retire them. |
| Unknown badge | A v6 color patch sent only color. A newer reader recovered bytes `00 ff 7f 80 00` and the original revision. An undecodable v7 value blocked a v6 reader using only the envelope. Restart preserved the packet. |
| Duplicate IDs | The receiver rejects changes to retained live, staged or incompatible revisions. It rejects every covered, obsolete replay before it can raise the minimum. Once a payload is discarded the replica cannot tell whether its obsolete copy was altered. |
| Delete and recreate | Replaying the original delete and obsolete value left a tombstone on the old ID and a live replacement on the new ID. |

### Two unresolved outcomes

- **Reversed dates.** March 1–10 becomes 9–10 on one device and 1–8 on another. Combining the edits would give 9–8. The test kept whichever valid edit arrived first, staged the other and allowed unrelated work. The two orders still disagree.
- **Concurrent deletion.** A v6 delete and v7 edit to the same ID both survived. The older reader blocked. A capable reader retained the first state and held the other for resolution. This does not settle which should win, or demonstrate a fix for the [on-disk race in #738](01-replay.md#challenge-consolidation-and-retries).

Neither conflict converged in the original replica. [Q-02](README.md#q-02) now records the product decisions. The replica deliberately preserves the earlier behavior so the two failures remain reproducible. [Q-06](README.md#q-06) still needs to establish what a reader must retain and reconsider.

## Revision cost

**A three-field stay retained three revisions.** After one departure edit the replica used 1,393 bytes. After 100,000 it used 1,413 bytes versus 321 bytes for plain values. Each of four decimal counters grew by five digits. Membership and dependency bytes stayed at 355. The final in-memory lookup and save p95 were 0.000291 ms and 0.004833 ms. Repeated edits showed no sustained increase in lookup work.

![Stored bytes for one scalar field after acknowledgement. One writer needed 445 to 469 bytes. Eight disconnected writers needed 2,126 bytes for 10,000 total edits.](illustrations/revision-cost.svg)

The scalar series also gained an entry for its writer after the first replacement. With a fixed field count, retaining concurrent edits cost more than repeating one writer's saves. Each disconnected writer contributed one surviving candidate. The one-writer receiving replica has a smaller local sequence counter than the sending replica.

Object count and connectivity mattered too. The replica with 100,000 distinct scalar objects used 26,489,089 bytes. Combining 10,000 queued edits to one object reduced the queue from 2,377,780 bytes to **240 bytes**. The same number of edits to distinct objects still required 2,298,895 pending bytes. Losing an acknowledgement doubled the upload bytes. Retrying did not grow either queue.

### How to read the measurements

The [cost suite](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitRevisionCostTests.swift) used fixed IDs and UTC seconds starting at 1,800,000,000. Debug build, Xcode 27.2 (27B52), iPhone 17 simulator (iPhone18,3), iOS 27.2 (24B8117), Apple M5 Pro with 64 GiB, macOS 27.0 (26A425). One run, no random input. The fixture, oracle, encoding and buffer preparation were outside the timed regions.

- **repeat** alternates a two-digit scalar. **stay** alternates March 11 and 12 on a seeded March 1–10 stay in France. Stay counts and upload bytes exclude the seed. Both acknowledge every save.
- **distinct** creates one scalar per object. **width** seeds one object's fields individually before changing one. **writers** distributes 10,000 edits among independent installations. The receiving replica retains each concurrent candidate.
- **offline** varies distinct object count for 10,000 edits. The four samples are before combining, after combining, after resending the same bytes following a restart, then after acknowledgement.

### Encoded sizes

Sorted-key JSON. Versions and queued edits are counts. Other columns are bytes. **Total** is the sum of current values, member and inherited requirements, remaining revision metadata, pending edits and bookkeeping. Bookkeeping includes field keys, framing, empty containers and counters. No workload deleted data, so all tombstone counts and bytes are zero. **Plain** is a dictionary of field keys to winning values. **Sent** counts cumulative encoded edit arrays. Peak RSS is the process high-water mark sampled before reporting each row. It includes earlier work and cannot isolate a row's memory use. These last three columns are separate comparisons.

| Workload | Versions | Queued | Plain | Values | Groups | Revisions | Pending | Bookkeeping | Total | Sent | Peak RSS |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| repeat-1 | 1 | 0 | 54 | 20 | 33 | 173 | 0 | 219 | 445 | 228 | 266,715,136 |
| repeat-100 | 1 | 0 | 54 | 20 | 33 | 181 | 0 | 223 | 457 | 23,477 | 266,715,136 |
| repeat-10000 | 1 | 0 | 54 | 20 | 33 | 185 | 0 | 227 | 465 | 2,387,779 | 266,731,520 |
| repeat-100000 | 1 | 0 | 54 | 20 | 33 | 187 | 0 | 229 | 469 | 24,077,780 | 266,747,904 |
| stay-1 | 3 | 0 | 321 | 230 | 355 | 528 | 0 | 280 | 1,393 | 474 | 266,747,904 |
| stay-100 | 3 | 0 | 321 | 230 | 355 | 532 | 0 | 284 | 1,401 | 47,586 | 266,747,904 |
| stay-10000 | 3 | 0 | 321 | 230 | 355 | 536 | 0 | 288 | 1,409 | 4,797,792 | 266,747,904 |
| stay-100000 | 3 | 0 | 321 | 230 | 355 | 538 | 0 | 290 | 1,413 | 48,177,795 | 266,747,904 |
| distinct-100000 | 100000 | 0 | 5,300,001 | 2,000,000 | 3,300,000 | 17,688,895 | 0 | 3,500,194 | 26,489,089 | 23,188,895 | 302,759,936 |
| width-3 | 3 | 0 | 160 | 60 | 99 | 519 | 0 | 289 | 967 | 684 | 811,352,064 |
| width-1000 | 1000 | 0 | 53,001 | 20,000 | 33,000 | 174,893 | 0 | 35,190 | 263,083 | 229,893 | 811,352,064 |
| writers-1 | 1 | 0 | 54 | 20 | 33 | 185 | 0 | 223 | 461 | 2,387,779 | 811,352,064 |
| writers-2 | 2 | 0 | 54 | 40 | 66 | 368 | 0 | 224 | 698 | 2,385,556 | 811,352,064 |
| writers-8 | 8 | 0 | 54 | 160 | 264 | 1,472 | 0 | 230 | 2,126 | 2,372,224 | 811,352,064 |
| offline-1-before | 1 | 10000 | 54 | 20 | 33 | 185 | 2,377,780 | 225 | 2,378,243 | 0 | 811,352,064 |
| offline-1-combined | 1 | 1 | 54 | 20 | 33 | 185 | 240 | 225 | 703 | 0 | 811,352,064 |
| offline-1-retry | 1 | 1 | 54 | 20 | 33 | 185 | 240 | 225 | 703 | 480 | 811,352,064 |
| offline-1-drained | 1 | 0 | 54 | 20 | 33 | 185 | 0 | 227 | 465 | 480 | 811,352,064 |
| offline-10000-before | 10000 | 10000 | 530,001 | 200,000 | 330,000 | 1,758,894 | 2,298,895 | 350,190 | 4,937,979 | 0 | 811,352,064 |
| offline-10000-combined | 10000 | 10000 | 530,001 | 200,000 | 330,000 | 1,758,894 | 2,298,895 | 350,190 | 4,937,979 | 0 | 811,352,064 |
| offline-10000-retry | 10000 | 10000 | 530,001 | 200,000 | 330,000 | 1,758,894 | 2,298,895 | 350,190 | 4,937,979 | 4,597,790 | 811,352,064 |
| offline-10000-drained | 10000 | 0 | 530,001 | 200,000 | 330,000 | 1,758,894 | 0 | 350,192 | 2,639,086 | 4,597,790 | 811,352,064 |

### In-memory timing

Median / p95 in **milliseconds** from 100 independent checkpoint copies per row using `ContinuousClock`. The plain operations read or set one dictionary entry. A candidate save also updates local evidence and the queue. Merge measures the final 100 incoming edits, already decoded. Values near clock resolution are useful for scale only. The measurements exclude disk, observation, network requests and CloudKit overhead.

| Workload | Lookup | Save | Plain lookup | Plain write | Merge |
| --- | ---: | ---: | ---: | ---: | ---: |
| repeat-1 | 0.000208 / 0.000209 | 0.002709 / 0.003083 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| repeat-100 | 0.000208 / 0.000250 | 0.002833 / 0.003084 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| repeat-10000 | 0.000167 / 0.000209 | 0.002666 / 0.002792 | 0.0000415 / 0.000042 | 0.000084 / 0.000125 | — |
| repeat-100000 | 0.000167 / 0.000209 | 0.002750 / 0.003042 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| stay-1 | 0.000167 / 0.000209 | 0.003875 / 0.004208 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| stay-100 | 0.000167 / 0.000209 | 0.003875 / 0.004042 | 0.0000415 / 0.000042 | 0.000084 / 0.000125 | — |
| stay-10000 | 0.000208 / 0.000250 | 0.004291 / 0.005084 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| stay-100000 | 0.000209 / 0.000291 | 0.004625 / 0.004833 | 0.000042 / 0.000042 | 0.000125 / 0.000125 | — |
| distinct-100000 | 0.002896 / 0.006084 | 0.0120415 / 0.019875 | 0.000167 / 0.000291 | 0.000250 / 0.000375 | — |
| width-3 | 0.000167 / 0.000209 | 0.002625 / 0.002834 | 0.0000415 / 0.000042 | 0.000084 / 0.000125 | — |
| width-1000 | 0.000209 / 0.000250 | 0.002875 / 0.003125 | 0.000042 / 0.000042 | 0.000125 / 0.000125 | — |
| writers-1 | 0.000167 / 0.000209 | 0.002750 / 0.003083 | 0.000041 / 0.000042 | 0.000084 / 0.000125 | 0.002875 / 0.003000 |
| writers-2 | 0.000291 / 0.000292 | 0.003750 / 0.003958 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | 0.003917 / 0.004084 |
| writers-8 | 0.000709 / 0.000750 | 0.009125 / 0.009750 | 0.0000415 / 0.000042 | 0.000084 / 0.000125 | 0.008000 / 0.008083 |
| offline-1-before | 0.000250 / 0.000375 | 0.003209 / 0.005167 | 0.000042 / 0.000042 | 0.000125 / 0.000167 | — |
| offline-1-combined | 0.000167 / 0.000209 | 0.002667 / 0.002833 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| offline-1-retry | 0.000167 / 0.000209 | 0.002708 / 0.002875 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| offline-1-drained | 0.000167 / 0.000209 | 0.002708 / 0.002958 | 0.000042 / 0.000042 | 0.000084 / 0.000125 | — |
| offline-10000-before | 0.000292 / 0.000875 | 0.0035415 / 0.006000 | 0.000042 / 0.000125 | 0.000166 / 0.000250 | — |
| offline-10000-combined | 0.000292 / 0.000459 | 0.003333 / 0.004833 | 0.000042 / 0.000084 | 0.000125 / 0.000167 | — |
| offline-10000-retry | 0.000292 / 0.000666 | 0.003458 / 0.006417 | 0.000042 / 0.000083 | 0.000125 / 0.000250 | — |
| offline-10000-drained | 0.000292 / 0.000334 | 0.003334 / 0.003667 | 0.000042 / 0.000042 | 0.000125 / 0.000167 | — |

## Reproducing the result

From the repository root, set the benchmark flag for the measurement run. The default suite runs the cheap retention check and skips the timing loop. Each `CLOUD_SYNC_COST` line contains the environment or one row.

```sh
TEST_RUNNER_CLOUD_SYNC_BENCHMARK=1 ./test --only WhereCoreTests/CloudSyncKitReplayTests --only WhereCoreTests/CloudSyncKitRevisionCostTests
./tla-check --list
./tla-check CloudSyncKitCommitVisibility StorePerformSerialization
```

**December 19 baseline.** All 16 replay tests and both cost tests passed. With the opt-in flag removed, `./test --no-build WhereCoreTests` passed. Xcode's result summary recorded 1,044 passes, zero failures and three skips (timings, archive export and backup upgrade fixtures). The root wrapper reported 1,043 tests. `./swiftformat --lint Apple/Apps/Where/WhereCore/Tests/CloudSync*.swift` passed.

**December 26 review.** Repeated the focused command above on an iPhone 17 simulator, iOS 27.2. All 21 replay tests and both cost tests passed. The 22 workload rows matched the original counts and encoded byte columns. The table retains the December 19 timings and process memory samples.

The new tests include two [negative results](#when-every-edit-has-arrived). Passing those tests means they reproduced the stalls. The local correction test failed before the change to reconsider pending groups. The other checks exercise all six orders of the consolidated Portugal and March 14 example, changed packets while a sibling is missing and receipts with only the account or generation changed.

The [draft fixture](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L454-L528) now supplies the original field revisions and the full draft. A destination edit preserved an imported departure. A new destination revision still saying France invalidated the draft without creating a save. This checks fields with one original candidate. [02](02-local-contexts.md#proposed-context-api) still needs real context lifetimes and conflict previews.

The [PlusCal model](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md#results-from-december-19-2026) exhausted 1,464 and 108,350 distinct states for one and two moves respectively. All three deliberate faults and four reachability checks produced the expected traces. Both existing store cases matched.

The model assumes one writer, two fields, one optional restart, one optional retry, atomic writes and a verified baseline. The Swift queues also exercise competing writers and additional fields. Swift simulates persistence by encoding and restoring state between calls. The model separates receipt, validation, application and notification. Neither tests torn disk writes, undelivered records, actual SwiftData contexts, real clocks or CloudKit. See [02](02-local-contexts.md) and [03](03-transport.md) for the evidence still needed.
