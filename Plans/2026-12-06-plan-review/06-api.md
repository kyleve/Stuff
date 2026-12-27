# 06 — Ship an update without pairing again

- **Status** executing · [Implementation and rehearsal](#implementation-and-rehearsal) are ready for review. The 0013 switch is complete. Installed recovery checks remain open.
- **Start from** the implemented [laptop service](05-tailscale.md) and [faster reader](04f-performance.md) in [#714](https://github.com/kyleve/Stuff/pull/714). Their installed checks can use this release.
- **Next** [Continue on iPhone](05a-phone.md)
- **Covers** [R-10, R-12, R-18, R-21 and R-26 through R-30](README.md#requirements)

## Summary

An older client could replay queued work against a Mac service that now interprets it differently.

1. **Match the API version across the service, command line and apps.** Compatible builds can update independently.
2. **Keep pairings across a review data reset.** Warn about lost drafts and require approval before resetting. Reject queued work from the previous store.

## Rehearsing a coordinated update

Imagine fixing the Mac toolbar. Run one release command for the Mac, take the Sparkle update and reopen the same review. The phone keeps working. The mini never restarts.

The switch from 0011 to 0013 required one last pairing because 0011 kept device access with disposable review data. The owner chose a fresh installation for those few devices. With 0013, even replacing the review database should leave a trusted laptop paired.

## Review focus

- [What survives a reset?](#reset-private-state) Suppose the phone went offline just after sending a reply. Can you recover the text without posting it twice?
- [What ships together?](#ship-a-selected-commit) When can we ship a Mac fix alone, and when do we need an iPhone download?
- [When is it safe to switch the mini?](#upgrade-guidance) Both downloads need to be available and private work accounted for.

## Match the API version

Three numbers answer different questions. The example values below are illustrative.

| Question | Example | Decision |
| --- | --- | --- |
| Is there a newer download? | Mac build 5 replaces 4. The phone is on build 2. | Each channel advances independently. |
| Can they talk? | All three use API 13. | Both apps work. A client on API 12 pauses until the versions agree. |
| Can this process open its data? | The phone needs store format 3. | Only the phone checks its local format and offers recovery. |

The [original rule](#require-the-same-build) applies to 0011 and 0012. The new handshake and write checks use **API 0013**. Both peers must report exactly that API. Advance it whenever either side would misread a request, result or operation. Test old and new artifacts together when keeping the version. Stamp versions in trusted builds. A checkout being reviewed cannot select them.

Check before pairing, REST payloads, socket upgrades, forwarded commands and replay, including reconnect. Authenticate independently. A stopped-service CLI also needs exclusive ownership, the correct registration, API and readable local format before opening private state. Checkout-only commands stay available. Avoid parallel protocol implementations and automatic downgrades.

On mismatch, pause sync and keep local work. Show both API versions when available. Offer **Check for Updates** through Sparkle or **Open InstallerKit** on iPhone if the app is behind. Use trusted app destinations. If the mini is behind, explain how to finish its update and offer retry. Handle an old peer that cannot explain the mismatch. A mismatch or unverified denial cannot erase data or redirect downloads. Confirmed revocation still removes access and clears protected content. Keep the update action reachable outside the reader, even with a compatible API, an unavailable mini or an unreadable store.

## Reset private state

Separate three lifetimes on the mini and in each app.

| What | When the format changes |
| --- | --- |
| Installation identity, registration, grants and revocations | Keep these separately on the mini, including loopback keys, certificate and authorized checkout bindings. Keep the app destination, trust and Keychain credential. Stop if trust is unavailable. |
| Drafts, pending submissions, private replies and delivery receipts | Preserve readable work when possible. Before loss, list affected work or explain what cannot be read. Offer private export or backup and require explicit confirmation. Cancellation leaves the originals usable. |
| Caches, review marks and presentation preferences | Rebuild or drop incompatible values. Show lost progress as unreviewed. Never infer sign-off from missing data. |

Leave checkout files, local edits, Git discussions and submitted GitHub feedback intact. Keep compatible private stores across upgrades. No general migration framework. Keep **Reset review data**, **Forget connection**, server revocation and identity replacement separate. A locked Keychain or failed connection is recoverable. Neither warrants a reset.

### A reply may already be on GitHub

You explicitly submit “Please keep this check” on the phone. The mini records the pending review and comment IDs, then GitHub publishes it. Before the phone gets a receipt, the mini's review store is replaced. The phone still has permission to connect. Automatically retrying would post a duplicate.

1. Keep a random identifier for each service store and each device store. An ordinary restart preserves it. Stamp queued actions and results with both identifiers. Preserve the mini's accepted device identifiers alongside the grants.
2. On reset, pause writes, stop workers and take exclusive ownership. Record the replacement before reopening. Resume an interrupted reset before serving. Retire old sessions, codes, cursors and receipts tied to the old store. Keep delivery holds and the evidence needed to check a send outside disposable storage. Block a reset or switch if it would lose that protection, even when the owner accepts losing drafts.
3. A phone resetting offline retires its local queue before accepting new work. On reconnect it authenticates and explicitly replaces its previous identifier on the mini. Compare the expected old value, persist the change and acknowledge retries of the same replacement. Reject stale or ambiguous replacements. Until the mini learns of the reset a send already in transit may still succeed.
4. Check both identifiers at admission, before effects and after suspension before applying results. Reject old work even if the API still matches. Reconnect from an authorized snapshot before enabling writes. Never relabel an old send. Preserve surviving text beside its destination.
5. With intact receipts use [ordinary recovery](SYNC.md#when-a-save-is-interrupted). Otherwise check the checkout or GitHub for the result. Show what arrived. Apply the [GitHub recovery rules](../../Apple/Apps/MrReview/Tools/CodeDelivery.md#recovery) across resets and registration changes. A reset cannot undo an accepted action or authorize publication, agent dispatch or sign-off.

For this reply, verify the account, repository, PR, review and exact comment IDs against the published state. Show the link and leave nothing queued. If the result is uncertain, offer **Check GitHub** and preserve the text and destination. An identical comment proves nothing. An unknown create without an ID stays on hold. Neither a fresh operation nor a new registration can bypass that hold. Only resume a verified partial review with explicit confirmation.

As the first implementation step, revisit the [inbox model](../../Apple/Apps/MrReview/Tools/Specifications/InboxPublication/README.md). Its pairing check alone cannot cover a reset that keeps the same grant. Exercise a suspended save across store replacement, a lost acknowledgement of device replacement and a second offline reset. Persist the expected predecessor and interrupted replacement until acknowledged. Extend the model and run the stale callback case with and without the new check. Carry those traces into restart tests.

## Ship a selected commit

Run the [release command](../../Apple/Apps/MrReview/Tools/MacUpdates/Release.md) on the trusted mini. Start with the preview for the selected commit and components. A Mac release also needs signing and feed settings. The command handles Sparkle and the mini. When a phone build is needed, it points to the existing InstallerKit workflow and waits for the matching download. An explicit publish option applies the reviewed selection. Report what will change, what is public, signing prerequisites and any required reset. A preview has no publication or installation effects.

| Selected change | What the command does |
| --- | --- |
| Mac app only, same API | Publish through Sparkle. Leave the mini running. Skip the phone step. |
| Phone app only, same API | Use the existing PR download described below. Leave the mini and Sparkle alone. |
| Service fix, same API | Replace the pinned service and CLI even though the API number stayed the same. Check a paired read. |
| New API | Require the service and both compatible downloads. Prepare and verify artifacts first. Schedule the switch with the owner. |

Build in this order. Each step can be tested without publishing.

1. **Compatibility and recovery.** Change the shared contract, service checks, client recovery and reset controls together. Cover the cases above using disposable homes. Update the shared build rule in the product instructions, the API guide and the installed recovery commands as the code changes. Keep the previous installation running.
2. **Mac updates.** Resolve one trusted commit and record its API, artifact versions, checksums and completed steps privately. Reuse the [Mac publisher](../../Apple/Apps/MrReview/Tools/MacUpdates/README.md), signing through Keychain. Stage the signed archive separately from feed activation and retain the verified files across interruption. Verify the signed archive and private feed over Tailscale. Keep archives immutable and publish the feed last.
3. **Phone download.** Reuse the [Mr Review page in InstallerKit](https://kyleve.github.io/Stuff/apps/mrreview/). For a new build, use the ordinary `installable` label on #714 when the owner requests publication. After the site deploys, check **Build information → Commit** on the PR listing against the selected source and its API version. A failed build can leave the previous download visible. If the listing does not match, leave the mini running and retry the existing workflow or select a new release.
4. **Coordinate and resume.** Follow the switch below for an API change. Verify each selected download at its actual destination. If interrupted, report exactly what shipped and resume the same commit after verifying each completed step. Never silently ship a moving branch, duplicate a release or replace an archive. Correct published mistakes with a newer release.
5. **Report devices.** Show the installed service, links to downloads and each active grant's last authenticated app build, API and observation time. Distinguish required updates from optional newer builds. Mark stale observations as last seen and missing ones as unknown. Do not promise an offline device updated.

**What the label does.** It publishes public PR downloads for every enabled app present on the branch, including Where here. Further pushes can publish again while the label stays on. Removing it or closing the PR retires the listings. Installed copies keep working with a compatible service. Leave #714 unlabeled during ordinary development. The release command never changes the label automatically. No InstallerKit changes or separate release PR are needed.

## Upgrade guidance

Rehearse with disposable data. Agree on a window for a real API change. Downloads and the service cannot switch atomically. Tell the owner when to install and report which step to retry.

| Step | Who can connect? | If interrupted |
| --- | --- | --- |
| Check the public PR download and stage the signed Mac archive privately. Verify both downloads. Leave the old Sparkle feed active. | Existing apps still work. An early phone update waits for the mini. | Leave the mini running. Resume artifact checks. |
| Switch the [login service](../../Apple/Apps/MrReview/Tools/Supervision.md). Install the selected phone build, check readiness and open a private review. | The new phone works. Old clients pause. | Hold the Mac feed. Diagnose the service or phone and retry the read. |
| Publish the verified Sparkle feed and check the update from the laptop. | Both updated apps work. Test relaunch on each. | Retry feed publication or installation against the same archive. |

**First switch from 0011 only.** Use the [step-by-step handoff](../../Apple/Apps/MrReview/Tools/Upgrade0013.md). Before updating either app, finish or reconcile pending submissions, including retired registrations. Stop the transition if any GitHub hold remains or its status cannot be verified. Copy unsynced text with destinations on every device, including private code work. Before replacing the service, stop writes, stop the old job and verify it stayed stopped. Use the matching tools to export plan drafts. Separately back up the full private home and checkout, including uncommitted files. Preserve the previously observed PRs and pending publication evidence for [clearance](../../Apple/Apps/MrReview/Tools/Clearance.md#reconcile-prs-found-while-browsing), including removed references. Reconcile them in the new home before allowing sign-off. Verify the copies and confirm any loss. If preservation fails, resume the old installation before switching.

At the service step, retire old access, start a fresh protected home and identity, register the same authorized sources and verify the private route. Pair the phone for the test read, then pair the laptop after updating it. Reopen links or issue replacements if the registration changed. Never import grants, rewrite a stamp or silently discard work.

**Later releases.** Reuse that installation. Update only selected components, check compatibility and verify the same paired read after relaunch. Test a deliberate store reset on disposable copies. Revoked devices stay revoked. A rollback must retain current trust and revocations. If that cannot be proven, keep access closed and establish fresh trust before reopening. Treat restoring older data as another replacement. Rotate store identifiers, keep current delivery holds and reconcile outstanding effects before admitting writes. Never restore an older grant list to recover a failed update.

## Evidence before moving on

Follow the [repository checks](README.md#how-to-build-and-check-each-pr-phase). Run `./test MrReviewHostTests MrReviewTests MrReviewCoreTests MrReviewUITests MrReviewUISnapshotTests`. Exercise the Mac publisher directly. Use a fixture for the phone listing during rehearsal. Check the [stack rules](../../Tools/README.md#stacked-pull-requests) before relying on an upper PR’s results for release evidence. Record the tested commits, release identifiers and observed recovery outcomes here.

- Exercise local and Tailscale access, both mismatch directions, missing versions, interrupted reset, locked Keychain, socket reconnect and a stopped-service CLI. Verify zero erasure on mismatch. Check independent app and service updates with the same API, including a manual phone update while disconnected from the mini. Verify that an unchanged registration still opens old links. Reject a different identity at the same address and a revoked credential after restart.
- Repeat the lost-reply example with each store reset separately, an offline phone, a delayed old registration, restart and a revoked sibling. Include another identical comment and a lost create with no ID. Verify one accepted reply, no stale mark, no duplicate submission and no widened access. Test inaccessible drafts and cancellation.
- Run a release rehearsal with a failed phone job, changed PR head, missing signature and interrupted service switch. Verify retry and reporting. A Mac-only release must work without a phone listing or any label change. Exercise rollback after revocation with a delayed write and a removed PR reference. Verify that the write is rejected and the earlier review obligation still blocks clearance.
- Record the owner's actual switch separately. Verify pairing after relaunch and a subsequent compatible update. Those installed upgrade checks supply the release needed to start [05a](05a-phone.md). That trial owns broader handoff and performance evidence. It can start while earlier acceptance remains open.

## Implementation and rehearsal

Review [pairing and recovery](https://github.com/kyleve/Stuff/commit/817a81a9abed87a0d37d5710693ab2b0882ab252) and [release coordination](https://github.com/kyleve/Stuff/commit/89bb491d063be5f98a13b96e72206ec1de56853a) in #714. Revision 17 remains the agreed design.

- **On the mini**, a [review reset](../../Apple/Apps/MrReview/Tools/README.md#reset-review-data-from-api-0013) replaces disposable review state. Pairing, revocations, drafts and uncertain GitHub deliveries survive. A separate identity check stops a missing registration from looking empty inside an existing home. Verify the home path too. An entirely new home still starts a new installation.
- **On either device**, an interrupted reset leaves readable text in Connection. Check its destination before sending again. The [app](../../Apple/Apps/MrReview/MrReviewCore/README.md) saves the pending replacement before dropping old work. Live updates resume even if the app returned to the foreground during recovery.
- **During release**, preview the selected commit first. The command records downloads privately, checks the actual phone archive and waits for confirmation of a paired read before advertising a coordinated Mac update. The owner still chooses when to publish and when to switch.

### What we checked

| Check | Result and limits |
| --- | --- |
| [Inbox publication](../../Apple/Apps/MrReview/Tools/Specifications/InboxPublication/README.md) and [store replacement](../../Apple/Apps/MrReview/Tools/Specifications/StoreReplacement/README.md) | TLC exhausted five bounded cases. Seven deliberately weakened checks or requested example traces reached the expected failures. These cover event orderings within the stated bounds. They cannot establish disk durability or GitHub delivery. |
| [Client restart](../../Apple/Apps/MrReview/MrReviewCore/Tests/SessionRecoveryTests.swift) and [service checks](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/GenerationTests.swift) | Covered an offline second reset, a lost acknowledgement, interrupted Keychain writes, stale callbacks and a damaged registration. Replacement waits for in-flight work that could still reach an agent. A retained uncertain submission still blocks a new send. |
| [Disposable handoff](../../Apple/Apps/MrReview/Tools/Tests/rehearse_0011.py) | Used the installed 0011 executable from `ea9d7879c` against a synthetic library on loopback. Audited a stopped copy and rejected a different checkout. Both mismatch directions stopped. Two fresh clients reopened the same review after reset. Retrying a device replacement after restart preserved its identity and the uncommitted edit. |
| [Release tests](../../Apple/Apps/MrReview/Tools/MacUpdates/test_release.py) | Simulated signing, phone listing drift, failed publication, interrupted job replacement and a Mac-only retry. The preview recognized the real 0011 job and the 0013 source. The archive reader independently verified the historical #696 IPA against GitHub. No signing, listing change or live switch occurred. |

The combined `./test MrReviewHostTests MrReviewTests MrReviewCoreTests MrReviewUITests MrReviewUISnapshotTests` run passed at the implementation above. It covered 13 API, 68 document, 138 service, 139 simulator and four snapshot tests, plus process, transport and publisher checks. The 27 Mac update tests use fixtures. Architecture, lint, guidance and the unsigned arm64 Mac Catalyst build passed.

The [additional clearance regression](https://github.com/kyleve/Stuff/commit/787d7877f397f7db24cdba85b8db26ddaed1e907) exercises recovery with the current registration. After revocation and review reset, reopening rejected a delayed write and kept a removed PR reference in clearance. All 138 service tests passed again with `swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution`. This used the same compatible executable. An actual binary rollback and restoration from backup remain untested.

**Still open.** Confirm the real downloads, private route, locked Keychain behavior, installed relaunch and a later compatible update. Rehearse any restoration on disposable copies before relying on it. Keep the existing laptop, performance and phone trials open. No sign-off follows from the automated checks.

## Earlier releases

### Require the same build

This heading preserves the original rule linked from [01](01-reader.md). The shared build ID was mandatory throughout the original reader and history work. For new work use [API matching](#match-the-api-version).

## Resume point

**December 10, 2026 · Verify recovery on the installed release.** The mini runs API 0013, and the owner confirmed private reads on both iPhone and Mac. Reuse those pairings for [05a](05a-phone.md) and the remaining recovery checks. Keep the [0011 upgrade guide](../../Apple/Apps/MrReview/Tools/Upgrade0013.md) as the record of the one-time transition.

December 9, 2026 · Revision 17 passed the readiness check. The owner requested execution in [#714](https://github.com/kyleve/Stuff/pull/714). Start with the reset protocol and shared API. Rehearse with disposable installations. Keep 0011 running until a separate switch. Installed acceptance remains open.

December 9, 2026 · The owner asked to keep phone distribution simple. Use the existing PR listing. The first implementation step remains compatibility and recovery.

December 9, 2026 · The owner moved this work ahead of the phone trial and amended [Q-32](README.md#pre-release-updates). Start with compatibility and recovery. The example command is proposed. No release, reset or switch has been performed for this revision.
