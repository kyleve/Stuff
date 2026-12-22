# CloudSyncKit for Where

**Review the proposed Swift API** · [Open the database](WhereDatabase.swift) and [follow a shared-day move from the model to Save and Undo](WhereModel.swift). Both examples live outside the build.

A traveler changes the destination of a stay on their iPhone. Their offline iPad still shows the old destination when they extend the trip. Both saves succeed. Today, choosing either complete stay can discard a deliberate edit.

WhereCore declares what changes mean and reads current values through a context. In the proposed design **CloudSyncKit** queues each [immutable outer commit](03-transport.md#send-one-outer-commit), exchanges it with other devices and merges the edits into indexed local values. [Verified checkpoints](#when-can-a-commit-tree-retire) can replace covered history. The app checks [access at startup](#before-the-first-edit) before offering an editor, even offline.

**[Phase 01 results](experiment-results.md)** · Independent field edits survived. Keeping just the winning revision gave the wrong answer in four of six clock orders. A linked move also needed the dates used to validate it. The [conflict policies](#q-02) and [nested commit rules](#q-06) came later. Their implementation and real delivery remain unverified.

**[Compaction check](01a-compaction.md#what-the-race-showed)** · Checking just before sending a replacement can lose a later save. The bounded candidate kept every required fact reachable by checking the revision at publication and keeping uncertain uploads. It predates [forced resync after expiry](#when-a-device-must-start-fresh). No production compaction or data removal is authorized.

**[What the checkpoint must remember](01b-equivalence.md#what-the-comparison-showed)** · The tablet's departure lost to a later edit. Its decision to keep March 1 still mattered. In one modeled stay, preserving those decisions separately let a fresh reader distinguish a retry from a new edit with the same date.

## What remains to settle

| Decision | Evidence still needed |
| --- | --- |
| [Q-09 · Public API](#q-09) | Walk through [registration and startup](WhereDatabase.swift) and [the editor](WhereModel.swift). Can an interrupted migration or a late task expose the wrong context? |
| [Q-06 · What a commit must retain](#q-06) | Verify [commit manifests](03-transport.md#verify-the-published-manifest) and [shared checkpoint parts](03-transport.md#reuse-unchanged-checkpoint-parts) through cleanup. Preserve [the revision behind an edit](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) and the [unchanged values carried with a save](02-local-contexts.md#what-travels-with-an-edit) across retries, split delivery and retirement. |
| [Q-04 · When a device can open history](#q-04) | Verify the [first download](03-transport.md#verify-the-first-download), [migrations of pending edits](03-transport.md#the-same-edit-on-either-side-of-an-upgrade), expiry and account changes across interrupted syncs and mixed app versions. |
| [Q-03 · Which transport to use](#q-03) | Establish whether the [local store and CloudKit candidate](03-transport.md#which-work-belongs-to-the-library) deliver those guarantees before adoption. |
| [Q-07 · Object storage for large files](#q-07) | Deferred until we model attachments. How should a commit identify the exact file version it references? |

Start [consumer tests](#q-08) with [one merge in both orders](04-where.md#test-a-merge-from-where). Check each reader against the expected trip. Two devices can agree after losing an edit. A [later Where export](04-where.md#what-a-later-export-can-tell-us) can supply realistic starting data for the same comparison. The design work needs no personal data.

For the [first transition](04-where.md#start-one-history-from-one-verified-export), reconcile the phones and verify one final export. Use it once to start a fresh history. Every other phone downloads that history. An offline edit on a different phone must be accounted for before taking the snapshot.

## What should survive a save?

Illustrative replay with the same starting stay, exact dates and two independent edits. The region and departure are the only fields shown.

| State | Region | Departure |
| --- | --- | --- |
| Both editors open | France | March 10 |
| Phone changes the region | **Spain** | March 10 |
| Tablet extends the trip | France | **March 12** |
| If the tablet’s whole revision wins today | France | **March 12** |
| Required result on both devices | **Spain** | **March 12** |

For ordinary mutable objects [one authored version wins](02-local-contexts.md#which-changes-compete). To-many relationships merge their additions and removals independently. **WhereCore opts `PlannedStay` into field merging** because either whole stay would lose a deliberate edit. Compare the final draft with what the person saw. Replay the intended edits in either order, including on a fresh installation. Both devices must show Spain through March 12 with each edit’s original author.

## What survives many saves?

**Read current objects locally. Sync each outer commit as a unit.** When a traveler saves a destination change and a linked date move in one editor, CloudSyncKit updates the local values and queues one [immutable commit tree](02-local-contexts.md#what-the-commit-tree-preserves) in the same transaction. The receiving device validates and applies the surviving changes together.

[Each outer commit travels as one immutable document](03-transport.md#send-one-outer-commit). Its [manifest](03-transport.md#verify-the-published-manifest) lists one part for a small document and several for a large one. The receiver verifies both sizes the same way. A stay’s synced data lives in those documents and checkpoints. There is no separate CloudKit record for the stay.

The commit defines which changes belong together. The model defines which values win together. For a stay, [field and group policies](02-local-contexts.md#one-policy-interface) prevent a later destination edit from overriding a departure the author left untouched.

Illustrative offline edits to the same stay. Both devices start in France through March 10. Times are UTC on the same day.

| Save | Destination edited | Departure edited |
| --- | --- | --- |
| Phone at 09:00 | Spain | — |
| Phone at 10:00 | Italy | March 12 |
| Tablet at 10:30 | — | March 14 |
| Phone at 11:00 | Portugal | — |
| Current values after combining the phone's saves | **Portugal · 11:00** | **March 12 · 10:00** |
| Required result on both | **Portugal · phone** | **March 14 · tablet** |

The phone can send its three commits in one batch. Each keeps its identity, tree and original edit times. Giving the entire batch an 11:00 timestamp would erase the tablet’s edit. A receiver may skip displaying intermediate states. Splitting a large commit across records still gives it only one publication boundary.

Try one local store with three kinds of data.

| Data | How long it matters |
| --- | --- |
| Current values, field revisions and eligible alternatives | Keep the [hidden March 9 arrival](02-local-contexts.md#when-a-hidden-arrival-can-return) while it can still affect the result. Editing a destination 100,000 times should not require reading 100,000 prior values. |
| Published commit trees, pending exports and partial imports | [Retire whole trees](#when-can-a-commit-tree-retire) once their effects are covered. Retain pending work through ordinary refreshes and retries. A late acknowledgement cannot retire newer work. |
| Tombstones, ownership and compatibility evidence | Keep as long as an old writer or returning installation could still need them. A drained queue alone proves nothing about that. |

This revises the December 19 plan to transfer mutable objects. The [original proposal](https://github.com/kyleve/Stuff/blob/2de4d09d7ada59c5f65f6f866818ac213f4397a4/Plans/2026-12-18-mr-sync/README.md) paired immutable commits with a separate rebuilt view. Test keeping indexed objects and commits in one local store in [02](02-local-contexts.md#save-current-values-and-pending-work-together). CloudSyncKit handles replay. Where has no general requirement to browse past edits or retain every commit permanently.

### When can a commit tree retire?

Suppose a traveler imports 10,000 stays in one outer save. Over time, later saves replace the original values of 9,999 stays. The last stay still uses its original dates. Keeping those dates forever need not mean keeping the entire import forever.

**Keep the whole tree until a verified, published checkpoint can take its place.** Keep the original commit and every child unchanged, even when a newer value wins. Once the checkpoint preserves all surviving effects and no supported operation needs the old structure, retire the whole tree together. The untouched stay keeps its original revisions, authors and times.

A fresh reader can then use the checkpoint without rebuilding the old editor sessions. Test [what the replacement must preserve](03-transport.md#retire-a-whole-commit-tree) before choosing a format. Avoid pruning individual branches unless [measurements](02-local-contexts.md#one-stay-still-uses-the-import) show a reason to reconsider.

Each [checkpoint manifest](03-transport.md#reuse-unchanged-checkpoint-parts) lists all its parts directly. Extending a stay can reuse years of unchanged GPS samples without uploading them again. A new tablet still fetches those samples. It can rebuild the checkpoint even after the previous manifest is gone.

Remember [which outer commits were published](03-transport.md#which-commits-were-published) for as long as the history exists. Even after the import is retired and the original phone’s copy has expired, a checkpoint covering that import must still identify it as published.

A tablet can [recover a partial download](03-transport.md#when-a-download-outlives-its-commit) from the checkpoint that replaced the missing data. The phone can retire a covered tree without tracking who is downloading it. Eligible unpublished edits survive this refresh.

### How often would compaction run?

There is no production schedule yet. The [proposed triggers](#q-06) are the age of retained history and the number of distinct published outer commits still retained across the store. Either can prompt an attempt. A bundled import counts once. Retries, child commits and individual parts add nothing. Keep the lifetime record of published IDs separate from this count so retiring a tree can bring the count down.

For illustration, start with empty history and compare 50,000 commits with 180 days of history. At one published save per hour, only 4,320 accumulate in 180 days. At one every five minutes, the count reaches 50,000 in about 174 days. These are examples of reaching the first threshold. Where’s [location updates](../../Apple/Apps/Where/WhereCore/Sources/Location/CoreLocationSource.swift#L46-L56) depend on activity. We have no measured rate of CloudSyncKit commits.

Later attempts depend on how much history each pass can retire. Dropping from 50,000 retained trees to 49,999 would leave room for just one more save. Try retiring eligible trees in batches. Measure the resulting intervals and the cost of replacement downloads before choosing a schedule or a target. The [bounded model](01a-compaction.md#verification-and-limits) starts after a trigger and checks safety.

## When a device must start fresh

When the service can no longer merge from a device's last synced state, that device must start fresh. CloudSyncKit can discard its pending changes intended for sync when installing a verified current copy for the same account and history. These edits could have been saved while the device was still allowed to write. The [local field proposal](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) preserves saved preferences on matching objects.

Take the [same trip](#what-should-survive-a-save). The phone has published Spain. The tablet has saved March 12 locally and has no receipt.

| What happened to the tablet's edit? | Result after reconnecting |
| --- | --- |
| Its starting state is still supported. Another writer got there first. | Retry the edit. Both devices show **Spain through March 12**. |
| Its starting state expired before the edit was published. The tablet must start fresh. | The tablet can discard its edit and show **Spain through March 10**. |
| The edit was published before expiry but the reply was lost. | The replacement includes that edit. Both devices show **Spain through March 12**. |

Only the middle row triggers the [optional discard callback](02-local-contexts.md#notify-the-app-about-discarded-saves). CloudSyncKit can tell Where that it discarded one unpublished stay save. Where decides whether to tell the traveler.

A newer checkpoint, a timeout or the device's clock cannot establish expiry. [Q-04](#q-04) still needs a trustworthy way to tell which starting states the service supports. [Q-06](#q-06) records the retention decision.

**Development exception.** Returning from an unshipped build can leave Where Dev with a [local model it cannot open](04-where.md#replacing-an-experimental-development-build). Even a recent copy can be replaced from the same verified cloud history, losing its unpublished edits. The owner handles any cleanup of incompatible Development test data manually. Local recovery never erases cloud data.

## Leaving an iCloud account

**Confirmed sign-out or switching accounts discards that account’s local copy, including unpublished edits.** Signing back in starts with a fresh download. A trip saved only on this phone can disappear. A trip already published to iCloud returns even if the phone missed the reply. [Keep the queue](03-transport.md#when-the-icloud-account-changes) when the phone simply cannot verify identity.

[Where stops recording and withdraws access](04-where.md#switching-icloud-accounts) before cleanup. An old editor stays invalid even if the same traveler signs back in. When the same installation signs back in to the same account, [resume automatic recording](04-where.md#should-recording-preferences-sync) from its verified On preference after fresh admission if it still has Always permission and remains eligible. A new installation must confirm its own choice.

## When a new device can open Where

A traveler replaces a phone. The trips arrive first. Ontario and the other phone's recent recording activity are still downloading. The calendar might look convincing, yet Where could ask the traveler to choose regions again and suggest enabling recording on a second phone.

Wait for [the complete first sync](03-transport.md#verify-the-first-download) before making any of those decisions. Show progress and offer Retry if the download stalls.

Any [authorized, compatible device](04-where.md#can-a-device-initialize-without-recording) can create a synced history online, even with recording off. WhereCore supplies the [Account and its required children](02-local-contexts.md#who-owns-a-stay). CloudSyncKit publishes that tree, the history ID and the creator’s [declared data version](03-transport.md#which-data-version-starts-a-history) as [one atomic first commit](03-transport.md#publish-the-first-account-tree). If two devices race, the loser joins the winning history. A client below the winning minimum must update its app. A client requiring a higher version follows the [shared upgrade rules](#upgrading-an-existing-history).

A planned import supplies the tree inside its approved baseline. An offline first launch offers Retry. Local-only stores and [ordinary offline use](#before-the-first-edit) of a verified copy keep their existing rules.

Use [one shared publication point per history](03-transport.md#one-publication-point-per-history) so a reader can identify every batch it still needs. If the tablet sees publication 42 before 41, it still needs to account for 41.

Once all the initially known commits are complete, [check again](03-transport.md#when-to-stop-catching-up) and catch up through that point. If this takes a while, CloudSyncKit can try a few more passes before opening Where. Limit that extra wait so a phone recording continuously cannot keep the new device locked. Open on the latest complete, verified copy and let [ordinary sync](02-local-contexts.md#observe-a-result-across-types) continue from there.

If both devices finish that check before either saves a region, they can make [independent initial selections](04-where.md#when-two-devices-choose-regions). The phone picks Ontario and the tablet picks Québec. After sync, both display both regions.

## Upgrading an existing history

A phone records on v6 and a tablet installs v7. The tablet must never silently raise the shared minimum just because the app updated. [WhereCore’s policy](04-where.md#when-can-a-tablet-upgrade-an-existing-history) permits automatic upgrades only on eligible recording devices. Any authorized device that supports the upgrade can also ask the traveler to confirm, even if no device records. Warn that older devices will require an update and may stop recording in the meantime.

If the traveler [waits for another device](04-where.md#waiting-for-another-device), the tablet stays locked. Even a read-only report could give the wrong day count. The phone can keep recording under v6. Even if the tablet [becomes eligible to record](04-where.md#when-the-tablet-becomes-eligible-to-record), it keeps waiting across restarts. The traveler can confirm the upgrade later or let another device do it. Compatible changes such as adding a stay color keep the same data version and skip this choice.

## Migrating a stay across versions

Suppose a new Where model represents a same-day stay as a day visit. A phone saves March 10 in Ontario while offline. The traveler should see the same visit whether the save reaches iCloud [just before or just after the upgrade](03-transport.md#the-same-edit-on-either-side-of-an-upgrade).

WhereCore declares each transition using [ordinary domain objects in a migration context](02-local-contexts.md#migrate-ordinary-domain-objects). CloudSyncKit runs the steps, validates the result and handles recovery. Expect a conversion for every supported case. [CI should catch missing paths](04-where.md#check-migrations-before-merge). Every migration [declares how to handle conversion failures](02-local-contexts.md#how-a-migration-handles-failure). It can stop or quarantine the input for later repair. Quarantine allows an upgrade only if the full result, including the fallback, is valid. Only a [later declared migration](02-local-contexts.md#when-a-quarantined-value-can-return) may recover a quarantined value. Preserve intervening edits, including a deliberate clear that leaves the same text on screen.

**[Migrate on each device](03-transport.md#one-upgrade-independent-local-migrations).** One authorized upgrade tells all devices which transition applies. The phone and tablet independently turn the same stay into the same visit. Neither uploads a new edit for that conversion. A later checkpoint includes the visit, so a new phone can start from it.

**[Validate before publishing](03-transport.md#validate-the-history-before-publishing).** The initiating device must first migrate the complete shared history privately and validate the result. If the service accepts another stay from the phone in the meantime, the tablet must include it and revalidate before it can raise the shared minimum. Only after verifying acceptance can the tablet install the result. If validation fails before publication, this attempt leaves the older phone’s requirements unchanged.

If a phone keeps uploading GPS samples, [retry with backoff](03-transport.md#when-recording-keeps-changing-the-history) and [reuse unaffected validation work](02-local-contexts.md#what-can-a-retry-reuse). Bound each round of attempts. The upgrade may have to wait if another write wins every time. Other devices can keep publishing.

## Before the first edit

A traveler opens a tablet and wants to extend the trip to March 12. The last edit might have been a year ago even though the tablet synced this morning. Or the traveler might have edited the trip yesterday without syncing for months.

CloudSyncKit uses [the last successful sync](03-transport.md#when-can-a-device-edit-offline) for this copy to decide when to check in. A verified check-in counts even if nothing changed or a reconciled, eligible upload is still pending. A local save leaves `lastSuccessfulSyncAt` unchanged. Consumers must honor [the access decision](02-local-contexts.md#check-access-before-editing) at launch and on resume. A recent sync permits ordinary offline editing subject to the usual access checks.

If the time since that sync exceeds the configured retention interval, [Where shows a lock screen with Retry](04-where.md#use-the-existing-launch-gate) until the tablet checks in. History stays hidden, recording pauses and the queue stays intact. A successful sync can restore access to the same copy. If the service confirms expiry, finish [installing a verified replacement](03-transport.md#test-a-forced-resync) before offering the editor. The traveler can then save March 12 against the current trip.

**Accepted risk.** The phone could push the database past its commit limit just after the tablet synced. The tablet can still edit offline. If compaction has made its starting state unusable, a forced resync can discard that new unpublished edit. CloudSyncKit promises no minimum time during which a device can still merge.

## Review focus

- [Opening the store](02-local-contexts.md#check-access-before-editing) What happens to two callers waiting for a migration when the tablet needs an upgrade decision? Setup must wait for the verified copy.
- [The current context](02-local-contexts.md#which-context-does-a-model-method-use) Which context does the preview see, and what prevents a late callback from editing the parent after the sheet closes?

- [Where’s model and editor](#what-crosses-the-boundary) Which two dates are protected, which four windows are checked and what does Undo leave in the editor? A mistaken declaration could split a confirmed move.

- [Late GPS samples](03-transport.md#how-to-group-checkpoint-data) Why might adding one sample from each of three months replace just one part? Can a reader restore the same trips when another device chooses a different part size?
- [Two checkpoints sharing GPS history](03-transport.md#reuse-unchanged-checkpoint-parts) Can a new tablet restore B after cleanup removes A’s manifest? Which parts must survive a lost publication reply?
- [Discarded saves](03-transport.md#test-a-forced-resync) How can the callback exclude a published stay edit when its receipt is missing and the calendar has returned to March 10?
- [Two of three parts](03-transport.md#when-a-download-outlives-its-commit) How does a returning tablet distinguish a delayed part from a retired commit without losing a local edit?
- [One part has arrived](03-transport.md#check-one-part-and-several-parts) If it contains the entire save, what keeps the calendar unchanged until the published manifest arrives?
- [Two devices agree on the wrong trip](04-where.md#test-a-merge-from-where) Would the test catch a change from field merging to whole-object selection?
- [A new checkpoint at 40](03-transport.md#a-race-the-library-must-catch) Would the test catch a tablet that omitted the expected head revision from its write?
- [A phone waiting for confirmation](03-transport.md#simulate-sync-across-devices) How could a test assertion hide a missed update on the tablet?
- [Sign-out during an upload](03-transport.md#when-the-icloud-account-changes) Which trip returns on A, and why can B never receive it?
- [Turning recording off offline](04-where.md#should-recording-preferences-sync) Why can signing back in resume recording while a forced resync without sign-out keeps it off?
- [A missing stay before a GPS sample](03-transport.md#which-commits-were-published) How does the phone distinguish a gap in publication from an incomplete download after a lost reply?
- [Clearing a nickname](04-where.md#what-does-clearing-a-nickname-save) Where shows “iPhone” both before and after a clear. How does the repair distinguish a deliberate reset from an untouched fallback after compaction?
- [A busy recording phone](03-transport.md#when-recording-keeps-changing-the-history) What can the tablet reuse if a batch of GPS samples also changes the stay it just converted?
- [An upgrade racing a save](03-transport.md#validate-the-history-before-publishing) What prevents the tablet from activating v7 after validating batch 40 when the phone’s new stay in 41 cannot migrate?
- [One upgrade, two checkpoints](03-transport.md#one-upgrade-independent-local-migrations) Both checkpoints cover batch 40. How does a new phone tell whether it still needs to convert the March 10 stay?
- [A queued stay crossing an upgrade](03-transport.md#the-same-edit-on-either-side-of-an-upgrade) Can a lost upload receipt produce two March 10 visits when the phone runs the migration?
- [Restoring location permission](04-where.md#when-the-tablet-becomes-eligible-to-record) Can a background launch upgrade the account and interrupt the phone after the traveler chose Wait on the tablet?
- [Waiting for an upgrade](03-transport.md#verify-the-upgrade-before-reopening) The tablet synced this morning. What stops a v6 receipt from opening a v7 report with the wrong day count after an offline restart?
- [One atomic first commit](03-transport.md#publish-the-first-account-tree) If the phone stops during creation, how does the tablet distinguish an unpublished draft from a published tree that is still downloading?
- [Starting data version](03-transport.md#which-data-version-starts-a-history) If a v6 phone and a v7 tablet race to create the history, why can a lost reply never change the winning requirement?
- [Upgrade an existing history](04-where.md#when-can-a-tablet-upgrade-an-existing-history) How can a tablet upgrade when no device records, without silently interrupting an older phone when one does?
- [First region selections](04-where.md#when-two-devices-choose-regions) Why can Ontario invalidate a draft but never erase a separately committed Québec selection?
- [Establish an empty history](03-transport.md#establish-an-empty-history) What stops a delayed setup request from creating an empty history while another phone imports the traveler’s trips?
- [One publication point per history](03-transport.md#one-publication-point-per-history) Can a tablet tell whether its save succeeded after losing the reply and finding a newer checkpoint? Retrying blindly could publish the same edit twice.
- [One action for both dates](02-local-contexts.md#when-to-use-one-action) Why should entering arrival first give the same committed edit even though the draft briefly has reversed dates?
- [One save, two shared days](02-local-contexts.md#one-save-two-shared-days) Why can the traveler leave a gap before the middle stay while an offline change after it still needs resolution?
- [Which fields does the action link?](02-local-contexts.md#which-fields-does-the-action-link) How could correcting a note accidentally split two stays if the library guessed from the fields written?
- [Two additions at 08:30](02-local-contexts.md#does-france-stay-a-favorite) Why can just one of them restore France after a 09:00 removal?
- [One list, two offline edits](02-local-contexts.md#which-changes-compete) Why can the title revert to Trips while France stays off the list?
- [The tablet loses March 13](02-local-contexts.md#what-if-the-tablet-loses-the-date) Why can the same March 14 arrival leave a gap in only one history? Should the same principle apply to [replacing GPS](02-local-contexts.md#what-does-the-decision-apply-to)?
- [Two sheets, one version vector](02-local-contexts.md#what-each-revision-tells-us) How can the reader tell the second sheet used the first sheet’s March 1 arrival when both traveled in the same save?
- [Who owns a stay?](02-local-contexts.md#who-owns-a-stay) How can two phones add stays without racing to rewrite the same account or collection?
- [The same March 12 / 13 dates](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) Why can the second stay change independently in only one of the two histories?
- [Four dates, two edits](02-local-contexts.md#what-travels-with-an-edit) Why can the reader check a move against March 1 while keeping the tablet’s independent March 5 arrival?
- [One save in several pieces](03-transport.md#send-one-outer-commit) What prevents a duplicated part or an unpublished save from moving the calendar?
- [One untouched stay](#when-can-a-commit-tree-retire) How can the last stay keep its original author after the entire import tree retires?
- [The same extension after compaction](01b-equivalence.md#compare-the-same-future) Can both phones show 1–8 now yet disagree about who supplied the arrival after the next save?
- [Extending a stay](02-local-contexts.md#when-a-hidden-arrival-can-return) Why does saving March 12 on the tablet settle the known conflict while changing the destination leaves it open?
- [Two deliveries of March 9](03-transport.md#two-deliveries-of-march-9) Why does the same phone edit change one saved range but leave the other intact?
- [One verified export](04-where.md#start-one-history-from-one-verified-export) How do we keep a pending March 12 edit on another phone from being left behind when the export is taken?
- [Adding a synced field](02-local-contexts.md#adding-a-synced-field) What makes a display color safe for older readers to ignore when a day-count exclusion changes the answer they show?
- [Three changes to a stay](04-where.md#when-to-freeze-the-model) Why does reverting a color field leave two entries in model history without requiring a data upgrade?
- [Ontario arrives during setup](03-transport.md#when-to-stop-catching-up) Why must Where wait for the region in 41 when the GPS sample in 42 can arrive after opening?
- [A replacement phone](04-where.md#use-the-existing-launch-gate) Why wait for old GPS samples even if both stays and the region choices have arrived?
- [Returning with a pending upload](04-where.md#returning-to-an-existing-copy) Why can the tablet open with its March 12 edit queued but stay locked if it lacks part of the phone’s edit?
- [Three returns from offline use](#when-a-device-must-start-fresh) When may March 12 disappear, and why can't the tablet decide from its missing receipt?
- [A lost checkpoint reply](01a-compaction.md#candidate-to-challenge) What keeps a retry from deleting data that a newer publication still needs?
- [Three actions with identical dates](02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates) Which one should change the tablet's calendar, and whose revisions should survive?
- [An unanswered conflict](02-local-contexts.md#when-nobody-responds) Can a traveler keep recording visits for months and resolve a linked trip later without losing either change?
- [Three requests involving March 9–8](02-local-contexts.md#when-to-validate) Why does rejecting a proposed combination during a merge sometimes leave the failure policy unused?
- [One undo step or two](02-local-contexts.md#rolling-back-a-child) How can two editors showing March 1–8 have different results on the first undo without changing the calendar?
- [What did the traveler delete?](02-local-contexts.md#what-did-the-traveler-delete) Can the reader distinguish an explicit deletion from a change to membership, even after a retry?
- [Two date conflicts](02-local-contexts.md#which-dates-should-survive) Can a clean reader recover the pair that the later author validated while keeping an independent region change?
- [A valid trip that stalls](experiment-results.md#why-a-valid-save-can-get-stuck) Can each reader discover every date it needs to validate a move after an intermediate date disappears?
- [Clock rollback](experiment-results.md#when-a-lost-edit-matters) Which competing values can be discarded safely before the next writer reconnects?
- [Three saves, one upload](#what-survives-many-saves) Could combining edits accidentally advance the timestamp of the departure edit and erase the tablet's change?
- [Two linked moves](01-replay.md#which-states-can-a-reader-see) Can the calendar reach the latest complete pair without waiting for superseded records?
- [Revision cost](experiment-results.md#revision-cost) How much of the per-object overhead will remain once a real store replaces JSON?
- [CloudKit delivery](03-transport.md#what-must-the-receiver-know) What evidence keeps the receiving device from displaying half a move?

## Planning checkpoint

December 18, 2026 · [STU-391](https://linear.app/kve/issue/STU-391) · source [55705daee](https://github.com/kyleve/Stuff/tree/55705daeef3f99daa0ee53739a52822175c750e4). The owner requested a plan and separate roadmap and limited the first version to Where. Planning only. No library, app change, iCloud trial or release requested.

December 19 · revised [#754](https://github.com/kyleve/Stuff/pull/754) at the owner's request after the transport and storage discussion. Reviewed the [local experiment](01-replay.md), three outlines and roadmap. The owner chose [CloudSyncKit](#q-01) as the module name. The revised plan review covered 01 for execution. [Domain conflicts](#q-02), [transport](#q-03), [first sync](#q-04) and [complete delivery](#q-06) still need evidence before adoption.

December 19 · the owner requested execution of **01 only**. The primary agent integrated the [local experiment](01-replay.md#progress-and-resume-point), the reviewers' model and cost fixtures, and the [results](experiment-results.md) on `plan/mr-sync` in the current Stuff worktree. [#754](https://github.com/kyleve/Stuff/pull/754) carries the plan and experiment. The experiment left [two unresolved conflicts](experiment-results.md#two-unresolved-outcomes) and [delivery evidence](#q-06) for discussion. No later phase, production change or live trial was requested.

December 20 · the owner agreed to first-class merge policies and composition under [Q-02](#q-02). Updated the design, outlines and roadmap for #754. [02](02-local-contexts.md#what-must-hold-across-retries) and [03](03-transport.md#compare-the-same-outcomes) still need to establish that new readers and later edits can recover the intended result. Phase 01 is complete. No further execution requested.

December 20 · integrated the owner's distinction between explicit deletion and conditional removal into [Q-02](#q-02), the outlines and the roadmap on #754. This left [what evidence must survive compaction](#q-06) for discussion. The completed experiment is unchanged. Further execution awaits a request.

December 20 · the owner chose first-class nested commits under [Q-06](#q-06). Updated outlines 02–04 and the roadmap on #754. This left dependent edits, physical storage and compaction open.

December 20 · the owner requires validation on every commit and wants to defer automatic dependency tracking. Updated [Q-06](#q-06), outlines 02–04 and the roadmap on #754. This left the response to a failed rollback open.

December 20 · the owner requires an explicit failure policy for every validator. Updated [Q-06](#q-06) and outlines 02–04 on #754. The choice of recovery interaction remains open.

December 20 · the owner chose to derive resolution issues from the underlying changes. Updated [Q-06](#q-06) and outlines 02–04 on #754. This left the meaning of choosing the displayed dates open.

December 20 · the owner confirmed that [keeping the displayed dates](02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates) is a deliberate resolution. Updated [Q-06](#q-06) and outlines 02–04 on #754. The [delivery checks](03-transport.md#recover-without-syncing-an-issue) remain proposed.

December 20 · the owner requested TLA+ and PlusCal reasoning about who can compact history and how to avoid data loss. Reviewed [01a](01a-compaction.md), a bounded [Q-06](#q-06) follow-up to the completed experiment on #754. The primary agent owns modeling and reporting in this worktree on `plan/mr-sync`. Checked the [bounded candidate and controls](01a-compaction.md#progress-and-resume-point). Reviewed the traces and added transport checks. Published the model on #754. Next establish whether the proposed publication and recovery boundaries can be implemented in [03](03-transport.md#check-checkpoint-publication). No production work, live sync trial or deletion requested.

December 20 · the owner permits discarding unpublished edits on [forced resync after expiry](#when-a-device-must-start-fresh). Revised and reviewed [Q-06](#q-06), the adoption outlines and roadmap on #754. [03](03-transport.md#test-a-forced-resync) owns the next model check. Further execution awaits a request. No production change or deletion requested.

December 20 · the owner requested a startup hook and chose a lock screen with Retry. Reviewed [Q-04](#q-04), [Q-06](#q-06) and outlines 02–04 on #754 against the existing offline policy and Where's launch gate. This left the effect of count-triggered compaction on offline access open.

December 20 · the owner chose [time since the last successful sync](#before-the-first-edit) and accepted early expiry after count-triggered compaction. Reviewed Q-04, Q-06 and outlines 02–04 on #754. [03](03-transport.md#when-can-a-device-edit-offline) owns verification of sync completion and both reconnect outcomes. No further execution requested.

December 20 · the owner chose [newest-first undo](#q-06) for pending commits. Reviewed outlines 02–04 and the roadmap on #754. [02](02-local-contexts.md#rolling-back-a-child) owns the undo checks. Evidence for complete delivery and compaction remains open. No implementation requested.

December 20 · the owner chose [a complete first sync](#when-a-new-device-can-open-where) before opening Where. Reviewed [Q-04](#q-04) and outlines 02–04 on #754. Proof of completeness remains open in 03. No implementation requested.

December 20 · the owner agreed to [catch up after the initial download](#q-04) and suggested bounded extra passes when that takes a while. Reviewed outlines 02–04 on #754. [03](03-transport.md#when-to-stop-catching-up) owns the comparison and proof of handoff. No implementation requested.

December 20 · the owner proposed a versioned model bundle checked by CI and favored freezing changes on merge to `main`. Reviewed [Q-04](#q-04) and outlines 02–04 on #754. That raised the question of [pre-merge distribution](04-where.md#when-to-freeze-the-model). No tooling or release changes requested.

December 20 · the owner chose [a fresh download for unsupported development copies](#q-04). Reviewed outlines 02–04 on #754. That left handling incompatible experimental writes open.

December 20 · the owner confirmed [manual cleanup for Development](04-where.md#replacing-an-experimental-development-build). Reviewed Q-04 and outline 04 on #754. No per-PR isolation work remains. No implementation or data removal requested.

December 20 · the owner requested continued design work before any more implementation. The owner chose [explicit field compatibility](02-local-contexts.md#adding-a-synced-field) and [one verified export](04-where.md#start-one-history-from-one-verified-export) to start the first history. Reviewed 02–04 on #754. [Remaining evidence](#what-remains-to-settle) includes mixed-version behavior, commit coverage and transport checks. No export, live trial or implementation is requested now.

December 21 · the earlier [reconsideration proposal](https://github.com/kyleve/Stuff/blob/bbafb6d26df69cfcc04c949d454521fd8178c4df/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return) prompted the owner to revisit the surprise of a departure change moving arrival. The owner chose to [accept the displayed range on a date edit](#q-02). Revised 02–04 on #754. Next compare which evidence survives [checkpoint replacement](03-transport.md#two-deliveries-of-march-9) under [Q-06](#q-06). Design only. Further execution awaits a request.

December 21 · the owner requested [01b](01b-equivalence.md), a bounded PlusCal comparison of compacted and full histories. The primary agent published the [verified model](https://github.com/kyleve/Stuff/tree/33d1b5c96eb1ef6e5b5ba820380f321f4f25e182/Where/Specifications/CloudSyncKitEquivalence) at `33d1b5c96` on `plan/mr-sync` for [#754](https://github.com/kyleve/Stuff/pull/754). All 17 cases matched the reviewed plan at `9a30bc979`. 01b is complete. See the [result and next discussion](01b-equivalence.md#progress-and-resume-point). No library, production or live sync work authorized.

December 21 · the owner chose [whole-tree retention](#when-can-a-commit-tree-retire) after 01b. Revised outlines 02 and 03 and the [roadmap](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-can-we-safely-forget) on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss how a receiver checks [complete delivery](#q-06). Design only.

December 21 · the owner chose the immutable outer commit as the [unit of synchronization](#q-05). Revised outlines 02–04 and the roadmap on [#754](https://github.com/kyleve/Stuff/pull/754). Continue [Q-06](#q-06) with validation inputs. Design only. No further implementation or live sync requested.

December 21 · the owner chose [inline validation inputs](#q-06). Revised outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Continue design discussion around validation across multiple objects. No new implementation or live sync requested.

December 21 · the owner wants the [declaration](02-local-contexts.md#declaring-a-linked-move) to include the required behavior and validation. Revised outlines 02 and 03 on [#754](https://github.com/kyleve/Stuff/pull/754). Paused on the API design.

December 21 · recorded [Q-07](#q-07) for later at the owner’s request. The [declaration API](#q-06) remains open.

December 21 · the owner chose [ordinary account lookup and persisted ownership](#q-01) and [validated actions](#q-06). Revised outlines 02–04 and the roadmap on [#754](https://github.com/kyleve/Stuff/pull/754). The exact Swift API and how a later choice supersedes a linked action remained open at that point. Design only.

December 21 · the owner chose [automatic supersession based on the edited revision](#q-06). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). The next check is whether retries and compaction preserve that distinction.

December 21 · the owner agreed to [three levels of revision and a shared vector](#q-06) for the design in 02–04. Next consider which decisions must survive a losing edit. Design only. No further experiment or implementation requested.

December 21 · the owner provisionally accepted [12 / 14 for the linked move](#q-06) and questioned generalizing that decision. Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss how declarations describe what a decision applies to. Design only.

December 21 · the owner chose [whole-object selection, opt-in field merging and independent to-many membership](#q-02). Updated outlines 02–04 and the roadmap on [#754](https://github.com/kyleve/Stuff/pull/754). [Version the effective rules](#q-04). Next discuss concurrent changes to one link. Design only.

December 21 · the owner chose [last write wins for concurrent edits to the same membership](#q-02). Updated outlines 02 and 03 on [#754](https://github.com/kyleve/Stuff/pull/754). Continue the [Q-06 design discussion](#q-06) before implementation.

December 21 · the owner chose [explicit declarations for linked fields](#q-06). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). The result when a linked edit loses remains provisional. Continue design discussion before implementation.

December 21 · the owner confirmed [one save with two independent links](#q-06). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). The next decision settles the action structure. Design only.

December 21 · the owner chose [one action with two declared links](#q-06) for the three-stay edit. Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Verify both input orders and both delivery orders when the experiments resume. Design only.

December 21 · the owner accepted [one publication point per history](#q-04) for the expected four or five devices. Updated outlines 03 and 04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss how to distinguish a verified empty history from an incomplete first sync. Design only.

December 21 · the owner accepted [a one-time online requirement for creating a synced history](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss concurrent setup choices after both devices verify the same empty history. Design only.

December 21 · the owner chose [one initial Account tree and both saved region choices](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss whether a device with recording off can finish interrupted initialization. Design only.

December 21 · the owner approved [initialization by any authorized, compatible device](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss how to choose the initial minimum data version for a fresh history. Design only.

December 21 · the owner chose [the creator’s declared data version](#q-04) for new histories. Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss upgrade authority when an app update interrupts initialization. Design only.

December 21 · the owner confirmed [atomic initialization](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss authority to upgrade an existing history when no device records. Design only.

December 21 · the owner approved [automatic and explicitly confirmed upgrade paths](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss what a newer app can do while the shared history stays on the older version. Design only.

December 21 · the owner chose to [keep the newer device locked while waiting](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss whether choosing Wait still applies if the same device becomes eligible to upgrade automatically. Design only.

December 21 · the owner confirmed that [Wait survives a change in recorder eligibility](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss how to handle edits queued under older rules when the app updates. Design only.

December 21 · the owner approved [migrations on ordinary domain objects](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss whether each device derives the conversion or one device publishes a shared result. Design only.

December 21 · the owner chose [independent local migrations](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss whether the initiating device must validate the migration before activating the upgrade. Design only.

December 21 · the owner confirmed [validation before activation](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss whether a model may explicitly quarantine a failed input and still produce a complete valid result. Design only.

December 21 · the owner chose [a failure policy per migration](#q-04). Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss when to retry a quarantined conversion and how a later edit affects recovery. Design only.

December 21 · the owner chose [repair through a later migration](#q-04) with intervening edits preserved. Updated outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). The [nickname example](04-where.md#what-does-clearing-a-nickname-save) uses Where’s current fallback convention. Next examine coverage for delayed saves across upgrades. Design only.

December 21 · recorded [publication evidence after expiry](#q-04) in outlines 02 and 03 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss [account switches](03-transport.md#what-the-local-experiment-cannot-settle) and a return to the original account. Design only.

December 21 · recorded [confirmed departure](#q-04) across outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next decide whether to [sync recording preferences](04-where.md#should-recording-preferences-sync) and what returning to an account requires. Design only.

December 21 · recorded the owner's interest in [local fields](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) and the [recording tradeoff](04-where.md#should-recording-preferences-sync) on [#754](https://github.com/kyleve/Stuff/pull/754). Keep the general declaration on the roadmap. Next settle recording on return to the same account. Design only.

December 21 · recorded [local field retention](#q-04) in 02 and the roadmap on [#754](https://github.com/kyleve/Stuff/pull/754). The declaration remains a future option. [Recording on sign-in](04-where.md#should-recording-preferences-sync) is still open. Design only.

December 21 · recorded [automatic recording on return](#q-04) in outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss [progress during continuous writes](03-transport.md#what-can-change-without-a-new-batch), especially an upgrade competing with GPS uploads. Design only.

December 21 · recorded the [upgrade retry decision](#q-04) in outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next revisit [Q-06](#q-06) and how a reader verifies that every part of a [split commit](03-transport.md#send-one-outer-commit) arrived. Design only.

December 21 · recorded [commit documents](#q-06) in outlines 02 and 03 on [#754](https://github.com/kyleve/Stuff/pull/754). Pause here to hear the owner’s testing ideas before refining the plan further. Then return to [Q-06](#q-06) and how a receiver verifies a split save. Design only.

December 21 · opened [Q-08](#q-08) in outlines 03 and 04 on [#754](https://github.com/kyleve/Stuff/pull/754). Discuss the API for multi-device integration tests next, using Mr. Review as a reference. Return to [Q-06](#q-06) after that discussion. No implementation requested.

December 21 · recorded [dependency injection and internal sync tests](#q-08) in outlines 03 and 04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next discuss which controls belong in the shared API and which helpers can stay in CloudSyncKit’s tests. Return to [Q-06](#q-06) after the testing discussion. Design only.

December 21 · recorded the [consumer testing decision](#q-08) in outlines 03 and 04 on [#754](https://github.com/kyleve/Stuff/pull/754). Start with merge behavior. The example API remains illustrative. Resume [Q-06](#q-06) with verification of a split commit. Design only.

December 21 · recorded [one manifest for every synced save](#q-06) and exact retries in outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Next consider how a returning reader recovers when a checkpoint retires a commit during download. Design only.

December 21 · recorded [automatic recovery after retirement](#q-06) on [#754](https://github.com/kyleve/Stuff/pull/754) in outlines 02 and 03. The owner asked about frequency. Keep [the schedule and cleanup target](#how-often-would-compaction-run) open pending workload evidence. Design only.

December 21 · the owner favors the simplest safe recovery for this edge case. Updated [03](03-transport.md#when-a-download-outlives-its-commit) on [#754](https://github.com/kyleve/Stuff/pull/754) to allow a full checkpoint download during ordinary refresh. Next in [Q-06](#q-06), discuss what CloudSyncKit should report to Where if [confirmed expiry](#when-a-device-must-start-fresh) causes a saved edit to be discarded. Design only.

December 21 · added the [optional callback for discarded saves](#q-06) to outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). The summary and delivery details are proposals. Next discuss how a checkpoint could reuse [manifest and part verification](03-transport.md#verify-the-published-manifest). Design only.

December 21 · recorded [independent checkpoint manifests with shared parts](#q-06) in outline 03 on [#754](https://github.com/kyleve/Stuff/pull/754). The cleanup rule needs new model checks. Next discuss how to group data so a small change can leave most parts untouched. Design only.

December 21 · the owner prefers [internal checkpoint grouping](03-transport.md#how-to-group-checkpoint-data) if practical. Recorded the comparison in outline 03 on [#754](https://github.com/kyleve/Stuff/pull/754). The example is illustrative. Keep the choice open pending measurements. Design only.

December 21 · confirmed [internal partitioning for v1](#q-06) in outline 03 on [#754](https://github.com/kyleve/Stuff/pull/754). Q-06 still needs verification. Next discuss what completes a [returning device’s check-in](03-transport.md#when-can-a-device-edit-offline) under Q-04 when a local upload is pending. Design only.

December 21 · recorded [renewal with an eligible upload pending](#q-04) in outlines 02–04 on [#754](https://github.com/kyleve/Stuff/pull/754). Check whether ordinary refresh can prove continued eligibility without added coordination. Design only.

December 21 · the owner requested a [Swift proposal](WhereModel.swift) on [#754](https://github.com/kyleve/Stuff/pull/754) for inline review. Discuss [Q-09](#q-09) before implementing the public API. Outlines 02 and 04 remain design work. Further execution awaits a request.

December 21 · integrated the first five [public API comments](#q-09) on [#754](https://github.com/kyleve/Stuff/pull/754) into the [model](WhereModel.swift), [database](WhereDatabase.swift) and outlines 02 and 04. Review is still in progress. No implementation requested.

## What crosses the boundary?

WhereCore owns the meaning of a trip, the rules for valid dates and what someone confirmed in a preview. It declares stable identities, field policies, validators and which relationships matter for a result. WhereCore also supplies [the upgrade policy](02-local-contexts.md#who-authorizes-an-upgrade). CloudSyncKit tracks changes, removes duplicates, checks compatibility and runs the rules at each commit. It also owns storage, transfer and observation. The app still chooses the account, store and recording authority through its existing services. Views continue to use [WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift).

[WhereModel.swift](WhereModel.swift) follows the destination change and a shared-day move through one editor. Start at `Account` for ownership, `PlannedStay` for the merge rules or `PlannedStayCoordinator.editTrip` for the calls a coordinator makes. The example keeps the [existing immutable stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift) and assumes its nested types and throwing initializer are in scope. The proposed macros and collection types are [open for review](#q-09).

The three stay fields form an illustrative first version. Every synced field declares [what an older client can safely do](02-local-contexts.md#adding-a-synced-field). A later change to the meaning of an existing field can still raise the required version.

Here `Dates` holds two complete windows, each of which moves as one value. A static function can check the proposed pair before a `PlannedStay` exists. The proposed macro registers that function for every save. Each validator must name a [failure policy](02-local-contexts.md#when-a-failure-policy-runs). Even simple rejection is explicit. [During a conflict](02-local-contexts.md#which-dates-should-survive), `.mergeIfValid` can ask CloudSyncKit to run the same check on the two field choices. Only a valid [complete result](02-local-contexts.md#when-to-validate) can enter the receiving context.

The same declaration tells CloudSyncKit [which values to carry](02-local-contexts.md#what-travels-with-an-edit). If the traveler edits departure, the commit includes the arrival window used to check it, with its original revision. WhereCore supplies the rule and identifies any linked stays. CloudSyncKit collects those inputs automatically.

Preserve Swift value semantics and the ability to create values without a database. Keep SwiftData types, CloudKit identifiers, storage optionality and revision bookkeeping behind the library boundary. [Local contexts](02-local-contexts.md) shows the proposed caller experience.

| Concept | Meaning |
| --- | --- |
| Identity | Which logical object this is. Recreating a deleted entry on the same date must be distinguishable from editing the original. |
| Merge policy | A reusable selection rule for an object, field or group. Standard and custom rules share one interface. Rules can compose existing choices and chain preferences. |
| Action | A declared mutation with participants and validation. It explicitly names any [fields that must stay linked](02-local-contexts.md#which-fields-does-the-action-link). A successful change becomes one [nested commit](02-local-contexts.md#declaring-a-linked-move). |
| Validator | A deterministic rule that checks proposed values or their relationships. It can reject a proposal. It cannot change it. |
| Failure policy | Declares how to respond if a rule still fails after any applicable merge policy finishes. It cannot select another winner or allow invalid data through. |
| Resolution issue | A typed description of an unresolved failure derived in a context. Each device can reconstruct it from the same evidence and rules. A correction travels as an ordinary commit. |
| Revision | [Commit, object and field revisions](02-local-contexts.md#what-each-revision-tells-us) identify a save, the state an editor read and the origin of each value. CloudSyncKit manages the underlying history. |
| Schema revision | A frozen description of the [synced model](02-local-contexts.md#describe-the-sync-model) and its declared rules. Compatible additions can change this without raising the minimum data version. |
| Data version | The minimum semantics a reader or writer needs. Separate from the app build, the edit revision and the portable archive format. |
| Change | One deliberate mutation, including a clear or deletion. Retain its identity, original time, author and enough evidence to distinguish supersession from concurrent edits. |
| Commit | An identifiable unit applied atomically to one context. Only the saved outer tree is transferred. Its identity and authored content stay fixed across batching, retries and delivery in parts. |
| Snapshot | One consistent local view across the reads that produce a result. It cannot establish whether all remote history has arrived. |
| Context | A scope for reading, observing and applying commits. An editor can undo its newest pending commit or discard the whole draft. Only the outer save makes editing work durable and visible to root readers. An import context persists pending input separately. |

## What Where actually needs

WhereCore declares each type’s behavior. Ordinary edits use the whole object. Stays opt into field merging. GPS samples are immutable facts and installation check-ins have a single authorized writer. The [recording preference](04-where.md#should-recording-preferences-sync) would sync for that installation alone. Location permission remains local. The names of the annotations are illustrative.

| Existing behavior | Implication for CloudSyncKit |
| --- | --- |
| [Planned stays](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift) recheck the preview and select whole revisions. | Combine compatible field edits. Preserve linked moves and explicit exclusions from the preview. |
| [Region setup](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift#L393-L429) checks saved choices again. The [full-list setter](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2364-L2378) deletes omitted rows. | [Preserve both saved additions](04-where.md#when-two-devices-choose-regions). A color change cannot remove a late Ontario selection, an unknown ID or a different symbol. Membership, order and appearance need distinct intent. |
| [Manual days](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1858-L1900) usually replace a complete value. | Adding via Siri must preserve an existing note. Distinguish adding, relabeling, deleting and [restoring GPS](../2026-11-29-region-selection/06-delete-and-restore-gps.md). |
| [GPS corrections](../../Apple/Apps/Where/WhereCore/Tests/LocationHistoryReaderTests.swift#L7-L124) can arrive before a raw sample. [Check-ins](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceCheckIn.swift) have one writer. | Keep immutable facts once, layer authored corrections and resets over them, and preserve installation ownership. A missing nickname need not hide a valid sample. |
| [Reset and Replace](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereDataGeneration.swift) start new histories. | Delayed work from a retired generation must stay inert. Preserve global removals. An imported profile cannot authorize recording. A generation alone cannot identify an account. |

These examples constrain the design. The first experiment uses stays and synthetic records. It does not migrate any of these features. Additional generality belongs in the [CloudSyncKit roadmap](../../Apple/Shared/CloudSyncKit/ROADMAP.md).

## Execution order and planning horizon

| Order | Proposed deliverable | When to refine |
| --- | --- | --- |
| 01 | [Test versioned objects, grouped saves and revision costs](01-replay.md) | [Measured locally](experiment-results.md). Read the limits before choosing an API. |
| 01a | [Check checkpoint handoff with PlusCal](01a-compaction.md) | Carry [the ten counterexamples](../../Specifications/Where/CloudSyncKitCompaction/README.md#failure-traces-to-replay) into the transport checks. |
| 01b | [Compare full and compacted histories](01b-equivalence.md) | Replay [the eight failures and seven witnesses](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) against storage and transport. |
| 02 | [Build the local context and observation contract](02-local-contexts.md) | With [undo order](02-local-contexts.md#rolling-back-a-child) settled, verify inputs for the [Q-02 policies](#q-02) and refine the editor checks. |
| 03 | [Test SwiftData locally with CKSyncEngine](03-transport.md) | Design the [test world](03-transport.md#simulate-sync-across-devices). Check delivery of the [four-date case](experiment-results.md#why-a-valid-save-can-get-stuck), identity and recovery. |
| 04 | [Adopt CloudSyncKit in Where](04-where.md) | After 02 and 03 establish a viable local and remote path, exercise the [consumer test API](04-where.md#test-a-merge-from-where). |

[01a](01a-compaction.md) checks the handoff. [01b](01b-equivalence.md) checks the proposed checkpoint contents. 02 and 03 remain outlines. They can be refined independently of each other. If a smaller case fails, keep the trace and revisit the design before expanding the API.

## User stories

- **US-01** A traveler edits the same trip on two offline devices and keeps both independent changes when both can still sync incrementally.
- **US-02** Someone editing linked stays can dismiss a sheet, undo pending commits newest first while preserving earlier work, or cancel the whole editor. Other screens see only complete saves. An unresolved trip cannot stop independent work.
- **US-03** A traveler connects once to create a synced history and can finish on a tablet with recording off. Two devices choosing different regions during setup keep both. A replacement phone waits for [the full history](#when-a-new-device-can-open-where) before suggesting setup choices. A returning traveler can edit offline after a recent successful sync on a compatible build. They can defer a shared upgrade and keep recording on the older phone while the newer tablet waits. [Before editing resumes](#before-the-first-edit), a device overdue for sync must check in. Unpublished edits can be lost on confirmed expiry, even after a recent sync. [Signing out or switching accounts](#leaving-an-icloud-account) discards the old local copy. Published changes survive and accounts stay isolated. The same installation can [resume recording on return](04-where.md#should-recording-preferences-sync). A new installation must ask.
- **US-04** A Where developer can declare a rule once for saves, rollback and imports. Before merging, they can see what changed in the sync model and how it affects older devices. They can describe how an upgrade handles both existing records and queued saves using the same domain types as their app. In their own tests they can check the trip each device shows after merging edits and reproduce sync failures.

## Requirements

| ID | Behavior | Story | Plans |
| --- | --- | --- | --- |
| R-01 | Preserve typed identity, Swift values and declarative model policies behind a context API. Distinguish [ownership from references](02-local-contexts.md#who-owns-a-stay). Bind required behavior and validation to model, owner and action declarations. Compose standard and custom merge rules for objects, fields and groups. Let them reuse validators declared on the type. Require an explicit failure policy for each validator at compile time. | US-04 | [02](02-local-contexts.md), [04](04-where.md) |
| R-02 | Save net edits and explicit decisions. Default to the [latest whole object](02-local-contexts.md#which-changes-compete) for ordinary edits. Merge to-many membership independently. For [concurrent changes to one link](02-local-contexts.md#does-france-stay-a-favorite), the latest edit wins. Let models opt into field and group merging. A [stay date edit](02-local-contexts.md#when-a-hidden-arrival-can-return) accepts the displayed range for known conflicts. Unseen edits still compete. Explicit deletion beats concurrent edits to the same ID. Preserve revisions, authors and times through selection, consolidation and retries. | US-01 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-03 | Run each [action](02-local-contexts.md#declaring-a-linked-move) in a child context. Validate authored changes and the complete result at each commit boundary. Declare linked fields explicitly on the action. One action can declare [independent links](02-local-contexts.md#one-save-two-shared-days) and validate the whole mutation. Each nested action must itself be valid when committed. Use the [edited revision](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) to determine which action rules still apply. Include unchanged [validation inputs](02-local-contexts.md#what-travels-with-an-edit) with their original revisions. Serialize each [synced outer commit](03-transport.md#send-one-outer-commit) as one immutable document. Verify its [published manifest and all listed parts](03-transport.md#verify-the-published-manifest), even for one part. Keep its tree intact until [verified retirement](#when-can-a-commit-tree-retire). Validate and undo the newest pending commit and its subtree atomically. Publish the surviving outer commit atomically across types, including after partial delivery. Readers can skip displaying superseded states. | US-02 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-04 | Any authorized, compatible device can [create the history online](03-transport.md#establish-an-empty-history) without recording permission. Publish the ID, minimum data version and complete Account tree as [one atomic first commit](03-transport.md#publish-the-first-account-tree). Preserve [concurrent region additions](04-where.md#when-two-devices-choose-regions). Use [one shared publication point per history](03-transport.md#one-publication-point-per-history). Verify and install the full history through the [catch-up check](03-transport.md#when-to-stop-catching-up) before first use, including setup decisions. Bound any extra wait and resume sync without gaps. Preserve unknown compatible data. Prevent incompatible policy execution, unsafe reads, partial reports and destructive older writes, including through delete, reconnect and recovery. | US-03 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-05 | Keep edits durable and queries fast. Measure revision cost. Recover values and pending work across restart, index repair and ordinary retries. Retain [exact transfer bytes](02-local-contexts.md#save-current-values-and-pending-work-together) through confirmation. If a commit [retires during download](03-transport.md#when-a-download-outlives-its-commit), recover automatically from a verified covering checkpoint. CloudSyncKit [groups checkpoint data internally](03-transport.md#how-to-group-checkpoint-data), lists every part in the [manifest](03-transport.md#reuse-unchanged-checkpoint-parts) and protects reused parts during cleanup. Remember [every published outer commit ID](03-transport.md#which-commits-were-published) throughout the history. Discard the old account’s copy on [confirmed sign-out or switch](#leaving-an-icloud-account). Otherwise allow loss of pending uploads only on verified replacement after [confirmed expiry](#when-a-device-must-start-fresh) or under the [development exception](04-where.md#replacing-an-experimental-development-build). Offer an [optional callback](02-local-contexts.md#notify-the-app-about-discarded-saves) summarizing unpublished saves discarded on expiry. | US-01, US-03, US-04 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-06 | Use time since the last successful sync for the [offline access check](02-local-contexts.md#check-access-before-editing). A [completed check-in](03-transport.md#when-can-a-device-edit-offline) can renew access while eligible uploads wait. Report access at startup and when it changes. Enforce permission through commit. Revoke the old session on evidence of a switch. After confirmed departure, verify a fresh download and [resume recording](04-where.md#should-recording-preferences-sync) only for a verified On from the same account and installation, with permission and eligibility intact. A forced resync without departure keeps the installation’s choice. New installations require confirmation. Isolate accounts, generations, recording authority, extension grants and pending work through transfer, retirement and restart. | US-03 | [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-07 | Reconcile pending work before seeding one fresh history from a verified export. Other devices join by downloading. Demonstrate preservation across devices, upgrades, backups and recovery before production adoption. | US-03 | [03](03-transport.md#publish-the-initial-history-once), [04](04-where.md#start-one-history-from-one-verified-export) |
| R-08 | Derive observable resolution issues from retained evidence. Apply the required fallback immediately. Preserve unresolved work, continue independent commits and recheck corrections against current evidence. Sync an explicit choice even when displayed values stay the same. | US-02, US-04 | [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| R-09 | Require an explicit compatibility choice for every new synced field. Version the effective merge granularity and relationship rules. Check each merge against the previous sync model. Freeze changed models and test mixed versions against independent historical fixtures. Keep the minimum data version separate. [Start a fresh synced history](03-transport.md#which-data-version-starts-a-history) at the creator’s current declared data version. Apply [WhereCore’s upgrade policy](#upgrading-an-existing-history) to an existing history. Honor an explicit Wait on that installation for the pending upgrade, even after recorder eligibility changes. Require clients below the shared minimum to update. [Keep a newer client locked](04-where.md#waiting-for-another-device) until it verifies the data version it requires and passes the usual access checks. | US-03, US-04 | [02](02-local-contexts.md#adding-a-synced-field), [03](03-transport.md#replay-past-models), [04](04-where.md#when-to-freeze-the-model) |
| R-10 | Declare and sync versioned transitions. Activate an incompatible change only against the exact shared revision successfully migrated and validated by the initiating device. [Bound retries](03-transport.md#when-recording-keeps-changing-the-history) and reuse prior work only when equivalent to full validation. Install only after verified acceptance. Each device runs any required automatic or custom steps deterministically on ordinary domain objects in a private context. Converting accepted data creates no new edit. Protect pending work under R-05. Include migrated state and coverage in later checkpoints. Validate and apply each complete change atomically. Declare rejection or quarantine per migration. Quarantine requires a valid fallback and recoverable input through compaction. Only a later declared migration can repair quarantine. Preserve later decisions, including explicit clears. Require explicit destructive steps. Compare the same edit before and after an upgrade, including retries and original authorship. | US-01, US-03, US-04 | [02](02-local-contexts.md#migrate-ordinary-domain-objects), [03](03-transport.md#validate-the-history-before-publishing), [04](04-where.md#check-migrations-before-merge) |
| R-11 | Give CloudSyncKit’s own integration tests and consumer test suites a declarative way to simulate CloudKit sync between isolated devices. Inject dependencies so the ordinary save and sync code runs without detecting tests. Let consumers check merged domain values and trigger every supported failure without a live account. Keep private request and queue inspection in CloudSyncKit’s tests. | US-04 | [03](03-transport.md#simulate-sync-across-devices), [04](04-where.md#test-a-merge-from-where) |

## Exclusions

- **X-01** Limit the first release to demonstrated Where cases. Merge policies may select or combine existing values. Capture declared validation inputs. Defer general tracking of reads and writes between commits. Retain the [evidence for complete delivery](#q-06). Merge policies cannot synthesize new values. A declared model migration may convert a stay into its replacement. No general relationship engine, counter library, universal schema migration or second consumer required.
- **X-02** Keep production launch, the separate control record, backups and automatic mirroring unchanged during experiments. No personal data, deployment, zone cleanup or retirement of existing protections.
- **X-03** No implicit deletion from absence or cleanup, silent exclusion of unsupported data, or expiry of deletion evidence based solely on elapsed time.
- **X-04** No final backend, wire format or Swift API commitment. No permanent event log, second database or general conflict recovery UI required. Do not sync a separate issue record or require Where to prompt for a resolution.

## Research and evidence

- [Where's version history](../../Apple/Apps/Where/WhereCore/README.md#data-compatibility) records a new data version for Canadian subdivisions in existing region fields. A check of field types alone would miss the risk. [Installable PRs](../../Apple/Apps/Where/DISTRIBUTION.md#L154-L157) can reach devices before merge.
- On [main](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L208-L304), an outage after identity verification can permit access. A stalled identity lookup can still block launch. A [successful import](../2026-12-02-where-cloudkit-diagnostics/README.md#what-a-timeline-can-tell-us) describes activity for the store. It cannot confirm one specific edit or a complete first sync.
- Open [#738 at 3a34c6525](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md) adds minimum checks for 13 record families. A [second local container](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift#L126-L164) still wrote a v7 row after the v6 history check and lost it to the delete. Its [isolated launch tests](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/03-offline-launch.md#progress-and-resume-point) exercised local editing and recording with identity pending. A separate test reopened a temporary file. Live transfers and production handoff remain unverified.
- [Binary Protobuf](https://protobuf.dev/programming-guides/proto3/) illustrates retaining unfamiliar fields. Reconstructing a message from known fields can still lose them. An older writer needs to carry through the opaque value and its revision, or patch only known fields safely. A new rule that changes totals still needs a version check.
- [SQLiteData 1.13.0](https://github.com/pointfreeco/sqlite-data/blob/1.13.0/Sources/SQLiteData/Documentation.docc/Articles/CloudKitSync.md#record-conflicts) resolves edits per column. [Figma](https://www.figma.com/blog/how-figmas-multiplayer-technology-works/) orders property edits at its server. Where uses original edit times because connectivity can reverse arrival order.
- [Couchbase Lite 4.0](https://docs.couchbase.com/couchbase-lite/current/swift/version-vectors.html) tracks the latest version per source. Measure cost by writer count as well as edits. [PowerSync](https://docs.powersync.com/sync/streams/prioritized-sync) can wait for a consistent checkpoint. We still need equivalent evidence for [CloudKit delivery](03-transport.md#what-must-the-receiver-know). These precedents establish no performance or delivery guarantee for Where.

## Questions and resolutions

### Q-01

**Closed · R-01–03, all phases.** On December 19 the owner renamed the library **CloudSyncKit** to make its iCloud focus clear. The December 18 design decisions still apply. Keep the first version specific to Where's needs, expose a context from the store and declare model and field behavior on ordinary Swift values. The owner raised nested editing and commit-level observation. The examples above and [02](02-local-contexts.md) propose how those could work. Reviewed for consistency on December 18. Exact APIs remain provisional.

December 21 · the owner chose [persisted collection models](02-local-contexts.md#who-owns-a-stay). WhereCore creates an ordinary `Account` at setup and fetches it by a well-known ID. Dropped the proposed `@SyncRoot` because identity, ownership and setup already cover its responsibilities. Keep queries for derived views. The library needs no singleton or virtual collection type for Where.

### Q-02

**Closed · R-01–04, R-09.** The owner settled the defaults for ordinary edits, deletion and to-many relationships. [Replay the membership cases](03-transport.md#replay-a-list-on-two-devices) before relying on them in Where.

December 19 · the owner initially chose last write wins per field or indivisible value. The December 21 decision below changes the default unit. For disconnected edits use the later original UTC edit, its author and a stable tie-break, as in the [shared-edit decisions](../2026-11-29-region-selection/README.md#decisions-and-review). Use a [shared tie-break](01-replay.md#when-two-moves-tie) so equal-time moves cannot split a pair. There is no general conflict picker. Preserve Where's existing preview checks when another edit is already visible before Save. Backup Merge has its own rules.

December 19 · [01](experiment-results.md#when-a-lost-edit-matters) reproduced the clock-order failure and verified the shared tie-break in the replay. Keep concurrent candidates until superseded for the next experiment. For [reversed dates and deletion versus editing](experiment-results.md#two-unresolved-outcomes), holding the second input preserved evidence but left different valid snapshots on different readers.

December 20 · the owner approved [first-class merge policies](02-local-contexts.md#one-policy-interface), including custom rules, chained preferences and composition of existing fields. CloudSyncKit owns the process around policy execution. Selection and composition are in scope. [Synthesis](../../Apple/Shared/CloudSyncKit/ROADMAP.md#which-field-policies-deserve-built-in-support) is deferred until a real workflow requires it.

For [reversed dates](02-local-contexts.md#which-dates-should-survive), use the independent choices when valid and otherwise select the most recent valid authored date pair. This replaces the experiment's temporary hold for that case when the evidence is available. [01](experiment-results.md#two-unresolved-outcomes) did not test this rule. [02](02-local-contexts.md#what-must-hold-across-retries) must verify convergence and [03](03-transport.md#compare-the-same-outcomes) must verify preservation and mixed-version behavior.

December 20 · the owner confirmed that [explicit deletion](02-local-contexts.md#what-did-the-traveler-delete) wins by default against concurrent edits to the same identity. This settles the other outcome left open in 01. A side effect has only the scope of the action that caused it. For example, removing the last accommodation can leave the trip empty, but a concurrent addition means the trip survives. The [conditional rule](../../Apple/Shared/CloudSyncKit/ROADMAP.md#when-the-last-accommodation-disappears) stays on the roadmap.

December 21 · the owner agreed that explicit deletion covers [owned descendants](02-local-contexts.md#what-did-the-traveler-delete), including a concurrent addition. Deleting the last member leaves its owner intact. References have their own declared deletion rules. Check the [delayed child after retirement](03-transport.md#validation-across-versions) before relying on this behavior.

December 21 · the owner initially chose [reconsideration when dates become valid](https://github.com/kyleve/Stuff/blob/bbafb6d26df69cfcc04c949d454521fd8178c4df/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return). Extending departure could bring back a hidden arrival years later. The owner reconsidered that surprise and chose to [accept the displayed range](02-local-contexts.md#when-a-hidden-arrival-can-return) when saving a deliberate change to either endpoint. This supersedes the earlier March 9–12 preview for Where. Keep the policy configurable per conflict group and [version its behavior](03-transport.md#validation-across-versions).

When both edits are known, [preview March 1–12](04-where.md#prove-one-workflow-before-moving-the-rest). The usual Save confirms the range and authors only the new departure. The decision covers only the conflicting revisions in that preview's baseline. An automatic fallback, a no-op or a change outside the group settles nothing.

December 21 · the owner chose [whole-object last write wins](02-local-contexts.md#which-changes-compete) for ordinary mutable models so related values stay together by default. To-many relationships merge membership independently. Opt into field and group selection where the edits are independent, as with `PlannedStay`. A [per-relationship option for a complete selection](../../Apple/Shared/CloudSyncKit/ROADMAP.md#when-should-one-selection-replace-another) remains a proposal.

December 21 · the owner chose [last write wins per link](02-local-contexts.md#does-france-stay-a-favorite) when an addition and removal are concurrent. Both are deliberate choices about membership. Apply the same original UTC time and stable tie-break used for ordinary concurrent edits. A reselection based on a removal supersedes it even after clock rollback. Keep [Where’s retention rules](../2026-11-29-region-selection/02-retain-deselected-regions.md#what-happens-when-changes-arrive-out-of-order) and the separate rule for deleting an object.

[Review](#plan-review) confirmed the design scope. The [compatibility gate](03-transport.md#compare-the-same-outcomes) still applies before resolving a delete. [Q-04](#q-04) covers retention and [Q-06](#q-06) covers complete delivery. Settle whole-day overrides under [the manual-day plan](../2026-11-29-region-selection/03-manual-day-edits.md) before adopting that model.

### Q-03

**Open · R-03–07, blocks production transport selection.** Deferred December 18 and discussed December 19. Investigate local-only SwiftData and Apple's CKSyncEngine first. This would reuse scheduling and retries while CloudSyncKit controls the durable queue and what readers see. [03](03-transport.md) owns the adoption tests and alternatives. Keep the local experiment independent of a live transport.

### Q-04

**Open · R-04–07, R-09–10, blocks production and evidence removal.** What proves a fresh reader has a complete baseline? When can an old installation safely return after evidence has been retired? Review [#738's outstanding questions](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md#q-04) in [03](03-transport.md) and [04](04-where.md). Account isolation and recovery must survive a switch without reinstating the legacy control zone as a launch dependency.

December 20 · [forced resync](#when-a-device-must-start-fresh) now permits a narrower recovery guarantee for unpublished edits. In [03](03-transport.md#test-a-forced-resync), establish how to verify expiry and the replacement for the same history and reject late uploads from the expired copy. Until then, ordinary refresh rules apply.

December 20 · the owner wants consumers to [check access before editing](#before-the-first-edit) to reduce the risk of immediately losing a new save. The owner chose [a lock screen with Retry](04-where.md#use-the-existing-launch-gate) over read-only access while verification is needed. [02](02-local-contexts.md#check-access-before-editing) proposes the hook.

December 20 · the owner chose `lastSuccessfulSyncAt` for the local check, including successful syncs that found no changes. [03](03-transport.md#when-can-a-device-edit-offline) must establish what proves completion for the current copy, how to detect actual expiry and how to verify a replacement. The choice of timestamp is settled. These transport questions still block adoption.

December 20 · the owner chose [one complete first download](#when-a-new-device-can-open-where) across all synced types. Opening features separately could offer the wrong actions even before a traveler reads a report. [02](02-local-contexts.md#check-access-before-editing) keeps the copy private and [04](04-where.md#use-the-existing-launch-gate) checks onboarding. [03](03-transport.md#verify-the-first-download) must still prove completeness, including an empty account and changes during download.

December 20 · the owner agreed to [one required catch-up](03-transport.md#when-to-stop-catching-up) after the initially known commits are complete. A long pass may warrant a few more attempts. Compare a bounded extra wait with moving straight to ordinary sync. The limits and how to [resume without gaps](03-transport.md#hand-off-to-ordinary-sync) remain open.

December 20 · the owner proposed [a model bundle](02-local-contexts.md#describe-the-sync-model) and favored [checking every merge](04-where.md#when-to-freeze-the-model). Freeze only changed models. Preserve compatible unknown fields and their revisions. Block older clients when ignoring a field or rule could change results. [03](03-transport.md#replay-past-models) tests both directions.

December 20 · the owner chose [replacement for unshipped developer models](04-where.md#replacing-an-experimental-development-build) over keeping every PR snapshot to reopen local files. Reuse the [local replacement transaction](02-local-contexts.md#replace-an-expired-copy) without requiring age or expiry. Preserve the published history. [03](03-transport.md#test-a-development-replacement) must verify the handoff while the old starting state is still valid.

December 20 · [Development cleanup](04-where.md#replacing-an-experimental-development-build) is settled. The owner is the only tester and will clear incompatible experimental data personally. This removes the proposed comparison of separate stores and zones for PR builds. Shipped compatibility and recovery requirements still apply.

December 20 · the owner requires [an explicit compatibility choice for each new synced field](02-local-contexts.md#adding-a-synced-field). Omitting the choice must fail even for an optional addition. [CI](04-where.md#when-to-freeze-the-model) must compare the declaration with the prior model and exercise both reader directions.

December 20 · the owner chose `nil` for optional additions absent from an older model. Required additions need a declared fallback or a migration when no value is safe. [03](03-transport.md#replay-past-models) checks that a fallback cannot overwrite a newer value or substitute for missing delivery.

**Activation scope.** Keep one account-wide minimum for incompatible semantics. The [upgrade decision](#upgrading-an-existing-history) expands who can authorize a change. A new counting rule can change a report before anyone saves a new field. Waiting for the first such save would leave two interpretations in use. A compatible color addition alone never triggers an upgrade. Verify enforcement against an offline writer before adoption.

December 20 · the owner chose [one verified export](04-where.md#start-one-history-from-one-verified-export) over separately upgrading each installation for the first transition. [03](03-transport.md#publish-the-initial-history-once) must demonstrate that retries cannot overwrite a published history or a subsequent save. Using a personal export and switching live stores are future actions.

December 21 · the owner confirmed that [merge granularity belongs in the versioned model](02-local-contexts.md#describe-the-sync-model). Check changes to effective defaults in [CI](04-where.md#when-to-freeze-the-model) even when the stored fields stay the same.

December 21 · the owner accepted [one publication point per independent history](03-transport.md#one-publication-point-per-history). Four or five devices is the expected workload. Numbered batches are a candidate for detecting missing commits. [03](03-transport.md#when-two-writers-want-the-same-number) must verify conditional publication, recovery and contention. [04](04-where.md#use-the-existing-launch-gate) checks late delivery during setup. Freshness and proof of emptiness remain open.

December 21 · the owner accepted [a one-time online requirement](03-transport.md#establish-an-empty-history) to create a synced history. [02](02-local-contexts.md#check-access-before-editing) keeps access closed until verification. [04](04-where.md#use-the-existing-launch-gate) covers Retry, simultaneous starts and a reserved import. The [atomic initialization decision](03-transport.md#publish-the-first-account-tree) supersedes the proposed head at zero. How to establish authority, exclude a competing import and verify a fresh read remains open. The next decision resolves concurrent initial selections.

December 21 · the owner chose [one shared Account tree](03-transport.md#publish-the-first-account-tree) before setup choices. The later atomic decision settles when it becomes visible. This refines the earlier empty-history rule. With no selections, the initial tree must still be complete. Both [independently saved region picks](04-where.md#when-two-devices-choose-regions) survive because both express intent. Use [Q-02 membership rules](#q-02). The following decision settles who can finish initialization. Verify freshness and completeness before adoption.

December 21 · the owner agreed that any authorized, compatible device can [initialize the store](04-where.md#can-a-device-initialize-without-recording). The original device can remain offline. This rules out requiring recorder consent before the first tree. Upgrading an existing history is separate. [03](03-transport.md#publish-the-first-account-tree) must still verify authorization at acceptance, one complete publication and recovery. The following decision sets the starting version.

December 21 · the owner chose [the creator’s current declared data version](03-transport.md#which-data-version-starts-a-history) as the minimum for a brand-new history. Requiring an older device to update avoids maintaining older initialization paths. [Compatible additions](04-where.md#when-to-freeze-the-model) can keep the same minimum. Existing histories retain their requirements until an authorized upgrade. Keep the existing Reset and Replace rules. Verify both winners of the creation race and recovery before the tree arrives.

December 21 · the owner confirmed [one atomic first commit](03-transport.md#publish-the-first-account-tree). This resolves the gap in the [earlier two-step proposal](https://github.com/kyleve/Stuff/blob/7e8beb4c6c891e4557d9647fb0d824847babff78/Plans/2026-12-18-cloud-sync-kit/03-transport.md#which-data-version-starts-a-history). If the only phone updates after publishing version 6, a complete v6 tree already exists. A failed attempt cannot leave another device responsible for completing a published shell. Extend the initial publication checks to distinguish an unaccepted proposal, a lost reply and a partial download. Actual transport guarantees remain open.

December 21 · the owner agreed to [automatic upgrades by eligible recorders and explicit confirmation on any authorized device](04-where.md#when-can-a-tablet-upgrade-an-existing-history). This replaces the recorder-only proposal. WhereCore supplies the policy. CloudSyncKit [enforces authorization](03-transport.md#authorize-a-data-version-upgrade) and verifies the shared result. Warn before confirmation about older devices needing to update and possible recording interruptions. Verify retries and revocation during publication.

December 21 · the owner chose [a locked tablet while waiting](04-where.md#waiting-for-another-device) for the first release of CloudSyncKit. Maintaining older rules would complicate every upgrade, and read-only access could still show incorrect reports. Require [verification before reopening](03-transport.md#verify-the-upgrade-before-reopening), including after an offline restart. Demonstrate that a recent receipt for the old version cannot open the new one.

December 21 · the owner confirmed that [choosing Wait still applies after granting location permission](04-where.md#when-the-tablet-becomes-eligible-to-record). The choice blocks automatic upgrades on that installation for the pending change. It leaves explicit confirmation and upgrades elsewhere available. [Check the choice before sending](03-transport.md#authorize-a-data-version-upgrade), including after a restart. The current publication model assumes fixed eligibility.

December 21 · the owner agreed to versioned migrations using [ordinary domain objects](02-local-contexts.md#migrate-ordinary-domain-objects) and questioned how often conversion should be impossible. Treat failure as exceptional. Require a declared transition for supported inputs, check it [before merge](04-where.md#check-migrations-before-merge) and keep a safe fallback for unexpected failures. Test [equivalent results across the upgrade](03-transport.md#the-same-edit-on-either-side-of-an-upgrade).

December 21 · the owner chose [independent local migrations](03-transport.md#one-upgrade-independent-local-migrations) over having one device upload a converted database for the account. Devices already need to handle queued edits locally. Sharing the transition avoids a bulk transfer at upgrade time. [Compare independent results](04-where.md#check-migrations-before-merge) against a later checkpoint.

December 21 · the owner approved [migrating and validating before publication](03-transport.md#validate-the-history-before-publishing). Catch up and revalidate on a competing write. Install privately prepared state only after verifying the accepted upgrade. This protects the shared baseline. Proving coverage for unpublished edits remains open.

December 21 · after considering deletion and temporary quarantine, the owner chose [rejection or quarantine per migration](02-local-contexts.md#how-a-migration-handles-failure). WhereCore makes the product decision. CloudSyncKit may proceed with quarantine only after [validating the complete result](03-transport.md#validate-the-history-before-publishing). Preserve the original input without creating a tombstone. Verify [recovery after compaction](03-transport.md#quarantine-through-a-checkpoint) and distinguish quarantine from a deliberate clear.

December 21 · the owner approved [recovery only through a later migration](02-local-contexts.md#when-a-quarantined-value-can-return) and preserving intervening edits. A repair cannot supersede an explicit rename or clear. The [nickname example](04-where.md#what-does-clearing-a-nickname-save) follows Where’s existing distinction between a hardware label and a custom nickname. Test that a [delayed clear](03-transport.md#quarantine-through-a-checkpoint) survives even when it arrives after repair.

December 21 · the owner chose to [retain exact publication evidence](03-transport.md#which-commits-were-published) for each history’s lifetime. Dropping IDs after a forced resync would require proving that no old request could ever publish again before forgetting them. The local time limit triggers a check-in. Only the service can confirm expiry. Test ranges per writer with gaps separately from the [causal history](#q-06). The encoding, cost and recovery checks remain open.

December 21 · the owner chose a [local reset on confirmed sign-out or account switch](#leaving-an-icloud-account), accepting loss of unpublished work because leaving the account is a substantial action. This replaces recovery of the previous account’s queue on return. [02](02-local-contexts.md#discarding-an-accounts-local-copy) and [03](03-transport.md#when-the-icloud-account-changes) still need to verify cleanup, transfer isolation and fresh admission. The owner suggested [syncing a recording preference](04-where.md#should-recording-preferences-sync). How it relates to consent remains open.

December 21 · the owner considers losing an offline toggle during sign-out a minor risk. Whether a synced preference can [resume recording on return](04-where.md#should-recording-preferences-sync) remains open. The owner also supported exploring [installation-local fields](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) independently of that choice. No first-release requirement added.

December 21 · the owner chose to [preserve saved local fields through forced resync](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) on the same installation for a matching account, history and logical object. The loss allowed by R-05 applies to pending changes intended for sync. [02](02-local-contexts.md#replace-an-expired-copy) records the conditional check. [Confirmed departure](#leaving-an-icloud-account) still clears the account’s local data.

December 21 · the owner chose to [resume automatic recording on return](04-where.md#should-recording-preferences-sync) from the same installation’s synced choice in that account. This supersedes treating On as a suggestion after sign-in. A new installation always needs confirmation. A [forced resync without sign-out](02-local-contexts.md#replace-an-expired-copy) keeps the local choice. Proving [ownership after cleanup](03-transport.md#when-the-icloud-account-changes) and safe startup remains open.

December 21 · the owner chose [optimistic retries with incremental validation](03-transport.md#when-recording-keeps-changing-the-history) when uploads compete with an upgrade. A publication lock would stall other writers. Keep exact revision checks, [rerun uncertain work](02-local-contexts.md#what-can-a-retry-reuse) and [defer after repeated conflicts](04-where.md#when-an-upgrade-keeps-losing-the-race). Limits and progress under load still need evidence.

December 21 · the owner accepted [renewal while uploads wait](03-transport.md#when-can-a-device-edit-offline) if it stays simple. Use one timestamp for the verified, reconciled copy and derive pending uploads from the existing queue. [Check restart](02-local-contexts.md#check-access-before-editing) and [compare a delayed upload with an incomplete download](04-where.md#returning-to-an-existing-copy). Verify what happens if an older save loses eligibility after the check-in while the newer copy remains supported.

### Q-05

**Closed · R-01–05, all phases.** On December 19 the owner chose versioned objects and temporary pending commits. [01](experiment-results.md) measured an in-memory representation that could combine edits before sending. Its byte counts do not predict the cost of retaining each outer save.

December 21 · the owner chose [immutable outer commits for synchronization](#what-survives-many-saves), replacing the mutable object as the proposed unit of transfer. Keep versioned objects for local reads and field-level merge. CloudSyncKit owns the queue, transfer, replay and checkpoint installation. The owner subsequently chose [how to package that tree](03-transport.md#send-one-outer-commit) in Q-06. [Q-03](#q-03) still governs the transport and [Q-06](#q-06) the evidence needed to apply a commit. [Review](#plan-review) covers the revised design.

### Q-06

**Open · R-01–05, R-08, blocks adopting a storage format and delivery protocol in 02 and 03.** Can a recipient verify a save and its dependencies when later commits change some of the same fields? December 19 · [01](experiment-results.md#why-a-valid-save-can-get-stuck) reached the latest linked pair, but membership alone stalled when dates depended on other fields. Carrying forward the surviving requirements and the opposite endpoints used during validation let all four dates apply together.

December 20 · a [later edit](02-local-contexts.md#what-must-hold-across-retries) must distinguish a retry from an unseen change, even when a selected field keeps an earlier revision. Check the cost of longer chains and [what CloudKit actually delivers](03-transport.md#what-must-the-receiver-know). A server accepting a batch cannot establish the receiving UI's state.

December 20 · the owner chose [first-class nested commits](02-local-contexts.md#what-the-commit-tree-preserves). A sheet save becomes one reversible commit in the parent. The outer save preserves its children in a tree. This replaces treating child edits as an undifferentiated part of the parent's draft. A temporary read view may flatten the tree. Commits themselves belong to [sync state](03-transport.md#what-must-the-receiver-know). The phase 01 measurements and model predate this decision.

December 20 · the owner requires [validation at every commit](02-local-contexts.md#when-to-validate), including a sheet save. WhereCore can declare static validators on a type. CloudSyncKit runs them for authored changes and checks the complete result after selection. [`.mergeIfValid`](02-local-contexts.md#one-policy-interface) can reuse the applicable rules. This replaces the duplicate predicate in the original policy sketch.

December 20 · the owner chose [explicit failure policies](02-local-contexts.md#when-a-failure-policy-runs) so a new invariant cannot silently inherit a recovery decision. Require a policy at compile time, even for rejection. Only an unresolved validation failure reaches it. This rules out using it to choose a second winner after the merge policy has run. The spelling of the registration API remains open.

December 20 · the owner agreed to [derive resolution issues](02-local-contexts.md#when-nobody-responds) and require a fallback that works indefinitely without a person responding. Preserve the underlying evidence. Sync a correction through the ordinary commit path. This avoids a second set of conflicts over whether an issue is open or closed. Design the API now. Where can adopt interactive recovery later.

December 20 · the owner confirmed that an [explicit resolution](02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates) is itself a change. Record which competing revisions the person considered and which values they chose. Preserve the original authorship of those values. This settles the unchanged-value case. Dismissing the prompt or saving an untouched draft leaves the conflict open.

The owner deferred automatic read and write tracking between commits. Start by [recomputing pending work](02-local-contexts.md#rolling-back-a-child) and checking the result. Keep explicit evidence for linked edits and the dates required by the [four-date case](experiment-results.md#why-a-valid-save-can-get-stuck). Revisit [automatic tracking](../../Apple/Shared/CloudSyncKit/ROADMAP.md#when-does-a-bigger-editing-or-query-api-help) only if a concrete failure or measured cost justifies it.

December 20 · the owner suggested a configurable commit count and about six months of history, accepting a fresh download on long-dormant devices. Count distinct published outer commits across the database. See [how the count affects subsequent attempts](#how-often-would-compaction-run). A bundled import counts once. Children, field count and retries add nothing. Treat 50,000 as an illustration. Either threshold can request [compaction](01a-compaction.md). Neither establishes that deletion is safe. Compaction keeps the same account and history. Reset and Replace have different authority.

December 20 · [01a](01a-compaction.md#what-the-race-showed) supports allowing any eligible device to prepare a checkpoint in one compatible history. The simulated authority accepted only a complete conditional replacement. A manifest independent of a device's current download was essential. This is a requirement to test in [03](03-transport.md#check-checkpoint-publication). It does not settle the physical record design or prove that every existing client participates.

December 20 · the owner accepts losing unpublished edits from an expired installation to avoid carrying recovery support indefinitely. [Forced resync](#when-a-device-must-start-fresh) replaces 01a's assumption that every pending edit must survive every refresh. [02](02-local-contexts.md#replace-an-expired-copy) and [03](03-transport.md#test-a-forced-resync) must distinguish expiry from ordinary retries. Already published effects remain protected even if the sender never received confirmation.

December 20 · the owner accepts that count-triggered compaction can retire a starting state while the device still passes [the local time check](#q-04). This replaces the proposed guaranteed period for merging. [03](03-transport.md#when-can-a-device-edit-offline) must test the resulting forced resync alongside an ordinary retry.

December 20 · the owner chose [newest-first undo](02-local-contexts.md#rolling-back-a-child) or canceling the whole context. Separate valid child commits give finer undo steps within one outer save. This replaces the proposal to remove an earlier child while keeping later edits. Even independent later edits must be undone first. Validate the remaining draft before applying an undo atomically. [03](03-transport.md#what-must-the-receiver-know) checks that a later conflict cannot restore an undone edit.

December 21 · [Q-02](#q-02) separates seeing an edit from settling it. Keep eligible alternatives until superseded. A later date edit can settle a hidden arrival without changing its displayed counterpart's authorship. Retain enough evidence to reject a retry and admit an unseen edit. A settled edit may still be needed to validate another save. Compare [compacted and uncombined histories](03-transport.md#two-deliveries-of-march-9) before deciding what to retire.

December 21 · [01b](01b-equivalence.md#what-the-comparison-showed) preserved the original authors, date decisions, previews and deletion behavior across repeated checkpoints for one modeled stay. A decision can still matter after the departure that recorded it loses. This limits what we can drop without settling how long to keep an entire tree.

December 21 · the owner chose to [keep each tree intact](#when-can-a-commit-tree-retire) to avoid partial pruning. This settles the unit of retirement. A new device needs the original child membership during [ordinary import](03-transport.md#what-must-the-receiver-know). After verified retirement it needs the surviving effects, including any original identities that can still decide a conflict. [01a](01a-compaction.md) and [01b](01b-equivalence.md) did not check nested trees.

December 21 · [Q-05](#q-05) fixes the unit of transfer. Batching may share a request. It cannot discard a retained save or give a child a separate publication. A complete payload alone establishes neither its publication nor the completeness of account history.

December 21 · the owner chose to [include unchanged validation values and their original revisions](02-local-contexts.md#what-travels-with-an-edit) in each logical commit. A reference alone might save bytes, but could require fetching an obsolete value before checking a save. The model declares the inputs. CloudSyncKit captures them from the validated view. They gain no independent standing as edits. The [phase 01 replica](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift#L52-L55) recorded field and commit references. Its results do not verify the new representation.

December 21 · the owner chose to [declare validation and behavior together](02-local-contexts.md#declaring-a-linked-move). The caller supplies the traveler’s intent. A confirmed move must keep its rules through local save and [remote merge](03-transport.md#recover-without-syncing-an-issue) even when the caller registers no checks. An optional call to `transaction.require(...)` cannot provide that guarantee.

December 21 · the owner agreed on [model, owner and action validation](02-local-contexts.md#declaring-a-linked-move). Actions can span independent branches. A successful nonempty action contributes one validated child commit. An importer checks the captured change without replaying the mutation. Keep the ownership tree separate from the undo history.

December 21 · the owner chose [the revision the traveler edited](02-local-contexts.md#when-a-later-edit-can-leave-a-gap). A deliberate endpoint edit based on the linked move automatically releases that move’s equality requirement. There is no extra acknowledgment or per-action switch. Background receipt alone cannot turn a concurrent change into a follow-up. Model and owner checks still apply.

December 21 · the owner agreed to [commit, object and field revisions](02-local-contexts.md#what-each-revision-tells-us). Share a version vector on each outer commit so fields can reuse their common history. Preserve differences in what each edit was based on, including an earlier child in the same save. The [phase 01 measurements](experiment-results.md#revision-cost) used counters on each edit. [Measure the new design](02-local-contexts.md#measure-local-costs) before choosing the storage format.

December 21 · the owner provisionally accepted [12 / 14](02-local-contexts.md#what-if-the-tablet-loses-the-date) for the linked stays. The tablet’s decision to release that particular move still matters when the Mac wins arrival. [01b](01b-equivalence.md#what-the-comparison-showed) tested a decision within one stay. [The linked case](03-transport.md#retire-a-whole-commit-tree) needs separate evidence.

December 21 · the owner chose to [declare linked fields explicitly](02-local-contexts.md#which-fields-does-the-action-link). Inferring them from the action’s writes could let an unrelated note edit release the linked dates. WhereCore names the two endpoints. CloudSyncKit uses the edited revision to determine whether that particular move still applies. The spelling of `@LinkedFields` is illustrative. [Version the declaration](04-where.md#when-to-freeze-the-model) and check the [losing edit](03-transport.md#retire-a-whole-commit-tree) in both delivery orders. The [manual-day proposal](02-local-contexts.md#what-does-the-decision-apply-to) keeps a mode with the regions it qualifies.

December 21 · the owner confirmed that [moving both neighbors](02-local-contexts.md#one-save-two-shared-days) gives the editor one atomic change with two independent links. Changing the middle stay’s arrival based on that move releases only its link to the previous stay. Keep the other link through [delivery and retirement](03-transport.md#retire-a-whole-commit-tree). The [existing preview tests](04-where.md#prove-one-workflow-before-moving-the-rest) cover neighbor selection. They do not establish sync behavior.

December 21 · the owner chose [one `RescheduleStay` action](02-local-contexts.md#when-to-use-one-action) with two explicit links. Separate commits for each boundary would force the caller to find a valid intermediate order. Use nested actions for individually valid steps. Check [both editing orders](04-where.md#prove-one-workflow-before-moving-the-rest) and [partial delivery](03-transport.md#send-one-outer-commit) against the same final stay.

December 21 · the owner chose [one serialized document per outer commit](03-transport.md#send-one-outer-commit). Keep every child in that document. A manifest lets a receiver assemble a large save from parts without creating more commits. Reconstruct domain objects from checkpoints and commits so the receiver never has to reconcile an independently updated CloudKit copy of each object. Checkpoints still preserve surviving state and the history head still governs publication.

December 21 · the owner chose [a manifest for every synced outer commit](03-transport.md#verify-the-published-manifest), replacing the shortcut for small saves. Nested commits stay inside the document. One part and several parts use the same checks. The commit ID identifies the save. The representation ID identifies the exact serialized document. Keep [the original export bytes](02-local-contexts.md#save-current-values-and-pending-work-together) through confirmation so an encoder update cannot change a retry. Only a required conversion of a verified unpublished save can prepare a new representation.

December 21 · the owner accepted [automatic checkpoint recovery](03-transport.md#when-a-download-outlives-its-commit) if compaction retires a commit mid-download. Avoid leases for readers. Preserve eligible local edits and discard obsolete fragments after installation. The [frequency of this race](#how-often-would-compaction-run) is unmeasured. A tablet can go offline between parts and return weeks later. Prefer ordinary refresh even if it downloads the entire replacement checkpoint.

December 21 · the owner wants an [optional notification callback](02-local-contexts.md#notify-the-app-about-discarded-saves) with information about saves discarded during forced resync. Leave presentation to the consumer. Try a local summary of the reason, number of saves and affected model types. Verify [mixed publication outcomes](03-transport.md#test-a-forced-resync) and [background recovery](04-where.md#prove-one-workflow-before-moving-the-rest) without requiring a listener.

December 21 · the owner chose [one complete manifest per checkpoint](03-transport.md#reuse-unchanged-checkpoint-parts) with direct references to immutable parts. Reuse unchanged parts across checkpoints without a chain of older manifests. The proposed cleanup rule permits carrying a part forward only while it remains continuously referenced. [01a](01a-compaction.md#what-the-race-showed) did not test shared parts.

December 21 · the owner suggested rough commit or insertion order and asked what a developer hint would buy. Try [stable groups within each model](03-transport.md#how-to-group-checkpoint-data) in publication order, preserving earlier placement. The owner then agreed that CloudSyncKit owns placement in v1. Omit public partition hints. The packing algorithm can change without changing WhereCore declarations. Measure late arrivals and edits to records often changed together.

**Still open.** Verify [all parts of a retained commit](03-transport.md#send-one-outer-commit) and [the original inputs](03-transport.md#verify-the-original-dates) under reordering and retry. [After compaction](03-transport.md#retire-a-whole-commit-tree), verify [shared parts survive cleanup](03-transport.md#reuse-unchanged-checkpoint-parts) and check that a reader can still distinguish the two histories and recover surviving effects without fetching discarded parts. [Q-04](#q-04) governs the full history through a revision.

### Q-07

**Deferred · R-04, R-05, R-07.** How should CloudSyncKit store and sync large files? On December 21 the owner suggested SwiftData and Core Data as models for external storage. Where already marks [evidence bytes](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2704) with `@Attribute(.externalStorage)`. The stay examples can proceed without choosing a file representation.

Revisit when [measuring attachment storage in 02](02-local-contexts.md#measure-local-costs), before choosing a representation. Use [one synthetic PDF](../../Apple/Shared/CloudSyncKit/ROADMAP.md#how-should-large-files-sync) to check that both the [first download in 03](03-transport.md#verify-the-first-download) and [restore in 04](04-where.md#start-one-history-from-one-verified-export) recover the original bytes.

### Q-08

**Closed · R-11, outlines 03 and 04.** December 21 · the owner requested a declarative multi-device integration harness for CloudSyncKit and its consumers, modeled on [Mr. Review’s `ReviewTestWorld.run`](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorld.swift#L9-L45) in [#742](https://github.com/kyleve/Stuff/pull/742).

December 21 · the owner endorsed the consumer example and required [dependency injection](03-transport.md#inject-the-connection-into-each-device) as in Mr. Review. CloudSyncKit must also test its own sync implementation against a simulated CloudKit service. Both suites should be able to control delivery, including individual records.

December 21 · the owner agreed to [share every supported failure control](03-transport.md#what-consumers-can-control) and keep inspection of private implementation details in the library suite. Consumers primarily need to [test merges through their own models](04-where.md#test-a-merge-from-where). The same world should support ordinary edits and deliberately interrupted delivery. The exact Swift API and packaging remain illustrative.

The [phase 01 replicas](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift#L5-L8) model individual installations. [Where’s separate replay proposal in #626](https://github.com/kyleve/Stuff/blob/06736c4b2fcf832275eec9a9ff6691a57e6756eb/Plans/2026-11-29-where-sync-fuzzer/01-two-store-replay.md#why-keep-two-stores) applies incoming rows directly. Here the test needs to distinguish a write the service accepted from one it never received. [Q-03](#q-03) still needs real transport evidence.

### Q-09

**Open · R-01–06, outlines [02](02-local-contexts.md#proposed-context-api) and [04](04-where.md#prove-one-workflow-before-moving-the-rest).** December 21 · the owner asked to review the public API as a Where model. The [Swift proposal](WhereModel.swift) uses typed collections and a context to read their contents. Does `snapshot.fetch(account.plannedStays.stays)` make it clear when reads happen and which edits the caller sees? Try the same shape with a large GPS history.

The draft puts the preview check in WhereCore and the rules for the resulting dates on the declarations. Can the sheet and a short transaction share that check without letting a changed neighbor slip through? Settle the caller interface before implementing it. [Transport selection](#q-03) can proceed independently.

December 21 · in the first review the owner asked for [action conformance](https://github.com/kyleve/Stuff/pull/754#discussion_r5011017882), suggested a [task-local context](https://github.com/kyleve/Stuff/pull/754#discussion_r5011024940) and asked to [put the functions on a type](https://github.com/kyleve/Stuff/pull/754#discussion_r5011030820). The revised [example](WhereModel.swift) puts reads, observation and editing on `PlannedStayCoordinator`. It requires `SyncAction` and tries a [binding scoped to each operation](02-local-contexts.md#which-context-does-a-model-method-use). Is the sheet still obvious to someone reading the helper on its own?

The [question about `Facts`](https://github.com/kyleve/Stuff/pull/754#discussion_r5011039517) exposed a second collection name with no explanation. Try `Members` with an explicit [append-only policy](02-local-contexts.md#who-owns-a-stay). The [database review](https://github.com/kyleve/Stuff/pull/754#discussion_r5011092788) asked how to register models, open a store and wait for migrations. [WhereDatabase.swift](WhereDatabase.swift) proposes explicit registration and one [awaited open](02-local-contexts.md#check-access-before-editing). Should every owned type be listed when the declarations already identify its owner?

## Plan review

December 18, 2026 · source `55705daee`, open #738 at `3a34c6525`. Reviewed the overview, four phases and roadmap together, with executable detail in 01.

- An independent reader asked which readers were compared and what a missing member meant after restart. Clarified the three installations, the unknown-field example, partial delivery and rollback. The reader rechecked the revised pages.
- Independent technical review identified a clock-order counterexample and a missing durability check. Added the three-edit schedule and required recoverable evidence for every acknowledged ID. Clarified restart inputs, first-read completeness and the real sibling-write test. Rechecked the links between those cases and the requirements.
- Only 01 was ready in the original proposal. Its review predates the December 19 change. The Swift snippets illustrate an API. No implementation, model check, performance measurement or live sync trial ran for this proposal.

December 19, 2026 · same source revisions. The change to versioned objects required a fresh review of all six pages. The prior log review cannot establish readiness for this approach.

- An independent reader initially took one departure as proof for both endpoints. The linked example now explains each endpoint's evidence, the pending arrival and the skipped move. Clarified which conflicts remain open and how first sync differs from an account switch. The reader rechecked those passages and the additional phase 01 examples.
- An independent technical reviewer found that an unrelated tablet edit could hide a lost departure and that per-field tie-breaks could split a linked move. Added a run without the tablet edit, a non-exact date window and a proposed check of a shared commit tie-break across all 24 delivery orders. Both reviewers rechecked the affected examples. The unresolved production choices do not prevent the local experiment.
- These are proposed tests. No Swift or model execution, benchmarks or CloudKit trials ran during the revision.

December 20, 2026 · source `6074199b5` on #754. Reviewed the policy revision across the overview, outlines 02–04 and roadmap.

- An independent reader asked why the tablet's later edit could select an older arrival. Clarified the date windows, the pair each writer validated and the provenance of March 1. Rechecked the examples independently and clarified when the editor had seen both changes.
- An independent technical reviewer found two cases the original comparison missed. Added a [later extension and linked move](02-local-contexts.md#what-must-hold-across-retries), including an explicitly excluded neighbor. Rechecked both schedules and the clean-reader requirement. The phase 01 model covers one writer and fixed outer endpoints. It supplies no verification for these new cases.
- Documentation only. Checked references, tables and phase dependencies. The Swift sketches illustrate the design. No library implementation, simulation, model run or live trial for this revision.

December 20, 2026 · source `6aa7a9ebf` on #754. Reviewed the deletion decision across the same five pages.

- An independent reader flagged ambiguity about membership and replacement identities. Named France and Ontario separately and rechecked the replacement and accommodation examples.
- Independent technical review distinguished a committed tombstone from the failed storage operation in #738. Checked the revised cases against that test, the phase 01 replay and the manual-entry and region plans. The outcomes describe requirements. No runtime behavior changed or was verified by this revision.

December 20, 2026 · source `b4b00fb98` on #754. Reviewed the nested commit revision across the overview, outlines and roadmap.

- An independent reader identified two ambiguities. Added the March 11 arrival that depends on the sheet's move and compared one composite save with two independent saves on the receiving tablet. Rechecked the examples and the illustration at 904 and 360 pixels.
- An independent technical reviewer found that matching visible dates alone could let a flat implementation pass. Added and rechecked [reversion, retry and ordering cases](02-local-contexts.md#save-current-values-and-pending-work-together) and [commit identity checks after import](03-transport.md#what-must-the-receiver-know). These are proposed checks. The existing model and measurements cover flat commits only.

December 20, 2026 · source `ce7b73308` on #754. Reviewed commit validation across the overview, outlines 02–04 and roadmap.

- An independent reader mistook the evidence a save requires for a log of every read. Named the unchanged dates in [the two stays](03-transport.md#what-must-the-receiver-know) and clarified the two delivery orders. Rechecked that March 9–8 is only a proposal.
- Independent technical review found that a valid later departure could [mask an invalid edit](03-transport.md#compare-the-same-outcomes) and that [rolling back one sheet](02-local-contexts.md#rolling-back-a-child) could leave its dates eligible for a later conflict. Added and rechecked both cases. Phase 01 predates these rules. This documentation revision includes no implementation or new runtime evidence.

December 20, 2026 · source `5eb7494e3` on #754. Reviewed the failure policy decision in the overview and outlines 02–04.

- An independent reader found that the import example could imply blocking a successful fallback. Separated and rechecked [the three outcomes](03-transport.md#compare-the-same-outcomes).
- Independent technical review found that a shared handler could mask which validator failed. Added [distinct policies for dates and the linked move](02-local-contexts.md#which-rule-still-fails-after-merging). Rechecked the confirmed and excluded cases. These checks and the proposed compiler diagnostic remain unimplemented.

December 20, 2026 · source `00303cb42` on #754. Reviewed derived resolution issues across the overview and outlines 02–04.

- An independent reader mistook a successful date fallback for an unresolved conflict. Separated the two scenarios in [Where adoption](04-where.md#prove-one-workflow-before-moving-the-rest) and checked each outcome.
- Independent technical review found that a stale response could pass a check for an open issue. Added and rechecked [changed evidence with unchanged dates](03-transport.md#recover-without-syncing-an-issue). Clarified when observers need durable evidence. These are proposed checks. Phase 01 supplies no verification of this design.

December 20, 2026 · source `ff6ad2265` on #754. Reviewed explicit resolutions across the overview and outlines 02–04.

- An independent reader identified an ambiguous restart point. Repeated the starting dates on both devices for the [unchanged choice](03-transport.md#recover-without-syncing-an-issue).
- Independent technical review found that delivering an unseen extension last could hide a lost candidate. Rechecked the proposed orders with the extension arriving before the competing edit and after the decision. The completed experiment did not test explicit resolutions.

December 20, 2026 · source `96b6f0652` on #754. Reviewed 01a for the bounded experiment only.

- An independent reader asked which data survives and what to do about an uncertain upload. Added the unchanged dates and distinguished a retention trigger from permission to delete.
- An independent technical reviewer identified a restart before publication reaches the server. Added both that failure and the lost reply after publication. Rechecked the two schedules and the separate obligation for unpublished edits. The current plan permits model checking only. The adoption outlines remain open.

December 20, 2026 · experiment design `7bd5e04b7` on #754. Reviewed the compaction results and the follow-up checks in 02 and 03.

- An independent reader asked what a checkpoint should be checked against. Clarified why the captured head must describe the required data independently of a local download. Reviewed the race illustration at 904 and 360 pixels.
- Independent technical review added a check at submission alone, an incomplete local source and a witness that refresh occurs after actual retirement. Checked the generated actions and traces again. A separate results review confirmed the counts and clarified that competing devices still require an atomic publication authority. The bounded result establishes no CloudKit or backup guarantee.

December 20, 2026 · source `13fc3c74f` on #754. Reviewed the forced resync decision across 01a, 02–04 and the roadmap.

- An independent reader wondered whether the edit's age determines expiry. Clarified that the device's starting state expires and introduced the March 10–12 example before the transport checks.
- Independent technical review caught a download that could miss an accepted edit even when the server retained it. Added a separate local coverage check and restored explicit recovery of current values in R-05. Rechecked the three orders against the decision and inspected the earlier traces. Expiry remains unmodeled.

December 20, 2026 · source `ac6757c27` on #754. Reviewed the startup hook and Where's response across 02–04.

- An independent reader asked whether stored history remains visible while locked. Clarified what stays on disk and what each Retry outcome permits.
- Independent technical review identified an older file paired with newer evidence and a mounted calendar on warm resume. Added both checks and rechecked the existing gate, presentation and retirement boundaries. The proposed Swift and model changes remain unverified.

December 20, 2026 · source `e58239ccc` on #754. Reviewed time since the last successful sync in 02–04.

- An independent reader needed the reason a recent sync can still lead to replacement. Added the competing device's commit limit to the context example.
- Independent technical review identified a replayed callback that could extend access without a new sync. Added that case and rechecked the distinction between the local deadline and confirmed expiry. No runtime or model checks ran for this revision.

December 20, 2026 · source `dc94bdba2` on #754. Reviewed newest-first undo across 02–04 and the roadmap.

- An independent reader flagged ambiguity between typing directly in the parent and accepting a second child. Separated the two cases and checked the dates after each undo.
- Independent technical review identified typing during a suspended undo. Added a check for newer draft changes even when the latest commit ID is unchanged. Rechecked the transport case with the removed child last. The completed experiments did not model pending undo.

December 20, 2026 · source `93067a9db` on #754. Reviewed complete first sync in 02–04.

- An independent reader asked why setup waits for an old GPS sample. Added the missing Ontario day in the first report and compared a new phone with a returning tablet.
- Independent technical review found that an existing account can also require recorder consent before admission. Added both cases, checked the order of verification and consent, and clarified how a region change during download reaches setup. Proving that order against a transport and modeling the download remain open. No runtime or model checks ran for this revision.

December 20, 2026 · source `04b61cc4c` on #754. Reviewed first sync catch-up across 02–04.

- An independent reader understood the target as the latest save at launch. Defined it at the second check and compared opening immediately after that pass with waiting for another pass.
- Independent technical review identified a delayed reply that still describes a valid older history. Added a freshness check and distinguished skipping a sample from retaining it for replay. Rechecked the four outcomes and links. Measurements and model checks remain future work.

December 20, 2026 · source `43a46121c` on #754. Reviewed model history in 02–04.

- An independent reader asked what `Current.json` contains. Clarified the pointer and when fixtures freeze. Compared a reverted merge with a closed PR that had already shipped a build.
- Independent technical review found that reverting an exclusion could silently change totals even with the bytes preserved. Added that case and a local install followed by a download. Kept 03 independent of 02 by integrating the bundle in 04. Rechecked the example, dependencies and links. No generator, CI or runtime changes.

December 20, 2026 · source `85b2ccd33` on #754. Reviewed development recovery in 02–04.

- An independent reader thought development replacement required expiry. Clarified why a recently synced copy can qualify and when uncertain uploads still block replacement.
- Independent technical review found a late upload accepted during replacement and a field ID reused across abandoned PRs. Added both cases and rechecked the distinction between published and local data. No runtime or model checks ran.

December 20, 2026 · source `bd49be560` on #754. Reviewed manual Development cleanup in 04. An independent reader found a stale question about pre-merge models. Updated Q-04 and the checkpoint. Independent technical review confirmed the scope still agrees with 02–03 and shipped safeguards. No runtime or model checks ran.

December 20, 2026 · source `0a0bd78b9` on #754. Reviewed field compatibility, the March 9 comparison and the first transition across 02–04.

- An independent reader distinguished schema revision 004 from data version 7 after clarification. Added a March 14 save after the March 12 export and compared reports at the same revision.
- Independent technical review led to holding the incoming March 9 edit constant, retrying a stale date patch after a color clear and rejecting an older export even if it reaches the service first. Rechecked the two histories, backup snapshot boundaries and approval checks. No code, model runs or personal data were involved.

December 21, 2026 · source `6f737a003` on #754. Reviewed hidden edits and the stay preview across 02–04.

- An independent reader found that comparing the displayed draft could turn the restored arrival into a new edit. Separated deliberate changes from the preview and rechecked [Save and Cancel](04-where.md#prove-one-workflow-before-moving-the-rest).
- Independent technical review identified a possible move of the previous stay and a wrong companion date that could pass a check of the final dates. Added and rechecked the neighbor, stale preview and [original arrival revision](03-transport.md#two-deliveries-of-march-9) cases against the existing preview and replay. The earlier models do not exercise this policy. No Swift or model checks ran.

December 21, 2026 · source `bbafb6d26` on #754. Reviewed acceptance of displayed stay dates across 02–04.

- An independent reader asked how a successful fallback could prompt for a decision. Clarified the separate context test, labeled the two arrival edits and rechecked the [retry comparison](03-transport.md#two-deliveries-of-march-9).
- Technical review identified a possible unintended move of the previous stay after a [preview refresh](04-where.md#prove-one-workflow-before-moving-the-rest). Checked the refreshed arrival's author and the neighbor against the existing preview logic. Isolated the losing departure case from explicit resolution so those decisions cannot mask each other. These are proposed checks. No Swift or model tests ran.

December 21, 2026 · source `ed711dc5c` on #754. Reviewed [01b](01b-equivalence.md) for execution. An independent reader prompted a direct comparison of two writers extending the same stay. Independent technical review caught that sharing an already authored save could hide a missing alternative. Required each reader to recover its own preview inputs and rechecked the revised comparison. Only the bounded experiment is ready.

December 21, 2026 · independent model review against `9a30bc979` identified a shared helper that could give both readers the same incorrect decision. Added literal expectations for the original arrival, decision authorship, time, selected revisions and reviewed IDs. A separate control drops one hidden arrival and fails only the preview comparison. Reran all cases. The [evidence](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) covers the proposed date example with complete inputs.

December 21, 2026 · source `736de1d5c` on #754. Reviewed [whole-tree retention](#when-can-a-commit-tree-retire) in 02, 03 and the roadmap. An independent reader asked how one unchanged stay can survive retirement and which Spain edits to compare. Linked the large import, compared the two single-save histories and rechecked both passages. Independent technical review caught that a newer field could appear to excuse a missing child. Clarified that readers may skip displaying an earlier state while still needing to recover the retained tree. Checked catch-up, retries and acknowledgement. [03](03-transport.md#retire-a-whole-commit-tree) now records why the earlier visibility check is insufficient and which cases to model next. No implementation or new model checks.

December 21, 2026 · source `a0b944852` on #754. Reviewed [commit transfer](03-transport.md#send-one-outer-commit) in 02–04 and the roadmap. An independent reader mistook two queued saves for competing moves. Kept the retry beside Spain and Italy and compared the same calendar under both encodings. Independent technical review caught that requiring every old part after retirement would defeat the large import example. Rechecked [Q-06](#q-06) against retained trees and checkpoint recovery. The earlier models and byte counts do not verify this proposal. No new implementation or trial.

December 21, 2026 · source `b34caf355` on #754. Reviewed [validation inputs](02-local-contexts.md#what-travels-with-an-edit) across 02–04. An independent reader flagged an ambiguous table reference and a missing March 5 outcome. Named the invalid merge and rechecked the linked dates in both calendars. Independent technical review caught a decision that still relied on fetching its selected values. Updated the [explicit choice](03-transport.md#recover-without-syncing-an-issue) and checked incomplete delivery separately from a missing declaration input and a pending scope check. Design only.

December 21, 2026 · source `997139cd9` on #754. The short transaction wrote two dates without carrying the confirmed choice. Revised it to use the [same declaration](02-local-contexts.md#declaring-a-linked-move) as the sheet. An independent reader also flagged the source link and a confusing switch between test cases. Linked to the confirmed participants and separated the expected outcomes for an excluded neighbor and a linked move. Checked both paths by inspection. The API remains open.

December 21, 2026 · source `7cf4fbdcd` on #754. Reviewed [ownership](02-local-contexts.md#who-owns-a-stay) and [actions](02-local-contexts.md#declaring-a-linked-move) across 02–04 and the roadmap. An independent reader flagged the apparent shared array and ambiguous sheet undo. Clarified independent storage and traced the action inside the sheet. Independent technical review identified the need to create owners in the [initial import](04-where.md#start-one-history-from-one-verified-export) and force the split in both date histories. Rechecked the export fields and specified a later arrival edit for both [checkpoint comparisons](03-transport.md#retire-a-whole-commit-tree). These are proposed checks. No experiment ran for this revision.

December 21, 2026 · source `67fcb30d8` on #754. Reviewed [action validation](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) across 02–04. An independent reader flagged ambiguity between an unsaved draft and a retry. Separated those cases and rechecked them. Independent technical review caught that [Where initially selects both stays](04-where.md#prove-one-workflow-before-moving-the-rest). Checked the editor and clarified which endpoint the traveler leaves unchanged. The proposed checkpoint comparison remains unverified.

December 21, 2026 · source `e0b0babc8` on #754. Reviewed [the revision levels](02-local-contexts.md#what-each-revision-tells-us) across 02–04. An independent reader flagged the switch between undoing and keeping sheet B. Separated the examples and gave both sheets a concrete vector. Independent technical review identified possible reuse of a [restored writer’s counter](03-transport.md#test-a-forced-resync) and a checkpoint test that could pass on duplicate handling alone. Added both cases, rechecked the fallback and kept the Mac eligible to sync. Checked links and phase dependencies. The proposed representation and storage cost remain unverified.

December 21, 2026 · source `a2f08b116` on #754. Reviewed [the losing date](02-local-contexts.md#what-if-the-tablet-loses-the-date) across 02–04. An independent reader needed the overview to see which choices remained open. Clarified the provisional result beside the comparison and the declaration question beside the manual day. Checked the example against Where’s reporting rules. Independent technical review found no material issues in the revised cases. The linked replay and checkpoint checks remain proposals.

December 21, 2026 · source `f5802edfe` on #754. Reviewed [whole objects and membership](02-local-contexts.md#which-changes-compete) across 02–04 and the roadmap. An independent reader flagged ambiguous ownership and reselection. Specified references, separated retries from observed removals and concurrent additions, and rechecked both list outcomes. Independent technical review caught a possible lost manual note and a timestamp-only rule that could pass the original checks. Rechecked the revised manual-day example and [clock rollback](03-transport.md#replay-a-list-on-two-devices). Checked links and phase dependencies. The new cases remain untested.

December 21, 2026 · source `8fb36d05f` on #754. Reviewed [concurrent membership changes](02-local-contexts.md#does-france-stay-a-favorite) in 02 and 03. An independent reader flagged a possible confusion between a retry and a new selection. Separated the runs. Independent technical review found that the original cases could pass after losing an addition during compaction. Added a [checkpoint after both additions](03-transport.md#replay-a-list-on-two-devices). Both reviewers rechecked the example. Verified links and dependencies. The new replays and bounded comparison remain design work.

December 21, 2026 · source `3d6e8d2fa` on #754. Reviewed [explicit links](02-local-contexts.md#which-fields-does-the-action-link) across 02–04. An independent reader flagged which edit releases the move and which histories to replay. Named the arrival and separated starting dates from delivery order. Independent technical review identified two ambiguous checks. Rechecked the [March 12 to 13 release](03-transport.md#retire-a-whole-commit-tree) and made the [compatibility fixture](04-where.md#when-to-freeze-the-model) change the note’s membership in the link. Checked the editor’s neighbor choices, links and dependencies. The declarations and replays remain unimplemented.

December 21, 2026 · source `9d6377ba5` on #754. Reviewed [one save with two links](02-local-contexts.md#one-save-two-shared-days) in 02–04. An independent reader needed the Mac’s starting date to judge the split. Compared both starting dates and rechecked the examples. Independent technical review confirmed the valid child order and stale preview check. Clarified consecutive travel days and when the Mac can detect the conflict. Rechecked [the upgrade case](04-where.md#when-to-freeze-the-model), phase dependencies and links. The editor tests establish preview behavior only. The sync and checkpoint cases remain proposals.

December 21, 2026 · source `cbf5b8dc4` on #754. Reviewed [one reschedule action](02-local-contexts.md#when-to-use-one-action) across 02–04. An independent reader needed the starting stays for partial delivery and a clearer return to the successful save after the stale preview case. Added both and rechecked the two orders. Independent technical review found no remaining issues against Where’s draft validation, preview and commit rules. Checked links and phase dependencies. The action sketch and transfer cases remain untested.

December 21, 2026 · source `3e5cf19c3` on #754. Reviewed [one publication point per history](03-transport.md#one-publication-point-per-history) across 03 and 04. An independent reader flagged ambiguity about when the missing changes were published. Clarified the [required and later samples](04-where.md#use-the-existing-launch-gate) and rechecked delivery and restart. Independent technical review identified a v7 activation without a new batch. Added that race and compared losing the reply when either writer won 42 before compaction. Checked links and phase dependencies. Freshness, recovery and contention remain unverified.

December 21, 2026 · source `68d034df2` on #754. Reviewed [online creation](03-transport.md#establish-an-empty-history) across 02–04. An independent reader asked whether creation could substitute for first sync. Named both checks in 02. Independent technical review identified loss of the head after creation. Added and checked recovery for a queued edit and a new phone, and both orders of the import race. Linked the open region choice to [Q-04](#q-04). Checked links and phase dependencies. No implementation or model runs.

December 21, 2026 · source `0451a8002` on #754. Reviewed [Account initialization](03-transport.md#publish-the-first-account-tree) and [initial region picks](04-where.md#when-two-devices-choose-regions) across 02–04. An independent reader flagged ambiguous lookup timing and draft visibility. Clarified admission and compared Ontario before and after Québec commits. Independent technical review identified a possible dependency on recorder consent. Separated proposed recovery from required behavior and rechecked the existing consent exception, first-save test and picker limit. Checked links and phase dependencies. The recovery protocol and concurrent saves remain untested.

December 21, 2026 · source `d164261ec` on #754. Reviewed [initialization without recording](04-where.md#can-a-device-initialize-without-recording) across 02–04. An independent reader questioned what compatible means before the first tree. Compared v6 and v7 requirements without choosing the starting version. Independent technical review caught ambiguity in the consent exception and a missing first-run case. Added a tablet with both choices unset. Rechecked the existing viewer and new installation against Where’s eligibility and launch checks. Verified links and dependencies. No runtime or model verification of the new cases.

December 21, 2026 · source `74b6b3444` on #754. Reviewed [the starting minimum](03-transport.md#which-data-version-starts-a-history) across 02–04. An independent reader flagged an assumption about upgrade authority. Clarified that a newer device must wait if it cannot initialize under the accepted rules. Independent technical review found a potential deadlock after a mid-setup update and a missing import case. Added the [open recovery decision](#q-04) and checked both race outcomes and the approved import against the version and launch rules. Checked links and dependencies. The new cases remain untested.

December 21, 2026 · source `7e8beb4c6` on #754. Reviewed [atomic initialization](03-transport.md#publish-the-first-account-tree) across 02–04. An independent reader flagged confusion about which children start empty. Labeled the populated tree and rechecked a delayed Regions child. Independent technical review identified the update after sending a v6 request with an unknown outcome. Added the dropped request and both orders of the delayed request against a new v7 proposal. Checked the import, first download, links and phase dependencies. Atomic publication remains unverified.

December 21, 2026 · source `fbbc3c944` on #754. Reviewed [upgrade authorization](04-where.md#when-can-a-tablet-upgrade-an-existing-history) across 02–04. An independent reader flagged prompt timing. Clarified first sync and the open question after cancellation. Independent technical review found missing cases for denied location permission and an account that returns. Rechecked both against Where’s eligibility and session rules. Checked links and dependencies. The [existing model](../../Specifications/Where/CompatibilityPublication/README.md#assumptions-properties-and-bounds) assumes fixed eligibility. Both upgrade paths still need verification.

December 21, 2026 · source `7c7a6fb9c` on #754. Reviewed [waiting for an upgrade](04-where.md#waiting-for-another-device) across 02–04. An independent reader found “viewer” ambiguous. Named the tablet and illustrated how totals could differ. Independent technical review caught an ambiguous update instruction after concurrent creation. Rechecked both winners, [receipt matching](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift#L73-L76) and pending edits. Checked links and dependencies. The proposed reopening cases still need verification.

December 21, 2026 · source `3a762e60a` on #754. Reviewed [Wait after a permission change](04-where.md#when-the-tablet-becomes-eligible-to-record) across 02–04. An independent reader asked whether GPS had to be running. Clarified [how Where checks eligibility](02-local-contexts.md#who-authorizes-an-upgrade) while locked. Independent technical review found no material issues. Checked the choice across restart, account switches and retry by inspection, plus links and dependencies. The proposed [publication checks](03-transport.md#authorize-a-data-version-upgrade) still need a model with changing eligibility.

December 21, 2026 · source `ff39693fa` on #754. Reviewed [model migrations](#migrating-a-stay-across-versions) across 02–04. An independent reader flagged ambiguity between schema revisions and data versions. Named both model snapshots and made the CI example self-contained. Independent technical review identified [two edits that only together create a visit](03-transport.md#the-same-edit-on-either-side-of-an-upgrade) and [date windows](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L82-L91) that touch without fixing both endpoints. Added both cases and checked the requirements, links and dependencies. Existing experiments do not verify migration behavior.

December 21, 2026 · source `b706cc249` on #754. Reviewed [independent local migration](03-transport.md#one-upgrade-independent-local-migrations) across 02–04. An independent reader flagged ambiguous wording about uploads. Clarified how the queue handles a lost receipt. Independent technical review found that an old edit could target a stay already converted into a visit. Added the March 11 extension against both checkpoints at 40. Checked links and dependencies. The proposed migration and checkpoint checks remain unverified.

December 21, 2026 · source `286e8ba09` on #754. Reviewed [validation before publication](03-transport.md#validate-the-history-before-publishing) across 02–04. An independent reader flagged ambiguous failure timing. Paired a failed conversion before publication with a failed installation after acceptance. Independent technical review identified a missing check for installation while locked. Added a lost reply and delayed verification through restart. Checked links and dependencies. The existing publication model does not verify this sequence.

December 21, 2026 · source `8dc845a2c` on #754. Reviewed [migration failure policies](02-local-contexts.md#how-a-migration-handles-failure) across 02–04. An independent reader requested a concrete fallback and a later rename. Checked Where’s hardware name fallback and handling of unchanged nicknames. Independent technical review found that redelivery could hide loss at compaction. The [repair check](03-transport.md#quarantine-through-a-checkpoint) now starts from the checkpoint alone and delays duplicates. Checked links and dependencies. Existing models do not verify quarantine or repair.

December 21, 2026 · source `e2206d700` on #754. Reviewed [repair after an edit](02-local-contexts.md#when-a-quarantined-value-can-return) across 02–04. Checked Where’s normalization tests and the two checks that skip unchanged nicknames. Independent reader review clarified the untouched and cleared histories. Independent technical review distinguished a new competing revision from a timestamp change. Added [clock rollback and delayed delivery](03-transport.md#quarantine-through-a-checkpoint) to the proposed comparison. Checked links and dependencies. Recovery remains unverified.

December 21, 2026 · source `841c9e64b` on #754. Reviewed [published commit IDs](03-transport.md#which-commits-were-published) in 02 and 03. Independent reader review distinguished local save numbers from shared batches and clarified the storage comparison. Independent technical review caught an ambiguous upgrade order and a retry that service deduplication could hide. Rechecked who verifies batches 40 and 41 and added a separate check for sending a retry. The earlier model cannot establish these guarantees. Design only.

December 21, 2026 · source `9141570c3` on #754. Reviewed [leaving an account](#leaving-an-icloud-account) across 02–04 against session withdrawal, the location queue, recording eligibility before opening and backup rules. Independent reader review clarified which local choice is cleared and compared two identical downloads after different recording choices. Independent technical review found that clearing Wait could permit an automatic upgrade. Rechecked the [proposed rejoin exception](04-where.md#switching-icloud-accounts) against the policy table, background launch and Retry. Technical review also caught a separate import completion marker. Checked its recovery path and added a crash before switching to B. Recording policy and adapter behavior remain unverified. Design only.

December 21, 2026 · source `bb94a4780` on #754. Reviewed [local fields](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) and the open question in 04. An independent reader distinguished changing a calendar view from publishing a color. Checked region appearance, stable calendar keys and preference reset with an independent source check. Clarified the two starting views and kept the example independent of tracked membership. The declaration is illustrative. No implementation or runtime verification.

December 21, 2026 · source `e9f0261b1` on #754. Reviewed [local field retention](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) in 02 and the roadmap. Independent source review confirmed calendar identity is separate from tracking membership. Clarified what the replacement can discard. Traced one mixed save, a recreated stay and sign-out against the existing identity rules. Design only.

December 21, 2026 · source `c3636e20f` on #754. Reviewed [resuming recording](04-where.md#should-recording-preferences-sync) in 02–04 against the installation context, pre-open eligibility, registration, removal and backup behavior. An independent reader asked whether replacement republishes Off. Clarified that it creates no save. Independent technical review caught the missing inverse case. Rechecked both local choices through replacement and restart and scoped the published choice in R-06 to a return after confirmed departure. No model, device or runtime checks for this design.

December 21, 2026 · source `e7abdbdff` on #754. Reviewed [upgrade retries](03-transport.md#when-recording-keeps-changing-the-history) in 02–04 against the current verification loop and publication model. Independent reader review clarified the separate checkpoint race at 40. Independent technical review identified batch 41 retiring during backoff. Rechecked the fallback to a verified checkpoint and the conditions for a later successful attempt. No new protocol checks or measurements. The existing model does not cover exhaustion.

December 21, 2026 · source `62214a89a` on #754. Reviewed [commit documents](03-transport.md#send-one-outer-commit) in 02 and 03. An independent reader flagged that two distinct saves can still depend on each other. Clarified retries. Independent technical review traced staged parts, publication, conversion and retirement. Both layouts must identify the published representation when the original and converted versions share an ID. How to verify that remains open. Design only.

December 21, 2026 · source `3ac1b886f` on #754. Reviewed [Q-08](#q-08) against Mr. Review #742 and the observation and publication rules. An independent reader asked what triggers a fetch and what each expected date means. Clarified reconnect and notifications. Independent technical review identified two ways a broken implementation could pass. Check each committed pair before observers can skip a snapshot, and withhold acceptance evidence to catch a premature queue removal. The API is illustrative. No test harness or runtime checks yet.

December 21, 2026 · source `e999022dc` on #754. Reviewed [injected dependencies](03-transport.md#inject-the-connection-into-each-device) against the device, connection and scheduler in Mr. Review #742. An independent reader asked how Where targets a part without a record name. Clarified the commit and part selection. Technical review checked the checkpoint race and found that a quiet connection can hide queued work. Explained how the world tracks work through publication and captures snapshots before observers skip them. Design only.

December 21, 2026 · source `27d4d0bd5` on #754. Reviewed [consumer merge tests](04-where.md#test-a-merge-from-where) against the field and date policies in 02. An independent reader asked when the sync helper returns. Clarified that both devices must process both saves. Independent technical review found two older examples that asked Where to inspect private queues. Moved those checks into 03 and kept the visible dates and pending status in 04. The Swift example is illustrative. No runtime verification.

December 21, 2026 · source `fd6071ba4` on #754. Reviewed [one manifest per synced outer commit](03-transport.md#verify-the-published-manifest) in 02–04. An independent reader asked whether children have separate manifests. Clarified that the entire nested tree shares one. Independent technical review checked exact retries across encoder changes, conversion after verified absence, checkpoint coverage and the calendar while a manifest is missing. These scenarios still need model and runtime verification.

December 21, 2026 · source `c98693e5d` on #754. Reviewed [recovery during download](03-transport.md#when-a-download-outlives-its-commit) in 02 and 03 against ordinary refresh and expiry. Reader review clarified that the count concerns retained trees even though published IDs survive. Technical review confirmed that cleanup requires verified coverage and that eligible edits survive. Checked the illustrative counts. Neither the schedule nor the rate of this race has been measured. Design only.

December 21, 2026 · source `f36948b6a` on #754. Reviewed [ordinary refresh](03-transport.md#when-a-download-outlives-its-commit) against the restart and expiry cases in 02 and 03. Clarified that the tablet can download the full checkpoint. Rechecked that only verified coverage allows cleanup and a delayed part cannot trigger expiry. No change to the safety rules or runtime evidence.

December 21, 2026 · source `f79ce85f2` on #754. Reviewed the [discard callback](02-local-contexts.md#notify-the-app-about-discarded-saves) in 02–04. Independent review highlighted why visible dates cannot establish loss. Added the mixed queue case and checked it with the published date changed back. A second review found no material issues with access or delivery. Rechecked aggregation for two discarded saves. The payload and best-effort delivery remain proposals. No runtime evidence.

December 21, 2026 · source `bb114499e` on #754. Reviewed [checkpoint reuse](03-transport.md#reuse-unchanged-checkpoint-parts) in 03. An independent reader followed B without A and identified which parts survive. Technical review found two cleanup races. A later checkpoint could restore a dropped identity or inherit a part from a publisher that lost its reply. Rechecked the fresh identity rule and added the second case to the proposed PlusCal and adapter checks. The existing model assumes private copies. Design only.

December 21, 2026 · source `66292e50f` on #754. Reviewed [checkpoint placement](03-transport.md#how-to-group-checkpoint-data) against full first sync, local reads and Where’s GPS correction tests. Independent review checked the example and suggested a trip whose stays change together. Clarified the reconnect and kept part positions in the manifest. Recomputed the three replacements versus one for the same twelve samples. This is an illustration, with no measured performance result or new public API.

December 21, 2026 · source `c01b45aa3` on #754. Reviewed the [checkpoint placement decision](03-transport.md#how-to-group-checkpoint-data) against manifest verification and WhereCore’s model declarations. Separated ownership from the candidate layout. Added a comparison across different part sizes. The packing costs and shared cleanup remain unverified.

December 21, 2026 · source `8f2dd97a2` on #754. Reviewed [offline renewal](03-transport.md#when-can-a-device-edit-offline) in 02–04 against first sync, expiry and pending uploads. Independent review flagged the distinction between a verified copy and an older queued edit. Added the 40 and 41 case and rechecked the stay example with the tablet’s upload held. Proving eligibility on the ordinary path remains open. Design only.

December 21, 2026 · source `6ea127048` on #754. Compared [the proposed API](WhereModel.swift) with WhereCore’s stay, editor, recording and region types and the behavior in 02 and 04. Independent review caught a broader edit losing an arrival, a preview with unchanged visible dates going stale and an observer dropping its result. Narrowed the example to one shared day, bound the preview to its participants and returned the observation. Kept the recording interval local and made saved appearances complete. Swift parsing and formatting check the example’s syntax and style. The macros, type checking and runtime behavior remain unverified.

December 21, 2026 · [#754](https://github.com/kyleve/Stuff/pull/754) head `85dab78bd`, feedback read December 22 at 03:13 UTC. Matched all five threads to [Q-09](#q-09). Reviewed both Swift examples against the launch gate, service assembly, scoped transactions and correction identities. Independent review caught an unreachable join-only choice and service assembly before setup. Made the creation policy explicit and passed the admitted root through WhereServices. Swift parsing, formatting and plan checks cover only the proposals. Registration diagnostics, migration waits, revocation and task isolation still require executable evidence.

## Review and delivery

[Planning PR #754](https://github.com/kyleve/Stuff/pull/754) carries these revisions for [STU-391](https://linear.app/kve/issue/STU-391). The [completed experiment](01-replay.md#progress-and-resume-point) retains its December 19 revision. The December 20 design revisions before compaction apply to outlines 02–04. The compaction revision covers 01a and updates outlines 02 and 03. Subsequent design decisions in 02–04 postdate 01a's checks. The equivalence revision covers 01b and adds the resulting checks to outlines 02 and 03. The whole-tree decision revises those two outlines. The commit transfer and validation input revisions cover outlines 02–04. The declaration revision covers outlines 02 and 03. Ownership, validation lifetime and shared revision history apply to outlines 02–04. The merge granularity decision covers outlines 02–04 and the roadmap. The decision about concurrent edits to one membership updates outlines 02 and 03. The explicit field declarations, two independent links and single reschedule action cover outlines 02–04. The shared publication point covers outlines 03 and 04. Online creation, the shared Account tree with independent region choices, initialization without recording, the starting data version, atomic initialization, upgrade authorization, waiting for an upgrade, honoring Wait after a permission change, model migrations, independent local conversion, validation before activation, migration failure policies and quarantine recovery cover outlines 02–04.

| Decision | Named revision |
| --- | --- |
| Initial proposal | `296d6ae5-0ce7-4718-bbfe-19eb8b9a94c3` |
| December 19 storage design | `b2d66a41-a0be-467d-b64a-c32b55220c82` |
| [Merge policies](https://github.com/kyleve/Stuff/blob/6aa7a9ebf31cc78d3ff5c0250b46db99c67dd7d1/Plans/2026-12-18-cloud-sync-kit/README.md#q-02) | `93a999ee-1198-4eb4-a726-facb4a3f05d3` |
| [Explicit deletion](https://github.com/kyleve/Stuff/blob/b4b00fb98e38615ad79317f533d829be82e350c9/Plans/2026-12-18-cloud-sync-kit/README.md#q-02) | `c17c10cd-3a8b-461b-8a3d-bd34eda31092` |
| [Nested commits](https://github.com/kyleve/Stuff/blob/ce7b7330803fb15c95718ebb964be1a1153df367/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | `6f8aa01e-740f-4c0c-a91e-15546b4e9238` |
| [Commit validation](https://github.com/kyleve/Stuff/blob/5eb7494e353a473e31d15362b79ce215cf551daf/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | `8cff4d04-d47c-4731-b722-145f7c8cace5` |
| [Failure policies](https://github.com/kyleve/Stuff/blob/00303cb42b39f5d8c724b6dbae26f2b51aa96aa1/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | `92c66156-619e-46aa-9b82-ca1186b3c55e` |
| [Derived resolution issues](https://github.com/kyleve/Stuff/blob/ff6ad2265c492584bef3339d72600d964d7e4328/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | `8d747bc4-6939-48d4-b3ea-75a17beb3caa` |
| [Explicit resolutions](#q-06) | `4a1cd5c1-7eb8-442a-8203-fae116787c56` |
| [Compaction](01a-compaction.md) | `da1ed199-aaef-4a86-9065-d55db10edca3` |
| [Forced resync](#when-a-device-must-start-fresh) | `c4189c75-0254-4d8f-87f3-8cd63417d5b3` |
| [Startup access](#before-the-first-edit) | `d85fa25b-f90e-4299-ac82-6666e52cd180` |
| [Last successful sync](03-transport.md#when-can-a-device-edit-offline) | `f8b4fa9d-04ed-4b44-baa2-a22efa2fa2cd` |
| [Newest-first undo](02-local-contexts.md#rolling-back-a-child) | `088b3ee0-379d-4336-94c1-96cf300ca463` |
| [Complete first sync](03-transport.md#verify-the-first-download) | `fbbf78a1-ba0d-4425-af25-25bd17846c97` |
| [Catching up before launch](03-transport.md#when-to-stop-catching-up) | `abe938fb-9e88-4704-843d-25586d3a5d6b` |
| [Model history on main](04-where.md#when-to-freeze-the-model) | `8814e01d-98f7-4071-bf3b-47f5b07f1d41` |
| [Development copy replacement](04-where.md#replacing-an-experimental-development-build) | `e1e8d994-1f64-4e1e-afe4-7abbedd33666` |
| [Manual Development cleanup](04-where.md#replacing-an-experimental-development-build) | `e2ba91b4-95bf-4332-be1d-4997f67d9188` |
| [Field compatibility](02-local-contexts.md#adding-a-synced-field) and [first transition](04-where.md#start-one-history-from-one-verified-export) | `4f8e9b3f-b1ea-420c-ba82-3284f4940da6` |
| [Reconsidering hidden edits](https://github.com/kyleve/Stuff/blob/bbafb6d26df69cfcc04c949d454521fd8178c4df/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return) | `7eb7eaab-fd6b-4afa-9062-7bc7df89e67f` |
| [Accepting displayed stay dates](02-local-contexts.md#when-a-hidden-arrival-can-return) | `24dd0827-64b4-4e47-9a48-2b909cabcfc3` |
| [Compaction equivalence](01b-equivalence.md) | `c128a8e9-ac8f-4584-814a-5a8ce288d1ff` |
| [Whole-tree retention](#when-can-a-commit-tree-retire) | `74f40f09-3149-4a6a-989f-e96d439df36a` |
| [Outer commits as the unit of sync](#q-05) | `d398be69-c21e-4f4d-a724-9a8a4fa00380` |
| [Validation inputs in the commit](02-local-contexts.md#what-travels-with-an-edit) | `c51fb207-a089-4854-b30b-f8d9ae67ebc3` |
| [Declarative validation and behavior](02-local-contexts.md#declaring-a-linked-move) | `e7a33173-399b-4cc0-8938-979a5a851248` |
| [Ownership and validated actions](02-local-contexts.md#who-owns-a-stay) | `9bfea964-0f34-4513-8aa8-576d5b8ab824` |
| [When an action’s rule stops applying](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) | `b0ccdb86-c8bb-4512-b4ae-0d1bceaa1798` |
| [Revision levels and shared history](02-local-contexts.md#what-each-revision-tells-us) | `3c0d798f-417c-452f-8c6a-958091baa70a` |
| [When the tablet loses the date](02-local-contexts.md#what-if-the-tablet-loses-the-date) | `9c73ae43-b5f6-4c34-9125-9cbb36704e4e` |
| [Merge granularity and to-many membership](02-local-contexts.md#which-changes-compete) | `a79dcc5f-a2ef-4202-be6c-df1ac42931ca` |
| [Concurrent changes to one membership](02-local-contexts.md#does-france-stay-a-favorite) | `24c17357-fadb-47ac-b687-683a88d1b52b` |
| [Explicitly linked fields](02-local-contexts.md#which-fields-does-the-action-link) | `1cb082ab-3af9-49a3-8814-d35fbd3fab4e` |
| [One save with two independent links](02-local-contexts.md#one-save-two-shared-days) | `aef44cdc-c03c-4f9e-87ac-670380d42e19` |
| [One action for the complete reschedule](02-local-contexts.md#when-to-use-one-action) | `b95258b9-f898-421d-ada9-baaae26604f9` |
| [One publication point per history](03-transport.md#one-publication-point-per-history) | `8560f63e-f461-41bf-be55-c8ff76052f11` |
| [Online creation of a synced history](03-transport.md#establish-an-empty-history) | `0aa9fbe3-b9c1-4e36-aa53-363935af3788` |
| [One Account tree and independent region choices](04-where.md#when-two-devices-choose-regions) | `dd1a8ad9-03ab-4022-abb7-3cbd5a3fa4d1` |
| [Initialization without recording](04-where.md#can-a-device-initialize-without-recording) | `99a594d2-3bdc-4176-ac4d-3945c7f94bde` |
| [Starting data version](03-transport.md#which-data-version-starts-a-history) | `b62630d3-751e-4249-b10a-ec1c2fb9e9c9` |
| [Atomic initialization](03-transport.md#publish-the-first-account-tree) | `c8aaadf4-6ca7-4618-824d-8747dcf022b0` |
| [Upgrade authorization](04-where.md#when-can-a-tablet-upgrade-an-existing-history) | `e05fcc78-e389-4e45-bf3b-40028eb000eb` |
| [Waiting for an upgrade](04-where.md#waiting-for-another-device) | `0b6042ef-b4d2-4689-a9cd-2751bd7b3c2a` |
| [Wait after a permission change](04-where.md#when-the-tablet-becomes-eligible-to-record) | `1d268b6c-661d-49da-9a81-4e3d6e1f5b47` |
| [Migrations on domain objects](02-local-contexts.md#migrate-ordinary-domain-objects) | `511661a4-2658-4898-8248-afd73d7eb381` |
| [Independent local migrations](03-transport.md#one-upgrade-independent-local-migrations) | `b2a3654a-ae55-4c2f-aa2c-a2a0f8efd7b4` |
| [Validation before activation](03-transport.md#validate-the-history-before-publishing) | `297cadaa-4b65-44f8-8dfd-f7cf3acc3037` |
| [Migration failure policies](02-local-contexts.md#how-a-migration-handles-failure) | `466e86b8-23ff-440a-9c9d-56a7d7c874af` |
| [Quarantine recovery](02-local-contexts.md#when-a-quarantined-value-can-return) | `dc03ba25-611e-4d46-b2f7-81ddcc4b62e2` |
| [Published commit IDs in 02 and 03](03-transport.md#which-commits-were-published) | `4d45a1c6-e7f0-4201-b63d-e47f8728b499` |
| [Account departure in 02–04](03-transport.md#when-the-icloud-account-changes) | `3e956024-2875-4802-86a4-4f8dd3cabd36` |
| [Local fields and the recording question in 04](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) | `d7398046-e5a4-4db6-b3f1-49de17a0ec46` |
| [Local field retention in 02](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) | `db5fea91-9abf-4faa-bd5d-28c921cfe0bd` |
| [Recording on return in 02–04](04-where.md#should-recording-preferences-sync) | `747a0de4-633c-46aa-a22c-7f503983861b` |
| [Upgrade retries in 02–04](03-transport.md#when-recording-keeps-changing-the-history) | `4d66348b-7533-46b6-a1d3-55856bcb286a` |
| [Commit documents in 02 and 03](03-transport.md#send-one-outer-commit) | `d2c730ad-7158-4aba-8f51-d02e4293cf7c` |
| [Multi-device integration tests in 03 and 04](#q-08) | `59d0a9bf-4b41-4e87-afff-a1b647e1a19c` |
| [Injected dependencies in 03 and 04](03-transport.md#inject-the-connection-into-each-device) | `3468178f-55f1-4809-b54b-93207ff63d12` |
| [Consumer merge tests in 03 and 04](04-where.md#test-a-merge-from-where) | `52501649-a743-4360-afd3-6b99d86cb533` |
| [Manifests and exact retries in 02–04](03-transport.md#verify-the-published-manifest) | `d15ad3d9-8e4f-4b8a-8644-86972e45b1e6` |
| [Checkpoint recovery during delivery in 02 and 03](03-transport.md#when-a-download-outlives-its-commit) | `f748bd19-0b2a-41d2-bf86-33f29d2ce176` |
| [Ordinary refresh for interrupted downloads in 03](03-transport.md#when-a-download-outlives-its-commit) | `113f3550-89da-418c-bccd-e277aacd7779` |
| [Discarded save notifications in 02–04](02-local-contexts.md#notify-the-app-about-discarded-saves) | `375d0e71-01e2-4e93-bf7a-7fc8623ab619` |
| [Complete checkpoint manifests and shared parts in 03](03-transport.md#reuse-unchanged-checkpoint-parts) | `4b7b4028-80b4-4c05-a7ef-fddc64819938` |
| [Internal checkpoint grouping proposal in 03](03-transport.md#how-to-group-checkpoint-data) | `e0b908f2-4d1a-4483-9d8a-bfa8218fdc87` |
| [CloudSyncKit owns checkpoint placement in 03](03-transport.md#how-to-group-checkpoint-data) | `2dad0f06-d910-4be4-9d2c-54afc2b1db45` |
| [Offline access with pending uploads in 02–04](03-transport.md#when-can-a-device-edit-offline) | `5a7ab9c1-a190-4bd9-be62-b9892ade4e76` |
| [Where model and editor proposal in 02 and 04](WhereModel.swift) | `fa22dd01-f53e-4366-99fb-a31c264bd568` |
| [First API review and database proposal in 02 and 04](WhereDatabase.swift) | `48c093be-6a3f-4409-95d3-72fb49a09032` |
