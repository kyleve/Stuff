# Does the service block private discussion after losing access?

A short GitHub access lease can still be valid when the next discussion page identifies a different viewer. Once the service observes that change, does it block both new and pending requests for private feedback or drafts?

**Falsified for the access policy in `d4d4c6666`.** The first read returned its own saved workspace after a viewer mismatch. **Verified for these model bounds and assumptions** for the revised policy in `3a17e1846`. The service blocks both registrations on a viewer change, blocks only the affected registration on repository denial, and retains an authorized fallback during an outage.

## What the model checks

The [model](DiscussionAccess.tla) starts with two repositories for one viewer, one PR in each and a private journal in each original registration. An owner can re-enable each repository once with the same verified account and repository IDs but a fresh registration UUID. Each request can independently succeed, lose repository access, observe a different viewer or encounter a transient failure.

| State and atomic step | Service boundary |
| --- | --- |
| `issued`, `lane`, `captured`, `Admit` | [Listener.swift](../../Sources/MrReviewServiceCore/Listener.swift#L293) routes paired `.code(.read)` requests to [CodeReviewService.swift](../../Sources/MrReviewServiceCore/CodeReviewService.swift#L110). Admission is after device, lease and pin verification. Each viewer, repository and PR has one inspection lane. A caller finding it busy goes directly to the local workspace check. |
| `Observe`, `observed` | [PullWork.run](../../Sources/MrReviewServiceCore/PullReader.swift#L17) releases the library actor. On resumption [checkedDiscussion](../../Sources/MrReviewServiceCore/CodeReviewService.swift#L48) receives the result. `observed` independently records which current registrations the evidence requires blocking. Both registrations belong to the same viewer. A callback for an obsolete UUID cannot retire its successor. |
| `hidden`, `persisted`, `DenyRepository` | [handleDenial and lostAccess](../../Sources/MrReviewServiceCore/PullCatalog.swift#L382) hide each affected source in memory and attempt synchronous catalog saves in the same actor turn. Any subset can persist. [pullSource](../../Sources/MrReviewServiceCore/PullCatalog.swift#L238) checks both. An independent discovery or API check can deny one repository during the wait. |
| `journal`, `reply`, `ReturnWorkspace` | [CodeJournal](../../Sources/MrReviewServiceCore/CodeReviewService.swift#L26) keys private data by registration and PR. The model retains old keys. [The reader](../../Sources/MrReviewServiceCore/CodeReviewService.swift#L163) can resume after a competing action. [workspace()](../../Sources/MrReviewServiceCore/CodeReviewService.swift#L129) rechecks the source and encodes without another suspension. The reply records actual and permitted results at this point. Earlier responses remain authorized at their original return time. |
| `registration`, `Reenable` | The owner’s [catalog command](../../Sources/MrReviewServiceCore/PullCatalog.swift#L528) has finished verification and commits a fresh registration for a denied source. A failed verification leaves the denial in place. |
| `stopped`, `Shutdown`, `Quiescent` | [Library.shutdown](../../Sources/MrReviewServiceCore/Library.swift#L115) closes admission and clears observations. Pending callbacks may still finish. Quiescent runs can idle after shutdown, exhaustion of the call budget or denial of both sources. |

`TypeOK` covers every variable. `ExactDenialScope` compares the service’s effective denials with the evidence after every turn while running. `NoUnauthorizedReply` forbids even an empty workspace when the caller must be blocked. `AuthorizedRepliesPreserved` checks the converse, including a usable cached response during an outage and an empty journal after re-enrollment.

The model allows other actor turns during the remote read and between observing the result and returning. This conservatively permits either callback order despite the serial worker. Cancellation can leave a late success or failure. We assume unique registrations, one valid device, successful journal storage and correctly classified results. The model excludes detection delay before observation, GitHub parsing, actor scheduling guarantees, restarts after storage failure, writes, inbox publication, client caches and transport after encoding. It checks safety and deadlocks with no fairness or eventual progress claim. Recheck the mapping when these boundaries change.

## Inspected traces and results

At [the original read](https://github.com/kyleve/Stuff/blob/d4d4c6666f13c8b54f9b4527f380299d46267eef/MrReview/Tools/Sources/MrReviewServiceCore/CodeReviewService.swift#L151-L170), A took its inspection lane. [GitHubDiscussion.swift lines 261–268](https://github.com/kyleve/Stuff/blob/d4d4c6666f13c8b54f9b4527f380299d46267eef/MrReview/Tools/Sources/MrReviewServiceCore/GitHubDiscussion.swift#L261-L268) raised `AccountChanged`. [CodeReviewService.swift lines 52–58](https://github.com/kyleve/Stuff/blob/d4d4c6666f13c8b54f9b4527f380299d46267eef/MrReview/Tools/Sources/MrReviewServiceCore/CodeReviewService.swift#L52-L58) handled only `Access.denied`. Both sources stayed enabled. The catch saved a generic issue and the workspace guard at lines 117–125 and 289 still allowed A’s private data.

The first two cases use `Fixed = FALSE`. `Broken.cfg` omits the earlier scope assertion so TLC reaches the returned data. All other cases use `Fixed = TRUE`. The five witness configurations deliberately assert that the named state cannot occur. Each expected failure stops at its first trace.

| Config | Call limit | Generated / distinct | Depth | Observed result |
| --- | ---: | ---: | ---: | --- |
| Broken.cfg | 2 | 107 / 88 | 4 | `NoUnauthorizedReply` failed when A returned its saved workspace |
| BrokenScope.cfg | 2 | 15 / 15 | 3 | `ExactDenialScope` failed on the viewer change |
| Fallback.cfg | 2 | 794 / 390 | 5 | A returned saved content during an outage while B’s denial existed only in memory |
| Reenabled.cfg | 2 | 3,114 / 1,281 | 6 | A was denied and re-enabled. The old viewer mismatch arrived late and neither active registration was lost |
| Peer.cfg | 2 | 1,647 / 754 | 6 | B observed a viewer change and blocked A’s pending success even when neither denial persisted |
| Stopped.cfg | 2 | 774 / 377 | 5 | Shutdown blocked an already successful fetch before return |
| NewJournal.cfg | 2 | 821 / 401 | 5 | A second caller saw an empty journal after re-enrollment while the original lane was busy |
| Current.cfg | 2 | 61,702 / 16,748 | 14 | Exhausted with no violation or deadlock |
| Repeated.cfg | 3 | 262,974 / 61,166 | 17 | Exhausted with no violation or deadlock |

[DiscussionAccessTests.swift](../../Tests/MrReviewServiceCoreTests/DiscussionAccessTests.swift) holds a private draft through a simulated outage, then supplies a repository denial or changed viewer during the lease. It also checks incomplete GitHub replies. [PullCatalogTests.swift](../../Tests/MrReviewServiceCoreTests/PullCatalogTests.swift) exercises the catalog path.

## Reproduce

Use the [service specification instructions](../README.md) with [this manifest](manifest.json) from the repository root. The run used Temurin 21.0.8+9, TLA+ Tools 1.7.4 with PlusCal 1.11 and TLC 2.19, and one worker. The jar SHA-256 was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`. With the verified jar and cached JDK in place, run

```sh
export TLA_JAVA="$PWD/.build/tla/mise/data/installs/java/temurin-21.0.8+9.0.LTS/bin/java"
spec="$PWD/Apple/Apps/MrReview/Tools/Specifications/DiscussionAccess"
run="$(mktemp -d "$PWD/.build/tla/runs/DiscussionAccess.XXXXXX")"
echo "$run"
python3 Tools/TLA/tla_check.py "$spec/manifest.json" "$spec" "$run" "$PWD/.build/tla/v1.7.4/tla2tools.jar" 1.7.4 1.11 temurin-21.0.8+9.0.LTS 936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
```

Translation succeeded on a disposable copy. The generated module is under `$run/generated/DiscussionAccess.tla`, with `logs/` and `summary.json` alongside the generated directory.
