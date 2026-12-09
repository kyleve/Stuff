# Using Where on two phones and testing sync failures

**Fix fresh onboarding before connecting a second phone to personal history.** Today, only phone A has Where. Suppose its primary regions are New York and Ontario, with custom colors. When you install Where on phone B, the region picker starts empty. You select New York to finish setup.

If both saved regions have arrived by the time you finish setup, B can overwrite the appearance of New York and delete Ontario. Those edits can then sync back to A. Turning off Automatic Recording on B only affects GPS collection. It leaves the region write in place. We verified the write path in source. Propagation still needs a signed device trial. [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Region draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) · [Store writes](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

The [onboarding plan](https://github.com/kyleve/Stuff/pull/627) addresses this specific failure. The [unit-test fuzzer](https://linear.app/kve/issue/STU-355) proposed here will look for others. It will make edits on two isolated copies of Where’s store, vary when each copy receives the other’s changes, and print a sequence a developer can turn into a regression test. [How the fuzzer works](#design-and-execution-order)

## What to resolve before syncing

### Opening Where on the second phone

**Protect the saved choices.** B should wait until Where can verify an import for its own store and read the saved regions. A successful read of an empty list is a valid starting point for the first installation. A timeout or failed read needs Retry. Test both pending and completed imports through onboarding. Once B shows the regular picker, accepting the saved choices should write zero region records. This is the High-priority issue that directly blocks a fresh install against personal history. [STU-356](https://linear.app/kve/issue/STU-356)

**Verify which store finished importing.** Today the device discovery code accepts any successful import notification in the process. Where normally mirrors one store and Periscope disables mirroring. A late completion from a previous store can still make B suggest a recording configuration before it knows about A.

Phase 00 of the onboarding plan checks store identity and a relaunch when the account has been idle. Exercise a foreign completion, a timeout and a genuine completion. Confirm A appears on B and explicitly choose whether B records. The immediate risk in discovery is a misleading device list or recommendation. The region write above explains how setup can also change persisted data. [STU-183](https://linear.app/kve/issue/STU-183) · [Import observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Discovery](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift)

### What the merged attribution work gives us

A can record a GPS visit and B can correct it later. Main now stores both identities. It also records authors for manual days, assertions, evidence, dismissals, stays, Home and saved regions. One profile per installation holds its current nickname and hardware model when known. Both phones need compatible builds and input with enough information to identify the original author. [Authorship in backup v11](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents)

The stack included a synthetic v9-to-v11 archive load through the production reader and a 3,134-test iOS unit run. That gives the fuzzer real authorship fields to check. The signed trial below still needs to establish what arrives on each phone. STU-337 was In Review at the time of the assessment. [STU-337](https://linear.app/kve/issue/STU-337) · [Stack verification](../2026-11-20-where-device-attribution/03-action-attribution.md#execution-evidence) · [Plan](https://github.com/kyleve/Stuff/pull/547) · [GPS and corrections](https://github.com/kyleve/Stuff/pull/573) · [Device names](https://github.com/kyleve/Stuff/pull/575) · [Saved actions](https://github.com/kyleve/Stuff/pull/577)

### Which later operations need their own checks?

The first trial can keep the existing region list and use the same data model and region catalog on both phones. The following risks matter as the trial expands.

- **Removing a primary region.** Deselecting Ontario can move its historical GPS visits to Other on both phones even though the raw observations survive. Verify that deselection preserves recognition before trying it with personal data. [STU-189](https://linear.app/kve/issue/STU-189)
- **Recovering unsaved GPS visits.** An offline phone can often save locally. Also test a local write failure and restart. The retry queue can evict visits when full, and the recorder needs a fallback when it cannot persist pending work. [STU-190](https://linear.app/kve/issue/STU-190) · [STU-231](https://linear.app/kve/issue/STU-231)
- **Editing from both phones.** Check that adding or editing a manual day preserves the other phone’s regions and notes. When updating a planned stay, keep compatible edits to other fields. Removing a manual entry in Logged Days should leave GPS corrections intact until Restore to GPS. [STU-357](https://linear.app/kve/issue/STU-357) · [STU-359](https://linear.app/kve/issue/STU-359) · [STU-360](https://linear.app/kve/issue/STU-360)
- **Merging a backup.** Before using a personal archive, verify that omission of a region leaves the phone’s record intact. If the archive and the phone explicitly disagree about a manual day, keep the phone’s choice and flag the conflict in the summary. The four editing and backup issues were unprioritized in the December 2 review. Their product acceptance tests belong to the shared-edit plan. [STU-358](https://linear.app/kve/issue/STU-358) · [STU-349](https://linear.app/kve/issue/STU-349) · [Shared edits](https://github.com/kyleve/Stuff/pull/627)
- **Introducing new regions or versions.** Install a reader that tolerates the new region on both devices before either writes it. The current compatibility check applies to the whole store. Revisit per-record versioning and repair (STU-206 through STU-209) when a specific case needs finer control. That proposal would also need a warning if an older phone hides days it can no longer read (STU-210). [STU-349](https://linear.app/kve/issue/STU-349) · [Versioning proposal](https://linear.app/kve/issue/STU-206) · [Warning design](https://linear.app/kve/issue/STU-210)

### The ten High-priority issues open at intake

The November 29 review started with 352 Stuff issues and added STU-355 and STU-356. The December 2 query across all assignees and archived issues found 358 issues in total. Of the 182 open issues, 0 were Urgent, 11 High, 63 Medium, 75 Low and 33 unprioritized. High corresponds to the former P0. STU-356 accounts for one of the eleven. The other ten affect how we interpret the trial or improve diagnostics. [Backlog policy](../../BACKLOG.md)

| Issues | What to do during the trial |
| --- | --- |
| [STU-178](https://linear.app/kve/issue/STU-178), [STU-179](https://linear.app/kve/issue/STU-179) | Check stored history and reports directly. A local write can leave the daily notification stale and its regression test is missing. Remote imports already refresh derived data. Check picker freshness separately under [STU-188](https://linear.app/kve/issue/STU-188) (Medium). |
| [STU-180](https://linear.app/kve/issue/STU-180) | Measure GPS writes and launches on a real phone for battery and workload comparisons. Keep the current movement threshold for the trial. |
| [STU-133](https://linear.app/kve/issue/STU-133) | Bumper misses some implicit calendar uses. Fix the calendar and time zone in tests and compare saved logical days before investigating display differences. [Related display issue](https://linear.app/kve/issue/STU-187) |
| [STU-32](https://linear.app/kve/issue/STU-32), [33](https://linear.app/kve/issue/STU-33), [34](https://linear.app/kve/issue/STU-34), [35](https://linear.app/kve/issue/STU-35), [36](https://linear.app/kve/issue/STU-36), [37](https://linear.app/kve/issue/STU-37) | These six Periscope issues cover spans, component boundaries, scope and context ownership, and startup or relaunch diagnostics. The trial can proceed independently of that work. |

### Two-phone acceptance

Apple schedules imports and exports through system services after the local save. Only a signed trial can show how that plays out on the two devices. Record the revision, starting state, order of actions and observations on each phone. A timed-out import is inconclusive. [Device guide](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) · [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer)

#### Protect phone A’s history

Before exporting, let the old build save every pending GPS fix. The ZIP omits the queue, so a visit still waiting there would be missing after a restore. Keep the original ZIP and A’s installation identity. The upgrader can use that identity to fill in missing authors when all the history came from A.

Work on a copy. The current build uses [account model v6](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and reads [backup v12](../../Where/WhereCore/BACKUP_FORMAT.md#version-12-contents). Upgrade the copy if it predates v12 or contains the [prototype device-name event table](../../Where/WhereCore/BACKUP_FORMAT.md#version-10-contents). Load the copy through the production reader into an isolated store. Check the records, evidence bytes and authors before changing A.

Upgrading the ZIP leaves the live store untouched. If A’s records already have the required authors and use the current layout, keep the store in place. If the live records need conversion, follow the [recovery procedure](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery) while A is still local-only. Use **Replace** during onboarding to restore the verified copy and retire the incomplete history. Check the restored records before enabling iCloud.

#### Run the destructive cases on disposable data

Use a separate disposable iCloud account for the first trial, shared by both test installations. Verify what that account contains before connecting either device. Reset and backup Replace start a new generation, the set of records Where considers current across the account. Even an experiment with one synthetic row can hide other history in that account. The Development App Group only isolates local storage.

Install the same signed revision on both devices using the Development CloudKit environment. Development already offers per-build opt-in with `./Where/install --cloudkit --device <device>`. Check the installed revision, account, container, App Group and data version before allowing writes. [Build selection](../../Where/Where/Sources/WhereBuildEnvironment.swift)

A recorder with local consent On and Always permission can publish the account’s required version when the control record is missing or older. A viewer can use a matching version. For example, a v5 reader that sees v6 must update because it could drop a newly supported country such as France. Exercise version propagation, incompatible builds, account changes, offline relaunch and entry with and without a foreground UI. Verify the share extension, intents and widgets respect lockout. [STU-333](https://linear.app/kve/issue/STU-333) · [STU-334](https://linear.app/kve/issue/STU-334) · [Device acceptance](../../Where/Where/README.md#cloudkit-rollout-and-device-validation)

#### Walk through setup and everyday edits

Practice these steps on disposable data before the nondestructive personal trial. Only A has Where today. Use synthetic fixtures for two devices that already have overlapping days and different region settings.

1. Switch A from local-only storage and check that its original records survive. Start B fresh. Verify Retry after a failed read or import timeout. On success, check the picker shows A’s choices, order and appearance. Try an empty account too. Continue unchanged and verify zero region writes. Then change one field while an unrelated region arrives and check that both survive.
2. Make a known change in each direction. Disconnect B, edit independently, reconnect and relaunch. Check both original edits, both device profiles, region order and appearance, and each phone’s own recording consent.
3. With recording off on B, correct a GPS sample that A recorded. Once both phones show the correction, export a backup from each. The screen does not identify the editor. In **both** exports, find the same sample and correction. Check that the sample’s `recordingDeviceID` identifies A and the correction’s `changedByDeviceID` identifies B. [GPS and correction fields](../../Where/WhereCore/BACKUP_FORMAT.md#version-9-contents)
4. On disposable data, try the conflicting same-day edits described below.

If history disappears, Where ignores a device removal cutoff, or a blocked installation exposes history, pause writes on both phones. Save the sequence and retain the original backups before attempting recovery.

## Design and execution order

Imagine A records a GPS visit on Friday while B logs Saturday manually. During the disconnection each phone should see its own edit. Once the edits arrive, both reports should include Friday and Saturday. If both reports lose Friday, a test that checks only whether the phones agree would pass.

The fuzzer therefore tracks what each phone should see from the actions the test requested and the deliveries that succeeded. A **trace** is the ordered list of those actions and deliveries. A **seed** is a number that lets the generator choose the same order again. Saving the trace itself lets us replay a failure even after the generator changes.

```mermaid
sequenceDiagram
    participant A as Phone A test store
    participant Q as Test delivery queue
    participant B as Phone B test store
    A->>Q: Commit GPS sample S
    B->>Q: Commit manual entry M for another day
    Note over A,B: A sees S and B sees M
    Q->>B: Save row S then wake observers
    Q->>A: Save row M then wake observers
    Note over A,B: Both edits must contribute to the final reports
```

Each test phone uses Where’s real writers, store and report code. The test controls the gap between a local commit and the arrival of rows in the other store. SwiftData delegates that part to the system on devices. The separate compatibility protocol already has test controls for its server and the receipt each phone saves after verification. [SwiftData sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) · [Where testing guidance](../../Where/Guidance/testing.md) · [Compatibility model](../../Where/Specifications/CompatibilityPublication/README.md)

1. [Replay edits between two stores](01-two-store-replay.md) is ready. Start with one GPS visit, then exercise offline edits and repeated deliveries. Keep independently created rows distinct even if both describe Friday. The existing simulated import merges entries by day and could hide a collision.
2. [Exercise failures and keep regressions](02-faults-and-regressions.md) is an outline. Use the first working trace and its measured runtime to decide how many more schedules fit in ordinary unit tests. Shorten a failing trace by hand into a named test first. Consider automatic reduction if that proves costly.

### What if the two phones disagree about Friday?

If both edit the same note or the same trip field offline, the later original UTC edit wins. Deliver the earlier edit last to make sure the result survives. Backup Merge has its own explicit rule for conflicting manual days.

A harder case is when each phone supplies a complete, incompatible account of where the user spent Friday. The store sorts manual rows by day alone. As the report processes each authoritative row, it replaces the day's regions. Two arrival orders could therefore produce different reports from the same saved rows. This is a hypothesis from reading the code. Run both orders and flag disagreement even while the intended winner remains open. [Manual-day reads](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Aggregation](../../Where/WhereCore/Sources/Days/DayAggregator.swift)

## User stories and requirements

| Story | Requirement | Where to verify it |
| --- | --- | --- |
| US-01 · Use two phones without losing history | R-01 · Assess every open P0 and lower priorities relevant to the transition. | [Readiness and device trial](#what-to-resolve-before-syncing) |
| US-02 · Find sync failures in unit tests | R-02 · Run real writes in two isolated stores and schedule imports separately. | [01](01-two-store-replay.md) |
| US-02 | R-03 · Check expected contents on each phone during disconnection and after delivery. | [01](01-two-store-replay.md) |
| US-02 | R-04 · Prove each rare failure occurred, check safety during interruption and verify recovery when delivery can finish. | [02](02-faults-and-regressions.md) |
| US-03 · Keep a test for each defect | R-05 · Replay concrete actions independently of the generator. Shorten the failing case and prove it passes after the fix. | [01 · Trace](01-two-store-replay.md), [02 · Regression](02-faults-and-regressions.md) |
| US-03 | R-06 · Run a small fixed suite by default and allow larger repeatable runs on demand. | [02](02-faults-and-regressions.md) |

**Scope**

- X-01 covers the assessment and proposed unit tests. Installing builds, changing Development defaults, deploying a schema and fixing individual product issues require separate work.
- X-02 models delivery where Where can observe persisted changes. Keep test controls in test sources and exercise notification classification in the existing local history tests.
- X-03 requires synthetic data throughout fixtures and failure output. Keep personal archives, account identifiers and location traces out of the test suite.

## Questions and decisions

- **Q-01 · Closed.** The November 29 request covers backlog assessment and planning. The existing Development opt-in and unit-test infrastructure support R-01 through R-06 within X-01 through X-03.
- **Q-02 · Closed.** On November 29 the owner confirmed that A alone holds the starting history. The owner later chose to show the prefilled picker on B after a successful import and read. This supersedes skipping the picker.
- **Q-03 · Deferred.** If the whole-day example above diverges, keep the trace, file the finding and ask how to select and audit the winner. Both phases can detect disagreement now. A confirmed failure blocks the dependent step until the required regression passes with the agreed policy. [Phase 02](02-faults-and-regressions.md)
- **Q-04 · Closed.** On December 2 the owner chose the later original UTC edit for conflicting notes and individual stay fields. Keep the winning author and preserve compatible edits to different fields. Both phones must resolve exact ties identically. Using the existing revision-ID convention is a proposal. [Shared-edit decisions](https://github.com/kyleve/Stuff/pull/627)

## Plan review and handoff

The November 29 review added creation, editing and deletion of the same row, a check immediately after backup Replace that device removal survives, and a disposable account for destructive trials.

On December 2 we reviewed the landed authorship fields and both phases against the revised planning guidance. Existing tests can cover a single writer, notification or compatibility failure. Two stores are necessary when the result depends on the order of commits on different phones. Use a short list of Swift actions and vary the delivery order. Keep the actual v11 author IDs and the values that Where shows users in the assertions. In response to the owner’s December 2 readability review, the revised phases follow one edit through both stores and group failure cases by the question each answers. [Reviewed main revision `f6c144165`](https://github.com/kyleve/Stuff/commit/f6c1441650230ff19984891828453a328d26af58) · [Planning guidance](https://github.com/kyleve/Stuff/pull/635)

## Planning checkpoint

On December 9, 2026 we revised the [two-phone trial](#two-phone-acceptance) at the owner’s request. It now covers pending GPS fixes, when A needs a restore and how to verify both authors. The [new country support](../2026-12-04-europe/02-country-support.md) changed the account and archive versions. The backlog counts above still describe the December 2 assessment.

The fuzzer and installation await a separate request. Begin [phase 01](01-two-store-replay.md#resume-point-and-outcome) with one A-to-B sample. Use its replay and simulator timing to [refine phase 02](02-faults-and-regressions.md#recovery-decisions-and-execution). Actual runtime, defects and physical delivery remain to be measured. [STU-355 · Fuzzer](https://linear.app/kve/issue/STU-355) · [STU-356 · Fresh onboarding](https://linear.app/kve/issue/STU-356)
