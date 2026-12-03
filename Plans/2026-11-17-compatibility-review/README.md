# Compatibility lockout review

Imagine installing a newer Where on the phone you want to use for recording. The account still reports data version 1. The phone uses version 2, but only a recording device can advance the shared version. If Where waits until history opens to ask for location permission, the phone can never qualify. It needs permission to get past the very screen that keeps it from asking.

The first review of [PR #495](https://github.com/kyleve/Stuff/pull/495) settled what must stay available while history is closed. A new installation can choose Automatic Recording and request Always permission. Where can then verify eligibility, publish the version if needed and open history. An established viewer waits for its recorder. A build that sees a newer version than it understands must keep history hidden.

## Planning checkpoint

The user approved the ownership and layout changes on November 17, 2026. The review started at [`fd31d5a02`](https://github.com/kyleve/Stuff/commit/fd31d5a022d0171fe6f2d9c5971b9ebc3e5b4231). The [single implementation plan](01-ownership.md) is **complete**. It records what changed, how reviewers tested shutdown and which results belong to this first round.

The team answered all 11 human threads in this round. At handoff, CI was running, the PR was open and [STU-333](https://linear.app/kve/issue/STU-333) was in review. The assignment ended with publication and replies. The team left the threads unresolved and the merge for later.

A [second review](../2026-11-17-compatibility-access/README.md) changed the same branch before GitHub merged it on November 18 as [`1678df612`](https://github.com/kyleve/Stuff/commit/1678df6123dc49946284ae1de99b8c2c74050a06). The December 2 documentation review compared both stages with source and tests through `e7f6b738b`. No implementation remains here. [Device validation and Production rollout](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) require separate evidence.

## Evidence and decisions

By the first review, Where already checked a small CloudKit record before opening SwiftData. The coordinator rejected stale decisions and kept a local receipt tied to the account. It could check compatibility without reading the history it was protecting.

A **scope** holds an open store and the services using it. Where may discard the entire scope on lockout, then create another when access returns. Two things must survive that gap. The installation still owns recording consent and can check permission. The app still needs one monitor that can learn when access returns. That is why the runtime supplies both to launch and keeps them outside the scope.

Demo complicated this split. Its simulated location source can report Always permission. Letting that count could advance the real account’s version and lock out another device on the strength of a demo. The user accepted that demo itself could be unavailable during lockout. This replaced the earlier guidance allowing a bypass.

## Outcome, stories, and requirements

- **US-01** When Where detects incompatible history, the person using it should lose access immediately. Recording must stop and recovery must preserve their history and choices.
- **US-02** A maintainer should be able to tell who owns each task during launch and shutdown, and trace each review concern to a change and a reply.

All six requirements belonged to [step 01](01-ownership.md).

| ID | Story | Agreed result |
| --- | --- | --- |
| R-01 | US-01 | Check access before opening. On withdrawal, hide history, stop GPS and wait for the old scope to finish before replacing it. |
| R-02 | US-01 | Only an eligible real recorder may publish. Demo follows the lockout and cannot supply eligibility. |
| R-03 | US-01 | Let a new installation obtain permission while history is still closed. |
| R-04 | US-02 | Supply one coordinator. Let each startup state own its resources. Keep the saved onboarding choice separate. |
| R-05 | US-02 | Give background work a common shutdown contract and identify who owns live region observation. |
| R-06 | US-02 | Use the shared screen layout, explain container selection and silent pushes, and reply on every addressed thread. |

## Exclusions

- **X-01** Keep the existing publication rules and retire the whole scope. This review added no checks to individual history APIs, migrations or per-entity versions. [STU-206](https://linear.app/kve/issue/STU-206) and [STU-208](https://linear.app/kve/issue/STU-208) describe a separate migration design.
- **X-02** Keep LifecycleKit, the existing notification permission flow and repository formatting policy.
- **X-03** There is no guarantee of demo access during lockout. Demo permission can never authorize real publication.

## Questions and resolutions

The user settled both questions on November 17. The team incorporated the answers into the first review and its tests. Neither remains open.

| ID | Status | Decision |
| --- | --- | --- |
| Q-01 | closed | Drop the demo exception. Simulated recording cannot change the real version (R-02, X-03). |
| Q-02 | closed | Keep permission available before opening so the first eligible recorder can advance the account (R-03). |

## Execution order and horizon

The team first defined how services finish work, then gave startup one owner for those services and their tasks. With that order settled, it simplified the lockout layout and published the reviewed images. [Step 01](01-ownership.md) covers all three commits.

## Plan review

The November 17 review checked the 11 threads against the [launch contract](../../Where/Guidance/launch.md) and recording behavior. It retained a regression that is easy to miss. A first shutdown can release its store and still be waiting for recovery. A second lockout must be able to retire the replacement, even while the first task still exists.

The team kept LifecycleKit’s existing runner to serialize shutdown and recovery. It also kept the distinction between having completed onboarding in the past and being allowed to open history now.

## Delivery

The [first-round evidence](01-ownership.md#execution-record--resume-point) covers ownership, shutdown and layout. The [second review and integration results](../2026-11-17-compatibility-access/README.md#plan-review-and-delivery) cover the broader version that merged, including signed-out access, extensions and recovery after access changes during an open.
