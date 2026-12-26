# Can a restart expose half a linked move?

**Verified for these model bounds and assumptions.** In the [phase 01 proposal](../../../Plans/2026-12-18-cloud-sync-kit/01-replay.md#can-an-interruption-expose-half-a-move)
at `bc1ba008c`, a tablet may skip a superseded save. It must never show a
departure from one move beside an arrival from another. The [model](CloudSyncKitCommitVisibility.tla)
exhausted one and two moves, including interruptions between receipt, validation,
application and notification. Three weaker designs were **falsified**.

## What the model represents

One phone changes two linked stays in one fixed, compatible store scope. Both
installations have a verified March 10 / 10 baseline (`0`). Move `1` sets both
endpoints to 12. Move `2` sets both to 14 after observing move 1. An edit ID is
the move ID and field. Each member requires both IDs of its move. Only this
single-writer history lets `>=` represent observed supersession. For example,
departure 12 and arrival 14 cover both requirements of move 1, but the arrival
itself requires departure 14. The pair is incomplete.

The [test replica](../../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift) and
[replay schedules](../../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift) are
in-memory counterparts. In this model the other endpoints stay fixed, so their validation requirements are always satisfied. Only Swift exercises changing outer endpoints and concurrent authors. The model checks the proposed boundaries below. Each
label is a separate indivisible step, with all enabled orderings allowed.

| Model action and state | Proposed contract and test correspondence |
| --- | --- |
| `Save`, `saved`, `pending` | `save` commits both current rows, their revisions and pending work atomically. A cancelled or failed save before this point leaves the previous state. |
| `Combine` | `consolidate` atomically replaces the two pending saves with move 2. Both fields have successors. Copies already in flight remain valid. |
| `Upload`, `sent`, `Retry`, `retry`, `wire` | The scripted queue copies both edits. One pending upload may be retried once, even before the original arrives. Attempt numbers distinguish messages without changing edit IDs. |
| `Receive`, `inbox` | Transport places one member in volatile memory. Either field and either attempt may arrive first. |
| `Stage`, `staged`, `supplied` | `receive` durably accepts a member by identity. Known or superseded edits have no new effect. `supplied` records accepted IDs for the checker only. |
| `CheckCoverage`, `checkDue`, `prepared` | `group(startingAt:)` checks requirements, including those of successors. Staging invalidates a prior decision. Any complete surviving pair can be selected. |
| `Apply`, `durable`, `effects` | `apply` replaces both rows and retires covered staging in one write. `effects` counts changes per move to catch reapplication even if dates stay equal. |
| `Acknowledge`, `acknowledged` | The caller must have durable evidence of both effects or their successors. `acknowledge` atomically retires only the matching upload. A late callback can race a new save or restart. |
| `Notify`, `notifyDue`, `visible` | A callback rereads the durable pair. Several applications may share one refresh. |
| `Restart`, `restart` | One interruption drops the inbox, prepared decision and pending notification. Reload the durable pair and recheck remaining staging. Sender state is durable and transport copies are external. |
| `WaitForNetwork` | After local processing ends with nothing in transit or unsent, waiting is allowed even if a receipt never comes. |

Swift runs staging, validation and application synchronously in `receive`.
The model permits interruptions between them and coalesced observation after
the call. It represents the surviving rows of a group, abstracting the order
of the Swift search and removal of redundant edits. `supplied`, `effects` and
the restart and retry classifications never select data for recovery.

## What TLC checked

- `TypeOK` covers every variable. `CompletePairs` and `CommittedPublication`
  require complete committed snapshots and forbid durable regression.
- `NoDuplicateEffect` permits at most one durable application per move.
  `LatestAccountedFor` keeps the newest save pending until acknowledged.
- `AcknowledgementsSurvive` checks that every acknowledged member remains
  accounted for. Before interruption the control can rely on inbox contents.
  Restart empties the inbox, leaving only durable rows or staged evidence.
- `LatestWhenProcessed` independently checks each fully supplied move once
  the inbox, coverage checks, prepared writes and notifications have drained.
  The visible and durable result must reflect that move or a later one.

There is no fairness assumption or state constraint. Delivery and acknowledgements
can be delayed indefinitely. A crash before durable receipt can require another
delivery. These checks establish no deadline or eventual delivery. They exclude
concurrent authors, malformed edits, invalid dates, first sync, account changes,
multiple store owners, torn writes, disk durability and actual CloudKit callbacks.
Changes to these assumptions or boundaries require a new comparison and run.

## Results from December 19, 2026

Discovery found both concerns. Run these commands from the repository root.

```sh
./tla-check --list
./tla-check CloudSyncKitCommitVisibility StorePerformSerialization
```

| Configuration | Moves | Generated / distinct | Depth | Result |
| --- | ---: | ---: | ---: | --- |
| `OneMove.cfg` | 1 | 4,516 / 1,464 | 17 | Exhausted, no error or deadlock |
| `TwoMoves.cfg` | 2 | 505,884 / 108,350 | 26 | Exhausted, no error or deadlock |
| `Immediate.cfg` | 1 | 8 / 7 | 4 | Falsified `CompletePairs` |
| `EarlyAck.cfg` | 1 | 167 / 116 | 7 | Falsified `AcknowledgementsSurvive` |
| `Duplicate.cfg` | 1 | 3,043 / 1,215 | 14 | Falsified `NoDuplicateEffect` |
| `SkipAfterPartialRestart.cfg` | 2 | 326,594 / 80,391 | 18 | Reached skipped move after restart |
| `SettledRetry.cfg` | 2 | 328,081 / 80,705 | 19 | Reached drained retry after restart |
| `Intermediate.cfg` | 2 | 157,752 / 42,625 | 15 | Reached 12 / 12 with a later member staged |
| `MixedStaging.cfg` | 2 | 17,071 / 6,625 | 11 | Reached 10 / 10 with 12 and 14 staged |

The [manifest](manifest.json) requires the named violation for each control
and negated reachability assertion. Those seven searches stop at the first
matching state. Only the two exhaustive runs check the whole graph.

### Failure schedules for Swift replay

1. [Immediate publication](CloudSyncKitCommitVisibility.tla#L89-L100). Save
   and upload 12 / 12. Publish the first departure on receipt. The observer
   sees **12 / 10** while the durable pair is 10 / 10.
2. [Early acknowledgement](CloudSyncKitCommitVisibility.tla#L143-L153). Save
   and upload 12 / 12. Receive both members into the inbox, retire the upload
   and [restart](CloudSyncKitCommitVisibility.tla#L164-L178) before staging.
   The sender has no pending work. The tablet has **10 / 10** and no evidence
   of the acknowledged move.
3. [Missing duplicate check](CloudSyncKitCommitVisibility.tla#L102-L115).
   Save, upload and retry 12 / 12. Receive departure twice and arrival once.
   Stage the original pair, check and [apply](CloudSyncKitCommitVisibility.tla#L130-L141).
   Stage the duplicate departure and check again. Reusing the durable arrival
   gives **two applications** of 12 / 12 before any notification.

### Witness schedules

- Upload both moves. Stage departure 12 and restart. Stage departure 14 and
  arrival 14. Apply once, acknowledge 1 then 2 and publish 14 / 14. Arrival 12
  is still in flight. The first acknowledgement leaves move 2 pending.
- Combine both moves. Apply 14 / 14, restart before acknowledgement, then retry
  both members and acknowledge. The pending queue drains with one application.
- Stage departure 12, arrival 12 and departure 14. Apply and publish 12 / 12.
  Departure 14 stays staged until its matching arrival is available.
- Stage departure 12 and restart. Stage arrival 14. The coverage check finds
  no valid group, so both the durable and the displayed pair stay 10 / 10.

The separate [store model](../StorePerformSerialization/README.md) verified
`Current.cfg` for its bounds (20 generated, 13 distinct, depth 5, deadlock
checking disabled there). `Broken.cfg` falsified `AtMostOneOutermost` when
B entered while A held the transaction (4 generated, 4 distinct, depth 3).

[The checker](../../../tla-check) translated both isolated copies with PlusCal
1.11 and ran the TLA+ 1.7.4 distribution (TLC2 2.19) on Eclipse Temurin 21.0.8+9.
SHA-256 for `tla2tools.jar` was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`.
The mise macOS arm64 JDK archive pin was `59422c2292ae4e76b87e00d8808dbe49cffa39af731e08bb0292ddb0af4e0261`.
Local output under `.build/tla/runs/` used `CloudSyncKitCommitVisibility.wMQY7w/`
and `StorePerformSerialization.KjFqON/`. Each contains `generated/<concern>.tla`,
`logs/` and `summary.json`. Reruns choose fresh suffixes.
