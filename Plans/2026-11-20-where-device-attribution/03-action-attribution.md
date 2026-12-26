# 03 — Identify the device behind saved actions

- Status: complete
- Depends on: [01 · GPS capture and correction](01-location-provenance.md) and [02 · Device names](02-device-names.md)
- [Series overview](README.md)
- Merged in [#577](https://github.com/kyleve/Stuff/pull/577) as `f6c144165` on December 2, 2026

## Summary

The device that saves a trip or supplies a photo can differ from the one that later processes it.

1. **Record which installation supplied each saved action.** Points derived later still carry the device that supplied the evidence.
2. **Carry that attribution through backups.** A replaced or deleted record may leave no earlier author to recover.

## Who entered the trip and who added the photo?

Suppose the owner asks Siri on a tablet to enter last week's trip. Automatic recording is off and there is no current fix. Later they add a photo on their phone. The tablet made the manual entry. The phone added the photo, even if someone else took it years ago. If another installation derives a point from that evidence, the point still belongs to the installation that supplied the evidence.

The earlier plans showed that a third device could restore a fix and a correction and look up both names. This step applies the same distinction to other saved actions. It covers [US-02 and US-03](README.md#user-stories), [R-04 through R-07](README.md#requirements) and the [existing limits on retention](README.md#scope-boundaries). The new roles are visible in Core and backups. Existing device labels continue to use the registry.

## Coverage inventory

The [retention decision](README.md#q-03) determines how much a reader can learn. An immutable revision can identify a past edit even after a later edit wins. A row updated in place can identify only the value Where kept. A hard delete can remove the last record of an action.

| What the owner did | What remains |
| --- | --- |
| Recorded, corrected, excluded or reset a GPS point | The [original observation and separate revisions](01-location-provenance.md) keep their own IDs. A year clear can leave an authored reset after deleting the observation. |
| Added a day, overrode it or entered a range | Each saved day names its editor, even without a note or fix. Clearing the manual entry removes it. |
| Added a document, photo, link or note | The evidence identifies the adding installation, even for metadata alone. Deleting evidence creates no extra audit row. |
| Entered a coordinate or used evidence to infer one | The [sample](../../Where/WhereCore/Sources/Location/LocationSample.swift) keeps its source. An inferred point also keeps its link to the evidence. |
| Dismissed an issue | The dismissal names the device. Restoring the issue removes the dismissal. |
| Changed a stay or forecast home | Each retained revision names its editor, including a stay deletion or a return to historical estimates. Calculated forecasts have no author. |
| Changed the primary regions | Saved choices identify the device responsible for the retained edit. Removing a choice deletes its row. |
| Renamed or removed an installation | A [rename](02-device-names.md) changes the current profile. A [removal](../../Where/WhereCore/Sources/Devices/RecordingDeviceRemoval.swift) already records both the target and the device that removed it. |
| Reset history or imported a backup | Existing generation and import records identify the issuer where applicable. Restored observations retain their original authors. |

## Persisted roles

These are the fields to inspect in a [v11 archive](../../Where/WhereCore/BACKUP_FORMAT.md#version-11-contents). Each stores an installation ID of the form `store://devices/<uuid>`.

| Record | Field |
| --- | --- |
| Raw GPS observation | `recordingDeviceID` |
| GPS revision, manual day, stay revision, home revision or saved primary region | `changedByDeviceID` |
| Evidence | `addedByDeviceID` |
| Manual or evidence-implied point | `assertedByDeviceID` |
| Issue dismissal | `dismissedByDeviceID` |

A manual point can also retain an older capture tag. Its assertion field answers who entered it. Missing optional audit details on a day likewise say nothing about whether someone entered that day manually.

## How the author follows a write

The [app](../../Where/WhereCore/Sources/WhereServices.swift) and [App Intents](../../Where/WhereCore/Sources/WhereServices+Intents.swift) already share services. [Siri's writer](../../Where/WhereIntents/Sources/WhereIntentWriter.swift) reaches the same [journal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) as the app. The journal uses the current installation for new actions, including each day of a range. A computed report day can lack an editor. A persisted manual day requires one.

For a point derived from evidence, the journal takes the adding installation from that evidence. The [store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) checks that linked records agree, whichever arrives first. A failed batch leaves the prior data intact.

### A share can outlive the installation that opened it

The [share extension](../../Where/WhereShareExtension/Sources/ShareEvidenceModel.swift) writes directly to the local App Group store. It cannot read the app's private installation file. At refinement it could check an account and version receipt, but that receipt alone could not identify an author. Reading the latest profile at Save would also be unsafe. Someone could switch accounts or rejoin between opening the draft and saving it.

The host now adds the confirmed installation and active generation to the [receipt](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityReceipt.swift) after registration. A [share writer](../../Where/WhereCore/Sources/Evidence/SharedEvidenceWriter.swift) remembers that permission and its account or local domain when the draft opens. It checks for the same permission and exact version before opening the store.

Inside the transaction, the writer checks the generation, profile, removals and account reset history. This catches a removal already in the store even if the host has yet to observe it. It stages the evidence and bytes together and checks permission again before commit. A missing or stale grant leads to **Open Where**. Reopen the host to refresh registration and start a fresh share. See the [extension contract](../../Where/WhereShareExtension/AGENTS.md).

## When two edits meet

### A range can add regions to an existing override

Suppose the phone explicitly corrected a day to Ontario. The tablet later adds Quebec through a range that includes that day. The existing merge rule keeps the day authoritative and unions the two regions. The incoming audit details and editor travel together, even if those details are empty. The tablet is the editor of the resulting row. Other combinations replace the row. A report cannot reconstruct a separate author for each region from that one row.

### A cleared forecast still has an editor

The [forecast coordinator](../../Where/WhereCore/Sources/Forecasting/PlannedStayCoordinator.swift) writes revisions. The winner follows timestamp and UUID, including when its value is empty. Applying the same revision twice changes nothing. Review caught a different case in which two stored copies claimed the same revision ID but disagreed about their contents or authors. Reads and replacements now reject that conflict before discarding either copy.

### A Merge can turn defaults into saved choices

An untouched picker shows useful regions even with no rows in storage. Exporting those defaults as explicit choices would invent an editor. A fresh v11 export therefore contains zero saved primary regions. When the user edits the selection, unchanged rows keep their prior authors. New choices and changes to order or appearance take the editor.

Review found that merging an archive with saved choices could make the destination's defaults disappear. [BackupCoordinator](../../Where/WhereCore/Sources/Backup/BackupCoordinator.swift) now keeps the destination order and appends new regions. When the destination had only defaults, an overlapping archived choice keeps its author. The importer authors only the additional defaults it has to save. An archive with no primary choices leaves implicit defaults alone.

For two already saved choices, an archived appearance wins when supplied. Without one, the existing saved choice and author survive. Renumbering the merged list preserves the selected authors. Replace uses the archive's choices directly.

## What an upgrade can recover

Shared version 5 and ZIP v11 added the action authors together. The production reader requires the current format. The [converter](../../Where/Tools/upgrade-backup.rb) checks each earlier input against the roles already required at its version. A missing required v11 author is an error. Retry a failed conversion from the original export.

For older gaps, a matching immutable record can supply an ID. Evidence and its linked points can supply one another's common author. Conflicting known authors stop conversion. A manual point's old capture tag can identify its author. Only the gaps left after those checks use the [single-phone mapping](01-location-provenance.md#bringing-an-old-phone-forward). This keeps a known tablet correction intact even when the owner selects the phone for missing values.

Older ZIPs stored default regions and explicit selections in the same form. The converter cannot infer intent from that list. It preserves the exported rows, order and appearance and supplies missing authors under the original phone assumption.

## Execution evidence

Work began on `codex/where-action-attribution` at `6649b9016` after reviewing the [GPS](https://github.com/kyleve/Stuff/pull/573) and [naming](https://github.com/kyleve/Stuff/pull/575) results. Independent review covered the full change and then the revised profile design, share writes and migration. The runs below used different revisions and fixtures.

The first synthetic ZIP was v10 and had no profile. Given the original phone descriptor and model, the converter and production v11 reader preserved two points, two manual days, two evidence items, one dismissal, two stay revisions, two home revisions, one primary region and attachment bytes.

On December 2 the team checked the revised profile design with a synthetic v9 ZIP. The production v11 reader opened the conversion. It kept two profiles, the winning nickname or clear, the phone fix, the other device's correction and attachment bytes. The chosen source supplied the missing evidence author.

| During implementation | What the checks established |
| --- | --- |
| [Intent](../../Where/WhereIntents/Tests/WhereIntentWriterTests.swift), [journal](../../Where/WhereCore/Tests/DayJournalTests.swift) and [share](../../Where/WhereCore/Tests/SharedEvidenceWriterTests.swift) tests | Siri can enter a range with GPS off. Evidence and its point agree. Missing or retired permission, generation changes and failed saves leave no partial attachment batch. |
| [Store](../../Where/WhereCore/Tests/SwiftDataStoreTests.swift), [region](../../Where/WhereCore/Tests/PrimaryRegionStoreTests.swift) and [restore](../../Where/WhereCore/Tests/BackupCoordinatorTests.swift) tests | Opposite arrival orders and replay preserve forecast winners. Manual edits keep the selected audit's author. A third installation re-exports original authors after Merge and Replace. |
| Initial branch | `./test --no-generate WhereCoreTests WhereUITests WhereIntentsTests` passed 1,725 simulator tests plus architecture and host checks. Catalog serialization, Swift formatting and guidance checks passed. Ruby passed 40 tests with 400 assertions. |
| Integrated run at `4fc901379` | `./test` passed 3,134 iOS unit tests, 89 snapshot tests, 28 host macro tests, architecture checks and 37 upgrader tests with 339 assertions. |
| Later stack at `c92f719f6`, including GPS review fixes | `./test --all` passed 3,140 iOS unit tests, architecture checks, 28 host macro tests and 37 upgrader tests. |

The series is merged. The owner selected synthetic archives and deferred the live account exercise. The remaining [release checks](README.md#versioning-and-rollout) cover physical sync and the Development and Production schemas.
