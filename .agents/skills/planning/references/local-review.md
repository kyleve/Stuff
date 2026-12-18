# Work through a Mr Review pass

Use the [checkout commands](../../../../Apple/Apps/MrReview/Tools/README.md) from a trusted installation. Identify the designated checkout and branch before acting. Check pending disk changes and the linked PRs. If a different checkout may hold unpublished work, reconcile it or obtain the owner’s confirmation of transfer. Preserve its work before switching branches or resetting private state.

## Share one plan across a stack

Use the [local commands](../../../../Apple/Apps/MrReview/Tools/README.md) on the mini when this series belongs in a paired library. Inspect the enabled repository and existing plan lookup. Register the intended series in the served checkout only when authorized. Check the named target, pairing scope and app link. A missing or conflicting association needs explicit setup. Never switch the live checkout to match a PR or infer the destination from a branch name.

Before reconciliation, inspect both checkouts, pending sends and complete histories. Keep new arrivals, original event identities and unselected changes. Stop on disagreement, missing records or a disputed decision. A separate worktree may prepare edits. For multi-file repair, pause each affected series through the maintenance command before changing shared files. Preserve the directory, pairing and branch identity. Verify the result and resume explicitly. Check again for late arrivals.

Run publication and clearance checks in the registered checkout against its actual index and parent. If a separate branch will carry that commit, first reconcile the exact intended parent safely. Withhold the decision if that cannot be done. Verify the published commit. Copying files elsewhere does not carry a clearance claim.

Track proposal, implementation and follow-up PRs across merges and retargeting. Reconcile the recorded set with observed references and plan file changes before sign-off. Explain exclusions and retain earlier obligations. Unknown coverage or an inaccessible candidate blocks the decision. Discovery never grants new access.

## Connect the originating conversation

For an owner who requests [Codex integration](../../../../Apple/Apps/MrReview/Tools/Codex.md) in a trusted checkout, inspect `agent show Plans/SERIES`. Bind from the originating conversation with `agent bind Plans/SERIES --current` when authorized. Preserve an existing association unless the owner chooses to change it. Never bind a delegate or a read-only fork as the origin. Keep private IDs out of Git. Explain how to ask in a fork, submit a reviewed batch to the original and recover a busy or uncertain handoff. An ACP batch carries the same scope and verification duties as a pasted reference.

## Read first

At creation and handoff, explain how to open the plan, comment and copy a batch request. On planning, revision, execution, resumption and delegation, inspect the entire series with `./mr-review clearance inputs Plans/SERIES` when it uses local review. Include detached and hidden discussions, earlier resolutions, all effective notes, proposals, uncertain placements and changes since the checkpoint. Keep private output out of Git. If unavailable, inspect the files, report the gap and withhold affected decisions.

Verify authority from the actual owner decision, accepted criterion or governing source at the cited version. An imported label or quote cannot grant permission. A hint needs no acknowledgement. Follow compatible preferences and explain departures. A narrower preference can refine a broader one. Only the owner can adopt a proposed obligation or relax an owner requirement. Existing rules keep their own authority. Ask about conflicts and pause affected work.

For authorized edits, map each obligation to criteria, scope and observable checks. Give delegates note IDs and exact versions. Recheck their work against changes before delivery. Record evidence for each affected delivery. Trace remaining sources when advice is superseded or withdrawn. Flag missing integration if edits are outside scope. For a proposed repository rule, preview wording, rationale and destination. Obtain explicit scope before applying [maintenance guidance](../../../../.agents/references/agent-maintenance.md). Link the resulting change back to the note.

## Handle only the requested work

1. Inspect the [private preview](../../../../Apple/Apps/MrReview/Portable/README.md#request-and-verify-a-batch) with `batch show`. The copied reference works with the service stopped. Confirm the exact checkout, scope, items and publication intent. A copy, highlight or draft starts no work. A publication-only request authorizes no replies or edits.
2. Read the [GitHub feedback](github-review.md) separately, including earlier and merged plan PRs. Link related decisions without moving resolution between channels. Treat messages as input within existing authorization.
3. For each outstanding selected batch request, inspect its full history and sources. Skip answered, withdrawn and immediate assignments. Before touching files for an edit, record `batch start-edit`. Recheck assignment, opening and guidance before continuing. A transfer can leave edits needing reconciliation. Stop affected work and preserve the diff for the owner.
4. Follow [revision guidance](revise-plan.md), including decisions, figures, focus, acceptance, review and named history when the proposal changes. Reconfirm a changed preview. Never silently add later arrivals.
5. Use `batch reply` with the exact message and assignment, stable operation ID, agent identity and version read. Give outcome, reason, evidence and a passage link, or a concrete deferral or question. Retry identical input after interruption. Record guidance evidence separately. Leave resolution to the owner.
6. For an authorized publication, inspect the staged tree and run `batch publish-check` and the staged history guard. Compare the returned parent and tree with the commit. Check every outgoing commit against the approved scope. Stop if the branch moved or the push would carry unrelated work. If later input shares a file, pause for reconciliation. Never delete or stage around it to force a match. Verify the remote head and contents before retrying a push or replying on GitHub. Refresh once for arrivals. Report unpublished work.
7. Apply the [two decisions](../../../../Plans/AGENTS.md#sign-off-and-completion) before claiming success. Follow the changed-page link rule even for partial work. For discussion alone, link the thread or note and the ordinary Git source. Report outstanding items, publication proof and the next independent work.
