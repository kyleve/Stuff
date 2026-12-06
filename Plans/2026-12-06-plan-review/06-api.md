# 06 — Keep reviews working across independent upgrades

- **Status** outline
- **Depends on** [05 — Private device trial](05-tailscale.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

A phone sends a reply and loses its connection before the acknowledgement. The Mac app already shows the reply. The owner upgrades the API before the phone reconnects. The older app must be able to discover what happened or report uncertainty without posting again.

The API starts in 01 and gains operations with each feature. Here, harden that working contract for independently installed versions of the service and the same app on iOS and Mac Catalyst. This covers [US-05 and US-06](README.md#user-stories), especially [R-10, R-12 and R-18–22](README.md#requirements). Preserve the [exclusions](README.md#not-required-and-explicitly-avoided) and CLI operation without a running app.

## What must survive an upgrade?

Keep [R-23’s](README.md#requirements) Swift host and shared Swift wire types. Test the actual versioned JSON for document blocks, stable IDs, focus and bounded figure data. Building both ends against today's types cannot catch incompatibility with an installed app. Retain payloads from supported earlier builds and decode in both directions. Native layout and controls stay in the app.

Document supported combinations and how a client discovers available operations. Distinguish an incompatible service, revoked access, unreachable Mac and retired review. Allow safe supported reads when possible. Disable unsafe actions and identify what needs updating. An older client must never treat unknown discussion state as clearance.

Exercise [R-28–30](README.md#requirements) against the [sync design](SYNC.md) introduced locally. Upgrade with two clients on different cursors, one offline with queued writes and one receiving WebSocket hints. Both must recover through authenticated REST even when their live connections fail.

| Boundary | Evidence to require |
| --- | --- |
| Destination | Round-trip old [app links](07-ios.md#open-a-review-from-chat), including the expected draft digest, after upgrade and pairing. Never redirect missing content to another checkout, revision or server. |
| Native reading | Return consistent page, figure, reason and comparison data with stable text and figure targets. Resolve the same selection across layouts, including a detached thread. |
| PR review | Pin repository, PR, comparison, path, side and range. Preserve the complete inventory, original coordinates and separate permission for unpublished plans. Test a code-only PR. |
| Focus and folds | Keep plan reasons tied to their revision. Refresh a changed PR body even at the same head. Return placements, unplaced reasons, counts and all thread targets. Preserve [explicit reveals and focused ranges](04b-diff-rules.md#when-focus-meets-criticality) when applying importance. |
| Inbox | Keep [04e](04e-inbox.md) activity identities, per-source freshness, access limits and exact destinations across versions. A client without inbox support can still open an authorized review. It cannot reset unread state or reminders. |
| Status | Report local saves, commits and verified publication separately. Keep the agent's live checks for sign-off. A disconnected client can show dated evidence. |
| [Guidance](03-discussion.md#leave-guidance) | Preserve scope, authorship, decision authority, version and evidence across upgrades. Reject a stale acceptance after a proposal changes. A client that cannot interpret guidance cannot overwrite it or claim clearance. |
| Handoff | Migrate private drafts and saved locations with their exact revision, target, visibility and destination. An older app that cannot restore a filter or expanded range explains the limit. It cannot erase the other device's context. |

For [R-25](README.md#requirements), evaluate path and content regex rules once on the Mac. Identify the pinned base tip, applicable root and nested `.mrreview/review.toml` files, winning rule and any temporary PR override. Return each effective level, reason and diagnostic in original diff order. Include the override revision in the response identity and advance it even on reset. Label an explicit head preview with its own source. Keep it separate from active results, including cached responses.

A temporary override can survive app restarts on the Mac for the open PR. Revalidate on refresh and clear it on reset or PR closure. Test both devices after a reset, including a late response from before reset at identical Git revisions. Exercise a changed base with the same head and merge base, a late preview and an older app that cannot interpret **Skim**. Keep affected changes visible on uncertainty. For a supported compact preview, preserve original coordinates and access to omitted context in the same comparison. Review settings can never authorize requests.

## Recover work without repeating it

Run compatibility fixtures through the [Mac service library](01-reader.md#compose-the-mac-service) and its adapters. Compare direct and forwarded local commands with equivalent authority. Include denied cases for paired clients. When upgrading a supervised host, test an older local command meeting a newer service. Fail explicitly on incompatible commands and preserve pending operations. A version mismatch cannot grant direct access to an occupied store.

Retain one authority on the Mac for validation, authorization, placement and writes. Keep [03’s writer rules](03-discussion.md) across app and CLI use. Recheck permission even on status reads and retries. Bind each operation ID to actor, destination, expected state and exact input. Return the recorded result for an identical retry. Reject conflicting reuse or stale new actions while preserving typed text.

Define how long results survive, including restarts and upgrades. If an outcome cannot be established, make reconciliation explicit before retry. Test storage migration and interrupted upgrades against earlier files and outstanding requests. Preserve readable Git history and document a safe recovery route if downgrade is unsupported.

Compare recovery with a fresh authorized read. Drop, repeat and reorder hints while a new edit arrives during catch-up. Interrupt a cache update and restart both ends. A stored cursor may advance only with the corresponding applied data. Test an expired cursor, changed permissions and incompatible cache formats. Rebuild from an authorized snapshot, including removals. Preserve eligible unsent text and operation identities separately from replaceable cache entries. Reject late responses from prior sessions.

- Upgrade after the Mac accepts one of two offline comments but before the device records success. Keep both comments exactly once. Surface stale targets for repair. Edit the same unsent draft on both devices and offer both versions. Race a resolution against a new reply and require another decision on conflict. Recovery cannot authorize publication or replace an uncertain GitHub submission with a new one.
- Race a phone read with a new reply and replay a snooze after cancellation on the Mac. Verify the new reply stays unread and the reminder stays cancelled across upgrades. Test partial results and removal of a worktree while an older list response is in flight. Never restore retired rows from that response.
- Preserve [incremental progress](04d-incremental-review.md) through upgrades. An older client without progress support can still read the full review. It cannot clear marks it does not understand. Replay a delayed phone mark after a Mac reset and a new push. Check that neither the reset nor the new edit is lost. Simulate expired comparison data and verify the visible fallback.
- Distinguish a saved message from a worker accepting **Ask now**. Rejoin the original request to learn progress, failure, cancellation or the single reply. The Mac limits input and destination. Never accept client commands, arbitrary paths or actor labels.
- Preserve owner-only resolution and separate authorization for batch publication. Preview the exact items and scope, keep the copy handoff and prevent duplicate delivery if a planning connection exists.
- Keep private code questions, **Copy to draft** and explicit GitHub submission separate. Check the selected excerpt and expected draft version. Preserve attribution. Return per-item outcomes and confirmed permalinks. Reconcile uncertain remote effects under [04c](04c-code-discussion.md).

## Upgrade SwiftData independently

Follow the [storage boundaries](SYNC.md#what-swiftdata-stores). A wire-compatible client can still have a store that needs migration. Upgrade a populated Mac store and each app store separately. Retain prior on-disk fixtures with pending sends, private drafts, receipts, grants and cursors where applicable. Verify identity, authorization, recovery and duplicate suppression after reopening. Test interrupted migration, unsupported newer schemas and a failed open. Require a visible recovery path that protects unsent work. Recheck schema parity with the DEBUG Inspector fixtures.

## Refinement and proof

After 05, use real request and recovery traces to choose compatibility windows, migration steps and versioned fixtures. Include the local and paired transports. Revisit [ordering risks](README.md#ordering-and-recovery) if upgrades introduce competing writers or new queues.

Exercise an older app with the upgraded service and an upgraded app with the older service. Include simultaneous installations, service restart during a write, overlapping resolution and reply, a revoked device and two attempts to submit one code draft. Compare resulting files, discussions and remote outcomes with uninterrupted runs. Verify that unsupported combinations explain the limit and preserve drafts.

## Resume point

The owner selected a shared app and API from the outset. Expand after the device trial supplies actual failures and [Q-07](README.md#later-decisions) pairing evidence. Carry compatibility evidence into 07. No upgrade has run.
