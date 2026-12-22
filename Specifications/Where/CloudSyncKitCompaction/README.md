# Can a device retire the old history without losing a save?

**Verified for these model bounds and assumptions.** Any eligible device can prepare a replacement. Only a complete replacement based on the still-current publication revision can take over. Keep the previous history readable through confirmation. Retire only its covered inputs. A lost reply gives no permission to delete a candidate.

The [PlusCal model](CloudSyncKitCompaction.tla) checks the [01a proposal](../../../Plans/2026-12-18-cloud-sync-kit/01a-compaction.md) reviewed at [7bd5e04b7](https://github.com/kyleve/Stuff/tree/7bd5e04b71ab0f6dbefda35388f987024d8462bb). Ten weaker designs were **falsified**. The two candidate runs exhausted their graphs with no invariant errors or deadlocks. This is a proposed protocol. CloudKit feasibility, real durability and protection against corrupt data are **inconclusive**.

## What must survive?

One compatible account and history starts with published commit 0. Each writer has one different offline save already durable in its queue. Each commit has two required facts, its data and its evidence. For a [confirmed date choice](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates), the dates alone cannot tell a later reader which competing revisions were considered. Losing either fact fails this check.

The head names one immutable checkpoint and the subsequent commits, called the tail. Its logical manifest specifies which facts are required. A fresh reader follows only those references. A private backup or unreachable file cannot make a broken publication pass. The model keeps all represented obligations and can remove their original physical records. It neither chooses which real revisions are redundant nor demonstrates a storage bound.

## Proposed correspondence

Each action is one labeled PlusCal step. The [earlier visibility model](../CloudSyncKitCommitVisibility/README.md) covers partial receipt of linked moves. Here the competing entry points are upload, compaction, resumption, receipt processing and cleanup. No Swift implementation exists. [Replica identities and requirements](../../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift#L43-L76) and the [late receipt test](../../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L503-L565) supply examples, not an implementation of these boundaries.

| Action and state | Required boundary |
| --- | --- |
| `Capture`, `head`, `cut` | Read a revision with an authoritative description of required inputs. The tuple changes on every publication. Each checkpoint slot has a fresh identity, and the tail only grows within a slot. |
| `ReadInputs`, `source` | Fetch later. Retired inputs may be unavailable. Even for a current revision the client can be missing the evidence of commit 0. |
| `CopyRows`, `CopyEvidence`, `images` | Stage the two parts separately under that attempt's private identity. These represent durable completion, not merely starting an upload. |
| `Submit`, `phase` | Validate the staged image against the captured manifest, then send a request. An incomplete attempt defers. Nothing published changes yet. |
| `Install`, `Matches` | At the authority, compare the entire captured revision and replace the head indivisibly. A stale request fails. A fresh compaction needs a new attempt. |
| `Interrupt`, `Confirm` | A restart loses the request handle before installation or the reply afterward. An outstanding request may still win. Confirm by success reply or by observing the active checkpoint identity. Otherwise leave uncertain work alone. |
| `RetireRecord`, `live`, `RetireBase`, `Finish` | Delete individual immutable inputs of a confirmed cut, in either order, even after further publications. Physical identities cannot be linked again. `UnsafeCollection` is enabled only in two broken designs. |
| `Refresh`, `ticket`, `pending` | After a stale write, replace the expected revision and preserve the original queued edit. The model assumes a successful, authorized baseline refresh and an independent durable queue. |
| `Append`, `Receipt` | A conditional append makes a complete, independently valid upload reachable at the same point the head advances. A receipt may retire pending work only with durable coverage. A retry of an already covered ID adds no effect. |
| `Rest` | Permit idle time once all uploads have receipts and each attempt is finished, denied, deferred or has nothing left to copy. |
| `accepted`, `refreshed`, `recovered` | Checker-only observations of successful publications, refreshes after physical retirement of commit 0 and recovered confirmations. None authorizes a protocol action. |

`TypeOK` checks every variable. `PublishedSurvives` requires exactly the accepted data and evidence to be reachable from the current head after every step. `OfflineWorkSurvives` independently requires each original offline edit to be pending or fully recoverable. `NoRetiredReference` forbids a tail pointing at deleted records.

A pending step can wait indefinitely. An interruption before submission leaves unreferenced staging. The model splits loss of the publisher's handle on either side of the server write. It assumes the attempt identity and captured retirement list survive restart. It never uses the hidden difference between an outstanding request and a lost reply to authorize deletion. A local lock, timer or cancellation cannot exclude a competing device. There are no state constraints, fairness assumptions, deadlines or liveness claims.

## Cases and results

December 20, 2026. Each builder has one attempt and at most one interruption. Each writer has one stable edit, initially prepared against the original head. It may refresh after further changes. The [manifest](manifest.json) requires the exact violation for controls and for negated reachability checks. Only the first two rows exhaust the graph. All cases use the same safety checks.

| Configuration | Builders / writers | Generated / distinct | Depth | Result |
| --- | --- | ---: | ---: | --- |
| [Single.cfg](Single.cfg) | 1 / 1 | 205 / 123 | 14 | Exhausted |
| [Race.cfg](Race.cfg) | 2 / 2 | 291,389 / 94,769 | 29 | Exhausted |
| [EarlyDelete.cfg](EarlyDelete.cfg) | 1 / 1 | 49 / 35 | 6 | Falsified `PublishedSurvives` |
| [RowsOnly.cfg](RowsOnly.cfg) | 1 / 1 | 57 / 42 | 6 | Falsified `PublishedSurvives` |
| [BaseOnly.cfg](BaseOnly.cfg) | 1 / 1 | 77 / 53 | 8 | Falsified `PublishedSurvives` |
| [StaleWriter.cfg](StaleWriter.cfg) | 1 / 1 | 139 / 81 | 10 | Falsified `PublishedSurvives` |
| [ForgetQueue.cfg](ForgetQueue.cfg) | 1 / 1 | 80 / 55 | 8 | Falsified `OfflineWorkSurvives` |
| [CollectInFlight.cfg](CollectInFlight.cfg) | 1 / 1 | 109 / 72 | 9 | Falsified `PublishedSurvives` |
| [CollectAfterReply.cfg](CollectAfterReply.cfg) | 1 / 1 | 140 / 90 | 11 | Falsified `PublishedSurvives` |
| [Sweep.cfg](Sweep.cfg) | 1 / 1 | 155 / 92 | 11 | Falsified `PublishedSurvives` |
| [Preflight.cfg](Preflight.cfg) | 1 / 1 | 79 / 55 | 8 | Falsified `PublishedSurvives` |
| [SelfCheck.cfg](SelfCheck.cfg) | 1 / 1 | 68 / 47 | 7 | Falsified `PublishedSurvives` |
| [Contest.cfg](Contest.cfg) | 2 / 1 | 7,620 / 3,331 | 16 | Witness against `NoContest` |
| [Return.cfg](Return.cfg) | 1 / 1 | 189 / 118 | 13 | Witness against `NoReturn` |
| [SecondCut.cfg](SecondCut.cfg) | 2 / 1 | 12,008 / 4,953 | 23 | Witness against `NoSecondCut` |
| [LateRequest.cfg](LateRequest.cfg) | 1 / 1 | 66 / 46 | 7 | Witness against `NoLateRequest` |
| [LostReply.cfg](LostReply.cfg) | 1 / 1 | 117 / 75 | 10 | Witness against `NoLostReply` |
| [Incomplete.cfg](Incomplete.cfg) | 1 / 1 | 51 / 36 | 6 | Witness against `NoIncomplete` |

## Failure traces to replay

Repeat these schedules against disposable adapters in [03](../../../Plans/2026-12-18-cloud-sync-kit/03-transport.md#check-checkpoint-publication). Stop at the named failure in the broken version and require all committed effects and pending work in the candidate.

| Control | Shortest observed failure |
| --- | --- |
| EarlyDelete | Submit the new checkpoint and delete 0. The old head still points at 0. |
| RowsOnly | Copy the data, skip the evidence and publish. The new head cannot recover the decision. |
| SelfCheck | Read an incomplete input, copy it faithfully and verify against that same input. The missing evidence passes unnoticed. |
| BaseOnly | Capture, append 1, then finish copying and install against the same base. The replacement hides 1. |
| Preflight | Check the entire revision and send. Append 1 before installation. Replacing without another comparison loses 1. |
| StaleWriter | Install, then let an old writer restore the old base plus 1. Confirm the checkpoint and retire 0. The writer still points at 0. |
| ForgetQueue | Install and refresh. Dropping the offline queue loses 1 before publication. |
| CollectInFlight | Send, restart, see an unchanged head and delete the staged image. The delayed request succeeds and points at nothing. |
| CollectAfterReply | Install, let another writer append 1, then lose the reply. Mistaking the changed head for rejection deletes its active checkpoint. |
| Sweep | Install, append 1, confirm and delete 1 during a blanket cleanup. Only 0 belonged to the cut. |

The six witnesses reach competing submissions with one rejection, refresh and upload **after** retirement, two successive cuts with the old checkpoint removed, a detached request, a lost reply after an append, and refusal of an incomplete source. Their negated invariants deliberately fail. They establish reachability, not eventual progress.

## Reproduce and interpret

```sh
./tla-check --list
./tla-check CloudSyncKitCompaction CloudSyncKitCommitVisibility
```

The root checker translated isolated copies with PlusCal 1.11, TLA+ distribution 1.7.4 (TLC2 2.19) and Eclipse Temurin 21.0.8+9. The TLC JAR SHA-256 was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`. The cached arm64 Java launcher's SHA-256 was `0045ae168ee132bbf469a26fb17dac6d1dee431c9b7826474f3b6ee574a997c9`. This run retained `.build/tla/runs/CloudSyncKitCompaction.ectTLK/generated/CloudSyncKitCompaction.tla`, sibling `logs/` and `summary.json`. The nine earlier visibility cases also matched in `.build/tla/runs/CloudSyncKitCommitVisibility.v4exPG/`. Reruns choose fresh directories.

A real store must supply trustworthy manifest coverage, immutable identities, durable storage, publication checks on **all** write paths and recovery from an unavailable old baseline. The model abstracts writer staging, field merges, repeated account changes, stale readers partway through a download, corruption, orphan collection, scheduling and the trigger policy. An unconfirmed attempt can consume space forever. Continued writes can starve compaction. Change the assumptions or protocol and the verdict needs a new check.
