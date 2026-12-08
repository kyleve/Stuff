# 05a — Continue the same review on iPhone

- **Status** outline
- **Depends on** [04e — Review inbox](04e-inbox.md) and [05 — Private laptop access](05-tailscale.md)
- **Next** [06 — Rehearse an update](06-api.md)

On the train, choose **Continue reviewing** to reopen the diagram you were reading on the laptop. Post a question as the train loses signal. The phone can keep it queued across a restart. Only **Saved on Mac mini** means the comment reached the designated working tree and counts toward sign-off. Once connected, find the reply on either device.

The laptop already reviews over Tailscale. Pair the physical iPhone separately with the same Mac mini. Use a signed build that matches the service. Check the exact build on reconnect. Keep the mini running without a desktop window. In the examples below, use the laptop for the Mac app and the mini for the service, checkout and agent.

This trial covers [US-05 and US-06](README.md#user-stories) and [R-18](README.md#requirements). Reuse [05’s pairing and revocation checks](05-tailscale.md#offer-one-private-connection) on the phone. Test access across the worktrees selected in [04e](04e-inbox.md), including newly discovered plans. Record device, signing, network and interruption evidence separately from simulator results.

## Revoke each device independently

- The mini discovers all plans in an authorized checkout. Both paired devices see the whole configured library, including newly discovered plans. Pin live plans to the designated checkout, branch and series. A retired checkout, even at a reused path, cannot receive a pending reply.
- A pinned PR can open without a plan checkout. Keep its committed content distinct from live drafts, guidance, local discussions and associated PRs. Check every asset, link, result and metadata read. Discovering a relationship grants no access.
- Apply the same device check to socket hints, changes since a cursor, unsent drafts and handoff details. Revoke one device during a live subscription and during offline use. Stop disallowed updates on the mini immediately. Explain that a disconnected phone can retain cached material until it learns of revocation. On detection, clear revoked data and prevent pending operations from reaching a replacement session.
- Use the mini’s [active review settings](04b-diff-rules.md#which-rules-apply) on both devices. Keep temporary overrides on the mini, scoped to that PR. Neither committed settings nor previewing a proposal can grant access or change the permissions of the worker or paired device.
- Keep Git, `gh`, agent credentials and the reply worker on the mini. Let the owner disable remote questions. **Add to batch** stays the default. **Ask now** permits one scoped reply. Keep plan replies open in Git-backed files and code answers in private draft storage. Use the copyable batch handoff unless a separately authorized planning connection is available. Only the owner resolves plan threads. Require a separate preview and explicit submission for GitHub feedback.

## Refinement and proof

After 04e, use real laptop review sessions to refine the handoff. Verify development signing on an available physical iPhone. Use this trial to settle the device and distribution choices in [Q-09](README.md#later-decisions).

- Off the home LAN, pair the phone, follow a chat link and compare a dirty draft with a named revision. Exercise **Focus only**, reveal a hidden thread and verify its location on the laptop. Resolve it on the phone and check the unpublished file and completion result on the mini.
- Keep both apps open. Edit Markdown outside the app, push a commit and change GitHub feedback. Measure source discovery and device refresh separately. Confirm both clients converge without manual reload. Repeat during a Wi-Fi to cellular switch, with the phone asleep and with a missed hint.
- Queue an **Add to batch** comment offline, relaunch, reconnect and drop the save acknowledgement. Verify one durable comment, its status on both devices and no implicit dispatch or publication. Follow a bookmark with a partly written reply using **Continue reviewing**. Check the same passage opens with the receiving device’s own filters and the synced draft is available. Verify both versions survive a conflicting offline edit.
- Open the [v1 inbox](04e-inbox.md) away from home. Open a reply that needs a decision and snooze another on the phone. Verify the decision stays visible on the laptop and the snooze follows you. Disconnect, receive new activity on the laptop and reconnect. Check refresh time, outstanding actions and reminder recovery. Retire a PR from the shared library with the phone offline. Reconnect. Check the list, badges, cached alerts and old links for leaks.
- Exercise [R-26](04d-incremental-review.md). On the phone finish one file, skip a snapshot and stop halfway through another file. Change all three and reconnect. Resume on the laptop. Check the completed file opens against its last review, the snapshot returns in full and the unfinished file starts at the top of its full patch. Repeat in reverse with a partly read plan page. Revoke the phone. Once it reconnects, verify that only the laptop can still see the comparison, counts and excerpts.
- On a mixed PR, test a plan question and a private code question. Disconnect after acceptance and restart the service. Recover one reply per request. Prove that copying an excerpt keeps it private. Test explicit submission under [04c’s delivery rules](04c-code-discussion.md). Repeat code review with no plan checkout.
- Verify the same base revision, nested rule and temporary override on the phone and laptop. Expand a **Skim** preview on the phone and verify the original lines match the laptop. Preview a proposed rule that tries to collapse its own file. Verify that the settings change stays visible. Check that the default review stays intact and no extra repository data becomes accessible.
- Deny an unauthorized device, a replayed pairing, a forged identity, a revoked session during work, a PR outside the configured library and an unselected checkout. Exercise changed branches, retired checkouts, port reuse and loss of Tailscale. Disable remote access and confirm local operation and unrelated routes survive.

## First phone download

The owner requested distribution before the full phone trial. The existing app already targets iPhone, iPad and Mac Catalyst. Use the same source for all three. The iOS archive needs iOS 27.1 or later. Downloading can proceed while the mini and laptop still use 0006. Pairing requires both ends to use the same service build.

1. Land the [trusted InstallerKit registration](https://github.com/kyleve/Stuff/pull/695) on main. Verify the explicit Apple identifier `com.stuff.mrreview` and the phone registration on the distribution team.
2. From the updated main checkout on the signing Mac, run `./signing setup --app mrreview --pr 696 --dry-run`, then the same command without `--dry-run`. Keep the Team key and Match password local. This prepares the profile and enables distribution. The shared label also requests builds of other enabled apps present on the PR.
3. Check **App Dev Distribution** against the current head of [the app PR](https://github.com/kyleve/Stuff/pull/696). After **App Install Site** succeeds, verify the signed identity and commit in the [shared catalog](https://kyleve.github.io/Stuff/updates.json). Open the [PR channel](https://kyleve.github.io/Stuff/apps/mrreview/pr-696/) in Safari on the registered phone. Verify install and cold launch. The homepage lists main builds. The PR channel follows later pushes while the PR stays open and labeled.
4. Schedule the [mini and laptop upgrade](https://github.com/kyleve/Stuff/blob/ea9d7879ca7acb5104795fb380a7bf85dcc908aa/MrReview/Tools/Upgrade0011.md) separately. Preserve drafts and the old installation. Verify the matching private service and Mac update, then pair the phone over Tailscale. Keep private connection details out of public release metadata. Record the installation, upgrade and physical trial separately.

### Preparation evidence

At `ea9d7879c`, the unsigned device archive carried the expected InstallerKit metadata and excluded Sparkle. The unsigned Mac build retained Sparkle. `./test MrReviewTests` passed architecture checks and both app tests. A temporary profile setting selected manual distribution signing only for a physical iOS build. The registration passed 132 installer tests, four profile tests and twelve Ruby workflow tests. These checks leave signed publication, device launch and the upgrade unverified.

## Resume point

December 8, 2026 · Q-47 changes the phone trial to check outstanding actions and one shared bookmark per device and review.

December 7, 2026 · The owner moved laptop access ahead of PR review. The physical phone trial stays here so it can exercise the complete inbox and review handoff. Refine after 04e. No phone trial has run.
