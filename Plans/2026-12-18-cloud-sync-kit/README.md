# CloudSyncKit for Where

A traveler changes the destination of a stay on their iPhone. Their offline iPad still shows the old destination when they extend the trip. Both saves succeed. Today, choosing either complete stay can discard a deliberate edit.

WhereCore declares what changes mean and reads current values through a context. In the proposed design **CloudSyncKit** queues each [immutable outer commit](03-transport.md#send-one-outer-commit), exchanges it with other devices and merges the edits into indexed local values. [Verified checkpoints](#when-can-a-commit-tree-retire) can replace covered history. The app checks [access at startup](#before-the-first-edit) before offering an editor, even offline.

**Under review** · [Open the database](WhereDatabase.swift), then [move a shared day and undo it](WhereModel.swift). Both are Swift sketches outside the build. Design [the public API](#q-09) first, then compare [local stores](#q-12) behind the same calls.

**What the experiments found** · The first [replay](experiment-results.md) kept independent edits, but [two complete deliveries](experiment-results.md#when-every-edit-has-arrived) still left valid changes waiting. The [handoff check](01a-compaction.md#what-the-race-showed) showed how a checkpoint can erase a later save. The [equivalence check](01b-equivalence.md#what-the-comparison-showed) found that even a losing edit can carry a decision worth preserving. Neither bounded model settles the new replay failures.

## Review focus

- [One move, two devices](#q-15) When can the phone confirm the move if [two GPS fixes are still waiting](02-local-contexts.md#how-can-a-caller-follow-publication)?
- [A stalled upload](#q-16) Can the tablet publish a region choice while the phone keeps [recording fixes locally](04-where.md#can-recording-continue-while-a-move-waits)? Which edits can appear in a checkpoint?
- [Evidence for a model change](#q-20) Which checks can CloudSyncKit supply from model declarations? How would we catch an older writer dropping a new field when it edits a different one?
- [Models outside Where](#q-21) Which assumption about editing or syncing would a to-do or notes app challenge? Would the shared API let its developer express the intended result?
- [A missing CloudKit zone](#q-18) Could an automatic retry restore trips the traveler deleted in Settings? What if they were recovering the account instead?
- [The API Where needs](02-local-contexts.md#design-the-public-api-first) Would moving a shared day or reading a day of GPS history look different to the caller if the database changed?
- [One stay on two screens](04-where.md#two-forms-for-the-same-stay) Does choosing Spain update both labels immediately? Can a separate sheet cancel its own edit without disturbing either screen?
- [A ready replacement](04-where.md#what-can-where-show-when-a-prompt-changes) The traveler changes March 12 to 13 and then 14. What prevents a delayed tap from accepting the 13th?
- [Saving a sheet opened on Spain](04-where.md#which-trip-does-a-summary-show) When should Reset take the trip back to France? Compare the same date edit with Spain still private and with Spain already staged.
- [Spain with unfinished dates](02-local-contexts.md#which-projection-should-the-caller-request) Can an invalid stay on page two stop page one from displaying? Can the editor [report and clear the error](04-where.md#query-a-trip-while-editing) while the traveler keeps editing?
- [A snapshot held across a sync](02-local-contexts.md#when-does-a-snapshot-advance) What should Show Latest Changes do with an accepted sheet? A new neighbor can change which stays a move would affect.
- [Spain twice](02-local-contexts.md#how-can-the-editor-recognize-a-retry) Can the editor recognize a repeat submission after the traveler has picked France again?
- [Reset or Undo?](02-local-contexts.md#what-does-reset-restore) What should the next edit use as its starting point after a reset? The form follows the editor, while a detached copy keeps its own history.
- [A shared query](02-local-contexts.md#one-query-for-three-uses) How do the two queries distinguish primary choices from retained regions? Making France non-primary must preserve earlier GPS matches.
- [Registering the model](02-local-contexts.md#describe-the-sync-model) Should a database list every type or follow declared ownership from `Account`? An empty collection still needs a registered child type.
- [Moving the shared day](02-local-contexts.md#which-context-does-a-model-method-use) Can the caller tell which context it edits after the traveler confirms? A late callback must never write into a different editor.
- [Opening Where](04-where.md#use-the-existing-launch-gate) What happens if the account changes during setup? Using an earlier permission with a newer store could open the wrong history.
- [Receiving every edit](experiment-results.md#when-every-edit-has-arrived) What would let the receiver reconsider two dependent corrections together? Retrying the same complete delivery can still leave the wrong dates visible.

## Planning checkpoint

**December 29, 2026 · Phase 02 design** · [STU-391](https://linear.app/kve/issue/STU-391) · [#754](https://github.com/kyleve/Stuff/pull/754). The owner asked to include [reusable TLA+ specifications](#q-20) in the options for checking behavior across model revisions. [Q-21](#q-21) adds independent app models to consider during API design and framework testing.

**Next discussion.** Use [the same edits in both directions](04-where.md#what-needs-a-new-check) to decide when a model can inherit a check and what its author must still verify. When revisiting [the caller API](#q-09), choose the first assumption to test [outside Where](#q-21). Review the API before [comparing local stores](#q-12). Resolve [zone loss](#q-18) before adopting recovery behavior. [02–04](#execution-order-and-planning-horizon) remain outlines. No library implementation, personal export, live sync or rollout is authorized here.

## Execution order and planning horizon

| Phase | Outcome | Status and next use |
| --- | --- | --- |
| [01](01-replay.md) | Replay offline edits and measure revision costs | Complete. Keep the [failed deliveries](experiment-results.md#when-every-edit-has-arrived) as controls. |
| [01a](01a-compaction.md) | Check handoff between history and a checkpoint | Complete. Replay [ten failure traces](../../Specifications/Where/CloudSyncKitCompaction/README.md#failure-traces-to-replay) against publication. |
| [01b](01b-equivalence.md) | Compare full and compacted histories | Complete. Carry [eight failures and seven witnesses](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) into storage checks. |
| [02](02-local-contexts.md) | Edit and observe local values | Outline. Design [the public API](#q-09), then compare [local stores](#q-12) against it. |
| [03](03-transport.md) | Verify CloudKit delivery and recovery | Outline. Investigate [CKSyncEngine](#q-03) and reproduce stalled delivery in the [test world](03-transport.md#simulate-sync-across-devices). |
| [04](04-where.md) | Adopt CloudSyncKit in Where | Outline. Require local and transport evidence before the [first rehearsal](04-where.md#start-one-history-from-one-verified-export). |

The current horizon is the **caller experience in 02 and 04**. The results of 01, 01a and 01b inform both 02 and 03. We can refine 02 and 03 independently. Transport probes can start separately, but replay through the actual save and merge paths in 03 needs those parts of 02. Adoption in 04 depends on both. Each numbered page owns its next checks.

## What remains to settle

| Decision | What is still missing |
| --- | --- |
| [Q-09 · Public API](#q-09) | Settle observation recovery, retries, editor refresh, context access, lifetime declarations, query composition and model registration. |
| [Q-20 · Model verification](#q-20) | Decide which checks a model can inherit from CloudSyncKit and when a change needs a new check. Compare both directions across versions. |
| [Q-21 · Independent app models](#q-21) | Choose which models and scenarios would expose assumptions specific to Where. Revisit them as the API and implementation evolve. |
| [Q-17 · Shared store](#q-17) | Recover extension writes when the main app misses a notification. |
| [Q-18 · Missing zone](#q-18) | Distinguish a purge in Settings, encrypted-data recovery and an unexplained absence. |
| [Q-19 · Newly readable fields](#q-19) | Check a compatible in-place upgrade with no new server changes. |
| [Q-14 · Saved calculations](#q-14) | Identify what lets a device trust a saved result after delayed delivery or restart. |
| [Q-12 · Local persistence](#q-12) | Compare local-only SwiftData and direct SQLite against the same calls, recovery checks and workloads. |
| [Q-06 · Complete delivery](#q-06) | Reconcile the [two stalls](03-transport.md#can-a-complete-set-of-commits-still-stall) and preserve decisions through checkpoint cleanup. |
| [Q-04 · Access](#q-04) | Verify the first download, pending migrations, expiry and account changes across interrupted syncs. |
| [Q-03 · Transport](#q-03) | Demonstrate complete delivery and recovery with the [candidate transport](03-transport.md#which-work-belongs-to-the-library) before adoption. |
| [Q-07 · Large files](#q-07) | Deferred until attachment measurement. Identify the exact file version a commit needs. |
| [Q-10 · Backups](#q-10) | Decide which evidence [a merged stay needs on restore](04-where.md#can-a-backup-preserve-a-merged-stay) before changing the archive. |
| [Q-11 · Storage format upgrades](#q-11) | How can CloudSyncKit change commit and manifest formats while an older device can still learn it must update? |

Start [consumer tests](#q-08) with [one merge in both orders](04-where.md#test-a-merge-from-where). Check each reader against the expected trip. Two devices can agree after losing an edit. A [later Where export](04-where.md#what-a-later-export-can-tell-us) can supply realistic starting data for the same comparison. The design work needs no personal data.

For the [first transition](04-where.md#start-one-history-from-one-verified-export), reconcile the phones and verify one final export. Use it once to start a fresh history. Every other phone downloads that history. An offline edit on a different phone must be accounted for before taking the snapshot.

## Shared decisions

The owner chose [versioned local values and immutable outer commits](#q-05). The following examples explain what Where should show. [Open questions](#what-remains-to-settle) identify the guarantees that still need evidence.

### What should survive a save?

Illustrative replay with the same starting stay, exact dates and two independent edits. The region and departure are the only fields shown.

| State | Region | Departure |
| --- | --- | --- |
| Both editors open | France | March 10 |
| Phone changes the region | **Spain** | March 10 |
| Tablet extends the trip | France | **March 12** |
| If the tablet’s whole revision wins today | France | **March 12** |
| Required result on both devices | **Spain** | **March 12** |

For ordinary mutable objects [one authored version wins](02-local-contexts.md#which-changes-compete). To-many relationships merge their additions and removals independently. **WhereCore opts `PlannedStay` into field merging** because either whole stay would lose a deliberate edit. Compare the final draft with what the person saw. Replay the intended edits in either order, including on a fresh installation. Both devices must show Spain through March 12 with each edit’s original author.

### What survives many saves?

**Read current objects locally. Sync each outer commit as a unit.** When a traveler saves a destination change and a linked date move in one editor, CloudSyncKit updates the local values and queues one [immutable commit tree](02-local-contexts.md#what-the-commit-tree-preserves) in the same transaction. The receiving device validates and applies the surviving changes together.

[Each outer commit travels as one immutable document](03-transport.md#send-one-outer-commit). Its [manifest](03-transport.md#verify-the-published-manifest) lists one part for a small document and several for a large one. The receiver verifies both sizes the same way. A stay’s synced data lives in those documents and checkpoints. There is no separate CloudKit record for the stay.

**Saving works offline.** Under [Q-15](#q-15), Where can [observe or wait for one outer save](02-local-contexts.md#how-can-a-caller-follow-publication), wait for the exact set pending when it asks, or follow the store as work arrives. GPS recording can continue throughout. Publication means the shared history accepted the commit. That alone says nothing about whether a tablet has applied it or which dates won a conflict.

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

**Publish each writer’s synced outer saves in the order they became durable.** Follow the durable queue for that writer in the current account, generation and history. One batch can take several consecutive saves from the front of that writer’s queue. If the first fails, the others wait. The phone can still [record GPS locally](04-where.md#can-recording-continue-while-a-move-waits) and the tablet can publish its own edits. This [v1 choice](#q-16) avoids asking each model to prove which later saves can safely go first. A persistent rejection can delay every subsequent upload from that writer indefinitely.

Order applies when the shared history accepts a save. [Records can still arrive out of order](03-transport.md#what-breaks-if-a-save-goes-ahead). Keep the original revision the person edited, even when every save has arrived.

Try one local store with three kinds of data.

| Data | How long it matters |
| --- | --- |
| Current values, field revisions and eligible alternatives | Keep the [hidden March 9 arrival](02-local-contexts.md#when-a-hidden-arrival-can-return) while it can still affect the result. Editing a destination 100,000 times should not require reading 100,000 prior values. |
| Published commit trees, pending exports and partial imports | [Retire whole trees](#when-can-a-commit-tree-retire) once their effects are covered. Retain pending work through ordinary refreshes and retries. A late acknowledgement cannot retire newer work. |
| Tombstones, ownership and compatibility evidence | Keep as long as an old writer or returning installation could still need them. A drained queue alone proves nothing about that. |

This revises the December 19 plan to transfer mutable objects. The [original proposal](https://github.com/kyleve/Stuff/blob/2de4d09d7ada59c5f65f6f866818ac213f4397a4/Plans/2026-12-18-mr-sync/README.md) paired immutable commits with a separate rebuilt view. Test keeping indexed objects and commits in one local store in [02](02-local-contexts.md#save-current-values-and-pending-work-together). CloudSyncKit handles replay. Where has no general requirement to browse past edits or retain every commit permanently.

#### When can a commit tree retire?

Suppose a traveler imports 10,000 stays in one outer save. Over time, later saves replace the original values of 9,999 stays. The last stay still uses its original dates. Keeping those dates forever need not mean keeping the entire import forever.

**Keep the whole tree until a verified, published checkpoint can take its place.** Keep the original commit and every child unchanged, even when a newer value wins. Once the checkpoint preserves all surviving effects and no supported operation needs the old structure, retire the whole tree together. The untouched stay keeps its original revisions, authors and times.

A fresh reader can then use the checkpoint without rebuilding the old editor sessions. Test [what the replacement must preserve](03-transport.md#retire-a-whole-commit-tree) before choosing a format. Avoid pruning individual branches unless [measurements](02-local-contexts.md#one-stay-still-uses-the-import) show a reason to reconsider.

Each [checkpoint manifest](03-transport.md#reuse-unchanged-checkpoint-parts) lists all its parts directly. Extending a stay can reuse years of unchanged GPS samples without uploading them again. A new tablet still fetches those samples. It can rebuild the checkpoint even after the previous manifest is gone.

Remember [which outer commits were published](03-transport.md#which-commits-were-published) for as long as the history exists. Even after the import is retired and the original phone’s copy has expired, a checkpoint covering that import must still identify it as published.

A tablet can [recover a partial download](03-transport.md#when-a-download-outlives-its-commit) from the checkpoint that replaced the missing data. The phone can retire a covered tree without tracking who is downloading it. Eligible unpublished edits survive this refresh.

#### How often would compaction run?

There is no production schedule yet. The [proposed triggers](#q-06) are the age of retained history and the number of distinct published outer commits still retained across the store. Either can prompt an attempt. A bundled import counts once. Retries, child commits and individual parts add nothing. Keep the lifetime record of published IDs separate from this count so retiring a tree can bring the count down.

For illustration, start with empty history and compare 50,000 commits with 180 days of history. At one published save per hour, only 4,320 accumulate in 180 days. At one every five minutes, the count reaches 50,000 in about 174 days. These are examples of reaching the first threshold. Where’s [location updates](../../Apple/Apps/Where/WhereCore/Sources/Location/CoreLocationSource.swift#L46-L56) depend on activity. We have no measured rate of CloudSyncKit commits.

Later attempts depend on how much history each pass can retire. Dropping from 50,000 retained trees to 49,999 would leave room for just one more save. Try retiring eligible trees in batches. Measure the resulting intervals and the cost of replacement downloads before choosing a schedule or a target. The [bounded model](01a-compaction.md#verification-and-limits) starts after a trigger and checks safety.

### When a device must start fresh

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

### Leaving an iCloud account

**Confirmed sign-out or switching accounts discards that account’s local copy, including unpublished edits.** Signing back in starts with a fresh download. A trip saved only on this phone can disappear. A trip already published to iCloud returns even if the phone missed the reply. [Keep the queue](03-transport.md#when-the-icloud-account-changes) when the phone simply cannot verify identity.

[Where stops recording and withdraws access](04-where.md#switching-icloud-accounts) before cleanup. An old editor stays invalid even if the same traveler signs back in. When the same installation signs back in to the same account, [resume automatic recording](04-where.md#should-recording-preferences-sync) from its verified On preference after fresh admission if it still has Always permission and remains eligible. A new installation must confirm its own choice.

### When a new device can open Where

A traveler replaces a phone. The trips arrive first. Ontario and the other phone's recent recording activity are still downloading. The calendar might look convincing, yet Where could ask the traveler to choose regions again and suggest enabling recording on a second phone.

Wait for [the complete first sync](03-transport.md#verify-the-first-download) before making any of those decisions. Show progress and offer Retry if the download stalls.

Any [authorized, compatible device](04-where.md#can-a-device-initialize-without-recording) can create a synced history online, even with recording off. WhereCore supplies the [Account and its required children](02-local-contexts.md#who-owns-a-stay). CloudSyncKit publishes that tree, the history ID and the creator’s [declared data version](03-transport.md#which-data-version-starts-a-history) as [one atomic first commit](03-transport.md#publish-the-first-account-tree). If two devices race, the loser joins the winning history. A client below the winning minimum must update its app. A client requiring a higher version follows the [shared upgrade rules](#upgrading-an-existing-history).

A planned import supplies the tree inside its approved baseline. An offline first launch offers Retry. Local-only stores and [ordinary offline use](#before-the-first-edit) of a verified copy keep their existing rules.

Use [one shared publication point per history](03-transport.md#one-publication-point-per-history) so a reader can identify every batch it still needs. If the tablet sees publication 42 before 41, it still needs to account for 41.

Once all the initially known commits are complete, [check again](03-transport.md#when-to-stop-catching-up) and catch up through that point. If this takes a while, CloudSyncKit can try a few more passes before opening Where. Limit that extra wait so a phone recording continuously cannot keep the new device locked. Open on the latest complete, verified copy and let [ordinary sync](02-local-contexts.md#observe-a-result-across-types) continue from there.

If both devices finish that check before either saves a region, they can make [independent initial selections](04-where.md#when-two-devices-choose-regions). The phone picks Ontario and the tablet picks Québec. After sync, both display both regions.

### Upgrading an existing history

A phone records on v6 and a tablet installs v7. The tablet must never silently raise the shared minimum just because the app updated. [WhereCore’s policy](04-where.md#when-can-a-tablet-upgrade-an-existing-history) permits automatic upgrades only on eligible recording devices. Any authorized device that supports the upgrade can also ask the traveler to confirm, even if no device records. Warn that older devices will require an update and may stop recording in the meantime.

If the traveler [waits for another device](04-where.md#waiting-for-another-device), the tablet stays locked. Even a read-only report could give the wrong day count. The phone can keep recording under v6. Even if the tablet [becomes eligible to record](04-where.md#when-the-tablet-becomes-eligible-to-record), it keeps waiting across restarts. The traveler can confirm the upgrade later or let another device do it. Compatible changes such as adding a stay color keep the same data version and skip this choice.

### Migrating a stay across versions

Suppose a new Where model represents a same-day stay as a day visit. A phone saves March 10 in Ontario while offline. The traveler should see the same visit whether the save reaches iCloud [just before or just after the upgrade](03-transport.md#the-same-edit-on-either-side-of-an-upgrade).

WhereCore declares each transition using [ordinary domain objects in a migration context](02-local-contexts.md#migrate-ordinary-domain-objects). CloudSyncKit runs the steps, validates the result and handles recovery. Expect a conversion for every supported case. [CI should catch missing paths](04-where.md#check-migrations-before-merge). Every migration [declares how to handle conversion failures](02-local-contexts.md#how-a-migration-handles-failure). It can stop or quarantine the input for later repair. Quarantine allows an upgrade only if the full result, including the fallback, is valid. Only a [later declared migration](02-local-contexts.md#when-a-quarantined-value-can-return) may recover a quarantined value. Preserve intervening edits, including a deliberate clear that leaves the same text on screen.

**[Migrate on each device](03-transport.md#one-upgrade-independent-local-migrations).** One authorized upgrade tells all devices which transition applies. The phone and tablet independently turn the same stay into the same visit. Neither uploads a new edit for that conversion. A later checkpoint includes the visit, so a new phone can start from it.

**[Validate before publishing](03-transport.md#validate-the-history-before-publishing).** The initiating device must first migrate the complete shared history privately and validate the result. If the service accepts another stay from the phone in the meantime, the tablet must include it and revalidate before it can raise the shared minimum. Only after verifying acceptance can the tablet install the result. If validation fails before publication, this attempt leaves the older phone’s requirements unchanged.

If a phone keeps uploading GPS samples, [retry with backoff](03-transport.md#when-recording-keeps-changing-the-history) and [reuse unaffected validation work](02-local-contexts.md#what-can-a-retry-reuse). Bound each round of attempts. The upgrade may have to wait if another write wins every time. Other devices can keep publishing.

### Before the first edit

A traveler opens a tablet and wants to extend the trip to March 12. The last edit might have been a year ago even though the tablet synced this morning. Or the traveler might have edited the trip yesterday without syncing for months.

CloudSyncKit uses [the last successful sync](03-transport.md#when-can-a-device-edit-offline) for this copy to decide when to check in. A verified check-in counts even if nothing changed or a reconciled, eligible upload is still pending. A local save leaves `lastSuccessfulSyncAt` unchanged. Consumers must honor [the access decision](02-local-contexts.md#check-access-before-editing) at launch and on resume. A recent sync permits ordinary offline editing subject to the usual access checks.

If the time since that sync exceeds the configured retention interval, [Where shows a lock screen with Retry](04-where.md#use-the-existing-launch-gate) until the tablet checks in. History stays hidden, recording pauses and the queue stays intact. A successful sync can restore access to the same copy. If the service confirms expiry, finish [installing a verified replacement](03-transport.md#test-a-forced-resync) before offering the editor. The traveler can then save March 12 against the current trip.

**Accepted risk.** The phone could push the database past its commit limit just after the tablet synced. The tablet can still edit offline. If compaction has made its starting state unusable, a forced resync can discard that new unpublished edit. CloudSyncKit promises no minimum time during which a device can still merge.

## What crosses the boundary?

WhereCore owns the meaning of a trip, its validation rules and what the traveler confirmed. It declares stable identities, field policies and which relationships affect a result. It also supplies [the upgrade policy](02-local-contexts.md#who-authorizes-an-upgrade).

CloudSyncKit tracks changes, removes duplicates, checks compatibility and runs the rules at each commit. It owns storage, transfer and observation. The app chooses the account, store and recording authority through its existing services. Views continue to use [WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift).

In [WhereModel.swift](WhereModel.swift), start at `Account` for ownership or `PlannedStay` for merge rules. Compare [saving a single destination](WhereModel.swift#L230-L245) with [staging it in a trip editor](WhereModel.swift#L253-L280) before a sheet proposes a shared-day move. The example reuses the [existing immutable stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift), its nested types and its throwing initializer.

The three stay fields form an illustrative first version. Every synced field declares [what an older client can safely do](02-local-contexts.md#adding-a-synced-field). A later change to the meaning of an existing field can still raise the required version.

Here `Dates` holds two complete windows, each of which moves as one value. A static function can check the proposed pair before a `PlannedStay` exists. The proposed macro registers that function for every save. Each validator must name a [failure policy](02-local-contexts.md#when-a-failure-policy-runs). Even simple rejection is explicit.

[During a conflict](02-local-contexts.md#which-dates-should-survive), `.mergeIfValid` can ask CloudSyncKit to run the same check on the two field choices. Only a valid [complete result](02-local-contexts.md#when-to-validate) can enter the receiving context.

The same declaration tells CloudSyncKit [which values to carry](02-local-contexts.md#what-travels-with-an-edit). If the traveler edits departure, the commit includes the arrival window used to check it, with its original revision. WhereCore supplies the rule and identifies any linked stays. CloudSyncKit collects those inputs automatically.

Preserve Swift value semantics and the ability to create values without a database. Keep database types, CloudKit identifiers, storage optionality and revision bookkeeping behind the library boundary. [Local contexts](02-local-contexts.md) shows the proposed caller experience.

| Concept | Meaning |
| --- | --- |
| Identity | Which logical object this is. Recreating a deleted entry on the same date must be distinguishable from editing the original. |
| Merge policy | A reusable selection rule for an object, field or group. Standard and custom rules share one interface. Rules can compose existing choices and chain preferences. |
| Action | A declared mutation with participants and validation. It explicitly names any [fields that must stay linked](02-local-contexts.md#which-fields-does-the-action-link). A successful change becomes one [nested commit](02-local-contexts.md#declaring-a-linked-move). |
| [Query](02-local-contexts.md#one-query-for-three-uses) | One typed description of the data to read, observe or supply to a calculation. |
| [Derivation](02-local-contexts.md#when-is-a-saved-calculation-current) | A calculation over declared inputs that produces an ordinary persisted model. |
| Validator | A deterministic rule that checks proposed values or their relationships. It can reject a proposal. It cannot change it. |
| Failure policy | Declares how to respond if a rule still fails after any applicable merge policy finishes. It cannot select another winner or allow invalid data through. |
| Resolution issue | A typed description of an unresolved failure derived in a context. Each device can reconstruct it from the same evidence and rules. A correction travels as an ordinary commit. |
| Revision | [Commit, object and field revisions](02-local-contexts.md#what-each-revision-tells-us) identify a save, the version of one object and the origin of each value. CloudSyncKit manages the underlying history. |
| Schema revision | A frozen description of the [synced model](02-local-contexts.md#describe-the-sync-model) and its declared rules. Compatible additions can change this without raising the minimum data version. |
| Data version | The minimum semantics a reader or writer needs. Separate from the app build, the edit revision and the portable archive format. |
| Change | One deliberate mutation, including a clear or deletion. Retain its identity, original time, author and enough evidence to distinguish supersession from concurrent edits. |
| Commit | An identifiable unit applied atomically to one context. Only the saved outer tree is transferred. Its identity and authored content stay fixed across batching, retries and delivery in parts. |
| ReadSnapshot | A [stable local view](02-local-contexts.md#when-does-a-snapshot-advance) tied to a read revision. It includes the editor’s inputs at capture and stays fixed for later lookups. A separate `Snapshot<PlannedStay>` carries one stay and its original revision for editing. Neither proves all remote history has arrived. |
| `Editable<Model>` | A [detached editable value](02-local-contexts.md#when-does-the-editor-see-spain) with its starting values and revisions, current values and a record of which fields were edited. |
| `PlannedStay.Live` | One [live editable instance](02-local-contexts.md#what-should-a-swiftui-control-bind-to) for a given model and ID in an edit context. Controls bound to it share the same input. |
| Context | A scope for reading, observing and applying commits. An editor can undo its newest pending commit or discard all staged work. Only the outer save makes editing work durable and visible to root readers. An import context persists pending input separately. |
| `ReadContext` | A proposed [view of the root or an editor](02-local-contexts.md#what-can-a-display-change). It follows valid changes and can open a separate editor on its source. Give a passive display just the query results or an interface like `PlanningReader`. |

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

## User stories

- **US-01** A traveler changes the destination on a phone and extends the stay on an offline tablet. They keep both independent changes when both devices can still sync incrementally.
- **US-02** Someone editing linked stays can dismiss a sheet, undo pending commits newest first while preserving earlier work, or cancel the whole editor. Choosing Spain updates both bound screens and the editor’s Spain list before Save. A date sheet can open on Spain and save the dates while Spain remains unsubmitted in the parent. The traveler can discard that input and keep the accepted move. The calendar sees only complete saves. An unresolved trip cannot stop independent work.
- **US-03** A traveler sets up a history online, adds regions on two devices and can finish on a tablet with recording off. They can defer a shared upgrade while the older phone keeps recording. A stalled trip upload alone must never stop an authorized phone from recording GPS fixes. A replacement phone waits for a complete history before offering setup. Returning devices follow the [offline access](#before-the-first-edit) and [account rules](#leaving-an-icloud-account).
- **US-04** A Where developer can declare a rule once for saves, rollback and imports. They can bind controls to an editable instance generated from a model declaration. They can reuse a query to read, observe and calculate a result. Before merging, they can see what changed in the sync model and how it affects older devices. They can describe how an upgrade handles both existing records and queued saves using the same domain types as their app. In their own tests they can check the trip each device shows after merging edits and reproduce sync failures.

## Requirements

| ID | Outcome | Stories | Evidence and delivery |
| --- | --- | --- | --- |
| [R-01](#declare-the-model-r-01) | Declare the model | US-02, US-04 | [02](02-local-contexts.md), [04](04-where.md) |
| [R-02](#merge-intentional-changes-r-02) | Merge intentional changes | US-01 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| [R-03](#commit-and-undo-atomically-r-03) | Commit and undo atomically | US-02 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| [R-04](#open-a-complete-history-r-04) | Open a complete history | US-03 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| [R-05](#preserve-eligible-work-r-05) | Preserve eligible work | US-01, US-03, US-04 | [01](01-replay.md), [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| [R-06](#enforce-access-and-consent-r-06) | Enforce access and consent | US-03 | [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| [R-07](#transfer-existing-data-r-07) | Transfer existing data | US-03 | [03](03-transport.md#publish-the-initial-history-once), [04](04-where.md#start-one-history-from-one-verified-export) |
| [R-08](#keep-conflicts-local-to-affected-work-r-08) | Keep conflicts local to affected work | US-02, US-04 | [01a](01a-compaction.md), [01b](01b-equivalence.md), [02](02-local-contexts.md), [03](03-transport.md), [04](04-where.md) |
| [R-09](#version-the-rules-r-09) | Version the rules | US-03, US-04 | [02](02-local-contexts.md#adding-a-synced-field), [03](03-transport.md#replay-past-models), [04](04-where.md#when-to-freeze-the-model) |
| [R-10](#migrate-safely-r-10) | Migrate safely | US-01, US-03, US-04 | [02](02-local-contexts.md#migrate-ordinary-domain-objects), [03](03-transport.md#validate-the-history-before-publishing), [04](04-where.md#check-migrations-before-merge) |
| [R-11](#test-on-simulated-devices-r-11) | Test on simulated devices | US-04 | [03](03-transport.md#simulate-sync-across-devices), [04](04-where.md#test-a-merge-from-where) |

### Declare the model (R-01)

Preserve typed identity, Swift value semantics and a context API. Distinguish [ownership from references](02-local-contexts.md#who-owns-a-stay). Let a model remain editable while [preventing independent deletion](02-local-contexts.md#how-long-does-a-saved-region-live). Declare behavior and validation on models, owners and actions. Derive to-one bounds from optionality. Apply [collection limits](02-local-contexts.md#how-many-members-can-a-relationship-have) to local saves. Declare an owner validator for a count that must hold after merging.

Generate an [observable instance type](02-local-contexts.md#what-should-a-swiftui-control-bind-to) from the editable model declaration. Every live lookup of the same typed object ID in one edit context returns the same instance. Changing a field updates all controls bound to it. Give [independently cancelable forms](04-where.md#two-forms-for-the-same-stay) their own child contexts.

Compose standard and custom merge rules for objects, fields and groups. Let them reuse validators declared on the type. Require an explicit failure policy for each validator at compile time.

Use the same [query declaration](02-local-contexts.md#one-query-for-three-uses) for a single read, observation and derivation inputs. Fresh reads directly on an editor must include [its unsaved changes](02-local-contexts.md#what-does-the-child-read-before-save) when selecting, ordering and paging results. An [editor-backed reader](02-local-contexts.md#when-does-the-reader-advance) can hold the last valid revision while the form shows errors. Other contexts keep their own views. Require an [explicit projection](02-local-contexts.md#which-projection-should-the-caller-request) for editable copies. An ordinary domain query must [report the first invalid match](02-local-contexts.md#which-errors-can-a-read-throw) within its requested result. Never silently omit a stay. Derivations can read data only through their declared queries. Check for cycles and show [why a result depends on a change](02-local-contexts.md#which-changes-matter).

Let callers [traverse relationships on demand](02-local-contexts.md#follow-a-relationship-without-loading-its-members). Retain a consistent view until the reader releases it or access becomes invalid. Manual and automatic refresh select a new view without changing older copies. Reclaim local versions when their last use ends.

### Merge intentional changes (R-02)

Save net edits and explicit decisions. Default to the [latest whole object](02-local-contexts.md#which-changes-compete). Merge to-many membership independently, with the [latest change to each link](02-local-contexts.md#does-france-stay-a-favorite) winning. Allow opt-in field and group merging.

A [stay date edit](02-local-contexts.md#when-a-hidden-arrival-can-return) accepts the displayed range for known conflicts. Unseen edits still compete. An authorized explicit deletion beats concurrent edits to the same ID. Preserve revisions, authors and times through selection, consolidation and retries.

### Commit and undo atomically (R-03)

Keep [editable copies independent](02-local-contexts.md#when-does-the-editor-see-spain) across submissions. Preserve their starting values and revisions. The context [compares the edited fields](02-local-contexts.md#which-fields-should-the-editor-compare) with its own staged view. A sheet sees the parent’s staged work and can [start with valid unsubmitted input](02-local-contexts.md#where-does-a-new-editor-save). Apply only the sheet’s edits to the parent’s accepted work and validate the result. The calendar still sees the committed trip. Update [the parent’s observables](02-local-contexts.md#how-does-a-sheet-update-the-parent-form) from the complete result of a successful merge or Undo. Preserve private proposals and their original revisions.

[Reset](02-local-contexts.md#what-does-reset-restore) restores the editor’s accepted values and revisions for all screens sharing the live instance and the original values and revisions on a detached copy. Keep staged changes, pending commits and other copies intact.

Run each [action](02-local-contexts.md#declaring-a-linked-move) in a child context. Declare linked fields explicitly. One action can declare [independent links](02-local-contexts.md#one-save-two-shared-days) and validate the whole mutation. Validate authored changes and the complete result at every commit, including nested actions. Validate and undo the newest pending commit with its subtree atomically.

If a relevant edit overtakes a [confirmation](02-local-contexts.md#what-if-the-prompt-is-out-of-date), keep the newer input and require fresh approval before accepting the action. Give the UI enough information to explain the change and offer a way forward.

Use the [edited revision](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) to determine which action rules still apply. Include unchanged [validation inputs](02-local-contexts.md#what-travels-with-an-edit) with their original revisions.

Serialize each [synced outer commit](03-transport.md#send-one-outer-commit) as one immutable document. Verify its [manifest and all listed parts](03-transport.md#verify-the-published-manifest), even for one part. Keep its tree intact until [verified retirement](#when-can-a-commit-tree-retire). Expose the surviving result atomically across types, including after partial delivery. Readers can skip superseded states.

[Invalidate dependent results](02-local-contexts.md#when-is-a-saved-calculation-current) at the same boundary. Even when rebuilding takes longer, a reader must never see a stale calculation marked current.

### Open a complete history (R-04)

Any authorized, compatible device can [create the history online](03-transport.md#establish-an-empty-history) without recording permission. Publish its ID, minimum data version and complete Account tree in [one atomic first commit](03-transport.md#publish-the-first-account-tree). Preserve [concurrent region additions](04-where.md#when-two-devices-choose-regions).

Use [one publication point per history](03-transport.md#one-publication-point-per-history). Verify and install the full history through the [catch-up check](03-transport.md#when-to-stop-catching-up) before first use, including setup decisions. Bound any extra wait and resume sync without gaps.

Preserve unknown compatible data. Prevent incompatible policies, unsafe reads, partial reports and destructive older writes, including through deletion, reconnect and recovery.

### Preserve eligible work (R-05)

Keep edits durable and queries fast. Measure revision cost. Recover values and pending work across restart, index repair and ordinary retries. Retain [exact transfer bytes](02-local-contexts.md#save-current-values-and-pending-work-together) through confirmation. Confirm [one save or a fixed set](02-local-contexts.md#how-can-a-caller-follow-publication) from verified IDs while continuing to report new work.

[Keep recording locally](04-where.md#can-recording-continue-while-a-move-waits) while an upload is stalled, subject to [access and consent](#enforce-access-and-consent-r-06). Enforce [save order per writer](#q-16) through batching, restart, compaction and migration. Other writers can publish independently.

If a commit [retires during download](03-transport.md#when-a-download-outlives-its-commit), recover automatically from a verified covering checkpoint. CloudSyncKit [groups checkpoint data internally](03-transport.md#how-to-group-checkpoint-data), lists every part in the [manifest](03-transport.md#reuse-unchanged-checkpoint-parts) and protects reused parts during cleanup. Remember [every published outer commit ID](03-transport.md#which-commits-were-published) throughout the history.

Within a continuing generation, discard the previous account’s copy on [confirmed departure](#leaving-an-icloud-account). Otherwise allow loss of pending uploads only on verified replacement after [confirmed expiry](#when-a-device-must-start-fresh) or under the [development exception](04-where.md#replacing-an-experimental-development-build). Offer an [optional callback](02-local-contexts.md#notify-the-app-about-discarded-saves) summarizing unpublished saves discarded on expiry.

An authorized Reset or [backup Replace](../../Apple/Apps/Where/WhereCore/Sources/Backup/AGENTS.md) retires the old generation. Keep the existing retirement rules, including Replace discarding the old local outbox. Never resubmit an old edit to the replacement generation.

### Enforce access and consent (R-06)

Base [offline access](02-local-contexts.md#check-access-before-editing) on time since the last successful sync. A [completed check-in](03-transport.md#when-can-a-device-edit-offline) can renew access while eligible uploads wait. Report access at startup and when it changes. Enforce permission through commit and revoke a session on evidence of a switch.

After confirmed departure, verify a fresh download. [Resume recording](04-where.md#should-recording-preferences-sync) only for a verified On from the same account and installation with permission and eligibility intact. A forced resync without departure keeps the installation’s choice. New installations require confirmation.

Isolate accounts, generations, recording authority, extension grants and pending work through transfer, retirement and restart.

### Transfer existing data (R-07)

Reconcile pending work before seeding one fresh history from a verified export. Other devices join by downloading. Demonstrate preservation across devices, upgrades, backups and recovery before production adoption. Compare restored state and subsequent edits under [Merge and Replace](#q-10).

### Keep conflicts local to affected work (R-08)

Derive observable resolution issues from retained evidence. Apply the required fallback immediately. When [published commits conflict](03-transport.md#recover-without-syncing-an-issue), preserve unresolved work, continue applying independent commits and recheck corrections against current evidence. Sync an explicit choice even when displayed values stay the same.

### Version the rules (R-09)

Require an explicit compatibility choice for every new synced field. Version the effective merge granularity and relationship rules. Check each merge against the previous sync model. Freeze changed models and test [both directions across versions](04-where.md#what-needs-a-new-check) against independent historical fixtures.

Keep the minimum data version separate. [Start a fresh synced history](03-transport.md#which-data-version-starts-a-history) at the creator’s current declared data version. Apply [WhereCore’s upgrade policy](#upgrading-an-existing-history) to an existing history. Honor an explicit Wait on that installation for the pending upgrade, even after recorder eligibility changes.

Require clients below the shared minimum to update. [Keep a newer client locked](04-where.md#waiting-for-another-device) until it verifies the data version it requires and passes the usual access checks.

### Migrate safely (R-10)

Declare and sync versioned transitions. Activate an incompatible change only against the exact shared revision successfully migrated and validated by the initiating device. [Bound retries](03-transport.md#when-recording-keeps-changing-the-history). Reuse prior work only when equivalent to full validation. Install only after verified acceptance.

Each device runs automatic or custom steps deterministically on ordinary domain objects in a private context. Converting accepted data creates no new edit. Protect pending work under [R-05](#preserve-eligible-work-r-05). Include migrated state and coverage in later checkpoints. Validate and apply each complete change atomically.

Declare rejection or quarantine per migration. Quarantine requires a valid fallback and recoverable input through compaction. Only a later declared migration can repair quarantine. Preserve intervening decisions, including explicit clears. Require explicit destructive steps. Compare the same edit before and after an upgrade, including retries and original authorship.

### Test on simulated devices (R-11)

Give CloudSyncKit’s own integration tests and consumer test suites a declarative way to simulate CloudKit sync between isolated devices. Inject dependencies so the ordinary save and sync code runs without detecting tests. Let consumers check merged domain values and trigger every supported failure without a live account. Keep private request and queue inspection in CloudSyncKit’s tests.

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

### What other sync libraries put to the test

December 27 · The owner asked for a comparison before continuing the API design. We traced an offline save through local storage, upload, observation and recovery. These are observations from public source and documentation as of this review. The questions are proposals for Where. No library was installed or benchmarked.

| Evidence | What to check in Where |
| --- | --- |
| [Firestore for Swift](https://firebase.google.com/docs/reference/swift/firebasefirestore/api/reference/Classes/SnapshotMetadata) reports cached data and pending writes separately. [Waiting for writes](https://firebase.google.com/docs/reference/swift/firebasefirestore/api/reference/Classes/Firestore) covers the writes outstanding at the call. Changing users interrupts the wait. | Can we explain an [incoming change of unknown scope](#q-09) and [one outgoing move](#q-15) without waiting for GPS to stop? |
| [PowerSync](https://docs.powersync.com/handling-writes/write-path/concepts) documents how a failed transaction can block later uploads. [Automerge’s binary document format](https://automerge.org/automerge-binary-format-spec/) expects contiguous change sequences per actor within a document. | CloudSyncKit [keeps each writer’s saves in order](#q-16). Check that one stalled phone can keep recording and that other devices can still publish. |
| [SyncKit at 97dcd91](https://github.com/mentrena/SyncKit/blob/97dcd919d0ab0d9ae903addb5c38cd71fa763ad9/SyncKit/Classes/QSSynchronizer/CloudKitSynchronizer+Sync.swift#L401-L441) responds to a limit error by [halving its batch size](https://github.com/mentrena/SyncKit/blob/97dcd919d0ab0d9ae903addb5c38cd71fa763ad9/SyncKit/Classes/QSSynchronizer/CloudKitSynchronizer+Sync.swift#L552-L559). [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5) can send several batches and report each separately. | A smaller request helps with many records. Can we still publish a [large manifest](#q-06) without splitting the atomic change to the history head? |
| [GRDB 7.10.0](https://github.com/groue/GRDB.swift/blob/v7.10.0/GRDB/Documentation.docc/DatabaseSharing.md#L229-L249) cannot observe another process’s writes through its usual observers. [RxDB](https://rxdb.info/leader-election.html) describes how two instances can both think they lead. | How does [the host app](#q-17) recover a missed write? RxDB’s example concerns JavaScript runtimes. Test overlapping ownership separately on iOS. |
| [SQLiteData 1.13.0](https://github.com/pointfreeco/sqlite-data/blob/1.13.0/Sources/SQLiteData/CloudKit/SyncEngine.swift#L1461-L1487) deletes tracked records for a purge and queues uploads after an encrypted-data reset. Its [failed save path](https://github.com/pointfreeco/sqlite-data/blob/1.13.0/Sources/SQLiteData/CloudKit/SyncEngine.swift#L1780-L1788) can retry with a new zone. | What happens if [the write fails before the reason for deletion arrives](#q-18)? |
| [WatermelonDB’s migration sync](https://watermelondb.dev/docs/Sync/Backend) asks for records with nondefault values in newly added columns, even if the records otherwise haven’t changed. | Can a [new reader on the old installation](#q-19) build the right index from preserved fields without another download? |

**What still holds.** A database observer can tell Where to reread a trip. It cannot tell us that iCloud published the trip. Likewise, receiving every change does not settle [the two replay failures](experiment-results.md#when-every-edit-has-arrived). Keep both as controls when comparing approaches.

**Source check.** With the [project’s iOS 27.1 target](../../Tuist/ProjectDescriptionHelpers/ProjectSettings.swift#L4), Swift 6.4.2 and Xcode 27.2, a standalone type check confirmed that `CKSyncEngine.Event.FetchedDatabaseChanges.deletions` exposes `CKDatabase.DatabaseChange.Deletion.Reason`, including `.deleted`, `.purged` and `.encryptedDataReset`. That establishes which Swift type a caller sees. It does not settle [the conflicting recovery guidance](#q-18) or event ordering on a device.

### What could actually block one upload?

December 27 · A March 10 → 12 move is a small [commit document](03-transport.md#send-one-outer-commit). Where [rechecks the dates and neighbors locally](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L66-L83). Under the proposed design, CloudKit stores encoded records. It has no rule about shared travel days. A conflict found by a receiving device [after publication](03-transport.md#recover-without-syncing-an-issue) cannot explain a failed upload.

| What happened? | What the sender can conclude |
| --- | --- |
| The tablet advances the shared history first. | The phone’s [conditional write can fail](https://developer.apple.com/documentation/cloudkit/ckerror/code/serverrecordchanged). [Refresh and check for the original ID](03-transport.md#when-two-writers-want-the-same-number) before retrying against the new head. The move itself may be fine. |
| One item fails in an [atomic operation in one zone](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5/recordzonechangebatch/atomicbyzone). | Even a valid GPS record beside it can report [`batchRequestFailed`](https://developer.apple.com/documentation/cloudkit/ckerror/code/batchrequestfailed). Inspect the individual causes before blaming either save. |
| A large import fails even by itself. | Apple documents [a 1 MB limit per record excluding assets](https://developer.apple.com/documentation/cloudkit/ckrecord). If the encoder puts too much in one record, [sending fewer records](https://developer.apple.com/documentation/cloudkit/ckerror/code/limitexceeded) cannot fix it. [Q-06](#q-06) covers splitting the transfer safely. |
| The phone is offline or the traveler’s [iCloud storage is full](https://developer.apple.com/documentation/cloudkit/ckerror/code/quotaexceeded). | A different save may be blocked too. Keep recording locally while authorized and report the impediment to upload. |

A [lost reply](03-transport.md#lose-a-request-or-its-reply) leaves the outcome unknown. Check for the original commit ID before retrying. These examples use Apple’s published API contracts. No live rejection has been reproduced.

## Questions and resolutions

The dates below refer to the owner’s design discussions in December 2026 unless a test, source or review is named. The [shared decisions](#shared-decisions) describe the current behavior. The histories record earlier choices, including ones the owner changed.

### Q-01

#### What should we call the library? How should Where declare its models and their ownership?

**Closed · R-01–03, all phases.** On December 19 the owner renamed the library **CloudSyncKit** to make its iCloud focus clear. The December 18 design decisions still apply. Keep the first version specific to Where's needs, expose a context from the store and declare model and field behavior on ordinary Swift values. The owner raised nested editing and commit-level observation. The examples above and [02](02-local-contexts.md) propose how those could work. Reviewed for consistency on December 18. Exact APIs remain provisional.

December 21 · the owner chose [persisted collection models](02-local-contexts.md#who-owns-a-stay). WhereCore creates an ordinary `Account` at setup and fetches it by a well-known ID. Dropped the proposed `@SyncRoot` because identity, ownership and setup already cover its responsibilities. Keep queries for derived views. The library needs no singleton or virtual collection type for Where.

### Q-02

#### When two devices edit the same data, which changes should merge and when should a deletion win?

**Closed · R-01–04, R-09.** The owner settled the defaults for ordinary edits, deletion and to-many relationships. [Replay the membership cases](03-transport.md#replay-a-list-on-two-devices) before relying on them in Where.

<details>
<summary>December 19–21 · How the defaults and date decisions changed</summary>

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

</details>

### Q-03

#### Should CloudSyncKit use SwiftData’s automatic mirroring or control sync through CKSyncEngine?

**Open · R-03–07, blocks production transport selection.** Deferred December 18 and discussed December 19. The original proposal paired local-only SwiftData with Apple’s CKSyncEngine. CloudSyncKit would keep control of the durable queue and what readers see.

December 27 · Investigate [CKSyncEngine](03-transport.md#which-work-belongs-to-the-library) first for delivery. [Q-12](#q-12) now owns the local store choice. Independent transport probes can proceed before that choice. Integrated replay needs the save and merge paths from [02](02-local-contexts.md).

### Q-04

#### When is it safe for a new or returning device to open an account’s data?

**Open · R-04–07, R-09–10, blocks production and evidence removal.** What proves a fresh reader has a complete baseline? When can an old installation safely return after evidence has been retired? Review [#738's outstanding questions](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md#q-04) in [03](03-transport.md) and [04](04-where.md). Account isolation and recovery must survive a switch without reinstating the legacy control zone as a launch dependency.

<details>
<summary>December 20–21 · First sync, upgrades, expiry and account decisions</summary>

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

December 21 · the owner chose to [retain exact publication evidence](03-transport.md#which-commits-were-published) for each history’s lifetime. Dropping IDs after a forced resync would require proving that no old request could ever publish again before forgetting them. The local time limit triggers a check-in. Only the service can confirm expiry. Keep this evidence separate from the [causal history](#q-06). [Q-16](#q-16) supersedes the earlier example that allowed an unpublished save between two published saves from one writer. The encoding, cost and recovery checks remain open.

December 21 · the owner chose a [local reset on confirmed sign-out or account switch](#leaving-an-icloud-account), accepting loss of unpublished work because leaving the account is a substantial action. This replaces recovery of the previous account’s queue on return. [02](02-local-contexts.md#discarding-an-accounts-local-copy) and [03](03-transport.md#when-the-icloud-account-changes) still need to verify cleanup, transfer isolation and fresh admission. The owner suggested [syncing a recording preference](04-where.md#should-recording-preferences-sync). How it relates to consent remains open.

December 21 · the owner considers losing an offline toggle during sign-out a minor risk. Whether a synced preference can [resume recording on return](04-where.md#should-recording-preferences-sync) remains open. The owner also supported exploring [installation-local fields](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) independently of that choice. No first-release requirement added.

December 21 · the owner chose to [preserve saved local fields through forced resync](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) on the same installation for a matching account, history and logical object. The loss allowed by R-05 applies to pending changes intended for sync. [02](02-local-contexts.md#replace-an-expired-copy) records the conditional check. [Confirmed departure](#leaving-an-icloud-account) still clears the account’s local data.

December 21 · the owner chose to [resume automatic recording on return](04-where.md#should-recording-preferences-sync) from the same installation’s synced choice in that account. This supersedes treating On as a suggestion after sign-in. A new installation always needs confirmation. A [forced resync without sign-out](02-local-contexts.md#replace-an-expired-copy) keeps the local choice. Proving [ownership after cleanup](03-transport.md#when-the-icloud-account-changes) and safe startup remains open.

December 21 · the owner chose [optimistic retries with incremental validation](03-transport.md#when-recording-keeps-changing-the-history) when uploads compete with an upgrade. A publication lock would stall other writers. Keep exact revision checks, [rerun uncertain work](02-local-contexts.md#what-can-a-retry-reuse) and [defer after repeated conflicts](04-where.md#when-an-upgrade-keeps-losing-the-race). Limits and progress under load still need evidence.

December 21 · the owner accepted [renewal while uploads wait](03-transport.md#when-can-a-device-edit-offline) if it stays simple. Use one timestamp for the verified, reconciled copy and derive pending uploads from the existing queue. [Check restart](02-local-contexts.md#check-access-before-editing) and [compare a delayed upload with an incomplete download](04-where.md#returning-to-an-existing-copy). Verify what happens if an older save loses eligibility after the check-in while the newer copy remains supported.

</details>

### Q-05

#### What should CloudSyncKit store for local reads, and what should it send to other devices?

**Closed · R-01–05, all phases.** On December 19 the owner chose versioned objects and temporary pending commits. [01](experiment-results.md) measured an in-memory representation that could combine edits before sending. Its byte counts do not predict the cost of retaining each outer save.

December 21 · the owner chose [immutable outer commits for synchronization](#what-survives-many-saves), replacing the mutable object as the proposed unit of transfer. Keep versioned objects for local reads and field-level merge. CloudSyncKit owns the queue, transfer, replay and checkpoint installation. The owner subsequently chose [how to package that tree](03-transport.md#send-one-outer-commit) in Q-06. [Q-03](#q-03) still governs the transport and [Q-06](#q-06) the evidence needed to apply a commit. [Review](#plan-review) covers the revised design.

### Q-06

#### What must a save carry for another device to apply it in full? What must survive compaction?

**Open · R-01–05, R-08, blocks the storage format in [02](02-local-contexts.md) and the delivery protocol in [03](03-transport.md).** Can a receiver apply a complete save when later commits overwrite only some of its fields?

December 19 · In [one failed case](experiment-results.md#why-a-valid-save-can-get-stuck), keeping references to the required edits and opposite date revisions let a receiver apply all four dates together. The experiment did not send unchanged values with every save.

December 26 · [Two further cases](experiment-results.md#when-every-edit-has-arrived) stalled despite complete delivery. Use both to test [immutable commits](03-transport.md#can-a-complete-set-of-commits-still-stall) with the original validation values. The local correction fix covers a different failure.

**Still open.** Verify [all parts of a retained commit](03-transport.md#send-one-outer-commit) and [the original inputs](03-transport.md#verify-the-original-dates) under reordering and retry. [After compaction](03-transport.md#retire-a-whole-commit-tree), verify [shared parts survive cleanup](03-transport.md#reuse-unchanged-checkpoint-parts) and check that a reader can still distinguish the two histories and recover surviving effects without fetching discarded parts. [Q-04](#q-04) governs the full history through a revision.

December 27 · [Smaller batches](#what-other-sync-libraries-put-to-the-test) cannot fix a single oversized record. Apple says [request limits can change](https://developer.apple.com/documentation/cloudkit/ckerror/code/limitexceeded). Suppose a phone saves offline and one part later fails even when sent alone. [02 keeps the exact manifest and parts for retry](02-local-contexts.md#save-current-values-and-pending-work-together). Can the transport split the bytes below the manifest without changing them? If that is impossible, what evidence would permit a different layout for the same unpublished commit? Test a lost reply and a delayed attempt with the original layout. Never publish the save twice.

Apply the same test to the [checkpoint’s own list of parts](03-transport.md#reuse-unchanged-checkpoint-parts). If the list itself grows too large, what must fit in the final conditional write? Try staging the list separately. Interrupt each batch, including after staging finishes but before publication. Only a fully verifiable checkpoint may replace the old one.

<details>
<summary>December 20–21 · Nested commits, validation, resolution and retention</summary>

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

</details>

### Q-07

#### How can each commit identify the exact version of a large file to sync or restore?

**Deferred · R-04, R-05, R-07.** How should CloudSyncKit store and sync large files? On December 21 the owner suggested SwiftData and Core Data as models for external storage. Where already marks [evidence bytes](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2704) with `@Attribute(.externalStorage)`. The stay examples can proceed without choosing a file representation.

Revisit when [measuring attachment storage in 02](02-local-contexts.md#measure-local-costs), before choosing a representation. Use [one synthetic PDF](../../Apple/Shared/CloudSyncKit/ROADMAP.md#how-should-large-files-sync) to check that both the [first download in 03](03-transport.md#verify-the-first-download) and [restore in 04](04-where.md#start-one-history-from-one-verified-export) recover the original bytes.

### Q-08

#### How can CloudSyncKit and its consumers test merges and delivery failures across simulated devices?

**Closed · R-11, outlines 03 and 04.** December 21 · the owner requested a declarative multi-device integration harness for CloudSyncKit and its consumers, modeled on [Mr. Review’s `ReviewTestWorld.run`](https://github.com/kyleve/Stuff/blob/ea837fa68f857428102e0198d7bbe3ba17829980/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorld.swift#L9-L45) in [#742](https://github.com/kyleve/Stuff/pull/742).

December 21 · the owner endorsed the consumer example and required [dependency injection](03-transport.md#inject-the-connection-into-each-device) as in Mr. Review. CloudSyncKit must also test its own sync implementation against a simulated CloudKit service. Both suites should be able to control delivery, including individual records.

December 21 · the owner agreed to [share every supported failure control](03-transport.md#what-consumers-can-control) and keep inspection of private implementation details in the library suite. Consumers primarily need to [test merges through their own models](04-where.md#test-a-merge-from-where). The same world should support ordinary edits and deliberately interrupted delivery. The exact Swift API and packaging remain illustrative.

The [phase 01 replicas](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift#L5-L8) model individual installations. [Where’s earlier unmerged replay proposal in #626](https://github.com/kyleve/Stuff/blob/06736c4b2fcf832275eec9a9ff6691a57e6756eb/Plans/2026-11-29-where-sync-fuzzer/01-two-store-replay.md#why-keep-two-stores) applies incoming rows directly. Here the test needs to distinguish a write the service accepted from one it never received. [Q-03](#q-03) still needs real transport evidence.

### Q-09

#### What would a SwiftData-like API for Where look like if we could choose the database later?

**Open · R-01–06, R-09, blocks the caller interface in [02](02-local-contexts.md#design-the-public-api-first) and [04](04-where.md#prove-one-workflow-before-moving-the-rest).** December 21 · the owner asked to review the public API using Where. [Transport probes](#q-03) can proceed independently.

December 27 · The owner wants to avoid tying Where’s API to a persistence framework. Review [these Where tasks](02-local-contexts.md#design-the-public-api-first) before comparing stores in [Q-12](#q-12). Which declarations, queries and context operations make opening a history, observing a trip and undoing a sheet clear to the caller? The [database](WhereDatabase.swift) and [editor](WhereModel.swift) sketches are starting points.

December 27 · The owner chose [queryable relationships](02-local-contexts.md#follow-a-relationship-without-loading-its-members) and [snapshots bound to a revision](02-local-contexts.md#when-does-a-snapshot-advance). Expect most readers to stay open for minutes or hours and some longer. Release old versions automatically. Where can follow updates or let the traveler choose Show Latest Changes. Review [Undo in a manually refreshed editor](02-local-contexts.md#rolling-back-a-child) and the exceptional cases that can invalidate a reader.

December 27 · The owner chose [one observable per object in an edit context](02-local-contexts.md#what-should-a-swiftui-control-bind-to). Independent forms save through child contexts. A sheet [merges into its parent before the parent’s controls update](02-local-contexts.md#how-does-a-sheet-update-the-parent-form). The earlier [two instances in one context](https://github.com/kyleve/Stuff/blob/a4b86cd0cdd65ba513d5b6c149262b1773189b96/Plans/2026-12-18-cloud-sync-kit/04-where.md#two-forms-for-the-same-stay) example no longer motivates a public field edit type. [Detached retries](02-local-contexts.md#how-can-the-editor-recognize-a-retry) still need a way to distinguish submissions.

December 27 · The owner confirmed that [fresh editor queries include unsaved changes](02-local-contexts.md#what-does-the-child-read-before-save) and that callers must [ask for editable values explicitly](02-local-contexts.md#which-projection-should-the-caller-request). That keeps the ordinary read safe for a forecast even when the traveler enters arrival before fixing departure.

The owner suggested `Editable` and [typed throws](02-local-contexts.md#which-errors-can-a-read-throw). The [editor sketch](WhereModel.swift#L253-L286) tries `Editable<PlannedStay>` for an independent value and `PlannedStay.Live` for the shared instance. The owner accepted reporting [the first invalid match](04-where.md#query-a-trip-while-editing). A form that needs every problem can validate the editable copies. What order should a query use when its caller omits sorting? How should an observer [receive a correction](04-where.md#query-a-trip-while-editing) without restarting?

December 27 · The owner wants [readers for both the root and editors](02-local-contexts.md#what-can-a-display-change) and suggested that the editor’s reader [advance only on valid input](04-where.md#which-trip-does-a-summary-show). Try keeping the whole preview on one revision while the form shows the error. Valid unsaved changes can appear before Save.

December 27 · The owner confirmed that a [sheet opened from a reader](02-local-contexts.md#where-does-a-new-editor-save) can start from valid changes the parent hasn’t submitted. This lets the traveler edit the dates without first staging the destination change. The parent keeps its destination proposal. [Reset after the sheet saves](04-where.md#which-trip-does-a-summary-show) restores France and keeps the dates. A [passive summary](WhereModel.swift#L192-L215) can still get just the planning query.

December 27 · The owner chose [fresh confirmation](02-local-contexts.md#what-if-the-prompt-is-out-of-date) when another control changes the proposed move. Accepting the earlier date and leaving the new one pending could commit a choice the traveler reconsidered. The UI needs [the relevant data](04-where.md#what-can-where-show-when-a-prompt-changes) to show a revised prompt, offer a merge or let the traveler keep editing.

December 27 · The owner chose [two trailing closures for Confirm](WhereModel.swift#L487-L502). The UI receives either the commit or a [review with a new prompt when possible](04-where.md#what-can-where-show-when-a-prompt-changes). This saves a second preview request for a valid date change. The new prompt needs its own confirmation. If a choice is still needed, the review explains what changed and lets the UI offer a merge or return to editing.

Can read-only rows use [observed query results](02-local-contexts.md#observe-a-result-across-types)? The remaining Swift spelling is open.

December 27 · [Q-15](#q-15) settles which saves a caller can follow. How should [a standalone destination change](02-local-contexts.md#how-can-a-caller-follow-publication) return its commit to a caller that wants it while keeping the ordinary snapshot result?

December 27 · The [library comparison](#what-other-sync-libraries-put-to-the-test) exposed an assumption in [the pending calendar](02-local-contexts.md#observe-a-result-across-types). The example already knows which stays a partial move touches. Suppose only a published entry has arrived. Until the [manifest and document](03-transport.md#verify-the-published-manifest) identify the affected records, should the tablet show its last complete snapshot with a general download notice, or pause reports that need the latest data? Try revealing a GPS save in one run and the linked move in another. The two runs must look alike until the tablet has evidence to distinguish them. First launch still waits for the full baseline.

December 27 · The owner confirmed that [assigning the current value](02-local-contexts.md#when-does-an-assignment-create-an-edit) to an `Equatable` field is a no-op. This preserves an existing edit. All ten ordinary fields in the Where sketch support equality. Should v1 require `Equatable` on those field values? The [local edit ID proposal](02-local-contexts.md#how-can-the-editor-recognize-a-retry) distinguishes a retry from a fresh choice without publishing the IDs.

December 27 · The owner chose [comparison in the editor](02-local-contexts.md#which-fields-should-the-editor-compare). Submitting a second choice of France reverses Spain even if the traveler edited the copy before submitting Spain. An untouched departure must preserve the sheet’s move. The [Broadway trial](02-local-contexts.md#can-staging-refresh-the-callers-copy) showed why the result must be independent of whether copies still share storage.

December 27 · Following the [question about inline edits](https://github.com/kyleve/Stuff/pull/754#discussion_r5067075003), the owner chose [editable copies](02-local-contexts.md#when-does-the-editor-see-spain) and keeping original field values for inspection. The [Swift sketch](WhereModel.swift#L230-L280) shows both ways to start a detached edit. The owner confirmed that [resetting a copy or form](02-local-contexts.md#what-does-reset-restore) leaves the sheet available for Undo. The API spelling and the [action interface](02-local-contexts.md#declaring-a-linked-move) remain open.

December 27 · The owner endorsed [one `Query` value for three uses](02-local-contexts.md#one-query-for-three-uses). Restricting derivations to declared queries makes the dependencies visible without tracking arbitrary Swift reads. Can [a day’s samples supply the IDs for its corrections](02-local-contexts.md#can-one-query-supply-the-ids-for-another) while keeping both reads in the same snapshot? The exact API and enforcement remain open.

December 27 · The owner wants saved regions to [live with the account tree](02-local-contexts.md#how-long-does-a-saved-region-live). Making a region non-primary changes a link. Compare [declaring lifetime on the relationship or the type](02-local-contexts.md#can-the-compiler-prevent-a-direct-delete). The owner wants to explore a compiler error for a forbidden direct delete while keeping the spelling open. [Q-02](#q-02) still decides which allowed changes win.

In isolated declarations checked with `xcrun swiftc -typecheck -swift-version 6 -` (Swift 6.4.2), a marker alone allowed both direct and generic deletion through an API accepting any model. Requiring `IndependentlyDeletable` accepted the stay and a constrained helper, and rejected region settings and an unconstrained helper. For [the two note collections](02-local-contexts.md#can-the-compiler-prevent-a-direct-delete), requiring `Members<Note, Removable>` accepted the removable collection and rejected both a protected collection and an unknown policy. This checks call sites only. It cannot prove the object belongs to the supplied collection.

December 21 · in the first review the owner asked for [action conformance](https://github.com/kyleve/Stuff/pull/754#discussion_r5011017882), suggested a [task-local context](https://github.com/kyleve/Stuff/pull/754#discussion_r5011024940) and asked to [put the functions on a type](https://github.com/kyleve/Stuff/pull/754#discussion_r5011030820). The first revision put reads, observation and editing on `PlannedStayCoordinator`. It required `SyncAction` and tried a [binding scoped to each operation](02-local-contexts.md#which-context-does-a-model-method-use).

The [question about `Facts`](https://github.com/kyleve/Stuff/pull/754#discussion_r5011039517) exposed an unexplained second collection name. Try `Members` with an [append-only policy](02-local-contexts.md#who-owns-a-stay). The [database review](https://github.com/kyleve/Stuff/pull/754#discussion_r5011092788) asked how to register models, open a store and wait for migrations. The [first proposal](https://github.com/kyleve/Stuff/blob/a2a356da21440dbeff1bbe13567560da0bcb3fac/Plans/2026-12-18-cloud-sync-kit/WhereDatabase.swift) listed every model and awaited one open.

December 26 · This revision tried [deriving the list from declared ownership](02-local-contexts.md#describe-the-sync-model). At that point a `TripEditor` held the draft. The [current sketch](WhereModel.swift#L253-L280) gives the caller an editable copy and keeps staged work in the editor. [Scoped lookups](02-local-contexts.md#which-context-does-a-model-method-use) bind model helpers only during an operation. The sheet applies the same typed proposal the traveler confirmed. [Reviewing a stale move](02-local-contexts.md#how-can-the-editor-retry-an-accepted-move) could replace the newest pending child once the traveler confirms again. The public interface remains open.

### Q-10

#### What must a backup preserve so a restored stay keeps its authors and later edits merge the same way?

**Open · R-07, blocks backup adoption in [04](04-where.md#can-a-backup-preserve-a-merged-stay).** December 26 · Branch review found that a [version 12 stay revision](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift#L9-L51) can name only one author and time. A stay merged from Spain on the phone and March 12 on the tablet has two origins. Which evidence must travel with the backup, and which identities must change when Replace starts a new generation?

Compare the next edit after Merge and Replace with a reference copy. Check authors, unresolved choices and separate tombstones without reusing old upload authority. This concerns backups created after adoption. The [one-time seed](04-where.md#start-one-history-from-one-verified-export) starts with legacy stays. This question leaves the completed experiments and current API discussion independent of the archive format.

### Q-11

#### How can CloudSyncKit change its commit and manifest formats and still tell returning devices to update?

**Open · R-03–06, R-09–10.** December 26 · The owner asked how to version CloudSyncKit’s internal storage. Suppose a much smaller encoding becomes available six months after launch. Where’s model and data rules are unchanged. What must the first release understand so one last event in the old format can tell a returning iPad to update?

Which changes can stay local to [one device’s database](02-local-contexts.md#save-current-values-and-pending-work-together)? When [commits and manifests](03-transport.md#send-one-outer-commit) change, should CloudSyncKit version the shared format separately from [Where’s data rules](#version-the-rules-r-09) and [backups](#q-10)?

**Candidate to test.** The iPad goes offline at batch 40. The phone publishes one last event in format 1 announcing that future saves require format 2. At the same time, it records that requirement in a stable part of the [history head](03-transport.md#one-publication-point-per-history) that the original app understands. Even if compaction retires the event before the iPad returns, checking the head still lets it show **Update Required** before decoding a new manifest.

Before choosing the first durable formats in 02 and 03, [race an old upload against the transition](03-transport.md#what-can-change-without-a-new-batch). Can we reject a stale write, preserve one accepted just before the switch and [recover the queued edit exactly once](03-transport.md#which-commits-were-published) after updating, even if the reply was lost?

Check that a new installation can read retained format 1 commits alongside format 2 commits and checkpoints. The [first experiment](../../Apple/Apps/Where/WhereCore/Tests/CloudSyncReplica.swift#L275-L301) only checked a newer value inside a familiar encoding.

### Q-12

#### Which local store can implement CloudSyncKit’s public API most simply and efficiently?

**Open · R-01, R-03–05, R-09–10, blocks the local store choice in [02](02-local-contexts.md#compare-local-stores).** December 27 · The owner agreed to compare persistence options after [Q-09](#q-09) establishes what Where developers should be able to write. The original SwiftData proposal remains a candidate.

Compare local-only SwiftData and direct SQLite on the same linked edit and GPS query. Check recovery and maintenance work alongside [measured costs](02-local-contexts.md#measure-local-costs). Include [write progress and reclamation while readers hold older views](02-local-contexts.md#compare-local-stores). The [in-memory experiment](experiment-results.md#in-memory-timing) cannot tell us which will be faster on disk. [Q-03](#q-03) covers transport and [Q-11](#q-11) covers format upgrades.

### Q-13

#### How should CloudSyncKit validate relationship sizes when two devices can add or remove members offline?

**Closed · R-01–03, R-09.** December 27 · The owner requested minimum and maximum relationship sizes and chose `.local` as the only built-in count policy for collections in the first release. Two devices can each obey a limit and still exceed it together. Keep both additions. Above the cap, allow swaps and removals but block any increase.

With a local minimum of one, reject a local save that empties the list. Two valid offline removals can still merge into an empty, editable list. Use [explicit validation](02-local-contexts.md#when-a-failure-policy-runs) for stronger guarantees. The [review](#plan-review) checked the [declaration in 02](02-local-contexts.md#how-many-members-can-a-relationship-have) and [replay cases in 03](03-transport.md#replay-a-list-on-two-devices) against [per-link merging](#q-02).

### Q-14

#### When can a device reuse a saved calculation after inputs change, sync arrives out of order or the app restarts?

**Open · R-01, R-03, R-09, R-11.** December 27 · The owner chose [ordinary persisted models and synchronous invalidation](02-local-contexts.md#when-is-a-saved-calculation-current). Rebuilding can happen with the commit or later, depending on the calculation. Settle freshness and recovery before implementing derived results in 02 or adopting them in 04. The first trip editor can be reviewed independently.

What evidence about a [query’s inputs](02-local-contexts.md#which-changes-matter), including empty ranges and rule versions, lets a device trust a saved result without rereading all the source data? Try local verification that can be discarded and rebuilt. Require a safe read after interruption, history cleanup, replacement and a late write from an obsolete calculation.

Use [#825’s flight arriving before its fixes](https://github.com/kyleve/Stuff/blob/3ae01dbab1d501bd032d7c73fee9fade2ad9d50b/Plans/2026-12-25-where-visit-flight-evidence/02-visit-presence.md#when-a-flight-syncs-before-its-fixes) and [#827’s Nevada correction](04-where.md#when-other-hides-a-changed-visit) as checks. The [completed models](#plan-review) cover neither race. Before choosing a protocol, compare its possible save and verification orders against recalculation from one snapshot.

### Q-15

#### How can Where tell whether one particular save reached iCloud while other work continues?

**Closed · R-03–06, R-11.** December 27 · After comparing [Firestore’s wait for outstanding writes](#what-other-sync-libraries-put-to-the-test) with [Where’s store activity](../../Apple/Apps/Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift#L6-L17), the owner chose [all three views](02-local-contexts.md#how-can-a-caller-follow-publication). Observe or wait for one outer commit, wait for all saves pending at the call, or follow live store status. The first two can finish while GPS recording continues. [Review](#plan-review) confirmed the design. Test [the evidence](03-transport.md#check-publication-while-recording-continues) and [Where’s display](04-where.md#can-where-confirm-the-move-while-gps-is-still-pending) before promising delivery. [Q-09](#q-09) retains the API spelling and [Q-16](#q-16) covers blocked saves.

**Illustrative move from March 10 to 12.** Both devices already have the trip. A newer GPS save stays queued after the phone saves the move. This example asks what the phone can prove.

| Step | Phone calendar | Publication evidence on the phone | Tablet calendar |
| --- | --- | --- | --- |
| Sheet saves into its parent | March 10 | No outer save yet | March 10 |
| Parent saves offline | March 12 | Queued | March 10 |
| Service publishes the move. The phone loses the reply. | March 12 | Still uncertain | March 10 |
| Tablet verifies and applies the move | March 12 | Still uncertain | March 12 |
| Phone verifies the [published ID](03-transport.md#which-commits-were-published) | March 12 | Confirmed even with GPS pending | March 12 |

Repeat with the tablet offline throughout. The phone has identical evidence. Publication alone cannot establish that the tablet has applied the move. Try restart, account switch and [expiry with a discarded save](03-transport.md#test-a-forced-resync). An empty queue after replacement cannot stand in for a receipt.

### Q-16

#### If CloudKit keeps rejecting one saved move, can the next GPS fix still sync? What about a second move that builds on the first?

**Closed · R-02–06, R-08, R-11.** December 27 · The owner chose **publication in save order per writer** for v1. If the phone’s March 12 move (P17) cannot publish, the GPS fix (P18) and the March 14 move (P19) wait behind it. The phone keeps [recording locally](04-where.md#can-recording-continue-while-a-move-waits). Only that writer’s later publications are blocked. A [lost reply](#q-15) may leave an already accepted save looking pending. Verify the original ID before retrying.

The owner initially favored [letting the GPS fix through first](https://github.com/kyleve/Stuff/blob/79906078d9afb5831465d1b61dcfdd3e777485e8/Plans/2026-12-18-cloud-sync-kit/README.md#q-16). A fix can be valid alone, but validating it says little about [the next edit on a tablet or an unchanged field in a later save](03-transport.md#what-breaks-if-a-save-goes-ahead). The owner accepted the delay to keep one rule across models. [Review](#plan-review) traced it through [local saves](02-local-contexts.md#save-current-values-and-pending-work-together), [publication](03-transport.md#can-a-gps-fix-publish-first) and [migration](03-transport.md#the-same-edit-on-either-side-of-an-upgrade).

The order is settled. [Q-03](#q-03) still needs evidence that the transport can enforce it. [Q-04](#q-04) covers [an older starting revision expiring while a newer one is supported](03-transport.md#when-can-a-device-edit-offline). A stalled upload alone never authorizes dropping a save.

### Q-17

#### What must the share extension leave on disk so the app can publish its save even if the notification never arrives?

**Open · R-03, R-05–06, R-11.** December 27 · [Cross-process observation](#what-other-sync-libraries-put-to-the-test) affects the [local store comparison](02-local-contexts.md#compare-local-stores) and [transport ownership](03-transport.md#which-work-belongs-to-the-library). Where’s [share extension](../../Apple/Apps/Where/WhereShareExtension/Sources/ShareViewController.swift#L22-L31) saves evidence in [the shared store](../../Apple/Apps/Where/WhereCore/Sources/Evidence/SharedEvidenceWriter.swift#L36-L53). It has [no iCloud entitlement](../../Apple/Apps/Where/WhereShareExtension/AGENTS.md#L32-L39). The host app publishes. Today the [same signal](../../Apple/Apps/Where/WhereCore/Sources/Persistence/StoreRemoteChangeSource.swift#L20-L37) can prompt a reread for either a sibling write or a CloudKit import. Only the sibling’s new local save needs publication.

Can both processes use the [same local save transaction](02-local-contexts.md#save-current-values-and-pending-work-together) to allocate distinct commit IDs and enqueue exports? Race an extension save with GPS. How should the two processes coordinate [writer order](#q-16) if the host receives notifications in reverse? Settle this before choosing the storage design. If a [local write conflict](../../Apple/Apps/Where/WhereCore/Sources/Evidence/SharedEvidenceWriter.swift#L51-L58) prevents a save, retry with valid access. Once both commit, drop the notification and restart the app. It must discover and publish each save once. Redeliver an import and check for no echo. Delay a reply from an earlier host session until a new one takes over. Repeat with [the extension’s access revoked](04-where.md#switching-icloud-accounts) before the save commits. Require no evidence write or upload in that run.

### Q-18

#### What happens to the phone’s history and unsent edits when the CloudKit zone disappears but the traveler stays signed in?

**Open · R-04–06, R-11.** December 27 · Settle this before choosing [recovery in 03](03-transport.md#establish-an-empty-history) or changing [Where’s access rules](04-where.md#use-the-existing-launch-gate). [SQLiteData’s two paths](#what-other-sync-libraries-put-to-the-test) illustrate the risk. Recreating a missing zone could put deleted trips back into iCloud. Clearing the device on every failed lookup could destroy the only copy.

Apple’s [Swift event](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5/event/fetcheddatabasechanges/deletions) distinguishes a [purge in Settings](https://developer.apple.com/documentation/cloudkit/ckdatabase/databasechange/deletion/reason-swift.enum/purged) from [encrypted-data recovery](https://developer.apple.com/documentation/cloudkit/ckdatabase/databasechange/deletion/reason-swift.enum/encrypteddatareset). A purge expresses the traveler’s intent to remove cached data too. Apple [directs apps to clear that cache and avoid resending it](https://developer.apple.com/documentation/cloudkit/cksyncenginezonedeletionreason/purged).

For an encrypted-data reset, the Swift reference suggests considering re-upload. The [Objective-C event reference](https://developer.apple.com/documentation/cloudkit/cksyncenginezonedeletionreason/encrypteddatareset) says to delete the cache and avoid resending it. Verify the applicable behavior with Apple before relying on automatic recovery. A missing zone alone cannot establish intent.

Queue the March 12 move offline. Deliver a failed write before the deletion reason, reverse the order, then repeat after restart with the reason unavailable. Which evidence can retire the old history, what happens to never-published edits, and who may start a new one? Race a late upload and a fresh installation against that decision. Preserve [R-05](#preserve-eligible-work-r-05) and [X-03](#exclusions) while the outcome is unknown. This is separate from sign-out and Where’s own Reset.

### Q-19

#### After an app update, how does a field the old app preserved become queryable if no new changes arrive?

**Open · R-01, R-04–05, R-09, R-11.** December 27 · [WatermelonDB’s migration pull](#what-other-sync-libraries-put-to-the-test) exposes a gap between [preserving a field](02-local-contexts.md#adding-a-synced-field) and using it. Resolve it before accepting [compatible model upgrades](04-where.md#when-to-freeze-the-model). The [existing round trip](03-transport.md#replay-past-models) ends on a new reader. Here the same tablet upgrades in place.

The old tablet stored a gold display color it couldn’t interpret, changed the departure and completed sync. Upgrade it offline while still authorized. Can its first query for gold stays use the retained bytes and revision, or must it wait for a rebuild or verified download? Interrupt index building, restart and compare with a fresh reader. Repeat with an explicit clear and with no field ever written. A fallback must not hide gold, invent an edit or turn a partial index into an empty answer.

### Q-20

#### How should we check backward and forward compatibility for each new synced model or change in behavior? Which TLA+ checks could models inherit from CloudSyncKit?

**Open · R-03, R-05, R-09–11.** December 27 · The owner suggested checking every model change formally. Decide the scope before adopting the [model review checks](04-where.md#when-to-freeze-the-model). No new merge requirement has been agreed.

December 29 · The owner wants to [check behavior in both directions](04-where.md#what-needs-a-new-check) whichever verification method we choose. Can a new client read and edit an old stay correctly? Can an older client safely edit newer data, or does it stop when an update is required?

For each new type or changed rule, name the outcome that must survive and the test that checks it. Include changes to Swift policy code and library defaults even when the declared fields stay the same.

**One option is to ship reusable, parameterized TLA+ specifications with CloudSyncKit.** A consumer’s declarations could automatically select checks for standard rules. Use the frozen and proposed [model descriptions](02-local-contexts.md#describe-the-sync-model) to supply each version’s effective policies and relationships. For example, a check for linked dates needs to know [which endpoints move together](03-transport.md#retire-a-whole-commit-tree). The same four fields can form two independent pairs or one group.

Compare [reuse with writing a new check for each revision](04-where.md#what-needs-a-new-check). WhereCore supplies expected outcomes independently of the generator. If a custom rule or combination falls outside a specification’s assumptions or bounds, identify what remains unchecked.

When a new combination changes which histories are legal, try [a focused model check](../../Specifications/Where/README.md). Show that the difficult case is reachable, that a deliberately broken variant fails for the expected reason and that the proposed behavior survives the same schedules. [01b](../../Specifications/Where/CloudSyncKitEquivalence/README.md#what-each-reader-knows) checks literal examples too because both readers can agree on a wrong answer. A bounded run covers only the modeled behavior. Replay the failures against Swift separately.

### Q-21

#### Which assumptions about CloudSyncKit would a to-do or notes app challenge? How should we test them as the framework evolves?

**Open · R-01–03, R-11 · Phases 02 and 03.** December 29 · The owner suggested a **to-do app** and a **notes app**. Choose the first case together during [API review](02-local-contexts.md#design-the-public-api-first). Describe what users expect before choosing a model or merge policy. [X-01](#exclusions) still limits the first release to demonstrated Where needs.

What should someone see after completing a task on one device while another renames it offline? What if one device edits a note while another deletes it? Can the same public API express each app’s intent without requiring the developer to know how CloudSyncKit delivers changes?

Revisit the relevant case when a rule changes. During design, walk through the declarations, edits and expected result on each device. Once the [simulated devices](03-transport.md#simulate-sync-across-devices) are available, replay the same edits in both delivery orders. Use [Q-20](#q-20) when the change crosses model versions. Record any failure with the smallest sequence that reproduces it and the assumption it challenges. A different product preference alone need not change the framework.

## Plan review

**December 26, 2026 · [#754](https://github.com/kyleve/Stuff/pull/754)** · Reviewed all six phases, the examples and the branch diff against main `3e223343a` from `7e8f8584e` through [the revised tests](https://github.com/kyleve/Stuff/commit/a3d25e57f7fe4f26f7ac2ef92ae83b4d23cdf3b0) and this revision. Rechecked the five [API threads](#q-09) at `71ed862de` at 15:49 UTC. All had replies. [Previous reviews](https://github.com/kyleve/Stuff/blob/7e8f8584e3896feea251d6518f6c8a83bcf4c0b3/Plans/2026-12-18-cloud-sync-kit/README.md#plan-review) retain the earlier evidence.

- **Readability.** Independent readers had to infer how two valid changes could stall, when the store grants access and how to retry an accepted move. Added outcome summaries, a [batch diagram](03-transport.md#can-a-tablet-open-after-batch-40) and worked comparisons. On rereading, reviewers could explain the difference between a stale editor and a retired session. Checked all four figures at narrow and wide sizes.
- **Technical review.** Independent architecture, lifecycle and Swift reviewers traced a new stay color through a linked move and cold launch. Rechecks covered lazy opening, permission through installation, late results, replacing the newest pending child and [refreshing availability](04-where.md#prove-one-workflow-before-moving-the-rest). [Q-09](#q-09) remains a proposal. [Q-10](#q-10) records a backup risk before adoption.
- **Evidence.** Independent correctness, test design and simplicity reviews checked the models and fixtures. A local correction now [retries staged work](https://github.com/kyleve/Stuff/commit/71ed862de5696105515b336df9bc8ac997c7c35f). Each delivery has an expected result. [Two complete deliveries still stall](experiment-results.md#when-every-edit-has-arrived), leaving [Q-06](#q-06) open.
- **Limits.** The selected WhereCore run recorded 1,049 passes and three opt-in skips. The [23 focused tests](experiment-results.md#reproducing-the-result) included the benchmark. All 44 bounded cases matched expectations. Their scope excludes the new failures. The sketches passed syntax and formatting checks only. No real store migration, device transfer or live CloudKit run took place.

December 26 · Reviewed [Q-11](#q-11) against the exact retry bytes and conditional publication in `6533d33e6`. A device can miss an announcement. The proposed persistent check still needs a mixed-format replay. The question leaves phase statuses and earlier evidence unchanged.

**December 27 · Phase 02 discussion, starting at `9e3dd312e`.** An independent reader rechecked [the API examples](02-local-contexts.md#design-the-public-api-first) after we distinguished opening the store from granting access and clarified which writes remain queued offline. A separate technical reviewer checked the six phases and Swift sketches. The [comparison](02-local-contexts.md#compare-local-stores) now checks for hidden scans and accepts safe serialization of competing writes. We clarified when [transport probes need the local save path](03-transport.md#simulate-sync-across-devices). Both questions remain open. Neither store has been measured for this workload.

December 27 · Reviewed [Q-13](#q-13) against `e0f7dae1a`. An independent reader checked the distinction between a local removal and two merged removals. Technical review confirmed [Where’s picker behavior](04-where.md#when-two-devices-choose-regions) and prompted the example of restoring a minimum of two in steps. After the owner accepted the rule, rechecked the changes from `cb19eb85d` against the local save and import paths in the plan. The API and replay cases remain unimplemented.

December 27 · Reviewed [queries](#q-09) and [saved calculations](#q-14) from `35777bd5f`. An architecture reviewer distinguished primary membership from retained regions. An independent reader rechecked when reads must be safe and when observer delivery can wait. Technical review found a generation-wide [correction check](02-local-contexts.md#can-one-query-supply-the-ids-for-another) and a gap in testing only June. Rechecked [the Nevada example](04-where.md#when-other-hides-a-changed-visit) at two cutoffs, including a delayed calculation. Both questions remain open. The Swift examples have only been parsed.

December 27 · Reviewed [region lifetime](02-local-contexts.md#how-long-does-a-saved-region-live) from `b6189aaf7`. An independent reader checked the distinction between saved settings and primary links. Technical review identified the [expiry exception](02-local-contexts.md#replace-an-expired-copy) and how a place name could hide an incorrect day. Rechecked [both empty lists](04-where.md#when-france-stops-being-primary), backup authorship and retry after deselection against Where’s readers and the region plan. The [compiler checks](#q-09) used isolated declarations. Generated APIs, storage and sync behavior remain unverified.

December 27 · Reviewed [detached drafts](02-local-contexts.md#when-does-the-editor-see-spain) from `cf4cccb33`. Rechecked [#754](https://github.com/kyleve/Stuff/pull/754) feedback at 17:44 UTC. Architecture review caught the difference between reverting a copy and reversing a staged edit. An independent reader rechecked the two outcomes before the sheet opens. Technical review prompted the [destination-only check](04-where.md#prove-one-workflow-before-moving-the-rest), lost-reply example and [old drafts submitted through fresh contexts](02-local-contexts.md#discarding-an-accounts-local-copy). Swift 6.4.2 accepted two isolated call sequences against stand-in types and rejected four invalid uses. Both sketches passed parsing and formatting. These checks cannot establish runtime behavior. [Q-09](#q-09) remains open.

December 27 · Reviewed [retained snapshots](02-local-contexts.md#when-does-a-snapshot-advance) from `4f8b14f59` and rechecked [#754](https://github.com/kyleve/Stuff/pull/754) feedback at 19:33 UTC. Architecture review separated the local view from the last saved commit. An independent reader rechecked [both copy outcomes](02-local-contexts.md#can-staging-refresh-the-callers-copy) and what “current” means on S42. Technical review caught missing membership evidence, a refresh racing with typing and an [overlap warning](04-where.md#when-a-neighbor-arrives-after-opening) that could read a different revision. Rechecked those cases against the revised examples and Where’s preview rules.

Isolated Swift 6.4.2 runs reproduced both outcomes with Broadway’s earlier wrapper. Where’s `PlannedStayEdit` gave identical results with all stays and with matching arrivals in 1,536 synthetic departure-only cases using stand-in date and stay types. The [SQLite check](02-local-contexts.md#compare-local-stores) used two readers in one process. The sketches passed parsing and formatting. These checks leave the generated API, editor integration and long-lived storage costs open under [Q-09](#q-09) and [Q-12](#q-12).

December 27 · Reviewed [draft comparisons](02-local-contexts.md#which-fields-should-the-editor-compare) from `751593d57` and rechecked [#754](https://github.com/kyleve/Stuff/pull/754) feedback at 20:13 UTC. Architecture review separated original values from edits to submit. An independent reader rechecked [both submission orders](04-where.md#prove-one-workflow-before-moving-the-rest) and what the parent shows after [reset](02-local-contexts.md#what-does-reset-restore). Technical review tightened the distinction between staging and saving and verified that an earlier Italy edit would expose a stray France write.

Eight isolated Swift 6.4.2 cases used stand-in values to vary when the copy was edited, whether the caller reset or reassigned it and whether a date changed in the editor. They preserved untouched dates and the original values. A fresh Spain choice and a retry could have identical values, edited fields and starting revision. At that review, [Q-09](#q-09) still left retry recognition and reset behavior open. The sketches passed parsing and formatting. Neither the app nor synchronization ran for this update.

December 27 · Reviewed [equal assignments](02-local-contexts.md#when-does-an-assignment-create-an-edit) from `edf7262da` and rechecked [#754](https://github.com/kyleve/Stuff/pull/754) for new feedback at 20:27 UTC. Architecture review caught an accepted submission that matched the staged value. An independent reader rechecked when to skip [repeated edits](02-local-contexts.md#how-can-the-editor-recognize-a-retry). Technical review added the case where a new symbol arrives alongside a previously accepted color.

Swift 6.4.2 checked the values of all ten `@Synced` fields against an `Equatable` constraint using isolated declarations from Where. A synthetic replay with labeled edits preserved a new symbol alongside a newer color. Remembering only submissions that changed the editor brought Spain back after France. Remembering both accepted Spain edits kept France. These checks exercise the proposed comparison rules. They leave generated setters, storage costs and integration open under [Q-09](#q-09).

December 27 · Reviewed [observable instances](02-local-contexts.md#what-should-a-swiftui-control-bind-to) from `c1229ca76` and rechecked [#754](https://github.com/kyleve/Stuff/pull/754) for new feedback at 20:36 UTC. Architecture review distinguished sharing one form from reopening the same stay. An independent reader rechecked [the two refresh choices](https://github.com/kyleve/Stuff/blob/609bd0d1b432d16778ad7be2ec4cb5a311626392/Plans/2026-12-18-cloud-sync-kit/04-where.md#two-forms-for-the-same-stay). Technical review added the generation requirement, separate tests for property tracking and mounted controls, and a destination-only submission after the sheet changes dates. Rechecked each against the existing Where editor.

An isolated Swift 6.4.2 trial used real SwiftUI bindings, handwritten observable types, a stand-in editor and Where’s region, date window and boundary declarations. Per-field accessors isolated readers across fields and instances. Turning on Flexible Dates changed the control state while the date window remained equal. This checks the proposed interaction in isolation. Generated code, mounted screens, refresh and read-only rows remain unverified under [Q-09](#q-09).

December 27 · Reviewed [parent updates](02-local-contexts.md#how-does-a-sheet-update-the-parent-form) from `609bd0d1b` and checked [#754](https://github.com/kyleve/Stuff/pull/754) for new feedback at 20:48 UTC. Architecture review found that a detached draft had no connection to the editor. The [revised sketch](WhereModel.swift#L269-L286) opens the form on that editor. An independent reader distinguished [two forms sharing an editor](https://github.com/kyleve/Stuff/blob/a4b86cd0cdd65ba513d5b6c149262b1773189b96/Plans/2026-12-18-cloud-sync-kit/04-where.md#two-forms-for-the-same-stay) from a second window after the examples named their owners. Technical review added checks for accepted edits that change no value and for the revisions each form keeps. That review left the identity of the submitting form open.

Swift 6.4.2 type-checked the form and editor excerpts together using SwiftUI and stand-in types. An isolated comparison covered 48 combinations of delivery order, destination proposal and private departure. Matching the accepted edit preserved later typing. Applying updates in arrival order could reverse Undo. These checks exercise the examples only. The generated API, live observation and mounted controls still need verification.

December 27 · Reviewed [reset and Undo](02-local-contexts.md#what-does-reset-restore) from `e776b05d1` and checked [#754](https://github.com/kyleve/Stuff/pull/754) for new feedback at 20:54 UTC. An independent reader rechecked the France example after we specified the step where the copy still holds an edit. Technical review added [a delayed update](https://github.com/kyleve/Stuff/blob/a4b86cd0cdd65ba513d5b6c149262b1773189b96/Plans/2026-12-18-cloud-sync-kit/04-where.md#two-forms-for-the-same-stay) to distinguish the parent’s accepted revision from the last one the form displayed. Checked the three date outcomes and both destination submissions against the decision. These are design examples. The generated types and mounted forms remain untested.

December 27 · Reviewed [context identity](02-local-contexts.md#what-should-a-swiftui-control-bind-to) from `a4b86cd0c` and checked [#754](https://github.com/kyleve/Stuff/pull/754) for new feedback at 21:05 UTC. Architecture review traced the original departure through neighbor selection. A fresh reader distinguished bound input from query results after we separated the examples. Technical review added [a return to the same date](04-where.md#two-forms-for-the-same-stay) while confirming and checked which labels remain visible after picker dismissal.

Swift 6.4.2 ran both lookup examples with SwiftUI bindings, a handwritten observable and a stand-in context. A write through one lookup notified the other once. The parent, sibling, different stay and new editor stayed unchanged. This tests binding behavior with shared references. Concurrent loading, child saves, generated code and mounted views remain unverified.

December 27 · Reviewed [unsaved reads](02-local-contexts.md#what-does-the-child-read-before-save) from `38dfd7d9d` and checked [#754](https://github.com/kyleve/Stuff/pull/754) for feedback at 21:17 UTC. Architecture review found that a fresh read after typing could miss the original neighbor. An independent reader distinguished the child’s preview from the saved forecast after the example named both. Technical review added [checks for page order and detached copies](04-where.md#query-a-trip-while-editing) and separated the parent’s accepted dates from its private input when validating a sheet.

An isolated Swift 6.4.2 check used [Where’s stay](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift), [move logic](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift), synthetic inputs, an array and a stand-in catalog lookup. March 16–15 failed validation. March 16–20 counted five days. Overlapping flexible windows failed and equal endpoints passed. Looking up the neighbor from the original March 10 departure moved both stays. Starting from the proposed March 12 departure missed the neighbor. The draft API remains a proposal. CloudSyncKit queries, cursors, observation and mounted forms still need testing.

December 27 · Reviewed [explicit editable projections](02-local-contexts.md#which-projection-should-the-caller-request) from `0f77a9e93`. Architecture review traced the error type to the constructor. A reader rechecked the difference between a thrown error and a recoverable event after we added [a second invalid stay](04-where.md#query-a-trip-while-editing). Technical review found a missing [Home check](WhereModel.swift#L335-L345). The preview now distinguishes invalid Home from a stay that fails the same region rule.

In Swift 6.4.2 an isolated copy of Where’s untyped initializer could not forward a typed validation error. Giving the initializer and the validation chain typed signatures worked. The [example switch](02-local-contexts.md#which-errors-can-a-read-throw) needed an invalid row case for stays. The ID and editable reads needed only the source case. A single stream delivered the invalid stay and the correction. An injected storage error ended the stream. The Home check accepted `nil` and rejected `.other` as Where does today.

These trials used synthetic inputs, SwiftUI bindings, handwritten query and editor types and a stand-in catalog lookup. They leave generated APIs, storage, cursor behavior, actual observation and mounted controls unverified.

December 27 · Reviewed [readers and editors](02-local-contexts.md#what-can-a-display-change) from `241192d8b`. Architecture review caught a sort after validation that could report the wrong stay. An independent reader caught an unusable cursor in the [two-error example](04-where.md#query-a-trip-while-editing). The trial now gets its cursor from the first valid page. Technical review separated [submitting the proposal from saving it](04-where.md#which-trip-does-a-summary-show) and checked that a display could still reach a writer if it separately requested session services.

In an isolated Swift 6.4.2 trial with [the earlier reader excerpt](https://github.com/kyleve/Stuff/blob/d5a37105e9d665013f1a23a8facf8451390e57b0/Plans/2026-12-18-cloud-sync-kit/WhereModel.swift#L192-L215), synthetic stays and stand-in contexts, the calendar kept France while the preview showed Spain, a date error and the correction. Reversing input order preserved the first error by arrival and ID. Selecting one row at a time kept page one readable when page two failed. From another Swift file the compiler rejected 11 attempts to mutate or reach the writer through the readers and accepted four intended calls. The trial supplied changes and page boundaries directly. Actual subscriptions, cursor handling, isolation, writes and mounted screens remain unverified.

December 27 · Reviewed [opening an editor from a reader](02-local-contexts.md#where-does-a-new-editor-save) from `d5a37105e`. Architecture review caught a private departure that could hide a neighbor. A fresh reader asked whether the parent must stage Spain. [Reset now distinguishes the two options](04-where.md#which-trip-does-a-summary-show). Technical review separated what the sheet displays from what it can commit. The proposed reader can open an editor and holds the last valid view. This supersedes the earlier restriction and preview error behavior.

In an isolated Swift 6.4.2 trial with [the revised sketch](WhereModel.swift#L192-L251), synthetic stays and stand-in contexts, both early and late subscribers kept the previous trip and Home during a date error. The warning cleared even on return to identical dates. From a separate file, five intended calls compiled and eleven attempts to mutate directly or reach hidden operations failed. [Where’s existing comparison](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L72-L81) rejected Spain against France. Its neighbor lookup found the match on the 10th and missed it on the 12th. These checks supplied the changes directly. Subscription scheduling, nested saves, storage and mounted screens remain unverified.

December 27 · Reviewed [stale confirmation](02-local-contexts.md#what-if-the-prompt-is-out-of-date) from `2badf887e`. Architecture review separated the disposable move from a retained child. A fresh reader caught a misleading [12 / 12](02-local-contexts.md#one-save-two-stays) before acceptance. Technical and lifecycle review exposed the missing original stay, an unchecked neighbor toggle and a dismissal that could lose an accepted commit. The [revised sketch](https://github.com/kyleve/Stuff/blob/48c187dd0af906c6a7ace97056c7188e659afc3d/Plans/2026-12-18-cloud-sync-kit/WhereModel.swift#L430-L491) exposes both originals, checks the toggle and returns the receipt if acceptance won.

An isolated Swift 6.4.2 trial ran the [UI handlers](https://github.com/kyleve/Stuff/blob/48c187dd0af906c6a7ace97056c7188e659afc3d/Plans/2026-12-18-cloud-sync-kit/04-where.md#what-can-where-show-when-a-prompt-changes) with synthetic stays, Where’s `PlannedStayEdit` and a scripted sheet. Both delivery orders produced one review. A queued ready event could not revive the old prompt. Dismissal before or after acceptance left zero or one receipt respectively. A separate consumer module could read both originals and handle all six kinds of change. The trial supplied the races and outcomes. Real scheduling, atomic acceptance, manual merge and mounted UI remain unverified.

December 27 · Reviewed [the two closures and replacement prompt](WhereModel.swift#L450-L502) from `48c187dd0`. A reader caught that dismissing the old prompt could discard the replacement. Technical review found that a queued review could reopen a dismissed dialog. The [revised example](04-where.md#what-can-where-show-when-a-prompt-changes) checks the active ID before awaiting dismissal and distinguishes edits during validation from edits after a prompt is ready.

A separate Swift 6.4.2 consumer compiled the two trailing closures and failed to compile when either was missing. With a scripted sheet, observation and Confirm shared one replacement. Changing to March 14 during validation skipped the 13th. Changing it after validation required another review. Both runs used one preview request. A queued review could not reopen a dismissed prompt. Storage and access failures called neither handler. The trial supplied the timing and outcomes. Runtime validation and mounted presentation remain unverified.

December 27 · Reviewed the [library comparison](#what-other-sync-libraries-put-to-the-test) and [new questions](#q-15) against `7d354585b`. Independent architecture review identified the missing case before a tablet knows which trip changed. A fresh reader distinguished the [unknown trip](02-local-contexts.md#observe-a-result-across-types) from a known pending move after revision. The [three upload choices](https://github.com/kyleve/Stuff/blob/79906078d9afb5831465d1b61dcfdd3e777485e8/Plans/2026-12-18-cloud-sync-kit/README.md#q-16) now show what the tablet could actually display.

Independent technical review caught the distinction between gaps in one writer’s saves and gaps in published batches. It also checked [renewal during a blocked upload](#q-16) and the [local-only share extension](#q-17). The [delivery example](03-transport.md#inject-the-connection-into-each-device) now separates a logical part from the records that might carry it. Both reviewers rechecked the revisions. The earlier simulations did not test these schedules. No new policy is settled here.

December 27 · Reviewed [publication status](#q-15) against `3ded19562`. Independent architecture review traced both waits to the queued exports and verified IDs. A fresh reader caught ambiguous use of “publication” for a local write and unclear timing for the [offline tablet](04-where.md#can-where-confirm-the-move-while-gps-is-still-pending). The revised examples separate the local save, shared acceptance and tablet refresh.

Independent technical review caught the need to keep a [small reference](02-local-contexts.md#how-can-a-caller-follow-publication) after tree retirement and exclude verified saves from pending work during cleanup. Rechecked both passes after revision, including [cancellation and restart](03-transport.md#check-publication-while-recording-continues). Enumerating all 24 confirmation orders in the four-save example confirmed the table and exposed failures when checking only the queue size. This checks the illustration. The sync engine and its scheduling remain untested.

December 27 · Reviewed [one stalled upload](#q-16) against `95b7b9bb1`. Independent architecture review traced a fix through Where’s [local retry buffer](04-where.md#can-recording-continue-while-a-move-waits) and flagged the risk of blocking access renewal. A fresh reader questioned why a date move would create a GPS owner. The revised [two examples](02-local-contexts.md#save-current-values-and-pending-work-together) distinguish an existing collection from a new device’s settings. The reader rechecked both and the [March 12 starting point](03-transport.md#can-a-gps-fix-publish-first).

Independent technical review caught a checkpoint that could list only the published GPS fix but leak the phone’s unpublished March 14 dates. The [revised check](03-transport.md#can-a-gps-fix-publish-first) compares the phone, tablet and a fresh reader after batch 41. Checked the example against [Apple’s contracts](#what-could-actually-block-one-upload) and Where’s recorder. Neither the existing model nor a live transfer has exercised this order. [Q-16](#q-16) remains open.

December 27 · Reviewed [two ordering failures](03-transport.md#what-breaks-if-a-save-goes-ahead) against `e4ad849b2`. Independent architecture review called for the tablet to edit while the phone’s move was missing. A fresh reader checked which dates move together and why applying only a color change would alter the [whole-object rule](02-local-contexts.md#which-changes-compete).

Independent technical review caught [Where’s default of moving both endpoints](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L9-L73). Both runs now turn that off. The second example separates receiving a document from applying it. Isolated comparisons reproduced the two failures under those shortcuts. They leave [Q-16](#q-16) open. No implementation or live transfer ran.

December 27 · Reviewed [publication order](#q-16) and [model verification](#q-20) against `79906078d`. Independent architecture review caught a migration example that let GPS pass a rejected save. A fresh reader rechecked the phone and tablet as separate writers, the [extension question](#q-17) and the [comparison of Swift and TLA+ checks](04-where.md#what-needs-a-new-check).

Independent technical review caught a [replacement with an intact counter](03-transport.md#test-a-forced-resync) that could strand the next save. Both reviewers rechecked that example. An isolated check matched the [wait](02-local-contexts.md#how-can-a-caller-follow-publication) and [batch](03-transport.md#can-a-gps-fix-publish-first) tables and both batch groupings. The existing bounded checks do not establish the new order. No Swift or live transfer ran.

December 29 · Reviewed the [Q-20 clarification](#q-20) against `45472da51`. Checked the [four version examples](04-where.md#what-needs-a-new-check) against the [field declarations](02-local-contexts.md#adding-a-synced-field) and [replay scenarios](03-transport.md#replay-past-models). The examples distinguish a missing value from a new edit and a required update from a successful round trip. The verification method stays open. This was a plan review only.

December 29 · Reviewed [Q-21](#q-21) against `c7732704d`. Traced the [API comparison](02-local-contexts.md#design-the-public-api-first) to the [standalone consumer test](03-transport.md#simulate-sync-across-devices). Both use the same expected outcome. The choice of models and their conflict rules remains open.

## Review and delivery

[Planning PR #754](https://github.com/kyleve/Stuff/pull/754) carries [STU-391](https://linear.app/kve/issue/STU-391). Revision `6d3efced-9c1c-4325-96f0-017eb22ac442` covers this review of 01, 01a, 01b and outlines 02–04. The completed experiments retain their original scope and earlier evidence.

<details>
<summary>Earlier revisions and their reviewed sources</summary>

Each revision links to the proposal at the time. The [earlier delivery record](https://github.com/kyleve/Stuff/blob/7e8f8584e3896feea251d6518f6c8a83bcf4c0b3/Plans/2026-12-18-cloud-sync-kit/README.md#review-and-delivery) maps the decisions to their original phases.

| Decision | Named revision |
| --- | --- |
| Initial proposal | [`296d6ae5-0ce7-4718-bbfe-19eb8b9a94c3`](https://github.com/kyleve/Stuff/blob/2de4d09d7ada59c5f65f6f866818ac213f4397a4/Plans/2026-12-18-mr-sync/README.md) |
| December 19 storage design | [`b2d66a41-a0be-467d-b64a-c32b55220c82`](https://github.com/kyleve/Stuff/blob/6074199b505bfa45a3c59708e78a190efc5f3967/Plans/2026-12-18-cloud-sync-kit/README.md#review-and-delivery) |
| [Merge policies](https://github.com/kyleve/Stuff/blob/6aa7a9ebf31cc78d3ff5c0250b46db99c67dd7d1/Plans/2026-12-18-cloud-sync-kit/README.md#q-02) | [`93a999ee-1198-4eb4-a726-facb4a3f05d3`](https://github.com/kyleve/Stuff/blob/6aa7a9ebf31cc78d3ff5c0250b46db99c67dd7d1/Plans/2026-12-18-cloud-sync-kit/README.md#review-and-delivery) |
| [Explicit deletion](https://github.com/kyleve/Stuff/blob/b4b00fb98e38615ad79317f533d829be82e350c9/Plans/2026-12-18-cloud-sync-kit/README.md#q-02) | [`c17c10cd-3a8b-461b-8a3d-bd34eda31092`](https://github.com/kyleve/Stuff/blob/b4b00fb98e38615ad79317f533d829be82e350c9/Plans/2026-12-18-cloud-sync-kit/README.md#q-02) |
| [Nested commits](https://github.com/kyleve/Stuff/blob/ce7b7330803fb15c95718ebb964be1a1153df367/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | [`6f8aa01e-740f-4c0c-a91e-15546b4e9238`](https://github.com/kyleve/Stuff/blob/ce7b7330803fb15c95718ebb964be1a1153df367/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) |
| [Commit validation](https://github.com/kyleve/Stuff/blob/5eb7494e353a473e31d15362b79ce215cf551daf/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | [`8cff4d04-d47c-4731-b722-145f7c8cace5`](https://github.com/kyleve/Stuff/blob/5eb7494e353a473e31d15362b79ce215cf551daf/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) |
| [Failure policies](https://github.com/kyleve/Stuff/blob/00303cb42b39f5d8c724b6dbae26f2b51aa96aa1/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | [`92c66156-619e-46aa-9b82-ca1186b3c55e`](https://github.com/kyleve/Stuff/blob/00303cb42b39f5d8c724b6dbae26f2b51aa96aa1/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) |
| [Derived resolution issues](https://github.com/kyleve/Stuff/blob/ff6ad2265c492584bef3339d72600d964d7e4328/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) | [`8d747bc4-6939-48d4-b3ea-75a17beb3caa`](https://github.com/kyleve/Stuff/blob/ff6ad2265c492584bef3339d72600d964d7e4328/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) |
| [Explicit resolutions](#q-06) | [`4a1cd5c1-7eb8-442a-8203-fae116787c56`](https://github.com/kyleve/Stuff/blob/96b6f06529263aa5c2e6d12536aa5dd800877d5a/Plans/2026-12-18-cloud-sync-kit/README.md#q-06) |
| [Compaction](01a-compaction.md) | [`da1ed199-aaef-4a86-9065-d55db10edca3`](https://github.com/kyleve/Stuff/blob/13fc3c74f4a3afa8653ecd7e26dc86660817677e/Plans/2026-12-18-cloud-sync-kit/01a-compaction.md) |
| [Forced resync](#when-a-device-must-start-fresh) | [`c4189c75-0254-4d8f-87f3-8cd63417d5b3`](https://github.com/kyleve/Stuff/blob/ac6757c2763e622141b2fab5c503e3ecf22bb6c7/Plans/2026-12-18-cloud-sync-kit/README.md#when-a-device-must-start-fresh) |
| [Startup access](#before-the-first-edit) | [`d85fa25b-f90e-4299-ac82-6666e52cd180`](https://github.com/kyleve/Stuff/blob/e58239cccab523c27ef3c96c0736370b002f0b6d/Plans/2026-12-18-cloud-sync-kit/README.md#before-the-first-edit) |
| [Last successful sync](03-transport.md#when-can-a-device-edit-offline) | [`f8b4fa9d-04ed-4b44-baa2-a22efa2fa2cd`](https://github.com/kyleve/Stuff/blob/dc94bdba224e740deb50e05b9ea8ba30b3048558/Plans/2026-12-18-cloud-sync-kit/README.md#before-the-first-edit) |
| [Newest-first undo](02-local-contexts.md#rolling-back-a-child) | [`088b3ee0-379d-4336-94c1-96cf300ca463`](https://github.com/kyleve/Stuff/blob/93067a9dbc707dad231302a1eea5c468b5160359/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#rolling-back-a-child) |
| [Complete first sync](03-transport.md#verify-the-first-download) | [`fbbf78a1-ba0d-4425-af25-25bd17846c97`](https://github.com/kyleve/Stuff/blob/04b61cc4c842935c26bfaac6b57090e6600b4a96/Plans/2026-12-18-cloud-sync-kit/03-transport.md#verify-the-first-download) |
| [Catching up before launch](03-transport.md#when-to-stop-catching-up) | [`abe938fb-9e88-4704-843d-25586d3a5d6b`](https://github.com/kyleve/Stuff/blob/43a46121cbaf807f7c04e0e61460e2242006a3ed/Plans/2026-12-18-cloud-sync-kit/03-transport.md#when-to-stop-catching-up) |
| [Model history on main](04-where.md#when-to-freeze-the-model) | [`8814e01d-98f7-4071-bf3b-47f5b07f1d41`](https://github.com/kyleve/Stuff/blob/85b2ccd334c7da8bc348220bcf3d0abc0c19cfa7/Plans/2026-12-18-cloud-sync-kit/04-where.md#when-to-freeze-the-model) |
| [Development copy replacement](04-where.md#replacing-an-experimental-development-build) | [`e1e8d994-1f64-4e1e-afe4-7abbedd33666`](https://github.com/kyleve/Stuff/blob/bd49be5606c2aab957c3ed78ae22b67aa317a919/Plans/2026-12-18-cloud-sync-kit/04-where.md#replacing-an-experimental-development-build) |
| [Manual Development cleanup](04-where.md#replacing-an-experimental-development-build) | [`e2ba91b4-95bf-4332-be1d-4997f67d9188`](https://github.com/kyleve/Stuff/blob/0a0bd78b9872311fd3cbf27cf5303e54e1e75732/Plans/2026-12-18-cloud-sync-kit/04-where.md#replacing-an-experimental-development-build) |
| [Field compatibility](02-local-contexts.md#adding-a-synced-field) and [first transition](04-where.md#start-one-history-from-one-verified-export) | [`4f8e9b3f-b1ea-420c-ba82-3284f4940da6`](https://github.com/kyleve/Stuff/blob/6f737a0031bcb4cf8acbecb97ae34739d1461305/Plans/2026-12-18-cloud-sync-kit/README.md#review-and-delivery) |
| [Reconsidering hidden edits](https://github.com/kyleve/Stuff/blob/bbafb6d26df69cfcc04c949d454521fd8178c4df/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return) | [`7eb7eaab-fd6b-4afa-9062-7bc7df89e67f`](https://github.com/kyleve/Stuff/blob/bbafb6d26df69cfcc04c949d454521fd8178c4df/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return) |
| [Accepting displayed stay dates](02-local-contexts.md#when-a-hidden-arrival-can-return) | [`24dd0827-64b4-4e47-9a48-2b909cabcfc3`](https://github.com/kyleve/Stuff/blob/ed711dc5c14c1734c6d249300f9c0a8da360083e/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-hidden-arrival-can-return) |
| [Compaction equivalence](01b-equivalence.md) | [`c128a8e9-ac8f-4584-814a-5a8ce288d1ff`](https://github.com/kyleve/Stuff/blob/736de1d5c5e2efb196390b92a0435c917904f5b1/Plans/2026-12-18-cloud-sync-kit/01b-equivalence.md#what-the-comparison-showed) |
| [Whole-tree retention](#when-can-a-commit-tree-retire) | [`74f40f09-3149-4a6a-989f-e96d439df36a`](https://github.com/kyleve/Stuff/blob/a0b944852f9f83e436f790a409ffa667d93c052e/Plans/2026-12-18-cloud-sync-kit/README.md#when-can-a-commit-tree-retire) |
| [Outer commits as the unit of sync](#q-05) | [`d398be69-c21e-4f4d-a724-9a8a4fa00380`](https://github.com/kyleve/Stuff/blob/b34caf3552c86a14ca56128b4140e7c768fd35a8/Plans/2026-12-18-cloud-sync-kit/README.md#q-05) |
| [Validation inputs in the commit](02-local-contexts.md#what-travels-with-an-edit) | [`c51fb207-a089-4854-b30b-f8d9ae67ebc3`](https://github.com/kyleve/Stuff/blob/997139cd955bfc0a6d25a642f41b4aa0d94bb5f2/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-travels-with-an-edit) |
| [Declarative validation and behavior](02-local-contexts.md#declaring-a-linked-move) | [`e7a33173-399b-4cc0-8938-979a5a851248`](https://github.com/kyleve/Stuff/blob/7cf4fbdcd190de98e8f946248377809ff8eddeeb/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#declaring-a-linked-move) |
| [Ownership and validated actions](02-local-contexts.md#who-owns-a-stay) | [`9bfea964-0f34-4513-8aa8-576d5b8ab824`](https://github.com/kyleve/Stuff/blob/67fcb30d8662183268417d40c46b53d7a1a43fdb/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#who-owns-a-stay) |
| [When an action’s rule stops applying](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) | [`b0ccdb86-c8bb-4512-b4ae-0d1bceaa1798`](https://github.com/kyleve/Stuff/blob/e0b0babc8e6b0648a0907a2a8a217bb32371ce83/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-later-edit-can-leave-a-gap) |
| [Revision levels and shared history](02-local-contexts.md#what-each-revision-tells-us) | [`3c0d798f-417c-452f-8c6a-958091baa70a`](https://github.com/kyleve/Stuff/blob/a2f08b116ac06618120e4bde8ea5f72af052e5e8/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-each-revision-tells-us) |
| [When the tablet loses the date](02-local-contexts.md#what-if-the-tablet-loses-the-date) | [`9c73ae43-b5f6-4c34-9125-9cbb36704e4e`](https://github.com/kyleve/Stuff/blob/f5802edfe1244f70596bfa6a82010e34b242813d/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-if-the-tablet-loses-the-date) |
| [Merge granularity and to-many membership](02-local-contexts.md#which-changes-compete) | [`a79dcc5f-a2ef-4202-be6c-df1ac42931ca`](https://github.com/kyleve/Stuff/blob/8fb36d05fe7ba5e5eeb574362bda4c3b6e2c049d/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#which-changes-compete) |
| [Concurrent changes to one membership](02-local-contexts.md#does-france-stay-a-favorite) | [`24c17357-fadb-47ac-b687-683a88d1b52b`](https://github.com/kyleve/Stuff/blob/3d6e8d2fa57aff9be0293d4f1586cb08bec5d6cf/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#does-france-stay-a-favorite) |
| [Explicitly linked fields](02-local-contexts.md#which-fields-does-the-action-link) | [`1cb082ab-3af9-49a3-8814-d35fbd3fab4e`](https://github.com/kyleve/Stuff/blob/9d6377ba5a972bbdd0eb89345099a8925c135690/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#which-fields-does-the-action-link) |
| [One save with two independent links](02-local-contexts.md#one-save-two-shared-days) | [`aef44cdc-c03c-4f9e-87ac-670380d42e19`](https://github.com/kyleve/Stuff/blob/cbf5b8dc42c223a8d73b833d874eacf33072fbff/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#one-save-two-shared-days) |
| [One action for the complete reschedule](02-local-contexts.md#when-to-use-one-action) | [`b95258b9-f898-421d-ada9-baaae26604f9`](https://github.com/kyleve/Stuff/blob/3e5cf19c3619eb56b91438fa5d8bb9cd54a3e273/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-to-use-one-action) |
| [One publication point per history](03-transport.md#one-publication-point-per-history) | [`8560f63e-f461-41bf-be55-c8ff76052f11`](https://github.com/kyleve/Stuff/blob/68d034df2df7eed44d16d82a46d72ab21cdc9305/Plans/2026-12-18-cloud-sync-kit/03-transport.md#one-publication-point-per-history) |
| [Online creation of a synced history](03-transport.md#establish-an-empty-history) | [`0aa9fbe3-b9c1-4e36-aa53-363935af3788`](https://github.com/kyleve/Stuff/blob/0451a80020da90914003dc1e7161532c4444662e/Plans/2026-12-18-cloud-sync-kit/03-transport.md#establish-an-empty-history) |
| [One Account tree and independent region choices](04-where.md#when-two-devices-choose-regions) | [`dd1a8ad9-03ab-4022-abb7-3cbd5a3fa4d1`](https://github.com/kyleve/Stuff/blob/d164261ec6290071fdb2c601c5d86913b9bd3d43/Plans/2026-12-18-cloud-sync-kit/03-transport.md#publish-the-first-account-tree) |
| [Initialization without recording](04-where.md#can-a-device-initialize-without-recording) | [`99a594d2-3bdc-4176-ac4d-3945c7f94bde`](https://github.com/kyleve/Stuff/blob/74b6b3444df9a834f9238f73bcf1dc10db7a11e8/Plans/2026-12-18-cloud-sync-kit/04-where.md#can-a-device-initialize-without-recording) |
| [Starting data version](03-transport.md#which-data-version-starts-a-history) | [`b62630d3-751e-4249-b10a-ec1c2fb9e9c9`](https://github.com/kyleve/Stuff/blob/7e8beb4c6c891e4557d9647fb0d824847babff78/Plans/2026-12-18-cloud-sync-kit/03-transport.md#which-data-version-starts-a-history) |
| [Atomic initialization](03-transport.md#publish-the-first-account-tree) | [`c8aaadf4-6ca7-4618-824d-8747dcf022b0`](https://github.com/kyleve/Stuff/blob/fbbc3c944535ac08ea10c0615e11e7f624dad048/Plans/2026-12-18-cloud-sync-kit/03-transport.md#publish-the-first-account-tree) |
| [Upgrade authorization](04-where.md#when-can-a-tablet-upgrade-an-existing-history) | [`e05fcc78-e389-4e45-bf3b-40028eb000eb`](https://github.com/kyleve/Stuff/blob/7c7a6fb9c79df9e92d57fb18e5ead4c4c1efd51b/Plans/2026-12-18-cloud-sync-kit/04-where.md#when-can-a-tablet-upgrade-an-existing-history) |
| [Waiting for an upgrade](04-where.md#waiting-for-another-device) | [`0b6042ef-b4d2-4689-a9cd-2751bd7b3c2a`](https://github.com/kyleve/Stuff/blob/3a762e60ac087343d1862e8b6bfc2de9920838eb/Plans/2026-12-18-cloud-sync-kit/04-where.md#waiting-for-another-device) |
| [Wait after a permission change](04-where.md#when-the-tablet-becomes-eligible-to-record) | [`1d268b6c-661d-49da-9a81-4e3d6e1f5b47`](https://github.com/kyleve/Stuff/blob/ff39693faa2766f49e108dda7dbf44956b9304f2/Plans/2026-12-18-cloud-sync-kit/04-where.md#when-the-tablet-becomes-eligible-to-record) |
| [Migrations on domain objects](02-local-contexts.md#migrate-ordinary-domain-objects) | [`511661a4-2658-4898-8248-afd73d7eb381`](https://github.com/kyleve/Stuff/blob/b706cc2499840dbaa66137317c474dc73539a8f6/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#migrate-ordinary-domain-objects) |
| [Independent local migrations](03-transport.md#one-upgrade-independent-local-migrations) | [`b2a3654a-ae55-4c2f-aa2c-a2a0f8efd7b4`](https://github.com/kyleve/Stuff/blob/286e8ba096935a45b5437e1340ab511063ea6c53/Plans/2026-12-18-cloud-sync-kit/03-transport.md#one-upgrade-independent-local-migrations) |
| [Validation before activation](03-transport.md#validate-the-history-before-publishing) | [`297cadaa-4b65-44f8-8dfd-f7cf3acc3037`](https://github.com/kyleve/Stuff/blob/8dc845a2c821514a3ec9c336c052ed408c983f78/Plans/2026-12-18-cloud-sync-kit/03-transport.md#validate-the-history-before-publishing) |
| [Migration failure policies](02-local-contexts.md#how-a-migration-handles-failure) | [`466e86b8-23ff-440a-9c9d-56a7d7c874af`](https://github.com/kyleve/Stuff/blob/e2206d7008b60b5a21f33ed3aa5fd1583b1df111/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#how-a-migration-handles-failure) |
| [Quarantine recovery](02-local-contexts.md#when-a-quarantined-value-can-return) | [`dc03ba25-611e-4d46-b2f7-81ddcc4b62e2`](https://github.com/kyleve/Stuff/blob/841c9e64be293ea940b5b00b3772c1f72aff9d6e/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#when-a-quarantined-value-can-return) |
| [Published commit IDs in 02 and 03](03-transport.md#which-commits-were-published) | [`4d45a1c6-e7f0-4201-b63d-e47f8728b499`](https://github.com/kyleve/Stuff/blob/9141570c35428d00e61475a8bad37b43e2ae2ee5/Plans/2026-12-18-cloud-sync-kit/03-transport.md#which-commits-were-published) |
| [Account departure in 02–04](03-transport.md#when-the-icloud-account-changes) | [`3e956024-2875-4802-86a4-4f8dd3cabd36`](https://github.com/kyleve/Stuff/blob/bb94a47807f807d6d5056cc45fa75d8f1a8498a7/Plans/2026-12-18-cloud-sync-kit/03-transport.md#when-the-icloud-account-changes) |
| [Local fields and the recording question in 04](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) | [`d7398046-e5a4-4db6-b3f1-49de17a0ec46`](https://github.com/kyleve/Stuff/blob/e9f0261b1d02b2319f2d24a852361846f0170272/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model) |
| [Local field retention in 02](../../Apple/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) | [`db5fea91-9abf-4faa-bd5d-28c921cfe0bd`](https://github.com/kyleve/Stuff/blob/c3636e20f2c1de3c4e2dd36d70b9b55c311b4b8e/Shared/CloudSyncKit/ROADMAP.md#what-survives-a-forced-resync) |
| [Recording on return in 02–04](04-where.md#should-recording-preferences-sync) | [`747a0de4-633c-46aa-a22c-7f503983861b`](https://github.com/kyleve/Stuff/blob/e7abdbdfffdb02d32098323942a3b804d7e355ef/Plans/2026-12-18-cloud-sync-kit/04-where.md#should-recording-preferences-sync) |
| [Upgrade retries in 02–04](03-transport.md#when-recording-keeps-changing-the-history) | [`4d66348b-7533-46b6-a1d3-55856bcb286a`](https://github.com/kyleve/Stuff/blob/62214a89a87f555ebc0edd79eee20b7871972a6f/Plans/2026-12-18-cloud-sync-kit/03-transport.md#when-recording-keeps-changing-the-history) |
| [Commit documents in 02 and 03](03-transport.md#send-one-outer-commit) | [`d2c730ad-7158-4aba-8f51-d02e4293cf7c`](https://github.com/kyleve/Stuff/blob/3ac1b886ffa719ba69108349a45c84534613bd08/Plans/2026-12-18-cloud-sync-kit/03-transport.md#send-one-outer-commit) |
| [Multi-device integration tests in 03 and 04](#q-08) | [`59d0a9bf-4b41-4e87-afff-a1b647e1a19c`](https://github.com/kyleve/Stuff/blob/e999022dc313c41a60fd45d16488530d10221668/Plans/2026-12-18-cloud-sync-kit/README.md#q-08) |
| [Injected dependencies in 03 and 04](03-transport.md#inject-the-connection-into-each-device) | [`3468178f-55f1-4809-b54b-93207ff63d12`](https://github.com/kyleve/Stuff/blob/27d4d0bd5bb0cb96b2e1663b641ffd05f0154510/Plans/2026-12-18-cloud-sync-kit/03-transport.md#inject-the-connection-into-each-device) |
| [Consumer merge tests in 03 and 04](04-where.md#test-a-merge-from-where) | [`52501649-a743-4360-afd3-6b99d86cb533`](https://github.com/kyleve/Stuff/blob/fd6071ba488281b6be75e2f44a2466153abbcbb4/Plans/2026-12-18-cloud-sync-kit/04-where.md#test-a-merge-from-where) |
| [Manifests and exact retries in 02–04](03-transport.md#verify-the-published-manifest) | [`d15ad3d9-8e4f-4b8a-8644-86972e45b1e6`](https://github.com/kyleve/Stuff/blob/c98693e5da266551948e3455c067f0bbca4da190/Plans/2026-12-18-cloud-sync-kit/03-transport.md#verify-the-published-manifest) |
| [Checkpoint recovery during delivery in 02 and 03](03-transport.md#when-a-download-outlives-its-commit) | [`f748bd19-0b2a-41d2-bf86-33f29d2ce176`](https://github.com/kyleve/Stuff/blob/f36948b6ac6771b9913510a394d31707748b7997/Plans/2026-12-18-cloud-sync-kit/03-transport.md#when-a-download-outlives-its-commit) |
| [Ordinary refresh for interrupted downloads in 03](03-transport.md#when-a-download-outlives-its-commit) | [`113f3550-89da-418c-bccd-e277aacd7779`](https://github.com/kyleve/Stuff/blob/f79ce85f28273b382772e4e1e059ec5f43c335a7/Plans/2026-12-18-cloud-sync-kit/03-transport.md#when-a-download-outlives-its-commit) |
| [Discarded save notifications in 02–04](02-local-contexts.md#notify-the-app-about-discarded-saves) | [`375d0e71-01e2-4e93-bf7a-7fc8623ab619`](https://github.com/kyleve/Stuff/blob/bb114499e53f1dbb704fe8e3d9072b59ed0557f2/Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#notify-the-app-about-discarded-saves) |
| [Complete checkpoint manifests and shared parts in 03](03-transport.md#reuse-unchanged-checkpoint-parts) | [`4b7b4028-80b4-4c05-a7ef-fddc64819938`](https://github.com/kyleve/Stuff/blob/66292e50f786d9cfd45231f5128396841062194d/Plans/2026-12-18-cloud-sync-kit/03-transport.md#reuse-unchanged-checkpoint-parts) |
| [Internal checkpoint grouping proposal in 03](03-transport.md#how-to-group-checkpoint-data) | [`e0b908f2-4d1a-4483-9d8a-bfa8218fdc87`](https://github.com/kyleve/Stuff/blob/c01b45aa3cee04f1b0ff247823bfafea33d151f0/Plans/2026-12-18-cloud-sync-kit/03-transport.md#how-to-group-checkpoint-data) |
| [CloudSyncKit owns checkpoint placement in 03](03-transport.md#how-to-group-checkpoint-data) | [`2dad0f06-d910-4be4-9d2c-54afc2b1db45`](https://github.com/kyleve/Stuff/blob/8f2dd97a2f2006050888eaff136f2dc6fbf53813/Plans/2026-12-18-cloud-sync-kit/03-transport.md#how-to-group-checkpoint-data) |
| [Offline access with pending uploads in 02–04](03-transport.md#when-can-a-device-edit-offline) | [`5a7ab9c1-a190-4bd9-be62-b9892ade4e76`](https://github.com/kyleve/Stuff/blob/6ea12704804db865bbdd64c94a096991aa4f8239/Plans/2026-12-18-cloud-sync-kit/03-transport.md#when-can-a-device-edit-offline) |
| [Where model and editor proposal in 02 and 04](WhereModel.swift) | [`fa22dd01-f53e-4366-99fb-a31c264bd568`](https://github.com/kyleve/Stuff/blob/85dab78bd72a03162bb876b187f232a564079580/Plans/2026-12-18-cloud-sync-kit/WhereModel.swift) |
| [First API review and database proposal in 02 and 04](WhereDatabase.swift) | [`48c093be-6a3f-4409-95d3-72fb49a09032`](https://github.com/kyleve/Stuff/blob/a2a356da21440dbeff1bbe13567560da0bcb3fac/Plans/2026-12-18-cloud-sync-kit/README.md#q-09) |

</details>
