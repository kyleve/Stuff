# 03 — Keep the conversation attached

- **Status** executing
- **Depends on** [02 — History](02-history.md)
- **Shared context** [Mr Review](README.md) and [sample Git diff](README.md#what-goes-into-git)

## Summary

Rewriting a passage can hide an unresolved question or make guidance appear to apply somewhere else.

1. **Keep conversations tied to the original text or figure.** Losing the highlight leaves the question open.
2. **Leave guidance with an explicit scope and source.** Promoting a message preserves its discussion.
3. **Distinguish pending work from a confirmed save on the Mac.**

## When the original paragraph disappears

You highlight “Retry the save” and ask, “Could that post my comment twice?” By tomorrow an agent may have rewritten the paragraph, answered the question, or done both. When you come back, you should be able to see exactly what you asked about and decide whether the answer is good enough. Only you can close the thread.

Today Mr Review lets you read and compare plans. This phase adds comments and lasting notes. The Mac mini saves them as readable files beside the plan, so you can follow the discussion in a Git diff. You choose when an agent commits and pushes them.

You can collect a **batch** of questions and requested edits now, then ask an agent to work through them when you are ready. [Phase 4](04-review.md) adds that agent workflow and the checks before sign-off. We can test the phone experience with a simulator on the Mac. Private access from another device comes later.

## Review focus

- [When does advice become a requirement?](#leave-guidance) Both people and agents can leave notes. We propose that only you can adopt a new obligation. Can you tell a proposal from a reminder of a rule already in force?
- [Saving from two devices](#save-a-draft-or-queue-a-send). Can you tell why retrying a send produces one comment while sending an edited version produces a follow-up?
- [Placing a comment](#what-survives-an-edit). If Mr Review can only identify the paragraph, can you see exactly what it will highlight and which words you selected before you agree?

## What the reviewer can do

Select words, even across formatting, or choose a whole figure, table or section. Provide a keyboard and VoiceOver action for commenting without a mouse. On a wide screen, selecting the highlight brings its margin conversation into focus and vice versa. On a narrow screen, open the thread and return to the same passage when dismissed.

Show the **current conversation** beside any version. Label who wrote each message, whether they are a person or an agent, and which version they saw. Reading yesterday’s plan should never suggest today’s answer was already there. If you select deleted text in a comparison, the question belongs to the older side.

### Can I find a question outside the visible text?

The full list covers the whole plan series, including older versions and hidden pages. Browse resolved discussions and filter by **Open**, **Resolved** or **Needs placement**. Keep every thread reachable when highlights overlap.

An author can flag passages for review. A focus mark and a discussion on the same words need distinct labels and keyboard actions. Flagging a passage creates no thread. Removing a mark leaves any discussion intact.

In focus-only mode, show thread counts on collapsed gaps and pages. Following a thread temporarily reveals the passage. Restore the previous view when you return and keep any reply draft. Announce new replies in place without moving focus or scrolling away.

## What survives an edit

Suppose you select “retry the save” across a link and some emphasized words. The reader may know which paragraph you meant without being able to identify those exact characters in the Markdown.

Here is the same selection in both cases. Bold shows what the app would highlight.

| What the reader can locate | Preview | Saved quote |
| --- | --- | --- |
| Exact words | If the receipt is lost, **retry the save**. | “retry the save” |
| Paragraph only | **If the receipt is lost, retry the save.** | “retry the save” |

In the second case, offer **Attach to this paragraph**. You can accept, select again or cancel without losing your draft. If you accept, highlight the paragraph and keep the selected quote labeled in both the app and Git, even after reattachment.

If even the paragraph is uncertain, keep the draft and ask you to pick a target. Other kinds of blocks have an explicit whole-block action.

| After you post | What you see |
| --- | --- |
| The words move and have one clear match in context | The highlight follows them. The thread still shows the original at the top. |
| Two copies could match, the figure changes or the page disappears | The original remains under **Needs placement**. You can reattach it. Its thread ID and open or resolved state stay the same. |
| The app cannot read a message or determine its state | The app identifies the damaged file, preserves its bytes and reports the review as unknown until repaired. |

Reattachment adds a dated entry. It never replaces the original. Quoted words alone cannot turn an approximate placement into an exact one.

## One conversation, two actions

Use the [same composer](README.md#ask-now-or-add-to-batch) for a new question and every follow-up. Explain before posting that the discussion can travel with the branch.

| Action | What you are asking for |
| --- | --- |
| **Add to batch** (also the keyboard default) | Save this item for the next review pass you request. Copy the exact batch request when ready. |
| **Ask now** (unavailable until [phase 4](04-review.md#answer-one-question)) | Answer this message alone. Even a question about changing the plan only asks for a reply. |

Neither action edits the plan. You can ask for an explanation now and queue an edit in the same conversation for later. Answering the question leaves the edit pending until handled or withdrawn. Withdrawing an item preserves what you wrote.

Once immediate replies are available, you can move a pending question between handlers even during work. Show who should answer now and flag edits already underway for review. A follow-up leaves the original request in place.

### What still needs my attention?

Keep three lists distinct. The same thread can appear in all three.

- **Open discussions.** An agent answered, but you still need to decide whether to resolve the thread. Open threads block sign-off and completion. Independent work can continue.
- **Pending batch items.** You also asked for a change. Before resolving, show which outstanding work would be cancelled and let you confirm or go back.
- **Unpublished changes.** The Mac saved the conversation. Even your last resolution may still need a commit and push. Show evidence for each only when known.

Only the owner can resolve or reopen. Reopen before continuing a resolved discussion. Its history survives. Request cancelled work again if you still want it done.

## Save a draft or queue a send

Suppose you start “Does retry survive restart?” on the phone. The private draft syncs to your desktop. You choose **Add to batch** on the phone. Before that comment appears on the desktop, you add “What if the Mac lost the receipt?” to the same draft there.

If you also choose **Add to batch** on the desktop, the Mac posts whichever version arrives first and labels the other as a follow-up in the same thread. If you only type the edit, it stays private. In this example the phone loses the receipt that would have told it the first message arrived.

```mermaid
sequenceDiagram
    participant P as Phone
    participant M as Mac service
    participant D as Desktop
    P->>M: Send original
    Note over M: Start one thread
    M--xP: Receipt lost
    D->>M: Send edited version
    Note over M: Add a follow-up
    M-->>D: Saved in same thread
    P->>M: Retry original
    M-->>P: Original already saved
```

When the phone retries, it gets the original message back. Both devices end up showing two messages, in the order the Mac accepted them.

### What counts as saved?

Autosave drafts privately and sync them between authorized devices. Preserve both versions if edits conflict. A draft or a send waiting offline changes no open count. Distinguish work still on this device, **Saving**, **Saved on Mac mini** and failures that need attention. Say where the message went, especially when using another device.

Confirm a save only once the Mac has durably written and verified the file. Retain the text on failure and offer retry. If the checkout switches branches, stop writes, keep unsent text and ask the owner to reopen the intended branch.

### What if the two sends disagree?

| The Mac receives | Result for a local plan comment |
| --- | --- |
| An exact retry of the same version, destination and action | Return the saved message even if the thread has changed since. |
| The same version ID attached to a different draft, different text or a different original target | Report a conflict. Preserve the unsent input for inspection. |
| The same version, once as Batch and once as Ask now | Show the saved message and the conflicting choice. Offer a transfer if still pending. The conflict itself creates no second message or agent job. |
| A different version that someone deliberately sent | Append the full text once. Show who sent it, what it refers to and which message it follows. Give it its own request and honor only the chosen action when available. |
| A new send whose destination, relationship to the draft or thread state is uncertain | Keep the text pending and explain the choice needed. Never silently redirect it, reopen a thread or replace an assignment. |
| Two independent drafts with identical words | Honor both sends. Matching words alone tell us nothing about intent. |

The [sync design](SYNC.md#when-a-save-is-interrupted) covers other destinations, reconnects and unsent edits.

## Leave guidance

Some comments should outlive a conversation. For example, “Reuse the existing Catalyst setup” could help whoever implements this phase a month from now. Choose **Add guidance** at any comment target, or leave a note on a phase or the whole plan without selecting anything.

Preview where the note appears and where it applies. A note beside a figure can apply to the whole phase. Moving the figure must leave that decision intact.

| Kind | How an agent should use it |
| --- | --- |
| Hint | Consider a useful reference or technique. An authorized planning or implementation agent can leave one without being asked. |
| Preference | Favor the suggestion when practical and explain departures. |
| Requirement | Check delivery against an obligation. Under the proposed rules, an agent can cite an existing obligation or propose a new one. The owner decides whether to adopt the proposal. |

Show the text, kind, author and role, source, scope and whether the decision is proposed or in force. Apply the [authority rules](04-review.md#who-can-make-a-decision) from the first write. Give agents a local command with the same validation as the app. The worker that answers an immediate question can suggest wording in its reply. Its only write is that reply.

### How do I keep a useful reply?

**Promote to guidance** copies a local plan message into an editable note, even after resolution. Preview wording, kind and scope. Keep the original speaker, thread, message and revision beside the promoting author. Only promote material suitable for the plan’s Git audience. Keep private PR drafts out.

Promotion leaves replies, edits and resolution untouched. A note needs no resolution and adds nothing to thread counts. If you also want a plan change, choose **Include in next edit pass** and confirm the exact note version and scope. Saving advice alone queues no work. Show queued edits separately from proposals and link to acceptance criteria and delivery evidence when available.

### How do I find or change a note?

- Show margin notes on wide screens and labeled markers that open native sheets on compact screens. Keep keyboard and VoiceOver support. Reveal a folded note on request, even in focus-only mode, then restore the fold.
- Offer a series-wide **Guidance** list with phase, kind, author and state filters. Include inherited notes, sources, earlier versions, conflicts and items needing placement. Keep the previous scope visible until reconciled.
- Let the owner adopt, amend or decline proposals in the app. Show the exact wording and scope before adoption. Changed proposals need fresh acceptance.
- The owner can edit, withdraw, reattach or supersede any note. An adopted version stays effective until the owner explicitly replaces or withdraws it. Agents can revise their own advice, propose other changes and append evidence while preserving owner decisions.

## Implementation and verification

Start with a disposable comparison of two revisions in the phase 2 reader. Save a selection using the checkout command and reopen it through the Mac service. Prove that both agree after an interruption before adding queued writes. Then connect the native composer, shared drafts, guidance and protected inspection.

The following storage and API choices are proposals. Keep the UI labeled experimental until phase 4 can check completion.

### Preserve the original selection

Extend [ProseMapping](../../Apple/Apps/MrReview/MrReviewUI/Sources/SelectableProse.swift) on the selected comparison side. A displayed character can span several Markdown bytes, and the reader can normalize line endings. Map verified UTF-16 runs to ordered UTF-8 spans within the returned block. Verify those bytes on the Mac before claiming an exact match.

Save the logical page, heading context, block digest, quote and neighbors. Verify the quote even when an offset still matches. Position-based row IDs can change when another paragraph moves.

Pin the named revision or exact draft digest. Keep an unpublished draft’s original excerpt. For a figure, preserve its logical identity, caption and byte digest. If its bytes would otherwise disappear, install them first at `review/evidence/<digest>.source` using exclusive creation. Validate before referencing, preview with the isolated renderer and publish referenced copies alongside the event. Inspect unreferenced copies separately after interruption. Posting never names a revision.

A changed draft can return HTTP 409 for an uncached figure. If the original bytes cannot be verified, keep the message pending and offer a new target. A replacement at the same path must never appear as the original.

## What commits a send?

The Mac can stop after writing a message but before sending the receipt. The [checkout command](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/CheckoutCommand.swift) can also save a message while the [service](../../Apple/Apps/MrReview/Tools/README.md#service-internals) is stopped. Both paths need the same answer when asked whether the message arrived.

Use the verified entry in the checkout as the record of success. The private SwiftData receipt can catch up. Here an **event** is one recorded action, such as posting a message, moving a highlight or reopening a discussion.

### Write records a reviewer can inspect

Build one reader and writer in [Portable](../../Apple/Apps/MrReview/Portable/README.md). Use `review/threads/<uuid>.md` per thread. Give each event a stable ID, actor, time, readable heading, fenced versioned JSON metadata and a quoted Markdown body. Prefix every body line and retain final newlines so pasted headings and code cannot impersonate metadata. Verify byte lengths, digests, preceding event and legal state transitions. Derive state from the validated sequence, starting open.

A request identifies the message and chosen action. An assignment identifies who may answer that request right now. Give each assignment a fresh ID, even on a move back to Batch. Expose both IDs for [phase 4 to check before posting](04-review.md#change-who-answers). Record an answer once and keep separate edit requests independent.

A thread can be open again by the time an old reply arrives. Tie assignments and replies to the particular opening or reopening. Reject new work from an earlier opening. Allow independent replies during the same opening. For decisions such as resolution or adoption, require the exact last event the actor saw.

### Check who is writing and where

Add local `discussion` and `guidance` list and apply commands. Accept bounded typed requests with text on standard input and return IDs and current versions. Share the implementation with authenticated reads and conditional POSTs on the existing review route.

Extend pairing with explicit owner write access. Existing read grants stay read-only. Derive the actor on the Mac. Clients cannot declare themselves agents. Recheck grant, registration and build after suspension before returning data or writing. Keep [phase 1’s](01-reader.md) session, size and path limits. Permit only known actions, with no arbitrary file writes, shell commands or credential access.

Pin the session to its checkout and branch. Include an opaque reference to that checkout, branch and series in the copied batch request. Keep local paths and device IDs out of Git. Anyone with filesystem access can still edit the files, so attribution here relies on the single-user checkout convention.

### Recognize a retry before appending

Use a stable opaque ID for each shared draft and a distinct version ID for each edit. A version belongs to one draft. Preserve both IDs across sync and retry. Starting an independent draft gives it fresh IDs even if someone pastes the same text. Two offline edits can share a parent and revision number. Two devices can also send one version under different operation IDs.

Under the [series lock](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/ArchiveFiles.swift), finish interrupted replacements first. Then check current access and look for the operation or shared send in verified events **before** allocating IDs or testing whether a new append would be allowed.

1. Bind the result to the verified actor, checkout, series, original target, action and exact input. Reject reuse of an operation ID with different input. Even with a fresh operation ID, verify the shared version against its saved text and destination. If only the action differs, show the transfer choice. Return the saved result for an exact retry.
2. For a new send, recheck placement and expected state. Return a conflict with the current authorized state if stale. Let the reviewer reload without losing the draft.
3. Record the thread and sent version together. A reply draft already identifies a thread. Apply the [two-device rules](#what-if-the-two-sends-disagree) under the same lock.

### Protect a direct edit during a save

Git and text editors can ignore the lock. Imagine an editor saving between our last check and our replacement. Our new file could parse perfectly while hiding someone else’s work.

- Stage a validated replacement outside discovery on the same filesystem. Use descriptor-relative access. Create a new file exclusively, or atomically exchange an existing file and retain the displaced copy.
- Before exchange, durably record the target, expected prior contents, replacement digest and displaced file location in the worktree’s Git administration directory. Keep that record across private resets.
- Under the lock, compare both files with the record and recheck branch and destination. Reconcile any interruption before reads, retries, dispatch or sign-off trust the installed event. Clear the record only after establishing the outcome durably.
- On mismatch or an uncertain destination, preserve both histories, report the unresolved conflict and withhold success.

### Let clients catch up

Extend [DeviceStore](../../Apple/Apps/MrReview/MrReviewCore/Sources/DeviceStore.swift) and the [service checkpoint](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/LibraryState.swift) for the persistent queue. Keep private drafts and pending sends outside Git and cache eviction. Before a voluntary reset, expose pending work and let the owner preserve it or explicitly discard it. Honor revocation.

After a verified save, reconcile the private receipt. Expose discussion and guidance digests separately through REST within each grant’s scope. Persist the checkpoint before sending change hints. Rescan on restart or after an offline command writes. Extend link generation and scene resolution for thread and note IDs. Check access even for detached targets.

## Keep a readable history

Use one Markdown file per stable note ID under `review/guidance/`. Share thread placement, events, lock, stale checks, durable writes and offline handling. Derive a promoted message’s backlink from the stored reference. A retry then has just one note creation to recover.

These shortened examples distinguish advice from an existing obligation.

```markdown
## g3 · Hint · Phase 08
Added by planning agent A on 2026-12-06 at “Build the shared library”.
See the existing RegionViewer target for Catalyst setup.
```

```markdown
## g4 · Requirement · Phase 08
Recorded by planning agent A on 2026-12-06 from Q-25 and R-31.
Bundle D3 and Dagre locally.
Acceptance in phase 08 should exercise a cached graph with networking disabled.
```

Append changes including reattachment, adoption, withdrawal and supersession. Retain the original wording. Record actor, time, prior event, reason and applicable replacement link. Verify the exact source version and scope before treating a cited obligation as binding.

### Which guidance applied to an older plan?

Advice can change without a word of the plan changing. Show guidance then and now, with a separate comparison. Say when an older revision has no record. Editing advice alone needs no named revision. Changing acceptance text follows [phase 2](02-history.md).

Keep notes outside the prose and named content inventory. Extend [prepare and record](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/Recording.swift) to capture references to the last expected guidance events and their digests. Recheck under the series lock and store those references in the revision inventory. Preserve decoding of existing format 1 entries.

On replay and export, validate each note’s history through the referenced event. Include referenced guidance and evidence in [Git export](../../Tools/CI/ci_review_history.py). Before reusing a cached [archive check](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/Archive.swift), verify those histories and evidence files even if `review/versions/` is unchanged. A later append is safe. Removing or rewriting captured material invalidates affected history and blocks sign-off.

Suppose the Mac records a revision, loses its receipt and then receives another note. An identical retry must still return the installed revision. Compare the request with the saved guidance references before checking today's notes. Reject a changed request or damage to the captured history.

## Inspect a pending send

If normal startup fails, a developer should still be able to inspect an offline queue and identify the draft, destination and pending operation. Extend the [DEBUG Inspector runtime](01-reader.md#persist-the-first-read) when the device starts holding work we cannot recover elsewhere.

Inspector supports deletion. Give it a protected, disposable copy with a capture time. Read a consistent local snapshot without starting sync. Put the copy in a separate directory and keep originals out of all configured file, defaults and recovery paths. Check pending erase requests from older builds before opening or deliberately resetting the store. Report data unavailable if a safe copy is impossible.

Apply [device access rules](SYNC.md#catch-up-without-a-gap). Restrict inspection to the permitted pairing and scope. Omit credentials and unnecessary message text. Exclude copies from sync and backup. Delete them after use or on detected revocation. A crash can skip cleanup, so discard stale copies before either runtime launches.

## How to check the result

### Follow a comment through the reader

On Catalyst and the iOS simulator, try both comparison sides with emphasis, links, repeated text, CRLF, decomposed accents, grapheme clusters and wrapped lines. Assert exact block bytes when possible. Force a mapping failure, cancel, then accept paragraph placement. Reopen the quote from Git. Duplicate the paragraph and verify ambiguity stays visible. Replace an uncached draft figure at the same path and exercise the missing-original fallback.

Check [native navigation](README.md#native-navigation-and-liquid-glass), keyboard and VoiceOver. Preserve selection and unsent text through layout changes, sheets, menus and dismissal. Reproduce the [focus illustration](README.md#read-just-the-focus-areas). Answer the middle hidden thread, return to the collapsed view and verify it still counts as open. Repeat with overlapping marks, a detached thread and a chat link. Remove the focus entry and find the thread again.

Post, restart offline, move and delete the target, reattach, reply, resolve as owner and reopen. Inspect Git at every step. Use fixtures for both message actions, including two requests in one conversation. Check counts after answering one, withdrawing the other and reopening. Confirm a copied thread cannot dispatch work. Hand these examples to phase 4.

### Interrupt every write

- Run both arrival orders in the diagram with separate authorized grants. Crash after installing the first event, lose its receipt, restart and retry both sends. Expect one thread, two ordered messages and stable IDs on both devices. Cover an existing reply target and a new thread with no server ID on either device.
- Repeat with the same version twice, competing actions for one version, two unsent edits, a revoked device and resolution between sends. Check each outcome against the table. Include a reopen before the delayed send.
- Reuse the version ID with a fresh operation ID. Change the bytes, target and draft ID in separate runs. Each must preserve the original and report the conflict.
- Race an app reply with an agent write and another window resolving. Pause around each durable write and race revocation, adoption and replay. Exercise duplicate events, pasted fences and fake headings, partial files and merge markers.
- Edit directly between reads, crash just after exchange and recover through the command with the service stopped. Repeat after a private reset and with a branch switch during exchange. Neither path may discard a conflicting file or acknowledge an unverified message. Document the limits with uncoordinated editors.

### Carry advice across devices and revisions

Check the proposed authority wording against [the owner’s guidance decision](README.md#guidance-decision) and the [decision table](04-review.md#who-can-make-a-decision) before enabling adoption.

Have an agent add a hint without a thread. Promote a reply to a requirement, lose the receipt, retry and resolve. Expect one linked note, both authors after a fresh clone and no change to thread counts from promotion.

Change scope on a second device while acceptance waits offline. Reject stale adoption. Move, duplicate and delete the passage. Reattach, withdraw and supersede notes. Recover history after a squash. Exercise valid appends and damaged captured histories. Inspect a guidance-only diff and hand it to phase 4.

Run the lost revision receipt example with a later note, a changed request and a rewritten captured note. Only the unchanged request with intact history can recover the original result.

### Check inspection and delivery

Queue a send beside an unsynced draft. Inspect offline, erase the copy and return to normal mode. The draft survives, inspection sends nothing and reconnect delivers once. Kill Inspector and revoke access in a separate run. Confirm cleanup on restart and denial once revocation is detected. Repeat for new kinds of pending work.

From the repository root repeat the [reader checks](01-reader.md#acceptance-and-verification), [service tests](../../Apple/Apps/MrReview/Tools/README.md#verification) including `./test MrReviewHostTests`, and independent exported-tree validation. Cover permission denial, interrupted reset and revoked device replay. Retain matched compact and wide captures, sample diffs, operation IDs and recovery results. Update commands, storage docs and templates. Review and publish before handoff.

## Scope and decision references

- [Stories](README.md#user-stories) US-02–04, US-09 and US-18 describe discussion, owner controls, message choices and [guidance](README.md#carry-guidance-into-implementation). See [requirements](README.md#requirements) R-05, R-06, R-08, R-19 and R-35.
- Apply the shared focus and sync rules (R-21 and R-28–30) to comments, drafts and sends here. The wider [Continue reviewing experience](README.md#continue-on-another-device) follows in later phases.
- [Original decisions](README.md#questions-and-resolutions) Q-01–06 and Q-26, [immediate replies](README.md#immediate-discussion-decision) Q-15 and [placement, sends and transfers](README.md#discussion-and-sign-off-decisions) Q-33–35 govern these choices.
- [Exclusions](README.md#not-required-and-explicitly-avoided) X-01–03 keep this phase local. Leave plan editing to agents. Keep plan code inert, publication explicit and GitHub review separate.

## Progress and resume point

December 6, 2026 · Q-15 adds per-message intent. Q-26 adds guidance from reviewers and agents. Refinement against the 01 reader and 02 recorder makes the tracked event decisive because private receipts can lag it. No implementation or model run yet.

**Ordering assessment.** No existing model covers this path. Reassess against the [shared invariants](README.md#ordering-and-recovery). With one serialized append, use the interruption checks above to verify one event per sent version across two clients, a crash and conflicting receipts. If a second store can independently accept a send, revisit [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) before choosing that design.

December 6, 2026 · Readiness review added recovery before trusting exchanged files, verification of captured guidance after later edits and a fallback for unavailable draft figures.

December 6, 2026 · [Q-33–35](README.md#discussion-and-sign-off-decisions) preserve the selected quote, distinguish edited sends from retries and carry assignment identity into 04. Hand off examples of a lost receipt, transfer away and back, and a reopened thread with stale work.

December 6, 2026 · The reviewer found the decisions hard to judge among implementation details. Moved the review experience and worked examples first, grouped the engineering checks and collected references above. The proposed behavior is unchanged.

Technical review clarified two retries. Check the original destination even when a second device supplies a new operation ID. Recover an installed revision against its captured notes so a later hint cannot invalidate a successful save.

December 6, 2026 · The owner requested execution of 03 and 04. Start with the comparison fixture on the accepted 02 implementation. Missing exact selection blocks that placement only. Keep delivery of immediate replies and sign-off in 04.

### Implementation and review evidence

December 6, 2026 · The reader now saves discussion through the Mac service. Start with the [owner pairing instructions](../../Apple/Apps/MrReview/README.md#leave-a-comment). A read-only pairing cannot edit or see private drafts. The [command guide](../../Apple/Apps/MrReview/Tools/README.md) covers working with the service stopped.

The shared [checkout writer](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/Discussion.swift) checks the series, destination and assignment under one lock. The verified event settles a lost receipt. The service and device keep private copies of work in transit. Neither can independently accept a post. The interruption tests exercise this ordering directly. We did not introduce a second decision maker or run a model.

- [Two-device exercise](../../Apple/Apps/MrReview/Tools/Tests/discussion_transport.rb) uses disposable grants and real HTTPS. Inspect the send, edited follow-up, repeated receipt, branch switch and revocation cases there. [Exchange tests](../../Apple/Apps/MrReview/Portable/Tests/MrReviewDocumentsTests/DiscussionTransactionTests.swift) interrupt the file replacement and reopen the checkout.
- [Reader recovery tests](../../Apple/Apps/MrReview/MrReviewCore/Tests/SessionRecoveryTests.swift) reopen a real device store after losing a receipt. The same operation returns the saved event. A sibling draft survives. Independent review found that a rejected send could hold the last copy of an older edit. Returning it to drafts now preserves that text.
- [Selection tests](../../Apple/Apps/MrReview/MrReviewUI/Tests/DiscussionSelectionTests.swift) cover both sides and paragraph consent. A simulator run caught a selection splitting a composed character. The reader now rejects that exact range. Review also separated the version a person read from the thread’s attachment and checked which passage an amended proposal would affect.
- The [phone conversation](../../Apple/Apps/MrReview/MrReviewUI/SnapshotTests/__Snapshots__/RevisionSnapshotTests/revisions.Discussion_iPhone_phone-compact-regular.png) and [wide margin](../../Apple/Apps/MrReview/MrReviewUI/SnapshotTests/__Snapshots__/RevisionSnapshotTests/revisions.DiscussionMargin_iPad_tablet-regular-regular.png) use the same illustrative lost-receipt question. The reply leaves it open.
- Inspector projects only queue metadata into memory. This removes the need for a disk copy, backup exclusions and crash cleanup. The [erase test](../../Apple/Apps/MrReview/MrReviewCore/Tests/QueueInspectionTests.swift) deletes the projection and reopens the original work.

On the implementation through `4e812e2f3`, `./test MrReviewHostTests` passed, including 40 portable tests. The simulator passed 48 tests across Core, UI and the app, plus nine image comparisons. The unsigned Catalyst build passed. The staged export verified five existing named revisions and all 17 Git lineage tests passed. Review also caught stale historical placement and oversized responses. The reader clears the old projection on a version change and the writer checks the response budget before installation. The local operator remains trusted. A separate editor can still change a file after verification. Recheck before publication.

A background refresh could briefly hold the series lock when a review write arrived. The writer now waits up to half a second before reporting contention. No write starts during the wait. The host suite passed with 42 document tests and 12 service tests after this fix.

**Remaining acceptance.** Exercise the installed Catalyst app, keyboard and VoiceOver with the owner pairing, including interrupted editing and return from a folded passage. The simulator tests and images cover only part of that walkthrough. Leave sign-off with the owner while the [earlier GitHub discussions](README.md#planning-checkpoint) remain open. The saved events, replay checks and owner controls are available for the independent work in 04.
