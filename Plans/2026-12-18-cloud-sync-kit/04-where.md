# 04. Move Where onto CloudSyncKit without losing history

**Status** `outline` · **Depends on** [02 · Local contexts](02-local-contexts.md) and [03 · Transport](03-transport.md) · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

## Summary

A new phone can offer setup too early or undercount a trip if the traveler’s saved regions and GPS samples arrive at different times.

1. **Wait for the full history before setup.** Keep the same authorized store from the first lookup through service assembly. An interrupted check offers Retry before editing or recording can start.
2. **Preserve trips across devices and app versions.** Compare a linked move, an independent destination edit and a later correction with the calendar, forecast and restored records. Check named visits even when the daily labels stay unchanged. Require an update when an older client could change the meaning of a day.
   Keep the last valid preview while the form shows a date error. If a proposed date changes during confirmation, keep the new input and ask again. The calendar keeps the saved trip until the outer save.
3. **Start one history from a verified export.** Reconcile the original phones first. Only one device seeds the new history. Every other device downloads it.
4. **Keep consent tied to the right installation.** A new installation needs confirmation. A returning installation can resume only after [checking the account, preference and permission](#should-recording-preferences-sync). A stalled upload delays that writer’s later publications. Authorized recording continues locally.

Adoption depends on local and transport evidence. The first rehearsal would use isolated data. Nothing in this outline changes an existing installation or authorizes release.

## Review focus

- [One display, two sources](#which-trip-does-a-summary-show) What does a summary opened during a date error show? Where should a new sheet save?
- [A confirmed move with work still pending](#can-where-confirm-the-move-while-gps-is-still-pending) What can the phone say about March 12 if the tablet is offline?
- [Two fixes while the move is stuck](#can-recording-continue-while-a-move-waits) Can both survive a restart even with space for only one sample in the local retry queue?
- [Checking a model change](#what-needs-a-new-check) Could the older app safely edit a stay it cannot display in gold? Which check would catch a lost color revision?
- [One stay on two screens](#two-forms-for-the-same-stay) Can two lookups share typing while a separately cancelable sheet keeps its input private?
- [Confirming March 12 after choosing March 13](#what-can-where-show-when-a-prompt-changes) What information does the UI need to offer a new preview, compare edits or dismiss the dialog?
- [A stay with unfinished dates](#query-a-trip-while-editing) Can the traveler find the stay under Spain while correcting the dates? Can an editor query recover from a date error without resubscribing?
- [A delayed Ontario sample](#use-the-existing-launch-gate) Can the first forecast omit March 10 or a late setup result open the wrong account?
- [A preview that still looks current](#prove-one-workflow-before-moving-the-rest) Which change should require confirmation again? Saving stale evidence can settle a conflict the traveler never saw.
- [Show Latest Changes](#when-a-neighbor-arrives-after-opening) Can an editor still see the original trip while a newer neighbor changes the meaning of Save?
- [The Nevada correction](#when-other-hides-a-changed-visit) Which inputs tell the destination picker that a June visit disappeared even though both days still say Other?
- [A changed model on main](#when-to-freeze-the-model) Can a compatible older writer keep the color of both stays when a shared day moves? A valid date edit could erase another user’s choice.

## Use the existing launch gate

Today [WhereBootstrap](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift#L424-L455) opens one store, checks that each onboarding read still belongs to it and retains it for service assembly. Keep that ownership. The **grant** identifies one account session, the **opening** identifies one store instance and the **generation** identifies the history inside it.

The current [compatibility check](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L243-L280) can block a v7 tablet on v6 before it can ask to upgrade, or advance the version for a recorder. Running that check unchanged would bypass [Wait or explicit confirmation](#when-can-a-tablet-upgrade-an-existing-history). Keep it in place during experiments. For adoption, the proposed launch sequence replaces that publication path.

1. Keep [bootstrap creation](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereModel.swift#L405-L435) side-effect free. Run the process lockout check first. Preserve [demo selection and headless parking](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift#L37-L64). [Entering the demo](../../Apple/Apps/Where/WhereUI/Tests/DemoModeTests.swift#L126-L147) must never create a real history.
2. When real discovery, recovery or scope resolution first needs the store, create one `WhereHistorySession`. The gate grants permission to prepare for this account and session. It grants no access to history and cannot advance the version.
3. In [WhereDatabase.swift](WhereDatabase.swift), `store.open()` checks the history privately under that permission. It may return an upgrade request while access stays closed. Only CloudSyncKit publishes a validated transition under WhereCore’s policy.
4. After local installation, Where checks the original session and current root before granting access. The launch gate now asks WhereCore for the Account’s saved selections. Use that same root to assemble [WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift#L359) when the launch flow needs a scope.
5. [Finish](../../Apple/Apps/Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift#L268-L329) needs those services to import or save regions and register the device. [Interrupted import recovery](../../Apple/Apps/Where/WhereUI/Sources/Onboarding/OnboardingImportRecoveryModel.swift#L51-L75) may need them sooner, before offering Restore. Keep session handoff, intents and recording behind the gate through recovery and setup.

Keep the [current setup decision](../../Apple/Apps/Where/WhereUI/Sources/Model/OnboardingRegionDecision.swift) bound to its access grant, store opening and generation. WhereCore checks [saved primary links](WhereDatabase.swift#L47-L57) in one snapshot. A primary region this build cannot display still counts as saved. Display defaults do not. An incomplete read throws before setup can interpret it as an empty list. Recheck inside the [first selection write](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift#L393-L421) if the picker was open during an import. Rehearse Finish with a late Ontario selection and restart during an onboarding restore. Require one current scope, no duplicate import and no early recording. If Replace starts a new generation, discard the earlier setup decision and verify the replacement before handoff.

Pause the lookup, switch from account A to B and back to A, then deliver the old result and a delayed `.ready`. Try the same interruption after the lookup while services are being assembled. Reject the old opening even if both copies use `Account.ID.primary` and the same generation. Shut down late services. The [process gate](../../Apple/Apps/Where/WhereUI/Sources/Launch/AGENTS.md) must mask history and stop recording before it waits for teardown. For each access notification the gate must first check that its source is still the current history session. Only an admitted opening can reveal history.

Compare two first launches of the same phone. Ontario and a March 10 sample are in the required download. The traveler has yet to confirm recording on this installation.

| Moment | Uninterrupted | Verification interrupted |
| --- | --- | --- |
| Ontario is missing | `open()` waits. Show progress. | `open()` throws. Show the lock screen with Retry. |
| The phone can verify again | Wait for the March 10 sample. | Retry calls `open()` on the same handle. The same sample is still required. |
| All required history is verified and installed | Read the Account and skip region selection. | Read the Account and skip region selection. |
| Setup finishes | Include March 10 in the first report. | Include March 10 in the first report. |

Today [onboarding registration](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L133-L145) can [start GPS](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L505-L520). For adoption, separate persisting the confirmed choice from starting the ingestor. Let [ReconcileTrackingStep](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift#L147-L159) act only after setup and import recovery, with current authorization and consent. Cancel immediately after registration with Always permission. The choice should survive a retry without starting GPS in the abandoned scope.

Keep history and data-dependent choices behind this gate in foreground and headless launches. Local-only histories skip the network requirement.

Try two callers opening together. Pause after conversion but before installation. Neither can fetch a stay. Interrupt the conversion and require the original failure for both. If the traveler must choose an upgrade, end both calls with the same typed request. Present the choice outside `open()`. After the decision or a recoverable failure, open again. Choosing Wait keeps the tablet locked.

Today [onboarding discovery](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift#L425-L445) waits for an import when mirroring is enabled. Test a successful import that contains trips but omits Ontario and another phone's recent recording activity. Never flash the [region picker](../../Apple/Apps/Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift#L124-L145) or [recommend recording](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingOnboardingRecommendation.swift#L15-L30) based on that partial result.

In one run deliver [WhereCore’s Account](02-local-contexts.md#who-owns-a-stay) first. In another deliver it last. Its well-known ID identifies a model within an authorized history. It establishes neither iCloud identity nor completeness. Delay the `Regions` container. Even a phone with no selected regions needs that container before opening the picker. A missing row during sync must never start setup. Switch accounts while the lookup is pending. The same local ID in both histories must never let an old response through.

Deliver Ontario and the other phone’s recording activity. The only GPS sample placing the traveler in Ontario on March 10 was published before the required catch-up check. Delay its delivery. Setup now has the right inputs, but the first report could still omit a day. Use one opening rule across features so Where can take the traveler straight from setup to a complete report. Keep waiting through restart. Once the full copy is installed and admitted, skip region selection, account for the other recorder in the recommendation and include March 10 in the report. The traveler still confirms the recording choice.

Start again with the complete Account tree and no selections. Have the other phone publish Ontario before [the catch-up check](03-transport.md#when-to-stop-catching-up), then keep recording. Interrupt the download of Ontario. Retry must lead straight to the saved choice without flashing the picker or waiting for recording to stop. Let an optional pass run out of time. The next sample must appear once through ordinary sync without restarting setup.

In the [numbered publication example](03-transport.md#when-to-stop-catching-up), the required check sets 41 as the target. The phone then publishes 42. Deliver its sample before Ontario in 41. Restart before 41 arrives. Keep Where locked through the gap. When 41 is complete and admitted, skip the picker and count the sample once when 42 is applied.

Start the first phone offline with no local data. Show Retry. Reconnect and [establish the shared history](03-transport.md#establish-an-empty-history) with its minimum data version and [complete Account tree](03-transport.md#publish-the-first-account-tree) in one commit. Only after verifying the full tree, catching up and passing the usual access checks can Where offer data-dependent setup. A missing head or interrupted request keeps setup closed. Local-only stores skip the online step.

Repeat with two devices. Delay the tablet’s creation request. Let the phone publish first, finish setup and save Ontario. Deliver the stale request. On Retry the tablet must join the same history and skip the picker. Repeat during [the planned import](#start-one-history-from-one-verified-export). Neither device can offer fresh setup while waiting for the approved trip.

### Can a device initialize without recording?

**Yes.** Let an authorized, compatible tablet create the shared history and [initial Account tree](03-transport.md#publish-the-first-account-tree) with recording off and location access denied. Repeat with a phone that prepares a different tree privately and stops before sending. The tablet creates the whole history independently. In both runs verify the complete tree and catch up before offering region selection. The tablet must reach that point without a permission prompt, enabling GPS or waiting for a recorder.

Repeat with location access still undetermined and the recording choice unset. Verify that the tablet reaches region selection without requesting authorization or saving a choice. In every run, the [local recording choice](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereModel.swift#L87-L104) stays unchanged. A later choice to record belongs to this installation alone. Creating the `GPSRecording` container grants no permission to record.

Repeat the [creation race](03-transport.md#which-data-version-starts-a-history) with the tablet declaring 7 and the phone supporting only 6. Let the tablet win with recording off. Deliver verified evidence of the winning version before the phone receives the first tree. Show Where’s [update instructions](../../Apple/Apps/Where/WhereCore/README.md#data-compatibility) and keep setup, history, writes and recording closed. Repeat on a [phone authorized to record](../../Apple/Apps/Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift#L27-L43). It must also stop without publishing a change. After updating, fetch the accepted tree and catch up. Do not create a replacement for missing parts.

### When can a tablet upgrade an existing history?

A phone records on v6. The tablet updates to v7 overnight. If merely launching the tablet raised the shared requirement, the phone could stop recording when it learned of the change. Today [a viewer waits for a recorder](../../Apple/Apps/Where/WhereCore/Tests/DataCompatibilityCoordinatorTests.swift#L70-L92). That can leave someone who enters trips by hand unable to upgrade on any device.

[WhereCore supplies this policy](02-local-contexts.md#who-authorizes-an-upgrade) for an authorized device that supports the new version.

| Installation | Automatic upgrade | With explicit confirmation |
| --- | --- | --- |
| [Eligible recording device](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L250-L280) on an established copy with no Wait choice for this upgrade | Yes | Yes |
| [Rejoining after sign-out or a switch](#switching-icloud-accounts) with an upgrade pending, even if eligible (proposed) | No | Yes |
| Eligible recording device after [choosing Wait](#when-the-tablet-becomes-eligible-to-record) | No | Yes |
| Device without recorder eligibility | No | Yes |

Before explicit confirmation, warn that **older devices will need to update and may stop recording until they do**. A tablet can confirm even while another phone records. No search for an active recorder is required. Cancel, a background launch and Retry cannot substitute for confirmation. Never request location permission or change recording preferences as part of confirming a data upgrade.

Offer **Upgrade Now** and **Wait for Another Device** on the tablet. These labels are illustrative. Choosing to [wait](#waiting-for-another-device) leaves the shared version alone.

Test with every device’s recording choice off. The tablet can confirm the [shared upgrade](03-transport.md#authorize-a-data-version-upgrade) and open the verified history without enabling GPS.

Exercise [validation before publication](03-transport.md#validate-the-history-before-publishing) with a v6 phone still recording. Choose `.reject` for this migration. After the traveler confirms, make the tablet fail to convert the [illustrative March 10 stay](#check-migrations-before-merge) before publication. Require the phone to keep recording under v6 and the tablet to stay locked without showing a partial report. Repeat on an eligible recorder attempting an automatic upgrade. A successful retry still needs authorization.

Repeat with successful validation. Let the service accept v7, then run the tablet out of disk space during installation. The tablet stays locked and retries locally. The phone must update when it learns of v7. Recover the tablet without another shared upgrade or a second March 10 visit.

Repeat on an authorized device where recording is on but [Always location permission is missing](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereModel.swift#L96-L104). It cannot upgrade automatically. Let the traveler confirm with no permission prompt. Leave the recording preference on and GPS stopped.

In a separate run, keep the older recording phone offline while the tablet confirms. It may continue under its existing offline rules until it learns of the higher requirement. Then block incompatible access and recording and show update instructions. Verify the original history and [ordinary recovery of pending work](03-transport.md#test-a-forced-resync) after updating. An upgrade alone cannot expire the queue.

Keep a new installation’s [recording choice](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereModel.swift#L87-L93) separate. Delay Ontario during first sync. Wait for private verification and catch-up before offering an upgrade choice. Neither an upgrade nor the [onboarding consent exception](../../Apple/Apps/Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L97-L106) can open an incomplete history. A viewer that already declined recording can confirm a data upgrade without reopening that choice.

### When an upgrade keeps losing the race

While a v7 tablet is preparing an upgrade, let a v6 phone publish GPS samples before every attempt to advance the shared version. The [retry limit](03-transport.md#when-recording-keeps-changing-the-history) stops the tablet from spinning. If v6 is still current, the phone keeps recording. The tablet stays locked with its queued edits intact and can try again later. It must never show an unverified report or ask the traveler to stop recording on the phone.

Let a later attempt succeed when writes pause. Recheck [who may upgrade](#when-can-a-tablet-upgrade-an-existing-history), including Wait and any required explicit confirmation. Retry alone grants no authority. Also let another device upgrade during backoff. Verify that result before opening instead of publishing a second transition.

### Waiting for another device

The traveler wants the phone to keep recording on v6, so they choose **Wait for Another Device** on the v7 tablet. **Only the tablet stays locked.** The phone can keep recording under its usual rules. The tablet cannot run the old counting rules or show a read-only report. For example, if v7 changes how a partial day counts, the tablet could omit March 10 in Ontario while the phone still counts it. Disabling edits would leave those two totals on screen.

Keep the upgrade choice available. The traveler can change their mind and confirm here. Alternatively, let the phone upgrade while the tablet is offline. On reconnect or Retry, [verify the shared version](03-transport.md#verify-the-upgrade-before-reopening). Once the tablet verifies v7 and passes the usual checks, open Where without asking for another confirmation. Waiting preserves pending edits. It never changes recording consent.

Test a restart and a background launch while the tablet still has a recent v6 receipt. Apply the [same restrictions as a locked returning device](#returning-to-an-existing-copy) to history, editing, recording, widgets, intents and share writes. Verify that Retry alone cannot authorize an upgrade. Repeat with a new app build that only adds a compatible stay color. Both devices still declare v6 and neither sees an upgrade prompt.

### When the tablet becomes eligible to record

The traveler has recording on but lacks Always location permission. They choose **Wait for Another Device** on the tablet, then restore permission in Settings. **The tablet keeps waiting.** Permission to record tells Where nothing about whether the traveler is ready to interrupt the older phone.

Relaunch Where in the background, then bring it to the foreground and tap Retry. Verify that the tablet checks the shared version without requesting an upgrade. It stays locked with GPS stopped while the history requires v6. Repeat on the same established copy without choosing Wait. With all other checks satisfied, the eligible tablet can upgrade automatically.

Try both ways out of the wait. The traveler can confirm **Upgrade Now** on the tablet after the warning, or another device can upgrade independently. In both cases the tablet [verifies the result](03-transport.md#verify-the-upgrade-before-reopening) before reopening. Its recording preference stays on throughout.

### When two devices choose regions

The phone and tablet both verify the same Account tree before either has chosen a region. The traveler picks Ontario on the phone and Québec on the tablet. **If each device saves before seeing the other’s change, both choices survive.** Each pick was deliberate. Apply [ordinary to-many membership](02-local-contexts.md#which-changes-compete) to the shared collection.

| Changes after setup opens | Expected result |
| --- | --- |
| The tablet applies Ontario before Québec commits | Reject the stale save and refresh the draft against the current history. Québec is still uncommitted. |
| The tablet applies Ontario after Québec commits independently | Once synced, both devices and a fresh reader show Ontario and Québec once each, with each choice’s own author and appearance. |
| Both devices choose Ontario | One membership. Resolve any competing attributes under the model’s declared rules. |
| The tablet skips the picker | Keep Ontario. Skip creates no region edit. |

Repeat the independent saves in both delivery orders, with a lost reply and after restart. Never infer removals from omitted or [unrecognized regions](../../Apple/Apps/Where/WhereCore/Tests/PrimaryRegionStoreTests.swift#L59-L81). Keep all merged selections, even [above the picker limit](../../Apple/Apps/Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift#L337-L367).

Keep the existing [check for a change during the first save](../../Apple/Apps/Where/WhereCore/Tests/PrimaryRegionStoreTests.swift#L163-L193). It protects a stale draft. Once both edits are committed independently, upload order cannot decide which selection survives.

### When France stops being primary

The [current full-list save](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L2364-L2378) deletes omitted rows. [Visit history](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift#L160-L178) also uses primary choices to match GPS coordinates. Keeping the row alone could still let an old GPS day change to Other.

Read [both queries](02-local-contexts.md#one-query-for-three-uses) in one snapshot. Mark primary choices from `Regions.primary`. For GPS, use retained regions with known boundaries. Compare two accounts after the joining phone verifies the complete history.

| No primary choices | Saved settings | Regions used for GPS |
| --- | --- | --- |
| Never chose a region | None | [Current defaults](../../Apple/Apps/Where/WhereCore/Tests/TrackedRegionStoreTests.swift#L10-L15) of California and New York |
| Chose France, then made it non-primary | France | France |

The [setup sketch](WhereDatabase.swift#L47-L57) offers the picker with no saved primary choices in both cases. Continuing without a selection writes no regions. [Display suggestions](../2026-11-29-region-selection/02-retain-deselected-regions.md#which-choices-should-people-see) cannot reinstate France.

**Replay the second case.** Start with one GPS day in Paris. On the phone make France non-primary. On the offline tablet change its color and save a Paris point for another day. Replay both orders, retry and restart. With zero primary links, both devices must still count the [original and late days](../2026-11-29-region-selection/02-retain-deselected-regions.md) as France and show the new color. Check daily attribution directly. [Elsewhere can name France](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ElsewhereResolver.swift#L118-L127) even if the day wrongly says Other.

**Restore with no primary links.** [Merge](../2026-11-29-region-selection/02-retain-deselected-regions.md#what-a-backup-must-preserve) the same older backup twice. In that backup France was primary. Separately, use Replace with a backup taken after deselection and the color change. Deliver a delayed selection from the retired generation. In both runs require no primary choices, continued recognition of France and the new color. Check the known authors of the original selection, deselection and color separately. [Q-10](README.md#q-10) leaves the archive representation open.

**Retry or select again.** Lose the reply to the first accepted selection. Let the other phone make France non-primary, then retry that original save. The empty list gives no permission to reinstate the link. Now select France again deliberately. Expect one link to the [same settings](02-local-contexts.md#how-long-does-a-saved-region-live), with the tablet’s color and its original author. Today the [full-list wrapper](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift#L431-L450) compares only primary choices, so it could credit the selecting device with the existing color.

### Switching iCloud accounts

A traveler saves a change in A, switches to B and later returns to A. On evidence of a switch, mask A’s history and stop GPS before draining the old session. Revoke share, widget and intent access. A transient network error alone follows the [ordinary offline rules](03-transport.md#when-can-a-device-edit-offline).

On [confirmed sign-out or switch](03-transport.md#when-the-icloud-account-changes), discard A’s local data, including unsent location samples, queued edits, cached outputs and pending import recovery for that copy. Never replay them into B or a new copy of A. Leave user-exported archives and published history alone. This changes [the earlier recovery proposal](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/03a-production-handoff.md#refinement-trigger-and-acceptance-evidence).

Interrupt A’s backup import after it saves the [completion marker](../../Apple/Apps/Where/WhereUI/Sources/Launch/InstallationRecordingContextStore.swift#L139-L148) but before it saves the onboarding preference. With A still active, [repair onboarding](../../Apple/Apps/Where/WhereUI/Sources/Onboarding/OnboardingImportRecoveryModel.swift#L23-L31) as usual. Repeat with a confirmed switch before recovery. Clear A’s marker and onboarding preference along with any pending import. Neither may skip B’s setup. Leave an independent local-only store and its recovery state intact.

Delay a location callback, a share save and a widget refresh across [interrupted cleanup](02-local-contexts.md#discarding-an-accounts-local-copy). After a fresh download, even the original account must reject all three. Verify that a trip extension already published to A returns once. One that never left the phone disappears.

**Proposed safeguard.** A confirmed departure removes the saved Wait choice. To preserve its effect without keeping the old account’s data, require explicit confirmation here or an upgrade elsewhere when rejoining an existing history that needs an upgrade. Keep waiting across background launch and Retry even if recording eligibility returns. After admission, the ordinary rules apply to later upgrades.

### Should recording preferences sync?

**Yes, for the installation that made the choice.** After signing back in to A on the same installation, resume automatic recording without another prompt when the verified preference is On, Always location permission still holds and the device is eligible. A new installation always needs its own confirmation.

Today the [installation context](../../Apple/Apps/Where/WhereCore/Sources/Devices/InstallationRecordingContext.swift#L3-L17) stores the choice locally. In the proposed design only that installation writes the preference under [Device → Settings](02-local-contexts.md#who-owns-a-stay) in its account. Keep it independent of the [profile nickname](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceProfile.swift#L3-L14), which other devices can edit, and the [advisory check-in](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceCheckIn.swift#L3-L13). A rename or a report that GPS was running cannot enable recording.

Compare these launches with Always permission granted. Wait for a complete, compatible history and fresh admission after a confirmed departure.

| What happened | Expected behavior |
| --- | --- |
| Same installation returns to A, which has its published On | Resume automatically once eligible. |
| Same installation returns to A with a published Off | Stay off. |
| A published On, then the traveler switched Off offline and signed out before publishing Off | Resume from On. Sign-out discarded the unpublished change. The owner accepts this rare outcome. |
| Same offline Off, followed by [forced resync](02-local-contexts.md#replace-an-expired-copy) without signing out | Stay off. The local choice survived replacement. |
| Same forced resync with local On and published Off | Keep the local On and resume once admitted and eligible. |
| The phone opens B | Ignore A’s preference. Only B’s own verified choice for this installation can apply. |
| [New or restored installation](../../Apple/Apps/Where/WhereUI/Tests/WhereLaunchTests.swift#L519-L542), or no verifiable choice for this installation | Keep recording off until this installation confirms its choice. |

Recheck [registration, removal and reset barriers](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L471-L486) and current permission before starting. [Registering a missing profile](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L391-L425) cannot establish a previous choice. A removed device must [rejoin with a new identity](../../Apple/Apps/Where/WhereUI/Tests/InstallationRecordingContextStoreTests.swift#L366-L375) and confirm again. Losing permission keeps automatic recording stopped. Importing a backup cannot supply consent. A matching name, hardware model or restored profile is insufficient to establish the same installation.

Test a background return with On arriving before a removal, an incompatible minimum or the last required batch. Keep GPS stopped during verification and any [pending upgrade](#switching-icloud-accounts). On a successful return, use the new start time for the recording interval instead of the [original registration time](../../Apple/Apps/Where/WhereCore/Sources/Devices/InstallationRecordingContext.swift#L67-L84). Reject delayed samples captured before resumption, including those from B. Repeat across restart and a permission change while opening. The [existing pre-open eligibility check](../../Apple/Apps/Where/WhereUI/Tests/WhereCompatibilityModelTests.swift#L167-L190) cannot use a downloaded preference to authorize an upgrade on return.

[Prove the account and installation match](03-transport.md#when-the-icloud-account-changes) before adopting this design. It does not require the proposed [general local field declaration](../../Apple/Shared/CloudSyncKit/ROADMAP.md#local-fields-on-a-synced-model).

### Returning to an existing copy

A traveler starts Where on a tablet that has been offline for months. When CloudSyncKit requires a check-in, show a **lock screen with Retry** before revealing history. Keep the calendar and editor unavailable. A [recent successful sync](03-transport.md#when-can-a-device-edit-offline) permits ordinary offline launch under the usual access checks, even if the traveler has never edited a trip on this tablet.

Feed [CloudSyncKit's access decision](02-local-contexts.md#check-access-before-editing) into the existing [launch gate](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift#L306-L316). It precedes [scope creation](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift#L173-L189) on foreground and headless launch. Keep verification outside the store session so recovery can run while consumers are locked out. Use the [existing outer presentation](../../Apple/Apps/Where/WhereUI/Sources/RootView.swift#L172-L184).

Retry requests a sync. If unavailable, stay locked with the queue intact. A successful sync with no changes updates `lastSuccessfulSyncAt` and lets the traveler resume if all other checks pass, including [data version compatibility](#waiting-for-another-device). If expiry is confirmed, stay locked until a verified replacement is installed and admitted. Interrupt that download and restart. The traveler must never see the old editor flash onscreen or receive a fresh empty trip list while the check is pending.

Start with the [two offline stay edits](#test-a-merge-from-where). Publish Spain from the phone. Let the tablet’s check-in become due while the March 12 extension remains eligible. On reconnect, hold that upload before publication and [settle runnable work](03-transport.md#lose-a-request-or-its-reply). After the tablet verifies Spain and reconciles the extension, require Where to open on Spain through March 12 with an upload pending. The phone still shows Spain through March 10. Release the upload and require March 12 on both devices. Repeat with a required part of the phone’s edit missing at check-in. Keep the tablet locked until it can verify the complete result.

Test warm resume separately. Today the outer presentation keeps the session mounted during `.checking`. At cold launch there is no history to reveal. On resume the prior calendar may still be mounted. Wake when a check-in is overdue and delay verification. Mask that calendar before the first visible frame and keep recording paused while waiting.

Exercise a background launch and a lock while an editor is open. Adapt [Where's retirement path](../../Apple/Apps/Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift#L43-L106) to stop recording, block [intents](../../Apple/Apps/Where/Where/Sources/RegularApplicationRuntime.swift#L207-L215) and retire the old session. Preserve recording consent during an ordinary lock on the same account. Keep track of the old session through a pending check. Today retirement on a block depends on whether the previous decision allowed access, which an intervening check could obscure.

Prevent new [widget history reads](../../Apple/Apps/Where/WhereCore/Sources/Compatibility/AppGroupDataAccess.swift#L76-L86) and share writes even without a foreground app. Hold a [share extension write](../../Apple/Apps/Where/WhereCore/Sources/Evidence/SharedEvidenceWriter.swift#L36-L53) across withdrawal before the [actual save](../../Apple/Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L941-L963). It must fail even if access later recovers.

Extend the [existing stale-opening tests](../../Apple/Apps/Where/WhereUI/Tests/WhereCompatibilityModelTests.swift#L278-L333). Deliver an earlier success after a second lockout. It cannot reveal the calendar, resume GPS or release the gate. Revisit [CompatibilityLockout](../../Specifications/Where/CompatibilityLockout/README.md) and [CompatibilityRefresh](../../Specifications/Where/CompatibilityRefresh/README.md) when mapping the new decision. Run `./tla-check CompatibilityLockout CompatibilityRefresh` with updated cases before adoption. Existing results predate the new input.

## When a neighbor arrives after opening

Extend [the late-neighbor test](../../Apple/Apps/Where/WhereUI/Tests/PlannedStayEditorModelTests.swift#L153-L178). The phone’s only stay ends on March 10. Keep an editor on [that snapshot](02-local-contexts.md#when-does-a-snapshot-advance) and stage Spain. Let a tablet add a second stay from March 10 to March 20. The calendar now sees two stays. Even the editor’s first lookup of neighbors must still find none.

Today the [neighbor preview and overlap warning](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L237-L259) both read the calendar’s plan. In the proposed editor, read both from the editor’s revision. The [matching arrivals](WhereModel.swift#L177-L190) suffice to identify the next stay. Overlap detection needs its own query on that same view.

Set today to March 9 and try moving departure to March 12. The [future overlap check](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlanningSnapshot.swift#L105-L130) should find none in this view. Mixing in the calendar’s second stay would show an overlap on March 10–12.

This starts as a single-stay edit, outside the [two-stay action](WhereModel.swift#L120-L142). Preserve [Where’s distinction](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L72-L80) between finding no neighbor (`next == nil` with `movesNext` still true) and explicitly excluding one (`movesNext == false`). In the first case, saving the old proposal must request a new preview and leave both stays untouched in the store.

Choose **Show Latest Changes**. Keep Spain staged and show the new neighbor before offering a linked move. A reader retaining the earlier snapshot still sees one stay. Repeat with automatic refresh and require the same protection for a preview already shown.

Now start with both stays, accept the [linked move](02-local-contexts.md#how-can-the-editor-retry-an-accepted-move) and let the tablet extend the second stay to March 21. Keep that child pending until the traveler confirms a replacement or undoes the move. Refresh alone cannot accept the new dates.

In a separate run, fetch a page of stays, then let the tablet insert a stay before that page’s last result. Finish the original list with no skips or duplicates and without the new stay. When the screen advances, restart the query. Deliver a late page from the first view and check it cannot enter the new list.

## Query a trip while editing

**Run these queries directly on the child.** A direct query can see Spain 16–15 and explain the error. A [summary using the child’s reader](#which-trip-does-a-summary-show) still shows Spain 10–15 with a warning.

Start with a March 10–15 stay in France. Open a child, retain its starting snapshot and watch [the Spain query](02-local-contexts.md#what-does-the-child-read-before-save). Choose Spain on the shared observable. A fresh child read must include the stay exactly once under Spain and remove it from France. The parent, a sibling opened earlier and the retained view still show France. Reset and check both filters again. Repeat with a change to a detached copy alone. That change must leave both filters alone until submission.

In a separate run, choose Spain and read the list twice before submitting the destination. Save the child. Spain must now appear in the parent exactly once. The calendar waits for the outer save. This catches a comparison against the visible Spain that would discard the edit.

**Ask for [editable copies](02-local-contexts.md#which-projection-should-the-caller-request).** Start a fresh child with the original March 10–15 stay in France and a second stay in Spain on March 13–14. Choose Spain for the French stay. Order the Spain list by arrival and read one stay per page. Retain the view and first [cursor](02-local-contexts.md#follow-a-relationship-without-loading-its-members). The original stay arrives first on March 10.

Move its arrival to March 16. A fresh read still counts two stays. The March 13 stay now comes first and the edited stay appears once on page two, showing March 16–15. The old cursor still returns the March 13 stay in the retained view. Reject it on the new view. This catches applying private input after selecting a page.

Check [Where’s existing behavior](../../Apple/Apps/Where/WhereUI/Tests/PlannedStayEditorModelTests.swift#L45-L68). Preserve the date error for correction, hide the duration and block Save. The March 13 stay remains readable. The forecast needs both stays. Show why its last valid answer is pending. The calendar and saved forecast still use the committed trip.

Take another snapshot while the dates are out of order. Get one detached copy by ID and another through the Spain list. Both must preserve the original revisions and the same proposed edits. Reset one copy to France and March 10–15. The other copy, the captured view and the live sheet still show Spain and March 16–15.

**Read and observe the same list.** Use the child’s whole Spain list without paging. Try the [typed failures](02-local-contexts.md#which-errors-can-a-read-throw) for all three projections. With the dates reversed, both the ID and editable queries must return current results. For the full list, require the edited stay’s ID and `arrivalAfterDeparture`. Start observing the child’s validated Spain query while the dates are invalid. The first event must carry the same problem.

Correct departure in the sheet to March 20. The next read and the same subscription must both show the two valid stays. The snapshot taken during the error keeps March 16–15. The editor can now [build a preview](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L224-L256). None of these reads advances the calendar or writes a commit.

**Check the [first invalid match](02-local-contexts.md#which-errors-can-a-read-throw).** In a separate run keep one stay at March 16–15 and set the other to March 13–12. Order by arrival, then ID. Read and observe the whole list. Both must report March 13–12 even when the March 16 row was stored first.

While both stays are invalid, request editable copies and check them individually to show both problems. Correct March 13–12 to March 13–14. Require the next event on the original subscription to identify March 16–15.

On a fresh snapshot read the ordinary query one stay per page. Page one must return the valid March 13 stay and a cursor even though March 16 is still invalid. Follow that cursor on the same snapshot. Only page two should report the March 16 error. Separately, give both invalid stays equal arrivals and reverse insertion order. The unpaged read must report the same ID first.

Repeat with a storage failure on each projection. Verify the caller receives the original cause. Separately, revoke access before a result arrives and check that no stay or field error is delivered from that opening. Waiting for required sync data must still report [availability](02-local-contexts.md#observe-a-result-across-types).

**Identify the input that needs correction.** Validate [the whole forecast](02-local-contexts.md#which-errors-can-a-read-throw) on a fresh child view after each edit. With valid stays and Home set to `nil`, keep historical estimates. Set Home to `.other` and require an error on Home. Restore a valid Home and set a stay’s region to `.other`. The form now needs to identify that stay. Both failures carry `unsupportedRegion`. Filtering for Spain would exclude the invalid stay. Keep the reader on the last valid view throughout each failure. The committed calendar and forecast must stay unchanged.

**Check the original neighbor separately.** Start with two stays sharing March 10. Capture that view in the sheet, then change departure to March 12. A fresh child read sees March 12. The [preview](WhereModel.swift#L170-L190) must find the neighbor whose arrival matched March 10 using the captured view. Recheck the confirmed participants against the receiving editor’s accepted work at Save. A new neighbor must still trigger [fresh review](#when-a-neighbor-arrives-after-opening).

## Which trip does a summary show?

Today [the forecast model](../../Apple/Apps/Where/WhereUI/Sources/Model/LocationForecastModel.swift#L81-L101) reads the shared plan and [also forwards edits](../../Apple/Apps/Where/WhereUI/Sources/Model/LocationForecastModel.swift#L147-L171). Give a passive summary only a [planning reader](WhereModel.swift#L192-L215). Wire Edit separately, as the [existing button and row](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStaysView.swift#L177-L199) do.

Mount the same summary on the calendar and inside a trip editor. Subscribe once to each [source](02-local-contexts.md#what-can-a-display-change). Use a single stay with exact March dates and no linked neighbor. Wait for each change before the next step.

| Action | Form | Preview from `editor.reader` | Calendar from `root.reader` |
| --- | --- | --- | --- |
| Open the editor | France 10–15 | France 10–15 | France 10–15 |
| Choose Spain | Spain 10–15 | **Spain 10–15** | France 10–15 |
| Enter arrival 16 | Spain 16–15, **date error** | Spain 10–15, **paused** | France 10–15 |
| Enter departure 20 | Spain 16–20 | **Spain 16–20** | France 10–15 |
| Submit [the proposal](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L269-L278) to the editor | Spain 16–20 | Spain 16–20 | France 10–15 |
| Validate and save the outer edit | Closed | Closed | **Spain 16–20** |

**Open another summary during the pause.** Both must show Spain 10–15 marked [pending](02-local-contexts.md#when-does-the-reader-advance). While the dates are invalid, change Home from France to Spain. Issue a separate Home query for the first time. Expect France, marked pending. Correct departure to 20. The reader must now show Spain for Home and 16–20 for the trip together. Repeat without any subscriber until after both changes. The first summary must still have the old trip and Home while paused.

**Check the warning separately.** Hold the date check open. Neither `requireCurrent()` nor starting a sheet should succeed on unverified input. In this run, correct arrival back to 10 while keeping the original departure of 15. The warning should clear even though the dates in the summary stay the same. A late check for 16–15 cannot restore the warning. Repeat while a required sync part is missing. The date correction alone cannot make that query current.

**Follow Save back to its source.** Open the trip with [`root.reader.edit()`](WhereModel.swift#L247-L251). Stage Spain, then open a sheet with [`editor.reader.edit()`](02-local-contexts.md#where-does-a-new-editor-save). Canceling the sheet must leave Spain intact. Repeat with a valid date change. Saving the sheet should update the parent once. Undo should restore its dates and keep Spain. Cancel the parent. The calendar must still show France 10–15.

**Reset shows who owns the destination.** Compare two runs from France 10–15. Choose Spain in the parent and stage it only in the second run. In both, [open the sheet on Spain](02-local-contexts.md#where-does-a-new-editor-save), extend departure to March 20 and save only the sheet. Then reset the parent’s live stay.

| Parent before opening the sheet | Parent after the sheet saves | Parent after Reset | Calendar |
| --- | --- | --- | --- |
| Spain is still private input | Spain 10–20 | **France** 10–20 | France 10–15 |
| The parent staged Spain | Spain 10–20 | **Spain** 10–20 | France 10–15 |

If both runs keep Spain, the sheet silently submitted the parent’s private edit. Repeat the first run without changing the dates. The sheet’s Save must return `nil`, add no Undo step and leave Spain available to reset.

**Validate the dates the parent would accept.** Try March 9–10 with the parent privately showing arrival on the 1st. The sheet changes departure to the 8th. Its displayed 1–8 is valid, but applying just its departure gives 9–8. Reject the save, keep both inputs editable and create no commit. Repeat with a [shared day](02-local-contexts.md#where-does-a-new-editor-save) and require fresh review if a missing neighbor changes the move.

**Change the source before tapping Edit.** Display France at S42, then let S43 change the destination to Spain. An editor opened by ID must show Spain before taking input. Repeat with a deleted stay and check the editor cannot recreate it. Closing the parent or switching accounts must reject late saves and end delivery to the old summary.

**Check access from another file.** A `ReadContext` can open an editor. Direct calls to save, reset a value or fetch a writable instance through that context must fail to compile. Check that `PlanningReader` cannot open an editor or expose its context. A display that looks up [session services](../../Apple/Apps/Where/WhereUI/Sources/Model/WhereSession.swift#L113) can still reach [the coordinator](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift#L71). Keep that lookup with the owner of the Edit action. The next example gives the summary a Reset button and therefore editing access.

## Two forms for the same stay

**Two screens share one editor.** Open the French stay with [`editTrip`](WhereModel.swift#L247-L286) once. In the trial, mount Where’s [destination section](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayDestinationSection.swift#L35-L52) and a separate summary. Have each request the observable from that editor. Assert `destinationStay === summaryStay`.

Choose Spain through the picker. Its [selection button dismisses it](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlanningRegionButton.swift#L15-L20) on success. Check that the destination label and summary both display Spain without submitting or fetching again. The calendar still shows France. Reset from the summary and require France in both labels.

Repeat with overlapping first lookups, then with one lookup through the account’s stays. Dismiss the destination screen and continue editing through the summary. Close the editor, reopen the same stay and deliver a callback from the earlier opening. The new editor gets a different instance. The callback cannot change it or restore revoked access.

**Two forms save independently.** Stage Spain in the trip editor. Open two child contexts A and B from that editor before either form starts typing. Each looks up the same stay and gets a distinct instance. Within A, the date picker and summary share A’s instance. Leave B’s March 11 unsubmitted throughout this run.

| Action | A’s picker and summary | B’s picker | Parent departure / next arrival | Calendar |
| --- | --- | --- | --- | --- |
| A proposes March 12 and B proposes March 11 | March 12 | March 11 | 10 / 10 | 10 / 10 |
| Confirm and save A | Closed | March 11 | **12 / 12** | 10 / 10 |
| Undo A in the parent | Closed | March 11 | **10 / 10** | 10 / 10 |

Check that the parent’s original instance survives both transitions. The staged summary must always show both accepted endpoints together. A canceled or rejected save cannot change the parent. Repeat with both children choosing March 11. Accepting A still leaves B’s input pending. Cancel B and check that A’s move remains available for Undo. Publication waits for the outer save.

**[Reset and then Undo](02-local-contexts.md#what-does-reset-restore).** In a separate run, stage Spain in the parent, then open A on March 10. Type March 11 on the parent’s shared observable and keep a detached copy. Have A move both endpoints to March 12. Check that the parent accepted March 12 / 12. Both parent controls and a fresh `.editable()` read still show the private March 11 departure. The parent’s reader must pause. The private 11 [predates the link](02-local-contexts.md#when-a-later-edit-can-leave-a-gap), so 11 / 12 cannot become current even though each stay passes its own date check. Reset through either control. Require the reader to show 12 / 12 together. Both controls and the next query now show March 12. A fresh copy must carry the March 12 revision without a date proposal, even if the usual update was delayed.

The earlier copy still proposes March 11 against March 10. Resetting that copy restores March 10 without affecting the parent. Undo the sheet and require March 10 on both parent screens with Spain still staged. Deliver a late March 12 notification and require the same result. In another run, submit [only a destination change](WhereModel.swift#L275-L280) after accepting the move. Adopting March 12 must never turn it into an extra date edit.

### What can Where show when a prompt changes?

Where already [submits the preview on screen](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L269-L284) and [checks the neighbor before writing](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L66-L83). A shared form also needs to tell the traveler when another control changed that preview.

Open an independent sheet on two stays sharing March 10. Its two controls use the same live stay. Preview March 12 using [the original departure](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L21-L64) to find the neighbor. Now choose March 13 through the other control. **Leave both dates at March 10 in the parent.** Keep March 13 in the sheet. Only a new confirmation can accept that move.

The [interactive API sketch](WhereModel.swift#L430-L502) gives WhereUI the same `MoveReview` from [either hook](02-local-contexts.md#what-if-the-prompt-is-out-of-date). It carries the prompt the traveler saw, the original and proposed stays, and a typed explanation with the relevant values. When the sheet can prepare a valid revised move, `review.replacement` contains a new prompt. WhereUI chooses how to respond. These are illustrative responses.

| What changed | What Where can do |
| --- | --- |
| Another control chose March 13 | Show the supplied prompt for March 13, explaining that the previous one showed March 12. Wait for a new tap. |
| Another accepted edit competes with the proposed dates | Compare the original, local proposal and competing stays. Put the traveler’s choice back into the editor for validation and a new preview. |
| The matching neighbor changed | Show the candidates and revisit which stay should move. Preserve the distinction between [no match and deliberate exclusion](#when-a-neighbor-arrives-after-opening). |
| The range is invalid, the traveler reset it or a participant disappeared | Dismiss the prompt. Show the affected field and error, return to editing or explain which stay is gone. |

In the proposed WhereUI model, capture `let displayed = try await sheet.previewMove()` when presenting the prompt. Start observation there. Use that same value on Confirm. Try [the query availability states](02-local-contexts.md#observe-a-result-across-types) for observation. The flow handles thrown errors separately.

```swift
func watch(_ displayed: MovePrompt) async throws {
    for try await result in sheet.observe(displayed) {
        guard isPresenting(displayed.id) else { return }
        switch result {
        case .current(.ready): enableConfirmation()
        case let .current(.needsReview(review)): presentReview(review)
        case .pending, .unavailable: disableConfirmation()
        }
    }
}

func confirm(_ displayed: MovePrompt) async throws {
    try await sheet.confirm(displayed) { move in
        finishSheetOnce(with: move, for: displayed.id)
    } needsReview: { review in
        presentReview(review)
    }
}

func presentReview(_ review: MoveReview) {
    guard isPresenting(review.displayed.id) else { return }
    if let next = review.replacement {
        showRevision(next, replacing: review.displayed)
    } else {
        showChange(review)
    }
}

func dismiss(_ displayed: MovePrompt) async throws {
    guard beginDismissalIfCurrent(displayed.id) else { return }
    switch try await sheet.dismiss(displayed) {
    case .dismissed: returnToFormIfCurrent(displayed.id)
    case let .alreadyAccepted(move): finishSheetOnce(with: move, for: displayed.id)
    }
}
```

Both observation and `needsReview` call `presentReview`. On the main actor, `showRevision` immediately switches the active ID and starts observing the supplied prompt. Stop watching the old one without calling `dismiss`. A duplicate review or dismissal for the old ID now has no effect. `showChange` also ends the old presentation. Enable Confirm only on a current, ready status and disable it during submission. Only the latest preview request in this sheet opening can install a prompt.

**Dismiss the prompt or finish the sheet.** Before awaiting dismissal, `beginDismissalIfCurrent` checks the ID and makes `isPresenting` false. Keep the sheet eligible to receive an accepted commit. On `.dismissed`, return to editing. On `.alreadyAccepted(move)`, finish once with the same receipt as Confirm, even if the dialog is gone. Only the authorized sheet opening can handle that receipt.

**Try March 12 → 13 → 14.** Start on the 12th and change to the 13th. Try two timings for the next edit.

- **During validation.** Type 14 before the check for 13 finishes. Discard the unfinished proposal. For a valid move both paths should offer the same March 14 prompt. Otherwise both should explain what needs attention.
- **During delivery.** Finish checking the 13th and hold its review. Type 14, then deliver the review. Both paths still offer the same March 13 prompt. Present it without calling `previewMove()` again. Its first status must require review. Even a tap before that update cannot accept the 13th.

In both runs only a separate confirmation of the March 14 prompt can accept 14 / 14.

**Try both dismissal orders.** Dismiss the March 12 prompt and hold the reply. Deliver a queued review offering the 13th. The dialog must stay closed and the unused offer must be retired. Then start over, switch to the 13th first and deliver a late dismissal for the 12th. The March 13 prompt must remain confirmable.

**Test both delivery orders.** Return to March 12 → 13. Delay observation until after Confirm, then deliver it first in a second run. Also change the date during validation. Require one presentation, a fresh prompt ID and no Undo step yet. Deliver a late response for the old prompt and confirm the supplied replacement. Expect one pending 13 / 13 move and a calendar still at 10 / 10.

**Check the identity of the choice.** For March 12 → 13 → 12, take the replacement for the 13th, then observe the change back to the 12th. Require a fresh prompt ID even though the date matches the first one. Reset also invalidates the original.

Switch “move next stay” off while validation waits. The resulting review has no linked replacement. Turn it back on after that review arrives. The old review stays unchanged. Call `previewMove()` to get a new prompt.

Assign March 12 to itself in a separate run. That [equal assignment](02-local-contexts.md#when-does-an-assignment-create-an-edit) keeps the original proposal. Repeat with a change in another sheet and a color change that affects no date or participant choice. The original confirmation should still work.

**Compare with the parent.** While the child proposes 13 / 13 from 10 / 10, let another sheet commit 11 / 11 into the parent. Offer the comparison. If the traveler keeps the 13th, call `showLatestChanges()` and preview 11 → 13, retaining the original comparison. Confirm once. Repeat with a further parent change during review. In another run, type 14 before choosing the old 13 on the merge screen. Require a fresh comparison. Neither the parent change nor the newer typing can be overwritten by that choice.

**Interrupt the prompt.** Deliver an old “ready” after review, finish two preview requests in reverse order and tap Confirm twice on the newest prompt. Require one accepted move for that prompt. Dismiss during validation and again in a separate run after acceptance but before its reply. Only the second run should have a move. Switch accounts and reopen the same stay before delivery. No callback from the old opening can change the new form or reveal the old trip.

**What stays in WhereUI?** Turn on [Flexible Dates](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayBoundarySection.swift#L11-L27) for March 10. The [existing boundary](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L70-L82) starts both ends on March 10. Show the second control immediately, even though [the date window](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift#L25-L32) still compares equal. This should create no date edit. Keep the presentation choice, missing destination during creation and save errors in WhereUI. Bind the neighbor toggle to the [sheet’s checked choice](WhereModel.swift#L487-L502). Each editable domain value needs one owner.

## Prove one workflow before moving the rest

Read [WhereModel.swift](WhereModel.swift) alongside today’s [preview](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift) and [coordinator](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift). Check both ways to [start a detached edit](02-local-contexts.md#when-does-the-editor-see-spain).

- **One destination.** Keep the `Snapshot<PlannedStay>` that showed France when the picker opened. Let the tablet’s change to Italy arrive before the traveler picks Spain. Keep Spain available for review and Italy in the store. Reading Italy by ID on the tap and silently overwriting it would fail this check. Repeat with a [deleted stay](../../Apple/Apps/Where/WhereCore/Tests/PlannedStayCoordinatorTests.swift#L340-L352). Saving cannot recreate it.
- **A trip with a sheet.** Call `editor.editable()` and change France to Spain. An editor read still shows France. After `updateDestination`, a new sheet sees Spain. Accept the move from March 10 to 12. Undo the sheet and save. The forecast should show Spain and both original March 10 endpoints.

**Two destination submissions.** Choose Spain, copy the editable value and change the copy to France. Compare the picker, parent editor and calendar after each step.

| Step | Picker showing the copy | Parent editor | Calendar |
| --- | --- | --- | --- |
| Before either submission | France | France | France |
| Submit the original | France | Spain | France |
| Submit the copy | France | France | France |

Repeat with [the other timing](02-local-contexts.md#which-fields-should-the-editor-compare). Choose France in the copy after Spain is staged. The parent must still show Spain until the copy is submitted. Saving either sequence without other changes produces no commit or upload.

- **A sheet between submissions.** Start both devices in France. Disconnect the tablet and save Italy on it at 09:00 UTC. On the same day after 10:00 UTC, run each timing on the phone with an accepted March 12 move between submissions. Require France and both March 12 endpoints on the phone. Check the sheet against the Spain it saw. Save before reconnecting. After [sync](03-transport.md#what-must-the-receiver-know), both calendars must show Italy and both March 12 endpoints. A stray France edit would have a later time and could overwrite Italy.
- **A delayed retry.** After the editor accepts France but before saving, assign Spain again on the original copy that still shows Spain. Submit it again. The copy still carries the first Spain edit. [The editor must stay on France](02-local-contexts.md#how-can-the-editor-recognize-a-retry). Choosing Spain on a fresh copy showing France must still work.
- **An equal assignment before any edit.** Set the departure to its current March 10 value. Change only the region and submit through `updateDestination` after a sheet moves the shared day. The old date must neither reject the destination change nor revert the move.
- **Discarding a local edit.** Stop at **Submit the original**. The copy shows France and still proposes a change. [Reset that copy](02-local-contexts.md#what-does-reset-restore). It still shows France. Assign France again and submit it. Require Spain on its sibling and in the parent. An untouched copy fetched before staging Spain must also leave Spain alone.

Try passing an editable value that changes both the destination and departure to `updateDestination`. Reject both changes. Preserve the [displayed proposal](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L269-L277) for a date change, including any deliberate decision to exclude the neighbor.

Propose starting with planned stays in an isolated copy. Keep the existing [WhereStore boundary](../../Apple/Apps/Where/WhereCore/Sources/Persistence/WhereStore.swift), [forecast rules](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/AGENTS.md) and preview checks while comparing the existing result and CloudSyncKit's current values. Require unchanged trips to match. Keep one authoritative writer. Do not dual-write personal history as an experiment.

**Try adding a display color to a stay.** Today both the [editor](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L224-L244) and [neighbor preview](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L37-L69) construct whole stays. A new field with a default can disappear when either path forgets to copy it. In the proposed API, change just the requested endpoints on the original values and reuse the model’s validators after construction and archive decoding. The original revision and any opaque fields remain CloudSyncKit’s responsibility.

Give the stays different colors. Preview the move, accept it and replay through an older compatible writer. Verify both colors and their revisions after Save, Undo and restart. Repeat with a newly ambiguous neighbor, a change to the [same-looking preview](#prove-one-workflow-before-moving-the-rest) and a change to an unrelated third stay. Only changes affecting the proposal should interrupt confirmation. Decline the move and save Spain separately. The earlier destination must survive.

**Retry the accepted sheet.** On another device extend the neighbor’s departure to March 21 before the parent saves. Follow [the same confirmed move](02-local-contexts.md#how-can-the-editor-retry-an-accepted-move) through a rejected Save, canceled review and fresh confirmation. Preserve Spain. Require one pending move to March 12 with the new departure visible, one durable save and no extra undo step. An unrelated stay cannot force a new prompt.

**Check a first read as well as an observation.** [YearReportModel](../../Apple/Apps/Where/WhereUI/Sources/Model/YearReportModel.swift#L515-L562) already asks [LocationForecastModel](../../Apple/Apps/Where/WhereUI/Sources/Model/LocationForecastModel.swift#L81-L102) to refresh on committed changes. The [current stream](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift#L466-L474) only signals committed changes. A newly pending trip can still show the same dates, so the screen could keep presenting them as current.

Keep one production refresh path. During the comparison, have the WhereCore adapter also invalidate that path on [durable changes in availability](02-local-contexts.md#observe-a-result-across-types). Do not announce a successful edit, trigger remote reconciliation or queue an upload for a change in availability alone. Test the proposed subscription separately. If it replaces the current path, retire the redundant listener in the same change.

Mount the calendar on March 10 / 10. Deliver enough verified information to identify the affected stays, hold a required part and require **10 / 10, pending**. In a second run leave a complete conflicting move unresolved, then settle it in favor of the existing dates. Require **10 / 10, current** again, even if the values never changed. Exercise both transitions without another save or a manual refresh.

Now withhold the information that identifies the trip. Repeat with a GPS fix in place of the move. [Before the tablet can tell them apart](02-local-contexts.md#observe-a-result-across-types), compare the same general notice or paused report in both runs. Only the move can justify the trip warning once identified. Compare that result with [what the phone can prove about its upload](README.md#q-15).

On a new installation with a fully downloaded but disputed move, [planning can be unavailable](02-local-contexts.md#observe-a-result-across-types). Never calculate an empty itinerary from it. Repeat with an authorized previous result and mark it pending. Extend the [forecast failure tests](../../Apple/Apps/Where/WhereUI/Tests/LocationForecastModelTests.swift#L83-L106) to check an actual error, a valid empty plan, a late read after revocation and a correction that restores a current forecast.

In the [independent edit example](README.md#what-should-survive-a-save), the phone changes France to Spain while the offline tablet extends the trip from March 10 to March 12. Choosing the tablet’s whole stay loses Spain. WhereCore must [opt `PlannedStay` into field merging](README.md#what-crosses-the-boundary) to preserve both Spain and March 12. Compare original authors and revision evidence after [retries and batched transfers](03-transport.md#send-one-outer-commit) as well as the dates on screen.

Repeat that trip with [forced resync after expiry](03-transport.md#test-a-forced-resync). If the tablet saved March 12 while allowed to edit but never published it, the calendar can return to **Spain through March 10**. If the service accepted the extension but the receipt was lost, require **Spain through March 12**. Verify the calendar and reports agree after restart. An upgrade cannot establish expiry. [Confirmed account departure](#switching-icloud-accounts) independently discards the local copy.

Register the [optional store callback](02-local-contexts.md#notify-the-app-about-discarded-saves) before launch recovery in the consumer test. With a live listener, require one summary for the unpublished stay extension and none for the lost receipt. Repeat in the background with no listener. Require the same calendar and access decision. Where decides whether to show a notice. Opening the verified copy requires no acknowledgment.

Replay [the two matching drafts](02-local-contexts.md#what-the-commit-tree-preserves) in the stay editor. Apply [the linked action](02-local-contexts.md#declaring-a-linked-move) in the sheet. Undo the newest sheet as a unit. Both dates revert together and a region chosen earlier in the parent survives. In the [separate single-stay example](02-local-contexts.md#rolling-back-a-child), save arrival and departure as two children. The editor can undo departure first and then arrival. On a second installation, verify that a canceled parent publishes nothing and that the surviving changes appear together only after the parent saves.

Send the outer save containing the sheet’s linked move with [a manifest and one part](03-transport.md#verify-the-published-manifest), then repeat with a manifest and several parts. In both runs the receiving calendar must move the first departure and second arrival together from March 10 to March 12. Withhold the manifest or a required part in each run and verify both dates stay on March 10. The test world controls delivery. Where reads the calendar through its usual context in both runs. Repeat with an [independent March 5 arrival](03-transport.md#verify-the-original-dates). The calendar and forecast must keep March 5 even though the phone checked the move against March 1.

Repeat [the editor’s four combinations of previous and next neighbors](../../Apple/Apps/Where/WhereUI/Tests/PlannedStayEditorModelTests.swift#L96-L151) with CloudSyncKit. Create a link only for each confirmed pair. For the [three-stay case](02-local-contexts.md#one-save-two-shared-days), move B from March 10–15 to 16–20. Set arrival first in one run and departure first in another. Keep [Save disabled](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L189-L201) while the dates are reversed. Confirm both neighbors after entering both dates. Require the same preview and [one action](02-local-contexts.md#when-to-use-one-action) in both runs. Check that the calendar and forecast show both moves together.

In a separate run with both neighbors selected, deliver a change to C’s departure from March 25 to 26 after preview. Try to [save that stale preview](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L67-L81). Require a refresh and verify that A and B did not move and C kept the new departure.

Return to the successful March 16–20 save. Reopen B and change arrival to March 17 with the previous stay deselected. A can end on March 16 while B starts the next day. On the [offline Mac](03-transport.md#retire-a-whole-commit-tree), C still starts on March 15. Move its arrival to March 21 with B deselected. Once both edits have synced, verify that Where flags the 20 / 21 split and keeps it out of the calendar and forecast. Repeat with the Mac editing from March 20. Both pairs can now fall on consecutive days.

Open the second stay after the move to March 12 and set arrival to March 13. Today’s [editor includes the previous stay by default](../../Apple/Apps/Where/WhereUI/Sources/Forecasting/PlannedStayEditorModel.swift#L134-L135). Deselect the previous stay in the [existing preview](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L72-L81). The [usual Save](02-local-contexts.md#when-a-later-edit-can-leave-a-gap) can now produce 12 / 13 without an extra unlink prompt. Keeping both stays selected would move both endpoints to March 13.

Repeat with an editable copy that started at March 10 before the move arrives in the background. Keep the edit and refresh the preview. Confirm the same single-stay change against the refreshed March 12 revision. Only that follow-up can leave the deliberate gap.

Repeat the [three-device example](02-local-contexts.md#what-if-the-tablet-loses-the-date) with the previous stay deselected on both the tablet and Mac. Deliver the phone and Mac saves first. The calendar must not display the disputed split. Then deliver the tablet’s saved change to March 13. Under the proposed rule, editing from the linked March 12 clears the issue and lets the calendar and forecast show March 12 / 14. Editing from the original March 10 leaves the issue open. March 13 never wins on this reader.

As a control, have the tablet change only the second stay’s departure from March 20 to March 21 after seeing the move. It must leave the split unresolved. The [declared link](02-local-contexts.md#which-fields-does-the-action-link) covers that stay’s arrival even though validation reads both windows.

Use [the same proposed dates](02-local-contexts.md#when-to-validate) in the editor and on import. Preserve [PlannedStay’s checks](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStay.swift) for the region, both windows and their order. Declare a [failure policy](02-local-contexts.md#when-a-failure-policy-runs) for each rule. Reject a direct March 9–8 save. If a phone saves March 9–10 and an offline tablet later saves March 1–8, the proposed March 9–8 must never reach the calendar. Show March 1–8 after merging without presenting a validation error. Verify that the editor keeps the failed draft for correction and that a failed rollback cannot split a linked move.

With both edits known, reopen the March 1–8 stay. The traveler extends departure to March 12. Preview [the range they are editing](02-local-contexts.md#when-a-hidden-arrival-can-return) with March 1 retained. The usual Save confirms the preview without an extra prompt.

| Traveler action | Editor | Committed calendar and forecast | Effect on the known March 9 arrival |
| --- | --- | --- | --- |
| Change departure to March 12 | **1–12** | 1–8 | Pending only |
| Cancel from that preview | Closed | **1–8** | Still eligible |
| Or save from that preview | Closed | **1–12** | Settled by the departure edit |

Only departure gets a new field revision. Check that the previous stay ending March 1 stays put. A [confirmed move](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L36-L69) of a shared departure still updates both stays together. Changing only the destination leaves both dates open to [independent edits](03-transport.md#two-deliveries-of-march-9).

**A stale preview can still show the same stored dates.** The offline tablet saves departure on March 8 at 10:00 UTC, then receives the phone's 09:00 arrival edit. Starting from 1–8, preview 1–12. Before Save, deliver another device's independent 09:30 edit of 1–10 to 10–10. It still conflicts with departure on the 8th, so the calendar remains at 1–8.

The preview covered only the March 9 conflict. With departure on the 12th, the unseen March 10 arrival now fits and beats the original March 1. The [object revision](02-local-contexts.md#what-each-revision-tells-us) must let the editor detect the stale preview even though the displayed dates stayed the same. Recheck the [confirmed change](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift#L66-L84) inside the transaction. Keep the draft and show **10–12** for review before accepting a save. Never silently include that new arrival in the set the traveler settled.

Confirm the refreshed preview and check that the calendar and forecast show **10–12**. The [library test](03-transport.md#verify-the-original-dates) checks which revision the save used. Today's [neighbor lookup](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L36-L53) can infer a linked move from the difference between 1–8 and 10–12. Derive proposed moves from deliberate edits so that a previous stay ending March 1 still ends on March 1.

Now test [a linked move that stays unresolved](02-local-contexts.md#when-nobody-responds) without any recovery UI. The phone moves both stays’ shared day from March 10 to 12. The tablet shortens the second stay to end on March 11. Restoring March 10–11 on that stay alone would split the move. Where must keep recording authorized visits and saving independent trips. Reports that need the disputed dates must indicate pending work or unavailability. A later correction should refresh them without requiring anyone to dismiss an issue.

In a separate run with the same unresolved move, exercise [“Keep these dates”](02-local-contexts.md#when-the-traveler-keeps-the-displayed-dates) through the context in a test. Verify that the phone keeps its dates, the tablet adopts them and both stop reporting this issue. Where's use of an interactive resolution UI remains optional.

Check [the scope of removal](02-local-contexts.md#what-did-the-traveler-delete) across upgrades. A new stay ID must survive a repeated delete of the old stay. [Deleting a manual entry](../2026-11-29-region-selection/06-delete-and-restore-gps.md) must preserve GPS corrections. [Making a region non-primary](#when-france-stops-being-primary) must preserve attribution for past and future visits.

Before making the library a Where dependency, map every [record family](../2026-11-29-region-selection/README.md#which-icloud-records-affect-onboarding), local sidecar and extension consumer to its owner.

Use the same outer commit boundary for synced changes across families. Keep device-only values out of the payload. Choose each family’s local representation and merge policy. Distinguish immutable facts, authored corrections, mergeable values, explicit membership, single-writer records and device-only state. Preserve any actual history required by Where or its archives even though ordinary field edits need no permanent log. Retain [service composition](../../Apple/Apps/Where/AGENTS.md#layering), the single store opening, intent handoff and retirement rules. Reconcile the [stored record contract](../../Apple/Apps/Where/WhereCore/AGENTS.md#persistence-and-generations), Inspector access and architecture checks together.

| Existing work to reconcile | Evidence needed before switching |
| --- | --- |
| [Shared edits](../2026-11-29-region-selection/README.md#decisions-and-review) | Making France non-primary and adding Ontario must both survive. Recheck [order and appearance](../2026-11-29-region-selection/01a-explicit-region-edits.md) separately from membership. Use [both date outcomes](02-local-contexts.md#which-dates-should-survive) for the [Q-12 stay replay](../2026-11-29-region-selection/05-planned-stay-edits.md). |
| [Manual days](../2026-11-29-region-selection/03-manual-day-edits.md#replay-the-offline-cases) | The phone edits a note at 16:00 UTC and the tablet at 16:05 UTC. The phone then adds a region offline. Keep the tablet’s note and author alongside the addition. Settle competing whole-day overrides under Q-11. |
| [Backup and recovery](../../Apple/Apps/Where/WhereCore/Sources/Backup/AGENTS.md) | Verify archive compatibility, original IDs, raw attachments and corrections on export, Merge, Replace and restart. Keep the phone's conflicting manual day and flag it on Merge. Respect the existing external upgrade policy for format changes. |
| [Device attribution](../2026-11-20-where-device-attribution/README.md) | Preserve recorder and correction author independently, global removals and [each installation’s recording choice](#should-recording-preferences-sync). Show late GPS work cannot cross accounts or reset generations. |
| [Access and launch](../../Apple/Apps/Where/Guidance/launch.md) | Check foreground and headless operation, stale share writes, widget reads, intent access and late publications after retirement. Reconcile reports and notifications after valid commits. |

## When Other hides a changed visit

Use [the Nevada example in #827](https://github.com/kyleve/Stuff/blob/782de29bc318a487dfcc1389eacd036c27bc23b8/Plans/2026-12-25-where-derived-presence/02-visited-regions.md#which-days-belong-to-nevada) to test [the query design](02-local-contexts.md#one-query-for-three-uses) through Where’s services. Start with two Las Vegas points in one reporting year, one on June 1 and one on July 5. The traveler tracks California and New York. Neither point matches a tracked region, so both daily labels say Other.

The destination picker asks whether the traveler has visited Nevada by June 30. For an automatic match outside the tracked set, Where can use the coordinates and its wider catalog to name Nevada. Choosing Other explicitly tells Where to leave the point unnamed.

| June 1 | Day labels | Nevada links | By June 30? |
| --- | --- | --- | --- |
| GPS | Other, Other | June 1, July 5 | Yes |
| Pick Other | Other, Other | July 5 | **No** |
| Reset | Other, Other | June 1, July 5 | Yes |

Watching only Daily Presence labels or the automatic GPS matches would miss the entire change. Declare the relevant corrections and evidence for naming a visit as inputs to Visited Region. Compute each distinct day link from all its supporting points.

Check [visit history](../../Apple/Apps/Where/WhereCore/Sources/Reporting/ReportReader.swift#L153-L179) through June 30 and again through July 5. The first cutoff follows the table. The second must always include Nevada. Checking only June would miss losing both links.

On the [simulated tablet](03-transport.md#simulate-sync-across-devices), pause a calculation, commit the correction and read with observer callbacks still held. Release the old calculation. Use the [publication wrapper](03-transport.md#inject-the-connection-into-each-device) to check every snapshot from the correction until reset. None may show the obsolete June link as current, even briefly. Resume delivery and check the observation before resetting. Repeat across restart.

Repeat with a second automatic point on June 1. The correction to the first point alone must now leave both days linked. Both cutoffs must include Nevada throughout.

The flight and presence proposals are design cases for CloudSyncKit. They [preserve deliberate decisions](https://github.com/kyleve/Stuff/blob/3ae01dbab1d501bd032d7c73fee9fade2ad9d50b/Plans/2026-12-25-where-visit-flight-evidence/README.md#L102) and [omit rebuildable tables from backups](https://github.com/kyleve/Stuff/blob/782de29bc318a487dfcc1389eacd036c27bc23b8/Plans/2026-12-25-where-derived-presence/README.md#L60). Recheck the visits from restored sources after Merge and Replace. [Q-10](README.md#q-10) still owns Where’s archive design.

## Test a merge from Where

If the phone changes the destination and the tablet extends the trip, will both changes survive? Start [consumer tests](README.md#q-08) here. Both devices could agree on France through March 12 and still lose the phone’s edit.

Illustrative Swift. Each run starts with the same verified stay in France, March 1–10. Where supplies the fixture, ordinary editing actions and a summary of destination and departure for each committed stay. Reading `stays` uses the current local snapshot without triggering a sync. The [test world](03-transport.md#simulate-sync-across-devices) supplies the devices and delivery order.

```swift
@Test(arguments: [DeviceID.phone, .tablet])
func keepBothEdits(first: DeviceID) async throws {
    try await SyncTestWorld.run(.franceThroughMarch10) { world in
        try await world.goOffline()
        try await world.phone.changeDestination(to: .spain)
        try await world.tablet.extendStay(to: .march12)

        #expect(world.phone.stays == [.stay(.spain, through: .march10)])
        #expect(world.tablet.stays == [.stay(.france, through: .march12)])

        try await world.sync(reconnectingFirst: first)
        for device in world.devices {
            #expect(device.stays == [.stay(.spain, through: .march12)])
        }
    }
}
```

The offline checks establish that each device saved against the original stay. Run each order in a fresh world. The proposed [sync helper](03-transport.md#what-consumers-can-control) changes which device publishes first and waits for both devices to process both saves. Both edits keep their original authors and times. The expected trip comes from the test. Switching off `PlannedStay`’s field merging should make this example fail whichever whole stay wins.

Next, exercise [Where’s date policy](02-local-contexts.md#which-dates-should-survive) in both orders. On the same March 1–10 stay, the tablet changes departure to March 8 at 10:00 UTC. Vary only the phone’s 09:00 UTC arrival edit.

| Phone sets arrival to | Expected on both devices | Why |
| --- | --- | --- |
| March 5 | March 5–8 | Both edits fit. |
| March 9 | March 1–8 | March 9–8 is invalid. The later editor saved a valid March 1–8 pair. |

## Test a linked move from Where

Add a [lost reply](03-transport.md#lose-a-request-or-its-reply) when testing recovery. Where supplies two stays sharing March 10, the usual action that moves their shared day and its normal calendar calculation. CloudSyncKit supplies the devices and simulated delivery. The test should need no private CloudSyncKit imports or knowledge of record names.

Build Where’s usual services with [each device’s store and clock](03-transport.md#inject-the-connection-into-each-device). The `.linkedStays` fixture and `moveSharedDay` helper belong to Where’s tests. The helper uses the same preview, confirmation and save as the app. Only the world can interrupt delivery. The editor and domain objects never receive a test flag or a reference to the world.

Illustrative Swift for [Q-08](README.md#q-08). Both devices start with the same verified history. In this scenario reconnecting starts a sync attempt and the service delivers notifications to online devices. The interruption loses the reply after acceptance and disconnects the phone again. The tablet stays online. `settle()` lets that work finish without advancing time or initiating a fetch.

A [slow observer can skip snapshots](02-local-contexts.md#observe-a-result-across-types). A tablet could show 12 / 10 and then 12 / 12 before the observer runs. For this test, use the [world’s publication wrapper](03-transport.md#inject-the-connection-into-each-device) to capture each committed root snapshot before observers can skip it. Where records the initial calendar pair and each change to that pair from those snapshots. Here `.shared(.march10)` means the first departure and next arrival both fall on March 10.

```swift
try await SyncTestWorld.run(.linkedStays) { world in
    let phone = world.phone
    let tablet = world.tablet
    try await phone.goOffline()
    try await phone.moveSharedDay(to: .march12)

    let interruption = try phone.interruptNextPublication(.loseReply)
    try await phone.reconnect()
    try await world.settle()
    #expect(interruption.triggered)
    #expect(phone.hasPendingChanges)
    #expect(tablet.calendar.history == [.shared(.march10), .shared(.march12)])

    try await phone.reconnect()
    try await world.settle()
    #expect(!phone.hasPendingChanges)
    #expect(tablet.calendar.history == [.shared(.march10), .shared(.march12)])
}
```

Repeat with `.loseRequest`. Only the starting pair should be visible at the first check. Also check the actual calendar and forecast observers on both devices after recovery. Both should show March 12 on each side of the move. The [library test](03-transport.md#simulate-sync-across-devices) can also inspect the accepted commit ID and the exact queue entry.

### Can Where confirm the move while GPS is still pending?

Repeat the lost-reply test with the tablet offline. Have the helper return the [outer save](WhereModel.swift#L322-L326). The move is the phone’s only pending save. Start [one wait for the move and one for all pending saves](02-local-contexts.md#how-can-a-caller-follow-publication). Once both have captured their targets, record a GPS fix and hold it on the phone. Keep the tablet offline until both waits finish.

Both waits should finish when the phone verifies the move. Where can say the move reached iCloud. The tablet still shows March 10. [Settings](../../Apple/Apps/Where/WhereUI/Sources/Settings/CloudSyncStatusView.swift#L53-L56) should still show pending work for the one queued GPS fix, even with no transfer running. Release the fix and let the tablet reconnect. Check that uploads clear and the tablet’s calendar changes once.

Today [Where’s observer](../../Apple/Apps/Where/WhereCore/Sources/Persistence/CloudSyncStatus.swift#L27-L45) reports [transfer attempts](../../Apple/Apps/Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift#L6-L17). A completed attempt alone tells us neither which save it included nor what remains queued. Feed CloudSyncKit’s live status through [WhereServices.cloudSync](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift#L40-L44). Hold an update across [shutdown](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift#L118-L123) and check that [the next session](../../Apple/Apps/Where/WhereUI/Sources/Settings/CloudSyncStatusView.swift#L12-L30) never displays it.

### Can recording continue while a move waits?

Reverse the interruption. The traveler has enabled recording on an authorized phone. A trip upload keeps failing, but the local store can still save. [Today the recorder writes each observation locally](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationIngestor.swift#L599-L628). Its [bounded retry queue](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationIngestor.swift#L105-L118) handles local write failures and [evicts the oldest entry when full](../../Apple/Apps/Where/WhereCore/Sources/Location/LocationIngestor.swift#L703-L709). A stalled cloud upload must never fill that queue.

Use a retry capacity of one. Record two fixes while the move is held, then restart before any upload succeeds. Require both observations in local history with their original IDs and recording installation. Check that the local retry queue stayed empty. A further fix after restart must save normally. Repeat offline within the [permitted interval](#returning-to-an-existing-copy).

Hold the move again while the tablet [picks Ontario](03-transport.md#can-a-gps-fix-publish-first). The phone can learn of the choice. Settings must still show pending uploads. Under [Q-16](README.md#q-16) the tablet sees none of the phone’s new fixes yet. After the move can publish, let the queue drain. Check the tablet for the move and exactly one copy of each fix, including the one saved after restart.

Repeat with a [verified check-in](03-transport.md#when-can-a-device-edit-offline) while the move waits. Renew access only when all starting revisions remain supported and the other checks pass. Revoke recording permission as a control. The phone must stop even with an upload pending.

## Start one history from one verified export

The owner controls the participating phones. For the first transition, one device supplies the verified Where export and the others join by downloading the resulting history. An export is a snapshot of **one** installation. A phone with Spain through March 10 and a tablet with a pending extension to March 12 would otherwise start the new history without the extension.

The [export](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift#L36-L65) includes individual stays and their tombstones. The proposed account and collection containers are new. Create them once inside the approved baseline so every joining device gets the same ownership tree.

Proposed rehearsal using the same trip on disposable devices. The physical storage and publication mechanism remain open.

| Step | What must be true before continuing |
| --- | --- |
| Reconcile the old devices | Account for every writer, including offline devices, queued GPS work and extensions. Resolve any unique edits. Confirm Spain through March 12 on the source. Stop if a device has outstanding work that cannot be accounted for. |
| Take the final snapshot | Pause old writers and drain outstanding work. Verify the export against the source. If a late change reaches the old history, reconcile and take a new snapshot before proceeding. |
| Restore privately | Start with an isolated empty destination. Attach the restored records to their owners. Check original identities, authors, timestamps, removals, corrections, attachment bytes and derived reports against the source. Do not invent a sequence of edits to explain the imported values. |
| Publish once | Approve one verified export for the intended account and fresh history. Reject superseded exports at publication. Check the [starting data version](03-transport.md#which-data-version-starts-a-history) against the creating build. Verify the history ID, minimum and whole approved baseline become visible together before admitting any writer. Leave the old history intact and prevent old writers from feeding the new one. |
| Join the remaining devices | Use [complete first sync and catch-up](03-transport.md#verify-the-first-download) on each device. Fetch the existing account and check the same owned identities. Compare reports at the same verified revision. Each device keeps its own recording consent. |

Verify Spain through March 12 in the baseline. Now have the first phone extend the trip to March 14 in the new history before the tablet's catch-up check. The tablet must open with **Spain through March 14**. Restoring the archive again would lose that edit.

Never import the same archive on each phone or merge an old queue into the new history. Test [a lost publication reply](03-transport.md#publish-the-initial-history-once) before trusting a retry. A rehearsal export cannot stand in for the final snapshot if the source keeps changing.

Keep this transition distinct from routine backup Merge and Replace. The [existing backup workflow](../../Apple/Apps/Where/WhereCore/README.md#L372-L395) and the [archive contract](../../Apple/Apps/Where/WhereCore/Sources/Backup/AGENTS.md) remain in force. The owner has selected a design for rehearsal, with no live transition scheduled.

### What if two samples have one ID?

A [version 12 import](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupService.swift#L364-L373) can contain two samples with the same ID and recording origin but different coordinates. Where [blocks correction for that identity](../../Apple/Apps/Where/WhereCore/Sources/DataResolution/SampleCorrectionAssessment.swift#L46-L52). Losing one observation would make a disputed sample look safe to edit.

Include that pair in the synthetic conversion. Preserve both observations under the shared identity and retain the block, or refuse conversion before publication with the original intact. Do not assign a fresh ID to hide the conflict. Also try an identical retry and two different IDs to check the [append-only rule](02-local-contexts.md#who-owns-a-stay). Settle the representation before importing any history with conflicting duplicates.

### Can a backup preserve a merged stay?

The first import starts with legacy whole stays. After adoption a new backup must also handle a destination and departure with different authors. The [version 12 archive](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift#L34-L60) stores [whole-stay revisions](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayRecord.swift#L9-L51). Each has one author and timestamp. One row for Spain through March 12 loses one author. Two old rows restore under the whole-stay comparator and can lose Spain.

Before changing the archive, resolve [Q-10](README.md#q-10) with the same trip. Export a merged stay with a known pending conflict and a separate tombstone. Restore into isolated histories using Merge and Replace. Compare field origins, deletion behavior and the next date edit with a reference copy. Also check that Replace rotates the generation and keeps the installation’s recording consent. Neither restore may revive retired upload authority. Hold an upload across Replace, then deliver it and its receipt. The old queue must be gone. Require the new history to retain its own pending work and every existing removal tombstone.

WhereCore owns this backup contract. Choose how to represent the needed evidence before the first production write in a new shape. A format change requires a new archive version, the [external transform](../../Apple/Apps/Where/Tools/upgrade-backup.rb) and historical fixtures. A sync schema revision alone cannot upgrade a backup.

### What a later export can tell us

Where [exports one snapshot](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupCoordinator.swift#L155-L174). A [version 12 backup](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupArchive.swift#L5-L62) can tell us how many samples, corrections, stays and attachments a real installation holds. It cannot tell us which field someone meant to change on another device, when a delayed save arrived or which alternatives an editor had seen.

Design the comparison with a synthetic backup first. Load the same starting state into two isolated copies and compare their reports with the original. Then give them known offline edits, exchange the changes in different orders and compare both with a fresh reader. Check values, IDs, authors, tombstones, attachment bytes and report totals. Keep the expected changes separate from the starting snapshot.

A later owner-provided export could replace the synthetic starting state to measure load time, disk use and time to a complete first report. [X-02](README.md#exclusions) excludes personal data until the owner authorizes that separate step. Keep the original read-only, work locally on disposable copies and report aggregate results. No private archive, locations or attachment contents belong in Git or CI.

## When to freeze the model

Check every proposed merge against the latest `main`. Freeze one revision for the resulting [sync model](02-local-contexts.md#describe-the-sync-model) only when it differs from the previous one. Ordinary app work should leave the bundle untouched. An older installation can still hold data from a change that was reverted the next day.

Illustrative merges starting at schema revision 001 and minimum data version 6. Assume the color is safe to ignore and the old writer can preserve it.

| What lands on main | Schema revision | Minimum data version |
| --- | --- | --- |
| Change a screen title | 001 | 6 |
| Add a display color to a stay | 002 | 6 |
| Revert the addition while preserving unknown colors and reserving the ID | 003 | 6 |
| Add an exclusion that changes day counts | 004 | 7 |

Create a fresh history with each build above. Revisions 001–003 all start at data version 6. Revision 004 starts at 7 even without a single saved exclusion. A compatible 001 reader can still join a 002 history. It must update to join a 004 history. Installing 004 on a device that joins an existing history cannot by itself advance the shared requirement.

Compare adjacent revisions. A revert that changes the model gets a new entry even if it restores an earlier layout. Preserve the intervening snapshots and fixtures. Reverting source cannot lower the shared version or discard previously written data. Replay [the reversal of 004](03-transport.md#replay-past-models) against the bundle. A build that cannot honor a saved exclusion must block.

Change only [merge granularity](02-local-contexts.md#which-changes-compete), including through a change in library defaults. CI must flag the new schema revision even if the fields are identical. [Replay the same saves](03-transport.md#replay-a-list-on-two-devices) under each version. One reader would call the list Trips and the other Summer even though both show Italy and Ontario. Require a transition for pending edits and block incompatible clients before activating a rule that changes the result. Repeat the compatibility check for a change to relationship membership rules. Change only [whether a member can be deleted directly](02-local-contexts.md#can-the-compiler-prevent-a-direct-delete). An older client that can erase a protected region must update. A pending delete needs an explicit migration decision.

In a synthetic compatibility fixture, version 1 links only the two endpoints. Version 2 adds the note to that same link. Both versions write the note and both check the same dates. CI must flag the changed declaration. Give a version 2 reader the version 1 move and [note correction](03-transport.md#retire-a-whole-commit-tree). It must keep the split unresolved under the original rule or block if it cannot apply that rule. Applying version 2 retroactively would silently allow the gap.

Compare the [two independent pairs](02-local-contexts.md#one-save-two-shared-days) with a single link covering the same four fields. The model comparison must detect the different grouping. A flat list of linked fields would make these declarations look identical. Replay the older move and B’s arrival change on a reader built with the single link. When the offline edit from March 15 arrives, the reader must still flag the 20 / 21 split or block if it cannot honor the older rule.

Change only a relationship from owned to referenced in a separate fixture. Require the bundle to flag the change. [Replay both models](03-transport.md#replay-past-models) against an owner deletion. An older writer that would remove a now independent target must be blocked. Also have two upgraded devices add the same new required child to one existing parent offline. They must agree on the child’s identity. Check older readers separately before treating that addition as compatible.

Have CI regenerate the proposed description, reject stale output, edits to frozen history and reuse of retired IDs, and run [compatibility checks](03-transport.md#replay-past-models). Require review of changed rules and a [version reason](../../Apple/Apps/Where/WhereCore/README.md#data-compatibility) for incompatible changes. Test two PRs proposing 002. After the first lands, recheck the combined model against 002 before merging the second. Never overwrite 002 or add a duplicate for an unchanged result.

Try adding the color field with no [compatibility declaration](02-local-contexts.md#adding-a-synced-field). The build must identify that field. With the declaration present, compare the generated compatibility metadata with the prior frozen model and the historical fixtures. A declaration alone cannot make a reader that drops the color safe. Require the older writer to preserve it through a date edit.

Change just the [inputs declared by a validator](02-local-contexts.md#what-travels-with-an-edit). Require the model comparison to flag that change. Give a new reader a historical commit that legitimately omitted the new input. Require a compatible interpretation under the recorded model or block adoption until a migration exists. The current row cannot establish what the author saw.

Change only the date group's treatment of hidden edits. Require a new schema revision and [mixed-version replay](03-transport.md#validation-across-versions) through the departure extension. Comparing just the initial March 1–8 result would miss the change. Block incompatible readers before they apply the wrong rule.

### What needs a new check?

[Q-20](README.md#q-20) asks when a model can inherit checks from CloudSyncKit and when it needs a new one. **Whatever method we choose, test both directions across versions.** Replay [the same edits using the preserved readers and writers](03-transport.md#replay-past-models). Check the effect of the next save as well as the first read.

| Illustrative schema revisions | Expected behavior |
| --- | --- |
| Older writer → newer reader (001 → 002) | Open a complete stay created before color existed. Read `nil`. Changing the departure must leave the color absent, with no new color revision. |
| Newer writer → older editor → newer reader (002 → 001 → 002) | Set the color to gold in 002. Edit only the departure in 001 and restart. In 002 require the new departure and the original color bytes and revision. |
| Older stay after the [day-count upgrade](02-local-contexts.md#adding-a-synced-field) (001 → 004) | Keep counting the stay. Reading the declared fallback of `false` must leave the exclusion field unwritten. |
| Older client facing the new counting rule (004 → 001) | Once 001 learns the history requires data version 7, block reporting and writes until the app updates. |

For the proposed TLA+ checks, try using the declared rules in each revision to select and configure the shared specification. What can it verify automatically? Which behaviors still need a new case?

- Give [both neighboring stays a color](#prove-one-workflow-before-moving-the-rest). A date-only check could pass even if [reconstructing a neighbor](../../Apple/Apps/Where/WhereCore/Sources/Forecasting/PlannedStayEdit.swift#L44-L66) reset its color. Make that mistake deliberately and require the Swift test to catch it. Identify which existing sync rules this addition reuses and check that their assumptions hold.
- Change only [how the four endpoints are linked](02-local-contexts.md#one-save-two-shared-days). The same policies now interact differently. The [existing equivalence model](../../Specifications/Where/CloudSyncKitEquivalence/README.md#traces-and-results) excludes linked stays. Extend the [TLA+ comparison](03-transport.md#retire-a-whole-commit-tree) to cover both links. Replay the delayed arrival change through the Swift merge code. Check the expected result under the rule in effect when the move was made.
- Introduce [day visits](03-transport.md#the-same-edit-on-either-side-of-an-upgrade). Two devices each edit one end of a stay. Only together do the dates become a day visit. The [migration test](#check-migrations-before-merge) must expect exactly one visit whether the second edit arrives before or after the upgrade.
- Change [publication order](03-transport.md#can-a-gps-fix-publish-first) without changing any type. A TLA+ specification with one save per writer cannot exercise a second save passing the first. This case belongs in the shared protocol check.

Try changing a Swift rule without updating its declared version. Check whether the tests catch the changed outcome. A comparison of generated descriptions alone can miss it.

### Check migrations before merge

Every incompatible change needs a [declared transition](02-local-contexts.md#migrate-ordinary-domain-objects) for supported stored data and unpublished commits. Freeze the source and destination revisions, rule identifiers, order, failure behavior and any intended removals with the model. A rule-only change can declare that no rewrite is necessary. Check its behavior against historical inputs anyway.

Use a separate synthetic example. An Ontario stay with arrival and departure both on March 10 under v6 becomes one `DayVisit` under v7. A March 9–10 stay in France remains a stay. Freeze the original saves, their references and the expected results independently of the migration.

Run the Ontario save [on either side of the upgrade](03-transport.md#the-same-edit-on-either-side-of-an-upgrade). First let the service accept it under v6 and lose the reply. Then start again and leave it queued until v7. Require one planned Ontario day with the same visit ID, author and references in both runs. Verify the overnight stay survives. Repeat from an earlier supported revision that skips an app release. Verify each required transition in order.

Run the same [local migration](03-transport.md#one-upgrade-independent-local-migrations) independently on a phone and a tablet with different clocks, time zones and input iteration orders. Compare them with a third reader starting from a later checkpoint. Check identities, revisions, links and the planned day count. Reject code that generates a fresh ID per device or uses the current local date. With every source save already confirmed, check that `hasPendingChanges` remains false on both devices. CloudSyncKit’s tests verify that the conversion itself queues no edit.

Queue a departure change on a v6 phone before the other devices migrate. After updating the phone, [extend the March 10 visit to March 11](03-transport.md#one-upgrade-independent-local-migrations) using that queued edit. Require one planned stay covering two days on all three readers, including the reader that started with the converted checkpoint. Check that the visit no longer contributes a separate day.

Include a stay whose arrival and departure windows touch on March 10 but allow other dates. Keep it as a stay. In a separate fixture, [two independent edits](03-transport.md#the-same-edit-on-either-side-of-an-upgrade) narrow March 9–11 to exactly March 10. Require one visit even if only one edit reached a checkpoint before the upgrade. A test that converts only isolated rows would miss this case.

Require every migration to declare its [failure policy](02-local-contexts.md#how-a-migration-handles-failure). Omit the policy in a fixture and require a diagnostic naming the migration. Require a declared fallback for quarantine. Change only the policy and check that CI flags the changed model and reruns the historical fixtures. Quarantine can change what a traveler sees even when the stored fields stay the same.

Fail CI for a missing path, an unhandled supported input, an undeclared removal or different results after retry. Verify the expected outcome of every fixture. If a stay should become a day visit, quarantining it must fail that test. A declared fallback must preserve the original input and pass the same validation as a direct conversion. Withhold part of a commit and require recovery of that part before conversion.

These checks cover upgrades within CloudSyncKit. The [one-time export](#start-one-history-from-one-verified-export) and the development replacement below keep their separate rules.

### When one record cannot migrate

WhereCore chooses [rejection or quarantine for each migration](02-local-contexts.md#how-a-migration-handles-failure). CloudSyncKit enforces the choice on every device. Neither path treats a failed conversion as a request to delete data.

Suppose a new nickname rule rejects a character in an older device name. Today Where uses the [hardware name](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceProfile.swift#L44-L46) as a fallback when the traveler [clears a nickname](../../Apple/Apps/Where/WhereCore/Sources/Devices/RecordingDeviceName.swift#L112-L121). Try displaying that same label while keeping the incompatible nickname for repair. Compare both policies on the same input.

| Illustrative migration | Expected result |
| --- | --- |
| Nickname with `.reject` | Withhold the upgrade. Keep the original nickname intact. |
| Same nickname with `.quarantine` | Keep the installation ID and GPS links, show the hardware name and preserve the original nickname. Allow the upgrade if the complete result validates. |
| March 10 stay with an unsafe quarantine fallback | Reject a result that silently omits a planned day, even when quarantine was requested. |
| Required Account with no valid replacement | Stop the upgrade. No device can open a partial Account tree. |

Restart and repeat the [checkpoint and repair comparison](03-transport.md#quarantine-through-a-checkpoint) with a fresh reader. A deliberately cleared nickname must stay cleared after repair. An unavailable input requires download, and lack of disk space requires local recovery. Neither can change the chosen interpretation of the record.

### What does clearing a nickname save?

Suppose the original nickname “Travel Phone ✈” is quarantined and the hardware label is “iPhone”. The traveler sees “iPhone” without writing anything. A [later migration](02-local-contexts.md#when-a-quarantined-value-can-return) can convert the original nickname. Test the following cases from that same starting point.

| Traveler action | Authored change | Display after repair |
| --- | --- | --- |
| Leave the nickname alone or assign the existing `nil` through the ordinary setter | None | Travel Phone ✈ |
| Rename to “Work Phone” | Set the nickname to “Work Phone” with a new revision | Work Phone |
| Explicitly clear the nickname or choose the suggested name | Clear with a new revision, leaving the nickname `nil` | iPhone, from the hardware label |

These examples use [Where’s existing naming convention](../../Apple/Apps/Where/WhereCore/Tests/RecordingDeviceNameTests.swift#L15-L27). Choosing the exact suggested name “iPhone” has the same meaning as clearing the nickname. Saving the label as a literal string would turn a choice to follow the device name into a fixed nickname. On a device whose label is “iPhone 15 Pro”, entering “iPhone” sets a custom nickname. WhereCore owns that interpretation. The shared recovery rule preserves whichever decision it records.

Today [Settings compares normalized names](../../Apple/Apps/Where/WhereUI/Sources/Settings/DeviceSettingsRowModel.swift#L65-L74), and [the controller skips an equal value](../../Apple/Apps/Where/WhereCore/Sources/Devices/DeviceRecordingController.swift#L204-L212). Treating quarantine as just `nil` could swallow an explicit clear at either step. Verify that the clear reaches the context once and survives [a checkpoint and delayed delivery](03-transport.md#quarantine-through-a-checkpoint). Simply opening and dismissing the editor must leave the quarantine untouched.

### Replacing an experimental development build

Repeat the color example in an [installable PR](../../Apple/Apps/Where/DISTRIBUTION.md#L154-L157) that closes without merging. Reinstall Where Dev from `main`. If it cannot open the experimental local model, let CloudSyncKit [replace that development copy](02-local-contexts.md#replace-an-expired-copy) and lose its unpublished edits, even if it synced recently. Keep the merge history on `main`. A disposable local model needs no permanent snapshot or migration merely because someone installed the PR.

[Where Dev downloads share local and cloud data](../../Apple/Apps/Where/DISTRIBUTION.md#L21-L34). Only the owner's phones run these experiments. If incompatible test data remains in Development, the owner will clear it manually. Keep the usual compatibility block while the data is unreadable. CloudSyncKit never clears iCloud during local replacement.

This settles the [distribution question](README.md#q-04) for the current development setup. Skip per-PR stores, separate CloudKit zones and automated cleanup for abandoned experiments. Keep the normal mixed-version tests for models that land on `main`.

Also test [a local build replaced by a download](../../Apple/Apps/Where/DISTRIBUTION.md#L31-L34). Check the store before resuming uploads. A local store with no verified cloud history cannot recover by downloading. Keep that case outside the discard rule. Exercise the same transition on shipped builds and require normal compatibility protections.

## Release evidence

Keep the [two-phone trial](../2026-11-29-where-sync-rollout/01-two-phone-trial.md) and [#738's coordinated upgrade](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/04-device-publication.md#hard-cutover) separate from this proposal. Reconcile their status before planning a switch. Inventory old writers, offline installations and pending exports. Respect #738's plan to retire the separate control zone as an authority at cutover. No old binary can be assumed to honor a newly introduced rule.

Require an independently verified restore, a trustworthy first read, a way to prevent obsolete writes and recovery after interruption. Rehearse with disposable data on supported builds. Compare stored facts, authors and derived results on two devices and a clean reader. For example, if the replacement writes a correction whose region the prior build would discard, restoring that binary could destroy the correction. Establish the last safe rollback point and rehearse recovery with a compatible reader beyond that point. Keep the old authority in force pending an approved transition.

## Decisions and revisions

- December 20 · The owner chose [one verified export](#start-one-history-from-one-verified-export) because the participating phones can be reconciled together. Importing on every phone would risk two baselines.
- December 26 · The [branch review](README.md#plan-review) traced the existing launch and editor paths. Retain the opening through setup, preserve untouched fields during a move and check the first forecast separately from ongoing observation. The call sites are proposals under [Q-09](README.md#q-09).
- December 27 · [Q-09](README.md#q-09) allows both automatic and user-initiated refresh. Exercise [the same new neighbor](#when-a-neighbor-arrives-after-opening) in each mode.
- December 27 · Check [the second submission and reset](#prove-one-workflow-before-moving-the-rest) against the [editor comparison rule](02-local-contexts.md#which-fields-should-the-editor-compare). Use an earlier tablet edit so an accidental destination write would be visible.
- December 27 · Check [shared lookups and independent child contexts](#two-forms-for-the-same-stay) with the [generated observable](02-local-contexts.md#what-should-a-swiftui-control-bind-to) and an unchanged date window before replacing any screen state.
- December 27 · Exercise [explicit editable projections](02-local-contexts.md#which-projection-should-the-caller-request) with the same Spain filter and dates. Check [the correction on one subscription](#query-a-trip-while-editing) and the first failing row in page order. Compare [a paused preview](#which-trip-does-a-summary-show) with the shared editing controls. Check where a sheet opened from a reader saves.
- December 27 · Under [Q-09](README.md#q-09), exercise [the same change during confirmation](#what-can-where-show-when-a-prompt-changes) with and without an early notification.
- December 27 · Use the [lost reply with GPS still pending](#can-where-confirm-the-move-while-gps-is-still-pending) to check [Q-15](README.md#q-15) through Where’s public view of the store.

## Refinement and resume point

**Next design review.** Review [recovery during observation](#query-a-trip-while-editing) and how [an interrupted prompt](#what-can-where-show-when-a-prompt-changes) should appear on screen. Walk the [delayed Ontario lookup](#use-the-existing-launch-gate) and [sheet cancellation](#prove-one-workflow-before-moving-the-rest) through the two Swift sketches. Use [the Nevada correction](#when-other-hides-a-changed-visit) to check declared inputs and [when a saved result is safe](README.md#q-14). No integration has started.

**Before adoption.** Refine after [02](02-local-contexts.md#refinement-and-resume-point) and [03](03-transport.md#refinement-and-resume-point) demonstrate a viable path. Require answers for [transport](README.md#q-03), [first access and recovery](README.md#q-04), [complete commits](README.md#q-06), [attachments](README.md#q-07) and [portable backups](README.md#q-10). Start with [two independent edits](#test-a-merge-from-where), then interrupt a [linked move](#test-a-linked-move-from-where). Before rehearsing a transition, review the [checks for older versions](#when-to-freeze-the-model), [returning devices](#should-recording-preferences-sync) and [release evidence](#release-evidence).

Use [the confirmed move with GPS pending](#can-where-confirm-the-move-while-gps-is-still-pending) as the control for [recording during a stalled upload](#can-recording-continue-while-a-move-waits). Check how Where reports [the queued fixes](README.md#q-16). Settle what the traveler can do after [a missing zone](README.md#q-18). Review [model verification](README.md#q-20) before adopting the bundle checks. Verify [a successful share while the app is suspended](README.md#q-17) as well as revocation. Include [an offline in-place update](README.md#q-19) in the compatibility fixtures.

Extend existing tests and [architecture enforcement](../../.agents/references/build-system.md#architecture-lint) for the actual dependency. Require `./test --architecture-only`, affected suites and device evidence for the selected paths. Review new dependencies for attribution. No release, personal export or live trial is authorized.

[US-01–04 · R-01–11](README.md#requirements) · [X-01–04](README.md#exclusions)
