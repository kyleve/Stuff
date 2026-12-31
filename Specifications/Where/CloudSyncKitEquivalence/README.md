# Does a checkpoint change what the next edit means?

**Verified for these model bounds and assumptions.** In [experiment 01b](../../../Plans/2026-12-18-cloud-sync-kit/01b-equivalence.md), the checkpoint reader agreed with the full history after every step. Eight weaker summaries failed. One preserved the dates, authors and automatic fallback but changed which edits the next Save would settle.

Consider two devices that show March 1–12 after a date conflict. The same phone edit A arrives on both. If Save settled A, the dates stay **1–12**. If Save settled only the Mac's identical March 9 edit, A changes the stay to **9–12**. Preserve the identity of the edit a person considered. Remembering the rejected day alone loses that distinction.

## What each reader knows

The [model](CloudSyncKitEquivalence.tla) checks the [date rule](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return) and [delivery examples](../../../Plans/2026-12-18-cloud-sync-kit/03-transport.md#two-deliveries-of-march-9) from [the reviewed plan](https://github.com/kyleve/Stuff/tree/9a30bc979012733dd566bbf687569be686d95af9/Plans/2026-12-18-cloud-sync-kit). These are proposed boundaries. There is no storage implementation here.

| Model | Proposed meaning |
| --- | --- |
| `choice` | Fix one possible tablet action for this history. It may never arrive. |
| `Deliver` | Give both readers one complete, immutable edit in a single step. Delivery may precede the inputs its author saw. Include their relevant identities and validation values in the edit itself. Repeating the same ID has no additional effect. |
| `history` and `Reference` | Retain every delivered ID. Compute supersession and selection from that set on each read. Delivery order confers no priority. |
| `image`, `tail` and `Fold` | Read only the installed checkpoint and subsequent inputs. Keep eligible arrivals, the winning departure, original field metadata, independent decisions, IDs excluded by later edits and the destination change. A tombstone leaves only deletion and replacement membership. |
| `Install` | At any nonempty tail, build a replacement from that image and tail, then discard the entire tail atomically. Repeat after any later delivery. Only the broken designs change the result of `Fold` at installation. |
| `removedHidden` | Witness only. Records that an image with A hidden behind the tablet departure was followed by installation of the tablet extension. Neither reader can use it. |

The readers share the pure selector `Observe`. Compare deletion and replacement membership, visible dates, original revisions, authors, UTC times, validation companions, destination, fallback and decisions. Each decision has its own provenance, reviewed IDs, selected pair and explicit or implicit origin. For a fallback, each reader also reconstructs the scope, selected revisions and March 12 preview for a possible local save. `Examples` checks literal outcomes separately, including the losing decision's provenance. Agreement alone could miss an error in the shared policy.

## Inputs and bounds

The seed author saved March 1–10 at 07:00 UTC. A token identifies one revision with fixed data, recoverable without the log.

| Input | Authored meaning |
| --- | --- |
| A, B | Phone at 09:00 and Mac at 08:30 independently move arrival to March 9. |
| C | The phone replaces A with March 5 after clock rollback to 08:00, still using departure 10. |
| T, U | The tablet shortens departure to 8 at 10:00. A separate writer extends it to 12 at 11:00. Both saw the original arrival. |
| EA or EB, SA or SB | At 10:30 the tablet saw T and the named arrival. It accepts the displayed March 1 and changes departure to 12 (E) or 7 (S). Only departure gets a new field revision. |
| KA or KB | At 10:30 explicitly keep March 1–8 over the named arrival. Carry the selected T revision even when its separate delivery is late. |
| G, D, R | One independent destination change, an explicit deletion of this ID and creation under a different ID. Only presence varies for these inputs. |

Small uses A, T, U and EA. Full uses A, B, C, T, U, G, D, R and one of the six tablet actions. Explore every subset, order, retry and repeated installation for each choice. Input can always run. This safety comparison assumes no fairness or eventual delivery. There are no competing timestamp ties. Within this alphabet U always wins once received, so the checkpoint can omit earlier departures while retaining decisions separately.

## Traces and results

On December 21, 2026, both candidates exhausted their queues with type, deadlock, example and equality checks enabled. Each weaker design was **falsified** at the named invariant. Each `No…` invariant deliberately denies a required schedule. Its failure witnesses that schedule on the full candidate. Counts for these early stops cover only the search through the first failure. **◇** means install a checkpoint and drop the tail. Read left to right in delivery order.

| Configuration | Result or failed invariant | Generated | Distinct | Depth | Trace or outcome |
| --- | --- | ---: | ---: | ---: | --- |
| [Small.cfg](Small.cfg) | Pass | 1,063 | 216 | 11 | Four inputs. Exhausted without error or deadlock. |
| [Full.cfg](Full.cfg) | Pass | 6,346,470 | 634,960 | 20 | Nine inputs per choice. Exhausted without error or deadlock. |
| [DisplayOnly.cfg](DisplayOnly.cfg) | `SameResolution` | 640 | 356 | 4 | A T ◇ loses the automatic fallback. Both readers still show 1–8. |
| [OneHidden.cfg](OneHidden.cfg) | `SamePreview` | 3,276 | 1,554 | 5 | A B T ◇ drops B. Both retain the fallback but disagree about what the next Save would settle. |
| [ForgetLoss.cfg](ForgetLoss.cfg) | `SameResolution` | 1,739 | 853 | 4 | SA U ◇ drops the losing save’s acceptance. Both show 1–12. |
| [ByValue.cfg](ByValue.cfg) | `SameDates` | 889 | 459 | 4 | EA ◇ B blocks an unseen March 9. Only the full history reaches 9–12. |
| [Reauthor.cfg](Reauthor.cfg) | `SameProvenance` | 100 | 90 | 3 | EA ◇ credits the original March 1 to the tablet at 10:30 under a new revision. |
| [ForgetChoice.cfg](ForgetChoice.cfg) | `SameResolution` | 460 | 270 | 3 | KA ◇ loses the explicit decision even though A remains blocked. |
| [ForgetDelete.cfg](ForgetDelete.cfg) | `SameDeletion` | 140 | 104 | 3 | D ◇ brings the deleted stay back. |
| [ForgetClock.cfg](ForgetClock.cfg) | `SameDates` | 829 | 434 | 4 | C ◇ A forgets the replacement. The checkpoint reader selects 9 instead of 5. |
| [Retry.cfg](Retry.cfg) | `NoRetry` | 69,515 | 25,437 | 7 | A T ◇ EA ◇ A gives 1–12 after removing A and replaying it. |
| [Unseen.cfg](Unseen.cfg) | `NoUnseen` | 25,683 | 10,365 | 6 | B EB T ◇ A gives 9–12. Only B was settled. |
| [Return.cfg](Return.cfg) | `NoReturn` | 16,027 | 6,988 | 6 | A T G ◇ U gives 9–12 with the changed destination. |
| [LosingSave.cfg](LosingSave.cfg) | `NoLosingSave` | 36,499 | 14,152 | 6 | SA T U ◇ A gives 1–12. SA still settles the late arrival. |
| [Explicit.cfg](Explicit.cfg) | `NoExplicit` | 49,327 | 18,496 | 6 | A KA T ◇ U gives 1–12 with the explicit choice. |
| [LateEdit.cfg](LateEdit.cfg) | `NoLateEdit` | 5,036 | 2,307 | 5 | D R ◇ T leaves only the replacement stay. |
| [Rollback.cfg](Rollback.cfg) | `NoRollback` | 3,749 | 1,747 | 5 | B C ◇ A keeps B as the March 9 author. The phone had replaced A. |

Replay these schedules against [local storage](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-must-hold-across-retries) and [a fresh receiver](../../../Plans/2026-12-18-cloud-sync-kit/03-transport.md#two-deliveries-of-march-9). The comparison starts after admission of complete inputs. An interruption is equivalent to stopping before or after a step only if the implementation can make that boundary atomic. [01a](../CloudSyncKitCompaction/README.md) treats publication races separately. This result excludes partial transfers, expiry, linked stays, nested commits, multiple competing decisions, other policies, storage cost and any Swift or CloudKit behavior. Recheck the mapping if the rules or available evidence change.

## Reproduce

```sh
./tla-check --list
./tla-check CloudSyncKitEquivalence
```

The [manifest](manifest.json) requires the specific failures above. Checked the generated actions and traces in `.build/tla/runs/CloudSyncKitEquivalence.bg9GWl/` under `generated/`, `logs/` and `summary.json`. Each run uses a fresh directory. The root checker used PlusCal 1.11, TLA+ distribution 1.7.4 with TLC2 2.19 and Temurin 21.0.8+9. SHA-256 for the JAR was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88` and for the cached Java launcher `0045ae168ee132bbf469a26fb17dac6d1dee431c9b7826474f3b6ee574a997c9`.
