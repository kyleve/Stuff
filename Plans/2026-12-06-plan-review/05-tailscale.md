# 05 — Review from another device over Tailscale

- **Status** outline
- **Depends on** [04c — Submit code comments](04c-code-discussion.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

Open a bookmarked HTTPS address on your phone away from home. The diagram includes the edit the agent just made on the Mac mini, even before a commit. Ask a question, close Safari and find the same open thread on the Mac. The screen should say **Saved on Mac mini** so you know where the comment lives.

This delivers [US-05](README.md#user-stories) and [R-09, private links for R-12 and combined review for R-18](README.md#requirements). Carry forward R-05–08 and [X-01–06](README.md#not-required-and-explicitly-avoided). The Mac mini is always on and the owner's devices already use Tailscale. The local workflow must still work with Tailscale turned off.

## Make one private address dependable

Offer Mr Review as an opt-in service on the Mac mini. Keep the listener on loopback. Use [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) to proxy a private HTTPS address to it. Keep the existing reader, checkout, thread files, writer and agent workflow. This phase should be useful in a mobile browser before a native app exists.

An always-on computer can still restart or lose a worktree. Give the owner a stable bookmark and a way to inspect, start, stop and disable this service independently of the agent session. At refinement, examine [Serve's lifecycle](https://tailscale.com/docs/reference/tailscale-cli/serve) and choose how to supervise the reader and reserve its destination. A surviving proxy must never expose a different process that inherits the port. Preserve unrelated Serve routes. Document when login or manual recovery is necessary after a reboot.

Pin each live plan review to an explicitly selected checkout and branch. Show the branch, plan and revision before accepting a local plan comment. A missing or replaced checkout should make an old link unavailable. Reusing the same folder name must never redirect a pending reply to another draft. Decide how many reviews to expose under [Q-08](README.md#later-decisions).

Have Mr Review produce the private HTTPS form of each [chat link](README.md#open-the-change-from-chat) from the configured origin. Verify that the destination belongs to this exposed review. Use it in the owner’s private chat when available. Keep the local fallback for an unexposed review. Never enable sharing to produce a link. After authentication, restore the requested page, revision and thread.

## Carry PR review over the same connection

Only expose PRs the owner selected on the Mac. A code-only PR needs no plan checkout. Grant access to the pinned PR content separately from access to any unpublished plan draft, local discussion or associated PR. Discovering an association grants no additional access. Without a separately exposed worktree, offer the permitted committed material and keep local plan actions unavailable. Show the pinned comparison, its plans, the owner’s effective rules and separate local and GitHub discussions. Protect source blobs and discussion endpoints with the same checks as the pages. Keep `gh` and credentials on the Mac. Require the authenticated owner’s explicit submit action for the exact GitHub payload. No remote command runner or generic GitHub proxy.

## Ask from the phone

Carry [R-19 and R-20](README.md#requirements) across the private connection. Keep **Add to batch** as the default for each plan message. Offer **Ask now** only to an authenticated owner authorized for the target and this action. Let the owner disable remote questions on the Mac without disabling reading. Check access again when picking up work and returning results. Revocation must block further access. Keep private code exchanges behind the same restrictions as private drafts. Remote permission to ask grants no batch publication authority. Use the copy handoff unless a separately authorized planning connection is available.

Each immediate request authorizes one reply at a permitted target. It chooses the worker, limits context to that review and owns delivery. Closing Safari must not lose an accepted request. Show the difference between a saved message, a pending answer and a failure. Reconnect to the original request before retrying. A plan reply lands in its tracked thread, still open and unpublished. A code reply stays private. The worker cannot edit the plan, resolve the thread or publish.

## Keep owner actions private

Limit network access to the intended owner with tailnet policy. Retain application authorization for private reads, writes and owner-only resolution. Tailnet membership alone is insufficient. The [Serve identity documentation](https://tailscale.com/docs/features/tailscale-serve) describes missing identity on tagged clients and the trust placed in the proxy. A direct loopback request can supply its own headers. Never accept such a header alone as proof of ownership.

At [Q-07](README.md#later-decisions), choose a revocable session or pairing mechanism that works on the owner's actual devices and will also support 06. Preserve session, browser anti-forgery and content isolation checks.

Check existing routes before enabling access. Give the reader an isolated browser origin and protect its session from other services on the host. Two paths on the same origin share browser privileges. Preserve the explicit local route. Keep credentials, private hostnames and machine paths out of plans, GitHub links and application logs. Check the proposed DNS name before certificate issuance. [Certificate transparency](https://tailscale.com/docs/how-to/set-up-https-certificates#machine-names-in-the-public-ledger) can make that name public even while access stays private.

Exclude public Funnel, a LAN listener, remote shell access, arbitrary checkout selection and remote Git credentials.

## What would demonstrate success

- With Tailscale enabled on a real phone away from the home LAN, follow the actual agent link from chat through sign-in, read the changed draft, post on its diagram and see the exact file change on the Mac. Obtain an agent reply in the usual requested batch. Resolve from the phone and verify the same completion check and pending Git publication.
- Exercise [review focus](README.md#read-just-the-focus-areas) in both views. Verify the selected plan revision and refreshed PR body supply their own highlights. Use **Focus only**, reveal a hidden thread and return to the full view. A focus link grants no access to unexposed content.
- On a mixed PR, open the plan, return to a folded code range and reveal it. Save a plan comment and prepare a code reply. Verify the first lands locally and only explicit submission sends the second to GitHub. Repeat with a code-only PR and no plan checkout. Deny access to another PR in the same repository and to an associated but unexposed live draft, including its figures, metadata and threads.
- Ask once from Safari, disconnect after acceptance and reopen after a service restart. Recover one reply at the original target. Repeat for private code. Exercise a disabled worker, revoked access while queued, missing worktree, changed branch and reused port. Verify that a saved batch comment never starts work.
- Verify denial from an unauthorized identity, a direct request with forged identity, a revoked session and outside the tailnet. Confirm that disabling remote access leaves local review usable and other Serve configuration intact. Record physical reachability separately from simulated failures.

## Resume point

December 6, 2026 · The owner chose Tailscale and confirmed the agent already runs on an always-on Mac mini. After 04c demonstrates both local workflows, inspect the actual session, server lifetime and checkout handoff. Resolve Q-07 and Q-08, document private setup and removal, and expand this outline with the checks above. No deployment has started.
