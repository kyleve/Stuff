# 06 — Match builds and reset private state

- **Status** outline
- **Depends on** [05 — Private device trial](05-tailscale.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

## Summary

An older client could replay queued work against a Mac service that now interprets it differently.

1. **Require the service, command line and apps to use the same build.** Explain which installation needs updating before processing work.
2. **Reset private state only with explicit approval and a warning about lost drafts.** The checkout and GitHub stay untouched.

## Rehearsing a coordinated update

The Mac mini has a new build. Opening the old phone app should tell the owner exactly what to install. During private pre-release use we can update the service, CLI, desktop and phone together. Start checking builds in 01. Use this phase to rehearse a breaking update across the installed devices for [R-10, R-12, R-18, R-21, R-26 and R-28–30](README.md#requirements).

## Require the same build

Stamp each coordinated set of service, CLI and app artifacts with one exact Mr Review build ID. Generate it on the trusted build side. Editing a plan or switching the checkout being reviewed cannot change the installed build ID. Check that ID before processing review requests, upgrading a socket, forwarding local commands or replaying queued work. A missing or different ID stops the operation. Use a small fixed mismatch response so either side can explain the error before decoding review payloads. Show both IDs when known and which build to install. Keep authentication independent. A mismatch cannot authorize a direct store open or trigger erasure. Private stores may declare an incompatible format and require a reset. We can skip migrations, support for mixed builds and downgrade guarantees.

## Reset private state

1. Tell the owner which installation will reset and what can be lost, including drafts, queued sends, private replies, receipts, progress and pairings. Suggest finishing or copying important work first. Warn even when the old store cannot be read.
2. On explicit reset, stop affected workers and clear only the affected Mr Review private state and credentials under exclusive ownership. Leave the checkout, including uncommitted files, and GitHub untouched.
3. Start with fresh identities for reset state. An offline device reset cannot revoke its grant on the Mac or cancel work the Mac already accepted. Retire the old device grant on the Mac when pairing again. Leave other installations alone. A service reset invalidates old grants, cursors and pending replay across devices. Pair again, rediscover authorized reviews and fetch a fresh snapshot. Reject stale requests even if both ends still have matching builds.
4. If a receipt disappeared, check the actual thread or GitHub result before repeating an action. Ask the owner to reconcile uncertainty. Never infer clearance or dispatch work from an empty store.

## Refinement and proof

After 05, use actual build stamps and store locations to document the update and reset commands. Include the direct CLI path with the service stopped. It must recognize an incompatible store before using it.

Test mismatches in both directions over loopback and Tailscale, including a stale CLI. With matching builds, lose a reply acknowledgement and verify [normal recovery](SYNC.md#when-a-save-is-interrupted) after restart. Repeat with a deliberate reset while the phone is offline. Verify the saved reply survives once, the previous queue cannot replay, and old links open the exact authorized target or explain why it is unavailable. Then reset just the offline phone after a lost acknowledgement. Keep the desktop active. Retire the old phone grant, pair again and recover the accepted result without sending again. Test an interrupted reset before accepting new work.

Rebuild the inbox from authorized sources. The original focus areas, discussions and review rules should still be present in Git. Missing private progress must leave work visibly unreviewed. Reject late marks, temporary overrides and reminders from the discarded state.

## Resume point

The December 6 owner decision limits compatibility to matching builds on personal devices. Carry the tested install and recovery steps into [07](07-ios.md). Revisit compatibility before broader distribution. No update or reset has run.
