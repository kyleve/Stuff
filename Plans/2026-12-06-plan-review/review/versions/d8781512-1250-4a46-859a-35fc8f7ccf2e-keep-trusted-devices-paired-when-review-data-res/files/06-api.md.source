# 06 — Match builds and reset private state

- **Status** outline
- **Depends on** [05a — Physical phone trial](05a-phone.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

The Mac mini has a new build. Opening the old phone app should tell the owner exactly what to install. During private pre-release use we can update the service, CLI, desktop and phone together. Start checking builds in 01. Use this phase to rehearse a breaking update across the installed devices for [R-10, R-12, R-18, R-21, R-26 and R-28–30](README.md#requirements).

## Require the same build

Stamp each coordinated set of service, CLI and app artifacts with one exact Mr Review build ID. Generate it on the trusted build side. Editing a plan or switching the checkout being reviewed cannot change the installed build ID. Check that ID before processing review requests, upgrading a socket, forwarding local commands or replaying queued work. A missing or different ID stops the operation. Use a small fixed mismatch response so either side can explain the error before decoding review payloads. Show both IDs when known and which build to install. Keep authentication independent. A mismatch cannot authorize a direct store open or trigger erasure. Private stores may declare an incompatible format and require a reset. We can skip general review store migrations, support for mixed builds and downgrade guarantees.

## Reset private state

**Keep a trusted device paired when its review data changes.** For 0011 we retired the laptop grant and started the mini with a fresh identity. That required a new code. Today, resetting the laptop also deletes its Keychain entry. Resetting the mini deletes its identity and device grants. The [current commands](../../MrReview/Tools/README.md#continuity-and-recovery) still behave that way. Change them in this phase.

Consider a phone that sent “Use the system picker” immediately before losing its connection. The mini may already have posted the reply. The owner updates the mini and phone before their next sync.

| What changed? | What the owner sees when the phone returns |
| --- | --- |
| Only the build changed | Once the builds match, the phone reconnects and checks the original receipt under [ordinary recovery](SYNC.md#when-a-save-is-interrupted). |
| The owner cleared review data on the mini | The phone stays paired. It refreshes the thread, shows the saved text for comparison and waits for the owner to decide whether to send again. |
| Only the phone needed fresh storage | Warn before discarding local text. Reconnect with the saved credential and recover accepted work from the mini. The laptop continues uninterrupted. |
| The owner revoked the phone | Refuse its old credential even after a reset or rollback. Pair that phone again only if the owner wants to restore access. |

### Upgrade guidance

1. **Keep trust independently.** Reuse the same installation and private home. Protect the mini’s identity, loopback key and certificate, active owner grants and revocation records separately from disposable SwiftData. Keep the device’s Keychain credential, destination and trust information. Preserve the limits of the existing registration. A familiar hostname alone cannot identify a replacement service.
2. **Bring existing devices along.** Build a one-time upgrade path that understands the 0011 format. With the service stopped, take the owner lock and verify the source build and registration. Transfer eligible pairing records before clearing anything. Verify them before retiring the original. Test interruption and retry. Keep the ordinary CLI strict about mismatches. Never promote restricted credentials, restore a revoked grant from backup or copy trust into an unrelated checkout. Stop and explain if continuity cannot be verified. A locked Keychain, unknown credential or transient failure alone must leave local work intact.
3. **Choose the smallest reset.** Check storage compatibility separately from the exact API build. Compatible storage needs no reset. For incompatible review data, identify the affected store and warn about drafts, pending submissions, receipts, progress and private replies, even if unreadable. Offer time to copy or export them. Require confirmation. Stop workers and take exclusive ownership. Keep checkout files, uncommitted work and GitHub intact. Separate this action from forgetting a connection, revoking a device or deliberately replacing the service identity. Forgetting locally while offline cannot revoke access on the mini.
4. **Reject work from discarded storage.** Give a replacement store a fresh generation even on the same build. Bind queued actions and results to the generations that produced them. Check before effects and again after suspension. Retire old sessions, cursors and pending codes as appropriate. On reconnect, verify trust, then fetch an authorized snapshot before enabling writes. Keep surviving unsent text available for reconciliation. Never replay a stale operation under a new generation. A reset cannot undo accepted work.
5. **Recover uncertain outcomes.** Check the checkout or GitHub before repeating an action whose receipt was lost. If the result remains uncertain, ask the owner. An empty store cannot clear review obligations, authorize a submission or dispatch an agent.

## Refinement and proof

After 05a, specify the trust format, first upgrade from 0011, reset controls and recovery commands. Trace an offline phone reset through its first authenticated reconnect, including when the mini learns to reject the old device generation. Account for already accepted work and in-flight external effects. Document rollback that retains current revocations or requires fresh pairing if their continuity is uncertain.

- Upgrade paired 0011 devices in place. Exercise loopback and Tailscale, mismatches in both directions, socket reconnect and a stopped-service CLI from another build. Verify zero erasure on mismatch. Advance just the API build and prove compatible stores, drafts and receipts survive. Neither valid device should need a code once builds align.
- Run each row of the example. Repeat the service reset without changing builds. Delay a write and a refresh across reset. Verify one accepted reply, no automatic repeat and no stale mark, override or reminder. Interrupt reset and resume safely before accepting writes.
- Try a second device whose access was revoked, an unrelated registration behind the same name, deliberate local forget and full identity replacement. Verify exactly which installations need a code. Test a locked Keychain and a backup older than revocation. No test may silently widen access.
- Rebuild Home from authorized sources. Preserve Git discussions, review rules and focus areas. Show missing private progress as unreviewed. Resolve links to their exact authorized target or explain why it is unavailable.

## Resume point

December 8, 2026 · The owner accepted this change after the [0011 rollout](05a-phone.md#first-phone-download). Keep 06 at outline until the phone trial. Carry the tested instructions into [07](07-ios.md). The rollout proves the earlier full replacement path only.
