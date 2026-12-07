# 03 — Keep the conversation attached

- **Status** ready
- **Depends on** [02 — History](02-history.md)
- **Shared context** [Mr Review sketch](README.md) and [sample Git diff](README.md#what-goes-into-git)

A reviewer selects a sentence, posts a question and closes the laptop. When they return, the agent may have replaced the entire paragraph. The question still belongs to the original words. Losing the highlight must never make the review look finished.

This step gives [US-02–04 and US-09](README.md#user-stories) the conversation and owner controls in [R-05, R-06, R-08 and R-19](README.md#requirements). [04](04-review.md) connects them to immediate replies, requested batches and completion under [Q-15](README.md#immediate-discussion-decision). Preserve [X-01 through X-03](README.md#not-required-and-explicitly-avoided) and [Q-01 through Q-06](README.md#questions-and-resolutions).

## Review focus

- [Saving from two devices](#save-a-draft-or-queue-a-send) After a lost receipt, does a retry find its message while an explicitly sent edit becomes a follow-up?
- [Anchors](#what-survives-an-edit) If exact mapping fails, can the reviewer see the quote and choose paragraph placement before posting?

## What the reviewer can do

- Select text across inline formatting or choose a whole figure, table or section. Offer an accessible comment action without requiring a mouse selection. Show highlights and margin conversations with two-way focus. On narrow screens open a focused thread and return to the passage.
- Reply, inspect the original, reattach, resolve or reopen. Distinguish people and agents. Keep resolved discussions searchable by browsing the full list. Filter by open, resolved or needing placement. Count across the series, including hidden pages and old versions.
- Show the **current conversation** alongside any version, with each message's revision context labeled. Historical prose stays immutable. Selecting deleted text in a comparison targets the older side. Never imply a later reply existed in an earlier revision.
- Confirm a save only after durable file replacement on the Mac. Label the destination explicitly, especially when the app is running elsewhere. Distinguish “Saving”, “Saved on Mac mini” and failure with retry that preserves typed text. Explain that review files will travel with the branch. Show commit and publication evidence only when known. Surface pending local changes even after the last resolution. Provide the exact batch request to copy, including an opaque reference to the originating checkout, branch and series. Keep the local path out of tracked content. Pin an open session to that checkout and branch. On a switch, stop writes, retain unsent text and ask the owner to reopen the right branch.

For [R-21](README.md#requirements), draw thread and focus marks independently, including when both cover the same text. Give each a label and separate keyboard action. A focus question becomes a discussion only when someone deliberately comments. Keep open counts and detached threads in reach across the full series. Show the relevant thread count on each collapsed gap or page. Following a thread temporarily reveals its exact passage and keeps any reply draft. Restore the prior view on return.

## Leave guidance

For [US-18 and R-35](README.md#carry-guidance-into-implementation), offer **Add guidance** wherever a reviewer can comment, plus a plan and phase action without a selection. Show the intended scope before saving. A note about a figure can apply to its enclosing phase. Store both the anchor and the chosen scope so moving the figure cannot silently redirect the instruction.

Choose **Hint**, **Preference** or **Requirement**. Show kind, text, author, human or agent role, source, scope and whether a decision is proposed or in force. Let an authorized planning or implementation agent add guidance on its own initiative through the same validation and storage path. It can leave a useful API reference even when nobody asked a question. Provide a local command for agents and native owner actions to adopt, amend or decline a proposal. Show the exact wording and scope before adoption. Apply the [authority rules in 04](04-review.md#use-guidance-during-work) from the first write. The immediate reply worker can suggest wording in a reply for promotion. Its only write remains that reply.

Use a margin note on a wide display and a labeled marker opening a native sheet on compact screens. Support keyboard and VoiceOver throughout. Offer a **Guidance** list across the series with filters for phase, kind, author and state. Include inherited notes, source links, earlier versions and items needing placement. Show notes inside collapsed ranges on request, then restore the fold. Keep them reachable in focus-only mode. A note needs no resolution and adds nothing to thread counts.

**Promote to guidance** copies a chosen message into an editable note. Preview wording, scope and kind. Keep the original speaker, thread, message and revision beside the promoting author. Derive the backlink from that reference so a retry needs only one durable creation. Promotion leaves pending replies, edits and resolution untouched. A resolved message can still be promoted. Limit promotion here to local plan messages suitable for the plan’s Git audience. Never silently copy a private PR draft.

When a note calls for a plan edit, offer **Include in next edit pass**. Preview the exact note version and affected scope. Saving guidance alone neither queues this request nor dispatches work. Show queued edits and proposals separately. Link back to the criterion and delivery evidence when available.

### Keep a readable history

Use one Markdown file per stable ID under `review/guidance/`. Reuse the [thread anchors](#what-survives-an-edit), attributed events, writer lock, stale checks, durable save and offline queue. Two shortened file excerpts show independent notes an agent can leave during planning.

```markdown
## g3 · Hint · Phase 08
Added by planning agent A on 2026-12-06 at “Build the shared library”.
See the existing RegionViewer target for Catalyst setup.
```

```markdown
## g4 · Requirement · Phase 08
Recorded by planning agent A on 2026-12-06 from Q-25.
Bundle D3 and Dagre locally.
Acceptance in phase 08 should exercise a cached graph with networking disabled.
```

Append edits, reattachments, adoption, withdrawal and supersession with actor, time, prior event, reason and replacement link where applicable. Preserve the original wording. The owner can edit, withdraw, reattach or supersede any note. Keep an adopted version effective until the owner explicitly replaces or withdraws it. Agents can maintain their own advice, propose changes to other notes and append evidence. Preserve owner decisions when an agent revises its advice. A changed proposal needs fresh acceptance. Show conflicts and lost anchors explicitly. Keep the old scope visible until reconciled.

Keep note events outside plan prose and the named content inventory. Extend [prepare and record](../../MrReview/Portable/Sources/MrReviewDocuments/Recording.swift) to bind the expected guidance event heads and digests. Recheck them under the same series lock. Store these references in the new revision inventory and validate their original event prefixes on replay and export. Extend [Git export](../../Tools/ci_review_history.py) to include referenced guidance and evidence. Continue decoding existing format 1 entries unchanged. Distinguish guidance then from guidance now. For earlier revisions with no record, say so. Compare note changes separately even at unchanged prose. Editing advice alone needs no named revision. Changing acceptance text follows [02](02-history.md).

Extend [archive verification](../../MrReview/Portable/Sources/MrReviewDocuments/Archive.swift) before reusing a cached result. Check each referenced prefix and evidence file even when `review/versions/` is unchanged. Test a valid later append, then rewrite or remove the captured prefix. The append preserves the old revision. Damage invalidates the affected history and blocks clearance.

## What commits a send?

Today [the service](../../MrReview/Tools/README.md#service-internals) owns grants and a private SwiftData checkpoint. The [checkout command](../../MrReview/Tools/Sources/MrReviewServiceCore/CheckoutCommand.swift) works even with the listener stopped. Both must see the same answer after a crash. Make a validated event in the working tree the durable result. The following implementation is proposed.

1. Build the codec and conditional append in [Portable](../../MrReview/Portable/README.md). Use one `review/threads/<uuid>.md` per thread and the same event grammar for guidance. Give each event a readable heading, fenced versioned JSON metadata and a quoted Markdown body. Prefix **every** body line, preserve final newlines and verify byte lengths, digests, prior event and legal transitions. Test pasted fences, fake headings, duplicates and partial writes.
2. Add local `discussion` and `guidance` list and apply commands. Accept bounded typed requests with text on stdin. Return IDs and current versions. Share them with authenticated reads and conditional POSTs under the existing review route. Extend pairing with explicit owner write access. Keep existing read grants read-only. Recheck grant, registration and build before returning data or writing after suspension.
3. Under the [series lock](../../MrReview/Portable/Sources/MrReviewDocuments/ArchiveFiles.swift), finish interrupted replacements as described below, then recover a matching operation or shared send. Bind it to the verified actor, target, action and exact input. Reject ID reuse with different data. For a new event verify current placement and preconditions. Require the exact observed head for decisions. Allow independent replies only within the same still-open lifetime. Return a conflict with current authorized state for stale input.
4. Stage the validated replacement outside discovery on the same filesystem. Use descriptor-relative access and exclusive creation or an atomic exchange retaining the displaced file. Before exchanging, durably record the target, expected prefix, replacement digest and displaced file location in the worktree’s Git administration directory. Keep this recovery record across private resets. Git and other editors ignore the lock.
5. Reconcile the private receipt and publish a separate discussion and guidance digest through grant-scoped REST catch-up. Persist the checkpoint before hints. Rescan after restart or a stopped-service write. Extend the link generator and scene resolver for thread and note IDs. Verify access even for a detached target.

A new event can pass validation even if the exchange displaced an unexpected edit. Under the lock, reconcile any attempt before reads, retries, dispatch or clearance can trust that event. Verify both files against the record. Clear it only after establishing the outcome durably. On mismatch preserve both histories and report an unresolved conflict. Test a direct edit followed by a crash immediately after exchange. Repeat recovery through the CLI with the service stopped and after a private reset. Neither path may acknowledge the unverified event.

## Save a draft or queue a send

Extend [DeviceStore](../../MrReview/MrReviewCore/Sources/DeviceStore.swift) and the [service checkpoint](../../MrReview/Tools/Sources/MrReviewServiceCore/LibraryState.swift) for the [persistent queue](SYNC.md#when-a-save-is-interrupted) under R-28–30. Keep shared private drafts and pending sends outside cache eviction and Git. Autosave, sync privately and preserve both sides of conflicting edits. A draft or an offline send leaves the open count unchanged. Before a voluntary reset, expose pending work and let the owner preserve it or explicitly discard it. Apply the existing revocation rules.

**One draft can produce two messages.** Suppose you start “Does retry survive restart?” on the phone. On the desktop you add “What if the Mac lost the receipt?” before the phone’s send appears. If you press Send on both devices, the Mac accepts the first arrival and posts the other version as a labeled follow-up in that thread. The original stays readable. If you only typed the edit, it stays private. This implements [Q-34](README.md#discussion-and-sign-off-decisions).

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

**Proposed identity.** Give a shared draft a stable opaque ID and each distinct edit a version ID that survives copying and retry. Concurrent offline edits can share a parent and a revision number, so distinguish the versions even then. Each device may use a different operation ID. Under the series lock, check the current grant and recover the thread and message from the durable events before allocating either. Bind them to the same verified owner, checkout, series and original destination. Keep device identifiers and private drafts out of Git.

| Input under the lock | Outcome |
| --- | --- |
| Same sent version and exact intent | Return its saved message, even after another append or a lost private receipt. Reuse of an ID with different input is a conflict. |
| Same version sent with a different action | Show the saved message and the conflicting choice. Offer an explicit transfer if still pending. Never post twice or start a worker from this conflict. |
| First send of a shared draft | Record its thread and version in the event. A reply draft already has a thread. |
| Another explicitly sent version of that draft | Append once in acceptance order. Preserve the full text, attribution, original target and chosen action. Give it its own message and request. Show which earlier message it follows. |
| Changed destination, ambiguous lineage or incompatible thread state | Preserve the pending text and explain what needs a decision. Never redirect a send, reopen a closed discussion or silently replace an assignment. |
| Independent drafts with identical words | Honor both sends independently. |

A follow-up enters the batch or requests an immediate answer only as the sender chose and when that action is available. A later send cannot edit the first message, inherit permission to dispatch or consume an earlier request. Recover existing results before testing whether a **new** append is allowed. Reject a stale follow-up after resolution, even if the thread has since reopened. Recheck the original target. Apply this rule only to local plan discussion. [Shared recovery](SYNC.md#when-a-save-is-interrupted) covers unsent drafts and other destinations.

Test both arrival orders with separate authorized grants. Interrupt after installing the first event, lose its receipt, restart and retry both sends. Expect one thread, two ordered messages and stable IDs on both devices. Repeat with the same version twice (one message), competing Batch and Ask now choices for one version (one message and a visible conflict), two unsent edits (no messages), a revoked device, and resolution between sends. Include a reply to an existing thread and a fresh thread with no server ID on either device.

## Inspect a pending send

Extend the [DEBUG Inspector runtime](01-reader.md#persist-the-first-read) when the device starts holding irreplaceable work. A developer should be able to queue a comment offline, relaunch into Inspector and tell which draft, target and operation are waiting, even if regular startup is failing.

Inspector supports deletion. For a store containing drafts or sends, show a protected, disposable local copy of the relevant records with its capture time. Build it from a consistent local read without starting sync. Keep it in a separate directory. Omit credentials and unnecessary message text. Keep the originals outside all configured file, defaults and recovery paths. Check pending erase requests from older builds before opening or deliberately resetting the store. Report unavailable data if a safe copy cannot be made.

Apply the [device access rules](SYNC.md#catch-up-without-a-gap) to inspection. Limit the copy to the permitted pairing and scope. Exclude it from sync and backup. Delete it after use or on detected revocation. A crash can bypass cleanup, so discard stale copies before launching either runtime.

Test an unsynced draft alongside a queued send. Inspect offline, erase the inspection copy and return to regular mode. Verify the original draft survives, inspection sent nothing and reconnect delivers the queued operation exactly once. Separately, kill Inspector and revoke access. Verify the copy is gone on restart and revoked content stays inaccessible once revocation is detected. Repeat when adding new kinds of pending work.

## One conversation, two actions

Use the [same composer](README.md#ask-now-or-add-to-batch) for an initial message and every follow-up. Make **Add to batch** the default, including for keyboard submission. Explain that plan discussion can be published later. **Ask now** requests a reply to this message alone. Keep it unavailable until [04](04-review.md#answer-one-question) can deliver it. Neither action changes the plan text.

Record the choice, request ID and message it refers to in the readable thread. Give each assignment a fresh ID, including a move back to the first handler. Bind it to the current open lifetime. Expose both IDs to [04’s conditional reply](04-review.md#change-who-answers). Keep the original question when someone adds a follow-up to the batch. Once immediate replies are available, let the owner transfer a pending question even during active work. Show the new handler and flag any draft edits that need review. If it only needed an explanation, mark that request answered once. A separate queued edit stays pending until handled or withdrawn. Never infer a request to edit from the wording of an immediate question or an agent suggestion. Let the owner withdraw an item while retaining the discussion.

Show pending batch items separately from open threads and unpublished changes. An answered thread can still count in all three places. Before resolving with work pending, identify what will be cancelled and let the owner confirm or go back. Reopening preserves history and requires a fresh request for cancelled work. Announce incoming replies in place without stealing focus, scrolling the page or losing a draft reply.

## What survives an edit

Extend [ProseMapping](../../MrReview/MrReviewUI/Sources/SelectableProse.swift) on the selected comparison side. Convert verified UTF-16 runs to ordered UTF-8 spans within the returned Markdown block. The reader can normalize line endings. Verify the exact bytes against that block on the Mac before claiming a precise selection. Keep the logical page, heading context, block digest, quote and neighbors. Row IDs depend on position.

**Offer paragraph placement.** Under [Q-33](README.md#discussion-and-sign-off-decisions), if the displayed selection cannot round-trip but its paragraph is certain, preview **Attach to this paragraph** with the selected words verbatim. Let the reviewer accept, select again or cancel with the draft intact. On acceptance, highlight the paragraph and label the quoted selection separately in the app and Git. Keep that quote through reattachment. Never invent offsets, silently widen a selection or use its quote alone to assert an exact match later. If even the paragraph is uncertain, keep the draft and ask for a target. For other block types retain the explicit whole-block action.

Show the original target at the top of the thread. Pin a named revision or the exact draft digest. For an unpublished draft retain the original excerpt. For a figure retain its logical identity, caption and byte digest. Install any otherwise unrecoverable bytes first under `review/evidence/<digest>.source` with exclusive creation. Validate before referencing, preview through the existing isolated renderer and publish referenced copies with the event. After interruption inspect unreferenced copies separately. Posting a comment never creates a named revision.

An uncached figure from a changed draft can return HTTP 409. Use only bytes verified against the original selection. When those bytes are unavailable, retain the pending message and offer an explicit new target. Test this with a replacement at the same path and check that the new figure never appears as the original.

Append attributed, dated events with stable IDs for messages, placement changes, resolution and reopening. Preserve multiline text and code without letting message content masquerade as metadata. Derive current state from validated events. Initial state is open. An agent reply never clears it. Require owner reopening before further discussion of a resolved thread. Keep the original target after reattachment.

| What happened | What Mr Review should do |
| --- | --- |
| Text moved intact | Restore the highlight only on a unique contextual match. Verify the quote even if an offset matches. |
| Text repeats, a figure changed or the page vanished | Show the original in “Needs placement”. Offer an explicit new target. Keep the same state and ID. |
| Two threads overlap | Let the reviewer reach each one without hiding either. |
| A message or state cannot be parsed | Identify the file, preserve its bytes and report review as unknown until repaired. |

Derive ownership on the Mac. A client cannot assert an agent identity. Reserve resolution for an explicit owner action. On a single-user checkout attribution is a workflow convention. Someone with filesystem access can edit Git files. Keep the server limited to known discussion actions, with the pairing, session, request size and path controls in [01](01-reader.md). No arbitrary file writes, shell commands or credential access.

## Implementation and verification

Start with a disposable two-revision comparison. Save a selected passage through the checkout command and reopen it via the service before adding queued writes. Then wire the native composer, shared drafts, guidance decisions and protected inspection. Check the proposed authority wording against [Q-26](README.md#questions-and-resolutions) and the [decision table](04-review.md#who-can-make-a-decision) before enabling adoption.

Verify selection across emphasis, links, Unicode and repeated text in the Catalyst app and iOS simulator. On both comparison sides include CRLF, decomposed accents, grapheme clusters and wrapped lines. Assert exact block bytes where possible. Force a mapping failure and test acceptance and cancellation. Reopen the quoted paragraph from Git, then duplicate it and verify ambiguity remains visible. Follow the [native navigation contract](README.md#native-navigation-and-liquid-glass) for inspectors, sheets, menus and dismissal. Preserve unsent text and selection when switching layouts. Check how to retain a deleted draft figure and distinguish it from a later one. These engineering choices do not change the owner decisions.

Exercise the app and agent writing to the same thread. Serialize under the series lock, re-read expected state and use operation IDs for retries. Reject stale actions with reload and draft recovery. Test interrupted replacement, lost acknowledgement, another window resolving during reply, direct file edits between reads and invalid merge markers. Switch branches during exchange and crash. Recheck the branch and target in recovery, preserve conflicting evidence and withhold success if the destination is uncertain. Never acknowledge a lost message or discard a conflicting file. State the limits of uncoordinated editors. Reassess ordering with [the shared invariants](README.md#ordering-and-recovery).

Reproduce the [focus illustration](README.md#read-just-the-focus-areas). Open the thread in the middle gap, answer it, return to the collapsed view and verify it still counts as open. Repeat with overlapping marks, a detached thread and a link from chat. Removing the focus entry must preserve the thread.

Demonstrate posting, restarting offline, moving and deleting a target, reattaching, replying, owner resolution and reopening. Inspect Git after each step. At this step the app saves discussion through the API. Dispatch arrives in 04. Exercise both message types with fixtures, including a conversation with two outstanding requests. Verify counts after answering one, withdrawing the other and reopening. A copied thread never dispatches work. Use the saved fixture for [04](04-review.md). Keep the experimental UI clearly labeled until the completion check works.

Rehearse an agent adding a hint without a thread and a reviewer promoting a reply to a requirement. Lose the acknowledgement, retry, then resolve the conversation. Verify one linked note, unchanged thread counts from promotion and visible authors after a fresh clone. Edit scope on a second device while acceptance is queued. Reject the stale action. Move, duplicate and delete the passage, reattach, withdraw and supersede notes. Recover the original history after a squash. Check a guidance-only diff in Git and hand the fixture to 04.

Repeat the [reader checks](01-reader.md#acceptance-and-verification), [service tests](../../MrReview/Tools/README.md#verification) and independent exported-tree validation. Include permission denial, interrupted reset and revoked device replay. Retain matched compact and wide captures, sample Git diffs, operation IDs and recovery results. Update commands, storage docs and templates. Review and publish before handing off.

## Progress and resume point

December 6, 2026 · Q-15 adds per-message intent. Q-26 adds guidance from reviewers and agents. Refinement against the 01 reader and 02 recorder makes the tracked event decisive because private receipts can lag it. No implementation or model run yet.

**Ordering assessment.** No existing model covers this path. One serialized append and the interruption above settle the receipt choice. Inject pauses around each durable write and race revocation, adoption and replay. If a second store can independently accept a send, revisit [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) before choosing that design. Check two clients, one crash and divergent receipts against the one-event guarantee for each sent version.

December 6, 2026 · Readiness review added recovery before trusting exchanged files, verification of captured guidance after later edits and a fallback for unavailable draft figures.

December 6, 2026 · [Q-33–35](README.md#discussion-and-sign-off-decisions) preserve the selected quote, distinguish edited sends from retries and carry assignment identity into 04. Hand off examples of a lost receipt, transfer away and back, and a reopened thread with stale work.

After execution authorization, start with the comparison fixture on the accepted 02 implementation. Missing exact selection blocks that placement only. Keep delivery of immediate replies and sign-off in 04.
