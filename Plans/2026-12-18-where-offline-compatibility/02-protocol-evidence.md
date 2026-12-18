# 02 — Can an offline edit reach the wrong account?

- Status: ready
- Depends on: None for the experiment. Recheck the mapping against [01](01-record-access.md) before adopting a result.
- [Overview](README.md) · [STU-379](https://linear.app/kve/issue/STU-379)

A traveler opens Where offline, edits a day and reconnects. The edit belongs to the installation's last verified account A. If iCloud now identifies B, no import or export may connect B to A's store, even if an old task finishes late. The owner permits full local use when identity is temporarily unknown and no switch has been observed. The local history could remain visible after an unseen switch. That choice does not permit a single byte to sync across accounts.

A second traveler updates their tablet after the phone that required a new format has been removed. For example, version 7 could change how a reset applies to the entire history. No individual visit needs to change, yet the tablet must still learn that interpreting this history requires 7. Upgrading all devices together eliminates old writers at cutover. It does not make independently synced records arrive together.

## Experiment design

Answer [Q-04](README.md#q-04) with two small, separate experiments. Budget one pass at two finite bounds per model and one repeat after fixing a mapping or reducing irrelevant state. Use at most two test devices, two disposable accounts and two runs of each device scenario in an isolated Development environment. Keep test fixtures and compact reproducible results. Remove disposable probe code and private data. No production behavior change, personal history, production deployment or destructive cleanup of the old zone.

A demonstrated failure is useful. Acceptance requires a supported verdict or a documented limit after exhausting the stated bounds. Inconclusive evidence can finish this investigation but cannot unblock the dependent design. If apparatus is unavailable, record the missing evidence and leave that part pending.

## Experiment A — Local access and handoff

[WhereBootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift#L297-L317) can observe an import before a mirrored opening returns. [The store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L505-L523) uses the same App Group for local and mirrored configurations. Hiding UI or choosing a different enum case does not create an isolated copy. [Apple documents disabling automatic sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices), without establishing that switching configurations around this particular store is lossless.

1. Trace every path that can open or retain a store. Include a foreground return, a headless location wake, the share extension, pending onboarding/import recovery, widget file publication and a previously queued export. Start with [launch ownership](../../Where/Guidance/launch.md) and [the runtime](../../Where/Where/Sources/RegularApplicationRuntime.swift). Name the first point where a transfer is possible, including work the system can continue after cancellation.
2. Test a serialized handoff using the same store with mirroring disabled from construction. Retire the previous owner before changing mode. Compare with keeping a separate account-bound local store and explicitly transferring validated changes only after a match. The first is simpler if supported. [A sign-out can clear unsynced mirrored data](https://developer.apple.com/forums/thread/811294), so a successful local save alone is insufficient. The second introduces replay, conflict and deletion handling. Reject any candidate that can bind an automatic mirror to B between a successful A lookup and actual transfer. If neither is defensible, report the failing order before choosing another sync architecture.
3. Exercise the following orderings with scripted identity results and held completions. Extend the existing [launch harness](../../Where/WhereUI/Tests/Support/CompatibilityLaunchSupport.swift) and [Core transport fake](../../Where/WhereCore/Tests/Support/DataCompatibilityTestSupport.swift) with an independently failing or stalled identity lookup. A failed version fetch exercises a different branch.
4. Use temporary on-disk stores as in [StoreRemoteChangeSourceTests](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift). Commit a future row through a second context during opening, immediately before a read returns, across the final history check and save, and before process death without observer delivery. Force an expired checkpoint and a later sibling save. Observe data and emitted publications before any notification. Identify cases where the current context cannot isolate a read or prevent a stale write. A failing trace must change the proposed access method or block it.
5. On the pinned iOS version, follow [device setup](../../Where/Guidance/installation.md) with disposable devices and synthetic tagged edits. Check `./Where/install --help` and `./Where/install --dry-run --cloudkit --device <name>` before installing with `./Where/install --cloudkit --device <name>`. The default Development build uses local storage. Record OS, SDK and revision. Compare cold launch after airplane mode, after reboot and first unlock, and after a change of account while terminated. Capture whether the ID lookup returns a match, mismatch or error separately from account status. No personal IDs in evidence. On reconnect, inspect both accounts independently and confirm each expected transfer with a positive control. A quiet log or a short wait cannot establish isolation.

| Same initial verified A and offline change | Expected evidence |
| --- | --- |
| ID lookup stays suspended indefinitely | Local reads, writes and authorized recording progress. No mirrored opener, sync attempt or leaked extension grant. |
| A returns after two launches | Reopen the correct store once. Preserve the change exactly once through successful cross-device delivery. |
| B returns, then an old A lookup or import completes | Mask A, retire once, never associate the edit with B. Reopening A uses a fresh decision. |
| Reset or recording-device removal arrives before replay | No earlier generation or retired author can repopulate current history or restart GPS. |

### What survives a restart?

Two accounts can share the same [initial generation](../../Where/WhereCore/Sources/Persistence/WhereDataGeneration.swift#L15-L22). A queued [GPS sample](../../Where/WhereCore/Sources/Location/LocationOutbox.swift#L8-L15) carries a generation. Test a pending sample and an interrupted [backup import](../../Where/WhereCore/Sources/Backup/BackupImportRecovery.swift) for A. Terminate the process and open B on the same installation at the same generation, then return to A. Require durable account and store ownership or quarantine for both queues. B can neither replay nor clear A's work. Only A can resume it after fresh validation.

[Revoking access in memory](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L190-L200) can succeed even if saving the blocked receipt fails. Model those steps separately. Learn of B, a restriction or a higher minimum, then fail the write or kill the process. Attempt an immediate extension read and restart offline. A stale receipt must never restore withdrawn access. Identify the durable evidence that rules out this trace. If the design needs a guarantee it cannot establish, block adoption and record why.

### What if both phones edit the same row?

On the same account start with a compatible day at the same record ID on two upgraded phones. Disconnect both. Phone 1, which understands through v6, edits it or deletes it. Phone 2 writes a v7-only value and raises the minimum on that record. Each local check could correctly pass. The risk appears later when the changes meet.

Run the edit and deletion separately with each phone reconnecting first. Also inject a merged result with the new payload and old minimum, and the reverse. Inspect the raw minimum, fields, deletion evidence and identity on both phones and a fresh installation after delivery. Simulate this sequence deterministically as well as testing the candidate sync mechanism. A fresh installation may reuse a test device after collecting the original evidence.

Require the v7 data and requirement to survive together or stop the conflicting change before it can destroy either. A cloud merge that overwrites the newer record before Where observes it fails this test. Reject automatic mirroring for these writes if it cannot protect them. Evaluate retaining immutable revisions or explicitly reconciling changes before upload. A local pre-save check cannot resolve an unseen remote edit. This case is distinct from choosing a winner between two compatible edits.

### Does a marker prove the current account?

For [Q-06](README.md#q-06), link an opaque test identifier to the verified container, account and physical store outside the mirror. Compare that local receipt alone with the same identifier mirrored on a device publication or a dedicated account record. Never derive ownership from a nickname or restore it from backup. Test two installations racing to create a marker. A random value generated independently by each device does not identify their shared account. Require verified enrollment and a single unambiguous binding or reject that design.

Switch A to B while terminated. Inspect marker and pending edit before any mirror opens, at first permitted opening, after cleanup and after first import. Run the purge case on disposable fixtures separately from the isolated candidate. Include sign-out, iCloud disabled, missing, mismatching, duplicate and restored markers. A known mismatch invalidates access. Absence can mean delayed sync, a new device or a purge. Never issue a new grant from absence. A match with the old local receipt cannot authorize a transfer. Reject a candidate that loses acknowledged offline edits during mirror cleanup or sends them to B. Record which discrepancies each design caught beyond the receipt and any uncertainty.

## Experiment B — Can device publications replace the zone?

Compare the [existing conditional record](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift), a maximum on each editable profile, and immutable publication records keyed by installation and required version. Include an intentionally broken maximum over live check-ins. Use the same safety question in each case. Can an eligible publication be forgotten, misattributed or bypassed by a fresh reader?

Start with two upgraded installations. Only a locally enabled recorder with Always permission and valid registration can advance the requirement. Distinguish publication from installing a build. Record a competing proposal, acknowledged commit, lost reply, device removal, reset, profile rename, duplicate delivery, late lower write and a fresh reader with an empty receipt. Explore payload-first and publisher-first imports. Carry a preserved legacy minimum without inventing a publisher.

### How does the first recorder start?

Also start with an empty account, no device profile and no publication. Today [WhereModel](../../Where/WhereUI/Sources/Model/WhereModel.swift#L220-L230) can collect recording choice before a store opens. Requiring an existing registration to open the store that creates it would strand the first recorder. Test restricted setup after identity and initial contents are verified. Permit only enrollment until registration, local consent, permission and removal checks allow publication. Interrupt and retry each step. A viewer, demo, disabled or removed installation cannot advance the minimum.

Compare an established viewer upgraded to v7 offline, with a verified v6 store and account requirement. [Receipt checks](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) currently demand equality. Exercise local use of supported v6 data, including edits that remain v6. Installing v7 must neither certify a v7 account upgrade nor allow writes that require a still-unpublished global change. Test different versions independently of the one-time switch to the new protocol.

Consider a fresh tablet looking at the same account in two illustrative cases.

| What the tablet sees | What happened on the phone | Correct minimum |
| --- | --- | --- |
| One publication for 6 | No subsequent change | 6 |
| One publication for 6 | The phone published 7 and that message is delayed | 7 |

The observations are identical. The tablet needs additional evidence. Test a verifiable first-sync boundary or a one-time authoritative read of the **new** publication set. Identify the actual service guarantee required. Do not invent ordered delivery, count an arbitrary completed import as completeness, or impose an online check on every established launch. If a new global meaning could arrive first, require a durable local marker on its effects or a coordinated transition that precludes the old interpretation.

## Protocol checks

Use the [protocol skill](../../.agents/skills/tla-verify-protocol/SKILL.md) and [Where specifications](../../Where/Specifications/README.md). Extend the existing models where they own the question. Keep a correspondence table mapping actions to existing code or a named candidate, with the exact revision. Use source-only PlusCal, configs, manifests and README results. Preserve the old cases as baselines.

| Model and command from repository root | Proposed properties and negative control |
| --- | --- |
| [CompatibilityLockout](../../Where/Specifications/CompatibilityLockout/README.md) · `./tla-check CompatibilityLockout` | `NoForeignTransfer`, `NoRetiredAccess` and one owner. Include failed revocation writes, process death and stale receipts. Opening a mirror before identity matches must expose the cross-account trace. |
| [CompatibilityRefresh](../../Where/Specifications/CompatibilityRefresh/README.md) · `./tla-check CompatibilityRefresh` | `NoSkippedImport` and local progress despite a stalled request. Advancing a cursor to the end of an in-flight scan must miss a racing import in the broken case. |
| [CompatibilityPublication](../../Where/Specifications/CompatibilityPublication/README.md) · `./tla-check CompatibilityPublication` | `OnlyEligiblePublisher`, `KnownMinimumNeverFalls`, `FreshReaderSafe`, `AttributionHasEvidence`. Dropping a removed publisher's live check-in must expose a false downgrade. |

Use two accounts and requirements 6 and 7. Vary one then two overlapping attempts for the handoff experiment and two then three installations for the publication experiment, including a fresh reader. For the disconnected edit, vary the delivery order and include a broken unconditional replacement that must falsify `NewerPayloadSurvives` in the publication model. Model physical commits, observation, cursor persistence, permission changes, process death, cancellation, handoff, retry and late completion separately. Distinguish the locally observed maximum from what has been committed remotely. A disconnected established reader can only enforce received evidence. New or restored readers need a justified starting point.

Check types, deadlocks and reachability of admission, failure, late delivery and recovery. Assume progress only of explicitly scheduled local steps. No fairness for network responses. Inspect each expected counterexample and translate credible ones into deterministic Swift tests, using barriers rather than sleeps. Revisit [StorePerformSerialization](../../Where/Specifications/StorePerformSerialization/README.md) if the candidate changes transaction isolation.

## Acceptance and recovery

- **R-01, R-03, R-04** · Run `./test --only WhereCoreTests/StoreRemoteChangeSourceTests --only WhereCoreTests/CloudKitImportReadinessTests --only WhereUITests/WhereCompatibilityModelTests --only WhereTests/WhereRuntimeActivityTests` from root. Record actual schedule coverage, device observations and any gap between a simulated transfer and real CloudKit.
- **R-06** · Run `./test --only WhereCoreTests/DataCompatibilityCoordinatorTests --only WhereCoreTests/DeviceRecordingControllerTests`. Retain a trace per publication candidate and report exactly which observable authorizations, version and attribution each preserves or violates.
- **R-03, R-04, R-06** · Confirm discovery with `./tla-check --list`, then run the three commands above. Record bounds, tool versions, counts, assumptions, reachability, verdict per candidate and references to regressions. Unexpected deadlock, timeout or unexercised transitions give no positive result.
- **X-01–04** · Review [exclusions](README.md#not-required-and-explicitly-avoided) against the final diff. Stop a leaking test, isolate the fixtures, preserve a sanitized failure sequence and restart with fresh synthetic IDs. Do not carry over a prior passing result after a mapping change.

## Progress and resume point

[US-01–04 and requirements](README.md#requirements) · December 18 decisions [Q-01](README.md#q-01) and [Q-02](README.md#q-02) set the cases. The methods and bounds are proposals.

- [ ] Map both experiments and establish failing controls.
- [ ] Record the candidate runs and the device matrix under [Q-04](README.md#q-04).
- [ ] Reconcile [03](03-offline-launch.md) and [04](04-device-publication.md), review and publish the findings.

No experiments run. On authorization, start with the two-account ordering and the fresh-reader counterexample. Keep a negative or inconclusive result visible in the affected outline until its replacement has evidence.
