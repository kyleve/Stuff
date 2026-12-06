# 04 — Answer a batch and check completion

- **Status** outline
- **Depends on** [03 — Discussion](03-discussion.md)
- **Shared context** [Review journey](README.md#what-a-review-feels-like)

A reply can explain a change without satisfying the reviewer. A quiet local page can also hide an outstanding GitHub conversation. The planning skill needs to say what it checked, what the owner still needs to decide and which work can safely continue.

This delivers [R-06 through R-08 and the batch handoff for R-12](README.md#requirements) for [US-02 through US-04](README.md#user-stories). Honor the [six owner decisions](README.md#questions-and-resolutions) and [X-01 through X-03](README.md#not-required-and-explicitly-avoided). The flow below is proposed. It changes how the existing skill reads and records feedback.

![Local and pushed copies diverge when you resolve a thread. A requested push shares the resolution without creating v3.](review-states.svg)

## One request, one review pass

1. On creation and handoff, tell the owner how to open this checkout in Mr Review, leave comments and ask for a batch. On resume, inspect pending local changes and the linked PR. Surface outstanding work. A comment alone grants no authority to act, publish or implement.
2. On a requested local pass, confirm the originating checkout and branch from the handoff. Use a shared command to enumerate the complete series, including detached threads and replies since the last handled message. Record input IDs and the starting draft. Read the whole conversation, previous resolutions and relevant source. Treat messages as feedback within scope. Ask about conflicting directions.
3. Apply [the existing revision procedure](../../.agents/skills/planning/references/revise-plan.md). Link material questions to stable Q IDs. Update affected pages, figures and acceptance together, repeat review and record each change and reason in [02's log](02-history.md). Use a named revision when content changes. Keep unanswered questions visible.
4. Reply in every thread needing an answer. Identify the input message, agent, outcome and evidence. Link the revision and passage for changes, explain a decline, identify the next action for a deferral or ask a precise follow-up. Acknowledge prior handling without posting twice. A reply, a closed Q ID and a superseded page all leave resolution with the owner.
5. Re-read before staging. Include the reviewed local comments, replies, assets, log and plan edits. Protect unrelated changes, including unrelated hunks in the same file. If separation is uncertain, report the conflict. Check the actual diff and publish through [github-workflow](../../.agents/skills/github-workflow/SKILL.md). A requested publication pass can carry just the owner's final resolutions. No empty revision is needed.
6. Verify the pushed head and its files. Report version, commit, PR, answered threads, remaining questions and unpublished changes. Refresh once for arrivals during the pass. Leave later input visibly pending. On interruption reconcile event IDs, revision and Git state before retrying. Never call a local save published or duplicate a reply after a failed push.

In the originating chat, follow the [changed-plan link rule](README.md#open-the-change-from-chat). Link the review at the changed passage and relevant thread when one prompted the edit. For a discussion-only pass, link the answered thread directly. Preserve those links on partial handoff. Verify both cases from a fresh chat handoff during the rehearsal below.

Use stable revision links in tracked replies. A reply cannot contain the hash of its own future commit. Derive publication evidence from Git and the verified remote, or report it unknown. Keep GitHub feedback on its existing [separate route](../../.agents/skills/planning/references/github-review.md). Read the linked discussions for conflicts and sign-off. Reply there when authorized, following its publication order. Never automatically mirror or resolve them. Link related decisions across the two channels.

## When can the agent declare success?

Put the rule in [Plans/AGENTS.md](../AGENTS.md), the procedure in [planning](../../.agents/skills/planning/SKILL.md) and concise evidence fields in [templates](../../.agents/skills/planning/assets/). Document usage in [Plans](../README.md). Extend the same validator used by the command, reader and CI. Distinguish structural validity from clearance. A PR collecting open comments is valid.

| Evidence | Consequence |
| --- | --- |
| Any local thread remains open anywhere in the series, even detached, deferred or on a previous version | Show the count and links. Withhold review sign-off and new completion claims. |
| A linked PR has unresolved relevant threads or unaddressed review or conversation feedback | Show the separate GitHub blockers. An outdated marker is insufficient. |
| Local records are missing unexpectedly, malformed or conflicted, GitHub pagination failed, or the checked revision changed | Report incomplete evidence, identify the repair or recheck and withhold clearance. Distinguish an explicitly unlinked series from an inaccessible PR. |
| Both checks clear for the current inputs | Report review clear as of that check. Apply all existing readiness, authorization, acceptance, review and publication requirements before the corresponding transition. |

**Scope.** Use a conservative series-wide check for sign-off and new `complete` transitions. A reviewer may comment on a shared assumption in the overview. A clear numbered page alone cannot establish agreement. Identify which work actually depends on each question. Unaffected, reviewed and authorized steps can proceed. Keep dependent work pending under the existing status rules. Never turn an open count into a blanket execution ban or clearance into permission to implement.

**Which checkout counts?** Use one designated review checkout per series. A clean second clone cannot see unpublished files in the first. Carry the checkout in the local handoff. When resuming elsewhere, reconcile the original checkout or obtain an explicit owner handoff confirming that its pending work was transferred. Otherwise report unknown. Never infer clearance from an empty directory in a different clone. Check for uncommitted review files before switching branches or retiring a review checkout.

**Freshness.** Compare the full local thread set, pending disk changes, reviewed content and linked PR head with the inputs being signed off. Check both sources again immediately before sign-off and completion. Serialize the final local check with cooperating writes, reject changed inputs and validate the actual staged result. Record identities and check time without hashing a record into itself. Recheck publication and report any drift. GitHub can change independently, so make the evidence explicitly time-bound. CI can verify tracked transitions and reject a completion with open or inconsistent records. It cannot attest to another machine’s unsaved work or replace the agent’s live GitHub check. An offline page may show local counts and last checks, never unconditional clearance.

When [04a](04a-pr-reader.md#which-prs-count-toward-plan-sign-off) introduces PR associations, apply this check to every associated review. Keep this phase usable with the existing links before that UI exists.

**Later changes.** A reopened thread or changed proposal invalidates current clearance. Preserve historical delivery evidence. Investigate incorrect completion claims and reopen affected plans under [the existing contract](../AGENTS.md#structure-and-ownership). Link new scope to follow-up work. Never erase a thread, silently treat a deleted open file as resolution or let an archived plan evade review. Check event continuity against the prior tracked tree. Keep legacy completed plans intact.

## Refinement and proof

After 02, refine with 03 using its proposed event IDs and stale-write errors. Before execution confirm those interfaces against 03's actual output. Specify how the checker separates relevant GitHub feedback from unrelated comments and how it detects changed tracked events, deletion, late arrivals and publication failures. Preserve explicit evidence for decisions requiring judgment. Keep credentials out of the reader. Use the authorized agent and `gh` for remote checks.

Rehearse the [illustrated review](README.md) in a disposable checkout with controlled Git and paginated GitHub fixtures. Require each of these observations before rollout.

- With the server stopped, a requested batch answers an edit, a clarification and a declined request. Restart and inspect the same threads. Retry after a failed push. Each answer appears once. A second clone cannot certify the first checkout before publication. After publication it recovers the discussion and explanations. Switch branches under a live tab and verify a pending reply cannot land on the other branch.
- Replying leaves sign-off blocked. Resolve locally with a GitHub thread still open, then reverse the combination. Test a missing page, deleted thread, malformed event, stale head, failed final page of comments and new reply between check and completion. Each blocks the claim while an independent authorized step can still run.
- Clear both sources, publish the final resolution and satisfy ordinary delivery checks. Only then record completion. Reopen and verify clearance goes stale without rewriting history. Withhold implementation when only planning was requested.
- Run the revised skill end to end, including a fresh-session resume. Run guidance sync and checks, command and browser tests, and exercise CI with both an ordinary open review and an invalid completion claim. Record evidence, review and publish.

## Resume point

December 6, 2026 · The owner chose separate local and GitHub checks. No execution yet. Expand in place when 02 supplies the version and comparison behavior. Carry forward the owner-only resolution rule and the failure cases above.
