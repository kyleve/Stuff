# When may Camera delete its copy?

A successful upload can still be sitting in a temporary directory. If the Mac restarts there, a receipt sent too early can cost the owner an original. The [archive proposal](../02-archive.md#what-a-receipt-means) requires a recoverable Mac copy **and** a matching receipt for the precise item being removed.

This is design evidence for [Daylight](../README.md#review-and-delivery), 2026-12-26, base `3e223343a`. It covers the ordering of the handoff. It cannot establish that a disk, network, decoder or future implementation fulfills the assumptions below.

## What the model represents

[PlusCal source](ArchiveHandoff.tla) · [Case manifest](manifest.json). Each branch of `Event` is a single step. Other actions can run between any two steps, including between verifying, committing, sending a receipt, recording it and removing the local copy.

| Model | Proposed correspondence and assumption |
| --- | --- |
| One item | A stable resource key bound to one length and digest. New revisions get new keys. The model assumes that conflicting content for the same key is rejected and that receipts check all three values. |
| `phone`, `active` | Camera has the bytes and may have a transfer outstanding. A timeout or Camera restart can forget attempts. No attempt can change the content of an existing item. |
| `staged`, `durable` | Complete, verified temporary bytes can disappear. Commit means the exact bytes and their identity can be recovered after a Mac restart. A retry can ask for that same result. Partial input cannot enter either set. |
| `replies`, `lost` | A receipt in transit may outlive an attempt. It can also disappear. The model collapses duplicate replies for the same immutable identity. `lost` only observes the latter case. |
| `accepted` | Camera durably accepts a matching result before cleanup. Other active readers can delay removal. The model allows immediate removal to check the most permissive timing. |

## Results

The three designs share `TypeOK` and `CopySurvives`. The latter fails if even counting temporary bytes there is no surviving copy. The candidate also checks `ReceiptIsDurable` so only a recorded receipt backed by committed bytes can justify a removal. All cases check for deadlock. Completion has an explicit idle step.

| Case | Items | Generated / distinct | Depth | Verdict |
| --- | ---: | ---: | ---: | --- |
| [Acknowledge temporary bytes](Early.cfg) | 2 | 230 / 104 | 7 | Falsified |
| [Accept another item’s receipt](Unbound.cfg) | 2 | 165 / 73 | 8 | Falsified |
| [Commit and match](Pair.cfg) | 2 | 829 / 256 | 19 | Verified for these model bounds and assumptions |
| [Same design](Three.cfg) | 3 | 19,049 / 4,096 | 28 | Verified for these model bounds and assumptions |
| [Same design](Four.cfg) | 4 | 393,969 / 65,536 | 37 | Verified for these model bounds and assumptions |

Read the two failing traces and carry them into [deterministic transfer tests](../02-archive.md#evidence-for-refinement).

1. The Mac verifies A and sends a premature receipt. A restart removes the temporary bytes. Camera receives the delayed reply and deletes A. Neither device has A.
2. Camera starts A and B. The Mac commits A and replies for A. An unbound completion credits B. Camera deletes B before the Mac receives it.

The `ClearedAfterLoss` witness reached both originals on the Mac and neither on Camera after losing and retrying A’s receipt (765 generated, 243 distinct, depth 16). The passing searches exhausted the state space without error. No fairness or eventual delivery is assumed. A witness demonstrates one possible recovery.

Excluded are key allocation and conflict handling, false content verification, mutations outside the protocol, archive removal or replacement, disk failure after commit, power-loss durability of the filesystem, camera callbacks and media rendering. Verify those boundaries separately. Revisit the model when the identity, acknowledgment point or cleanup authority changes.

## Repeat the check

Run from the repository root at a commit containing the exact inputs. Use a temporary evidence home with the repository’s pinned Java installed. The [checker](../../../tla-check) translates a copy under `.build/tla/runs/`. Default Where model discovery does not include this proposal.

```sh
run_home="$(mktemp -d)"
java_path="$(mise where java@temurin-21.0.8+9.0.LTS)/bin/java"
PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME="$run_home" TLA_JAVA="$java_path" \
  ./tla-check --review-at "$(git rev-parse HEAD)" --witness pair ClearedAfterLoss \
  Plans/2026-12-26-sun-camera/ArchiveHandoff
```

The repository pins TLA+ tools 1.7.4 (TLC 2.19, PlusCal 1.11) and Temurin 21.0.8+9. The JAR SHA-256 is `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`. The local Java executable SHA-256 was `0045ae168ee132bbf469a26fb17dac6d1dee431c9b7826474f3b6ee574a997c9`. Translation succeeded. Check `check/summary.json`, `check/generated/ArchiveHandoff.tla`, both negative logs and `witness.log` in the reported capture directory. The two expected violations and the reachability witness must match the stated properties.
