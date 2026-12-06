# 03 — Keep the conversation attached

- **Status** outline
- **Depends on** [02 — History](02-history.md)
- **Shared context** [Mr Review sketch](README.md) and [sample Git diff](README.md#what-goes-into-git)

A reviewer selects a sentence, posts a question and closes the laptop. When they return, the agent may have replaced the entire paragraph. The question still belongs to the original words. Losing the highlight must never make the review look finished.

This step gives [US-02–04 and US-09](README.md#user-stories) the conversation and owner controls in [R-05, R-06, R-08 and R-19](README.md#requirements). [04](04-review.md) connects them to immediate replies, requested batches and completion under [Q-15](README.md#immediate-discussion-decision). Preserve [X-01 through X-03](README.md#not-required-and-explicitly-avoided) and [Q-01 through Q-06](README.md#questions-and-resolutions).

## What the reviewer can do

- Select text across inline formatting or choose a whole figure, table or section. Offer an accessible comment action without requiring a mouse selection. Show highlights and margin conversations with two-way focus. On narrow screens open a focused thread and return to the passage.
- Reply, inspect the original, reattach, resolve or reopen. Distinguish people and agents. Keep resolved discussions searchable by browsing the full list. Filter by open, resolved or needing placement. Count across the series, including hidden pages and old versions.
- Show the **current conversation** alongside any version, with each message's revision context labeled. Historical prose stays immutable. Selecting deleted text in a comparison targets the older side. Never imply a later reply existed in an earlier revision.
- Confirm a save only after durable file replacement on the Mac. Label the destination explicitly, especially when the app is running elsewhere. Distinguish “Saving”, “Saved on Mac mini” and failure with retry that preserves typed text. Explain that review files will travel with the branch. Show commit and publication evidence only when known. Surface pending local changes even after the last resolution. Provide the exact batch request to copy, including an opaque reference to the originating checkout, branch and series. Keep the local path out of tracked content. Pin an open session to that checkout and branch. On a switch, stop writes, retain unsent text and ask the owner to reopen the right branch.

For [R-21](README.md#requirements), draw thread and focus marks independently, including when both cover the same text. Give each a label and separate keyboard action. A focus question becomes a discussion only when someone deliberately comments. Keep open counts and detached threads in reach across the full series. Show the relevant thread count on each collapsed gap or page. Following a thread temporarily reveals its exact passage and keeps any reply draft. Restore the prior view on return.

## Save a draft or queue a send

Introduce the [persistent operation queue](SYNC.md#when-a-save-is-interrupted) and shared private composer drafts for R-29 and R-30. Autosave unfinished text locally and sync it privately through the Mac. A draft stays outside Git and the open count until explicitly sent and durably recorded. Keep exact targets and both versions of conflicting drafts.

When offline, distinguish a draft from a deliberate queued comment and show that neither has reached the checkout. Save pending operations across relaunch. On reconnect preserve both independent comments on a still-open target, recover an acknowledged event by ID and pause an unsafe replay for review. Check newer discussion before resolving. Test a lost acknowledgement, a changed target, a resolved thread and an interrupted cache reset with pending sends. Race two devices sending the same shared draft version. Reconcile under the writer lock using the shared send identity, including after a crash between the file write and private receipt. Verify one durable event per accepted send and no implicit publication.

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

## Resume point

December 6, 2026 · Q-15 adds per-message intent to immediate local persistence and owner resolution. Execution has not started. After 02, expand this file and 04 together with the observed selection and write tests, command contract, recovery steps and acceptance matrix.
