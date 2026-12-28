# Can an old refresh bring back a retired inbox?

An inbox read can finish its network request, start a local save and lose access before the app resumes. Cancelling the read may leave a successful callback in flight. This [phase 04f](../../../../../../Plans/2026-12-06-plan-review/04f-performance.md) model checks whether the callback can put the old page back on screen.

**Verified for these model bounds and assumptions.** Checking the pairing generation and current read ticket at publication keeps the page authorized. **Falsified** for the variant that skips the check after the save.

## What the model represents

The December 9 client uses one main actor for all windows. Each branch of `Turn` represents one uninterrupted decision. A read can stay suspended across other decisions. We combine awaits that cannot publish the page or change ownership. Cancellation leaves work free to fail or complete late.

| State or event | Owner in the client |
| --- | --- |
| `pairing`, `capturedPair` | [ReviewSession](../../../MrReviewCore/Sources/ReviewSession.swift) changes generation when retiring or replacing a pairing. Values 1 and 3 represent different grants. Value 2 is the gap between them. |
| `source`, `capturedSource`, `planRemoved` | [PullSession](../../../MrReviewCore/Sources/PullSession.swift) retires a registration on removal or denial. The same address can return with another registration. Removing a standalone plan also invalidates Home, even with the same pairing and repository. |
| `issued`, `current`, `stage` | [InboxSession](../../../MrReviewCore/Sources/InboxSession.swift) admits one shared read in `freshInbox`. Polls, windows, alert checks and post-write refreshes can join it. A read checks ownership before asking SwiftData to save. Failure releases its own slot for retry. A retired task cannot clear a newer slot. |
| `visible`, `staleWrite` | `publishInbox` checks ownership again when the main actor resumes after the save. `restrictInbox` and pairing retirement clear the visible page and invalidate the ticket together. The registration check in the invariant relies on that invalidation. |
| `lateAfterReplacement` | A witness records a rejected callback after both identities changed, another request failed and its successor published successfully. |

`TypeOK` checks every variable. `VisibleIsAuthorized` checks pairing and repository membership independently of the ticket. `OnlyCurrentPublishes` catches stale publication even when both identities stayed the same. An earlier authorized page may remain visible during an ordinary retry.

The bound permits one pairing replacement, one source replacement, one plan removal and two or three admitted reads. We assume unique identities and synchronous invalidation when the device learns of access loss. The model starts without a saved page and ends with an idle step after all bounded work. It checks safety and deadlocks without fairness or a promise of network progress. It excludes detecting remote changes, disk contents after restart, notification delivery, PR windows and write authorization. Recheck the mapping if ownership moves across an await.

## Replacing review data while keeping the grant

Phase 06 adds a separate lifetime for review data. A phone can still be paired to the same mini and authorized for the same repository after its store disappears. Once the client learns of the replacement, it must clear the visible inbox and retire the outstanding read before resuming. The model represents that invalidation by clearing the current ticket. The client can also advance its local session epoch. An upload already on its way to the mini has different rules, checked in [StoreReplacement](../StoreReplacement/README.md).

With `ResetStore` enabled, the client can observe one replacement between any two turns. `store` and `capturedStore` let the invariant distinguish pages across it. They are independent of pairing, source and ticket. The negative control keeps the ticket. A read starts, suspends while saving, the store changes, and the callback displays the retired page despite unchanged credentials. The checked design invalidates the ticket. These bounds cover publication once a change is known, excluding time to detect a remote reset.

## Results

| Configuration | Reads | Generated / distinct states | Depth | Result |
| --- | ---: | ---: | ---: | --- |
| Reset.cfg | 2 | 11,863 / 3,560 | 12 | Exhausted, no violations or deadlocks |
| RetainedRead.cfg | 2 | 105 / 67 | 5 | Expected violation of VisibleIsAuthorized |
| Current.cfg | 2 | 2,751 / 926 | 11 | Exhausted, no violations or deadlocks |
| Retry.cfg | 3 | 14,804 / 4,427 | 14 | Exhausted, no violations or deadlocks |
| MissingGuard.cfg | 2 | 65 / 43 | 5 | Expected violation of VisibleIsAuthorized |
| Reachable.cfg | 3 | 12,853 / 4,220 | 13 | Expected violation of NoLateCompletionAfterRetry |

In the broken trace the first read reaches the store, the pairing retires and its callback exposes the page. In the reachability trace the original callback waits through re-pairing, a failed read, repository replacement and a successful retry. The original callback is rejected and page three stays visible. The expected failures stop at their witnesses.

Run `./test MrReviewCoreTests` for the [deterministic client tests](../../../MrReviewCore/Tests/SessionRecoveryTests.swift). `aRetiredInboxReadCannotReplaceItsSuccessor` holds the network response across invalidation and a replacement read, then exercises the later store callback boundary directly. `losingAnEmptySourceAlsoPurgesCachedDiagnostics` checks retirement without a visible row. `retiredPullCannotPublishIntoReplacementPairing` checks a suspended library read across re-pairing.

In phase 06, `sameGrantResetRetiresSuspendedHomeAndQuarantinesQueuedWork` suspends a Home read, observes a service reset with the same token and explicitly resumes the old publication callback. [ReviewSession](../../../MrReviewCore/Sources/ReviewSession.swift) retires the session and clears read ownership before replacing its local store. The test checks that the old page cannot return to the view or disk.

## Reproduce from the repository root

Use the same tool pins as the root checker, which discovers Where specifications. TLA+ Tools 1.7.4 supplies PlusCal 1.11 and TLC 2.19. The run used Temurin 21.0.8+9 and one worker. Translate only a disposable copy. The generated module, state directories and traces stay in the printed run directory.

```sh
set -eu
jar="$PWD/.build/tla/v1.7.4/tla2tools.jar"
mkdir -p "$(dirname "$jar")" .build/tla/runs
if [ ! -f "$jar" ]; then
  curl -fL https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar -o "$jar"
fi
echo "936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  $jar" | shasum -a 256 -c -
run=$(mktemp -d "$PWD/.build/tla/runs/inbox.XXXXXX")
echo "$run"
cp Apple/Apps/MrReview/Tools/Specifications/InboxPublication/*.{tla,cfg} "$run"
cd "$run"
mise --yes --no-config x java@temurin-21.0.8+9.0.LTS -- \
  java -cp "$jar" pcal.trans -nocfg -unixEOL InboxPublication
for model in Current Retry MissingGuard Reachable Reset RetainedRead; do
  exit_code=0
  mise --yes --no-config x java@temurin-21.0.8+9.0.LTS -- \
    java -XX:+UseParallelGC -Xmx1g -jar "$jar" -workers 1 -difftrace \
    -metadir "$model.states" -config "$model.cfg" InboxPublication > "$model.log" 2>&1 || exit_code=$?
  case "$model" in
    MissingGuard|RetainedRead) grep -F 'Invariant VisibleIsAuthorized is violated.' "$model.log" ;;
    Reachable) grep -F 'Invariant NoLateCompletionAfterRetry is violated.' "$model.log" ;;
    *) test "$exit_code" = 0 ;;
  esac
  grep 'states generated' "$model.log"
done
```
