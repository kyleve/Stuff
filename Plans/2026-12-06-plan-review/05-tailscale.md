# 05 — Pair an iPhone with the Mac mini over Tailscale

- **Status** outline
- **Depends on** [04e — Review inbox](04e-inbox.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

## Summary

An iPhone can lose its connection to the review Mac just as the owner submits a question.

1. **Continue a review over Tailscale on a paired iPhone.** Local Mac review still works with Tailscale off.
2. **Keep unsent work across restarts.** Only a confirmed save on the Mac counts toward sign-off.

## Losing signal on the train

On the train, choose **Continue reviewing** to reopen the diagram you were reading on the Mac. Post a question as the train loses signal. The phone can keep it queued across a restart. Only **Saved on Mac mini** means the comment reached the designated working tree and counts toward sign-off. Once connected, find the reply on either device.

This is the first private device trial for [US-05](README.md#user-stories), covering [R-09, R-10, R-12 and R-18](README.md#requirements). Install the iOS build matching the Mac mini service and Mac Catalyst app. Carry the [exact build check](06-api.md#require-the-same-build) from 01 through the private connection. Both installations render natively. Extend the existing API to a paired device and retain all [scope boundaries](README.md#not-required-and-explicitly-avoided). Local Catalyst review must keep working with Tailscale disabled.

## Offer one private connection

Keep the API listener on loopback. Opt in on the Mac mini to [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) forwarding private HTTPS to that listener. Keep the endpoint in trusted app configuration. An app link identifies a destination within the paired service. It cannot select a server, enable sharing or supply credentials.

Extend the [sync design](SYNC.md) to the paired connection for [R-28–30](README.md#requirements). Both clients initiate connections to the same Mac service. Verify authenticated REST and the secure WebSocket upgrade through Serve on the actual tailnet. Block the upgrade in a test and prove REST polling and writes still work. Neither app needs a webhook.

Restrict the tailnet policy. Extend 01’s out-of-band pairing to verify the same service identity over HTTPS. A proposed flow has the owner initiate pairing on the Mac, compare a short-lived challenge on both devices and approve that device. Bind its revocable credential to this service. Refuse replay, expiry and an unexpected service identity. List paired devices and allow individual revocation. Resolve the mechanism in Q-07.

Recheck authorization on reads, writes, retries and queued work. A direct loopback caller can forge forwarded identity headers. Tagged devices may lack user identity. Never trust those headers alone. Protect session secrets on each device. Keep credentials, private addresses and machine paths out of tracked files, GitHub links and application logs. Review the proposed DNS name before requesting HTTPS. [Certificate transparency](https://tailscale.com/docs/how-to/set-up-https-certificates#machine-names-in-the-public-ledger) can publish it.

## Run the same service under launchd

Reuse [01’s Mac runtime](01-reader.md#start-and-stop-the-mac-process) and command from the trusted installation. Run `./mr-review serve` with the designated checkout and other authorized worktrees configured explicitly. Keep the tools in `MrReview/Tools`. The job owns process restart. The Swift service owns readiness, requests and shutdown. A running job can still be waiting on the Keychain or recovering its store. Show those states in local status. Limit repeated restarts on persistent failure and give the operator a recovery step.

Add opt-in `launchd` supervision for the Swift executable. Start with a per-user LaunchAgent on the Mac mini. Document login requirements, trusted executable and checkout paths, Keychain availability, setup, status, graceful stop, restart and removal alongside `./mr-review`. Keep foreground operation available. Exercise logout, reboot and a crash during a save. Suspend automatic restart for direct CLI access that needs [exclusive store ownership](SYNC.md#what-swiftdata-stores). Check [Serve's lifecycle](https://tailscale.com/docs/reference/tailscale-cli/serve) independently. Prevent a surviving proxy from exposing another process that reuses a port. Preserve unrelated routes. Document any login or recovery steps. Exclude public Funnel and a LAN listener.

Compare foreground and supervised runs against the same checkout and credentials. Verify service identity, actual readiness and reconnection after termination. Capture supervised stdout, stderr and logging sinks on success and failure. Check that none contains the fixture’s private paths, review text, links or credentials. Try a second foreground host and a private command during restart. Neither may bypass the store lock. Stop supervision, run the command directly, then restart and verify the result from both apps.

## Limit what the phone can reach

- The Mac discovers all plans in an authorized checkout. Apply the phone’s grants before returning any library or inbox results, including counts and newly discovered plans. Pin live plans to the designated checkout, branch and series. A retired checkout, even at a reused path, cannot receive a pending reply.
- A pinned PR can open without a plan checkout. Authorize its committed content separately from live drafts, guidance, local discussions and associated PRs. Check every asset, link, result and metadata read. Discovering a relationship grants no access.
- Apply the same grants to socket hints, changes since a cursor, unsent drafts and handoff details. Test narrowing access during a live subscription and during offline use. Stop disallowed updates on the Mac immediately. Explain that a disconnected phone can retain cached material until it learns of revocation. On detection, clear revoked data and prevent pending operations from reaching a replacement session.
- Use the Mac’s [active review settings](04b-diff-rules.md#which-rules-apply) on both devices. Keep temporary overrides on the Mac, scoped to that PR. Neither committed settings nor previewing a proposal can grant access or change the permissions of the worker or paired device.
- Keep Git, `gh`, credentials and the reply worker on the Mac. Let the owner disable remote questions. **Add to batch** stays the default. **Ask now** permits one scoped reply. Keep plan replies open in Git-backed files and code answers in private draft storage. Use the copyable batch handoff unless a separately authorized planning connection is available. Only the owner resolves plan threads. Require a separate preview and explicit submission for GitHub feedback.

## Refinement and proof

After 04e, inspect the local service and checkout handoff. Resolve [Q-07](README.md#later-decisions) for pairing and revocation. Test the discovery scope chosen in Q-08. Confirm development signing and installation on an available physical iPhone before relying on it. Use the trial to inform the remaining device and distribution choices in Q-09. Expand this outline with safe setup, teardown and recovery instructions.

- Off the home LAN, pair the phone, follow a chat link and compare a dirty draft with a named revision. Exercise **Focus only**, reveal a hidden thread and verify its location on the Mac. Resolve it on the phone and check the same unpublished file and completion result.
- Keep both apps open. Edit Markdown outside the app, push a commit and change GitHub feedback. Measure source discovery and device refresh separately. Confirm both clients converge without manual reload. Repeat during a Wi-Fi to cellular switch, with the phone asleep and with a missed hint.
- Queue an **Add to batch** comment offline, relaunch, reconnect and drop the save acknowledgement. Verify one durable comment, its status on both devices and no implicit dispatch or publication. Switch devices with a partly written reply using **Continue reviewing**. Verify both versions survive a conflicting offline edit.
- Open the [v1 inbox](04e-inbox.md) away from home. Read a reply and snooze another on the phone. Verify both on the Mac. Disconnect, receive new activity on the Mac and reconnect. Check refresh time, unread counts and reminder recovery. Limit the phone to one PR, then retire it. Check the list, badges, cached alerts and old links for leaks.
- Exercise [R-26](04d-incremental-review.md). Stop midway on the Mac. Resume on the phone, skip a snapshot and mark one hunk. Change both items and reconnect. On the Mac, verify both return with the right comparisons. While the phone has access only to the PR, check that it cannot see a private draft used for comparison on the Mac, even through a count or excerpt. Repeat after revocation.
- On a mixed PR, test a plan question and a private code question. Disconnect after acceptance and restart the service. Recover one reply per request. Prove that copying an excerpt keeps it private. Test explicit submission under [04c’s delivery rules](04c-code-discussion.md). Repeat code review with no plan checkout.
- Verify the same base revision, nested rule and temporary override on the phone and Mac. Expand a **Skim** preview on the phone and verify the original lines match the Mac. Preview a proposed rule that tries to collapse its own file. Verify that the settings change stays visible. Check that the default review stays intact and no extra repository data becomes accessible.
- Deny an unauthorized device, a replayed pairing, a forged identity, a revoked session during work, another PR and an unexposed live plan. Exercise changed branches, retired checkouts, port reuse and loss of Tailscale. Disable remote access and confirm local operation and unrelated routes survive.

## Resume point

The owner chose one app, an always-on Mac mini and optional Tailscale access. Resume after 04e. Record device, network, signing and interruption evidence separately from simulated checks. No service has been exposed.
