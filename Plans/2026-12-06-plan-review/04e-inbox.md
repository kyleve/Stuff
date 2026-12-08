# 04e — Start at the review inbox

- **Status** ready
- **Depends on** [04d — Incremental review](04d-incremental-review.md)
- **Shared context** [Inbox](README.md#start-at-the-inbox), [Q-21](README.md#inbox-decision) and [private access](05-tailscale.md)

You left a question about interrupted downloads, collected three edits for another plan and started reading a PR. The next morning the agent has replied, the edits still need you to request a batch and the PR has changed. Open Mr Review and see where you can help without reopening every conversation.

The **Inbox is the v1 home screen** for plan and PR review. Deliver [US-14 and R-27](README.md#requirements) on the laptop and over loopback here. Carry the same home to the phone in 05a–07. Preserve the [scope boundaries](README.md#not-required-and-explicitly-avoided).

## Review focus

- [Find the next PR](#find-the-next-pr). If only two members of a long stack still need work, can you see both without losing the stack order?
- [Read or snooze](#what-changes-when-i-read-or-snooze). Would a new reply still reach you after snoozing the previous one?

## Whose turn is it?

![Illustrative inbox. A reply needs the owner, a batch still needs requesting, a PR has work left, a worker is answering and a reminder is snoozed. Opening the reply reveals the original question.](illustrations/inbox.svg)

| Section | Why an item appears | Where it opens |
| --- | --- | --- |
| **Waiting on me** | A reply needs a decision, a thread lost its target, a request failed, or a saved batch still needs sending. | The exact reply, placement choice, recovery action or batch preview. |
| **Ready for review** | A plan or open PR is new, changed or partly read. | Start the review or [resume](04d-incremental-review.md) at the remaining work. |
| **Waiting on the agent** | An immediate question is queued or running, or a batch has confirmed acceptance and is still in progress. | The request and last confirmed status. |
| **Snoozed** | I set aside a particular item until a chosen time. | The same destination, with the reminder time and an option to bring it back now. |

Show the repository, review title, reason, source and relevant counts. Keep **All reviews** reachable, including quiet reviews. Offer a clear first step to select a review on an empty Mac. On an empty paired device, explain how to make a review available. Distinguish an empty selection, nothing due and an incomplete refresh.

A review can have several reasons at once. If a reply needs me while another request is running, show both. Count each distinct item once even if the same plan appears in two PRs. Group related activity without hiding its destinations. Keep a GitHub thread, a private code question and a Git-backed plan thread distinct. Use verified source state. A copied batch request has unknown delivery until confirmed. Show that uncertainty and the next check. Never infer that an agent is running from a saved comment.

Show [guidance](README.md#carry-guidance-into-implementation) changes separately from thread counts. Put a proposed requirement awaiting approval or a conflict needing a decision in **Waiting on me**. Open the exact note, even if its source thread is resolved. A hint needs no acknowledgement. Reading or snoozing a proposal cannot accept it.

## Find the next PR

Suppose a stack has five PRs. You finished the first three. The fourth has one changed file you previously finished and the fifth has never been opened. **Ready for review** shows the stack once with two remaining members, in parent order. Expand it or jump straight to either member. The fourth opens at what changed. The fifth starts with its summary and full patch. All five remain reachable in stack navigation. If the third gets a reply, it can need your attention without adding a file to the remaining count.

Include **all open PRs with remaining work** in enabled repositories, including drafts. A newly discovered PR can appear before anyone downloads its patch. Label it uninspected and show unknown totals until the inventory arrives. A partial refresh cannot certify completion. Keep unstacked PRs individually accessible. On incomplete membership show the PR on its own with an explanation. Preserve PR identity and progress when a stack splits, retargets or loses its parent. Closing a PR removes it from Ready after confirmation. Surface unresolved decisions, pending submissions and unpublished plan work independently.

Use recent relevant activity to order groups, with a stable repository and ID tie break. Keep members in verified stack order. Avoid moving the selected row during refresh. Count distinct remaining PRs in a stack, then show remaining file counts on each PR. Count a partly read file once until explicitly reviewed or skipped. Never add a rendered plan page and its raw diff together as a single progress percentage.

## Open the right thing

Use native split navigation on wide screens and push from the inbox on compact screens. Make it easy to return to the same row with scroll position and drafts intact. Keep inbox grouping out of document and diff order. Use the [shared controls](README.md#native-navigation-and-liquid-glass) and label counts and actions for VoiceOver.

Offer [Continue reviewing](SYNC.md#continue-on-another-device) on Home. Show the source device, time, review, location and progress. Restore the selected context and confirmed private draft on demand. Include a visible route to pending local sends and conflicts, even when the shared list is empty. A new synced location must never take over an active window.

An ordinary fresh launch opens the inbox. Preserve an active reading session on foreground return. Explicit chat links and notification taps open their checked destination directly. Reveal a folded target. For a moved or missing target, offer verified historical context or explain what is unavailable. Preserve the route back home. Never substitute an identically named plan in another checkout.

## What changes when I read or snooze?

- Track unread activity separately from open discussions and reviewed content. Mark only the events actually displayed as read, or let me explicitly mark them read or unread. Listing a row leaves it unread. A read reply can still need my decision.
- Let me set, change or cancel a reminder. Snoozing an item moves it out of the active group until due. New activity that needs attention appears immediately, even on that thread. On expiry, refresh the reason. If the work has already cleared, drop the obsolete prompt.
- Keep read state, reminders and snoozes private on the Mac alongside personal progress. Share across authorized devices after sync. Bind changes to the identity and version of the activity shown. A GitHub comment can be edited in place. A late read or snooze cannot swallow a newer reply or undo a newer reminder. Report an unconfirmed save and reconcile on reconnect.
- Reading, snoozing and opening a notification never mark material reviewed, start a batch, post, resolve or grant clearance. Keep open and snoozed blockers reachable from the review. Always run the [full sign-off checks](04-review.md#when-can-the-agent-declare-success), even with an empty inbox. Removing a review from discovery never removes a linked PR from those checks. If its status is unavailable, clearance remains unknown.

## Which reviews can appear?

Extend the [plan library](01-reader.md#serve-the-plan-library) into **All reviews**. Use the enabled repositories and PR discovery from 04a. Let the owner add or retire standalone worktrees on the mini. Show which registered checkout holds each shared conversation. The planning agent sets that destination in [04a](04a-pr-reader.md#save-the-first-plan-comment). Discover new plans within each selected checkout. Keep identically named series in different worktrees distinct. Preserve existing service-bound links and the one-review case. A code-only PR needs no checkout. Retiring a selection removes it from discovery and invalidates its old routes. Explain any pending private or unpublished work before removal. Keep the original records intact.

Derive rows from authorized plan files, requests, private drafts, review progress and GitHub reads. Check that the device is still paired and the source is still in the shared library **before** grouping, counts, badges and alerts. A visible PR cannot expose a private draft by association. Never enumerate arbitrary disk paths or every accessible GitHub repository. Keep Git and GitHub authoritative for their discussions. Rebuilding the list cannot write to either.

Use [REST catch-up and WebSocket hints](SYNC.md) for inbox changes. Refresh on open, on return, manually and while connected. Show the last successful refresh and individual source failures. An unavailable GitHub page cannot erase outstanding work or make a partial list look complete. Recheck access when opening any row. Clear inaccessible cached details and pending alerts on detected removal, sign-out or revocation.

## Notifications in v1

Offer opt-in native alerts per device for direct replies, decisions or failures needing the owner and due reminders. Ordinary pushes, new PRs and background refreshes stay quiet. Establish a baseline on first sync so old events do not generate a flood of alerts. Coalesce repeated observations. Use generic text and an opaque destination. Check access and freshness on tap. Reconcile pending reminders after sync. A disconnected device may still fire a previously scheduled reminder, so keep even that alert free of review details.

Use Apple's [permission guidance](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications) and [local scheduling](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app). Keep the inbox fully usable with notifications disabled. Explain that fresh activity can wait until the next successful refresh when the app is closed or offline. Keep local reminders in v1. [Remote push delivery](ROADMAP.md#notify-a-closed-app) is deferred.

For comparison, [Linear](https://linear.app/docs/inbox) separates reminders from unread activity and [Graphite](https://graphite.com/docs/review-pull-requests) offers navigation from a PR inbox.

## Build in this order

1. **Project activity on the mini.** Extend the service inventory with an authenticated, paged inbox. Key each reason by authorized source, stable item and observed version. Return its category, explanation, destination, last success and uncertainty. Count a shared conversation once by verified registration and thread, even when two PRs open different named versions. Keep each PR’s own remaining work separate. An unverified link cannot contribute private activity. Recompute from authoritative records after missed events, startup or repair. Keep known rows with a stale label on transient upstream errors. Hide inaccessible details on lost permission.
2. **Represent the actual handoff.** A queued local save belongs on its originating device until confirmed. Show a copied batch as awaiting confirmation. Only a worker receipt or verified work event can establish acceptance or progress. Open the original request to reconcile a busy, failed or uncertain attempt. Arrival of a reply changes whose turn it is even if the reviewed text is unchanged.
3. **Persist personal choices.** Store read versions, snoozes and due times separately from the rebuildable list. Use conditional writes, operation receipts and the device outbox. Keep the absolute due instant across time zone changes. On reconnect, expire only the matching reminder and recompute whether its reason still applies. Preserve per-device unsent work during a list rebuild.
4. **Make Home the ordinary root.** Extend the existing library window and scene routing. Add the stack groups, reasons, source health, All reviews and explicit handoff. Test direct launch, back navigation and two independent windows before adding alerts. Schedule or replace local notifications by opaque activity and version. Reconcile on foreground, clock changes, permission changes and catch-up. Deduplicate per installation. A stale tap must revalidate before showing details.

## Acceptance and verification

Run the [shared checks](README.md#how-to-build-and-check-each-pr-phase). Reproduce the five-member example on the laptop. Add a second repository, a new draft and a standalone PR. Split the stack, close the parent and interrupt membership refresh. Verify every outstanding PR stays discoverable once, a new reply stays independent and the active window remains in place.

1. Reproduce the illustration with a standalone plan, a shared plan linked twice and a code-only PR. Include a new reply on an otherwise fully reviewed item. Move a request through queued, failed, retried and answered states. Open every destination, including a detached thread and a folded hunk. Check counts and return navigation.
2. Race a read and a snooze against a new reply and an edit to an existing GitHub comment. Both updates must remain unread. Advance the clock, restart and replay a save. Verify the new reply survives, expired work returns once if still relevant and a snoozed open thread still blocks sign-off. Compare Git files and GitHub state before and after inbox actions.
3. Interrupt GitHub pagination, retire a checkout and reuse its path. Remove a linked PR with an open thread from the shared library. Verify the Mac still blocks sign-off without disclosing the private thread. Check partial, stale and empty states. Open an old notification. Test denied permission, duplicate refreshes and a reminder cancelled elsewhere. Compare a quiet push with a direct reply, a failed submission needing help and an overdue reminder. Verify only the latter three can alert.
4. Carry these cases through [the phone trial](05a-phone.md), [matching builds and resets](06-api.md) and [delivery](07-ios.md). Prove that counts and destinations agree across equally authorized devices and reveal nothing about excluded reviews.

## Progress and resume

December 8, 2026 · Revised Q-41 makes the registered checkout the source of shared activity. Open a merged planning PR and a later implementation PR in the reader. Verify one reply appears once and opens at its original target.

December 7, 2026 · The owner moved Home into v1 on December 6 and selected stack grouping in [the PR discussion](README.md#designing-pr-review). No implementation yet. After authorization and 04d, build the projection against actual worker, progress and GitHub records. Record results and publication here before the phone trial.
