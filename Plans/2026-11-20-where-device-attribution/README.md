# Device names and attribution in Where

Travel Phone records a point. At home, the owner notices that Where put it on the wrong side of a border and corrects it on Home iPad. The phone still supplied the GPS reading. The iPad made the correction, even if automatic recording was off there.

Where now saves both installation IDs. If the owner renames the phone, its old points show the new name wherever Where already displays a device. If they restore the history on a third installation, the archive still identifies the original two. A name can change or be shared by several devices, so the ID is what connects a record to a profile.

## Planning checkpoint

The owner requested names and attribution on November 20, 2026. They approved the whole series on November 27 and chose synthetic backups for verification. [Planning PR #547](https://github.com/kyleve/Stuff/pull/547) merged as `9b06e08d9`. All three changes in the [implementation stack](https://github.com/kyleve/Stuff/stack/574) merged on December 2.

Implementation is complete. The owner deferred the physical two-device exercise. **Before rollout**, verify live sync and the Development and Production schemas as described [below](#versioning-and-rollout). [STU-337](https://linear.app/kve/issue/STU-337) tracks this work.

The December 2 documentation review compared the merged code, tests and PR records through `e7f6b738b`. The test counts in these plans come from the implementation runs.

## Execution order and planning horizon

| In order | What landed | Merged revision | Shared data | ZIP |
| --- | --- | --- | --- | --- |
| [01 · GPS capture and correction](01-location-provenance.md) | A fix and each correction can name different installations. | [#573](https://github.com/kyleve/Stuff/pull/573) · `3a8349062` | 3 | 9 |
| [02 · Device names](02-device-names.md) | A saved ID resolves to the current name, even after removal. | [#575](https://github.com/kyleve/Stuff/pull/575) · `1dac18cbd` | 4 | 10 |
| [03 · Saved actions](03-action-attribution.md) | The app, Siri and share extension preserve authors across writes and restores. | [#577](https://github.com/kyleve/Stuff/pull/577) · `f6c144165` | 5 | 11 |

The first two changes established how to store an ID and look up its name. That let the team refine the third plan around a narrower question for each writer. When two values compete, whose edit does Where actually keep?

## User stories

| ID | What the owner wanted |
| --- | --- |
| US-01 | Recognize my devices during setup, in Settings and when looking back at older activity. |
| US-02 | Tell which installation recorded a location, made an entry or changed saved data, even when I am using another device. |
| US-03 | Bring my existing phone's history forward and keep the same answers through later exports and restores. |

## Requirements

| ID | How to tell it worked | Story | Plan |
| --- | --- | --- | --- |
| R-01 | Accept or edit the model name at setup. Clear a nickname in Settings to see the model again. Unknown models show their identifier. | US-01 | [02](02-device-names.md) |
| R-02 | Two identically named installations remain distinct. Historical labels use the current profile, including after removal. | US-01, US-02 | [02](02-device-names.md) |
| R-03 | A saved GPS fix keeps its recorder through retries and later reads. | US-02 | [01](01-location-provenance.md) |
| R-04 | Each correction or reset names its editor. Changing regions leaves the raw fix intact unless the owner erases history. | US-02 | [01](01-location-provenance.md) |
| R-05 | A retained action keeps the author of the saved value. Deleting it follows the existing rules. | US-02 | [03](03-action-attribution.md) |
| R-06 | Merge, Replace and offline conversion preserve known roles and record identities. The owner can supply missing origins for their single-phone archive. | US-03 | [01](01-location-provenance.md), [02](02-device-names.md), [03](03-action-attribution.md) |
| R-07 | Existing device labels agree. Core records and exports identify the roles even for actions with no screen of their own. | US-01, US-02 | [02](02-device-names.md), [03](03-action-attribution.md) |

## Scope boundaries

- **X-01.** The owner's old history came from one phone and could be exported. Only the offline tool interprets earlier formats or fills missing IDs. Assuming one source for arbitrary synced data would assign some edits to the wrong device.
- **X-02.** Reuse the installation ID. A reinstall or rejoin can give the same hardware a new identity. There is no serial number, new account or remote recording switch. Permission to record stays local.
- **X-03.** Keep the existing records, screens and deletion rules. There is no extra activity feed, audit table, tap logging or check-in. Reads and calculated results create no edits. A deleted manual day can leave no trace. A cleared stay already leaves a revision, so that revision can name its author.

## Discovery and evidence

Discovery began at `1b04fdd2c`. By the November 27 review at `a6b213ebe`, Where already knew the local installation and its recording choice. The [installation file](../../Where/WhereUI/Sources/Launch/InstallationRecordingContextStore.swift) lived outside backups. That made the ID usable for edits with recording off and kept a restore from granting permission on the destination.

The gaps appeared when data crossed devices. Live GPS usually carried a recorder, but the store could accept a fix without one. A correction listed its revised regions without identifying the editor. A [manual entry's optional details](../../Where/WhereCore/Sources/Journal/ManualEntryAudit.swift) could contain a note or a fix. Neither told us where the user made the edit. [Plan 03 inventories the other writers](03-action-attribution.md#coverage-inventory).

Naming had a similar gap. [STU-301](https://linear.app/kve/issue/STU-301) recorded earlier naming work as done, yet setup still offered no editable name at discovery. [Apple's device model](https://developer.apple.com/documentation/uikit/uidevice/model) could say only “iPhone”. [Periscope](../../Shared/Periscope/PeriscopeCore/Sources/Store/LogSession.swift) already read machine identifiers, though simulator hardware needs special handling. The separate entitlement question in [STU-221](https://linear.app/kve/issue/STU-221) concerns the system-assigned device name. The chosen design works without that entitlement.

## Shared decisions

Store a `RecordingDeviceID` in the field for each role. An edit can arrive before its device profile, or even before the sample it corrects. Keeping the ID lets the [device registry](../../Where/WhereCore/Sources/Devices/DeviceRecordingController.swift) resolve the name later. It also keeps flight grouping and removal cutoffs tied to the recorder when someone edits on a different device.

One decision changed during review. On December 2 the owner accepted concurrent nickname edits resolving to the last write. [Plan 02](02-device-names.md) explains why the merged profile keeps only the current nickname. Someone inspecting a correction can identify the editor, but cannot reconstruct the name displayed at the time or who made each rename.

Replace gives the imported dataset a new generation under the importing installation. That lets Where distinguish it from older records still arriving over sync. A Merge can turn the destination's default regions into saved choices. [Plan 03](03-action-attribution.md) explains which new rows belong to the importer. Existing observations keep their original IDs, timestamps and evidence. See the [WhereCore contracts](../../Where/WhereCore/AGENTS.md).

## Versioning and rollout

The two version numbers in the table protect different readers. At approval, shared data was at 2 for Canadian subdivisions and ZIPs were at 8. Each change added its own localized reason to the [shared version history](../../Where/WhereCore/Sources/Compatibility/DataModelVersion.swift) and [catalog](../../Where/WhereCore/Sources/Resources/Localizable.xcstrings). The [archive reader](../../Where/WhereCore/Sources/Backup/BackupArchive.swift) accepts only the current format. The [offline converter](../../Where/Tools/upgrade-backup.rb) brings supported earlier files directly to it. See the [format history](../../Where/WhereCore/BACKUP_FORMAT.md).

An eligible recorder publishes the minimum shared version and the translations of its reason together. An older reader blocks when it observes that version. Its receipt keeps the explanation for offline relaunch. It prefers the reader's language, then English, then generic update instructions. Local access also checks the saved minimum. A disconnected reader may continue until it learns of the increase. Bring all participating installations onto builds that understand the check before advancing the account. See [data compatibility](../../Where/WhereCore/README.md#data-compatibility).

The following release checks remain open. Simulator tests exercised different arrival orders and synthetic restores. They cannot show that CloudKit transports the new fields.

1. Follow [CloudKit device validation](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) with a test account. Use `./Where/install --cloudkit --device <paired-device-ID>` on each installation. Exercise fields from **all three** changes, including the saved action authors in shared version 5.
2. Enable recording and Always permission on the active phone. Verify its Development control record publishes version 5 and the reason. Check the older reader's lockout and cached explanation.
3. Admit a matching tablet with recording off. Let it receive the phone's GPS history, rename a device and correct a point. After sync back to the phone, check the label and export. The raw point must name the phone and its correction must name the tablet. Record builds, environment and result.
4. Inspect the mirrored Development fields. Verify or deploy additions in Production before distributing a recorder. For the owner's history, follow the [export and recovery steps](01-location-provenance.md#recovery).

## Questions and resolutions

The owner answered all four questions on November 20. Each answer shaped the merged work.

### Q-01

#### How should Where let an owner name their phone during setup?

**Closed · R-01.** Setup should offer a name the owner can accept or edit. Leaving it blank uses the model. [Setup and registration](02-device-names.md#steps) keep that choice separate from recording permission.

### Q-02

#### What should Where show when a device has no custom name or a model it cannot recognize?

**Closed · R-01, R-02.** Prefer a familiar model name such as “iPhone 15 Pro”. Show an unknown identifier verbatim. [Plan 02](02-device-names.md) also covers older profiles that lack the identifier.

### Q-03

#### Which shared records should preserve the device that made a manual change?

**Closed · R-05, R-07.** Identify the author on the records Where already retains. The [inventory](03-action-attribution.md#coverage-inventory) applies that rule to replacements, clears and deletions. The December nickname decision limits the profile to its current name.

### Q-04

#### How should Where fill in missing device identities in the owner’s backup?

**Closed · R-06, X-01.** Repair the owner's history in a separate copy of the ZIP. Preserve known IDs. If the archive does not identify a single source for the missing values, require an explicit choice. [Plan 01](01-location-provenance.md) explains the mapping.

## Plan review and handoff

The [implementation records for the three changes](https://github.com/kyleve/Stuff/tree/e7f6b738b03000bbdce0b38473bdf13a990708da/Plans/2026-11-20-where-device-attribution) preserve the original test selections and commands for checking the architecture and string catalogs.

The November 20 review traced all seven requirements. It found three cases worth testing early. A permanent GPS conflict could block later retries, a year clear could leave a reset after deleting the fix, and an old generic profile might already exist at the destination. Plans 01 and 02 addressed those cases.

On November 27 the review updated the starting versions, required a reason for each increase and added both v7 archive shapes and a v8 Ontario fixture. It checked links, dependencies and test references. At that planning stage `./test` passed architecture and host checks and selected zero iOS bundles. The upgrader passed 16 tests with 61 assertions. The approved planning revision was `41b1b116b`. The team found no outstanding review threads on #547 at execution.

Plans 01 and 02 were ready in order. Their restore results informed 03. Each numbered plan records its implementation checks and subsequent review changes. The remaining handoff is [release validation](#versioning-and-rollout).
