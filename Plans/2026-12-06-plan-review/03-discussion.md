# 03 — Keep the conversation attached

- **Status** outline
- **Depends on** [02 — History](02-history.md)
- **Shared context** [Mr Review sketch](README.md) and [sample Git diff](README.md#what-goes-into-git)

## Summary

Rewriting a passage can hide an unresolved question or make guidance appear to apply somewhere else.

1. **Keep conversations tied to the original text or figure.** Losing the highlight leaves the question open.
2. **Leave guidance with an explicit scope and source.** Promoting a message preserves its discussion.
3. **Distinguish pending work from a confirmed save on the Mac.**

## When the original paragraph disappears

A reviewer selects a sentence, posts a question and closes the laptop. When they return, the agent may have replaced the entire paragraph. The question still belongs to the original words. Losing the highlight must never make the review look finished.

This step gives [US-02–04 and US-09](README.md#user-stories) the conversation and owner controls in [R-05, R-06, R-08 and R-19](README.md#requirements). [04](04-review.md) connects them to immediate replies, requested batches and completion under [Q-15](README.md#immediate-discussion-decision). Preserve [X-01 through X-03](README.md#not-required-and-explicitly-avoided) and [Q-01 through Q-06](README.md#questions-and-resolutions).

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

Propose one file per stable ID under `review/guidance/`. Reuse the [thread anchors](#what-survives-an-edit), attributed events, writer lock, stale checks, durable save and offline queue. Two shortened file excerpts show independent notes an agent can leave during planning.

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

Keep note events outside plan prose and the named content inventory. From 03 onward record the current guidance event references and digests alongside each new revision. Distinguish guidance then from guidance now. For earlier revisions with no record, say so. Compare note changes separately even at unchanged prose. Editing advice alone needs no named revision. Changing acceptance text follows [02](02-history.md).

## Save a draft or queue a send

Extend the [SwiftData stores](SYNC.md#what-swiftdata-stores) with pending sends and receipts. Interrupt a save between the file write and the receipt. Verify a retry recovers the original event. Introduce the [persistent operation queue](SYNC.md#when-a-save-is-interrupted) and shared private composer drafts for R-29 and R-30. Autosave unfinished text locally and sync it privately through the Mac. A draft stays outside Git and the open count until explicitly sent and durably recorded. Keep exact targets and both versions of conflicting drafts.

When offline, distinguish a draft from a deliberate queued comment and show that neither has reached the checkout. Save pending operations across relaunch. On reconnect preserve both independent comments on a still-open target, recover an acknowledged event by ID and pause an unsafe replay for review. Check newer discussion before resolving. Test a lost acknowledgement, a changed target, a resolved thread and an interrupted cache reset with pending sends. Race two devices sending the same shared draft version. Reconcile under the writer lock using the shared send identity, including after a crash between the file write and private receipt. Verify one durable event per accepted send and no implicit publication.

## Inspect a pending send

Extend the [DEBUG Inspector runtime](01-reader.md#persist-the-first-read) when the device starts holding irreplaceable work. A developer should be able to queue a comment offline, relaunch into Inspector and tell which draft, target and operation are waiting, even if regular startup is failing.

Inspector supports deletion. For a store containing drafts or sends, show a protected, disposable local copy of the relevant records with its capture time. Build it from a consistent local read without starting sync. Keep it in a separate directory. Omit credentials and unnecessary message text. Keep the originals outside all configured file, defaults and recovery paths. Check pending erase requests from older builds before opening or deliberately resetting the store. Report unavailable data if a safe copy cannot be made.

Apply the [device access rules](SYNC.md#catch-up-without-a-gap) to inspection. Limit the copy to the permitted pairing and scope. Exclude it from sync and backup. Delete it after use or on detected revocation. A crash can bypass cleanup, so discard stale copies before launching either runtime.

Test an unsynced draft alongside a queued send. Inspect offline, erase the inspection copy and return to regular mode. Verify the original draft survives, inspection sent nothing and reconnect delivers the queued operation exactly once. Separately, kill Inspector and revoke access. Verify the copy is gone on restart and revoked content stays inaccessible once revocation is detected. Repeat when adding new kinds of pending work.

## One conversation, two actions

Use the [same composer](README.md#ask-now-or-add-to-batch) for an initial message and every follow-up. Make **Add to batch** the default, including for keyboard submission. Explain that plan discussion can be published later. **Ask now** requests a reply to this message alone. Keep it unavailable until [04](04-review.md#answer-one-question) can deliver it. Neither action changes the plan text.

Record the choice, request ID and message it refers to in the readable thread. Keep the original question when someone adds a follow-up to the batch. Allow the owner to move a queued question to immediate handling, showing that it will leave the batch. If it only needed an explanation, mark that request answered once. A separate queued edit stays pending until handled or withdrawn. Never infer a request to edit from the wording of an immediate question or an agent suggestion. Let the owner withdraw an item while retaining the discussion.

Show pending batch items separately from open threads and unpublished changes. An answered thread can still count in all three places. Before resolving with work pending, identify what will be cancelled and let the owner confirm or go back. Reopening preserves history and requires a fresh request for cancelled work. Announce incoming replies in place without stealing focus, scrolling the page or losing a draft reply.

## What survives an edit

Propose one Markdown file per stable thread ID under `review/threads/`. Put original page, heading context, exact quote with surrounding text or figure identity, and source revision at the top. For an unrecorded draft retain its digest and enough original excerpt or figure bytes to inspect the target later. A digest alone cannot recover a deleted figure. Avoid turning comments into named revisions.

Append attributed, dated events with stable IDs for messages, placement changes, resolution and reopening. Preserve multiline text and code without letting message content masquerade as metadata. Derive current state from validated events. Initial state is open. An agent reply never clears it. Require owner reopening before further discussion of a resolved thread. Keep the original target after reattachment.

| What happened | What Mr Review should do |
| --- | --- |
| Text moved intact | Restore the highlight only on a unique contextual match. Verify the quote even if an offset matches. |
| Text repeats, a figure changed or the page vanished | Show the original in “Needs placement”. Offer an explicit new target. Keep the same state and ID. |
| Two threads overlap | Let the reviewer reach each one without hiding either. |
| A message or state cannot be parsed | Identify the file, preserve its bytes and report review as unknown until repaired. |

Add authenticated discussion reads and conditional mutations to the Mac API. Bind each operation ID to the paired actor, exact target, input and expected state. Share validation and persistence with the local agent command. Derive ownership on the Mac. A client cannot assert an agent identity. Reserve resolution for an explicit owner action. On a single-user checkout attribution is a workflow convention. Someone with filesystem access can edit Git files. Keep the server limited to known discussion actions, with the pairing, session, request size and path controls in [01](01-reader.md). No arbitrary file writes, shell commands or credential access.

## Evidence needed for refinement

After 02, use the real reader's text mapping, figure identities and version layout to choose the anchor encoding and safe Markdown event grammar. Verify selection across emphasis, links, Unicode and repeated text in the Catalyst app and iOS simulator. Map native selection ranges to the same versioned source positions, including grapheme clusters and wrapped lines. Follow the [native navigation contract](README.md#native-navigation-and-liquid-glass) for inspectors, sheets, menus and dismissal. Preserve unsent text and selection when switching layouts. Check how to retain a deleted draft figure and distinguish it from a later one. These engineering choices do not change the owner decisions.

Exercise the app and agent writing to the same thread. Serialize under the series lock, re-read expected state and use operation IDs for retries. Reject stale actions with reload and draft recovery. Test interrupted replacement, lost acknowledgement, another window resolving during reply, direct file edits between reads and invalid merge markers. Never acknowledge a lost message or discard a conflicting file. State the limits of uncoordinated editors. Reassess ordering with [the shared invariants](README.md#ordering-and-recovery).

Reproduce the [focus illustration](README.md#read-just-the-focus-areas). Open the thread in the middle gap, answer it, return to the collapsed view and verify it still counts as open. Repeat with overlapping marks, a detached thread and a link from chat. Removing the focus entry must preserve the thread.

Demonstrate posting, restarting offline, moving and deleting a target, reattaching, replying, owner resolution and reopening. Inspect Git after each step. At this step the app saves discussion through the API. Dispatch arrives in 04. Exercise both message types with fixtures, including a conversation with two outstanding requests. Verify counts after answering one, withdrawing the other and reopening. A copied thread never dispatches work. Use the saved fixture for [04](04-review.md). Keep the experimental UI clearly labeled until the completion check works.

Rehearse an agent adding a hint without a thread and a reviewer promoting a reply to a requirement. Lose the acknowledgement, retry, then resolve the conversation. Verify one linked note, unchanged thread counts from promotion and visible authors after a fresh clone. Edit scope on a second device while acceptance is queued. Reject the stale action. Move, duplicate and delete the passage, reattach, withdraw and supersede notes. Recover the original history after a squash. Check a guidance-only diff in Git and hand the fixture to 04.

## Resume point

December 6, 2026 · Q-15 adds per-message intent. Q-26 adds guidance from reviewers and agents. Execution has not started. After 02, expand this file and 04 together with the observed selection and write tests, command contract, recovery steps and acceptance matrix.
