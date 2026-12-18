# Can leaving a plan lose an edit?

If you type a new version of a private plan comment, can Back, Close, a late save, or a discard release your only copy before you save or explicitly discard that version?

**Falsified** for `d4d4c6666` and the first fix in `cd8dbe633`. The first fix protected the visible panel, but two Back actions can arrive before that panel reappears. **Verified for these model bounds and assumptions** for the subsequent page identity and ownership checks in this change. This is a safety result for [the model](EditorDurability.tla). Whether SwiftUI actually delivers two such taps on a particular device remains a separate question.

## What failed

1. At `d4d4c6666`, `DiscussionDraft.swift:216–238` could record a failed save while retaining the edited text. `ReviewColumns.swift:28–34` checked only code editors. Back and Close in `ReviewShelf.swift:144–162` could release the reader. The `LegacyLoss` trace ends with version 1 failed, the editor gone and only version 0 in storage.
2. At `cd8dbe633`, open a second target over that failed editor. The first Back invokes `LibraryWindow.swift:665–668` and `ReviewShelf.swift:60–71,196–199`. It pops the clean target. The path now points to the first reader, but its panel has yet to register through `ReviewWorkspace.swift:218–227`. A second Back still sees the outgoing panel through `ReviewColumns.swift:44–49,59–69`. It removes the failed editor. The `PanelOnlyLoss` trace ends at depth 8 with the old toolbar still visible. `PathOnlyLoss` inserts a toolbar refresh before that second Back. The toolbar now points to the first page while the outgoing panel is still registered. Comparing the path alone also loses the edit.
3. An intermediate guard recorded the live stack depth on first appearance. In `MountAtLiveDepth`, a second link covers the first reader before its initial appearance callback. The first reader registers at depth 2. Back returns to it at depth 1. An edit fails. A new link covers it at depth 2, where the guard now attributes the failed edit to the clean page. Close refuses to drop the branch and Back cannot return to the editor.
4. [Each push now has its own ID](../../../MrReviewUI/Sources/LibraryWindow.swift#L22). The root keeps its card ID. [The reader and Back action](../../../MrReviewUI/Sources/LibraryWindow.swift#L672) receive the same ID even if the path changes before either appears. [The shelf](../../../MrReviewUI/Sources/ReviewShelf.swift#L60) rejects a stale action. [Before popping a reader](../../../MrReviewUI/Sources/ReviewShelf.swift#L196), it also checks for an unfinished edit registered to the top page.

[The late registration test](../../../MrReviewUI/Tests/ReviewShelfTests.swift#L240) opens two links before registering the first reader and checks that a later visit can return to its draft. [The repeated Back regression](../../../MrReviewUI/Tests/ReviewShelfTests.swift#L281) invokes the old and refreshed actions while the outgoing panel is active and again when no panel is active. It then rebinds the failed editor and checks that explicit discard permits Back. The [Close and discard tests](../../../MrReviewUI/Tests/ReviewShelfTests.swift#L38) cover blocked writes and recovery. [Composer tests](../../../MrReviewUI/Tests/DiscussionDraftTests.swift#L9) suspend a write, supersede it twice and retry a failure with the same identity.

## Correspondence

Each PlusCal process offers one labelled step. TLC chooses the order and window. The generated actions use the process names. One window has one tracked editor at depth 1 above the root. A second window can edit the same saved draft independently. Both start from version 0. A subsequent edit gets a unique token for its window and version number.

| State and steps | Swift boundary |
| --- | --- |
| `latest`, `worker` · Edit, Retry | [DiscussionComposer](../../../MrReviewUI/Sources/DiscussionDraft.swift#L198) admits a new form version on the main actor. Starting the save queues a task. Further edits change the desired version while that task runs. Retry reuses the failed version. |
| `captured`, `saved` · Capture, Return | The task captures the current version and its last acknowledged parent before suspending. A late success acknowledges the captured bytes. In the same actor turn the loop captures a newer version if one exists. Failure retains the latest form. |
| `tips` · Write, Remove | [ReviewSession](../../../MrReviewCore/Sources/DiscussionSession.swift#L87) awaits a [serialized device transaction](../../../MrReviewCore/Sources/ReviewOutbox.swift#L148). Success here is the durability point. [Projecting the outbox](../../../MrReviewCore/Sources/ReviewOutbox.swift#L36) replaces only the named parent or deletes one named version. A rejected transaction leaves storage unchanged. Another editor can run before the callback. |
| `owner`, `abandoned` · Park, Recover, DiscardFailed | [DiscussionReader](../../../MrReviewUI/Sources/DiscussionReader.swift#L296) can park a pending editor in Drafts. Recovery makes it active. Explicitly dropping a failed edit releases that version without deleting a saved one. |
| `requested`, `removal` · DiscardSaved, Remove, RemovedCallback | [Discard confirmation](../../../MrReviewUI/Sources/DiscussionForm.swift#L90) captures a saved child. [The callback](../../../MrReviewUI/Sources/DiscussionReader.swift#L446) may close that editor only if it still shows the discarded version. Failed removals can be retried. |
| `page`, `mountedUnder` · Cover, Register | [The panel owner](../../../MrReviewUI/Sources/ReviewWorkspace.swift#L218) registers with [the columns](../../../MrReviewUI/Sources/ReviewColumns.swift#L157). Page 1 holds the editor. A cover before registration (2) and a later one (3) occupy the same stack depth. `mountedUnder` records what was on top during registration. The depth control uses that observation while the correction uses the editor’s own ID. |
| `toolbar`, `panel` · Back, Render, Disappear, Appear, Close | A pop changes the path before the toolbar or panel must catch up. Close checks all readers, including a parked one. Page 0 represents leaving the tracked reader through either operation. |
| `late`, `recovered` · Return, Close | Witness flags record a superseded commit, then recovery of a later parked failure through Close. They never control a production decision. |

## Bounds and results

`TypeOK` checks every variable. `NoLostText` requires the last edit of a released editor with a settled worker to be durable or explicitly discarded. `NoUnfinishedExit` additionally prevents release while the save outcome is unknown. `CommittedChildrenRemain` requires the most recent committed child in each window to survive until superseded or explicitly removed. `BackCanReachEditor` requires that the ownership guard allow Back from a clean page covering a failed edit. The three loss searches omit only the earlier pending-exit check to expose actual failed writes. Each corrective run checks all four safety properties and deadlocks.

| Configuration | Windows × edits per window | Generated / distinct | Depth | Inspected outcome |
| --- | ---: | ---: | ---: | --- |
| LegacyLoss.cfg | 1 × 2 | 238 / 95 | 6 | Back after failed save violates `NoLostText`. |
| PanelOnlyLoss.cfg | 1 × 2 | 881 / 255 | 8 | Repeated Back violates `NoLostText`. |
| PathOnlyLoss.cfg | 1 × 2 | 1,099 / 363 | 9 | Refreshed Back violates `NoLostText`. |
| MountAtLiveDepth.cfg | 1 × 2 | 2,067 / 706 | 11 | A later cover at the same depth violates `BackCanReachEditor`. |
| PendingClose.cfg | 1 × 2 | 11 / 9 | 3 | Bypassing Close protection releases a queued save, violating `NoUnfinishedExit`. |
| LateAck.cfg | 1 × 2 | 129 / 59 | 6 | Acknowledging 2 when only 1 committed violates `CommittedChildrenRemain`. |
| ReplaceSiblings.cfg | 2 × 1 | 1,256 / 388 | 7 | The second child replaces both tips, violating `CommittedChildrenRemain`. |
| StaleDiscard.cfg | 1 × 2 | 903 / 319 | 9 | Removing 1 closes queued edit 2, violating `NoUnfinishedExit`. |
| MountWitness.cfg | 1 × 2 | 2,085 / 719 | 11 | `NoLateRegistrationWitness` fails as intended. A later cover appears above the failed editor after delayed registration. |
| RecoveryWitness.cfg | 1 × 2 | 3,847 / 1,028 | 15 | `NoRecoveryWitness` fails as intended. Commit 1 returns late. Edit 2 fails, parks, returns through Close, retries, commits and permits Back. |
| DiscardWitness.cfg | 2 × 2 | 2,554,788 / 400,475 | 19 | `NoDiscardWitness` fails as intended. Both second edits fail and are explicitly discarded. Both earlier tips remain at exit. |
| MountByPage.cfg | 1 × 2 | 13,431 / 3,292 | 26 | Exhausted cleanly with first appearance interleavings. |
| OneWindow.cfg | 1 × 2 | 5,241 / 1,259 | 21 | Exhausted cleanly. |
| Coalesced.cfg | 1 × 3 | 27,669 / 6,190 | 26 | Exhausted cleanly. |
| TwoWindows.cfg | 2 × 1 | 180,853 / 24,964 | 23 | Exhausted cleanly. |
| ConcurrentEdits.cfg | 2 × 2 | 13,080,609 / 1,585,081 | 41 | Exhausted cleanly. |

The loss cases and deliberately weakened controls are **falsified**. The three witnesses deliberately negate reachable outcomes. Their failures show that TLC reached the relevant states. Only the last five searches exhausted their state spaces.

## Assumptions and reproduction

- The three `Mount` configurations set `InitiallyMounted = FALSE` and can interleave the first appearance with a covering link. The others start with the editor mounted. SwiftUI retains the tracked reader under a push. The cover is fully presented before Back, and a late disappearance cannot clear a different owner's panel. The model allows arbitrary delays between a pop, toolbar update and panel callbacks. It represents a window switch as a delay.
- UUIDs are unique. Version 0 is the shared starting point. Windows do not reopen each other's later children. Each may successfully remove one saved child. Retry and navigation can repeat without a count bound. Equivalent no-op calls are omitted. `Rest` allows stuttering only after all windows exit and tasks finish. There are no state constraints or fairness assumptions. A permanently stalled save need never complete.
- Pairing, generation and plan access remain valid. An editor save task survives view dismissal. A thrown store write leaves no committed change. The model excludes device or process termination, OS window destruction, reset, revocation, send, server sync and remote edits. Recovery here means returning to an editor or finding a durable draft on this device. Changes to the transaction boundary, identity or reader lifetime require revisiting the model.

Run [the shared instructions](../README.md#reproduce-from-the-repository-root) with `name=EditorDurability`. The [manifest](manifest.json) uses source-only C-syntax PlusCal. Translation succeeded with PlusCal 1.11, TLA+ Tools 1.7.4 (TLC 2.19) and Temurin 21.0.8+9. The tools JAR SHA-256 was `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`. The recorded run kept the generated module at `.build/tla/runs/EditorDurability.1aHM3O/generated/EditorDurability.tla` and the traces in the adjacent `logs/` directory.
