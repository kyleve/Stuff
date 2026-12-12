# Roll out iCloud sync to a second phone

**Fix fresh onboarding before connecting a second phone to personal history.** Today, only phone A has Where. Suppose its primary regions are New York and Ontario, with custom colors. When you install Where on phone B, the region picker starts empty. You select New York to finish setup.

If both saved regions have arrived by the time you finish setup, B can overwrite the appearance of New York and delete Ontario. Those edits can then sync back to A. Turning off Automatic Recording on B only affects GPS collection. It leaves the region write in place. We verified the write path in source. Propagation still needs a signed device trial. [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Region draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) · [Store writes](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift)

The first decision is whether a signed Development build is safe to use with personal history. We can make that decision on two phones before building the fuzzer. Keep the focused tests for each onboarding fix with that change. The [trial checklist](01-two-phone-trial.md) explains what to verify on disposable data and when to stop.

## What needs to land first?

The [onboarding and shared edits plan](https://github.com/kyleve/Stuff/pull/627) owns the product changes. Before B joins the personal account, verify its first three phases on the build being tested.

| Phase | Evidence needed before connecting B |
| --- | --- |
| 00 · Identify the import | B can identify an import for its own store, even when setup resumes and A makes no new edits. |
| 01 · Open and save the picker | B shows the saved choices. Finishing unchanged writes no regions. Saving one edit preserves unrelated changes from A. |
| 02 · Retain deselected regions | On disposable data, removing Ontario from the primary list preserves both past and future GPS visits there. [STU-189](https://linear.app/kve/issue/STU-189) |

Today, deselecting Ontario can move its historical GPS visits to Other on both phones even though the raw observations survive. That’s why the rehearsal must exercise removal even if the first personal trial leaves the picker unchanged.

Phases 03–06 cover actions we can leave out of the first personal trial. For example, if setup will use Backup Merge, check phase 04 before importing the archive. We can run the signed trial before the [unit-test fuzzer](https://github.com/kyleve/Stuff/pull/626) is available.

## What to resolve before syncing

### Opening Where on the second phone

**Protect the saved choices.** B should wait until Where can verify an import for its own store and read the saved regions. A successful read of an empty list is a valid starting point for the first installation. A timeout or failed read needs Retry. Test both pending and completed imports through onboarding. Once B shows the regular picker, accepting the saved choices should write zero region records. This is the High-priority issue that directly blocks a fresh install against personal history. [STU-356](https://linear.app/kve/issue/STU-356)

**Verify which store finished importing.** Today the device discovery code accepts any successful import notification in the process. Where normally mirrors one store and Periscope disables mirroring. A late completion from a previous store can still make B suggest a recording configuration before it knows about A.

Phase 00 of the onboarding plan checks store identity and a relaunch when the account has been idle. Exercise a foreign completion, a timeout and a genuine completion. Confirm A appears on B and explicitly choose whether B records. The immediate risk in discovery is a misleading device list or recommendation. The region write above explains how setup can also change persisted data. [STU-183](https://linear.app/kve/issue/STU-183) · [Import observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Discovery](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift)

### What the merged attribution work gives us

A can record a GPS visit and B can correct it later. Main now stores both identities. It also records authors for manual days, assertions, evidence, dismissals, stays, Home and saved regions. One profile per installation holds its current nickname and hardware model when known. Both phones need compatible builds and input with enough information to identify the original author. [Authorship in backup v11](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents)

The stack included a synthetic v9-to-v11 archive load through the production reader and a 3,134-test iOS unit run. Those checks established that Where could read the authors. The signed trial still needs to show that both phones receive them. STU-337 was In Review at the time of the assessment. [STU-337](https://linear.app/kve/issue/STU-337) · [Stack verification](../2026-11-20-where-device-attribution/03-action-attribution.md#execution-evidence) · [Plan](https://github.com/kyleve/Stuff/pull/547) · [GPS and corrections](https://github.com/kyleve/Stuff/pull/573) · [Device names](https://github.com/kyleve/Stuff/pull/575) · [Saved actions](https://github.com/kyleve/Stuff/pull/577)

### Which later operations need their own checks?

Use the same build and region catalog on both phones. During the first personal trial, leave the region list unchanged. Exercise these cases on disposable data before using each operation with personal history.

- **Recovering unsaved GPS visits.** An offline phone can often save locally. Also test a local write failure and restart. The retry queue can evict visits when full, and the recorder needs a fallback when it cannot persist pending work. [STU-190](https://linear.app/kve/issue/STU-190) · [STU-231](https://linear.app/kve/issue/STU-231)
- **Editing from both phones.** Check that adding or editing a manual day preserves the other phone’s regions and notes. When updating a planned stay, keep compatible edits to other fields. Removing a manual entry in Logged Days should leave GPS corrections intact until Restore to GPS. [STU-357](https://linear.app/kve/issue/STU-357) · [STU-359](https://linear.app/kve/issue/STU-359) · [STU-360](https://linear.app/kve/issue/STU-360)
- **Merging a backup.** Before using a personal archive, verify that omission of a region leaves the phone’s record intact. If the archive and the phone explicitly disagree about a manual day, keep the phone’s choice and flag the conflict in the summary. The four editing and backup issues were unprioritized in the December 2 review. Their product acceptance tests belong to the shared-edit plan. [STU-358](https://linear.app/kve/issue/STU-358) · [STU-349](https://linear.app/kve/issue/STU-349) · [Shared edits](https://github.com/kyleve/Stuff/pull/627)
- **Introducing new regions or versions.** Install a reader that tolerates the new region on both devices before either writes it. The current compatibility check applies to the whole store. Revisit per-record versioning and repair (STU-206 through STU-209) when a specific case needs finer control. That proposal would also need a warning if an older phone hides days it can no longer read (STU-210). [STU-349](https://linear.app/kve/issue/STU-349) · [Versioning proposal](https://linear.app/kve/issue/STU-206) · [Warning design](https://linear.app/kve/issue/STU-210)

### How the other ten High-priority issues affect the trial

The November 29 review started with 352 Stuff issues and added STU-355 and STU-356. The December 2 query across all assignees and archived issues found 358 issues in total. Of the 182 open issues, 0 were Urgent, 11 High, 63 Medium, 75 Low and 33 unprioritized. High corresponds to the former P0. STU-356 accounts for one of the eleven. The other ten affect how we interpret the trial or improve diagnostics. [Backlog policy](../../BACKLOG.md)

| Issues | What to do during the trial |
| --- | --- |
| [STU-178](https://linear.app/kve/issue/STU-178), [STU-179](https://linear.app/kve/issue/STU-179) | Check stored history and reports directly. A local write can leave the daily notification stale and its regression test is missing. Remote imports already refresh derived data. Check picker freshness separately under [STU-188](https://linear.app/kve/issue/STU-188) (Medium). |
| [STU-180](https://linear.app/kve/issue/STU-180) | Measure GPS writes and launches on a real phone for battery and workload comparisons. Keep the current movement threshold for the trial. |
| [STU-133](https://linear.app/kve/issue/STU-133) | Bumper misses some implicit calendar uses. Fix the calendar and time zone in tests and compare saved logical days before investigating display differences. [Related display issue](https://linear.app/kve/issue/STU-187) |
| [STU-32](https://linear.app/kve/issue/STU-32), [33](https://linear.app/kve/issue/STU-33), [34](https://linear.app/kve/issue/STU-34), [35](https://linear.app/kve/issue/STU-35), [36](https://linear.app/kve/issue/STU-36), [37](https://linear.app/kve/issue/STU-37) | These six Periscope issues cover spans, component boundaries, scope and context ownership, and startup or relaunch diagnostics. The trial can proceed independently of that work. |

## Scope and decisions

**US-01 · Use Where on two phones without losing history.** R-01 covers the review of open P0s and other risks relevant to the transition. The [signed trial](01-two-phone-trial.md) turns that assessment into checks for the candidate build. X-01 keeps installation, changes to Development defaults, schema deployment and product fixes outside this planning change.

- **Q-01 · Closed.** The November 29 request included both the assessment and proposed unit tests. On December 12 the owner asked to land the rollout plan first. The test design and its requirements continue in [#626](https://github.com/kyleve/Stuff/pull/626).
- **Q-02 · Closed.** On November 29 the owner confirmed that A alone has Where. The owner later chose to show the regular picker on B after a successful import and read, even when the selection is empty. This supersedes skipping the picker.

## Review and planning checkpoint

The November 29 review identified the need for a separate account for destructive trials. The December 2 assessment above records the backlog at that time. On December 9 we added the recovery and authorship checks and accounted for [new country support](../2026-12-04-europe/02-country-support.md).

On December 12, 2026 we separated the rollout from the fuzzer. An independent reader asked how to distinguish the test phones and detect a redundant write. The checklist now labels the installations and shows where to observe writes. Technical review against [main at `ae818ba58`](https://github.com/kyleve/Stuff/tree/ae818ba58b79040a61471dbb0498f6dec88b88a1) also identified the installer’s automatic launch and the risk of assuming a future build will still read v12. We checked the revised steps against the installer and restore paths. Signed validation remains outstanding.

The assessment is complete. The next step is [phase 00 of the onboarding plan](https://github.com/kyleve/Stuff/pull/627), followed by the [signed trial](01-two-phone-trial.md#progress-and-resume-point) as the fixes become available. Installation and personal sync await a separate request.
