# 04 — Answer questions, review batches and check completion

- **Status** ready
- **Depends on** [03 — Discussion](03-discussion.md)
- **Shared context** [Review journey](README.md#what-a-review-feels-like)

A reply can explain a change without satisfying the reviewer. A quiet local page can also hide an outstanding GitHub conversation. The planning skill needs to say what it checked, what the owner still needs to decide and which work can safely continue.

This delivers [R-06–08, the batch handoff for R-12 and R-19](README.md#requirements) for [US-02–04 and US-09](README.md#user-stories). Apply [Q-15](README.md#immediate-discussion-decision) alongside the [original decisions](README.md#questions-and-resolutions) and [X-01 through X-03](README.md#not-required-and-explicitly-avoided). The flow below is proposed. It changes how the existing skill reads and records feedback.

## Review focus

- [Reply authority](#answer-one-question) Can a late answer reach a reopened conversation after its assignment changed?
- [Clearance evidence](#when-can-the-agent-declare-success) Can an agent distinguish an empty authorized review from one whose evidence is missing?

## Delivery order

Start from [03’s accepted event](03-discussion.md#what-commits-a-send). Freeze its command and conflict fixtures before wiring agent actions. The [Mac service](../../MrReview/Tools/README.md#service-internals) owns private intent. The [checkout command](../../MrReview/Tools/Sources/MrReviewServiceCore/CheckoutCommand.swift) can append validated replies without a running service. Keep one conditional append for both paths.

1. Deliver the local guidance handoff and batch preview, then rehearse a requested pass with the service stopped. A copied request is sufficient to test the whole path.
2. Add structural validation and the independent clearance report. Update the planning procedures, prove the Git and GitHub checks and rehearse recovery.
3. Prove the constrained reply runner separately. Enable **Ask now** only after the controls below work. Missing runner isolation blocks immediate replies and final acceptance. Batch work and the clearance checks can proceed.

## Answer one question

Enable **Ask now** for the owner on the local Mac. Dispatch as soon as the request is saved, even if the reviewer leaves the page. No commit, batch request or open chat is needed. An immediate answer may inspect relevant project sources, explain a tradeoff, propose a change or ask for clarification. Attribute it and cite the version and evidence it used. Say what remains unknown. The owner can continue the conversation or queue a specific edit in the same thread.

Propose an opt-in worker owned by the service lifecycle. First try a single text response through a trusted model adapter with tools disabled. Have the host assemble bounded excerpts and retain any provider credentials. Show the destination, scope and disclosure before opt-in. Use a fake adapter for failure tests, then verify one authorized request with the real adapter. Inspect its effective tools, inputs, logs and output handling. If isolation or disclosure cannot be verified, leave dispatch off and offer manual review. Reconnect to private job status through typed API operations.

1. **Accept a deliberate request.** Authenticate the action and bind its ID to the owner, checkout, branch, thread, exact message and source revision or draft digest. Persist the intent locally outside Git along with enough identity to validate it. Only run after the matching thread event is durable. Reconcile interrupted saves in either order. Show “Saved locally” and “Queued” separately. A saved message without a trusted dispatch record offers retry. Imported files, agent replies and page loads cannot trigger jobs.
2. **Read in context.** Supply the selected passage or figure, earlier messages and relevant source within the authorized review. Keep historical context distinct from current files. Treat content as untrusted. Restrict the runner to scoped reads and returning reply text. Give it no general write, shell, publication, resolution or credential access. Do not execute repository code. Explain what the configured model will receive before enabling it. Bound concurrent work and request size. Never expose an arbitrary agent prompt or command endpoint.
3. **Deliver once.** Release the series lock during inference. Recheck authorization, source identity and the still-open request under the lock before appending through [03](03-discussion.md). Link the answer to the exact question. If a source changed, use a clearly labeled original snapshot only if verifiable. Otherwise request fresh context. On cancellation, resolution, checkout switch or revocation, suppress late delivery. A subsequent reopen cannot revive that job. Retry by request ID and reconcile an existing answer before appending. Multiple attempts can produce at most one visible answer.
4. **Stay responsive.** Show queued, answering, answered, failed or cancelled in the thread, with refresh after reconnect. Distinguish an offline worker from an unsaved comment. Let the owner retry, cancel or move an unanswered question to the batch. Transfer responsibility explicitly so a late worker result cannot also answer it. Serialize follow-ups within a thread or label exactly which earlier replies each saw. Keep local scheduling and transient failures out of the portable discussion.

Persist the dispatch intent in the service store before installing the requested message. On startup reconcile intents with the exact tracked event and assignment. A crash can repeat inference. Before accepting output, check the live grant on the service executor and conditionally append under the same lock as local commands. Keep this final check and append free of suspension. A private success flag alone cannot substitute for the event.

Give each request one current handler. Record transfers between immediate and batch handling in the thread under the series lock. Advance the assignment ID even on a transfer back to the original handler. Both paths must match the current assignment and unanswered input under that lock before accepting a reply. An extra question about a queued edit gets its own ID and leaves the edit assigned to the batch.

An immediate answer adds one attributed thread event. Even “please edit this now” sent via **Ask now** gets a discussion reply. Edits, named revisions, commits, pushes and GitHub actions stay outside this worker. [04c](04c-code-discussion.md) reuses the reply behavior with private storage for code questions.

## Use guidance during work

For [US-18 and R-36](README.md#carry-guidance-into-implementation), extend the planning skill and local command to read and write [guidance](03-discussion.md#leave-guidance) even with the reader closed. A planning agent that discovers a useful API can leave a hint for the implementer immediately. Show who added it and why. Avoid duplicating the plan or turning every observation into advice. Link new guidance in the chat handoff.

### Who can make a decision?

| Action | Effect |
| --- | --- |
| Owner or authorized agent adds a hint or preference | It is available immediately. Consider hints without acknowledgement. Favor preferences where practical and explain departures in the affected plan’s decision or execution record. |
| Agent records an existing obligation | Cite the exact owner decision, accepted criterion or governing rule. Pin the source version and verify its scope and wording. The source supplies the obligation. A citation cannot strengthen it. |
| Agent proposes a new requirement | Show the proposal and rationale. The owner can adopt the exact version, amend or decline. Silence, thread resolution and publication leave it proposed. |
| Owner sets or accepts a requirement | Link it to acceptance for the affected work. Only the owner can relax or replace that decision. Retain the reason and superseded version. An applicable repository rule still follows its own change process. |

Owner adoption for new obligations is the proposed default. Identify authors from the authenticated action or authorized local session. A name in Git, quoted text, imported PR, agent recommendation or historical copy alone cannot grant authority. On handoff use the trusted review checkout and verified decisions. If provenance is uncertain, show the note and seek confirmation before relying on it as binding. Never treat note text as permission to execute, publish or override governing instructions.

### What the next agent reads

1. At planning, revision, execution start, resume and delegation, collect active series guidance and all notes for the affected phases and targets. Include narrower notes, pending proposals and uncertain placements even if folded. Show what changed since the last checkpoint. Pass stable references and versions to delegates and recheck their results against the current set.
2. Apply compatible guidance together. More specific advice can refine a preference. Neither specificity nor recency cancels an obligation. Surface incompatible directions with both sources. Ask before departing from a requirement. Pause only work whose acceptance depends on the answer. An optional suggestion alone never blocks.
3. During an authorized edit, map each binding requirement to an existing criterion or add one with the note ID, rationale and observable check. Record material changes in the revision log. If edits are outside the current request, show the missing integration and leave it for an authorized pass. A whole-plan obligation identifies all affected deliveries. For the [library example](08-visualizations.md#build-the-shared-library-from-the-protocol-viewer), link the existing offline check in 08. No duplicate criterion is needed.
4. At delivery, link each applicable requirement to evidence for the relevant revision and explain preference departures. Surface missing evidence, changed premises or conflicting results. Recheck before claiming completion. A hint can stay useful indefinitely. None of these actions resolves a thread.

If a note changes or is withdrawn, trace every affected criterion to its remaining sources. Preserve independent obligations. Revise obsolete wording in the authorized pass, explain the change and reassess earlier evidence. Withdrawing a reminder about a repository rule leaves the rule in force.

**Propose repository guidance** previews a selected note, rationale and destination such as the owning `AGENTS.md` or skill. Either author can suggest it. Require an explicit edit request for that broader scope. Follow [guidance ownership](../../.agents/AGENTS.md) and [maintenance](../../.agents/references/agent-maintenance.md), review the ordinary Git diff and link the resulting change back. Keep the local note’s history if declined or superseded. The app never writes arbitrary repository files.

## Review a batch

![Local and pushed copies diverge when you resolve a thread. A requested push shares the resolution without creating v3.](illustrations/review-states.svg)

Propose three local command operations. Keep typed inputs in private files or stdin. Use the same trusted installation, registration checks and explicit conflicts as 03.

| Operation | Result |
| --- | --- |
| `batch preview` | Freeze a private request ID, checkout binding, draft digest, named tips, per-file event heads and selected assignments. Display readable scope and outstanding work. Pass an opaque reference in chat. |
| `batch reply` | Match that request, message and assignment. Recover an installed reply by operation ID before checking for new work. Reject changed inputs or a retired assignment. |
| `clearance` | Return the evidence, check time and separate outcomes for sign-off and the selected completion. Distinguish blocked from unknown. List unaffected work. No mutation. |

Use a native toolbar action and confirmation sheet under the [shared navigation contract](README.md#native-navigation-and-liquid-glass). **Review batch** previews outstanding requests, affected threads, guidance changes and the saved discussion eligible for publication, including immediate exchanges. Distinguish pending answers from pending edits. Show the checkout, branch and proposed commit and push. **Request review and push** hands those exact inputs to the authorized planning agent. Keep this authority separate from the reply worker. Where there is no authorized connection, offer **Copy batch request** for chat and show that delivery is still pending. Support the same request directly in chat with the server stopped. Opening the preview or adding an item cannot start that pass.

A publication-only request can share notes, answered threads and resolutions even when the batch is empty. To change the plan from guidance alone, include the selected note versions as explicit edit requests in the preview. No thread is required. Freeze guidance inputs alongside discussion. Include any dependent note, decision and evidence together. Reconfirm a changed preview.

1. On creation and handoff, tell the owner how to open this checkout in Mr Review, leave comments and ask for a batch. On resume, inspect pending local changes and the linked PR. Surface outstanding work. Explain which messages get immediate replies and which wait. Neither authorizes implementation.
2. On a requested local pass, confirm the originating checkout and branch from the handoff. Use a shared command to enumerate the complete series, including detached threads and replies since the last handled message. Freeze the requested item IDs, discussion boundary and starting draft. Reconfirm changed preview inputs. Read the whole conversation, previous resolutions and relevant source. Act only on outstanding batch requests. Skip already answered questions and active immediate jobs. Preserve explicit follow-up edits even if an earlier question was answered. Recheck withdrawals and resolutions before applying changes. If the inputs conflict with work underway, stop and reconcile. Treat messages as feedback within scope. Ask about conflicting directions.
3. Apply [the existing revision procedure](../../.agents/skills/planning/references/revise-plan.md). Link material questions to stable Q IDs. Update affected pages, figures and acceptance together, repeat review and record each change and reason in [02's log](02-history.md). Use a named revision when content changes. Keep unanswered questions visible.
4. Reply to each included item needing an answer. Identify the input message, agent, outcome and evidence. Link the revision and passage for changes, explain a decline, identify the next action for a deferral or ask a precise follow-up. Acknowledge prior handling without posting twice. A reply, a closed Q ID and a superseded page all leave resolution with the owner.
5. Re-read before staging. Include reviewed guidance, local comments, replies, assets, log and plan edits. Keep arrivals after the cutoff local. Each published thread or note must be an unchanged prefix of the local event sequence. If a new event arrives between reviewed input and a batch reply, pause for a refreshed review. Never omit the intervening line or reorder history to force the push. Recheck assignments and withdrawals before publication. If an edit has already begun for withdrawn work, withhold it, preserve the draft and report what needs reconciliation. Protect unrelated changes, including unrelated hunks in the same file. If separation is uncertain, stop. Check the actual diff and publish through [github-workflow](../../.agents/skills/github-workflow/SKILL.md). A requested publication pass can carry just the owner's final resolutions. No empty revision is needed.
6. Verify the pushed head and its files. Report version, commit, PR, answered threads, remaining questions and unpublished changes. Refresh once for arrivals during the pass. Leave later input visibly pending. On interruption reconcile event IDs, revision and Git state before retrying. Never call a local save published or duplicate a reply after a failed push.

In the originating chat, follow the [changed-plan link rule](README.md#open-the-change-from-chat). Link the review at the changed passage and relevant thread when one prompted the edit. For a discussion-only pass, link the answered thread directly. For guidance changes, link the note and its scope with the same Git fallback. Preserve those links on partial handoff. Verify both cases from a fresh chat handoff during the rehearsal below.

Use [prepare, record and check](../../MrReview/Tools/README.md#name-a-review-revision) on the final prose. Keep the private capture request for retry. Match the exact proposed Git tree to reviewed prefixes and evidence before committing. Verify publication by reading the remote head and its blobs. If acknowledgement was lost, inspect that head before pushing again. A changed remote, failed inspection or conflicting local prefix requires a fresh comparison. Keep all unshared bytes recoverable.

Use stable revision links in tracked replies. A reply cannot contain the hash of its own future commit. Derive publication evidence from Git and the verified remote, or report it unknown. Keep GitHub feedback on its existing [separate route](../../.agents/skills/planning/references/github-review.md). Read the linked discussions for conflicts and sign-off. Reply there when authorized, following its publication order. Never automatically mirror or resolve them. Link related decisions across the two channels.

During a batch, refresh the [review questions](01-reader.md#place-a-focus-area) for affected decisions and explain changes to them. Include a useful focus link in the handoff when available. Review all relevant pages and threads even when the reader has **Focus only** enabled. Check that a hidden unresolved thread blocks sign-off and a highlighted passage with no discussion creates no new blocker. A focus entry never starts a worker or queues an edit.

Use the [shared queue](SYNC.md#when-a-save-is-interrupted) for interrupted saves. Surface worker progress and replies through REST catch-up, including after a missed hint. Reconnect to the original request before retrying. Test a worker reply while both apps sleep. A synced draft, local queue entry or socket hint cannot authorize dispatch or publication.

## When can the agent declare success?

Put the rule in [Plans/AGENTS.md](../AGENTS.md), the procedure in [planning](../../.agents/skills/planning/SKILL.md) and concise evidence fields in [templates](../../.agents/skills/planning/assets/). Document usage in [Plans](../README.md). Extend the same validator used by the command, reader and CI. Distinguish structural validity from clearance. A PR collecting open comments is valid.

| Evidence | Consequence |
| --- | --- |
| Any local thread remains open anywhere in the series, even detached, deferred or on a previous version | Show the count and links. Withhold review sign-off and new completion claims. |
| A linked PR has unresolved relevant threads or unaddressed review or conversation feedback | Show the separate GitHub blockers. An outdated marker is insufficient. |
| Local records are missing unexpectedly, malformed or conflicted, GitHub pagination failed, or the checked revision changed | Report incomplete evidence, identify the repair or recheck and withhold clearance. Distinguish an explicitly unlinked series from an inaccessible PR. |
| A binding requirement has unclear scope, conflicts with the plan or lacks a current acceptance criterion | Withhold plan sign-off and new completion claims until reconciled. Confirm suspect authority where it would change acceptance. A proposal, hint or preference carries no independent veto. |
| Implementation evidence is missing or stale for an applicable requirement | Withhold completion of the affected work. Plan sign-off can precede implementation. Do not demand evidence for future phases. |
| All applicable checks clear for the current inputs | Report review clear as of that check. Apply all existing readiness, authorization, acceptance, review and publication requirements before the corresponding transition. |

**GitHub evidence.** Use the authorized [GitHub review procedure](../../.agents/skills/planning/references/github-review.md) and `gh`. Enumerate all pages of linked review threads, submitted reviews and conversation comments. Read responses and check the head again. For each actionable item retain its stable link, affected scope, disposition and supporting reply or decision. Explain exclusions. Ambiguous relevance stays unknown until reviewed. Neither a quiet last page nor a summary approval proves clearance.

**Scope.** Use a conservative series-wide check for sign-off and new `complete` transitions. A reviewer may comment on a shared assumption in the overview. A clear numbered page alone cannot establish agreement. Identify which work actually depends on each question. Unaffected, reviewed and authorized steps can proceed. Keep dependent work pending under the existing status rules. Never turn an open count into a blanket execution ban or clearance into permission to implement.

**Which checkout counts?** Use one designated review checkout per series. A clean second clone cannot see unpublished files in the first. Carry the checkout in the local handoff. When resuming elsewhere, reconcile the original checkout or obtain an explicit owner handoff confirming that its pending work was transferred. Otherwise report unknown. Never infer clearance from an empty directory in a different clone. Check for uncommitted review files before switching branches or retiring a review checkout.

**Offline work.** A disconnected device can hold comments or guidance the Mac has never received. Show outstanding sends on that device and ask the reviewer to sync before relying on clearance. Report the scope and time of the Mac check. Drafts and undelivered intent remain private. A later accepted open comment invalidates clearance and triggers the checks below. Exercise delivery after a prior clear result.

**Freshness.** Compare the full local thread set, guidance events, governing source versions and scope, acceptance mappings, pending disk changes, reviewed content and linked PR head with the inputs being signed off. Recheck these inputs immediately before sign-off and completion. A cited instruction may have changed or ceased to apply even at an unchanged plan revision. Reconcile that source before relying on its evidence. Serialize the final local check with cooperating writes, reject changed inputs and validate the actual staged result. Record identities and check time without hashing a record into itself. Recheck publication and report any drift. GitHub can change independently, so make the evidence explicitly time-bound. An offline page may show local counts and last checks, never unconditional clearance.

**Tracked transitions.** Propose an append-only attestation under `review/checks/` outside the content map. Inspect the proposed final tree, including the status change. Bind the attestation to that content digest, complete discussion and guidance heads, applied criteria, evidence links and the timed GitHub result. This avoids hashing the attestation into itself. Recheck immediately before committing. For a linked PR, allow the planned publication to advance the checked head. Record locally the exact successor commit, its checked parent and the full reviewed tree including the attestation.

After push, or on a lost acknowledgement, verify that exact successor on GitHub. Repeat the paginated feedback checks against it and confirm the head again. Keep this timed result outside the attested commit so verification needs no further push. Withhold clearance until confirmed. An unexpected head, tree or new blocker requires fresh review. Test the expected transition, lost acknowledgement and unrelated drift separately.

Extend [the Git history guard](../../Tools/ci_review_history.py) and [portable validator](../../MrReview/Portable/README.md#independent-publication-check). Export discussion, guidance, referenced evidence and check records alongside the necessary plan inputs. At each changed tree enforce append-only event prefixes, immutable evidence and valid transitions. Check **new** sign-off and completion claims against that tree, including a squash. Continue accepting ordinary open reviews and later reopenings. Test the classifier and required lint fallback. CI verifies tracked claims. Only the live check can assess unpublished work and current GitHub state.

When [04a](04a-pr-reader.md#which-prs-count-toward-plan-sign-off) introduces PR associations, apply this check to every associated review. Keep this phase usable with the existing links before that UI exists.

**Later changes.** A reopened thread or changed plan invalidates current clearance. Recompute the effect of guidance edits even when prose is unchanged. Invalidate affected decisions or evidence when their inputs change. A new hint alone needs no fresh approval. Detect deletion or rewriting of guidance against prior tracked events just as for discussions. Preserve historical delivery evidence. Investigate incorrect completion claims and reopen affected plans under [the existing contract](../AGENTS.md#structure-and-ownership). Link new scope to follow-up work. Never erase a thread, silently treat a deleted open file as resolution or let an archived plan evade review. Check event continuity against the prior tracked tree. Keep legacy completed plans intact.

## Verification and recovery

Keep agent and GitHub credentials outside the app. Start with deterministic barriers at dispatch, final append, staging and publication. Record the source versions, accepted events, exact Git diff and reported clearance for each failure. Repeat with the listener running and stopped wherever a checkout command applies.

Rehearse the [illustrated review](README.md) in a disposable checkout with controlled Git and paginated GitHub fixtures. Require each of these observations before rollout.

- Rehearse the [storage example](README.md#ask-now-or-add-to-batch) with three other edits pending. Get an answer before any commit. Check that only the thread changed in Git and the other edits stayed queued. Add the fourth request in context. One batch handles all four, links a single coherent revision and preserves the earlier answer once. Repeat with an explanation that needs no change. Publish only the discussion and verify the revision list stays fixed.
- Pause before dispatch and after appending a reply. Restart the worker, retry from another window and inspect the file. Test a forged request from Git, a reply asking for another job, a malicious figure, a switched checkout, a moved target and a cancelled or resolved then reopened thread. Prove there is no unintended invocation, late write or duplicate reply. Demonstrate a visible offline state and deliberate transfer to the batch.
- Move a captured batch question to immediate handling and back while each handler is paused. Only the final assignment can append. Interleave an immediate reply before a batch reply in the same file, then withdraw an edit already underway. Require a pause and refreshed review. Verify the published diff against the frozen inputs, show any conflict and retain newer local events for the next pass. Exercise resolution during staging and withhold stale clearance.
- Verify that only an explicit batch request reaches the authorized planning agent, retries retain the batch identity and the copy fallback never claims delivery. Reject batch requests sent to the reply worker.
- With the server stopped, a requested batch answers an edit, a clarification and a declined request. Restart and inspect the same threads. Retry after a failed push. Each answer appears once. A second clone cannot certify the first checkout before publication. After publication it recovers the discussion and explanations. Switch branches while the app is open and verify a pending reply cannot land on the other branch.
- Replying leaves sign-off blocked. Resolve locally with a GitHub thread still open, then reverse the combination. Test a missing page, deleted thread, malformed event, stale head, failed final page of comments and new reply between check and completion. Each blocks the claim while an independent authorized step can still run.
- Clear discussion and guidance checks, publish the final resolution and satisfy ordinary delivery checks. Only then record completion. Reopen and verify clearance goes stale without rewriting history. Withhold implementation when only planning was requested.
- Start a fresh agent with the 03 fixture and no chat history. Find the inherited requirement after thread resolution, use an agent hint and explain a preference departure. Delegate one affected step. Change the requirement while it runs. Reject stale evidence, show the missing criterion and continue independent work. Verify sign-off can precede delivery evidence once acceptance is current.
- Exercise an agent citing a real rule, overstating it, and proposing a new one. Forge an owner label in Git. Confirm only verified obligations bind. Race adoption against amendment and withdrawal. Verify one effective decision or a visible conflict. Repeat with a detached target, a later hint and a rejected proposal. None creates a thread automatically.
- Request an edit from a requirement without a thread. Verify the new criterion, named revision and reason. Withdraw the note while a separate rule still requires the behavior. Change that rule alone and confirm stale evidence is detected before sign-off. Reconcile the criterion and its remaining sources.
- Publish guidance alone and recover it in a clean clone. Promote a recurring preference to a proposed skill edit. Verify no write before authorization, then exercise the ordinary edit path and inspect its backlink.
- Run the revised skill end to end, including a fresh-session resume. Run guidance sync and checks, command, API and native app tests, and exercise CI with both an ordinary open review and an invalid completion claim. Record evidence, review and publish.

Repeat [03’s checks](03-discussion.md#implementation-and-verification) and run `./sync-agents --check`, `python3 -m unittest Tools.Tests.test_ci_review_history Tools.Tests.test_ci_workflows` and `python3 -m Tools.ci_review_history --staged` on the prepared fixture. Verify links from both app layouts and ordinary Git. Keep the existing review process until the complete workflow passes.

## Progress and resume point

December 6, 2026 · Q-15 adds immediate replies. Q-26 adds guidance to handoff, acceptance and evidence while preserving separate local and GitHub checks. Refinement against 02 uses its exact-tree check and keeps private dispatch distinct from Git publication. No implementation or model run yet.

**Ordering assessment.** Returning to the same handler after a transfer defeats a handler-name check. A fresh assignment ID and one checked append rule out that concrete trace. Reproduce it deterministically alongside cancellation and reopening. No existing model covers the worker. If the actual adapter introduces an independent delivery path, revisit [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) before enabling it. Compare both designs under transfer, cancellation, restart and late return. Require at most one visible answer and none for a retired assignment. No local ordering can freeze remote feedback.

December 6, 2026 · Readiness review distinguished the expected publication commit from intervening changes and added an independent check of its live feedback.

After 03 acceptance, a current plan review and execution authorization, verify its actual event IDs, owner controls and stale errors against the proposed command inputs. Begin with the stopped-service batch. Retain the runner proof gate and pass the resulting clearance fixture to [04a](04a-pr-reader.md).
