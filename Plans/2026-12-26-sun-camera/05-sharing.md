# 05 — Approve a Mastodon post or export for Instagram

- **Status** outline
- **Depends on** [03 — Native Viewer](03-viewer.md)
- **Shared context** [Daylight](README.md) · [Publishing evidence](README.md#sharing-services)

## Summary

Choosing a favorite picture should give the owner control over exactly what leaves the private archive and where it goes.

1. **Prepare a post in Viewer.** Connect Mastodon accounts, select rendered stills or a movie, edit the caption and review the actual posts per account.
2. **Approve each post, then let the Mac send.** Only the approved exports go to the selected accounts. See a separate result for every post, including ambiguous outcomes.
3. **Post to Instagram by hand.** Save or share the media and copy the caption. No Instagram credentials, automated upload or public staging.

## What the owner approves

Suppose the owner picks two sunset stills for one Mastodon account and the movie for another. Viewer shows two separate previews with the destination server, account, audience, ordered attachments, caption and image descriptions. If the owner wants both sets on the same account, show the stills and the movie as separate posts. Let the owner approve or skip each. If a limit forces another split, show it before approval.

Prepare exports privately from the archived, camera-rendered stills or the on-phone movie. Remove location, device and incidental metadata. Show final crops, encoding and order. If something does not fit, explain the limit and offer a new preview. Approval covers what Daylight submits. A platform may transcode it. The Mac never gives the publisher a DNG, arbitrary file path or library access.

Manual export in Viewer hands the selected media to the system share or save action and offers **Copy caption**. External apps may handle multiple items differently. Show when a file was exported, with no claim that Instagram posted it. Neither exporting nor marking a sequence reviewed creates a delivery.

## The approval boundary

Editing a caption in another session can invalidate a preview. On the Mac, check the paired Viewer’s authority, reviewed revision, artifact identities and connected accounts together. Commit approval and one durable delivery per accepted post in one transaction. Unchanged repeated requests return the original results. A stale draft requires fresh approval. Preserve the approved files independently of later edits. A new account, changed bytes, changed text or different audience needs its own approval.

The Mac submits automatically after that commit, including if Viewer disconnects. Before each upload and status submission, including after waiting for media processing, recheck the authorized account and its connection. Block an unlinked or replaced account, even on retry. Record preparation, attachment processing, submission and remote receipt separately for each post. A partial failure cannot replay a success.

For example, a sunset may already be public when the connection fails before the response arrives. Show **Couldn’t confirm** even after restart and link to the original account. Let the owner record a matching post or, after checking that it is missing, explicitly approve a replacement. A definite rejection can be corrected and retried without guessing whether a post exists.

## Where provider differences belong

Keep account connection, capability checks, provider-specific preparation, upload, processing, submission and recovery behind a small provider boundary. The common workflow owns private drafts, approval, immutable exports, delivery identity and display of outcomes. Store only provider-specific checkpoints behind that boundary. Adding a provider must never enroll it in old approvals.

Start with Mastodon only. Use instance discovery and an authorization-code flow through the system browser. Keep the client secret and scoped credentials in the Mac’s Keychain. Bind the return to the initiating session, instance and state. Confirm the account before enabling it. Use instance media limits, upload approved bytes, wait for asynchronous processing, then publish with a stable idempotency key per post. The [documented window](README.md#sharing-services) is limited. Persist intent before a network submission that could succeed without returning a receipt.

Exercise a test-only alternative with a different attachment limit, processing sequence and receipt type. It should change neither the camera schedule nor archive ownership, approval decisions or Mastodon recovery. A real provider could still require new hosting or consent. Instagram export is a local action outside this interface.

## Evidence for refinement

Refine after [03](03-viewer.md) with real media dimensions, a reachable Mac and the selected Mastodon server’s advertised capabilities ([Q-19](README.md#q-19)). Resolve redirect handling without exposing the private Mac API. Decide recovery for uncertain results before claiming unattended publishing.

- Verify sign-in, rejection, revocation, token expiry, account switching and secret redaction. Exercise a read-only or Camera credential against every privileged action.
- Count outgoing media requests before approval, including uploads to create drafts. Expect zero. Race approval with edits, double taps, an account change and a restart. Unlink the account while a video processes and release the result. No status may follow. Check exact bytes, destinations and captions at the provider boundary.
- Simulate a lost request and a lost reply after success. Reopen Viewer after the server’s duplicate-protection period. Check that the owner can tell the difference between a saved receipt and an unresolved outcome. Retry a failed second post without repeating the first.
- Test saving a JPEG and MP4 and copying the caption on iPhone. Check for embedded metadata, denied access and cancellation. A real Mastodon test requires an owner-approved post on a chosen account.

## Requirements and limits

[US-06](README.md#user-stories) · [R-10 through R-12](README.md#requirements) · [Scope limits](README.md#scope-limits). The [daytime strip](04-daytime.md) is independent. No automatic best-shot selection, Instagram API, public photo URL or provider marketplace.

## Decisions and revisions

The [owner’s 2026-12-26 decision](README.md#daytime-and-sharing) narrows automation to Mastodon. Future integration remains exploratory under [STU-415](https://linear.app/kve/issue/STU-415/assess-a-second-automated-publishing-provider-for-daylight).

## Resume point

No implementation. Refine the actual login, payload and retry contract at [Q-19](README.md#q-19) after Viewer can read an archived sequence.
