# 05a — Continue the same review on iPhone

- **Status** outline
- **Depends on** the [06 release](06-api.md), including the [faster reader](04f-performance.md) and [private laptop access](05-tailscale.md). Start once both updated devices pass the 06 installation checks. Outstanding laptop checks such as logout and reboot can stay open during this trial.
- **Next** [Verify delivery on both platforms](07-ios.md)

## Summary

A phone can lose its connection to the mini just as the reviewer sends a question.

1. **Continue a laptop review on the paired iPhone over Tailscale.** Keep the laptop’s own place in the review.
2. **Keep unsent work across restarts.** Distinguish a queued send from a confirmed save on the mini.

## Losing signal on the train

On the train, choose **Continue reviewing** to reopen the diagram you were reading on the laptop. Choose **Add to batch** on a plan question as the train loses signal. The phone can keep it queued across a restart. Only **Saved on Mac mini** means the comment reached the designated working tree. The open thread blocks sign-off until you resolve it. Saving does not publish it to GitHub. Request a batch when ready and read the reply on either device.

The laptop already reviews over Tailscale. Use the separate phone pairing established in 06. Use the signed InstallerKit release. Check the API version on reconnect. App build numbers can differ. Keep the mini running without a desktop window. In the examples below, use the laptop for the Mac app and the mini for the service, checkout and agent.

