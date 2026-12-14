# Bring one local Where history to two phones

All the history is on phone A. Phone B has none, and Where has never synced to this iCloud account. That gives us one source for the first upload. **Restore one verified backup on A, let A upload it, then set up B from iCloud.** B never imports the ZIP.

The [trial checklist](01-two-phone-trial.md) follows that order. The first milestone is seeing A’s history on both phones with the same saved regions, colors and ordering. Each phone still gets its own recording choice.

## What needs to land first?

Suppose the backup includes New York and Ontario. Previously, B started with an empty picker. If you chose New York and iCloud delivered both regions before Finish, B could delete Ontario on both phones, even with recording off. [Onboarding](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) now skips that picker when it finds saved choices. This keeps setup from passing an incomplete [region draft](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) to the [store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift).

Only two changes from the [onboarding plan](../2026-11-29-region-selection/README.md#before-connecting-b-to-personal-history) are needed for this route.

1. **00 · Wait for the right import.** B must match a successful import to its own open store and read the saved regions. A late event from another store cannot release that wait. Reopening setup must work even if A is idle. Offer Retry on timeout or a failed read. [STU-183](https://linear.app/kve/issue/STU-183) · [Import observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Device discovery](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift)
2. **01 · Leave saved regions alone.** When B finds saved choices, skip the picker and go straight to device setup. At Finish, confirm that the account, store and active history still match. Setup must write zero region records. [STU-356](https://linear.app/kve/issue/STU-356)

A successful read with no saved choices can still lead to the ordinary picker. If the backup had choices and B unexpectedly asks for them, leave the picker untouched. Check A’s upload and the account on B, then reopen setup. Recreating the list could overwrite choices still in transit.

Keep focused onboarding tests with these changes. The [sync fuzzer](https://github.com/kyleve/Stuff/pull/626) and [diagnostics](https://github.com/kyleve/Stuff/pull/637) can follow independently.

## What can wait?

Keep region settings unchanged on both phones during the first trial. The later phases of [the onboarding plan](../2026-11-29-region-selection/README.md#before-using-other-editing-paths-on-both-phones) cover actions we can leave out of this rollout. Exercise them with disposable data before relying on them.

- **Editing regions.** The full picker work (01a) must preserve unrelated changes from the other phone. Removing Ontario from the primary list (02) must keep past and future GPS visits recognizable as Ontario. Today those visits can move to Other. [STU-189](https://linear.app/kve/issue/STU-189)
- **Recovering unsaved GPS visits.** An offline phone can often save locally. Also test a local write failure and restart. The retry queue can evict visits when full, and the recorder needs a fallback when it cannot persist pending work. [STU-190](https://linear.app/kve/issue/STU-190) · [STU-231](https://linear.app/kve/issue/STU-231)
- **Editing from both phones.** Check that adding or editing a manual day preserves the other phone’s regions and notes. When updating a planned stay, keep compatible edits to other fields. Removing a manual entry in Logged Days should leave GPS corrections intact until Restore to GPS. [STU-357](https://linear.app/kve/issue/STU-357) · [STU-359](https://linear.app/kve/issue/STU-359) · [STU-360](https://linear.app/kve/issue/STU-360)
- **Merging a backup.** A fresh local restore uses Replace. Before using Merge, verify that omitting a region from the archive leaves the phone’s record intact. If the archive and the phone explicitly disagree about a manual day, keep the phone’s choice and flag the conflict in the summary. The four editing and backup issues were unprioritized in the December 2 review. Their product acceptance tests belong to the shared-edit plan. [STU-358](https://linear.app/kve/issue/STU-358) · [STU-349](https://linear.app/kve/issue/STU-349) · [Shared edits](../2026-11-29-region-selection/README.md#before-using-other-editing-paths-on-both-phones)
- **Introducing new regions or versions.** Install a reader that tolerates the new region on both devices before either writes it. The current compatibility check applies to the whole store. Revisit per-record versioning and repair (STU-206 through STU-209) when a specific case needs finer control. That proposal would also need a warning if an older phone hides days it can no longer read (STU-210). [STU-349](https://linear.app/kve/issue/STU-349) · [Versioning proposal](https://linear.app/kve/issue/STU-206) · [Warning design](https://linear.app/kve/issue/STU-210)

The broader device checks also remain useful on a disposable account. Before expanding the trial, check that an incompatible reader cannot open history through the app, widgets, share extension or intents. Repeat after account changes and offline relaunch. [Compatibility checks](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) · [STU-333](https://linear.app/kve/issue/STU-333) · [STU-334](https://linear.app/kve/issue/STU-334)

To check authorship across phones, correct a GPS sample from A on B with recording off. Compare both exports for the original recorder and the correction author. For offline edits to the same note, verify that the later original UTC edit and its author survive in both delivery orders. Record conflicting whole-day replacements separately until the winner is decided. [GPS and correction fields](../../Where/WhereCore/BACKUP_FORMAT.md#version-9-contents) · [Shared edits](../2026-11-29-region-selection/README.md#before-using-other-editing-paths-on-both-phones)

## What the December 2 backlog review found

The November 29 review started with 352 Stuff issues and added STU-355 and STU-356. The December 2 query across all assignees and archived issues found 358 issues in total. Of the 182 open issues, 0 were Urgent, 11 High, 63 Medium, 75 Low and 33 unprioritized. High corresponds to the former P0. STU-356 accounts for one of the eleven. The other ten affect how we interpret the trial or improve diagnostics. [Backlog policy](../../BACKLOG.md)

| Issues | What to do during the trial |
| --- | --- |
| [STU-178](https://linear.app/kve/issue/STU-178), [STU-179](https://linear.app/kve/issue/STU-179) | Check stored history and reports directly. A local write can leave the daily notification stale and its regression test is missing. Remote imports already refresh derived data. Check picker freshness separately under [STU-188](https://linear.app/kve/issue/STU-188) (Medium). |
| [STU-180](https://linear.app/kve/issue/STU-180) | Measure GPS writes and launches on a real phone for battery and workload comparisons. Keep the current movement threshold for the trial. |
| [STU-133](https://linear.app/kve/issue/STU-133) | Bumper misses some implicit calendar uses. Fix the calendar and time zone in tests and compare saved logical days before investigating display differences. [Related display issue](https://linear.app/kve/issue/STU-187) |
| [STU-32](https://linear.app/kve/issue/STU-32), [33](https://linear.app/kve/issue/STU-33), [34](https://linear.app/kve/issue/STU-34), [35](https://linear.app/kve/issue/STU-35), [36](https://linear.app/kve/issue/STU-36), [37](https://linear.app/kve/issue/STU-37) | These six Periscope issues cover spans, component boundaries, scope and context ownership, and startup or relaunch diagnostics. The trial can proceed independently of that work. |

### What we already verified

A can record a GPS visit and B can correct it later. Main now stores both identities. It also records authors for manual days, assertions, evidence, dismissals, stays, Home and saved regions. One profile per installation holds its current nickname and hardware model when known. Both phones need compatible builds and input with enough information to identify the original author. [Authorship in backup v11](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents)

The device attribution work included a synthetic v9-to-v11 archive load through the production reader and a 3,134-test iOS unit run. Those checks established that Where could read the authors. A later signed correction check can show whether both phones receive them. STU-337 was In Review at the time of the assessment. [STU-337](https://linear.app/kve/issue/STU-337) · [Stack verification](../2026-11-20-where-device-attribution/03-action-attribution.md#execution-evidence) · [Plan](https://github.com/kyleve/Stuff/pull/547) · [GPS and corrections](https://github.com/kyleve/Stuff/pull/573) · [Device names](https://github.com/kyleve/Stuff/pull/575) · [Saved actions](https://github.com/kyleve/Stuff/pull/577)

## Scope and decisions

**US-01 · Use Where on two phones without losing history.** R-01 covers the review of open P0s and other risks relevant to the transition. The [signed trial](01-two-phone-trial.md) applies that assessment to a particular build. X-01 leaves installation, product changes, schema deployment and changes to Development defaults outside this planning PR.

- **Q-01 · Closed.** The November 29 request included the assessment and proposed unit tests. On December 12 the owner asked to land the rollout plan first. The test design continues in [#626](https://github.com/kyleve/Stuff/pull/626).
- **Q-02 · Closed.** The owner confirmed on December 12 that only A has local history and iCloud is empty. The earlier plan offered an editable, prefilled picker on B. For this first rollout, restore on a fresh A and skip region configuration on B when saved choices arrive. This moves editing and deselection out of the prerequisites.

## Review and planning checkpoint

The November 29 review reserved destructive tests for a disposable account. On December 9 we added the [backup recovery checks](../2026-11-20-where-device-attribution/01-location-provenance.md#recovery) and accounted for [new country support](../2026-12-04-europe/02-country-support.md). The December 12 review distinguished test installations from personal phones, identified the installer’s automatic launch and added a direct check for redundant region writes.

After the owner confirmed the empty iCloud account, a second reader flagged that A’s recording requirement came too late. We moved it to restore setup and checked the local-to-cloud store configuration and first publication rules against `ae818ba58`. Both builds use the same App Group. Technical review also caught that the archive reader can succeed before a database write fails. The checklist now requires a test restore before deleting the original installation. A signed run must still demonstrate that the restored rows upload.

As of December 14, [#720](https://github.com/kyleve/Stuff/pull/720) implements both onboarding phases. Simulator tests cover the import check and the decision to skip region setup. The [signed rehearsal](01-two-phone-trial.md#progress-and-resume-point) still needs to confirm that B can resume while A is idle and finish without writing any regions.
