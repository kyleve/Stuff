# 02 — Can an offline edit reach the wrong account?

- Status: blocked
- Depends on: None for the experiment. Recheck the mapping against [01](01-record-access.md) before adopting a result.
- [Overview](README.md) · [STU-379](https://linear.app/kve/issue/STU-379)

[Local access and handoff](#experiment-a--local-access-and-handoff) and [device publications](#experiment-b--can-device-publications-replace-the-zone) both have [automated results](#automated-findings). [Live tests in Simulator](#simulator-preparation) are paused pending a dedicated iCloud test account. Physical testing follows review of those results.

A traveler opens Where offline, edits a day and reconnects. The edit belongs to the installation's last verified account A. If iCloud now identifies B, no import or export may connect B to A's store, even if an old task finishes late. The owner permits full local use when identity is temporarily unknown and no switch has been observed. The local history could remain visible after an unseen switch. That choice does not permit a single byte to sync across accounts.

A second traveler updates their tablet after the phone that required a new format has been removed. For example, version 7 could change how a reset applies to the entire history. No individual visit needs to change, yet the tablet must still learn that interpreting this history requires 7. Upgrading all devices together eliminates old writers at cutover. It does not make independently synced records arrive together.

## Experiment design

Run both experiments locally before moving surviving designs to [Simulator and then physical devices](README.md#q-07). A reproducible failure can rule out a design before anyone needs to sign into iCloud.

| Stage | Setup | Evidence to carry forward |
| --- | --- | --- |
| 1. Automated checks | No iCloud account or physical device | A failing example for each rejected design and a list of assumptions only real sync can test |
| 2. Development CloudKit in Simulator | Two disposable simulators, one dedicated test account for shared history, a second only for switches | Observed deliveries, conflicts and account changes. List exactly which conditions could not be reproduced. |
| 3. Physical validation later | One test phone for offline identity and account changes, a second for cross-device checks | Actual launch, restart, background and sync behavior for the remaining candidates |

### Stage 1 — Eliminate unsafe designs locally

Complete the [protocol checks](#protocol-checks) and [Swift suites](#acceptance-and-recovery) for **both** experiments before requesting any account setup. Use scripted account responses, synthetic location events and temporary stores under the [testing contract](../../Where/Guidance/testing.md). Inject both delivery orders, including lost notifications, missing publications, account switches and interrupted saves. All users, devices and transfers at this stage are simulated. Record what each passing check assumes about CloudKit.

### Stage 2 — Verify real sync in Simulator

[Apple supports testing CloudKit mirroring in Simulator](https://developer.apple.com/documentation/coredata/mirroring-a-core-data-store-with-cloudkit). Establish that Where actually syncs before interpreting results.

1. Check `./simulator --list`. Select two unused models with the same runtime via [the checkout's Simulator helper](../../simulator), for example `./simulator --device 'iPhone 17 Pro' --os 27.2`. Confirm distinct, disposable UDIDs. Avoid shared or existing personal installations.
2. Use the standalone Where Development app. [Hosted tests run in memory and ordinary local builds default to local storage](../../Where/Where/Sources/WhereBuildEnvironment.swift#L22-L41). The [device installer](../../Where/install#L134-L152) targets physical iOS. There is no equivalent Simulator installer in this checkout. Regenerate with `./ide --no-open`. Establish and record a repeatable Simulator build with inherited Debug conditions plus [`WHERE_CLOUDKIT_VALIDATION`](../../Where/Where/Sources/WhereBuildEnvironment.swift#L106-L110) at build time. Install by UDID and verify the signed app targets [Development CloudKit](../../Where/Where/Sources/RegularApplicationRuntime.swift#L146-L160) and `iCloud.com.stuff.where` before first launch.
3. Before first launch, [sign both simulators into the same dedicated test account and enable iCloud Drive](https://developer.apple.com/documentation/cloudkit/enabling-cloudkit-in-your-app). For an empty account, capture [first recorder enrollment](#how-does-the-first-recorder-start) before adding data. Today's [coordinator](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L239-L281) treats a missing control record as v1. A consenting recorder with Always permission must publish v6 before a viewer can enter. If enrollment fails, report that separately from sync failure. Never bypass that check to admit a viewer.
4. Write a uniquely tagged synthetic day on one installation and verify the imported values on the other. Repeat in reverse. A successful control-record fetch, local save or quiet log cannot prove history synced. If build setup, sign-in or this control fails, record the gap and leave live checks pending.
5. Run the same-account cases in both experiments, including conflicting changes and publication order. For the fresh reader, preserve the evidence from both clients and restart one disposable installation with a clean local store and no prior receipt, keeping the account's remote records. Then switch accounts A → B → A and repeat the delivery control within each account. Record actual import order and account ownership independently. If a delivery order or disconnection cannot be forced, report it as unobserved. Keep injected cases in stage 1.

### Stage 3 — Confirm the remaining device behavior

Review the first two reports before arranging hardware. For viable candidates, verify cold launch in airplane mode, reboot and first unlock, background recording wakes, and switching accounts while Where is terminated. Compare identity lookup with account status, marker visibility, pending edits and any purge. Repeat the two-phone conflict and publication checks needed for adoption. Inspect both accounts independently after reconnection using tagged controls.

Follow [device setup](../../Where/Guidance/installation.md) on test hardware. Check `./Where/install --help` and `./Where/install --dry-run --cloudkit --device <name>` before `./Where/install --cloudkit --device <name>`. Record OS, SDK, build revision and environment for each live run.

### Bounds and stopping conditions

Budget one pass at two finite bounds per model and one repeat after fixing a mapping or reducing irrelevant state. Limit live work to two simulators, two test phones, two disposable accounts total and two runs per scenario per live stage. Use synthetic data in Development only. Keep sanitized results and reusable fixtures. Remove temporary probes and test data. No personal history, production changes or destructive cleanup of the old zone.

A supported rejection ends testing for that candidate. After exhausting the bounds an inconclusive result can finish the investigation, but cannot unblock the dependent design. Missing equipment or credentials leave the affected checks pending. Preserve earlier evidence and resume at the first missing check. Simulator results alone cannot settle physical behavior for [Q-04](README.md#q-04) or [Q-06](README.md#q-06).

## Experiment A — Local access and handoff

[WhereBootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift#L297-L317) can observe an import before a mirrored opening returns. [The store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L505-L523) uses the same App Group for local and mirrored configurations. Hiding UI or choosing a different enum case does not create an isolated copy. [Apple documents disabling automatic sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices), without establishing that switching configurations around this particular store is lossless.

1. Trace every path that can open or retain a store. Include a foreground return, a headless location wake, the share extension, pending onboarding/import recovery, widget file publication and a previously queued export. Start with [launch ownership](../../Where/Guidance/launch.md) and [the runtime](../../Where/Where/Sources/RegularApplicationRuntime.swift). Name the first point where a transfer is possible, including work the system can continue after cancellation.
2. Compare two ways to protect an edit when the phone verifies account A and switches to B before transfer. [Sign-out can clear unsynced mirrored data](https://developer.apple.com/forums/thread/811294). Reject either design if the edit disappears or reaches B. If both fail, report the sequence before choosing another architecture.
   - **One store.** Open with mirroring disabled. Retire the previous owner before changing mode. Verify that opening the mirror after a match cannot attach A's store to B.
   - **Separate local store for each account.** Explicitly transfer validated changes after a match. Verify the destination stays bound to A through replay, conflict handling and deletion.
3. Exercise the following orderings with scripted identity results and held completions. Extend the existing [launch harness](../../Where/WhereUI/Tests/Support/CompatibilityLaunchSupport.swift) and [Core transport fake](../../Where/WhereCore/Tests/Support/DataCompatibilityTestSupport.swift) with an independently failing or stalled identity lookup. A failed version fetch exercises a different branch.
4. Use temporary on-disk stores as in [StoreRemoteChangeSourceTests](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift). Commit a future row through a second context during opening, immediately before a read returns, across the final history check and save, and before process death without observer delivery. Force an expired checkpoint and a later sibling save. Observe data and emitted publications before any notification. Identify cases where the current context cannot isolate a read or prevent a stale write. A failing trace must change the proposed access method or block it.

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

Start with a compatible day at the same record ID on two installations sharing an account. The two phones in this example are represented by simulated clients in stage 1 and by Simulator instances in stage 2. Disconnect both. Phone 1, which understands through v6, edits it or deletes it. Phone 2 writes a v7-only value and raises the minimum on that record. Each local check could correctly pass. The risk appears later when the changes meet.

Both prepared Simulator builds support through v6. The live incompatible-edit case requires a synthetic v7 writer in the isolated Development test environment. A conflict between two ordinary v6 edits cannot settle it.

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

Model two fictional accounts and requirements 6 and 7. Vary one then two overlapping attempts for the handoff experiment and two then three installations for the publication experiment, including a fresh reader. For the disconnected edit, vary the delivery order and include a broken unconditional replacement that must falsify `NewerPayloadSurvives` in the publication model. Model physical commits, observation, cursor persistence, permission changes, process death, cancellation, handoff, retry and late completion separately. Distinguish the locally observed maximum from what has been committed remotely. A disconnected established reader can only enforce received evidence. New or restored readers need a justified starting point.

Check types, deadlocks and reachability of admission, failure, late delivery and recovery. Assume progress only of explicitly scheduled local steps. No fairness for network responses. Inspect each expected counterexample and translate credible ones into deterministic Swift tests, using barriers rather than sleeps. Revisit [StorePerformSerialization](../../Where/Specifications/StorePerformSerialization/README.md) if the candidate changes transaction isolation.

## Acceptance and recovery

- **R-01, R-03, R-04** · Run `./test --only WhereCoreTests/StoreRemoteChangeSourceTests --only WhereCoreTests/CloudKitImportReadinessTests --only WhereUITests/WhereCompatibilityModelTests --only WhereTests/WhereRuntimeActivityTests` from root. Record actual schedule coverage. In the later stages report Simulator and hardware observations separately, including any difference from a simulated transfer.
- **R-06** · Run `./test --only WhereCoreTests/DataCompatibilityCoordinatorTests --only WhereCoreTests/DeviceRecordingControllerTests`. Retain a trace per publication candidate and report exactly which observable authorizations, version and attribution each preserves or violates.
- **R-03, R-04, R-06** · Confirm discovery with `./tla-check --list`, then run the three commands above. Record bounds, tool versions, counts, assumptions, reachability, verdict per candidate and references to regressions. Unexpected deadlock, timeout or unexercised transitions give no positive result.
- **X-01–04** · Review [exclusions](README.md#not-required-and-explicitly-avoided) against the final diff. Stop a leaking test, isolate the fixtures, preserve a sanitized failure sequence and restart with fresh synthetic IDs. Do not carry over a prior passing result after a mapping change.

## Automated findings

**Do not relax launch checks or retire the zone.** A v6 delete erased a v7 edit on disk after the final history comparison. In separate experiments, a failed receipt write restored access after restart and a partial list of device versions admitted an incompatible fresh reader. The first two used Where's actual storage or receipt paths. The partial publication set and all transfers were injected. No cloud behavior follows from these tests alone.

### A. Access and account changes

- [Cold launch](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift) and [identity, transfer and recovery](../../Where/WhereCore/Tests/OfflineHandoffTests.swift). With identity suspended, today's foreground and recording launches both waited before any version fetch or store open. Unavailable identity blocked the verified receipt. A matching ID followed by an unavailable version could open. A late A result could neither replace B nor revive A's old grant. An isolated candidate store allowed a day edit and simulated recording while lookup waited.
- A move to B on either side of the A lookup redirected an unbound simulated transfer. A purge lost its only mirrored copy. Binding the destination through commit protected A. On return to A, simple replay overwrote a subsequent correction. A stable edit ID saved atomically with its effect preserved the correction. The test uses a temporary import receipt as a substitute for service-side deduplication. This establishes no real network delivery guarantee.
- Recreate consumers with B and the same initial generation. A shared outbox replayed A's GPS fix into B. Recovery cleared A's pending backup marker on seeing no receipt in B. Separate queues preserved both until A returned. Bind the outbox, recovery markers and pending edits to the account and physical store before opening or clearing them.
- Simulate a failed receipt write after a switch, restriction or higher minimum. The live coordinator withdrew access, yet a share could still save and an offline restart identifying A could still open. Successful withdrawal stopped both. Process death before the write has the same stale evidence in the model. Require durable withdrawal or independent revalidation before trusting another process or launch.
- Two installers racing to establish a marker elected one value using simulated conditional creation and readback. A marker can expose a duplicate, missing or foreign copy under an otherwise matching receipt. A cached match adds no proof of the current account. The extra discrepancy and purge timing still need observation. Keep [Q-06](README.md#q-06) open.
- [Two containers on one temporary store](../../Where/WhereCore/Tests/StoreRemoteChangeSourceTests.swift). A future row committed during observer setup was rejected before consuming any change event. A commit during a snapshot invalidated the result. Saving the history head at scan completion skipped an unseen commit. Keeping the inspected prefix found it. After deleting history, a sibling save and reopening without a notification, checking the rows still detected v7. Rebuild locally if continuity is lost.

**Where the save fails** in `commitAfterHistoryCheck`. Both executions below use the same stale v6 replacement and a competing v7 edit. The last row is a real on-disk counterexample on the iOS 27.2 Simulator. The first is the comparison used to explain the timing.

| Competing save | Final history check | v6 deletion | Row after reopening |
| --- | --- | --- | --- |
| Before the check (illustrative) | Detects a change | Rejected | v7 |
| Inside SwiftData's synchronous `willSave` callback (observed) | Already passed | Committed | **Missing** |

The test first failed the preservation assertion. It now keeps that assertion as a Swift Testing known issue, with injection and the save outside its scope. This is a release blocker. The actor serializes its own writers only. A separate writer can commit between the last comparison and the effect. The conditional model needs a storage guarantee that this implementation does not provide.

### B. Publications and disconnected edits

[Publication probes](../../Where/WhereCore/Tests/CompatibilityPublicationTests.swift) use the current coordinator plus scripted service states, synthetic records and proposed policies.

- The same visible 6 admitted a fresh reader with and without a delayed 7. Removing the only v7 check-in or applying a stale whole-profile rename lowered the visible maximum. Require immutable evidence plus a complete first read at a defined service instant. Only name a unique, permitted author for the same account and winning version. Preserve anonymous legacy floors.
- A hypothetical change in reset meaning was readable by v6 when an unmarked reset arrived first. A v7 minimum on the reset blocked it. Delivery of the publication first blocked at admission. An upgraded viewer's exact receipt check currently fails. A separate verified local floor allowed a v6 edit without certifying a v7 account upgrade.
- A restricted enrollment candidate checked registration, removal, consent and permission after assuming authoritative empty history. Retrying a lost response read back v6 without a second advance. The model varies interruption points. Swift exercises selected retries. A sampled Always response could outlive revocation both before dispatch and in flight. Dispatch eligibility cannot ensure permission or registration survives to commit.
- Tested both reconnection orders for edits and deletions. Only the order in which v6 arrived last destroyed v7. Immutable simulated revisions retained the v7 value, requirement and concurrent deletion evidence on both peers and a fresh reader. A mixed v7 payload and v6 minimum passed the local check and lost an unknown region on decode. The reverse split blocked reading but lost the newer value. Require atomic payload and minimum, with conditional reconciliation or retained concurrent revisions. Actual CloudKit resolution is unobserved.

### Reproduction and limits

On December 18 against proposal `aff98d4b1`, `./tla-check --list` discovered all six compatibility models. The three baseline commands above reproduced **68** outcomes (22 Lockout, 15 Refresh, 31 Publication). The companion commands below matched **54** additional expectations including negative controls and reachability witnesses. PlusCal 1.11, TLC 2.19 from tla2tools 1.7.4, Temurin 21.0.8. Each linked report records the bounds, exact source mapping, state counts and inspected traces. The positive results depend on explicit service assumptions and do not establish progress of a stalled network request.

| Command | Bounds | Results |
| --- | --- | --- |
| [`./tla-check CompatibilityHandoff`](../../Where/Specifications/CompatibilityHandoff/README.md) | One or two attempts, two accounts | 18. A live mirror, replay without deduplication and receipt-only recovery each have counterexamples. |
| [`./tla-check CompatibilityCheckpoint`](../../Where/Specifications/CompatibilityCheckpoint/README.md) | One or two physical commits | 8. Only acknowledge the inspected prefix. An adjacent comparison cannot protect a later effect. |
| [`./tla-check CompatibilityPublicationEvidence`](../../Where/Specifications/CompatibilityPublicationEvidence/README.md) | Two or three installations, versions 6 and 7 | 28. A complete first read, marked effects and protected revisions survive separately under the modeled assumptions. |

The full rerun `./test --no-generate --only WhereCoreTests --only WhereUITests/WhereCompatibilityModelTests --only WhereTests/WhereRuntimeActivityTests` includes the requested suites, the two new Core suites and the expanded UI suite. Both integration runs reported the same Swift Testing totals of **1,054 Core, 26 UI and 8 runtime tests**, with the one known preservation failure above. The progress wrapper counted 1,086 then 1,083. These totals use the framework's per-bundle reports. After [awaiting observer teardown](https://github.com/kyleve/Stuff/commit/ebdf79494c0166b60a5634cf02a0363ee1cafff1), the second run had no SQLite file removal warnings. [The Swift probes](https://github.com/kyleve/Stuff/commit/e37eb31610f6036009a2b22aaae180e36be884db) exercise [01's transaction implementation](https://github.com/kyleve/Stuff/commit/d85cb1241805e7e2dfcadcf45f545f94d472c21a). Rechecked the original source correspondence against that implementation. The exclusive writer still serializes local transactions, the last history check and commit are still separate, and the launch, authority and sync protocols are unchanged. Independent review checked the [model results](https://github.com/kyleve/Stuff/commit/2ce837103397672b8090af3eb5b05c2e1d82e7c6) and prompted explicit checks for duplicate replay after another edit, import during observer setup, and the distinction between authorization at dispatch and at commit.

## Simulator preparation

December 18, 2026 · Xcode 27.2 (27B52), iOS Simulator SDK and runtime 27.2. After checking `./simulator --list`, created two unused checkout-owned installations. The installed test build identifies `56aac2094f6a` with local changes including the store implementation subsequently committed as `d85cb1241`. The final branch also includes a small refactor of region author validation and test cleanup. Rebuild from the delivery revision before live testing. It has **never launched**. Both Simulators were shut down without erasing them. Use the same checkout and models to resume. Use these commands from the repository root to build again.

```sh
./ide --no-open
a=$(./simulator --device 'iPhone 17 Pro' --os 27.2)
b=$(./simulator --device 'iPhone 17 Pro Max' --os 27.2)
test -n "$a" && test -n "$b" && test "$a" != "$b" || exit 1
derived=$(mktemp -d)
mise exec -- xcodebuild build -workspace StuffApps.xcworkspace \
  -scheme 'Where Development' -configuration Debug \
  -destination "platform=iOS Simulator,id=$a" -derivedDataPath "$derived" \
  'SWIFT_ACTIVE_COMPILATION_CONDITIONS=$(inherited) WHERE_CLOUDKIT_VALIDATION'
app="$derived/Build/Products/Debug-iphonesimulator/Where.app"
codesign --verify --deep --strict "$app"
xcrun vtool -show-build "$app/Where"
```

The standalone build contained `DEBUG`, `WHERE_DEVELOPMENT` and `WHERE_CLOUDKIT_VALIDATION`. Confirmed bundle `com.stuff.where.development`, audience `development` and matching development App Group. The signed Simulator executable's `__TEXT,__entitlements` section contained CloudKit and only `iCloud.com.stuff.where`. It omitted an explicit container environment. [Apple limits Simulator to Development](https://developer.apple.com/documentation/cloudkit/ckcontainer) and the executable's build platform was `IOSSIMULATOR`. Do not apply this inference to a device build. Installed using `xcrun simctl install "$a" "$app"` and repeated for `$b`. Used `simctl get_app_container`, `cmp` and `codesign --verify --deep --strict` to verify both installed executables.

**No live result.** No sign-in, first recorder enrollment, cloud write, tagged transfer, account change, process restart under sync, physical device test or zone operation occurred. The simulator build establishes configuration only.

## Progress and resume point

[US-01–04 and requirements](README.md#requirements) · December 18 decisions [Q-01](README.md#q-01) and [Q-02](README.md#q-02) set the cases. The methods and bounds are proposals.

- [x] Stage 1 · Record both experiments' automated results, failing controls and surviving designs.
- [ ] Stage 2 · Verify real Simulator transfers and record observed cases and limitations.
- [ ] Stage 3 · Review the gaps, run targeted device checks and reconcile [Q-04](README.md#q-04) and [Q-06](README.md#q-06).
- [x] Reconcile [03](03-offline-launch.md) and [04](04-device-publication.md), review and publish the findings.

**Paused December 18 at the owner's request.** Stage 2 awaits a dedicated iCloud test account. When the owner resumes the experiment, refresh the validation build as above and continue at [step 3](#stage-2--verify-real-sync-in-simulator) on the two prepared installations. The owner signs in directly on both Simulators and enables iCloud Drive. Verify first recorder enrollment before opening a viewer, then confirm synthetic data in both directions before interpreting any other live result. A second dedicated account is needed only for switch tests. Keep [production launch in 03a](03a-production-handoff.md) and [cutover in 04](04-device-publication.md) on hold and review the gaps before arranging hardware. [03's isolated tests](03-offline-launch.md) can proceed independently on request. [PR #738](https://github.com/kyleve/Stuff/pull/738) carries the implementation and evidence.
