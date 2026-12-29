# 03. Can CloudKit deliver complete results after missed saves?

**Status** `outline` · **Depends on** [01 · Versioned objects](01-replay.md), [01a · Compaction](01a-compaction.md), [01b · Equivalence](01b-equivalence.md) · **Integrated replay also requires** [02 · Local contexts](02-local-contexts.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

## Summary

A phone may save offline or lose an upload reply, while a new tablet needs to know whether it has every change required for a reliable first read.

1. **Publish each writer’s saves in order.** A rejected move holds later uploads from that writer. A lost reply leaves the save queued until verified. Delivery may still reorder records. Verify each full manifest and its parts before applying a save.
2. **Open only a complete, compatible history.** Verify the account, the current data version and all changes through a required catch-up check. Bound any extra passes so ongoing recording cannot keep moving the target.
3. **Recover without crossing accounts.** Ordinary interruptions keep eligible edits. Confirmed account departure discards the local copy. Verified expiry can also cost a recent unpublished change.
4. **Test the same sync path on isolated devices.** A simulated service must let both library and consumer tests reproduce delivery failures. [Real transport evidence](#what-the-local-experiment-cannot-settle) is still needed before choosing a transport.

We can [test CKSyncEngine](#which-work-belongs-to-the-library) while [02 compares local stores](02-local-contexts.md#compare-local-stores). Integrated replay needs the actual save and merge paths from 02.

## Review focus

- [All saves present, dates still stuck](#can-a-complete-set-of-commits-still-stall) Can the reader recognize a valid combination without another edit? Complete delivery alone failed in two replays.
- [A version change at batch 40](#what-can-change-without-a-new-batch) Can a stale writer still publish? A number alone cannot identify a compatible history.
- [A lost request or a lost reply](#lose-a-request-or-its-reply) Can the same retry recover both cases? One has already changed shared state.
- [A move with GPS still running](#check-publication-while-recording-continues) Can an unrelated receipt or a new opening accidentally release a wait?
- [One move stuck before publication](#can-a-gps-fix-publish-first) Can the tablet still publish a choice? What stops a phone building a checkpoint from leaking its newer local dates?
- [A tablet edit after the GPS fix](#what-breaks-if-a-save-goes-ahead) Can the tablet edit March 10 even when it has already received the later GPS fix? A wrong answer can split the stays.
- [A replacement during download](#when-a-download-outlives-its-commit) What proves the missing save is covered? A timeout alone could hide an incomplete trip.

## Can a tablet open after batch 40?

A batch is one publication of one or more saved commits. In this illustration the shared record for the history points to batch 40. The batch lists one manifest per save, with one part for the destination change and two for the import. Save A and Save B show which parts belong together. The physical CloudKit record layout remains open.

```mermaid
flowchart TD
    H["History head"] --> B["Latest batch · 40"]
    B --> A["Save A · destination"]
    B --> S["Save B · import"]
    A --> MA["Manifest A"]
    S --> MB["Manifest B"]
    MA --> A1["Part A1"]
    MB --> B1["Part B1"]
    MB --> B2["Part B2"]
```

The tablet has downloaded every batch through 40. All the records it can see make sense to a v6 reader. Another device can activate a v7 counting rule without adding a batch. The same rows could now give the wrong totals.

| Identical local batches | What the tablet can verify | Result for v6 |
| --- | --- | --- |
| Through 40 | The current requirement is v6 | Open once ownership, completeness and the other checks pass. |
| Through 40 | v7 was activated at 40 | Require an update. |
| Through 40 | The current requirement is unknown | Keep first launch locked and offer Retry. |

This illustrative comparison is for a first download. A [returning phone](#when-can-a-device-edit-offline) can have recent authorization for offline use. A failed lookup alone cannot remove a correction it saved underground.

## One publication point per history

**Decision.** Give each independent history one shared record, the *head*, that tells a reader what to download. A busy recorder can compete with another device for that record. Where expects four or five devices, so start with one place to check for missing saves. Use that workload for testing without imposing a device limit. Local saves still work offline. Only the step that publishes a batch needs to wait its turn.

**Candidate to test.** For the authorized account and generation, let the head identify the history, the [checkpoint manifest](#reuse-unchanged-checkpoint-parts) and its expected checksum, the last publication covered by that checkpoint and the latest publication. Each subsequent number names an immutable entry listing one or more [whole outer commits](#send-one-outer-commit). The entries let a reader check for gaps. Publication order never decides which edit wins, what its author saw or how many commits count toward retention.

For example, a head for history H names a checkpoint through 37 and a latest publication of 40. Fetch the checkpoint and entries H/38, H/39 and H/40 in parallel. Verify the checkpoint and [every required part](#what-must-the-receiver-know) of each listed commit. Receiving H/40 cannot fill a gap at H/39. If the checkpoint has been retired, obtain a supported replacement and verify coverage again.

### When two writers want the same number

At publication, the [immutable manifest and all its parts](#verify-the-published-manifest) must be durable. Stage any data that cannot be saved atomically with the entry under its own immutable identity first. Test whether [conditional saves](https://developer.apple.com/documentation/cloudkit/ckmodifyrecordsoperation/savepolicy) and [atomic writes in one supporting zone](https://developer.apple.com/documentation/cloudkit/ckmodifyrecordsoperation/isatomic) can create the next entry and advance the head together. Every writer, including a [compactor](#check-checkpoint-publication), must compare the exact head revision at acceptance. A replacement checkpoint can change that revision while the latest number stays at 40.

Illustrative race in H. Both devices have already saved locally.

| Step | Phone | Tablet |
| --- | --- | --- |
| Both read the same head at 40 | Proposes 41 for a region edit. | Proposes 41 for a stay edit. |
| The phone wins | Publishes 41 and advances the head together. | The stale request fails without changing either record. |
| The tablet refreshes | The region edit remains in 41. | After verifying eligibility and that the stay edit is still unpublished, proposes 42. |
| The service accepts 42 but the reply is lost | Publishes a checkpoint covering 42. | Must verify that the checkpoint covers the original stay edit before clearing it from the queue. |

Keep the original commit ID, author, edit time and causal history. Recheck account, generation, compatibility and support for the writer’s starting state before retrying.

A lost reply leaves the tablet uncertain whether 42 succeeded. A newer head alone cannot answer that question. Check [which commits were published](#which-commits-were-published) even after [retirement](#retire-a-whole-commit-tree). Keep uncertain work pending under the [recovery rules](#test-a-forced-resync).

Repeat with a different edit winning 42. Lose the reply to the tablet again and replace 42 with a checkpoint. Both runs end at the same number. In the first, confirm the original commit without publishing it again. In the second, prove the original is absent and retry it under the same ID while the writer remains eligible.

### What can change without a new batch?

Test a v6 tablet that prepares a write at 40. Before it arrives, activate a [v7 counting rule](README.md#q-04) without adding a batch. The service must reject the v6 write. Repeat with a writer whose starting state expires in flight. Each change must invalidate the captured head revision or make the service reject the writer in the same atomic operation. A client check before sending cannot protect either case.

Extend the [01a checks](01a-compaction.md#what-the-race-showed) to cover competing batches, a checkpoint change at the same number and a crash after acceptance. Require a failing case for checking only the number. Replay against the adapter with four or five devices, one recording continuously and another reconnecting with queued edits. Vary batch size and measure retries, queue growth and time to publication per writer. Check whether one writer can keep losing while others progress.

## Establish an empty history

An iPhone stops halfway through setup and updates from data version 6 to 7. If it had already published a v6 history ID without its Account, the new build might be unable to finish the v6 tree. **Make initialization the first atomic commit.** A published history always starts with an ID, its minimum data version and a complete initial tree. An empty Where history has no trips or selected regions yet.

Creating a synced history [requires a connection once](04-where.md#use-the-existing-launch-gate). Any authorized, compatible device can try, including [a tablet with recording off](04-where.md#can-a-device-initialize-without-recording). A missing head or a failed read cannot prove that creation is safe. An eligible returning device can still work offline.

### Publish the first Account tree

1. **Prepare privately.** CloudSyncKit proposes a history ID and takes the creator’s [declared data version](#which-data-version-starts-a-history). WhereCore supplies [the Account and required children](02-local-contexts.md#who-owns-a-stay). Validate them together before submitting the first commit. The device can abandon a private draft without exposing a partial history.
2. **Publish once.** At acceptance, verify the account, store, generation, creation authority and model compatibility. Require that the store still permits a fresh start, has no established history and has no [reserved import](#publish-the-initial-history-once). Publish the ID, minimum and complete tree together or accept none of them.
3. **Join the winner.** A losing device discards its private proposal. It never queues those defaults as an ordinary edit. Both devices must verify the accepted history and [catch up](#when-to-stop-catching-up) before opening Where.

**Candidate to test.** Use one well-known place per account and store to find the [head](#one-publication-point-per-history) before either device knows the winning history ID. Try conditionally creating the head and entry 1 together. Use the same [manifest and part checks](#verify-the-published-manifest) for this first commit. Verify the manifest and every referenced part are durable and complete before accepting publication. Staging alone cannot establish a history. Reject any design that can publish a head without its complete first commit. Prove the acceptance conditions without relying on the old control zone.

| Interruption | Required result |
| --- | --- |
| The phone stops before sending its proposal. | A tablet can create a complete history on its own. A late phone request cannot replace it. |
| The phone sends a request and loses the reply. | Treat the outcome as unknown. Recover the accepted result or retry conditionally with the original ID, version and contents while still authorized and compatible. Never assume a timeout means failure. |
| The v6 tree was published but the tablet still lacks its `Regions` child. | Keep setup closed through restart until the tablet verifies every required part. Never create the missing child locally. |
| Both devices submit different IDs. The winner later saves Ontario. | Restart both. Recover one history, one initial commit and the same child identities. Retrying must preserve Ontario. |
| A creator loses authority or switches accounts in flight. | Reject a request whose authority has lapsed at acceptance. A late success for the old account cannot open the new one. |

Simulate loss of the head for an established history during a required check-in. Keep a tablet’s [queued edit](#test-a-forced-resync) pending and access locked until recovery. A new phone without a cached history ID must also wait. Neither device may create a replacement from that absence.

Reserve the store for import while a creation request is in flight. Deliver that request before any imported records arrive. It must fail. Reverse the order and require a stale import request to leave the accepted history intact.

### Which data version starts a history?

Use the winning creator’s current [declared data version](02-local-contexts.md#describe-the-sync-model). Race a phone declaring 6 and a tablet declaring 7. Each prepares a complete tree using its own model.

| Accepted first commit | What the other device does |
| --- | --- |
| Tablet’s tree and minimum 7 | The phone must update before opening or editing the history. |
| Phone’s tree and minimum 6 | The tablet finds an existing v6 history. Raising it to 7 needs [separate authorization](#authorize-a-data-version-upgrade). The tablet [stays locked while waiting](04-where.md#waiting-for-another-device). |

Repeat the interrupted update from the opening example. If the phone stopped before sending, it can prepare a new proposal under v7 after checking that creation is still allowed. If v6 won and the reply was lost, the v7 app recovers an **existing, complete v6 history**. A retry cannot silently raise its version.

Separately, update the phone after it sends the v6 request but before it learns the outcome. Assume the new build cannot resubmit the original v6 contents. Try both a dropped request and a delayed one. Require fresh authorization before trying a separate v7 proposal with a new history ID and commit ID. Keep WhereCore’s [stable Account and child IDs](02-local-contexts.md#who-owns-a-stay). Submit it through the same conditional publication for this store. Race it against the delayed v6 request in both orders. Require one complete winner. Recover its history, tree and minimum without replaying the losing proposal as an edit or upgrade.

Withhold evidence of the minimum and keep verification blocked. A timeout, missing record, new local file, Reset or Replace cannot reset an established requirement.

Extend the [initial publication model](#publish-the-initial-history-once) with both winners, an app update with an unknown outcome, late delivery, head loss and the import race. Witness a complete publication with the other device offline and recovery after a lost reply. Require counterexamples for accepting an ID without the tree, mixing one creator’s minimum with another’s tree, accepting two winners, opening a partial download or authorizing creation from a missing read. [Q-04](README.md#q-04) still needs proof of fresh, authorized and atomic publication from the transport.

## Authorize a data version upgrade

A v7 tablet can verify the shared v6 requirement while its user context stays closed. An automatic app update alone grants the tablet no authority to change the shared version. A new counting rule can change an existing report even when nobody edits a field. After [validating the shared history](#validate-the-history-before-publishing), publish the new minimum and [identify the transition](#one-upgrade-independent-local-migrations) for the whole account before relying on that rule. A compatible schema change needs no upgrade.

An eligible recorder on an established copy can upgrade automatically unless this installation chose Wait. An authorized traveler can also [confirm the upgrade](04-where.md#when-can-a-tablet-upgrade-an-existing-history) on a compatible device, even with recording off. A removed device cannot use either path.

Before sending, including on retry, recheck account identity, authority over this history, support for the target version and [WhereCore’s upgrade policy](02-local-contexts.md#who-authorizes-an-upgrade). Bind confirmation to the account, history, generation and exact change from 6 to 7. Delay it across an account switch, replacement or removal. Reject the stale request. A confirmation for 7 cannot authorize 8. Automatic eligibility must never count as the user’s explicit choice.

Switch from account A to B and back to A while the confirmation is onscreen. Even if the history and versions still match, reject the old response. Use the same [session invalidation rule](../../Apple/Apps/Where/WhereCore/README.md#L39) as store access. If A’s request was already accepted but its reply was lost, verify the published result in the new session without reusing the old confirmation.

| Race | Required outcome |
| --- | --- |
| An automatic request loses recorder eligibility before dispatch | Recheck before sending. Withhold the automatic request. |
| The traveler chooses [Wait](04-where.md#when-the-tablet-becomes-eligible-to-record) before an automatic request is sent | Check the saved choice at dispatch. Suppress the request even if a delayed eligibility check says the tablet can record. |
| The recorder and a confirmed tablet both propose 7 | Accept one transition. The other device verifies the current requirement. |
| Version 8 wins before a delayed request for 7 | Keep 8 and its reason. A v7 device must update. |
| The service accepts 7 but loses the reply | Verify the published version and reason before treating the request as successful. Retry cannot advance a second time. |
| An offline v6 edit reaches the service after 7 takes effect | Reject the [stale write](#what-can-change-without-a-new-batch) without disturbing accepted data. Retain pending work under the usual recovery rules. |

On account A, choose Wait for 6 → 7. Restart with recording permission restored. Check that no automatic request leaves this device. Let another device publish 7 for A. The waiting tablet can [verify and reopen](#verify-the-upgrade-before-reopening) without publishing anything. Separately, exercise the [local reset on a confirmed account switch](#when-the-icloud-account-changes). B inherits no choice from A. Returning to A requires fresh admission. If the upgrade is still pending, A still waits for fresh authorization here or an upgrade elsewhere. Test that losing a local Wait flag cannot trigger an automatic upgrade on return.

Test an account or generation change in flight. Condition acceptance on the intended history and current requirement. A stale reply cannot open a different history. Keep the accepted minimum and reason after a later rename or removal.

Repeat with a device removed during publication and a recorder losing permission after dispatch. [Earlier probes](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/02-protocol-evidence.md#b-publications-and-disconnected-edits) show why a local eligibility check cannot prove permission at remote acceptance. Establish which changes can invalidate an in-flight request before adoption.

Extend the [publication model](../../Specifications/Where/CompatibilityPublication/README.md#assumptions-properties-and-bounds) for the proposed protocol. It currently assumes fixed eligibility. Vary eligibility across Wait, restart and retry. Run `./tla-check CompatibilityPublication` after extending the model. Witness an eligible recorder upgrading automatically without a Wait choice. Separately, confirm an upgrade after Wait in a history with no recorder.

Require a counterexample when an automatic request relies on an eligibility check that began before the traveler chose Wait and ignores the saved choice at dispatch. Exercise [rejoining after a reset](04-where.md#switching-icloud-accounts) in the same model. Restore eligibility after A → B → A with the local Wait choice gone. Require a failure if a background launch or Retry can trigger the pending upgrade. Also challenge automatic publication by a viewer, reuse of confirmation across histories and a late downgrade. Replay the schedules against the adapter. This evidence is still needed under [Q-04](README.md#q-04).

### Validate the history before publishing

If a tablet raises the minimum to 7 before discovering a stay it cannot convert, the recording phone must update and could hit the same failure. **Before the shared requirement advances, at least one authorized device must have successfully migrated and validated the exact shared state being upgraded.** Apply this to both automatic and confirmed upgrades.

1. Read the [head](#one-publication-point-per-history) and verify the checkpoint and every required commit through that revision. In this example the latest batch is 40.
2. [Migrate privately](02-local-contexts.md#migrate-ordinary-domain-objects) and validate the complete result, including any [declared quarantine fallback](02-local-contexts.md#how-a-migration-handles-failure) and the evidence needed to recover the original input. Bind success to the account, history, generation, exact head revision and declared transition. Missing data requires recovery. Failed validation stops this attempt before publication.
3. Recheck authorization, including any Wait choice. Publish the minimum, reason and transition together only if the service still has that exact revision at acceptance. A local check before sending cannot close the race.
4. If another write wins, read the new head. If the upgrade is still needed, [catch up and revalidate](#when-recording-keeps-changing-the-history) before retrying. If another device already upgraded, verify its transition. Never overwrite a higher requirement.
5. After verifying acceptance, install the matching local result or rebuild it from the verified history. [Recheck access and catch up](#verify-the-upgrade-before-reopening) before opening. Resume ordinary sync. Unpublished edits on any device still need [separate reconciliation](#the-same-edit-on-either-side-of-an-upgrade).

| Interruption | Required outcome |
| --- | --- |
| A phone publishes batch 41 while the tablet is validating 40 | Reject the stale proposal. Make 41 fail under `.reject` and verify the tablet cannot activate 7 using its earlier result. |
| A checkpoint changes the head while the latest batch remains 40 | Refresh and revalidate against the replacement before retrying. |
| The service accepts 7 and the tablet loses the reply | Withhold readback through restart. Keep the old store and queue intact behind the lock. Verify the accepted transition before installing or rebuilding the local result. |

Also interrupt the tablet after it verifies acceptance but before installation. On restart, recover from verified evidence for this account and history or read back the transition again. A local failure cannot roll back the shared upgrade.

Extend the [publication model](../../Specifications/Where/CompatibilityPublication/README.md#assumptions-properties-and-bounds). Track private preparation, successful validation, conditional acceptance by the service, verification by the device, local installation and user access separately. Run `./tla-check CompatibilityPublication` after extension. Witness a stale attempt followed by a successful retry and recovery after a lost reply.

Require counterexamples for publishing after failed validation, comparing only the batch number, installing without verified acceptance even while locked and opening a private candidate. Replay the races against the transport. Measure retries while a phone records continuously. The existing model does not verify this guarantee.

### When recording keeps changing the history

The tablet validates batch 40 for the v7 upgrade. A phone publishes GPS samples in 41 before the service accepts the upgrade. Restarting a long migration on every sample could keep the tablet locked indefinitely.

**Use bounded optimistic retries with backoff and reuse verified work where safe.** Keep recording and publication available to eligible writers. The tablet takes no lock on the shared history. Even a fast retry can lose the next race.

1. After a confirmed conflict, back off before reading the current head. Recheck the session and [authorization](#authorize-a-data-version-upgrade). If the upgrade already happened, verify the accepted transition. Never treat a lost reply as a confirmed conflict.
2. Verify a complete path to the new revision. Apply every intervening commit to the private source state. If a new checkpoint has already replaced any of those commits, rebuild from the verified checkpoint and remaining batches. [Reuse unaffected work](02-local-contexts.md#what-can-a-retry-reuse) only when the result is equivalent to migrating and validating that entire revision from scratch. Otherwise run the full check. Reject or quarantine invalid inputs under the declared policy.
3. Recheck authority at dispatch and require the exact newly validated head revision at acceptance. In a separate run, replace the checkpoint while the latest batch remains 40. That conflict also consumes an attempt and requires fresh verification.
4. Limit attempts and elapsed time across catch-up, validation and backoff. On exhaustion [leave the upgrade pending](04-where.md#when-an-upgrade-keeps-losing-the-race). A later authorized attempt starts from the current head. If the final reply is lost, keep the outcome unknown until readback. Never infer failure from exhaustion. Choose limits from measurements. [Where’s existing three attempts](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L239-L240) are a comparison point.

Extend [CompatibilityPublication](../../Specifications/Where/CompatibilityPublication/README.md) and run `./tla-check CompatibilityPublication`. Witness a GPS-only retry that succeeds, repeated conflicts exhausting the budget and a later successful attempt after writes pause. Also retire 41 into a checkpoint during backoff and require the same result as replaying 41. Drop the last reply after acceptance and verify recovery by readback. Require failures for skipping an affected validator, accepting an old checkpoint revision or resetting the budget on every new head. Model the source changes separately from the decision to reuse work. The current model cannot establish these properties.

Replay with four or five devices. Compare full and incremental attempts on identical schedules, including failure and quarantine. Measure rechecked inputs, elapsed time, retry counts, queue growth and time to upgrade. Check that a later authorized attempt succeeds when the history stays stable long enough, the budget covers a full pass, validation succeeds and the service responds. No completion guarantee holds if another write always wins.

### Verify the upgrade before reopening

Have the v7 tablet [wait for another device](04-where.md#waiting-for-another-device). Keep recording off on the tablet throughout this example. Let the phone upgrade while the tablet is offline. Delay the authoritative response and deliver a notification first. Keep the tablet locked until it verifies the requirement for the current account, history, generation and session.

| Verified requirement | What the v7 tablet can do |
| --- | --- |
| 6 | Keep waiting or request an upgrade with fresh confirmation. A successful sync at 6 still leaves the tablet locked. |
| 7 | Recheck ownership, expiry and a complete compatible local copy, including any required migration and catch-up. Open only if all access checks pass. |
| 8 | Require an app update. Ignore a delayed success for 7. |

Test a restart offline with [recent approval for 6](../../Apple/Apps/Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift#L164-L189). Repeat with a compatible color addition that keeps the app’s declared version at 6. Only the compatible build can reuse that approval under the ordinary offline rules. Include both paths in the proposed [access checks](04-where.md#returning-to-an-existing-copy).

## Verify the first download

Before [Where chooses a setup flow](04-where.md#use-the-existing-launch-gate), verify one complete history for the current account and generation across **all synced types**. Include old GPS samples and their corrections, trips, regions, device records, attachments, deletions and the evidence needed to interpret outstanding commits and conflicts. A [checkpoint](#check-checkpoint-publication) can replace superseded edits if it preserves those facts and decisions. A complete download can still contain a [conflict awaiting a decision](#recover-without-syncing-an-issue).

The [head](#one-publication-point-per-history) describes a target within a history. It cannot establish account access or prove its own freshness. Apply both checks below even when the [initial tree](#publish-the-first-account-tree) is the only published commit.

### When to stop catching up

A phone can keep recording while a new tablet downloads years of history. Opening immediately could miss a region saved during the download. Waiting for the phone to stop could keep Where locked indefinitely.

**Required catch-up.** Load the complete history through the initial verified revision. Then check once more for published commits. Fix that second target and fetch only the changes needed to reach it. If it is unchanged, the tablet is already caught up. Winning the creation race cannot substitute for the second check.

Require fresh evidence covering everything published before the second check began. Delay a reply from the initial check until after the phone has published Ontario. The old reply can still describe a valid history while missing Ontario. Reject it for the second check. Keep Where locked with Retry until the library can establish that fresh target.

Each pass must account for [whole commits](#what-must-the-receiver-know) through its target. Verify the children, required records and dependencies of each retained tree. For a [retired tree](#retire-a-whole-commit-tree), verify that the checkpoint for this target covers its surviving effects. Knowing the commit IDs or the latest field values alone is insufficient. A pass may take many pages and retries. Later compatible saves cannot move its target.

**Optional extra passes.** A slow catch-up can itself leave a backlog. Try letting ordinary sync run a little longer before opening Where. Keep the last verified copy available privately. Advance it only after completing another fixed target. Stop waiting when caught up, when another pass fails or when either the extra time or pass limit runs out. Unfinished changes stay staged for ordinary sync.

In a separate example, the tablet verifies through 40. The phone publishes Ontario in 41 before the second check. That check sets 41 as the required target. The phone then publishes a GPS sample in 42.

| When waiting ends | What Where can open | What happens next |
| --- | --- | --- |
| The required pass stalls before Ontario arrives | **Nothing** | Retry through 41 while it remains valid. |
| Reaching 41 takes a minute and Where opens immediately | **41** with Ontario | Ordinary sync applies 42 once. |
| Reaching 41 takes a minute and an extra pass finishes through 42 | **42** with Ontario and the sample | Ordinary sync picks up after 42. |
| Reaching 41 takes a minute and the extra time expires during 42 | **41** with Ontario | Ordinary sync finishes 42. |

Compare opening after the required pass with allowing extra passes under continuous recording. Measure time to open, how far behind the first visible history is and the cost of each extra pass. A minute is illustrative. Choose the trigger and limits from those results. Share one budget across extra passes and retries.

### Hand off to ordinary sync

Recheck ownership, generation, compatibility and continued support for the selected revision at installation and admission. A higher incompatible requirement blocks access even during an optional pass. If the copy can no longer be verified, obtain a new complete copy. No timeout can waive these checks.

Install the verified history, its first successful sync time and the point from which ordinary sync must resume in one durable step before [opening access](02-local-contexts.md#check-access-before-editing). Crash on either side of installation. Deliver 42 early, repeat it after restart and separately drop its notification. Require the sample to appear exactly once in each run. An empty page or an import callback cannot establish completeness.

Model the handoff in PlusCal before choosing a transport. Delay a final record, switch accounts or raise the required version during catch-up. Check that no partial or incompatible history becomes visible. With both required targets supported, access otherwise allowed and required deliveries eventually succeeding, check that ongoing compatible writes cannot prevent opening.

Require counterexamples when an old reply satisfies the second check, the first import unlocks Where or a reader skips 42 without storing it durably or being able to fetch it again. Replay the schedules against the adapter. [Q-04](README.md#q-04) stays open until the actual service can supply the required evidence.

## What must the receiver know?

Start with a tablet that has finished first sync. It shows France and 10 / 10, the departure of the first stay and arrival of the second. Compare two histories with the same final values.

The [outer commit and its children](02-local-contexts.md#what-the-commit-tree-preserves) are part of sync state.

| Phone history | Tablet has only the data for the move | After both changes |
| --- | --- | --- |
| One outer commit changes the destination to Spain and encloses the sheet's linked move to March 12 | **France · 10 / 10** while waiting for the parent's change | Spain · 12 / 12 |
| Two independent outer commits, one for Spain, one for the linked move | **France · 12 / 12** is allowed if the move's dependencies are satisfied | Spain · 12 / 12 |

Reverse delivery and restart between downloads. A single outer save must never expose Spain with 10 / 10. In a separate run, [move the shared day twice](01-replay.md#which-states-can-a-reader-see) and deliver the newer commit first. Verify that the earlier tree is still accounted for even when its dates no longer win.

Use a durable import context. Distinguish a duplicate or missing part in transit from a complete document with a repeated or missing child. Check a later revision that supersedes just one field. Retain the original commit identities, membership, edit order, authors, timestamps, required values and compatibility requirements. Validate the entire surviving result before one root publication. A complete child alone cannot authorize an acknowledgement for the whole tree.

For the [March 12 move](02-local-contexts.md#what-travels-with-an-edit), require the commit to contain the original March 1 arrival and March 20 departure with their revisions. The receiver must be able to check the author's two date pairs without fetching either earlier revision. Still require the whole tree, verified publication and any state needed to merge it.

Checking only what appears on screen could let a flat list of edits pass. Save each of the [two matching drafts](02-local-contexts.md#what-the-commit-tree-preserves) as **one outer commit**. While the tree is retained, reopen the sending store and import on a clean reader. Compare the tree with the original in each run, including after combining uploads. In both cases verify the original action ID under the original sheet ID inside the outer save. The action contains the two date edits. Spain belongs directly to the editor in the first case and to the sheet in the second. In both cases a normal read returns Spain and 12 / 12.

Repeat the [reversion and equal-time schedules](02-local-contexts.md#save-current-values-and-pending-work-together) after retry and on a clean installation. When the phone changes Spain back to France before saving, the offline tablet's edit to Italy should survive with 12 / 12. For tied moves, require the original winning pair. A retained child cannot independently export an edit reverted by the parent.

Test [newest-first undo](02-local-contexts.md#rolling-back-a-child) during a conflict. Both devices start at March 1–10 and stay offline through their saves. The tablet saves 9–10. Later, on the phone, sheet A changes departure to 8 and sheet B changes arrival to 5. Undo B, then save the editor at 1–8. The outer commit must retain A's original departure edit and the March 1 arrival used to validate it.

Deliver the tablet edit and the phone's outer commit to a clean reader in both orders. The independent choices give 9–8. The later valid pair is **1–8**. The reader must neither restore March 5 nor wait for B. Verify the same outcome after combining uploads and restarting.

### Send one outer commit

**Serialize each outer save of synced work as one immutable document containing the complete commit tree.** If the editor chooses Spain and accepts the sheet’s linked move, the two changes travel as one tree. If the traveler saves them separately, two distinct commits can share a request. A sheet never publishes separately. Retry each outer save by its original ID and respect any dependency on an earlier save.

Where reads its current stays through a local context. CloudSyncKit transfers their synced data in commit documents and checkpoints. There is no separate CloudKit record for each `PlannedStay` to fetch or reconcile. The [history head and batch entries](#one-publication-point-per-history) still identify which saves have been published.

**Every synced outer commit has a manifest and at least one part.** Nested commits share the outer manifest. A small save has one part containing the entire document. A large save has several. Both follow the same verification path. A part can cross child boundaries and never updates a context on its own. The byte encoding, split threshold and physical placement in CloudKit records remain open. [File attachments](README.md#q-07) are a separate decision.

#### Verify the published manifest

The **commit ID** identifies the authored save across retries and migrations. The **representation ID** is a digest of the exact serialized document bytes. A [conversion of an unpublished save](#the-same-edit-on-either-side-of-an-upgrade) can change those bytes while preserving the commit ID.

| Evidence | What the reader verifies |
| --- | --- |
| Published batch entry | For each outer commit in this batch, the authorized entry identifies its commit ID, names the immutable manifest and gives its expected checksum. |
| Manifest | Check the manifest bytes against the entry. Require the matching commit ID, the representation ID and a nonempty ordered list of part identities and checksums. |
| Parts | Match the identity and checksum at every listed position. Count duplicate deliveries only once. Reassemble in manifest order. |
| Complete document | Check the digest of the assembled bytes against the representation ID before decoding. Verify the decoded commit identity and applicable model rules. |

For a one-part save, the sole part is already the complete document. Without the verified manifest, the reader keeps that part staged. If the manifest or a part is missing or fails verification, refetch it. Keep the last authorized result and [defer merging this save](#validation-across-versions). If every part verifies but the assembled document fails its digest check, stop the import for recovery. Checksums alone cannot establish publication.

#### What the document must preserve

Carry the commit identity, author and time, ordered direct changes and children, original field revisions, the scope of the alternatives the author saw, the unchanged validation values and their original revisions, decisions and compatibility requirements. A later save cannot rewrite this content. Recover the authored candidates at the [declared granularity](02-local-contexts.md#which-changes-compete) and the explicit membership edits. Apply the policies and validate the complete result before publication.

Use [one shared version vector](02-local-contexts.md#what-each-revision-tells-us) for the outer commit. Recover the actual starting revision of each edit before comparing it with local changes.

Start a separate run at March 9–10 and keep both sheets. Sheet A changes arrival to March 1 at 09:00 UTC. Sheet B opens after A and changes departure to March 8 at 11:00. Split this outer save, deliver B’s departure first and restart. Once the whole save arrives, B must still identify A’s March 1 arrival even though both children share the same vector. Require March 1–8.

After retirement, start a reader from the checkpoint alone. Keep the Mac’s original March 9–10 state eligible for incremental sync. Now deliver the Mac’s offline 10:00 edit changing arrival to March 10. The independent choices give 10–8. Both this reader and one with the full history must [fall back to B’s valid pair](02-local-contexts.md#which-dates-should-survive), keeping A’s arrival revision and B’s departure revision. Retry the outer save. Neither reader may apply it twice.

For a [confirmed move](02-local-contexts.md#declaring-a-linked-move), preserve enough information to identify the applicable rules, their versions and which stay plays each role. After restart, recover the action inside its sheet commit. Neither the action nor the sheet can publish on its own. Check the merged result against those rules without repeating the user action or guessing the participants from today's neighbors. If the receiver cannot establish the required rules or participants, it cannot publish the dates as independent edits.

Preserve enough evidence of [the revision used for the edit](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) to distinguish a concurrent split from a deliberate gap. The receiver’s latest revision, delivery order and edit time cannot establish that the author edited the result of the move. Reverse delivery for separate saves and retry both. Preserve child order within one save. A retry must keep the original basis even after the sender downloads the move.

Start with March 1–10, 10–15 and 15–25 for stays A, B and C. Split the payload of [one `RescheduleStay` action](02-local-contexts.md#when-to-use-one-action) between the A–B move to March 16 and the B–C move to March 20. Interrupt delivery. After restart, neither move may appear until the whole save is verified. Complete the transfer in both orders and retry it.

Recover one action with two independent links. Validate all three stays together using B’s authored March 16–20 and the unchanged outer dates of March 1 and 25. Publish the four changed endpoints together. If the A–B part arrives first, do not reject B as 16–15. If the B–C part arrives first, do not commit 10–20.

#### Check one part and several parts

In separate runs, send the same linked move with one part and with a forced split. Require the same tree, including child identities and order. Withhold the manifest in the one-part run, restart, then deliver a manifest with a different checksum. The calendar must stay unchanged until the published manifest and its part both verify. Repeat with the manifest first and a damaged part. Recover by fetching the correct bytes.

In the multipart run on an authorized returning device, receive part 2 twice before the manifest and restart. Withhold part 1, then substitute part 1 from another commit. Neither a count nor a matching position establishes completeness. Keep the old calendar visible. Deliver the correct part and verify that the linked move appears together once the remaining checks pass.

Repeating an identical commit has no effect. Changing bytes under an existing representation ID fails verification. Never overwrite the accepted version. Mix a part from a staged v6 original with a v7 conversion of the same save. Even a matching commit ID and part number cannot substitute for the part named by the published manifest.

**Receipt and publication are separate.** A staged commit may still lose a [publication race](#check-checkpoint-publication). Verify the complete document against the published entry in the authorized history before applying it remotely. If the entry has retired, [verify the covering checkpoint](#retire-a-whole-commit-tree) instead of requiring discarded parts. Check access, compatibility, dependencies and validation before exposing the result.

Confirm acceptance under the original ID before clearing the queued save. If a checkpoint has replaced the published entry, verify coverage through the [retirement checks](#retire-a-whole-commit-tree). Resolve a lost reply by the [original commit identity](#when-two-writers-want-the-same-number). Partial success when uploading parts cannot confirm publication of the batch.

Test [atomic writes within a supported zone](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5/recordzonechangebatch/atomicbyzone) where possible. [Fetched changes have no guaranteed order](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5/event/fetchedrecordzonechanges). Repeat with a save too large for one request, a later edit to one member and a missed notification. Compare record count, transferred bytes, retries and time to a complete result. Keep the last authorized result or report unavailability if recovery fails.

Extend the [visibility model](../../Specifications/Where/CloudSyncKitCommitVisibility/README.md) before adopting an encoding. Run `./tla-check CloudSyncKitCommitVisibility`. Witness recovery after a partial download and restart. Require failures for skipping the manifest for one part, counting a duplicate toward completeness, mixing two representations or exposing a complete but unpublished tree. Replay the cases against the adapter. [Q-06](README.md#q-06) remains open until this works alongside [retirement](#retire-a-whole-commit-tree).

## Which work belongs to the library?

Investigate [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5) first for [CloudKit delivery](README.md#q-03). Keep the [choice of local store](README.md#q-12) separate.

Keep the experimental store isolated from Where's [current App Group store](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L502-L522). Changing the mirroring flag alone does not create an independent copy.

| Owner | Responsibility to verify |
| --- | --- |
| CloudSyncKit’s local store | Persist current values, revisions, pending work and staged imports. Verify [atomic saves and recovery](02-local-contexts.md#save-current-values-and-pending-work-together) on disk. |
| CKSyncEngine | Schedule sends and fetches, manage subscriptions, retry transient failures and report received records, send outcomes and account changes. |
| CloudSyncKit | Persist engine state, recover pending commits independently, verify publication, merge complete inputs and acknowledge only confirmed work. |

[CKSyncEngine can report several account transitions as one event](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5/event/accountchange) and clears its own pending changes when the account changes. CloudSyncKit still owns [local cleanup](#when-the-icloud-account-changes). Apple recommends deleting the previous account’s local data on [sign-out](https://developer.apple.com/documentation/cloudkit/cksyncengineaccountchangetype/signout) and [switch](https://developer.apple.com/documentation/cloudkit/cksyncengineaccountchangetype/switchaccounts).

### Alternatives if the candidate fails

If a transport alternative requires a particular database, check the combination against [the same local requirements](README.md#q-12). Record any constraint it places on the caller before adopting it.

- [SQLiteData](https://github.com/pointfreeco/sqlite-data/blob/1.13.0/Sources/SQLiteData/Documentation.docc/Articles/CloudKitSync.md) wraps CKSyncEngine and offers per-column conflict handling. Compare the work saved with adopting a different local database, its [account policy](https://github.com/pointfreeco/sqlite-data/blob/1.13.0/Sources/SQLiteData/CloudKit/SyncEngineDelegate.swift) and the remaining grouped-save requirements.
- [Automatic SwiftData mirroring](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) reduces integration work. [Apple engineering describes removal of unexported data on sign-out](https://developer.apple.com/forums/thread/811294). Test that any purge matches the confirmed account boundary and that ordinary offline work survives a temporary loss of identity.
- A mutable record per stay would need separate evidence linking the two ends of a move. Revisit that alternative if the [commit encoding](#send-one-outer-commit) fails the cost or delivery checks. Consider lower-level CloudKit operations only for a demonstrated API gap.

## Simulate sync across devices

**Start with two independent edits.** A consumer should be able to [test a merge](04-where.md#test-a-merge-from-where) by saving on two devices, bringing them back online and checking the expected result on each. A normal merge test needs no knowledge of CloudKit records. [Q-08](README.md#q-08) also covers tests that deliberately interrupt sync.

**What can run independently?** Start with protocol traces, simulated requests and isolated transport probes. Once [02](02-local-contexts.md) supplies the real local save and merge paths, use a small standalone consumer fixture here. Try a [case chosen during API review](README.md#q-21) without importing Where. Use only the [public test controls](#what-consumers-can-control). Check each device against the outcome specified during design, even if both devices agree. [04](04-where.md#test-a-merge-from-where) owns the first run through Where’s services.

**Both suites need to exercise the production sync implementation.** Try one test support module, `CloudSyncKitTesting`, with a shared world for CloudSyncKit and its consumers. Each run creates isolated devices and one simulated CloudKit service, then cleans up the stores and pending tasks on success or failure. Each device runs CloudSyncKit’s actual save, queue, import, validation and merge paths against its own store.

The test controls request delivery, failures and the order of responses, records and notifications. The simulated service enforces the [publication conditions](#when-two-writers-want-the-same-number) and records what it accepted. It must never compute the expected merge or write directly into another device’s store.

### What consumers can control

**Decision.** Expose every supported way of causing a failure through the shared test API. Consumers can control connectivity, clocks, account changes, restarts and delivery down to an individual record. Keep inspection of encoded requests, conditions and private queues inside CloudSyncKit’s tests. A consumer can check that an interruption fired and whether a device still has pending work without reading its queue entries.

For ordinary merges, try a convenience operation such as `sync(reconnectingFirst:)`. In the [two-device example](04-where.md#test-a-merge-from-where), reconnect one writer, wait for its save to publish, then reconnect the other. Use the normal sync paths. Finish once both saves are published and both devices have processed them. Fail within a bound and report missing progress if delivery stalls. Never pick winners, change edit times or wait for the expected app values to appear.

Keep [`settle()`](#lose-a-request-or-its-reply) for tests that need to pause with work still pending. It drains only work that can run now.

### Inject the connection into each device

In Mr. Review, [each device](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldDevice.swift#L144-L196) constructs a real store, session and transport. The [injected connection](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldConnection.swift#L66-L106) passes the prepared request through the service router in memory. It can [lose the successful reply](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldDevice.swift#L340-L366) before the client decodes it. The session handles a connection failure without knowing a test caused it.

**Decision.** Supply dependencies when building each installation. Neither CloudSyncKit nor Where checks whether it is running in a test. Keep the fakes, fault controls and test assertions in test support. The dependency goes from test support to CloudSyncKit. Avoid test flags, global overrides and alternate paths through save or import.

**Proposed boundary.** Keep CloudSyncKit’s record encoding, conditional write construction, result handling, queue recovery and publication checks on the device. Have CloudSyncKit define the connection it needs to send those requests and receive record results, changes and account events. Supply its clock and wakeups the same way. Normal startup supplies live dependencies. A test world supplies a separate connection per device backed by its shared simulated service. On a simulated restart, reconnect that installation to the same world and reopen its own durable store.

Wrap each device’s normal scheduling and publication dependencies in the world. As in [Mr. Review’s scheduler](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldDevice.swift#L192-L222), count work when it is scheduled. A network reply can finish before an import runs. Track the work through its resulting publication, including any follow-up work it schedules. Record the committed snapshot at the ordinary point of publication, before observers can skip an update. Only the wrappers know about the trace.

CloudSyncKit’s tests can use the same world with a small fixture independent of Where. Add helpers in the library test suite to inspect outgoing conditions, encoded parts and incoming results before the production code handles them.

For a fixture with one CloudKit record per part, let [Where’s test](04-where.md#test-a-linked-move-from-where) hold the second part of one large save on its way to the tablet. Select the part by its position in the manifest for the intended publication. A [conversion](#the-same-edit-on-either-side-of-an-upgrade) can share the original commit ID. The world must resolve the selection to one record or fail on ambiguity. There is no separate stay record to address. Require the hold to trigger so an unexpected one-part save fails the test. Only CloudSyncKit’s tests need to inspect the exact encoded record. [Q-03](README.md#q-03) still governs the live adapter.

If the [oversized part experiment](README.md#q-06) uses multiple records per part, target one fragment explicitly. Withhold the last fragment and deliver another twice. Restart before releasing it. The tablet must still show March 10 on both stays. Only after verifying the whole part and the rest of the commit can it show March 12 on both. A duplicate fragment cannot satisfy the manifest.

### A race the library must catch

Both devices have verified the same history through batch 40. Hold the tablet’s prepared request for batch 41 just before the simulated service receives it. The phone [replaces the checkpoint at 40](#when-two-writers-want-the-same-number). Release the tablet’s unchanged request. The head now points to a different checkpoint and has a new revision, even though the latest batch is still 40.

Check the condition the tablet actually sent. The service must evaluate that condition against its current records. A fake that always returns a conflict here would hide a missing condition. Require rejection without publishing 41, then let the tablet verify the new checkpoint and retry the same commit ID while eligible. With no competing checkpoint, the original request should succeed. Compare both outcomes with the live adapter before relying on this simulation.

### Lose a request or its reply

In [Mr. Review #742](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorldTests.swift#L8-L89), a phone sends a comment offline. Once it reconnects, the test can lose the request or lose the reply. Both leave the phone waiting. Only one leaves a saved comment on the mini.

Start with two devices sharing a verified history and one offline save on the phone. Bring it online and disconnect it at the indicated point. Leave the tablet online and deliver all available changes to it. Compare the same save before the phone can check for acceptance.

Both suites trigger `.loseReply` on the same connection used to send the request. Match the intended publication, allow the simulated service to accept it and drop its response before the sender handles it. Losing a request interrupts delivery before the service processes it. Neither operation changes the device’s queue directly.

| Interruption | Phone | Service publications for this save | Tablet |
| --- | --- | ---: | --- |
| Lose the publication request before acceptance | Pending | 0 | Previous values |
| Accept publication and lose the reply | Pending | 1 | New values |

Require evidence that the interruption actually happened. On reconnect, withhold evidence of acceptance from the phone and check that the save remains queued. Resume delivery and require the phone to [verify publication of the original ID](#which-commits-were-published) before clearing the entry. In both runs require one publication of that commit, eventual removal of the entry and one visible change on the tablet. Count publications separately from attempts and staged parts.

Borrow [Mr. Review’s control over time](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/README.md#run-a-review-on-two-devices). Let `settle()` drain runnable work without advancing clocks, reconnecting a device or forcing a fetch. A device waiting on a future timer or explicitly held delivery can settle while still out of date. Advance one device’s clock explicitly to exercise a retry. Bound the wait. If it stalls, report outstanding work and the sequence of actions, clock advances and deliveries so a developer can replay the failure. Read saved state and recorded changes in assertions. A check that triggers its own fetch can hide a missed notification.

Use the same controls to delay, duplicate or reorder [parts of one save](#send-one-outer-commit) and restart a receiver. Keep the live adapter checks below. These runs exercise CloudSyncKit’s response to each schedule. They cannot verify CKSyncEngine scheduling, the adapter’s translation of Apple events or CloudKit’s actual acceptance rules.

### Check publication while recording continues

Start [two different waits](02-local-contexts.md#how-can-a-caller-follow-publication) on the same root. One follows a particular move. The other captures all outstanding saves, including that move. Observe live store activity separately as later GPS fixes join the queue.

Compare the interruptions above. After a lost request, let a [check-in](#when-can-a-device-edit-offline) renew access with the move still unpublished. After a lost reply, keep the phone offline until a [checkpoint](#which-commits-were-published) covers the move and the tree has retired. In both runs, the test world can settle while the waits remain pending. On reconnect, only the lost-reply run can confirm the move from the checkpoint, even if another edit now wins.

- Observe the move’s publication and have a second caller wait for that same move. [Cancel one caller](../../Apple/Apps/Where/WhereCore/Tests/CloudKitImportReadinessTests.swift#L206-L219) and require cancellation to finish while the phone is still offline. The remaining caller and the move’s observer should still see confirmation when the phone verifies acceptance. Repeat with confirmation just before observation and during registration. Neither case should need another event.
- Capture two pending saves, then add two more GPS fixes. Confirm the first save and check that its own wait finishes while the captured pair’s wait continues. Verify both captured IDs. The second wait must finish even though the pending count is back to two. Repeat with a joint publication and delayed or duplicate callbacks. Base both waits on [verified coverage](#which-commits-were-published).
- Confirm the last outstanding save. Before any deferred cleanup of retry bytes, require a new single wait and a new pending wait to finish immediately. Live status must show no pending uploads. Replay the same receipt without changing either result.
- Race confirmation with retirement of the opening. If retirement wins, finish outstanding calls without success. Switch accounts and back, then deliver a delayed reply. Also [force replacement](#test-a-forced-resync) with the original save unpublished. An old callback must never confirm a save in the new opening.

After restart, the caller has only the publication reference. Query with a fresh authorized root. Expect pending if the move is still queued, and confirmed after verified acceptance and retirement of the tree. In a third run, [replace the expired copy](#test-a-forced-resync) with the move provably unpublished. The new lookup must end without success even though the queue is empty. Reject references from a different account, generation or history even if the commit number matches. No suspended caller needs to survive restart.

### Can a GPS fix publish first?

The phone moves the first stay’s departure and the next stay’s arrival together from March 10 to 12 (P17), records a GPS fix (P18), then moves both dates to March 14 (P19). The tablet starts with March 10 and shared history through batch 40. In the simulated service, refuse any attempt containing P17 because of [a failure specific to that save](README.md#what-could-actually-block-one-upload). Keep the account and the writer’s starting revision eligible.

**No.** Under [Q-16](README.md#q-16) each batch can publish one or more consecutive synced outer saves beginning with that writer’s oldest unpublished save. Earlier saves must already be accepted or be included in order in the same atomic publication. Staging parts does not count. Recheck the exact [head revision](#when-two-writers-want-the-same-number) at acceptance. Retry an uncertain attempt only after [reconciling its IDs](#which-commits-were-published).

| Illustrative step | Shared batches after 40 | Tablet after catching up |
| --- | --- | --- |
| An atomic attempt containing P17 and P18 fails | None | March 10, no fix |
| The tablet picks Ontario while the phone waits | 41 contains the tablet’s choice | March 10, no fix, Ontario selected |
| Lift the rejection. The service accepts P17 but the phone loses the reply. | 42 contains P17 | March 12, no fix, Ontario selected |
| The phone verifies P17, then publishes P18 and P19 together | 43 contains P18 and P19 | March 14, one fix, Ontario selected |

**Pause after 41.** Restart the phone. Require March 14 on both stays locally, the fix and all three [pending exports in order](02-local-contexts.md#save-current-values-and-pending-work-together). [Check in](#when-can-a-device-edit-offline) and then have the phone [build a checkpoint](#check-checkpoint-publication). A fresh reader must see the tablet’s choice, March 10 and no fix. Check the values as well as the IDs. Copying the phone’s current rows could leak all three saves. Keep [recording locally](04-where.md#can-recording-continue-while-a-move-waits) while the queue waits.

**Resume and compare.** Check that the phone verifies P17 without publishing it twice. Repeat with P17–P19 in a single successful batch after 41. Require the same final dates, original authors, one fix and the same published commit IDs. Repeating an edit or starting a new process cannot let the phone skip P17.

**Before relying on this guarantee**, extend [the compaction model](../../Specifications/Where/CloudSyncKitCompaction/README.md#what-must-survive) beyond one save per writer. Compare the service’s accepted IDs with the original ordered list of synced saves for each writer after every step. A restart or a [change of host process](README.md#q-17) must preserve the order of a surviving queue. Check [replacement of a retired queue](#test-a-forced-resync) separately. Of P17–P19, the only valid sets are none, P17, P17–P18 or all three. Even if a batch accepts all three together, the list must preserve that order. Track what the phone has confirmed separately.

Run `./tla-check CloudSyncKitCompaction` after the extension. Witness the tablet publishing while the phone waits, then the phone recovering after the lost reply. Require counterexamples for letting P18 pass P17, leaking the local dates into the checkpoint and confirming P17 from staged parts alone. Replay those schedules against the adapter. No progress is promised while rejection continues.

### What breaks if a save goes ahead?

The [earlier proposal](https://github.com/kyleve/Stuff/blob/79906078d9afb5831465d1b61dcfdd3e777485e8/Plans/2026-12-18-cloud-sync-kit/03-transport.md#can-a-gps-fix-publish-first) allowed the phone to publish P18 first. Keep both examples below as **delivery tests**. The shared history accepted the saves in order, but the tablet might receive the later records first.

**Treating receipt of P18 as proof the traveler saw P17.** Start with the two stays sharing March 10 as in [the upload trial](#can-a-gps-fix-publish-first). At 09:00 UTC the phone moves their shared day to March 12 (P17) and then records a GPS fix (P18). Publish both in order. Omit P19. In both runs, at 10:00 the traveler sets the second stay’s arrival to March 13 on the tablet and [turns off moving the previous stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L9-L73). Compare [the first departure and second arrival](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) once both devices have all three saves.

| Phone saves received before the tablet edit | Shared day the tablet edited | Highest phone ID received | May the merge accept March 12 / 13? |
| --- | --- | --- | --- |
| Through P16, then only P18 | March 10 | P18 | **No.** The tablet never saw the linked move. Keep the split unresolved. |
| Through P16, then P17 and P18 | March 12 | P18 | **Yes.** The traveler changed an endpoint of the linked move. |

In both runs the tablet eventually receives the same phone saves. A maximum of 18 cannot tell them apart. Preserve the arrival revision the tablet actually edited, as [Q-06 requires](README.md#q-06). In the first run deliver P17 late. In both runs restart and retry the tablet edit. [Compare a checkpoint with full history](#retire-a-whole-commit-tree). Neither filling the gap nor compacting may turn the first answer into the second.

**Applying a whole object without checking where its title came from.** Use [the blue Trips list](02-local-contexts.md#which-changes-compete) with France and Italy. One phone save renames it Summer and removes France. The same phone then changes only the color to gold. Publish both in order. Deliver the color change first. The winning whole object carries Summer, and membership merges separately. Applying it immediately could show **Summer with France still present**, exposing half the first save. Applying just the color would silently switch the model to field merging.

While the first save is missing, retain the last complete list on the tablet or report it as unavailable. Once both saves apply, require the gold Summer list with Italy alone and the title’s original revision. Repeat after restart with the second document delivered first.

[Verify each complete result](#what-must-the-receiver-know) even when the service can prove publication order. Include a tablet with a draft opened before the move. Receiving the move while the draft is open cannot silently change the revision the traveler edited.

## Compare the same outcomes

Use the same linked moves, split deliveries, repeated acknowledgements, incompatible writes and account changes for any candidate. Race two independent commits editing the same stay. Retry a rejected publication against the current history with the same authored inputs. Preserve unfamiliar fields, timestamps and newer edits. Verify per-record outcomes, then read a tagged edit in both directions and on a clean installation. Inspect values and identities independently of [sync activity](../2026-12-02-where-cloudkit-diagnostics/README.md#what-a-timeline-can-tell-us).

### Can a complete set of commits still stall?

Use [the two failures in 01](experiment-results.md#when-every-edit-has-arrived) to compare the proposed immutable commits with the earlier field transfers. Give each device only its own initial copy, the authored commits and the delivery schedule. Do not tell the reader which stalled groups to join.

| Replay | Required result after all inputs are available |
| --- | --- |
| [Four saves to one stay](experiment-results.md#one-stay-and-a-clock-rollback) | **2–3** from the phone at 09:30. The tablet replaced its 10:00 arrival even though the clock went back. |
| [Two stays, a gap and two separate edits](experiment-results.md#two-stays-with-ordered-clocks) | **8–9 and 11–15** with the phone’s four field revisions. No linked move was requested. |

First keep one commit per publication. Then put the same intact trees in batches and split a document across parts. Redeliver the old tablet edit last. Check a fresh reader, a reader restarted after each partial delivery and a reader restored from a checkpoint. A reader can defer a pending group while it needs evidence. Once it has everything, it must reach the expected valid state without another user edit. Reject any design that shows reversed dates, gets stuck or requires unrelated traffic. Retain the shortest failing schedule for [Q-06](README.md#q-06).

Compare that failure with a genuinely [unresolved linked move](#recover-without-syncing-an-issue). Preserving one invalid result as a pending issue cannot substitute for recognizing a valid result that is already available.

### Two deliveries of March 9

Start with the [same March 1–10 stay](02-local-contexts.md#which-dates-should-survive), originally saved on the phone. Three devices edit it independently. A Mac moves arrival to March 9 at 08:30 UTC (edit B). The phone makes the same change at 09:00 (edit A). A disconnected tablet shortens the stay to March 8 at 10:00.

Give the tablet A in one run and B in another. Either arrival would give 9–8, so the later valid pair is **1–8**. The traveler [extends only departure to March 12](02-local-contexts.md#when-a-hidden-arrival-can-return) on that tablet. Give a fresh reader the consolidated result, then deliver the **identical phone edit A** in both runs.

Edit A is a retry in the first run and a previously unseen arrival in the second.

| Arrival edit known to the tablet | After the extension | After delivering A |
| --- | --- | --- |
| A · March 9 from the phone | 1–12 · original arrival | **1–12**. The save already settled A. |
| B · March 9 from the Mac | 1–12 · original arrival | **9–12**. A wins over the original arrival. |

Both extensions were validated with the original March 1 revision. Preserve that fact even after A becomes the visible winner in the second run. Giving March 1 the extension's timestamp would cause the second run to lose A. Treating the value March 9 as rejected everywhere would do the same. Repeat with a fourth writer creating the original stay so that a wrong author is visible independently of the time and revision.

**Separate receipt from acceptance.** Start again with A and the tablet's departure. Instead of extending on the tablet, save only a destination change there. A separate writer who saw just the original 1–10 extends to 1–12 at 11:00 UTC. Expect **9–12** and the new destination. Repeat with the [explicit decision test](02-local-contexts.md#when-a-hidden-arrival-can-return) choosing March 1 over A through the tablet's context. Require **1–12** with the original arrival and one decision, even after retry.

In a fresh run, give the tablet A without an explicit decision. At 10:30, save **1–7** from 1–8 on the tablet. Deliver the same independent 11:00 extension. The 12th wins for departure, but the tablet's save still settled A. Require **1–12**. Dropping everything about the losing departure would incorrectly bring back March 9.

**Compact on either side of Save.** Restore 1–8 from a checkpoint before the extension. Repeat the tablet and separate-writer cases without another copy of the hidden arrival. A checkpoint that kept only the displayed dates could lose A in the destination case. Then compact after the tablet's extension and replay both rows on a fresh reader. Retain the scope of acceptance even if an obsolete payload can be retired. Remove a required companion date and require a wait or recovery before selection.

Use each [01b trace](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) as a deterministic adapter test. At each checkpoint give a fresh reader only the proposed replacement. Compare it after every delivery with a reader that kept the entire history. Include a decision arriving ahead of the edits it names, a phone replacing its arrival after clock rollback, and a late edit to a deleted stay with a replacement under a new ID. Verify the exact authors and decisions as well as dates. If the adapter needs more records to interpret a decision, test the wait and recovery before comparing the complete result.

For [Q-06](README.md#q-06), try a stable writer ID and sequence number for each outer save. The shared vector can record a continuous prefix of each writer’s history within one account and generation. Keep any gaps explicit. Preserve child and field identities, eligible values and the scope of each date edit or explicit decision separately. Compare the incoming edit with its original history before combining histories. A writer counter alone cannot say which alternatives a traveler settled.

Deliver a later color edit from the phone ahead of A. Its higher sequence alone cannot establish that the reader has received or superseded A. Track gaps until coverage is verified. A vector alone cannot prove that all parts of a linked commit are present.

Repeat with A delivered first, duplicate messages and restart. Compare with uncombined delivery. Require the same final dates and provenance without any new authored edit from automatic selection. Record retained bytes and identities as the same writer edits repeatedly and as new writers appear. This comparison tests one conflict group. Repeat the [linked move](#what-must-the-receiver-know) before making a storage decision under [Q-06](README.md#q-06).

### Verify the original dates

Replay [the refreshed preview](04-where.md#prove-one-workflow-before-moving-the-rest) in CloudSyncKit’s tests with an equivalent date fixture. After the editor confirms March 10–12, inspect the queued save’s [validation inputs](02-local-contexts.md#what-travels-with-an-edit). Only departure gets a new revision. Arrival must retain March 10 with the 09:30 author’s revision. Carrying March 1 from the stale preview fails the check.

Start with the [March 12 move](02-local-contexts.md#what-travels-with-an-edit). The offline tablet saves March 5 as the first arrival at 09:00. At 10:00 the phone, still seeing March 1, moves the shared day to March 12. Deliver both commits in either order. The phone's move must still validate against March 1 and March 20. Both readers must show **5–12 and 12–20** with the tablet’s arrival revision. Treating the carried March 1 as a later write would erase March 5.

Repeat the [four-date case](experiment-results.md#why-a-valid-save-can-get-stuck). The phone moved the shared day to 22 after extending the second departure to 24. It later changed the outer dates to 21 and 25. Inspect the retained move. It must carry the original **1 and 24**, even when the receiver already has **21 and 25**. Check the authored inputs separately from the final **21–22 and 22–25**. After restart and [retirement](#retire-a-whole-commit-tree), check that the same subsequent edits give identical results without retrieving the retired tree.

For a retained move, withhold the part containing its supporting date. Even a local date with the same value cannot fill that gap. If the complete payload omits an input required by its writer’s model, stop that import for recovery. Never fetch an older commit to supply it or substitute the current row. Measure the added bytes for the linked move and a large import.

### Replay a list on two devices

Start with the illustrative blue [favorites list](02-local-contexts.md#which-changes-compete) named Trips containing France and Italy. At 09:00 UTC the phone renames it Summer and removes France. At 10:00 UTC the offline tablet changes blue to gold and adds Ontario. Deliver the saves in both orders.

Expect gold with **Trips** under the whole-object rule and gold with **Summer** under independent fields. Trips keeps the original title’s revision and author. The tablet authored only the color and the addition. Summer carries the phone’s title revision.

Repeat the phone’s save but drop the tablet’s color edit. Adding Ontario alone leaves **Summer** in blue under both rules. Require exactly Italy and Ontario in every run. Replacing the list would bring France back or lose Ontario. A union would bring France back.

Interrupt delivery between the title edit and the removal. Never expose half the save. Retry the original addition of France after restart. France must stay off the list.

Start separately with [France absent on both devices](02-local-contexts.md#does-france-stay-a-favorite). The phone adds France at 08:00 UTC and removes it at 09:00. Deliver the tablet’s independent addition before and after the removal in separate runs. An 08:30 addition loses and a 09:30 addition wins. At exactly 09:00 the [greater original commit ID](02-local-contexts.md#one-policy-interface) must win in both orders. Swap those IDs and require the result to reverse.

In a fresh run, the tablet sees the removal. Its clock rolls back to 08:30 and the traveler selects France again. This new edit supersedes the removal. France stays selected even after a restart and retries of both edits.

For each case, start a second reader from a checkpoint covering just the phone’s two saves. Deliver the same tablet edit to that reader. Compare membership, winning revision, time and author with the full history, including when the removal wins.

**Can a checkpoint keep just the winning addition?** Start again without France. The phone adds it at 09:00 UTC and the tablet independently adds it at 08:30. A third device sees both and creates a checkpoint. France is a favorite and the phone’s addition wins.

The phone still knows only its own addition. Its clock rolls back to 08:00 and the traveler removes France. This supersedes only the phone’s addition. The tablet’s 08:30 addition now beats the 08:00 removal. A reader with the full history and one starting from the checkpoint must both keep France with the tablet’s original revision and author. A checkpoint that forgot the tablet’s addition would lose France. Extend the [bounded comparison](01b-equivalence.md#compare-the-same-future) with this variation on the [clock rollback failure](experiment-results.md#when-a-lost-edit-matters) before retiring membership evidence.

Run the whole-object case with a compatible newer field unknown to the winning writer. Deliver that field both before and after the older edit. Its original bytes and revision must survive. If the field must win or lose with the rest of the value, require a [compatible transition](04-where.md#when-to-freeze-the-model) before allowing older writers.

**[Q-13 · Local count limits](README.md#q-13).** Use the [illustrative local range of one to three](02-local-contexts.md#how-many-members-can-a-relationship-have). With France as the only favorite, verify that a local save cannot remove it. Then start each run with France and Italy on both devices.

- Add Ontario on the phone and Québec on the tablet while offline. Keep all four members. Allow a one-for-one swap or a removal at four. Reject a fifth.
- Remove France on the phone and Italy on the tablet while offline. Each save leaves one favorite. After sync, expect an empty, editable list. Adding a new favorite must succeed.

Replay both orders, retry and restart. A reader starting from a checkpoint must see the same links and accept the same next edit. An import must never queue a corrective upload just to satisfy a local count.

Repeat the two removals with an [owner validator](02-local-contexts.md#when-a-failure-policy-runs) that requires at least one favorite and rejects an invalid result. If no valid merge exists, preserve both removals. Mark the last safe list as pending or report it as unavailable. A reader must never publish the empty list as current under this rule.

### Validation across versions

Compare three imports using the [same validator and failure policy](02-local-contexts.md#when-a-failure-policy-runs). Assume a compatible reader with a safe baseline. None of these imports should queue a local upload.

| Evidence on the receiver | Calendar | Failure policy |
| --- | --- | --- |
| A single author supplied an invalid March 9–8 | Keep the prior revision and preserve the rejected input for recovery. | Run it. There is no eligible merge. |
| A part containing a required validation value is missing | Keep the prior revision and recover the missing part. | Wait without invoking it. |
| Two valid edits produce March 9–8 and the fallback succeeds | Publish March 1–8. | Leave it unused. |

Repeat the first row with a concurrent, later departure edit from a tablet that saw March 1–10 and saved 1–12. If the importer checks only the final dates, it might accept 9–12. Reject the malformed 9–8 before selection in either order, even though the tablet's departure would hide the error. The malformed edit's March 9 arrival must never appear or be uploaded.

Change only the group's rule for hidden edits. Given the same known arrival A and departure extension, accepting the displayed range gives **1–12**. Reconsidering hidden edits gives **9–12**. Both versions initially show 1–8. Treat that difference as incompatible. Require a supported transition for existing alternatives and decisions before activating the rule. If earlier versions discarded needed evidence, never reconstruct an arrival from its revision alone.

Also change only the validator, for example by making a same-day stay invalid on one version. Treat changes to selection or validity as compatibility changes. Include a change to a failure policy if it changes how a reader handles synced data. Establish the required rule version before executing a rule or writing back. Verify that unsupported clients preserve the evidence and cannot publish a conflicting result. Include this evidence in the [first-read and reconnect checks](#what-the-local-experiment-cannot-settle).

Replay the [stay deletion](02-local-contexts.md#what-did-the-traveler-delete) with separate and combined uploads. Delete a stay while the tablet edits it offline. Recreate the stay under a new ID. After a delayed edit or delete, a compatible reader must recover the original tombstone and keep the replacement visible. Repeat with a previously committed v6 tombstone and a concurrent [incompatible v7 edit](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L710-L773). Preserve both inputs and block v6. Require a capable reader to hide the original ID without losing the v7 bytes or minimum.

Repeat the [trip deletion and offline child addition](02-local-contexts.md#what-did-the-traveler-delete) in both orders and after restart. An owner may be delayed, explicitly deleted or outside the current history. Never infer which from absence alone. Extend the [PlusCal comparison](01b-equivalence.md#compare-the-same-future) before retiring this evidence. Compare a full reader and a checkpoint reader when the new child arrives after retirement. Require a failing control that forgets the owner’s deletion. The earlier single-stay check covers no ownership tree.

Separately, [#738's local race](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) empties a region list while a second writer commits a v7 change to New York. The stale v6 save can erase the row. Require the v7 payload and minimum to survive together. Prevent v6 from overwriting the incompatible record. A missing row after this failure must never become an explicit tombstone during upgrade. Hiding an object gives no permission to purge its evidence. [Q-04](README.md#q-04) still governs retirement.

Compare separate and combined transfers for [01's offline workloads](01-replay.md#what-grows-with-each-save). Record attempts, retries, payload bytes, elapsed time to a complete result and first-sync cost. Report actual network bytes separately when observable. Include bytes for retained commit structure. Compare uncompacted and compacted inputs on the same conflict and recovery schedules before proposing to discard any structure.

### Replay past models

Test new readers against synthetic records encoded by previous writers. Freeze the inputs and expected outcomes independently of the current encoder. A rewritten old fixture could hide a regression. Start with standalone fixtures so this transport check can run independently of 02. [04](04-where.md#when-to-freeze-the-model) integrates the same cases with the model bundle.

Run a new writer → supported older writer → new reader round trip. Give a stay a color, edit its departure on the older writer, restart and verify both the new date and the exact original color bytes and revision. Exercise an older writer creating a stay without a color too. Then [update that older installation in place](README.md#q-19). Return no changes on the next pull. Compare the first color query with the fresh reader’s result.

Read a pre-existing stay on the newer app, change only its departure and inspect the upload. The app must never write an inferred color or exclusion as a side effect. Delay a real color from a compatible newer writer and check that a value shown while reading old data cannot win against it. Separately retry a stale older writer's date patch after the newer writer changes the color or explicitly clears it. Verify the newer color or clear and its revision survive both consolidation and restart.

Remove the fallback from a required addition and supply no migration. Require adoption to stop. Deliver only part of a commit from a writer that knows the field. Require the reader to wait for the missing input, even if a fallback exists for old records.

For an incompatible change to day counts, check that the old reader blocks before reporting, merging or deleting once it learns the requirement. Include an offline delete racing the newer write. Then revert the exclusion feature after a device saves an excluded stay. Keeping the bytes and version number alone would let the reverted build count that stay again. Require it to honor the exclusion or block before displaying totals or writing.

Test with preserved reader and writer behavior where the outcome depends on code. Replaying JSON through today's rules alone cannot demonstrate how a distributed build behaves. The [phase 01 replay](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncKitReplayTests.swift#L681-L773) uses simulated peers. The [merge check](04-where.md#when-to-freeze-the-model) still needs evidence from actual supported versions.

### Which commits were published?

In a separate upgrade example, the phone submits a March 10 Ontario stay (P17) and gets no reply. Another writer uploads a GPS sample (T8). The tablet sees T8 when it upgrades to v7 and publishes a checkpoint through batch 40. Neither the sample nor the batch number establishes whether the service accepted P17.

**Keep the exact set of published outer commit IDs for the lifetime of each history.** Every checkpoint must identify precisely the commits published through its boundary, including those whose effects have since lost a conflict or been deleted. Retire [whole trees](#retire-a-whole-commit-tree) when safe. Keep the publication evidence even after the writer's old copy expires.

Try encoding the set as ranges of sequence numbers per writer within the account, generation and history. Keep the phone’s starting state supported. In both runs T8 publishes in batch 40. In batch 39 accept either P17 or another writer’s unrelated change.

| What reached publication before the upgrade? | Phone IDs in the verified checkpoint | What the updated phone does with P17 |
| --- | --- | --- |
| The stay and T8 | P1–P17 | Confirm P17 and remove it from the queue. |
| The unrelated change and T8 | P1–P16 | Migrate the pending stay and retry under its original identity. Later phone saves must wait. |

Read the verified checkpoint **and all subsequent batches through the exact head revision** before concluding that a commit is absent. In a third run, the phone verifies a v6 checkpoint through 40 covering P1–P16. It submits P17 against that exact head revision. The service accepts it in batch 41 but the phone loses the reply.

The tablet verifies 41 before activating v7. Withhold 41 from the phone through restart. The phone sees that the head requires 41 and keeps P17 queued without resending. Finding P17 in the verified batch clears the queue entry.

The [version vector](02-local-contexts.md#what-each-revision-tells-us) describes what the author had seen. Only publication adds an ID to the set. A staged tree, even one with every part uploaded, can lose the race. Store converted parts separately from the immutable original. Recheck eligibility and condition publication on the same [head revision](#when-two-writers-want-the-same-number) used to establish absence. If it changes, verify again. Never reuse an identity [after restoring a copy](#test-a-forced-resync).

The [local deadline](#when-can-a-device-edit-offline) triggers a check-in. A device past it can still catch up if the service supports its starting state. Even a phone that synced yesterday can need a replacement if other writers have since caused its starting state to expire. Once the service confirms expiry and rejects even delayed writes from that copy, follow [forced resync](#test-a-forced-resync). The verified replacement can drop unpublished work. Expiry never removes a published ID.

Extend [01a](01a-compaction.md#verification-and-limits) to compare the checkpoint set with an independent record of accepted outer commits through the same boundary. Track the phone’s verified revision, each retry it sends and each service acceptance separately. A retry while 41 is missing must fail the check even if the service ignores the duplicate. The [original model](../../Specifications/Where/CloudSyncKitCompaction/CloudSyncKitCompaction.tla#L49-L57) skips already covered writes.

Run `./tla-check CloudSyncKitCompaction` after adding migration, two successive checkpoints and expiry of the writer’s copy. Require failures for inferring acceptance from the batch number, counting staged parts, retrying before checking later batches or forgetting an expired writer. Replay against the adapter and [measure ranges across writers](02-local-contexts.md#measure-local-costs). The existing model does not verify these cases.

### The same edit on either side of an upgrade

A v6 phone saves an Ontario stay with arrival and departure both on March 10. Under the [illustrative v7 rule](02-local-contexts.md#migrate-ordinary-domain-objects) that stay becomes a day visit. **With the same edits and starting state, crossing the upgrade boundary should give the same observable result.** Change only when the service accepts the save.

| What happened to the original commit? | What the updated phone must establish |
| --- | --- |
| Accepted under v6, reply lost | Recognize the original commit in the history or its checkpoint. Migrate the accepted stay once without resubmitting the queued copy. |
| Still offline when another device activated v7 | Reject a delayed v6 upload. After updating, verify the account and history, check for prior acceptance and apply the declared transition to the queued change. |
| Acceptance still unknown | Keep the original queued until the device can establish whether the service accepted it. Only a previously unaccepted edit can be sent under the new rules. |

In the first two runs, start a fresh reader. Require one visit with the same identity, day, region, references and authorship. Count exactly one planned Ontario day and leave recorded presence unchanged. Retry after a crash and then delete the visit. A late delivery of the v6 save cannot recreate it.

Keep the [authored tree](#send-one-outer-commit) immutable. Recover the source model, original revisions and what the author saw. Carry the identity of the original commit through conversion so retries can recognize it. After proving the original was never accepted and a delayed v6 write can no longer succeed, [persist the conversion separately](02-local-contexts.md#save-current-values-and-pending-work-together). Changed document bytes get a new representation ID, manifest and parts. Never overwrite the original or publish a second representation of an accepted save. Check ownership, eligibility to sync and the [ordinary expiry rules](#test-a-forced-resync) before publishing.

Also try an edit to an existing March 9–10 stay in France. The phone changes its region to Spain while the tablet extends its departure to March 12. The upgrade must preserve both independent edits under the declared field policies. Converting the phone’s stale copy into a fresh whole-object save could shorten the trip. Test whether converting the authored before and after values preserves the intended edit. Do not assume that transforming the latest row is sufficient.

**What if only the combined edits create a day visit?** Both devices start with the same March 9–11 stay and edit it under v6.

| Edits available | Arrival | Departure | Result after conversion |
| --- | --- | --- | --- |
| Phone moves arrival | March 10 | March 11 | Overnight stay |
| Tablet moves departure | March 9 | March 10 | Overnight stay |
| Both independent edits | March 10 | March 10 | One day visit |

Accept both under v6 and then upgrade. The result is one March 10 visit. Now hold either edit offline until after the upgrade. Converting each edit in isolation and then running the new stay validator could trigger a fallback that loses one endpoint. Require the same visit and original endpoint evidence in both orders, including when the first edit has already reached a checkpoint. [Q-04](README.md#q-04) must establish what source evidence the transition needs before that checkpoint can replace the tree.

Under `.reject`, force conversion of a pending save to fail after changing a relationship. Retain the entire outer commit, including its children. [Later GPS saves from that writer wait](#can-a-gps-fix-publish-first) even when their conversion succeeds. An admitted tablet can publish its own valid saves. A sample inside the failed commit cannot publish on its own. Block access when the required baseline itself cannot be migrated.

### One upgrade, independent local migrations

**Sync the transition once. Each device converts its own copy.** The [authorized upgrade](#authorize-a-data-version-upgrade) identifies the rule to apply and where it takes effect in the history. Devices run the matching code shipped with WhereCore. Activating the upgrade requires neither a new checkpoint nor an upload for each converted object.

For example, the shared history contains the March 10 Ontario stay through batch 40. Race two authorized devices upgrading from 6 to 7. Test publishing the minimum, reason and transition identity together against the [exact head revision](#what-can-change-without-a-new-batch). An upgrade at 40 changes that revision even if no new batch appears. Both devices must agree on one accepted transition. Interrupt the winner immediately after acceptance. The other device must still be able to migrate.

| Starting point | How the device obtains the March 10 visit |
| --- | --- |
| Phone with the verified v6 history through 40 | Run the [local migration](02-local-contexts.md#migrate-ordinary-domain-objects) and install the validated result. |
| Tablet joining from a v6 checkpoint through 37 | Recover 38–40 and apply the transition. Then merge subsequent v7 edits under the declared policies. |
| New installation using a later verified v7 checkpoint | Read the visit from that checkpoint. Skip the transition it already covers. |

A later [ordinary checkpoint](#check-checkpoint-publication) carries migrated state for the accepted history and evidence of which transitions and commits it covers. A phone’s unpublished edits stay out of that checkpoint. Keep the source evidence needed by supported late edits. A batch number alone cannot distinguish a checkpoint made just before the upgrade at 40 from one made just after it.

**Can an offline edit still find the original stay?** Before the upgrade, a phone sees the March 10 Ontario stay and extends departure to March 11 offline. The shared history still ends at 40. A second device converts the stay into a visit and publishes a checkpoint that includes the transition.

After the phone updates, reconcile the queued edit against both checkpoints at 40. Compare with the result if the edit had reached the service before the upgrade. Require one March 10–11 stay, the original arrival and the phone’s departure revision, with no leftover visit. Check its references and repeat the delivery. The converted checkpoint must retain enough evidence to recognize the old stay ID. Now apply the same subsequent v7 edits to both readers and compare authorship, revisions and decisions.

Keep the transition verifiable through compaction. A device missing a required rule or part of the history stays locked until it can verify a supported path. In CloudSyncKit’s tests, inspect the export queues and outbound requests. A conversion of already accepted data must never enqueue or upload an ordinary edit.

[Q-04](README.md#q-04) still needs evidence for [validation before activation](#validate-the-history-before-publishing), progress under continuous writes and coverage of pending commits. No claim about another device’s unpublished edits follows from a successful upgrade.

Before adoption, extend the [retirement checks](#retire-a-whole-commit-tree) in PlusCal with both delivery orders, the two endpoint edits, the offline extension and two checkpoints at batch 40, one before and one after the upgrade. Run `./tla-check CloudSyncKitCommitVisibility CloudSyncKitCompaction CloudSyncKitEquivalence`. Witness each order and compare a full history with a checkpoint followed by the same edits. Require counterexamples for skipping the transition based on the batch number alone, losing the extension after replacing the stay ID, minting a fresh visit ID on retry, dropping an unconfirmed edit on upgrade, losing a valid endpoint through premature validation and exposing a visit before its references are updated. Replay the traces against the adapter.

### Quarantine through a checkpoint

Use [the optional device nickname](04-where.md#when-one-record-cannot-migrate) as an isolated example. Start with the same accepted nickname “Travel Phone ✈” on a phone and tablet. Both run the migration independently. Under `.quarantine`, both must retain the original nickname with its revision, author, device link and failed rule version. Quarantine itself sends no clear, deletion or replacement nickname.

Run two copies of this example. In one, leave the nickname untouched. In the other, have the traveler [explicitly clear it](04-where.md#what-does-clearing-a-nickname-save) and sync that decision. Both devices display “iPhone” in both runs. Now checkpoint each history.

Retire the original commit only when the [checkpoint](#retire-a-whole-commit-tree) preserves the same recovery evidence and satisfies all other retirement checks. A new reader must distinguish a quarantined nickname from an explicit clear even though both display the hardware name.

Start a new reader from the checkpoint alone. Deny access to the retired commit and withhold duplicate deliveries until after the first repair. Otherwise a retry could accidentally supply the value the checkpoint lost. Run the same repair migration on the new reader and a reader with full history. With no intervening edit, both recover the original nickname once, with the same identity and links. The deliberately cleared nickname stays cleared. Then restart, repeat the repair and deliver the old commit again. Neither result may change.

Repeat with the nickname change queued offline at activation. The local fallback cannot acknowledge that save or put unpublished data in the shared checkpoint. Apply the [same coverage checks](#the-same-edit-on-either-side-of-an-upgrade) as any other queued edit. If the complete converted commit cannot validate, keep the whole commit pending.

**Only a [subsequent repair migration](02-local-contexts.md#when-a-quarantined-value-can-return) can recover the nickname.** Restart and sync before that migration. Neither can restore “Travel Phone ✈”. In a third run, rename the device to “Work Phone” before the checkpoint. Preserve that name and its revision through compaction and repair. A save unrelated to the nickname must still allow recovery.

Roll the clearing device’s clock back before the original edit time. Clear the nickname against the quarantined revision and deliver that decision either before or after another device repairs the value. Reconcile the late save through the [supported upgrade path](#the-same-edit-on-either-side-of-an-upgrade). In both runs the clear [supersedes the original revision](02-local-contexts.md#one-policy-interface) despite its earlier timestamp. Require the same clear revision and author. Retry the repair and redeliver the old nickname. Neither can undo that decision.

Extend the [equivalence checks](#retire-a-whole-commit-tree) with the two identical display names. Run `./tla-check CloudSyncKitEquivalence` after the extension. Withhold redelivery through the first repair in both runs. Witness successful recovery of the quarantined nickname with the deliberate clear unchanged. Require counterexamples for dropping the original value at compaction, losing a clear that leaves the display unchanged and treating the repair as a new competing revision whose later timestamp defeats a delayed clear. The difference becomes visible when a later migration recovers the nickname. The existing model does not cover this case.

## Recover without syncing an issue

Start with stays on March 1–10 and 10–20. The phone moves the shared day to 12. The offline tablet later shortens the second stay to end on March 11. Falling back to March 10–11 for just that stay would split the move. Configure the [linked rule](02-local-contexts.md#which-rule-still-fails-after-merging) to request resolution and reject the split immediately.

Give both devices and a clean reader with a verified baseline the same evidence in different orders. Rebuild the same issue from that evidence after restart and duplicate deliveries. Inspect the transferred records. Verify that no issue, dismissal or closure record travels between devices. Repeat after combining uploads. A receiver must still be able to recover both competing changes.

As a control, repeat with the [neighbor explicitly excluded](02-local-contexts.md#which-rule-still-fails-after-merging). The phone changes only the first departure. After retry and restart, the reader must accept the first stay ending March 12 and the second starting March 10. No linked move was confirmed, so no issue should appear.

Return to the confirmed move. Both commits have reached shared history, but the merged dates still conflict. Leave the issue unattended for months of simulated time. Send independent GPS samples after the conflicting commits and verify that they arrive and survive restart. Keep results that need the disputed dates pending. A [blocked upload](#can-a-gps-fix-publish-first) differs from a conflict between already published commits.

Then confirm both stays with the shared day on March 12 and the second departure on March 14. The correction must cover both competing edits. Deliver it twice, replay the older inputs and verify that each reader sees 12 / 12 through March 14 with no outstanding issue. Repeat with an ordinary edit that resolves the same conflict without opening an issue. Neither path requires someone to mark the issue closed.

Restart from the unresolved conflict before the correction. The phone shows March 1–12 and 12–20. The tablet shows March 1–10 and 10–11. Compare dismissal and an untouched save with [explicitly keeping the phone’s dates](02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates). Only the explicit choice queues a commit. It includes the decision and all four selected date windows with their original revisions. No date gets a new edit. Restart before upload, retry after a lost reply and deliver the tablet's old March 11 departure again. With complete evidence, the tablet and a clean reader must recover March 1–12 and 12–20, the original field revisions and one decision covering both edits. The issue must clear on all three readers. Repeat after consolidation.

Delay a part carrying one selected window and verify that the decision stays pending. A complete payload missing a required window needs [recovery](#verify-the-original-dates). Separately, deliver a complete decision before the competing edits it names. A reader can check its dates immediately but must wait for any evidence still needed to verify its scope before clearing the issue.

Repeat with a third device that saw only the original stays. It extends the second departure to March 22. Give that edit a UTC time after the original March 20 revision but before the tablet's March 11 edit. Keep it hidden from the phone through the decision.

On a clean reader, deliver the extension before the tablet edit in one run and after the decision in another. Require March 1–12 and 12–22 with the extension's original revision in both runs. The tablet edit can initially beat the extension. Once the traveler rejects that edit, the unseen extension still competes. Discarding it early or stamping March 20 with the decision time could lose it [as in the earlier replay](experiment-results.md#when-a-lost-edit-matters).

Test a stale response after the correction arrives. Also test an answer that goes stale **while the issue stays open**. In a separate run, let the tablet shorten its stay again to March 10–10 before seeing the phone's move. Deliver this newer revision to the phone between previewing the original issue and saving a response. The phone still shows 12 / 12, but issue observers must see the changed evidence. In both cases the stale response must produce no write or upload.

Separately, let two offline devices save different valid corrections before either sees the other. Merge those commits under the usual rules. With equivalent evidence, require the same valid outcome or the same remaining issue. Check access again after an account switch so an old response cannot affect another account.

## Publish the initial history once

For [the first transition](04-where.md#start-one-history-from-one-verified-export), test the moment the approved baseline becomes visible. A device joining a planned import must wait while publication is pending, even if its first download finds zero records. The reservation grants no access to a history. The approved baseline supplies the complete tree for [the first atomic commit](#publish-the-first-account-tree) in place of the fresh defaults. An archive alone grants no authority to publish.

In the rehearsal, have the approved importer declaring version 7 establish a brand-new history from a compatible export made under version 6. Publish the approved baseline, the history ID and the [starting minimum](#which-data-version-starts-a-history) of 7 atomically. Verify it survives the lost reply below. The export’s archive format does not set that minimum. An importer cannot lower an existing requirement or use this path to bypass approval.

Stage the March 10 export. Reconcile the tablet's pending extension and approve a replacement export through March 12. Deliver the March 10 publication request first. Exactly one winner is insufficient if the wrong export can win. At acceptance, require the current approval to match the exact export, intended account and new history. Reject the stale request even when nothing has been published yet.

Stage an incomplete copy, interrupt the importer, retry and race a different proposed baseline for the same account. Drop the successful reply and accept a normal edit after publication. A retry must discover the existing result and preserve the later edit. It must never create a second history, replay the import as edits or overwrite the edit. On account change or uncertain publication, remain closed until authority and outcome can be verified.

Before adoption, extend the [checkpoint publication checks](#check-checkpoint-publication) with an account awaiting its first history, two proposed imports and a joining reader. Run `./tla-check CloudSyncKitCompaction` with the added schedules. Require only the approved export to win and become visible in full. Include failing controls for approving whichever request arrives first, a reader opening staged records and an unconditional retry replacing an accepted edit. The completed [compaction experiment](01a-compaction.md) starts with a published history and cannot establish these claims.

## Check checkpoint publication

Use the [01a failure traces](../../Specifications/Where/CloudSyncKitCompaction/README.md#failure-traces-to-replay) as deterministic regression cases before adopting a transport. Repeat them with temporary stores and a controllable adapter before any authorized live trial. A second reader must reconstruct the selected values, authors, decision evidence and remaining work after each interruption. Include [retirement during a download](#when-a-download-outlives-its-commit).

Require a way to condition publication on the exact revision across **all** writers, including older versions, or isolate writes that cannot satisfy that condition. Try a racing append between sending a request and its acceptance. If the comparison cannot be enforced, retain the existing history and reject this retirement design. The proposed record for one history has no authority over account access or launch.

Measure contention and unused staged data as well as retained bytes. Before collecting an unpublished manifest or any of its parts, establish that a late request cannot reference them. A record count or elapsed time alone cannot establish that. Test an independent restore from before compaction plus newer accepted edits before any destructive trial. A backup by itself cannot restore edits that came later.

### Reuse unchanged checkpoint parts

**Every checkpoint has its own complete manifest.** Use the [same part verification](#verify-the-published-manifest) as a commit. The [head](#one-publication-point-per-history) identifies the manifest. The manifest lists one or more immutable parts directly, including parts carried forward unchanged. A new device can restore through the checkpoint boundary without fetching any earlier manifest. It still needs the later batches and [catch-up](#when-to-stop-catching-up).

Suppose batch 41 extends a stay from March 10 to March 12. The five years of GPS samples are unchanged. In this illustrative layout, each cell names the actual part a reader fetches. The two manifests can share the same stored GPS bytes.

| Contents | A through batch 40 | B through batch 41 |
| --- | --- | --- |
| Planned stays | S1 · March 10 | S2 · March 12 |
| Earlier GPS samples | G1 | **G1 reused** |
| Later GPS samples | G2 | **G2 reused** |
| Publication and merge evidence | E1 | E2 |

Check the manifest against the head, including the account, generation, history, covered batches and [model transitions](#one-upgrade-independent-local-migrations). Verify the identity, position and checksum of each part and the complete assembled checkpoint. Before publication, compare the result with the required facts from the captured history independently of the proposed manifest. Include [published IDs](#which-commits-were-published) and [surviving decisions](#retire-a-whole-commit-tree). Correct checksums cannot expose an omitted fact.

**Proposed cleanup rule.** Inherit byte-for-byte identical parts only from the verified checkpoint named by the captured head in the same account, generation and history. Give new or changed parts fresh identities private to that attempt. Publish only against the exact captured revision. Once B is confirmed, A’s manifest, S1 and E1 can retire when no supported operation still needs them. G1 and G2 remain live. A losing attempt can never reclaim parts it borrowed.

If checkpoint C needs the exact bytes of S1 again, give the new copy a fresh identity. Otherwise a delayed deletion from A could break C. This rule lets an unchanged part survive many checkpoints as long as each successive manifest lists it.

**Lost reply.** In a separate run, the phone publishes B with S2 but misses the reply. C lists S2 directly and replaces B before the phone restarts. Even if B’s manifest is gone, S2 must survive. Reclaim an attempt’s own uploads as abandoned only when it never published, no delayed request can win and no supported checkpoint needs the parts. If any of that is uncertain, keep them.

**Verification before adoption.** Inspect the outgoing requests. B must list G1 and G2 under their existing identities and upload zero GPS payload bytes in this example. Restore B on a clean tablet with A’s manifest, S1 and E1 unavailable. Compare with a full rewrite of B. Require the same stays, GPS history, authors and conflict decisions after later edits. Withhold or corrupt G1 and require the tablet to wait for a verified copy. Use [five years of synthetic samples](02-local-contexts.md#measure-local-costs). Compare uploaded bytes including manifests, distinct stored bytes, peak staging space and first download size separately.

[01a](01a-compaction.md#verification-and-limits) models [private checkpoint images](../../Specifications/Where/CloudSyncKitCompaction/README.md#proposed-correspondence). Its result does not verify shared parts. Extend the PlusCal model and run `./tla-check CloudSyncKitCompaction`. Witness successful reuse after retiring A. Require failures for deleting all of A’s parts, deleting borrowed parts after losing a race and linking a dropped identity again before delayed cleanup. Also require a failure for treating S2 as abandoned after B’s lost reply. Replay the traces in the [test world](#simulate-sync-across-devices) and restore C after cleanup.

### How to group checkpoint data

**Decision for v1.** CloudSyncKit chooses how to group records into checkpoint parts. WhereCore declares no partition hints. A traveler can query January from the local indexes, and a [new tablet](#verify-the-first-download) needs all months. Where already keeps [GPS corrections separate from raw samples](../../Apple/Apps/Where/WhereCore/Tests/LocationHistoryReaderTests.swift#L7-L63).

**First layout to measure.** Start with the verified checkpoint’s existing groups. Separate models by [stable type ID](02-local-contexts.md#describe-the-sync-model) and keep publication evidence separate. Within each type, pack new objects into parts up to a byte target in roughly the order their inserts were [published](#one-publication-point-per-history). Use stable object IDs to break ties in placement. Preserve the sample time for queries. Use the usual revisions and merge rules to decide which edit wins, regardless of storage order.

If the last part has spare room, write a replacement that includes the new objects. An edit to an existing object replaces its affected part. Split an overflowing part locally so later ones stay reusable. Keep positions in the manifest so renumbering a later part leaves its bytes unchanged. Follow the [fresh identity rule](#reuse-unchanged-checkpoint-parts). A layout change cannot split a commit’s visibility, alter validation or require keeping retired insertion history.

**Illustration.** Start with three equal-sized GPS samples from each of January, February and March, published in month order. Allow four samples per part. A phone reconnects and publishes one more from each month before the next checkpoint. Compare the raw GPS parts only.

| Layout | Samples per part before | Samples per part after | Parts replaced |
| --- | --- | --- | --- |
| One part per month | 3, 3, 3 | 4, 4, 4 | 3 |
| Fill in publication order | 4, 4, 1 | 4, 4, 4 | 1 |

A hint could help if records of the same type are created far apart but usually edited together. For example, grouping stays by trip could avoid rewriting several parts if the stays fit in one part and the traveler often moves the entire trip. Compare that workload too. Measure bytes uploaded, requests, manifest size and unused space with late arrivals and repeated edits. Check that a correction alone leaves raw GPS parts unchanged and that opposite delivery orders yield the same restored history. Revisit hints in a later version only if a consumer can supply information that materially improves measured results. The byte target and packing algorithm remain open.

Build two checkpoints of the same published history with different part sizes. Restore each on a fresh device. A compatible reader must follow each manifest without knowing how the writer chose the boundaries. Compare query results and original revisions, then apply the same subsequent edits and require the same merge results. Changing only the packing must leave WhereCore’s model declaration unchanged.

### When a download outlives its commit

A returning tablet has the [manifest and two of three parts](#verify-the-published-manifest) of a move to March 12. It goes offline. A phone publishes a verified checkpoint that covers the move and retires the original tree. When the tablet resumes, it cannot fetch part 3.

**Recover automatically through ordinary refresh.** Read the [current head](#one-publication-point-per-history) for the same authorized account, generation and history. If the move is still listed, retry the missing part. While coverage is uncertain, keep the last authorized state and pending work. A missing part alone proves neither retirement nor [expiry](#test-a-forced-resync).

If the move has [retired](#retire-a-whole-commit-tree), CloudSyncKit can download the whole replacement checkpoint again. Verify that it covers [the original commit ID](#which-commits-were-published) and the move’s surviving effects, then verify subsequent batches through the chosen revision. There is no need to lease the old tree or reconstruct it from partial downloads.

For an eligible tablet, [reconcile pending work](02-local-contexts.md#replace-an-expired-copy), preserving unpublished edits and recognizing already accepted saves. Install the result atomically before discarding obsolete fragments. A late part 3 cannot apply the move again.

In the [test world](#simulate-sync-across-devices), interrupt installation and restart. Require the old complete state or the new complete state. Keep the tablet’s local change from France to Spain pending through the switch. Compare with a run where part 3 was only delayed. Require Spain and both March 12 endpoints in both runs. Measure the additional download and the time to recover.

### Retire a whole commit tree

Start with the [two drafts that each produce one outer save](02-local-contexts.md#what-the-commit-tree-preserves). In one the parent chose Spain. In the other the sheet chose Spain along with the linked dates. A later save changes Spain to Italy. The linked March 12 dates still matter.

| What a new device receives | What it must recover in each run |
| --- | --- |
| The original saves, even in a combined upload | Italy and both March 12 dates, plus the original tree showing whether the parent or the sheet chose Spain. |
| A verified checkpoint after retirement | Italy and both March 12 dates with their original authors and revisions. The old editor structure can be absent if no supported operation needs it. |

Never cut the region edit out of the tree. Retire the whole tree only after confirming publication of a checkpoint that covers every surviving effect. Preserve the original identities needed for ordering and retries, linked changes, validation inputs, conflict decisions, deletions and compatibility requirements. Keep the tree if coverage is uncertain or a supported reader or pending operation still needs it.

For each draft, compare the two readers above. Redeliver the old child as a fragment of its outer save. Spain must stay superseded. Then deliver a concurrent move with a tied timestamp. Require the same authors, decisions and linked dates on both readers. A crash during cleanup must never expose a partial tree as a valid commit. A reader partway through downloading the old tree must be able to finish safely or [refresh from a verified checkpoint](#when-a-download-outlives-its-commit).

Also retire the original move to 12 / 12, then deliver the [10:00 arrival edit](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) in a separate commit. Compare the reader with full history to one starting from the checkpoint alone. Both must protect the move against a concurrent split and permit a later deliberate gap. Compare the endpoint authors and any unresolved conflict too. Keep the tree until the checkpoint preserves this distinction.

Extend the [PlusCal comparison](01b-equivalence.md#compare-the-same-future) to check each reader against both expected outcomes. Require the concurrent case to fail when the checkpoint reader treats a later timestamp as proof the author saw the move. The existing single-stay model cannot verify this rule.

Add the [three-device comparison](02-local-contexts.md#what-if-the-tablet-loses-the-date). Keep all three writers eligible for incremental sync. Run each tablet starting date in both delivery orders, once with the Mac’s save first and once with the tablet’s save first. The tablet saves March 13 and the Mac wins March 14 in all four runs. Only an edit based on the linked March 12 arrival allows 12 / 14. Editing from March 10 leaves the split unresolved, as does omitting the tablet save. A reader that already has both winning fields must still consider the delayed tablet save.

Recover the specific action, the participating stays and the [declared endpoints](02-local-contexts.md#which-fields-does-the-action-link) under the writer’s model. Repeat with the illustrative action that also writes a note. After the tablet sees the move, let it change only that note. The split must stay unresolved in both delivery orders, including after restart and retirement. Inferring the link from all writes would incorrectly clear the issue.

Return to the run where the tablet changed March 12 to March 13. Checkpoint after the Mac’s March 14 wins. Restart from the checkpoint alone. Compare authors, dates, decisions and unresolved issues with the full history before and after replaying the old move and retrying the tablet save. As a control, drop only the evidence that the tablet released the move and require the comparison to fail before a retry can restore it. Also test a fresh linked move between the same stays. The earlier release cannot authorize a split of that new move.

Checkpoint the [three stays](02-local-contexts.md#one-save-two-shared-days) after B’s arrival changes from March 16 to 17 without A. Keep the offline Mac eligible to sync. It still shows C starting on March 15 and changes that arrival to 21 without B. Both a full reader and one starting from the checkpoint must allow the 16 / 17 split and flag the proposed 20 / 21 split. Repeat from the linked March 20 revision of C. Both readers must now allow both splits. Retry the original move and compare dates, authors and unresolved issues. In the bounded comparison, make a reader that forgets the second link fail the March 15 case.

The earlier [visibility model](../../Specifications/Where/CloudSyncKitCommitVisibility/CloudSyncKitCommitVisibility.tla#L60-L64) can combine two pending moves by dropping the first. Its [acknowledgement](../../Specifications/Where/CloudSyncKitCommitVisibility/CloudSyncKitCommitVisibility.tla#L143-L150) can rely on newer field revisions. Neither check establishes that a reader has an intact tree.

Before relying on retirement, extend that model, [01a](01a-compaction.md#verification-and-limits) and [01b](01b-equivalence.md#what-the-comparison-showed) with a parent and children. Run `./tla-check CloudSyncKitCommitVisibility CloudSyncKitCompaction CloudSyncKitEquivalence`. Witness retirement with a surviving field and a later retry. Require failures for acknowledging a missing child from a newer move alone, removing a child before confirmation and losing the original tie-breaker during replacement. Replay the traces against the adapter.

## When the iCloud account changes

**A confirmed sign-out or switch discards the previous account’s local store and its unpublished work.** This supersedes the [earlier plan to recover that work on return](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/03a-production-handoff.md#what-the-first-experiments-rule-out). The device need not reach the staleness limit or obtain a replacement first. Send no deletions to iCloud. Leave unrelated local-only stores alone.

Take the March 10 stay in A. The traveler saves March 12 locally. Compare the same save across these interruptions.

| What the phone can establish | Required outcome |
| --- | --- |
| Identity temporarily unavailable, no evidence of a change | Preserve the queue. Apply the [offline checks](#when-can-a-device-edit-offline) to local use. Suspend transfer until identity matches. |
| Evidence of a change or restriction, outcome uncertain | Revoke access, stop transfer and keep the copy closed and intact pending verification. |
| Confirmed sign-out or switch to B before sending | Discard the queued extension. B never receives it. On a fresh download A still ends on March 10. |
| A accepted March 12 but the reply was lost before the switch | Discard the same local files. A’s fresh download includes March 12 once. |

Test a request already in flight separately. Local cancellation cannot establish whether A accepted it. Bind every request, including staged parts, to the intended account and history through acceptance. Stop scheduling retries on withdrawal. Deliver an old completion during B and again after returning to A. Neither session can use it to open a store, authorize a write or clear new work. Check A’s published history independently on return.

Verify [interrupted cleanup](02-local-contexts.md#discarding-an-accounts-local-copy) and [Where’s recording and extension boundaries](04-where.md#switching-icloud-accounts) across a restart. A notification alone cannot prove every intermediate transition. Test a switch while Where is closed, including a return to A before launch. Verify the current account before transfer. Record what the adapter can actually detect. Do not infer a destructive reset from a failed lookup.

For [automatic recording on return](04-where.md#should-recording-preferences-sync), establish how to recognize the same installation after discarding A’s local copy. Test keeping a backup-excluded installation identity separate from account data, session grants and the sync writer’s sequence. A fresh writer after losing its counter need not be a new installation. Verify the [container and user record](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityAccountID.swift#L3-L7), active history and matching installation before recovering its preference. A profile copied through backup must never prove ownership. Test a second installation with the same name and a delayed update from a retired identity.

Publish the preference only from its owning installation. Race an offline Off against a nickname edit from another device. Once both are published the rename and Off must survive in either order. An old client that has no preference field must be unable to erase or grant it. Verify the [compatibility declaration](02-local-contexts.md#adding-a-synced-field) before rollout.

Extend [CompatibilityLockout](../../Specifications/Where/CompatibilityLockout/README.md) and [CloudSyncKitCompaction](../../Specifications/Where/CloudSyncKitCompaction/README.md) with confirmed departure, uncertain identity, interrupted removal and fresh admission. Run `./tla-check CompatibilityLockout CloudSyncKitCompaction`. Require failures for deleting on timeout, accepting an old grant after A → B → A, routing A’s work to B and erasing an accepted save. Replay against the adapter before adoption. Existing results predate this exception. Include a matching return that starts GPS and require failures for starting before full admission or using another installation’s choice.

## When can a device edit offline?

For a returning installation, require a check-in when the time since `lastSuccessfulSyncAt` exceeds the configured retention interval. Check at launch and on resume. Enforce the same limit through commit. Keep the usual account, compatibility and recording checks. Only the service can confirm that the starting state has expired.

**A verified check-in can finish with uploads pending.** For the current account, generation, history and local copy, obtain a fresh [target revision](#one-publication-point-per-history). Verify every required commit through that target. Apply the valid results and retain any [fully verified unresolved conflicts](02-local-contexts.md#when-nobody-responds) durably with their fallback. Recheck that this session still owns the copy and its starting state remains supported. Reconcile local saves against [publication evidence](#which-commits-were-published) and verify that any remaining saves can still publish from their original starting state. A verified result of **no changes** counts too.

Compare the same check-in across restart with all other conditions satisfied. A missing part keeps the prior timestamp. A complete move whose dates still conflict can renew access once the evidence and fallback are durable. Keep the affected forecast pending or unavailable. The traveler should still be able to correct the conflict and save unrelated visits.

Reuse the [durable handoff](#hand-off-to-ordinary-sync). Record `lastSuccessfulSyncAt` with the reconciled state and resume position. Keep eligible unpublished saves and [their exact bytes](02-local-contexts.md#save-current-values-and-pending-work-together) queued for normal retry. For [live status and both waits](02-local-contexts.md#how-can-a-caller-follow-publication), count only queued saves without verified acceptance. Deferred cleanup of retry bytes cannot keep a confirmed ID pending. A check-in cannot acknowledge unpublished saves or extend their eligibility. Recheck support at publication.

A local save, launch, identity check or upload receipt alone cannot renew access. If the ordinary check-in cannot establish coverage and eligibility, keep the prior timestamp and queue. Revisit this choice before adding a separate verification request. Test a complete download with the evidence for an older queued save still missing.

Restart between receiving and applying changes. An incomplete check-in must leave the previous timestamp intact. Separately, replay a successful no-change callback after the deadline with the same account, copy and data. Keep the original completion time. Only a new successful sync can renew access.

**Open check for [Q-04](README.md#q-04).** Queue March 12 at revision 40, renew through 41 and save another change. Delay both uploads. Can support for 40 lapse while 41 is still supported? A fresh timestamp cannot authorize an expired upload. Loss of support for 40 alone cannot justify discarding the newer save or [letting it pass the older one](#can-a-gps-fix-publish-first). Before adopting renewal, show how ordinary retry and [expiry](#test-a-forced-resync) handle this order or exclude it. Preserve both saves while the outcome is uncertain.

Exercise the [access hook](02-local-contexts.md#check-access-before-editing) on otherwise authorized devices. These examples assume an illustrative six-month interval.

| Last activity | Decision |
| --- | --- |
| No edits for a year. Yesterday's sync completed with no changes. | Allow offline editing. |
| Last successful sync seven months ago. The traveler made local edits during the first five months. | Require a check-in. The edits did not restart the clock. Keep them queued while waiting. |
| The tablet has verified the phone’s edits and reconciled its own March 12 extension. Only the eligible upload is delayed. | Renew offline access. Keep March 12 pending until publication is confirmed. |
| Yesterday's sync succeeded. The service now confirms expiry after another device triggered compaction. | Require a [full resync](#test-a-forced-resync) despite the recent timestamp. |

Require verification if the timestamp is missing or unreliable. Reopen an older file with evidence from a newer sync. It must stay locked until checked. Test clock rollback, a session left open past the deadline and a suspended app waking after it. A successful sync can reopen the same copy. A local deadline alone can never authorize discarding queued work.

Repeat yesterday's sync with the tablet offline today. In one run the phone leaves the starting state usable. In another the phone crosses the commit limit and compaction retires that state. The tablet initially permits the same edit in both runs. On reconnect, require an ordinary retry in the first and verified replacement in the second. The owner accepts losing that unpublished edit in the second run.

Extend the [compaction model](../../Specifications/Where/CloudSyncKitCompaction/README.md) alongside the resync checks below. Track local sync age, actual remote expiry and durable save separately. Witness both runs, a verified no-change result and renewal with an eligible upload still pending. Require failures for renewing on a partial download, local edit or replayed callback, clearing an unpublished save on renewal, or permitting a save past the deadline after a startup-only check. Repeat these schedules against the adapter.

## Test a forced resync

A tablet that can no longer merge from its last synced state can discard its unpublished edits and start from a verified current copy. The service must establish that this starting state has expired for the same account and history. A failed fetch, missing receipt, account switch or newer checkpoint alone cannot establish that. Keep the queue during uncertain expiry. A [confirmed account departure](#when-the-icloud-account-changes) has its own cleanup rule. Never treat an incomplete download as a replacement.

While allowed to edit, the tablet [extends a trip from March 10 to March 12](README.md#when-a-device-must-start-fresh). It receives no reply. Replay these orders against a controllable transport. Check the tablet after [restart](02-local-contexts.md#replace-an-expired-copy) and compare a clean reader.

| Order | Required outcome |
| --- | --- |
| A checkpoint wins a race while the tablet can still merge. | Retry as needed. Apply March 12 once. Clearing the queue on checkpoint change still fails. |
| The tablet's starting state expires first. Deliver its delayed upload during the download and again after replacement. | Reject both attempts. The tablet can return to March 10. Its next save must work and survive a late callback. |
| The service accepted March 12 first. Drop the receipt, then expire the starting state. | The new copy includes March 12 exactly once. Discarding the local queue cannot undo the accepted edit. |

In the last case, start downloading March 10 **before** the service accepts March 12. Finish after expiry. Even if the service still has March 12, installing the old download would lose it on the tablet. Require the replacement to cover all changes accepted through expiry. Fetch missing changes or restart the download before installing it.

For the [discard callback](02-local-contexts.md#notify-the-app-about-discarded-saves), compare pending outer commit IDs with [verified publication evidence](#which-commits-were-published) through expiry, after delayed writes from the old copy can no longer publish. Only the second row discards an unpublished save. An interrupted replacement, ordinary checkpoint refresh, sign-out, account switch or development replacement must not emit this event.

Mix both outcomes in one forced resync. The service published the stay extension but the tablet lost the reply. A separate GPS save never published, even though all its parts reached staging. Keep both queued through restart. Complete replacement with a listener attached and require one summary for the GPS save alone. Repeat after the phone changes the departure back to March 10. The published extension must still be excluded from the summary. Finally, leave both saves unpublished. Expect one callback covering two outer saves, even after duplicate deliveries.

Also challenge [01’s assumption that a writer never reuses a sequence](experiment-results.md#when-a-lost-edit-matters). Restore local counter 4 after the original tablet already issued save 5. Complete a verified replacement before allowing a new save. Its identity must differ from the old 5, even if 5 never published. Replay the expired upload in the second case and the delayed receipt in the third. Neither can acknowledge, overwrite or establish coverage of the new save. Try a fresh writer identity when a restored copy cannot establish the next safe sequence.

**Repeat with the counter intact.** Suppose saves 1–4 published and expiry allowed replacement to discard save 5. A new save 6 in the same [writer sequence](#can-a-gps-fix-publish-first) would either wait forever for 5 or leave a hole. Try ending that sequence when the verified replacement retires the old queue. Start a fresh writer on the new copy. Keep the same [recording installation](#when-the-icloud-account-changes). Require the replacement’s first save to publish once, with 5 still absent. A delayed old reply cannot confirm it. An ordinary restart, upgrade or checkpoint refresh must never let a writer start over to bypass a rejected save.

The [01a model](../../Specifications/Where/CloudSyncKitCompaction/README.md#proposed-correspondence) treats every refresh as recoverable. Its verification is stale for these paths. Extend the PlusCal model before relying on expiry. Separate evidence of expiry, an upload already in flight, downloaded data and local replacement. Test a restart during replacement. Within a continuing generation, keep `PublishedSurvives` unconditional and check installed coverage separately. Require each pending edit to remain queued or covered unless the device [confirmed sign-out or a switch](#when-the-icloud-account-changes) for that copy or installed a verified replacement for that edit's copy after confirmed expiry or under the [development exception](#test-a-development-replacement). After expiry, reject late attempts from the expired copy.

Test [generation retirement](04-where.md#can-a-backup-preserve-a-merged-stay) separately. Delay an upload and its reply across a confirmed Replace. Neither can enter the new generation, remove a new pending edit or renew access. A retired outbox cannot be replayed as a new import.

Run `./tla-check CloudSyncKitCompaction CloudSyncKitCommitVisibility`. Require witnesses for all three orders and the first successful publication after discarding an expired save. Keep `ForgetQueue` as a failing ordinary refresh. Require failures for accepting an expired upload and installing an outdated download. Carry the traces into adapter tests. If the transport cannot reject stale uploads, leave [Q-04](README.md#q-04) open and keep the old recovery path.

### Test a development replacement

Model [the development exception](04-where.md#replacing-an-experimental-development-build) separately from expiry. The service can still accept writes from the old starting state. Before dropping the development queue, establish which in-flight uploads succeeded and prevent any abandoned upload from publishing later. If the result is uncertain, stay locked and retry. Test a lost reply and a delayed request on both sides of replacement.

Require [first sync and catch-up](#verify-the-first-download) for the same account and history. Accept an old upload after the required catch-up target was fixed but before installation. Require the replacement to include that accepted change or retry before switching copies. Unrelated later writes can still arrive through ordinary sync.

Simulate a compatible unknown field and an incompatible day-count rule. The latter must block even with a brand-new local store. No replacement can lower the minimum data version. Keep the ordinary queue invariant for shipped builds, unverified origins and compatible upgrades. Check that a discarded local change cannot reach a second device as a deletion.

## What the local experiment cannot settle

- **While offline.** [The account decision in #738](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md#q-01) permits local use on an established compatible installation when identity is unavailable and there is no evidence of a switch. CloudSyncKit adds a separate [history check](#when-can-a-device-edit-offline) for stores subject to expiry. This narrows the earlier proposal for indefinite offline writes and recording. It requires neither a network round trip on every launch nor a retention check for data that never syncs. A known switch still revokes access.
- **Through transfer.** Test account A → B → A, stale completions, process death, failed receipt withdrawal, a replaced file and queued GPS or restore work. For example, a stale access receipt could let the share extension append to the old store after the host has revoked access. Verify actual account ownership through commit. Keep reset and removal barriers effective. A cached identity cannot prove who is signed in.
- **On first sync.** A fresh tablet seeing only v6 cannot distinguish a complete account from a delayed v7 publication. Demonstrate a trustworthy initial read, a monotonic account requirement independent of device names and check-ins, and eligibility to advance it. Keep each payload inseparable from its minimum. Preserve unknown compatible changes on older clients.
- **On reconnect.** Show that older edits and deletes cannot destroy unseen incompatible data. Delayed required dependencies need recovery or an explicit unavailable result. Empty history and an incomplete download must remain distinguishable.

## Decisions and revisions

- December 19 · [Q-03](README.md#q-03) identifies the local SwiftData and CKSyncEngine candidate. The publication, receipt and checkpoint checks above are acceptance conditions for that candidate. Its feasibility remains open.
- December 21 · The owner chose [one manifest for every outer commit](#verify-the-published-manifest). Even a one-part save follows the same verification path. The [test world](#simulate-sync-across-devices) must allow both consumers and the library to interrupt that path.
- December 26 · [Two additional schedules](#can-a-complete-set-of-commits-still-stall) exposed a limit of the original replica. Compare them with the proposed transfer rules before relying on a complete download to produce a usable trip.
- December 27 · The owner separated [local persistence](README.md#q-12) from [transport](README.md#q-03). The December 19 pairing remains one option.
- December 27 · Check [the publication waits](#check-publication-while-recording-continues) chosen in [Q-15](README.md#q-15) against the existing record of published IDs.

## Refinement and resume point

**Next design review.** Bound the comparison around the smallest [one-stay failure](experiment-results.md#one-stay-and-a-clock-rollback), then the two-stay case. Define which observations would reject the candidate. Start with the ordinary merge path in the [injected world](#inject-the-connection-into-each-device). No adapter or live trial exists.

| Story and requirements | Evidence for refinement |
| --- | --- |
| US-01–02 · R-02–03, R-08 | Compare separate and batched delivery, hidden arrivals and linked moves. Reopen from a checkpoint alone. Inspect authors and decisions as well as dates. |
| US-01, US-03 · R-04–06 | Check missing publications, concurrent creation, renewal with a pending upload, a lost receipt, [replacement during download](#when-a-download-outlives-its-commit) and a confirmed account change. |
| US-03 · R-07, R-09–10 | Publish one verified baseline. Race an upgrade with recording. Replay the same edit on each side of the upgrade and a repair after a deliberate clear. |
| US-04 · R-11 | Test lost requests and lost replies separately. Exercise the public controls in a standalone consumer. Check requests and queues in the library suite. |

Compare [one published move with a lost reply](README.md#q-15) and [the same move rejected before publication](#can-a-gps-fix-publish-first). [Keep GPS running](#check-publication-while-recording-continues) in both cases. After a restart the move can look pending in either run. Recover the publication evidence. Clear the accepted save without resending it. Keep the rejected save pending until it can be published or an authorized retirement applies. Include [the tablet’s next edit and a whole-object update](#what-breaks-if-a-save-goes-ahead) with records delivered in reverse order.

Hold the [extension’s notification](README.md#q-17) and restart the host app with the shared evidence and a GPS fix queued. Redeliver both to a second device. It must show one evidence item and one fix even if the host never receives the original notification.

Force [one stored part](README.md#q-06) to exceed the request limit even when sent alone. Can the transport divide and reassemble its bytes while preserving the original manifest and retry bytes? Test a delayed original attempt and a lost final reply. Repeat with the checkpoint’s own list of parts.

Before automating [zone recovery](README.md#q-18), establish which reasons the adapter can verify. Once the policy is settled, extend the [handoff model](01a-compaction.md#verification-and-limits) to race an old upload with retirement and new setup. Run `./tla-check CloudSyncKitCompaction`. Require failures for importing an old trip into the new history and for treating an unexplained absence as permission to discard local work. Replay both orders through the adapter. The earlier checks do not cover zone loss.

Before choosing a transport, review [#738’s automated and live cases](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/02-protocol-evidence.md#automated-findings) and [its compatibility models](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/Specifications/README.md#compatibility-verification). Check handoff, checkpoints and publication with independent evidence. Extend the [bounded publication model](#what-can-change-without-a-new-batch) for the selected design. Challenge cleanup of shared parts before any destructive trial.

Before choosing the first shared format, resolve [Q-11](README.md#q-11). Reconnect an original client with a queued save after compaction has retired the transition event. Deliver a newer manifest before the current head. Can the client wait for verification, then request an update without decoding the manifest or publishing its save?

[Q-04](README.md#q-04) and [Q-06](README.md#q-06) block adoption. [Q-07](README.md#q-07) blocks choosing an attachment representation. Keep the smallest failing schedule if any comparison fails. Live work remains paused. If authorized later, start on a Development simulator before signed device trials.

[US-01–04 · R-02–11](README.md#requirements) · [X-01–04](README.md#exclusions)