This trial covers [US-05 and US-06](README.md#user-stories) and [R-18](README.md#requirements). Reuse [05’s pairing and revocation checks](05-tailscale.md#offer-one-private-connection) on the phone. Test access across the worktrees selected in [04e](04e-inbox.md), including newly discovered plans. Record device, signing, network and interruption evidence separately from simulator results.

Use the physical iPhone and Mac to test the installed behavior. Record both build numbers. When you lose your place or a draft, capture what you expected to reopen and what actually appeared. Carry those examples into [07](07-ios.md). The owner settled [device coverage](README.md#later-decisions) early. The new navigation and iPad simulator checks can wait for 07.

## Revoke each device independently

- The mini discovers all plans in an authorized checkout. Both paired devices see the whole configured library, including newly discovered plans. Pin live plans to the designated checkout, branch and series. A retired checkout, even at a reused path, cannot receive a pending reply.
- A pinned PR can open without a plan checkout. Keep its committed content distinct from live drafts, guidance, local discussions and associated PRs. Check every asset, link, result and metadata read. Discovering a relationship grants no access.
- Apply the same device check to socket hints, changes since a cursor, unsent drafts and handoff details. Revoke one device during a live subscription and during offline use. Stop disallowed updates on the mini immediately. Explain that a disconnected phone can retain cached material until it learns of revocation. On detection, clear revoked data and prevent pending operations from reaching a replacement session.
- Use the mini’s [active review settings](04b-diff-rules.md#which-rules-apply) on both devices. Keep temporary overrides on the mini, scoped to that PR. Neither committed settings nor previewing a proposal can grant access or change the permissions of the worker or paired device.
- Keep Git, `gh`, agent credentials and the reply worker on the mini. Let the owner disable remote questions. **Add to batch** stays the default. **Ask now** permits one scoped reply. Keep plan replies open in Git-backed files and code answers in private draft storage. Use the copyable batch handoff unless a separately authorized planning connection is available. Only the owner resolves plan threads. Require a separate preview and explicit submission for GitHub feedback.

## Refinement and proof

- Off the home LAN, reconnect the phone, follow a chat link and compare a dirty draft with a named revision. Exercise **Focus only**, reveal a hidden thread and verify its location on the laptop. Resolve it on the phone and check the unpublished file and completion result on the mini.
- Keep both apps open. Edit Markdown outside the app, push a commit and change GitHub feedback. Measure source discovery and device refresh separately. Confirm both clients converge without manual reload. Repeat during a Wi-Fi to cellular switch, with the phone asleep and with a missed hint.
- Queue an **Add to batch** comment offline, relaunch, reconnect and drop the save acknowledgement. Verify one durable comment, its status on both devices and no implicit dispatch or publication. Follow a bookmark with a partly written reply using **Continue reviewing**. Check the same passage opens with the receiving device’s own filters and the synced draft is available. Verify both versions survive a conflicting offline edit.
- Open the [v1 inbox](04e-inbox.md) away from home. Open a reply that needs a decision and snooze another on the phone. Verify the decision stays visible on the laptop and the snooze follows you. Disconnect, receive new activity on the laptop and reconnect. Check refresh time, outstanding actions and reminder recovery. Retire a PR from the shared library with the phone offline. Reconnect. Check the list, badges, cached alerts and old links for leaks.
- Exercise [R-26](04d-incremental-review.md). On the phone finish one file, skip a snapshot and stop halfway through another file. Change all three and reconnect. Resume on the laptop. Check the completed file opens against its last review, the snapshot returns in full and the unfinished file starts at the top of its full patch. Repeat in reverse with a partly read plan page. Revoke the phone. Once it reconnects, verify that only the laptop can still see the comparison, counts and excerpts.
- On a mixed PR, test a plan question and a private code question. Disconnect after acceptance and restart the service. Recover one reply per request. Prove that copying an excerpt keeps it private. Test explicit submission under [04c’s delivery rules](04c-code-discussion.md). Repeat code review with no plan checkout.
- Verify the same base revision, nested rule and temporary override on the phone and laptop. Expand a **Skim** preview on the phone and verify the original lines match the laptop. Preview a proposed rule that tries to collapse its own file. Verify that the settings change stays visible. Check that the default review stays intact and no extra repository data becomes accessible.
- Deny an unauthorized device, a replayed pairing, a forged identity, a revoked session during work, a PR outside the configured library and an unselected checkout. Exercise changed branches, retired checkouts, port reuse and loss of Tailscale. Disable remote access and confirm local operation and unrelated routes survive.

## First phone download

The owner chose to retire the InstallerKit listing for [#696](https://github.com/kyleve/Stuff/pull/696) when consolidating the PRs. GitHub keeps the [original Mr Review release asset](https://github.com/kyleve/Stuff/releases/tag/installer-mrreview-pr-696-48138064064-1). While the mini still ran 0011, existing installs stayed on that version and fresh installs waited for the coordinated release. At that point the ongoing PR did not publish builds.

On December 8 the [InstallerKit registration](https://github.com/kyleve/Stuff/pull/695) merged. The owner ran signing setup on the laptop. We followed the published manifest, downloaded the IPA and verified its signature, bundle ID and source. The [first release](https://github.com/kyleve/Stuff/actions/runs/48138064064) is version 1.0 (1) from [ea9d7879c](https://github.com/kyleve/Stuff/commit/ea9d7879ca7acb5104795fb380a7bf85dcc908aa). It shares service build 0011 with Mac build 3 and the [installed mini](05-tailscale.md#installed-service). InstallerKit and Sparkle number their downloads independently.

The [06 handoff](../../Apple/Apps/MrReview/Tools/Upgrade0013.md) completed the one-time pairing. Reuse those credentials and the current [iPhone download](https://kyleve.github.io/Stuff/apps/mrreview/pr-714/) for this trial. Keep Tailscale connected for remote access except when deliberately testing interruptions.

## Resume point

December 10, 2026 · The owner confirmed a private review opened on the actual phone and Mac on API 0013. Still exercise a review off the home LAN, queue a comment offline, relaunch, and confirm it reaches the Mac once. Work on the follow-up viewers can proceed alongside this trial.

December 9, 2026 · Q-09 now fixes device coverage. Record build numbers, the interrupted task and the expected return location for any handoff problem. Reuse passing evidence in 07 when the relevant behavior is unchanged.

December 9, 2026 · Refine against the rehearsed 06 release. Repeat a compatible app update, verify pairing survives and measure [time to read and time to catch up](04f-performance.md) over Tailscale. Record laptop and phone evidence separately.

December 8, 2026 · Q-47 changes the phone trial to check outstanding actions and one shared bookmark per device and review.

December 7, 2026 · The owner moved laptop access ahead of PR review. The physical phone trial stays here so it can exercise the complete inbox and review handoff. Refine after 04e. No phone trial has run.
