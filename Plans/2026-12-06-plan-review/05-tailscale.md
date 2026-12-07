# 05 — Review a plan on the laptop over Tailscale

- **Status** outline
- **Depends on** The working plan review paths in [03](03-discussion.md) and [04](04-review.md). Use this trial to finish their installed checks.
- **Next** [04a — Read a PR](04a-pr-reader.md)
- **Shared context** [Why the laptop comes first](README.md#laptop-first), [sync](SYNC.md) and [service ownership](01-reader.md#compose-the-mac-service)

Open a plan link on the laptop while the agent is editing on the Mac mini. Compare the draft with an earlier revision and ask why a paragraph changed. Close the laptop. The mini can finish the answer and save it beside the passage. When you reopen Mr Review, the answer is there and the thread is still yours to resolve.

![The laptop runs the Catalyst app. Tailscale carries private requests to the Mac mini, which owns the checkout and runs Codex. The phone joins later.](illustrations/private-review.svg)

## Review focus

- [What needs to be installed?](#use-two-machines) Can you review the next plan without opening a window on the mini?
- [Which service did I pair with?](#offer-one-private-connection) What happens if the wrong process takes the port after a restart?
- [What counts as working?](#try-a-real-review) Can we start reviewing 04a from the laptop before the phone or inbox is ready?

## Use two machines

1. On the **Mac mini**, run the Swift service against one designated checkout. Keep Git writes, the local command channel, agent credentials and [Codex setup](../../MrReview/Tools/Codex.md) there. No Catalyst app needs to be open on the mini.
2. On the **laptop**, install a signed development build of Mr Review for Mac Catalyst with working Keychain access. Use the same build as the mini. Verify signing for this laptop and document a repeatable install and update path. A local clone, a second service and InstallerKit distribution are unnecessary for this trial.
3. Pair the laptop through a trusted channel from the mini. Begin with read access to one plan. Enable owner writes explicitly before commenting. Keep the device credential in Keychain. Show the destination, access and connection state before sending. An app link can select a review within a pairing. It cannot change the server or grant access.

Keep the existing same-machine reader available over loopback. The [current app](../../MrReview/MrReviewCore/Sources/ReviewSession.swift) keeps one pairing. Disconnecting clears its local store. Before replacing a build or moving from read access to a write grant, reconcile pending sends and preserve private drafts. Verify the new pairing and revoke the old grant independently on the mini. Reject incompatible builds before replaying writes. Defer the full reset rehearsal to [06](06-api.md).

## Offer one private connection

Today the [listener](../../MrReview/Tools/Sources/MrReviewServiceCore/Listener.swift) checks a loopback address. [Pairing](../../MrReview/MrReviewCore/Sources/Pairing.swift) expects that address and the [transport](../../MrReview/MrReviewCore/Sources/Transport.swift) checks the service certificate. On the laptop, loopback means the laptop itself. Forwarding a port alone cannot satisfy these checks.

Keep the API bound to loopback on the mini. Make [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) opt-in, restrict the tailnet route to the owner and require a separate revocable app grant. Keep administration on the mini. Exclude public Funnel and LAN listeners. Ignore forwarded identity headers as proof of app authorization. Keep credentials, private names and paths out of Git, links and logs.

### How does the laptop recognize the mini?

Before sending a credential, the laptop must prove it reached the intended mini. Resolve [Q-07](README.md#later-decisions) before implementation.

Try [TCP forwarding](https://tailscale.com/docs/reference/tailscale-cli/serve) first so the app can verify the mini’s TLS identity end to end. Check support on the installed Macs. Design the advertised endpoint, certificate names, accepted host and port, and pin renewal together. Preserve local pairing.

If Serve terminates TLS instead, account for the different certificate and prove the intended backend before sending a credential. Review [public certificate name disclosure](https://tailscale.com/docs/how-to/set-up-https-certificates#machine-names-in-the-public-ledger) before requesting a public certificate. Never disable verification to make the trial pass.

### What access can the owner withdraw?

Compare a short-lived, single-use pairing invitation with the existing private credential exchange. Verify the selected mini out of band. Specify expiry, replay handling, listing, rotation and individual revocation. Require fresh approval for an unexpected identity.

Check grants on reads, figures, counts, writes, retries, subscriptions and agent dispatch. A hidden plan must stay hidden even when newly discovered.

Narrowing access stops updates on the mini immediately. A disconnected client may retain cached data until it learns of revocation. Then clear revoked data and prevent queued work from crossing into another pairing, branch or checkout.

## Run the same service under launchd

First prove one read and one write with the foreground command. Then add opt-in supervision for unattended use. Keep the same executable, registration and store. Begin with a per-user LaunchAgent. Document the signed-in account, trusted paths, Keychain and Codex availability, start, status, graceful stop and removal. Explain when login is required after reboot. The job owns restart. The service owns readiness and shutdown. Distinguish a locked Keychain or recovering store from a ready service, bound repeated failures and give a recovery step.

Check Serve’s lifetime independently. Prevent a surviving route from exposing a replacement process. Exercise crash during save, logout, reboot, port reuse and loss of Tailscale. Check that diagnostics omit private data even on failure. A second host or private command cannot bypass [exclusive store ownership](SYNC.md#what-swiftdata-stores). Pause supervision for stopped-service commands, then restart and verify their results on the laptop. Turning off sharing must preserve local review and unrelated Serve routes.

## Try a real review

Use the [04a proposal](04a-pr-reader.md) as the first review from outside the home LAN. These are acceptance checks for [US-05](README.md#user-stories) and [R-09](README.md#requirements).

| On the laptop | Evidence to look for |
| --- | --- |
| Open a chat link, compare a dirty draft with a named revision, focus a passage and comment on a figure. | The mini saves one readable event in the intended checkout. Nothing is committed or pushed automatically. Resolve it on the laptop and check the same decision on the mini. |
| Sleep the laptop during a send. Drop the acknowledgement, reopen and retry. Edit the plan on the mini while disconnected. | Distinguish **Waiting to send**, **Saved on Mac mini** and **Published**. Show agent progress separately. Authenticated REST catches up after missed WebSocket hints. Block the upgrade and verify reads, writes and polling still work. No duplicate comment appears. |
| Use **Ask now** and close the app. Reopen, then preview a separate batch. | With the original conversation available to Codex on the mini, one read-only fork answers. Closing the client leaves the service running. Copying a batch starts no work. Only an authorized handoff can request edits or publication. |
| Try the wrong build, another device, a stale invitation, a retired checkout and a revoked writer. | No unauthorized content, pending send or agent reply escapes. A temporary network loss preserves recoverable work. |

Try a link on a laptop with no local checkout. For published material, provide the pinned GitHub source. For an unpublished draft, label any absolute file path as available only on the mini and explain how to reconnect. Never imply an older published copy contains unpublished changes.

Allow the owner to disable remote questions. Explain that a linked question can share earlier conversation history and tracked text beyond the paired plan with the provider. A laptop-only conversation ID cannot supply history the mini cannot access. Keep batch collection usable when the agent is unavailable. Never silently substitute another conversation.

Repeat the keyboard, accessibility, discussion and decision checks from [03](03-discussion.md#implementation-and-review-evidence) and [04](04-review.md#implementation-and-review-evidence) here. Record the two builds, installation, network, restart and revocation results separately from simulations. Owner acceptance and unresolved threads still govern sign-off.

## Resume point

December 7, 2026 · The owner reviews on a laptop. Refine this outline next against the actual mini and laptop, settle Q-07 and review the setup and recovery steps before execution. Extend the same connection as each PR feature arrives. Multiple worktrees, the inbox and the [physical phone trial](05a-phone.md) can wait. This revision changes the plan only.
