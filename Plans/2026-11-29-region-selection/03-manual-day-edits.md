# 03. Save only the intended manual-day changes

**Status** `outline` · Independent of the onboarding phases · [US-04 · R-09](README.md#stories-and-requirements) · [STU-357](https://linear.app/kve/issue/STU-357)

Phone A logs Ontario for Monday. On B, logging New York for Monday should leave both manual regions. Editing just the note should preserve whatever regions were saved, including a region added while the editor was open. These rules apply to Logged Days, range backfill and the Log intents. An explicit authoritative relabel still controls the day’s effective regions and leaves the raw GPS samples intact. [Manual form](../../Where/WhereUI/Sources/Manual/ManualDayView.swift) · [Intents](../../Where/WhereIntents/Sources/WhereIntentWriter.swift) · [Relabel](../../Where/WhereUI/Sources/Elsewhere/DayRelabelView.swift)

## Write contract

Today the journal submits a complete `DayPresence` on each write. The store replaces one ordinary manual entry with the next, including its note and audit. It unions a backfill with an existing authoritative row. When two physical rows share a day, a subsequent write takes the first and deletes the others. The regression `manualDayReplacesOnSecondCall` explicitly expects the ordinary replacement. Revise that expectation with the new Add semantics. Keep the tests for authoritative relabel and GPS aggregation. [Journal](../../Where/WhereCore/Sources/Journal/DayJournal.swift) · [Store](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Existing test](https://github.com/kyleve/Stuff/blob/443f03f0b833f0c9c4e33fedca8d7d83d35fb88e/Where/WhereCore/Tests/WhereServicesTests.swift#L208-L222)

| Action | Intended change |
| --- | --- |
| Log one day or backfill a range | Add the requested regions to each day. Preserve the existing authority flag, unrelated regions and note when the caller supplied no note edit. Commit a range atomically and retain one audit for the range action. |
| Edit a saved entry | Capture the original entry and generation when the editor opens. Apply explicit membership additions/removals and note edits. Distinguish clearing a note from leaving it untouched. A clean Save performs no write. |
| Relabel, delete or reset to GPS | Preserve the existing distinction between additive manual entries, authoritative overrides, and a deliberate day reset. Recheck the entry/revisions the user reviewed before replacing or clearing them. A newer deletion or delete-and-recreate on the same date makes an old editor stale. Keep raw samples and the existing correction-reset behavior of an explicitly confirmed reset. |

For edits that have reached this phone, compare the touched values and entry identity with the opening baseline in the generation-scoped write transaction. Apply disjoint changes to the current entry. When a touched value has changed incompatibly, retain the draft, show the current value and let the owner review it. An equivalent repeated action does no further work. A completed change retains its real actor, time and available capture location. Carry an untouched prior note with its original provenance rather than attributing the note to a later writer. [Audit model](../../Where/WhereCore/Sources/Journal/ManualEntryAudit.swift) · [Authorship on stack #574](https://github.com/kyleve/Stuff/pull/577)

```mermaid
flowchart LR
    A["Log, backfill, edit or relabel"] --> B["DayJournal receives the intended change"]
    B --> C{"Current day still permits it?"}
    C -->|Yes| D["Apply changes and preserve authorship"]
    C -->|Conflict| E["Return current entry for review"]
```

```swift
// Proposed journal boundary. The baseline belongs to the day and generation opened.
try await journal.addRegions(picks, on: day, audit: actionAudit)
try await journal.apply(edits, to: day, basedOn: editorBaseline)
```

Two offline phones may each create or modify Monday before either has received the other write. A local transaction alone cannot reconcile those independent commits. At refinement, exercise the actual day-row transport in both delivery orders. A candidate specific to manual days is to persist independently identifiable changes with their touched fields, covered prior edits and authors, then project the day from that evidence. Use an operation identity for retry and a deletion record for an explicit clear. An implementation using existing rows is acceptable if it passes the same tests, including independent edits to an existing row. Define how genuinely concurrent edits to the same note or an authoritative day are surfaced and resolved before shipping. Both replicas must agree and preserve the conflicting evidence. If the representation changes, include the compatibility gate, backup round trip and single-phone archive upgrade. The backup Merge phase owns the policy for an overlapping import.

## Acceptance and refinement

- Run through the ordinary form, intent and multi-day backfill. Add Ontario on A and New York on B to the same ordinary day. Verify both manual regions and the expected GPS-derived result. An overlapping backfill on an authoritative day keeps its authority. Replay the same action without a second write or fresh audit.
- On a previously empty day, keep Siri’s existing “Logged with Siri” audit. On a day with the owner’s note, repeat Log Day and Log Trip. Attribute Siri’s automatic text to the new action and preserve the owner’s existing note. Verify the source for each. [Intent tests](../../Where/WhereIntents/Tests/WhereIntentWriterTests.swift)
- Open B’s editor, add Ontario on A and deliver it to B, then edit only B’s note. Both changes survive. Repeat with an explicit removal, clearing a note, a direct note conflict, and a stale editor following delete/recreate, reset or account change. Assert the exact changed fields, authorship and raw GPS counts.
- On separate stores, create competing physical rows for one day and make disjoint edits to the same established day while offline. Deliver in reverse order and twice, reopen both stores, then perform a third edit. Compare manual facts, reports, provenance and unresolved conflicts against the expected actions. Replay a late pre-deletion change and a later explicit recreation. [Day aggregation](../../Where/WhereCore/Sources/Days/DayAggregator.swift) · [Fuzzer and replay plan](https://github.com/kyleve/Stuff/pull/626)

Refine when implementation is selected. Start with the ordinary Add regression and both two-store traces. Use their results to select the smallest durable representation and resolve Q-10 for same-field conflicts. [Decision register](README.md#decisions-and-review)
