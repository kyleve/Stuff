# 06 — Keep reviews working across independent upgrades

- **Status** outline
- **Depends on** [05 — Private device trial](05-tailscale.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

A phone sends a reply and loses its connection before the acknowledgement. The Mac app already shows the reply. The owner upgrades the API before the phone reconnects. The older app must be able to discover what happened or report uncertainty without posting again.

The API starts in 01 and gains operations with each feature. Here, harden that working contract for independently installed versions of the service and the same app on iOS and Mac Catalyst. This covers [US-05 and US-06](README.md#user-stories), especially [R-10, R-12 and R-18–22](README.md#requirements). Preserve the [exclusions](README.md#not-required-and-explicitly-avoided) and CLI operation without a running app.

## What must survive an upgrade?

Keep [R-23’s](README.md#requirements) Swift host and shared Swift wire types. Test the actual versioned JSON for document blocks, stable IDs, focus and bounded figure data. Building both ends against today's types cannot catch incompatibility with an installed app. Retain payloads from supported earlier builds and decode in both directions. Native layout and controls stay in the app.

Document supported combinations and how a client discovers available operations. Distinguish an incompatible service, revoked access, unreachable Mac and retired review. Allow safe supported reads when possible. Disable unsafe actions and identify what needs updating. An older client must never treat unknown discussion state as clearance.

| Boundary | Evidence to require |
| --- | --- |
| Destination | Round-trip old [app links](07-ios.md#open-a-review-from-chat), including the expected draft digest, after upgrade and pairing. Never redirect missing content to another checkout, revision or server. |
| Native reading | Return consistent page, figure, reason and comparison data with stable text and figure targets. Resolve the same selection across layouts, including a detached thread. |
| PR review | Pin repository, PR, comparison, path, side and range. Preserve the complete inventory, original coordinates and separate permission for unpublished plans. Test a code-only PR. |
| Focus and folds | Keep plan reasons tied to their revision. Refresh a changed PR body even at the same head. Evaluate personal rules on the Mac. Return placements, unplaced reasons and counts independently of presentation. Test [explicit reveals](04b-diff-rules.md#when-focus-meets-a-personal-rule). |
| Status | Report local saves, commits and verified publication separately. Keep the agent's live checks for sign-off. A disconnected client can show dated evidence. |

## Recover work without repeating it

Retain one authority on the Mac for validation, authorization, placement and writes. Keep [03’s writer rules](03-discussion.md) across app and CLI use. Recheck permission even on status reads and retries. Bind each operation ID to actor, destination, expected state and exact input. Return the recorded result for an identical retry. Reject conflicting reuse or stale new actions while preserving typed text.

Define how long results survive, including restarts and upgrades. If an outcome cannot be established, make reconciliation explicit before retry. Test storage migration and interrupted upgrades against earlier files and outstanding requests. Preserve readable Git history and document a safe recovery route if downgrade is unsupported.

- Distinguish a saved message from a worker accepting **Ask now**. Rejoin the original request to learn progress, failure, cancellation or the single reply. The Mac limits input and destination. Never accept client commands, arbitrary paths or actor labels.
- Preserve owner-only resolution and separate authorization for batch publication. Preview the exact items and scope, keep the copy handoff and prevent duplicate delivery if a planning connection exists.
- Keep private code questions, **Copy to draft** and explicit GitHub submission separate. Check the selected excerpt and expected draft version. Preserve attribution. Return per-item outcomes and confirmed permalinks. Reconcile uncertain remote effects under [04c](04c-code-discussion.md).

## Refinement and proof

After 05, use real request and recovery traces to choose compatibility windows, migration steps and versioned fixtures. Include the local and paired transports. Revisit [ordering risks](README.md#ordering-and-recovery) if upgrades introduce competing writers or new queues.

Exercise an older app with the upgraded service and an upgraded app with the older service. Include simultaneous installations, service restart during a write, overlapping resolution and reply, a revoked device and two attempts to submit one code draft. Compare resulting files, discussions and remote outcomes with uninterrupted runs. Verify that unsupported combinations explain the limit and preserve drafts.

## Resume point

The owner selected a shared app and API from the outset. Expand after the device trial supplies actual failures and [Q-07–08](README.md#later-decisions) outcomes. Carry compatibility evidence into 07. No upgrade has run.
