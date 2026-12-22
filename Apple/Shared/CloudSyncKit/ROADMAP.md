# CloudSyncKit roadmap

The [current design](../../../Plans/2026-12-18-cloud-sync-kit/README.md) starts with Where. This page keeps ideas that might earn their way into the library later. No package target exists yet. The examples are illustrative Swift. [STU-391](https://linear.app/kve/issue/STU-391) tracks the design.

## How little can a caller write?

Imagine fetching a mutable copy of the stay instead of today's immutable value. A context could remember the fetched revision and generate a patch from ordinary value mutations.

```swift
var stay = try await context.fetch(stayID)
stay.region = selectedRegion
stay = try await context.save(stay)
```

Explore this if explicit drafts become repetitive. Show how a copied value keeps its original baseline, how a second save avoids resubmitting an edit and how a delayed save result preserves newer typing. Compare generated value comparisons with tracking assignments on large values. Both must distinguish undoing an edit in a draft from deliberately restoring a value in a later save.

## Which field policies deserve built-in support?

The first design [chooses a whole object by default](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#which-changes-compete) for ordinary editable models. To-many relationships merge membership separately. Immutable observations, single-writer records and local state have their own rules. Models can opt into [first-class merge policies](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#one-policy-interface) for fields and groups. A [multi-object commit](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#one-save-two-stays) must guarantee consistent visibility even when independent fields resolve separately. Consider adding these more general declarations when a real model needs them.

| Idea | Case that would justify it | Question to settle |
| --- | --- | --- |
| `@Synced(.counter)` | Two devices independently increment 5 to 6. | Can a retry still yield exactly 7? Distinguish incrementing from setting an absolute total. |
| `@Synced(.set)` | A field holds plain text tags. A new tag and an unrelated removal should both survive. | What wins if devices add and remove the same tag concurrently? A union alone cannot remove anything. |
| `@Immutable` | An editable object includes facts established at creation. | Can we reject later writes to those facts? |
| [`@Local`](#local-fields-on-a-synced-model) | One model presents synced values and preferences that differ by installation. | Can a local edit stay independent of whole-object conflict resolution? |
| Synthesis of new values | A future workflow needs to produce a value that no writer supplied. | Who owns its identity and authorship, and how do retry, supersession and later deletion work across app versions? |

## Local fields on a synced model

Where already syncs a [region’s color](../../Apps/Where/WhereCore/Sources/Regions/RegionAppearance.swift#L3-L11) and remembers [calendar zoom](../../Apps/Where/WhereCore/Sources/Preferences/WherePreferences.swift#L153-L163) on each installation. A traveler wants California in gold everywhere, with a detailed calendar on the phone and an overview on the tablet.

Illustrative declaration for a tracked region. This combines two values for the caller. Today they have separate storage. Other appearance fields are omitted.

```swift
@SyncedModel
struct RegionSettings {
    @Identity let region: Region
    @Synced(.latestEdit, compatibility: .requiresVersion(1)) var color: RegionColorToken?
    @Local var calendarOverview: Bool?
}
```

Start with blue and overview on both devices. The tablet changes the color to gold. Before receiving that edit, the phone switches to detail and saves its copy, which still shows blue. **Both devices should end up with gold.** The phone keeps detail and the tablet keeps overview, even under [whole-object merging](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#which-changes-compete).

- A local-only save persists across relaunch and notifies local observers. It creates no export and advances no shared revision.
- When one save changes both values, commit both locally together. Only the shared edit enters the synced commit tree. A remote update leaves this installation’s zoom intact. Synced validation and conflict decisions must be reproducible without local fields.
- Preserve [the existing calendar keys](../../Apps/Where/WhereCore/Sources/Preferences/CalendarZoomKey.swift) independently of tracking membership. A missing value uses the [initial calendar mode](../../Apps/Where/WhereUI/Sources/Model/CalendarModel.swift#L11-L17). Keep zoom out of backups and [clear it on preferences reset](../../Apps/Where/WhereCore/Tests/WherePreferencesTests.swift#L187-L205).

Revisit when a Where workflow benefits from editing local and shared values through one context. [Recording consent](../../../Plans/2026-12-18-cloud-sync-kit/04-where.md#should-recording-preferences-sync) has separate requirements.

### What survives a forced resync?

**Keep a saved `@Local` value on this installation when the verified replacement contains the same logical object in the same account and history.** A new database file or checkpoint can still represent that same object.

Suppose the tablet has published gold for California. Offline, the phone saves red and switches to detail in one transaction. Its starting state expires before red reaches iCloud. After [forced resync](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#replace-an-expired-copy), the phone shows **gold and detail**. The tablet keeps gold and overview. Restoring zoom sends nothing to iCloud.

Match the calendar by its stable region key independently of tracking membership. For an object such as a stay, deleting it and creating another with identical dates gives the new stay a different identity. Start it with its own defaults. Local fields cannot recreate a missing object, cross into a new history or survive [confirmed sign-out or an account switch](../../../Plans/2026-12-18-cloud-sync-kit/README.md#leaving-an-icloud-account).

## When should one selection replace another?

Imagine choosing exactly three regions for a comparison. The phone replaces the third region with Spain while the offline tablet replaces it with Italy. Merging those changes leaves four regions.

A possible opt-in on that relationship would choose one complete selection of three references. Require explicit intent and a complete view before accepting a replacement. Dropping a reference would leave the region itself intact. [Version the rule](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#describe-the-sync-model) and compare both behaviors before adopting it. Where has no confirmed need for this override yet.

## Which relationships need lifecycle rules?

The [Where design](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#who-owns-a-stay) already distinguishes owned children from references. WhereCore fetches an ordinary account by ID and persists collection containers. Use queries for filtered views. Revisit a separate virtual collection type only if a concrete workflow needs one.

For example, a trip could own accommodations that reference independent bookings. These spellings are illustrative.

```swift
// Trip
@Owned var accommodations: [Accommodation]

// Accommodation
@Relationship(onTargetDelete: .nullify)
var booking: Reference<Booking>?
```

In this hypothetical accommodation model, deleting the trip deletes the accommodation. Deleting a booking clears its reference. Compare typed IDs with direct value navigation, especially for cycles and loading costs. Derive an inverse collection from one authoritative edge where possible.

### When the last accommodation disappears

Suppose a trip is automatically hidden when it has no accommodations. The phone sees one accommodation. The tablet adds another while offline. These two actions on the phone can leave an identical empty screen but require different results when the tablet reconnects.

| Phone action | Result after the tablet's addition arrives |
| --- | --- |
| The traveler chooses Delete Trip. | The trip remains deleted under [the explicit deletion rule](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-did-the-traveler-delete). |
| The traveler removes the last visible accommodation. | The trip survives with the tablet's new accommodation. The condition for automatic removal no longer holds. |

Preserve the change to membership. Reevaluate emptiness over the merged relationships whenever new evidence arrives. If a later addition invalidates the condition, keep the original trip identity. An unconditional trip tombstone would lose this distinction. A partial download cannot establish emptiness.

The owner confirmed this distinction on December 20. The [ownership checks](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-did-the-traveler-delete) cover explicit parent deletion and a delayed child. Hiding an empty container automatically remains future work. Before adopting it, verify that a genuinely empty trip can disappear without making a concurrent addition unrecoverable.

## When does a bigger editing or query API help?

The [commit tree](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#what-the-commit-tree-preserves) supports nesting. The first Where example needs one sheet whose commit can be rolled back inside its parent. Consider deeper editor workflows, sibling windows, undo and redo of published changes, and automatic query dependency tracking when a real workflow needs them. Check that an unrelated write can avoid recomputation without missing a new result entering a filter. A canceled parent must never publish a surviving child's changes.

For [pending rollback](../../../Plans/2026-12-18-cloud-sync-kit/02-local-contexts.md#rolling-back-a-child), start with newest-first undo or cancel the entire context. Smaller child commits give finer undo steps. Revisit selective undo only if a real workflow needs to remove an earlier commit while retaining later edits. Compare recomputing and validating the remaining work with tracking reads and writes between commits. Measure rollback latency and bookkeeping cost. Keep the evidence required for complete sync in both runs.

## How should large files sync?

Suppose a traveler attaches a hotel receipt as a PDF and later edits the note. Where already [keeps the file when the note changes](../../Apps/Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L1740-L1745). Could a field declaration request external storage? How could CloudSyncKit sync the new note without uploading the same PDF again?

For [Q-07](../../../Plans/2026-12-18-cloud-sync-kit/README.md#q-07), delay the file until after its metadata arrives, then restart the receiving device. How can it verify that it has the right file before declaring the download complete? If the traveler replaces the PDF, when can the old bytes be reclaimed safely while another device is offline?

## What can we safely forget?

[Versioned objects](../../../Plans/2026-12-18-cloud-sync-kit/README.md#what-survives-many-saves) allow a receiver to skip displaying intermediate saves. Keep each [commit tree intact until retirement](../../../Plans/2026-12-18-cloud-sync-kit/README.md#when-can-a-commit-tree-retire). If large imports make that too costly, compare partial pruning against the same workload. Require evidence that a reader can still tell which changes belong together and resolve later edits identically.

Measure storage growth, including attachments and repeated edits. Before removing old changes or tombstones, demonstrate that a device returning years later cannot resurrect a deleted object, drop unknown fields or erase published work. [Forced resync after expiry](../../../Plans/2026-12-18-cloud-sync-kit/README.md#when-a-device-must-start-fresh) may discard that device's unpublished edits. Ordinary retries still preserve them. Compare the cost of durable deletion summaries with requiring a verified fresh start. Address actual erasure of sensitive payloads separately from hiding rows.

## When would a permanent history be worth it?

The [initial design](../../../Plans/2026-12-18-cloud-sync-kit/README.md#what-survives-many-saves) already exchanges immutable outer commits. Verified checkpoints let CloudSyncKit retire covered trees while WhereCore reads indexed values through contexts. Consider retaining every commit only if a concrete feature needs historical reconstruction. Measure download size, replay time and storage growth against the same workload with retirement enabled.

A history inspector, replay tools for developers, broader migrations and other clients can follow concrete needs. Keep diagnostics synthetic or appropriately redacted. Revisit automatic upcasting and partial availability with [STU-206](https://linear.app/kve/issue/STU-206) and [STU-210](https://linear.app/kve/issue/STU-210) before changing what a traveler sees in a report.
