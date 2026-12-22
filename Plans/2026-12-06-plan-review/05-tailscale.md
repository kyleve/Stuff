# 05 — Review a plan on the laptop over Tailscale

- **Status** executing
- **Depends on** The working plan review paths in [03](03-discussion.md) and [04](04-review.md). Use this trial to finish their installed checks.
- **Next** [04a — Read a PR](04a-pr-reader.md)
- **Shared context** [Why the laptop comes first](README.md#laptop-first), [sync](SYNC.md) and [service ownership](01-reader.md#compose-the-mac-service)

## Summary

A reviewer on a laptop needs to reach a plan and its discussion on the Mac mini away from home.

1. **Pair the laptop with the mini over Tailscale.** Each paired device gets owner access.
2. **Reopen the discussion after closing the laptop.** The mini can finish an answer while the reader is closed.

## Reading a plan away from the mini

Open a plan link on the laptop while the agent is editing on the Mac mini. Compare the draft with an earlier revision and ask why a paragraph changed. Close the laptop. The mini can finish the answer and save it beside the passage. When you reopen Mr Review, the answer is there and the thread is still yours to resolve.

![The laptop runs the Catalyst app. Tailscale carries private requests to the Mac mini, which owns the checkout and runs Codex. The phone joins later.](illustrations/private-review.svg)

## Review focus

- [What needs to be installed?](#use-two-machines) Can you review the next plan without opening a window on the mini?
- [Which service did I pair with?](#offer-one-private-connection) Would you recognize that entering the code gives this installation access to every review, including future plans?
- [What counts as working?](#try-a-real-review) Can we start reviewing 04a from the laptop before the phone or inbox is ready?

## Use two machines

1. On the **Mac mini**, run the Swift service against one designated checkout. Keep Git writes, the local command channel, agent credentials and [Codex setup](../../Apple/Apps/MrReview/Tools/Codex.md) there. No Catalyst app needs to be open on the mini.
2. On the **laptop**, install a signed development build of Mr Review for Mac Catalyst with working Keychain access. Use the same build as the mini. Verify signing for this laptop and document a repeatable install and update path. A local clone, a second service and InstallerKit distribution are unnecessary for this trial.
3. Connect the two machines to the owner’s tailnet. Restrict the mini’s HTTPS port to the owner in Tailscale policy. Check effective access, including broader existing rules. Leave remote access off until the owner chooses to share.

## Offer one private connection

Tailscale controls who can reach the mini. Pairing lets the owner retire one installation without disconnecting the laptop from the rest of the tailnet. Every paired app can act as the owner on every review the service offers, including plans added tomorrow. There is no account screen or permission picker. This replaces the earlier phases’ plan filters and read and write roles.

### Pair once

[Configure Serve](#connect-through-serve) once for the laptop. Repeat the exchange below for each installation.

On the mini or over SSH, run `./mr-review pair`. Copy the mini’s address into the app, check it against the terminal and enter the six digits. Name this installation so you can recognize it later. Explain full owner access before connecting. Next time, open a review link directly. Links can navigate within an existing pairing. They cannot supply secrets, switch servers or authorize an action.

```mermaid
sequenceDiagram
    actor Owner
    participant Mini as Service on mini
    participant App as Laptop app
    Owner->>Mini: Request a code locally
    Mini-->>Owner: Address and six digits, valid for five minutes
    Owner->>App: Check address, enter code and device name
    App->>Mini: Exchange once over verified HTTPS
    Mini-->>App: New random device credential
    App->>App: Save in Keychain
    App->>Mini: Authenticate reads, writes and live updates
    Owner->>Mini: Revoke this device by ID
    Mini-->>App: Close updates and refuse further requests
```

1. **Replace the old pairing format.** Change the shared API and exact build marker together. Keep one pairing in the app. Never upgrade an earlier restricted token to owner. For this transition from restricted credentials to owner access, reconcile sends, preserve drafts on both machines and use the old tools to retire the old installation. Document the explicit reset and fresh pairing. Leave a working older reader alone during development.
2. **Exchange the code.** Only the mini’s private command can issue one. Generate all six digits randomly, including leading zeroes. Accept a local code only on the pinned endpoint and a remote code only through Serve. Keep one outstanding code in memory. Replace it on reissue and invalidate it after five failed guesses across clients, five minutes of elapsed time, success or service restart. The mini consumes the first valid submission before issuing a token. Test simultaneous redemption, guessing, expiry during sleep and restart. Use a controlled clock and verify that at most one request succeeds.
3. **Remember the device.** Return a strong random token once. Protect the server verifier and check the current device on every request, retry, subscription and queued agent action. Keep tokens and codes out of URLs, logs and Git. If the reply is lost or Keychain fails, inspect `./mr-review devices`, retire any stranded entry with `./mr-review revoke ID` and issue a fresh code. Test two devices with the same display name.
4. **Withdraw access.** Stop updates and reject new work from the revoked device while its sibling continues. Preserve already accepted Git events. A disconnected laptop can retain cached content until it detects revocation. Then dismiss it, clear revoked data and prevent pending work from following a new pairing. Distinguish an outage or build mismatch from confirmed revocation. Test all three during a send and an active subscription.

Full access still ends at the configured library. Keep checkout and branch checks, explicit conversation binding, per-question consent and owner resolution. Pairing alone never starts a batch, selects a checkout or publishes a review. [X-01 and the other exclusions](README.md#not-required-and-explicitly-avoided) still apply.

### Connect through Serve

Keep the [local listener](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/Listener.swift) on loopback. For a same-machine app, `pair --local` supplies its exact address and certificate fingerprint. Verify that pin even on the first exchange.

For the laptop, opt in to [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) on the mini’s exact private HTTPS name. Review [public certificate name disclosure](https://tailscale.com/docs/how-to/set-up-https-certificates#machine-names-in-the-public-ledger) first. Use normal system trust and hostname verification for HTTPS and secure WebSockets. Certificate renewal for that name should work without pairing again. Refuse redirects, wrong names, invalid certificates and unexpected endpoints before sending secrets.

Serve terminates HTTPS. A proxy pointed at a spare TCP port could send credentials to whoever claims that port after a crash. Instead give Serve a dedicated HTTP Unix socket in an owner-controlled directory. Protect the directory and every parent against replacement for the life of the route. Avoid shared temporary paths and symlinks. Remove the route before reassigning the directory or DNS name. Keep the administrative socket separate. Check the expected proxy route for both HTTP and upgrades. Ignore forwarded identity as authority. Never enable Funnel or a LAN listener. Test hostile origins, missing credentials, wrong routing headers, stale sockets and attempts to reach local commands.

Verify the installed Tailscale edition can reach the socket. If sandbox restrictions prevent this, keep loopback working and report the blocked remote trial. Keep the route dedicated to Mr Review. Remove only that route when disabling sharing.

## Run the same service under launchd

First prove one read and one write with the foreground command. Then add opt-in supervision for unattended use. Keep the same executable, registration and store. Begin with a per-user LaunchAgent. Document the signed-in account, trusted paths, Keychain and Codex availability, start, status, graceful stop and removal. Explain when login is required after reboot. The job owns restart. The service owns readiness and shutdown. Distinguish a locked Keychain or recovering store from a ready service, bound repeated failures and give a recovery step.

Check Serve’s lifetime independently. Prevent a surviving route from exposing a replacement process. Exercise crash during save, logout, reboot, port reuse and loss of Tailscale. Check that diagnostics omit private data even on failure. A second host or private command cannot bypass [exclusive store ownership](SYNC.md#what-swiftdata-stores). Pause supervision for stopped-service commands, then restart and verify their results on the laptop. Turning off sharing must preserve local review and unrelated Serve routes.

## Try a real review

Use the [04a proposal](04a-pr-reader.md) as the first review from outside the home LAN. These are acceptance checks for [US-05](README.md#user-stories) and [R-09](README.md#requirements).

| On the laptop | Evidence to look for |
| --- | --- |
| Open a chat link, compare a dirty draft with a named revision, focus a passage and comment on a figure. | The mini saves one readable event in the intended checkout. Nothing is committed or pushed automatically. Resolve it on the laptop and check the same decision on the mini. |
| Sleep the laptop during a send. Drop the acknowledgement, reopen and retry. Edit the plan on the mini while disconnected. | Distinguish **Waiting to send**, **Saved on Mac mini** and **Published**. Show agent progress separately. Authenticated REST catches up after missed WebSocket hints. Block the WebSocket upgrade and verify reads, writes and polling still work. No duplicate comment appears. |
| Use **Ask now** and close the app. Reopen, then preview a separate batch. | With the original conversation available to Codex on the mini, one read-only fork answers. Closing the client leaves the service running. Copying a batch starts no work. Only an authorized handoff can request edits or publication. |
| Try the wrong build, an unpaired device, an expired code, a retired checkout and a revoked device. | No unauthorized content, pending send or agent reply escapes. A temporary network loss preserves recoverable work. |

Try a link on a laptop with no local checkout. For published material, provide the pinned GitHub source. For an unpublished draft, label any absolute file path as available only on the mini and explain how to reconnect. Never imply an older published copy contains unpublished changes.

Allow the owner to disable remote questions. Explain that a linked question can share earlier conversation history and tracked text beyond the open plan with the provider. A laptop-only conversation ID cannot supply history the mini cannot access. Keep batch collection usable when the agent is unavailable. Never silently substitute another conversation.

Repeat the keyboard, accessibility, discussion and decision checks from [03](03-discussion.md#implementation-and-review-evidence) and [04](04-review.md#implementation-and-review-evidence) here. Where an earlier check narrows a grant, revoke one of two owner devices and verify the other still works. Record the two builds, installation, network, restart and revocation results separately from simulations. Owner acceptance and unresolved threads still govern sign-off.

## Implementation and review evidence

The [eighth revision](review/versions/f76033d6-d4ee-484e-946a-ec2403044d63-pair-an-owner-device-with-one-short-code/README.md) records the design. [Pairing in #684](https://github.com/kyleve/Stuff/pull/684) introduces build `mr-review-0006`. It replaces restricted credentials on both routes. See [pairing and recovery](../../Apple/Apps/MrReview/Tools/README.md), [private setup](../../Apple/Apps/MrReview/Tools/Tailscale.md) and [the laptop build](../../Apple/Apps/MrReview/App/README.md).

Independent review caught a possible loss of offline comments. The same Serve name can point to a different checkout tomorrow. Its service can reject a token it has never seen. Keep the queue on that response. Only a matching build that recognizes a deliberately retired credential confirms revocation. An independent check swapped two registrations behind one hostname, restored the original and revoked the device. Only the last refusal carried the revocation marker, even after restart. Through 0011 the mini keeps retired hashes only until a full reset. Clear old devices separately if the registration has already been reset. [Phase 06](06-api.md) keeps revocations across review data resets.

- The host tests exercise expiry with a controlled clock, the shared guess limit, simultaneous redemption, both routes, hostile headers, private directory checks, revocation and recovery. The client tests distinguish a proxy failure, an unknown token and explicit revocation. A native redirect probe refused to forward pairing, read and socket requests.
- In an isolated trial a local HTTPS proxy forwarded requests to the real Unix socket using the installed Serve version’s header behavior. Two devices paired. A figure comment survived forced termination and retry as one event. The sibling kept access after revocation closed the first subscription. This trial used a test certificate and synthetic checkout.
- The signed Catalyst build verifies on the mini. Laptop provisioning and installation still need a check on that machine. The existing reader and registration remain on their earlier build.

Verification on the pairing branch used `mise exec -- ./test MrReviewHostTests` and repeated the host suite after the revocation fix. Nine renderer, six API, 51 document, 42 service and six adapter tests passed along with the three process suites. The Apple run passed 60 tests and three snapshot tests. Formatting, attribution and guidance checks passed. See the implementation PR for the commands and illustrative pairing screens.

### Optional startup at login

Follow [the LaunchAgent guide](../../Apple/Apps/MrReview/Tools/Supervision.md) after a foreground trial. `./mr-review launch-agent` prints a property list for inspection. The operator chooses whether to install it. The job uses the trusted binary directly. It starts at login and throttles retries after failures. Manage the Serve route separately.

In a temporary graphical login job we paired with a synthetic checkout, read a plan and rendered a Mermaid figure. A forced exit left the private socket behind. macOS restarted the job with the same registration, and the previous credential still worked. Export refused to open the live store, succeeded after unloading and the job resumed on request. We removed the test job. No persistent login item was installed.

Independent review reproduced a tool selection error when two directories both supplied gh. The generator now keeps their original search order. The regression check includes a trailing slash and rejects an executable that resolves into the separate data checkout.

### Live Serve trial on the mini

On December 7 the owner enabled HTTPS. We verified a trusted certificate for the mini’s private name using foreground Serve on port 443. The first request returned 502. The installed Mac App Store extension logged a permission error connecting to a socket under the home directory. We stopped before sending credentials. The owner created a private [runtime directory](../../Apple/Apps/MrReview/Tools/Tailscale.md#start-with-a-private-socket) and the same route there reached Mr Review. An anonymous read returned the expected 401 and build header.

All clients in this trial ran on the mini. A probe built from the app’s actual transport paired with six digits, read a synthetic plan and received the first WebSocket hint. Two more clients exercised code replay rejection, a build mismatch and a figure comment. The second saw the update. Retrying after a service restart produced one Git event. Revoking one credential left its sibling working.

We revoked the test devices, stopped the disposable service and verified the temporary route was gone. The owner’s runtime directory remains available. The existing reader stayed on its original checkout.

### Installed service

The mini runs build `mr-review-0011` as a per-user LaunchAgent. A pinned installation serves a separate, durable checkout of [the phase 05 branch](https://github.com/kyleve/Stuff/pull/685). Put edits and review replies in that checkout. Changes to main or another worktree do not appear automatically. Keep the branch and checkout stable while devices have pending work. The original local reader remains separate.

Serve now persists across sessions. A temporary installation read the live inventory of 30 plans through private HTTPS, opened this plan and rendered its architecture figure. We revoked that credential and checked the refusal. The owner chose to keep the existing policy for a personal tailnet after checking device membership and sharing. Recheck who can reach the service before adding users or sharing the mini.

On 0006 the first laptop pairing attempt left no credential on the mini. Tailscale showed the laptop offline. Once the owner connected Tailscale on the laptop, pairing succeeded and the mini listed one installation. The owner quit Mr Review, reopened it and read this plan without entering another code.

On December 8 the owner confirmed the laptop was ready to switch. We stopped 0006, verified private copies of the checkout and service storage, found no pending server drafts and revoked the old laptop grant. The [upgrade and rollback guide](https://github.com/kyleve/Stuff/blob/ea9d7879ca7acb5104795fb380a7bf85dcc908aa/MrReview/Tools/Upgrade0011.md) explains how to preserve the old installation. Restoring the backup can restore that grant.

The new login job uses fresh storage and a separate socket. It found the same 30 plans. We enabled Stuff, registered this plan and opened the five-file diff for #696 through the running job. The private HTTPS probe returned 401 with the expected 0011 header. We verified Mac build 3 against the previous Sparkle key and checked the served ZIP byte for byte. Its profile covers every Mac in build 2.

The owner chose review and batches. Ask now is off. Copy a batch request into the planning conversation when ready. After a reboot, sign in and check the [runtime directory and service](../../Apple/Apps/MrReview/Tools/Supervision.md#install-and-verify).

## Resume point

Open this plan on the paired laptop over Tailscale from outside the mini’s LAN. Then finish the installed 03 and 04 scenarios above. A linked Codex question still needs separate opt-in. Record network loss, locked credentials, logout, reboot and independent revocation. Keep 05 executing and leave sign-off open until that evidence and the owner’s review are available.
