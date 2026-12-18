# Open Where offline and protect newer records

On the subway, a returning user opened Where to look at their history. They saw “Unable to Verify Your Data” and could only retry. Losing signal can also stop automatic recording. The screenshot establishes the symptom. It cannot tell us which check failed or whether any observations were missed.

For a compatible installation with permission to use its local history, the trip should be unremarkable. Start Where from a cold launch underground, check a total, correct a day and close it. The correction should survive a restart. An authorized recording device should keep collecting observations, including when iOS wakes it without a visible scene. There is no expiry timer and no read-only mode.

## Review focus

- [Which launches can proceed?](03-offline-launch.md#which-launches-can-proceed) Can we demonstrate an offline edit and recording while keeping all transfers and real history out of these tests?
- [Which edits can overwrite each other?](#which-edits-can-overwrite-each-other) Which risks already exist on `main`, and which might increase with offline access? That distinction determines what should block release.
- [What must be known locally](#what-must-be-known-locally) Can the phone keep offline edits out of the wrong account if it missed a switch while closed? This affects whose history it shows and where edits can go.
- [Who raised the requirement](#who-raised-the-requirement) Can a new installation learn the right minimum after the publishing device is gone? A fresh installation still needs trustworthy evidence after the hard cutover.
- [A save can delete an unseen row](01-record-access.md#a-save-can-delete-an-unseen-row) Does an older app preserve another device's edit when someone only changes a color?

## Planning checkpoint

- December 18, 2026 · initial proposal against [d74ee65e4](https://github.com/kyleve/Stuff/tree/d74ee65e4f401c895c6b675833c8292546738ef1) · [STU-379](https://linear.app/kve/issue/STU-379).
- The owner requested a plan in chat after the December 17–18 discussion. They asked us to explore replacing the control zone and naming the device responsible for an upgrade. The initial request covered planning only.
- December 18 · after the [Q-07](#q-07) revision, the owner approved execution of 01 and 02 in chat. [PR #738](https://github.com/kyleve/Stuff/pull/738) at `aff98d4b1` had no feedback at 20:49 UTC. No deployment or changes to launch policy.
- December 18 · [01 implemented](01-record-access.md#progress-and-resume-point) and [02 stage 1 checked](02-protocol-evidence.md#automated-findings) on `codex/where-offline-compatibility-plan`. The primary agent integrated the publication, handoff and Swift experiment agents' evidence. Independent review covered the store, probes and all 122 compatibility model results. A competing deletion erased an incompatible edit during save. That failure still blocks rollout under R-03.
- [02 stage 2 paused by the owner](02-protocol-evidence.md#simulator-preparation) pending a dedicated iCloud test account. Two unused Simulators have the signed Development validation build installed and shut down. On a new request rebuild at the delivery revision before sign-in and first recorder enrollment. No live CloudKit or phone evidence yet. Leave the separate zone and startup protection in place. No authorization for later implementation, deployment or merging.
- December 18 · The owner asked to record [the conflict discussion](#which-edits-can-overwrite-each-other) and return to it later. [Q-08](#q-08) records the deferred decision. This update changes no launch or sync behavior.
- December 18 · After [build planning and review](#plan-review), the owner requested execution of [03](03-offline-launch.md#progress-and-resume-point) in chat. Starting at `3c1f36e55` on the existing `codex/where-offline-compatibility-plan` worktree, the primary agent integrated Core with the test, launch and protocol agents’ changes. Independent review covered persistence and session lifetimes. The primary agent verified the combined changes and published the results on [PR #738](https://github.com/kyleve/Stuff/pull/738). [02 stage 2](02-protocol-evidence.md#simulator-preparation) remains paused. No live account, release or [production handoff](03a-production-handoff.md) work was requested.

## Which edits can overwrite each other?

**An edit can already be overwritten on `main` while both devices are online.** Suppose a phone and an iPad have synced the same manual day for New York. The phone changes it to California. Before that edit reaches the iPad, the iPad changes it to France. Both can save successfully. One correction can disappear when the copies converge. This example is illustrative.

On [`main` at ed870e06b](https://github.com/kyleve/Stuff/blob/ed870e06bc5077e0dc301b52918dc8d4c05f8bf2/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1858-L1899), Where updates an existing manual day in place. [SwiftData uses Core Data for CloudKit sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices). [Saves are local and transfers happen later](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer). Apple describes [last writer wins for competing values](https://developer.apple.com/videos/play/wwdc2019/202/?time=912). We haven't verified which edit wins in Where, how separate fields merge, or what happens when an edit races a deletion. Reconnection order alone cannot tell us.

**What offline launch changes.** Checking the account's required version at startup cannot certify that every edit has arrived. In the same example, suppose the iPad still has the New York copy when the user tries to change it to France.

| Illustrative timing | Today on `main` | Proposed offline launch |
| --- | --- | --- |
| Both apps are open and the phone's correction is still in transit | The iPad can save France | The same conflict is possible |
| The previously verified iPad cold starts with no account ID available and no sign of a switch | The [identity check](02-protocol-evidence.md#automated-findings) blocks the edit | The iPad can save France locally. Sync waits for a matching ID. |

The second case can extend the time someone works from an older copy. The size of that increase is unknown. If the account ID matches and only the version fetch fails temporarily, [today's coordinator already allows access with a matching verified receipt and version floor](https://github.com/kyleve/Stuff/blob/ed870e06bc5077e0dc301b52918dc8d4c05f8bf2/Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L286-L301).

A **data version** answers “Can this build understand this record?” A **revision** answers “Is this still the copy I edited?” Two different revisions can both require v6.

| Situation | Decision for this plan |
| --- | --- |
| Both devices understand both edits | Keep today's conflict behavior. Preserving both ordinary edits is outside this launch change. |
| The stored row already requires a newer reader | Reject the whole operation. For example, [saving a stale region list](01-record-access.md#a-save-can-delete-an-unseen-row) could delete a newer France entry just because it was missing from the list. |
| Another writer saved a newer format the phone has yet to see | Protect the incompatible edit under [R-03](#requirements). [How to do that and how much risk offline use adds](#q-08) remain open. |

**What we reproduced.** In [the on-disk test](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L163), a second container saved a simulated v7 New York row after the v6 writer's final history check. The v6 delete then erased that row. This local race involved two writers on one Simulator. The separate [two-device experiments](02-protocol-evidence.md#automated-findings) simulated delivery orders. Whether live CloudKit sync loses a newer-format edit remains unverified.

## What must be known locally

Where needs three independent answers. Can this build understand the rows on disk? Does any **account-wide requirement** make even apparently ordinary data unsafe, for example because reset rules changed? Which installation may use the history, and which account may receive edits? A saved version can answer part of the first two questions. It cannot answer the third.

The proposed unit of compatibility is a **minimum data version**. Reuse [DataModelVersion](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift), currently 6. An ordinary edit by a newer build need not raise it. A change that would lose meaning when read or overwritten by an older build must raise it. Check the requirement before conversion and again in the write transaction. Initially any confirmed incompatibility affecting active history still leads to the existing update screen. Never silently drop rows from totals.

For an established installation, sync requires a matching CloudKit account, successful local checks and a [handoff that keeps each transfer bound to the right account through commit](03a-production-handoff.md#what-the-first-experiments-rule-out). If iCloud cannot return an ID and there is no evidence of a switch, the owner permits full offline use of previously verified data, with all transfers suspended. This accepts that the prior account’s history could remain visible locally after an unseen switch. A known switch or restriction invalidates that trust. The phone must never share the old account's data with the new one.

**Illustrative cold launches of the same v6 phone** after the same successful verification, with no signal. Assume the installation has permission to use local data.

| Change since verification | What the phone can establish | Proposed result |
| --- | --- | --- |
| Only a GPS save and a share-sheet attachment | Both are understood | Open fully with no network prerequisite |
| An imported v6 day committed just before termination | The row and account rules are supported | Same result, even if its notification was lost |
| That day instead requires v7 and its publisher has not synced yet | The row itself requires an update | Hide history immediately, explain the update, omit the name |
| The history token expired | Incremental evidence is missing | Rebuild from local requirements. Reverify if still uncertain |

A notification wakes the checker. It cannot certify what a reader will see. A history bookmark can make a rescan cheaper, but correctness must survive losing it. When the account lookup itself fails, use the [local access rule](#q-01).

## Would our own account identifier disappear?

A marker in [account A's private database](https://developer.apple.com/documentation/cloudkit/ckcontainer/privateclouddatabase) stays with A. Account B has a separate private database. After a switch to B the phone might still hold A's local copy, or have already cleared it and be waiting for B's data. [Apple engineering describes purging mirrored data on sign-out, including unexported changes](https://developer.apple.com/forums/thread/811294). The timing of cleanup relative to our first read remains unproven.

A matching marker tells us which data we found. Only a current account match authorizes synchronization. Compare a dedicated, account-scoped marker with a field on a device publication and with simply binding the existing local receipt to the physical store. [02](02-protocol-evidence.md#does-a-marker-prove-the-current-account) tests what the extra copy buys us. A missing or mismatched marker must never silently initialize an account over existing history.

## Who raised the requirement

A device's installed version is a capability. An eligible recorder **publishing** a new requirement is a decision that affects other devices. Installing a newer viewer must never lock out a phone. A person who edited a day is also not necessarily the device that published a new minimum.

Consider the same illustrative sequence in each design. Phone A publishes 7, a reset removes its check-in, then a fresh tablet receives data. Can the tablet still discover 7 and, when possible, identify A?

| Source | What survives | Cost or failure |
| --- | --- | --- |
| Latest device check-in | Current activity only | Reset deletes the row. A heartbeat can lag publication. |
| Maximum stored on each device profile | Profiles survive reset | Other devices can rename them and backups can restore them. A stale rewrite, missing profile or partial sync needs a separate guarantee. |
| Immutable publication per installation and version | Can retain 7 independently of liveness or renames | Requires a durable, account-scoped record, trusted publication and a way to establish completeness on first sync. |
| Existing control record with optional publisher | Conditional server write and old readers' protection | A fresh fetch needs connectivity. The current record lacks publisher identity. |

Test **per-device publications** against the existing control record. Keep the highest valid requirement across duplicate deliveries, removal and reset. A device that has already seen 7 must remember it even without A's name. A new device that has seen only 6 cannot infer completeness from silence.

The owner chose a **hard cutover**. Upgrade every installation and extension together. Stop consulting the separate zone once the successor is proven and initialized. If completeness cannot be established, stop the cutover and return with the counterexample. Do not silently weaken the rule or ship two ongoing authorities. No physical zone deletion is authorized.

When a unique publisher can be established safely, the update screen could say “Your iPad upgraded your Where data. Update Where on this iPhone to continue.” This is illustrative. If two devices independently reported 7, there may be no evidence of who went first. Show a generic explanation in that case. A name is never a reason to reopen blocked history.

## Execution order

| Order | Plan | Result |
| --- | --- | --- |
| 01 | [Protect reads and writes](01-record-access.md) | Shared record checks with the current startup protection intact |
| 02 | [Test launch and publication order](02-protocol-evidence.md) | Automated checks, then CloudKit in Simulator, then targeted physical checks for the remaining risks |
| 03 | [Check local history and exercise offline launch](03-offline-launch.md) | Exercise foreground and recording launches in memory. Verify the edit survives reopening the file in Core. |
| 03a | [Enable offline launch and resume sync](03a-production-handoff.md) | Apply those checks to real installations and protect pending work across accounts, restarts and reconnects |
| 04 | [Attribute upgrades and cut over](04-device-publication.md) | One coordinated switch to device publications if 02 establishes safety, with trustworthy attribution |

## Planning horizon

**[03 is complete for isolated stores](03-offline-launch.md#progress-and-resume-point).** In memory, Where opened history, saved a correction and handled an authorized location wake while the test held the identity request. Core separately reopened a temporary file and read the correction. The tests supplied ownership evidence and controlled the writer. Production launch still checks iCloud.

This replaces the earlier order that waited for all of 02 before starting any of 03. The original production outcome moves to **03a**. Resume 02 on request with a dedicated test account, then review remaining gaps before physical testing. [03a](03a-production-handoff.md#refinement-trigger-and-acceptance-evidence) requires both 02 and 03 and a supported way to protect real accounts and incompatible edits. Refine [04](04-device-publication.md) with the publication traces and rollout inventory. Ship 03a and 04 together only after the cutover checks pass.

## User stories

| ID | Need |
| --- | --- |
| US-01 | A traveler can view and change known history underground and trust an enabled phone to keep recording. |
| US-02 | Someone using an older build can trust it to stop an edit, backup or report that would discard or misrepresent a visit saved in a newer format. |
| US-03 | Someone asked to update understands why and, where known, which device published the change. |
| US-04 | A maintainer can introduce a future data format without depending on every feature author to remember compatibility checks. |

## Requirements

| ID | Behavior | Stories | Plans |
| --- | --- | --- | --- |
| R-01 | On an established, authorized, compatible installation, cold start, foreground return and headless recording require no successful network request or time-based renewal. Preserve offline edits and consent. | US-01 | 02, 03, 03a |
| R-02 | Every persisted history type declares a minimum data version. Enforce it on every read and write, including indirect changes, without silently discarding unknown information. | US-02, US-04 | 01, 03, 03a |
| R-03 | Recheck locally after imports and across restarts. No stale scan, missed callback or partial delivery may grant access to unsupported data. Offline edits or deletes must not destroy unseen higher-version data on reconnect. | US-02 | 01, 02, 03, 03a |
| R-04 | Preserve account isolation, installation consent, device removal, reset and generation boundaries. Revalidate before sync. Keep widget, intent and share access consistent with the app. | US-01, US-02 | 01, 02, 03, 03a |
| R-05 | Reject incomplete reports and destructive saves. On confirmed incompatibility mask history, stop recording, retire the scope and recover only through a new valid decision. | US-02 | 01, 03, 03a |
| R-06 | Preserve the highest known global requirement and recorder-only publication. Test a device-based replacement against fresh installs, old clients and partial sync before switching authority. | US-02, US-04 | 02, 04 |
| R-07 | Explain confirmed upgrades offline using the reason for that version. Identify a publisher only with reliable, permitted evidence for that account and version. | US-03 | 04 |
| R-08 | Upgrade all clients in one coordinated cutover. Preserve portable backups and the known minimum. Prevent old writers from returning. | US-02, US-04 | 01, 03a, 04 |

## Not required and explicitly avoided

- **X-01** No read-only product mode, expiry-based lockout, arbitrary timeout bypass or “continue anyway” for confirmed incompatibility.
- **X-02** No hidden rows, invented zero totals or automatic destructive repair. Partial availability by feature and generalized migration remain separate [STU-210](https://linear.app/kve/issue/STU-210) and [STU-206](https://linear.app/kve/issue/STU-206) discussions.
- **X-03** No direct history access from views or widgets. Never treat a failed account lookup as sign-out, reuse a cloud grant across accounts or grant publication to a viewer, demo or removed device.
- **X-04** No destructive zone cleanup, production schema deployment, backup rewrite or customer-data experiment in this proposal. No assumption that existing binaries observe new fields.

## Discovery and evidence

Source inspected December 18 at the revision above. The repository uses [Xcode 27.2](../../.xcode-version), an [iOS 27.1 deployment minimum](../../Tuist/ProjectDescriptionHelpers/ProjectSettings.swift) and [iOS 27.2 by default in Simulator](../../simulator). These findings come from source inspection and documentation. Device experiments are pending.

- The [coordinator](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L255-L344) resolves the account first. Only specific transient failures after identity matches a verified receipt allow offline use. Failure earlier can mark the receipt blocked. [The transport](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift) subscribes to and fetches a separate private record. [Apple's remote records guide](https://developer.apple.com/documentation/cloudkit/remote-records) describes app-managed caching for offline use.
- [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift#L473-L495) requires admission before opening. An import can finish during opening. [History observation](../../Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift#L128-L159) starts from a fresh baseline and includes sibling processes. [Apple's history guide](https://developer.apple.com/documentation/swiftdata/fetching-and-filtering-time-based-model-changes) supports persisted tokens and documents expiry. [SwiftData sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) is automatic for a mirrored container. Opening it and hiding the UI does not isolate sync.
- [Profiles](../../Where/WhereCore/Sources/Devices/RecordingDeviceProfile.swift), [check-ins](../../Where/WhereCore/Sources/Devices/RecordingDeviceCheckIn.swift) and [reset](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1145-L1186) have different lifetimes. [Publication today](../../Where/WhereUI/Sources/Model/WhereModel.swift#L96-L104) knows the recording installation before opening history. The [receipt](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) remembers a version and lacks publisher identity.
- This follows the [access review](../2026-11-17-compatibility-access/README.md) and [two-phone rollout](../2026-11-29-where-sync-rollout/README.md). It adopts the minimum-version idea from [STU-208](https://linear.app/kve/issue/STU-208), without its proposed filtering behavior. Preserving future catalog IDs in [STU-349](https://linear.app/kve/issue/STU-349) is distinct from understanding a new data format.

## Questions and resolutions

### Q-01

**Closed · R-01, R-04 · local access in 02, 03 and 03a.** December 18, the owner asked whether we can verify the same account offline. When [CloudKit returns the user ID](https://developer.apple.com/documentation/cloudkit/ckcontainer/fetchuserrecordid%28completionhandler%3A%29), compare it with the saved container and account. Neither Apple's documentation nor the iOS 27.2 CKContainer header guarantees offline success. [Status](https://developer.apple.com/documentation/cloudkit/ckcontainer/accountstatus%28completionhandler%3A%29) alone cannot identify a user. Apple advises against using the [iCloud Drive token](https://developer.apple.com/documentation/foundation/filemanager/ubiquityidentitytoken) for CloudKit.

The owner chose full local use on a previously verified installation when the ID is unavailable and there is no evidence of a switch. This accepts the possibility of exposing local history on that installation after an unseen switch. Keep all sync isolated until the account matches. A known switch or restriction still revokes access. Compare [safe handoff designs](02-protocol-evidence.md) before [enabling this policy](03a-production-handoff.md). [Reviewed for consistency on December 18](#plan-review).

### Q-02

**Closed · R-06, R-07 · rollout choice for 02 and 04.** On December 18 the owner chose to require every device to upgrade and design for a hard cutover. This replaces the tentative coexistence strategy. Compare [device publications](#who-raised-the-requirement) in [02](02-protocol-evidence.md), then retire the old authority in [04](04-device-publication.md#hard-cutover) subject to Q-03 and Q-04. [Reviewed on December 18](#plan-review).

### Q-03

**Open · R-08 · release blocker in 04.** December 18, the owner allows mandatory upgrades. Before deployment the release owner must inventory each environment, including offline writers, pending exports and extensions, and demonstrate how to stop obsolete binaries returning. An assumption for design is not evidence of a completed upgrade.

### Q-04

**Open · R-03, R-04, R-06 · blocks production protocols in 03a and 04.** December 18, [02's automated checks](02-protocol-evidence.md#automated-findings) reproduced stale grants after a failed receipt write, a lost v7 edit after the last history check, and unsafe admission from partial publications. Reject a live mirror based on cached identity and mutable check-ins as an authority. Before choosing a successor, demonstrate atomic account binding, durable withdrawal, protection for incompatible concurrent writes under [Q-08](#q-08) and a complete first read. Keep production launch and the separate zone unchanged. [03](03-offline-launch.md) tests the local checks with explicit fixture inputs. It cannot settle these questions.

### Q-05

**Closed · R-01–05 · implementation direction.** December 17–18, the owner selected indefinite local trust until invalidated, a requirement carried by each record, central checks and the existing whole-app update experience for genuine incompatibility. This supersedes the suggested read-only fallback. Integrated into the [local decision](#what-must-be-known-locally), [01](01-record-access.md), [03](03-offline-launch.md) and [03a](03a-production-handoff.md). [Reviewed for consistency on December 18](#plan-review).

### Q-06

**Open · R-03, R-04 · blocks choosing a synced marker in 03a.** December 18, the owner suggested an app-defined identifier on a synced device or a dedicated record. [The local copy can be stale](#would-our-own-account-identifier-disappear). [The automated comparison](02-protocol-evidence.md#automated-findings) found a matching marker added no evidence of current identity. Prefer a receipt bound to the store unless real sync exposes a discrepancy the extra marker detects. No marker can substitute for the current ID before sync.

### Q-07

**Closed · R-01, R-03, R-04, R-06 · experiment order in 02.** On December 18 the owner agreed in chat to [run automation and then Simulator before physical testing](02-protocol-evidence.md#experiment-design). This replaces the combined device pass. No account is needed to start. [Apple supports iCloud sign-in in Simulator](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app). Where's [standard test host and local builds](../../Where/Where/Sources/WhereBuildEnvironment.swift#L22-L41) do not exercise CloudKit. Establish a working Development sync path before counting Simulator evidence. Keep [Q-04](#q-04) and [Q-06](#q-06) open where physical behavior remains unverified. [Reviewed on December 18](#plan-review).

### Q-08

**Deferred · R-02, R-03, R-05 · blocks rollout, can be investigated in 02.** How should we protect an incompatible edit that was invisible when the older client wrote? On December 18 the owner agreed to keep existing behavior for ordinary compatible conflicts and revisit the additional exposure later. This clarifies [US-02](#user-stories). The existing protections for newer-format data and account isolation remain requirements.

When [02's live sync checks](02-protocol-evidence.md#stage-2--verify-real-sync-in-simulator) resume, ask which stale edits today's launch check would actually prevent. Compare [the same day in an open session and a cold launch](#which-edits-can-overwrite-each-other). Separately, test two compatible edits, then a v7-only edit against a v6 edit or delete. Both prepared Simulator builds support only up to v6, so the latter case needs a synthetic v7 writer. Try both reconnection orders and record actual delivery order. Inspect the payload and minimum together on both peers and a fresh reader.

Before refining [production handoff in 03a](03a-production-handoff.md#refinement-trigger-and-acceptance-evidence) or [04](04-device-publication.md), revisit the risk with the owner. The December 18 split leaves this decision out of the isolated work in 03. Compare rejecting stale writes at commit with keeping immutable revisions and recording a deletion as its own revision. No replacement protocol has been selected.

## Plan review

December 18, 2026 · source [d74ee65e4](https://github.com/kyleve/Stuff/commit/d74ee65e4f401c895c6b675833c8292546738ef1). Reviewed all five pages for scope and dependencies, with executable detail in 01 and 02.

- An independent reader flagged the timing of the France edit and ambiguity about local access, extension rights and rollout. Clarified those choices and compared the same partial tablet data under two global requirements. The reader rechecked the series after revisions and found no remaining material ambiguity.
- A separate technical reviewer identified disconnected deletes, first-recorder enrollment, viewer upgrades, interrupted revocation and queued GPS and import work as missing cases. Added these to 02 and its dependent outlines. Added a real v6 migration fixture requirement and distribution precautions to 01. The reviewer rechecked the corrections against source and found no remaining readiness blocker.
- Cross-checked the owner's choices in Q-01, Q-02 and Q-05 against requirements, exclusions and acceptance. Verified local references, dependencies and suite names. That review marked 01 and 02 ready and left 03 and 04 as outlines. No app tests, model checks or device experiments ran during planning.

**December 18 revision** · [267e3dcc9](https://github.com/kyleve/Stuff/commit/267e3dcc9584f2603847077a8ebdc0abda2b7578) · overview and 02, with the rest of the series checked for consistency. An independent reader flagged ambiguity between the two experiments, two accounts and three stages. Separated the setup sequence from the scenarios and clarified the two ways to protect an offline edit. An independent technical reviewer identified the fresh account's enrollment prerequisite. Added it before the two-way sync check and distinguished a fresh installation from an empty account. Both reviewers rechecked the changes. 02 returns to ready. Simulator setup and actual transfers remain untested.

**December 18 conflict recap** · [29ceb33c1](https://github.com/kyleve/Stuff/commit/29ceb33c1e113eda10d8732b678a70d886de2b29) and [main at ed870e06b](https://github.com/kyleve/Stuff/commit/ed870e06bc5077e0dc301b52918dc8d4c05f8bf2). An independent reader flagged unclear deletion behavior. The recap now gives a stale region list example. Independent technical review separated the exposure added by a cold launch from the effect of a conflict. Rechecked the comparison against the existing receipt fallback and the 02 evidence. No new experiment or release decision.

**December 18 · Phase 03 build planning** · [5012778cb](https://github.com/kyleve/Stuff/commit/5012778cb701c1805ee2459407191fb89c358a3a). Reviewed all six pages and the owner's choices in Q-01, Q-02, Q-05, Q-07 and Q-08.

- An independent reader flagged ambiguous restart claims and whether a day before reset should block access. Separated in-memory launch from reopening a file in Core. Compared the same day in two generations and clarified how a queued edit can cross accounts. The reader rechecked the examples, scope and recovery paths.
- Independent technical review found that a second identity lookup could succeed, a cloud-bound test session could still allow publication and a rescan could lose track of the session it must retire. Added lookup counts, explicit permission checks, a buffered location wake and tests through retained services during the scan. Rechecked those changes against the store, launch and recording code, including the failing model variant planned for stale results.
- Checked links, suite references, status, requirements and dependencies. No remaining question blocks the isolated work in 03. The review covers the plan only. No new app tests, model checks or live experiments. Production questions stay with 03a and 04.

## Review and delivery

[STU-379](https://linear.app/kve/issue/STU-379) tracks this series. [PR #738](https://github.com/kyleve/Stuff/pull/738) contains the proposals and the delivery of [01](01-record-access.md#progress-and-resume-point), [02's local evidence](02-protocol-evidence.md#automated-findings) and [03](03-offline-launch.md#progress-and-resume-point). Keep this branch out of distribution. No change to launch policy, no production deployment and no zone deletion.

- **Offline history and device publications** · [original proposal](https://github.com/kyleve/Stuff/blob/267e3dcc9584f2603847077a8ebdc0abda2b7578/Plans/2026-12-18-where-offline-compatibility/README.md) · `1de03c82-1d6f-4f5a-a3e3-df1e45aed5be`.
- **Run automated checks and Simulator before device testing** · [approved proposal](https://github.com/kyleve/Stuff/blob/aff98d4b1fe823ac375ac4be0dd84813a98813bb/Plans/2026-12-18-where-offline-compatibility/README.md) · delivery of 01 and 02 stage 1 under `24250e0e-16fe-4a79-a189-a61848be3877` · [Q-07](#q-07).
- **Prepare local launch checks while live sync is paused** · current revision `7b914bef-66f8-4128-b9bf-7e68d5a2baeb` · [approved scope](https://github.com/kyleve/Stuff/blob/3c1f36e55af4a1e4e488e918e694c5e83427ac46/Plans/2026-12-18-where-offline-compatibility/03-offline-launch.md) · [03 implementation](https://github.com/kyleve/Stuff/compare/3c1f36e55af4a1e4e488e918e694c5e83427ac46...54b4ed672c6f3934a02c7963b17789f7b6e0c4b4) · [03a](03a-production-handoff.md) remains an outline.
