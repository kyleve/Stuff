# 04 — Answer questions, review batches and check completion

- **Status** executing
- **Depends on** [03 — Discussion](03-discussion.md)
- **Shared context** [Mr Review](README.md) and the [review journey](README.md#what-a-review-feels-like)

## Summary

A reply can leave an issue open, and a quiet plan page can hide unresolved GitHub feedback.

1. **Ask for an immediate explanation without authorizing edits.** Codex reads the linked conversation and checkout in a separate session.
2. **Request edits in a separate batch.** Carry applicable guidance into the changes and acceptance checks.
3. **Check local and GitHub discussions before claiming completion.** Only the owner resolves threads.

## Which decisions still belong to the reviewer?

Imagine reviewing a plan for updating an offline guide. The phone needs room for the download. Does it also keep the old guide until the new one is ready? You want an answer before you keep reading, but you already have three unrelated edits waiting for the agent.

Choose **Ask now**. Codex recalls why we chose the update strategy, checks the download code and answers beside the passage. Your three edits stay put. If the phone really does need space for both copies, you can reply “Please show that in the diagram and test the low-space case” and choose **Add to batch**. When you request the batch, the agent handles all four items together.

[Phase 3](03-discussion.md) saves the conversation. This phase lets agents act on the requests in it. You decide when to ask, when to publish, and whether the answer settles the thread. Before claiming a plan is through review, the agent also checks GitHub for anything you still need to decide.

## Review focus

- [Which conversation answers?](#connect-the-planning-conversation) Can you tell what the fork can read, where the reply goes and when to use the original chat?
- [Who can make a decision?](#who-can-make-a-decision) We propose that an agent can cite an existing rule, but needs you to adopt a new requirement. Does that leave the right decisions with you?
- [Move a question while an agent is working](#change-who-answers). Can you tell who may reply and recover any edits already made?
- [Review after a rebase](#recheck-a-rebased-review). Which work can you skip rereading, and what still needs your decision on GitHub?

## Connect the planning conversation

Suppose Codex is already editing another page. You want to know whether the download code really keeps the old guide. Interrupting that edit would be distracting. Asking a new assistant to interpret one sentence would lose the reasoning that led to the design.

Link the plan to its originating Codex conversation on the Mac. Mr Review uses the Agent Client Protocol (ACP) to start a separate conversation with the saved history. That copy is a **fork**. It can look up the answer while the original conversation continues. The answer appears in the plan thread. The next batch can read it there. Later messages in either chat stay in that chat.

![A question uses a read-only fork and returns one reply to the plan. A separate approved batch returns to the original conversation.](illustrations/agent-conversations.svg)

A write grant on a connected plan lets the reviewer ask about other tracked files and the linked history. Your configured provider may receive that context. Anyone reading this checkout can see the reply as soon as the Mac saves it. Inspect replies before sharing them.

The [setup guide](../../Apple/Apps/MrReview/Tools/Codex.md) explains how to link a trusted checkout and who can ask. Keep the association private on the Mac. A plan file cannot choose an executable, link a conversation or grant access. Without an originating chat, you can explicitly choose a fresh Codex session. Show that difference before sending. If a fork fails, leave the question available to retry or transfer.

## Answer one question

For this phase, use **Ask now** on the local Mac. Use [05](05-tailscale.md) to exercise the same actions from the laptop, then [05a](05a-phone.md) for the phone. The agent starts as soon as the Mac saves your request. You can close the page. No commit, batch or open chat is needed.

The reply identifies the agent, the version it read, its evidence and any uncertainty. It can suggest a change or ask you to clarify.

An immediate agent can only answer in the thread. Even “please edit this now” gets a reply. To request an edit, add it to the batch. **Add to batch** stays the default so that typing a comment never unexpectedly starts a model request.

The Mac needs your permission to send context to a model. Before you opt in, it shows where the request goes and what it can include. A question copied in from Git might look identical to one you just asked. Opening that file must never send it anywhere.

**Saved on Mac mini** means the service saved the posted comment in the checkout. A synced private draft is still unpublished and unposted. **Queued** describes the separate request for an agent reply. On the [laptop](05-tailscale.md), distinguish a send still on the device from a comment saved on the mini and from a queued agent reply. You can see whether the agent is answering, has answered, failed or was cancelled, including after reconnecting. If the worker is offline, the saved message stays visible. Retry, cancel, or move an unanswered question to the batch.

## Change who answers

Rewind the example. This time you put the question in a batch and ask, “Do we keep both guides during an update? If so, please show that in the storage diagram.” Another item asks the agent to correct a typo in the introduction.

You change your mind twice before anyone answers. Each move takes effect as soon as the Mac saves it. You can keep reading while the old agent stops. An offline move stays pending until the Mac accepts it.

| What you do | Who can still answer that question? |
| --- | --- |
| Start a batch | The original batch agent. |
| Move the question to **Ask now** | The immediate agent can start at once. Discard a late batch answer. |
| Move it back to **Add to batch** | It waits for a new batch request. Neither earlier attempt can post, even if you use the same agent again. |

Each move needs the same permission and disclosure as a fresh request. If the old reply reached the thread first, show it and offer a new question. Keep the delivered answer. A separate queued edit in the same conversation keeps its place.

### What if the batch agent already changed a file?

Perhaps the agent started revising the storage diagram as part of handling the item you moved. Suppressing the reply would hide that unfinished change. Undoing it could also erase someone else’s work.

- If the move reaches the Mac first, prevent the edit from starting.
- If the edit started first, show **Edits need review** in the thread and batch preview, even if the agent disconnected. Preserve the draft. Stop further edits and publication for that item.
- When the agent returns, show the paths and diff where known. If a push was in flight, check and report what landed before proposing a correction. Keep the warning until you decide what to carry forward.

Here the diagram edit pauses for your decision. The agent can still fix the unrelated typo if it can keep the two changes separate.

## Review a batch

Choose **Review batch** in the native toolbar. The confirmation sheet shows the checkout and branch, questions awaiting answers, requested edits, guidance changes and discussion that would be committed and pushed. That can include immediate replies. Opening the preview or adding an item leaves the batch waiting.

Choose **Copy batch request**. Paste it into the originating conversation or explicitly send it with the Mac’s `agent batch` command. The command resumes the linked conversation with workspace editing. If another client owns it and the command refused delivery, use the open chat or wait. With fresh sessions, paste into an authorized planning chat. Copying alone leaves the request pending. Both paths work with the service stopped. Neither grants permission to implement the plan.

A lost response can mean the agent is already editing. Before sending the prompt, the Mac reserves the request beside its private preview. That marker survives re-pairing. It protects the command only. A manual paste can still repeat the request. After an interruption inspect the conversation and checkout, reconcile any edits and confirm the remaining work before sending another request.

The agent reads the whole conversation, works through the selected items and replies in place. It explains what changed and why, links the revised passage, or says what remains undecided. If any preview input changes, confirm the refreshed preview before the agent proceeds.

### When does another checkout see my decision?

In this example the batch produces version 2. The agent has answered your question, but only you can resolve it. Once you resolve it on the Mac, a second checkout still sees an open thread until you request publication.

![Four stages from a local comment through the push of version 2, local resolution and the later push that shares that resolution.](illustrations/review-states.svg)

A publication-only pass can share discussion, resolutions or guidance with an empty batch. Here the plan stays at version 2 because only the discussion changed. GitHub conversations stay on GitHub. The agent can link the two discussions and reply there when authorized. It never mirrors them or resolves them for you.

## Use guidance during work

Sometimes the useful part of an answer should outlive the thread. For example, you decide the [visualization libraries](08-visualizations.md#build-the-shared-library-from-the-protocol-viewer) must work offline. Save the decision as [guidance](03-discussion.md#leave-guidance). Months later a new agent can find the requirement, the existing offline check and a hint about testing it, even if the conversation is resolved.

Either you or an authorized agent can add a note when it helps, including with the reader closed. Keep the author and reason visible. A note alone starts no work and opens no thread. To turn one into an edit, include that exact version in the next batch preview.

### Who can make a decision?

| Kind | What the next agent does |
| --- | --- |
| Hint from either author | Consider it. No acknowledgement is needed. |
| Preference from either author | Follow it where practical. Explain any departure in the affected decision or execution record. |
| Existing obligation cited by an agent | Check the exact version, wording and scope of the owner decision, accepted criterion or governing rule. The obligation extends only as far as that source. |
| New requirement suggested by an agent | Show the proposal and reason. You can adopt that exact version, amend it or decline. Silence, publication and resolving a thread leave it proposed. |
| Requirement you set or adopt | Include it in acceptance and show evidence at delivery. Only you can relax or replace your decision. Keep the old version and reason. Repository rules retain their own change process. |

Owner adoption for new obligations is the proposed default. Check who acted through the authenticated request or authorized local session in the trusted checkout. A name in Git, imported PR, recommendation, quotation or historical copy can be misleading. Show uncertain notes and confirm their source before treating them as binding. No note can grant permission to execute, publish or override governing instructions.

## When can the agent declare success?

There are two questions. **Can I sign off on this plan?** checks whether the decisions are settled. **Can we mark this work complete?** also checks what was delivered. The app reports what it could establish, when it checked and which work can continue. Even a clear report leaves approval with you.

An open thread on the overview might affect several phases. Check the whole series before sign-off or any new completion claim. Meanwhile, an unrelated step can proceed if it is already reviewed and authorized. Pause only the work that depends on an unsettled question.

| What the agent finds | What you should see |
| --- | --- |
| Any local thread is open, even on an old page, detached from its passage, deferred or hidden by **Focus only** | Count and links. Resolve it before sign-off or completion. |
| A linked PR has relevant unresolved threads or unaddressed review or conversation feedback | Links to the outstanding items. Handle them on GitHub. |
| A requirement has uncertain scope, conflicts with the plan or lacks a current way to check it | Reconcile it before either decision. Hints, preferences and proposals have no veto. |
| The plan is settled but delivery evidence is missing or stale | Plan sign-off can proceed. The affected work cannot be marked complete. Evidence for future phases can wait. |
| A needed record is missing, malformed or conflicted, a check failed, or the inputs changed | **Unknown** with a repair or recheck to perform. Withhold the affected claim. |
| All applicable checks pass | Clear as of the recorded check. The usual readiness, authorization, acceptance, review and publication rules still apply. |

Use the designated review checkout. A clean clone can miss unpublished comments. To switch, reconcile the original checkout or get your explicit confirmation that its pending work transferred. Otherwise the result is unknown. Check for uncommitted review files before switching branches or retiring a checkout.

Once other devices connect, a disconnected phone may hold a comment the Mac has never seen. The device shows what is waiting and asks you to sync before relying on the report. Drafts and undelivered requests stay private. Offline, show local counts and the last check with its scope and time. Once the Mac accepts a new open comment, the earlier result is stale.

### Recheck a rebased review

Imagine the plan PR has merged and two implementation PRs are still open. Someone rebases one. Git assigns new commit IDs. On the old plan PR, GitHub marks your question about storage outdated. The agent answered it, but you never resolved it.

Mr Review shows **Checking** as soon as it sees the new commit, including on reconnect. It repeats the local checks and reads feedback across all linked PRs, including the merged one.

| What changed in the rebase? | What do I need to reread? | What about my storage question? |
| --- | --- | --- |
| Only commit history changed. Both sides of the comparison still match. | Nothing solely because of the rebase. Reuse verified review and delivery evidence where it still applies. | If relevant, it still blocks sign-off. |
| The new base changed the storage code under review. | Review the affected comparison again and refresh any evidence it invalidated. | If relevant, it still blocks sign-off. |

Follow the question’s link to GitHub and resolve it there. Mr Review checks again even without another push. A clear result never signs off automatically.

## Delivery order

The controls and command names below are proposed. Build the requested batch first so a reviewer can finish a pass even if immediate replies are unavailable. Start with [phase 3’s saved message](03-discussion.md#what-commits-a-send) and keep examples of its command inputs and conflicts as test fixtures.

1. Extend the planning skill and local command to hand off guidance, preview a batch and record replies. Rehearse a copied request with the service stopped.
2. Validate the files, report sign-off and completion separately, and check the published decision. Exercise recovery in Git and GitHub.
3. Prove that the immediate agent can only read the allowed context and return text. Keep **Ask now** unavailable until this works. Missing isolation blocks final acceptance of phase 4. The other two steps can proceed.

## How the two agents share one thread

The [Mac service](../../Apple/Apps/MrReview/Tools/README.md#service-internals) knows which local actions you authorized. The [checkout command](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/CheckoutCommand.swift) can save a batch reply even when that service is stopped. Both paths need the same check at the instant they write. Otherwise each could see an unanswered question and post.

Use the [phase 3 identifiers](03-discussion.md#write-records-a-reviewer-can-inspect) and its lock for the series. The lock lets one writer check and change the files at a time. Release it during model calls and edits.

- **Transfer.** Check the exact unanswered request, current assignment and the period since the thread was last opened. Retire the assignment and install a fresh ID together. Attempt cancellation where available. If confirmation is lost, find the operation by ID before retrying.
- **Start an edit.** Under that same lock, recheck the assignment and durably mark the edit started before touching files. Now a transfer can flag possible changes even if the agent disappears. Recheck before continuing or publishing. Track separately requested edits by their own IDs.
- **Post a reply.** Use one operation that appends only if the request is still open and the assignment still matches. Recover an existing result by operation ID before attempting another write. Closing and reopening the thread cannot revive old work.

### What the next agent reads

At creation and handoff, explain how to open this checkout, leave comments and request a batch. Distinguish immediate requests from waiting items. On resume inspect pending local changes and the linked PR.

Collect active guidance for the series, affected phases and targets whenever planning, revising, starting execution, resuming or delegating. Include narrower notes, proposals and uncertain placements, even when folded. Show changes since the checkpoint. Give delegates stable references and versions. Recheck their results against current guidance.

Combine compatible advice. A narrower preference can refine a broad one. Neither recency nor specificity overrides a requirement. Show both sources when instructions conflict. Ask before departing from a requirement and pause the affected work.

During an authorized edit, map each obligation to an existing acceptance criterion or add one with the note ID, rationale and observable check. Cover every affected delivery. Record material changes in the revision log. If editing is out of scope, flag missing integration for an authorized pass. At delivery, link each requirement to evidence for the relevant revision and explain departures from preferences.

When guidance changes, no longer applies or is withdrawn, trace the remaining sources for each criterion. Withdrawing a reminder leaves an independent repository rule in force. Update obsolete wording with reasons when authorized. Reassess evidence, including changed premises and conflicting results, before claiming completion.

Either author may choose **Propose repository guidance**. Preview the note, reason and destination, such as a skill. Require an explicit request to extend the edit that far.

Follow [ownership](../../.agents/AGENTS.md) and [maintenance](../../.agents/references/agent-maintenance.md), review the Git diff and link back. Keep the local history even when declined or superseded. The app never writes arbitrary repository files.

### Carry out exactly the requested batch

Use [native controls](README.md#native-navigation-and-liquid-glass) and the same trusted installation, checkout registration and explicit conflict handling as phase 3. Pass typed inputs privately by file or standard input.

| Proposed local operation | Contract |
| --- | --- |
| `batch preview` | Save a private request ID, checkout and branch, draft digest, latest named revisions, last event per file, selected items and assignments, and guidance versions. Show the scope and outstanding work. Pass an opaque reference in chat. |
| `batch reply` | Match the request, message and assignment. Recover an existing result before checking whether a new reply is allowed. Reject changed inputs or a retired assignment. |
| `clearance` | Report evidence, time, separate results for sign-off and the selected completion, and unaffected work. Distinguish a known blocker from missing information. Leave files untouched. |

**Read the selected work.** Confirm the originating checkout and branch. Use one shared command to enumerate the whole series, including detached threads and replies since the last handled message. Read each conversation, earlier resolutions, relevant sources and guidance. Reconfirm a changed preview.

Before editing, read the linked GitHub discussions too. Link related decisions across both channels while keeping their threads and resolutions separate. Treat messages as feedback within scope. Ask about conflicts.

**Apply requested edits.** Act only on outstanding batch items. Skip answered questions and active immediate jobs. Keep explicit follow-up edits. Recheck assignments, withdrawals and resolutions before changing files. Stop and reconcile conflicts with work in progress.

Follow the [revision procedure](../../.agents/skills/planning/references/revise-plan.md). Give material questions stable IDs. Update pages, figures and acceptance together. Refresh and explain changes to [review focus](01-reader.md#place-a-focus-area). A highlight alone neither starts work nor blocks sign-off. Review even the hidden material.

Repeat plan review. When the proposal changes, [prepare, record and check](../../Apple/Apps/MrReview/Tools/README.md#name-a-review-revision) the final prose. Explain each change in [the history](02-history.md) and retain the private capture request for retries.

**Answer in context.** For each included item needing an answer, identify the input message, agent, outcome and evidence. Link the revision and passage, explain a decline, give the next step for a deferral or ask a precise follow-up. Acknowledge earlier handling without posting twice. Leave outstanding questions visible. Closing a question record or superseding a page leaves thread resolution with the owner.

### Keep later arrivals out of the push

Suppose the preview includes the first two messages in a thread. An immediate reply arrives as message three. The batch then writes message four. Publishing messages one, two and four would silently rewrite that conversation. Pause and refresh the review before publishing the batch reply.

- Reread before staging. Each published note or thread must match the start of the local history exactly and in order. Leave later arrivals local. Recheck assignments and withdrawals. Withhold transferred or withdrawn edits until reconciled.
- Include the reviewed comments, replies, guidance, dependent decisions and evidence, assets, history and edits. Preserve all unshared work, including unrelated changes in the same file. Stop if separation is uncertain.
- Match the proposed Git tree to the reviewed records and evidence. Inspect the diff and publish through [github-workflow](../../.agents/skills/github-workflow/SKILL.md). A requested pass may carry just the owner’s final resolutions.
- Check the remote head and file contents. On interruption reconcile operation IDs, revision and Git state before retrying. If a push acknowledgement is lost, inspect the remote before another push. A changed remote, failed inspection or conflicting local history needs fresh comparison.

Use stable revision links in tracked replies because a reply cannot contain its own future commit hash. Obtain publication evidence from Git and the verified remote. Report unknown when it is missing. Follow the [GitHub feedback procedure](../../.agents/skills/planning/references/github-review.md) for authorized replies there, including its publication order.

Refresh once for arrivals during the pass. Report the version, commit, PR, answers, remaining questions and unpublished changes. Leave later input visibly pending.

In the originating chat follow the [changed-plan link rule](README.md#open-the-change-from-chat), even on partial handoff. Link the passage and prompting thread, or the answer directly for discussion alone. Include a useful focus link when available. Link new guidance and its scope. Supply the ordinary source fallback too.

## Check the decision before and after publication

A valid review file can contain open questions. Teach the shared command, reader and CI validator to accept that file while rejecting a new sign-off or completion claim that contradicts it. Put the rule in [Plans/AGENTS.md](../AGENTS.md), the procedure in [planning](../../.agents/skills/planning/SKILL.md), concise evidence fields in the [templates](../../.agents/skills/planning/assets/) and usage in [Plans](../README.md).

### What was actually checked?

Immediately before sign-off or completion, compare all local threads, guidance events, governing source versions and scope, acceptance criteria, pending disk changes, reviewed content and linked PR heads. A cited instruction can change even if the plan stays identical. Reconcile its effect on acceptance. Check with the series lock held for the final local decision, reject changed inputs and inspect the actual staged tree.

Use authorized `gh` access. Find all linked PRs again, including earlier plan PRs. Later, [the PR reader](04a-pr-reader.md#which-prs-count-toward-plan-sign-off) will also supply associations. An explicitly unlinked series is different from a linked PR you cannot access.

Read every page of threads, replies, submitted reviews and conversation comments. Keep stable links, affected scope, disposition and supporting reply or decision for each actionable item. Explain exclusions. Uncertain relevance stays unknown. An approval or an empty final page cannot stand in for this check.

Check the base and both sides of the comparison, publication evidence and feedback against stable heads. Read the heads again. If one moved, retry or report **Unknown**. Record the new identities, check time, blockers and links. GitHub can change independently even while local writes wait.

### Verify the published decision

Recording completion itself creates a new commit. Requiring the old head forever would reject every such push. Accept the one successor we inspected, then check what arrived and whether anyone commented in the meantime.

1. **Before committing**, inspect the intended final tree including the status change. Append a proposed check record under `review/checks/`, outside the plan content map. Include the digest of the checked content, latest events for all discussions and guidance, applied criteria, evidence links and timed GitHub result. This keeps the record out of its own digest. Recheck immediately before commit.
2. **Before pushing a linked PR**, record locally the exact successor commit, its checked parent and full reviewed tree including the new record.
3. **After pushing**, verify that exact successor on GitHub, even after lost acknowledgement. Repeat all feedback checks against it and confirm the head again. Keep this timed result outside the commit to avoid another push. Withhold clearance until confirmed.
4. **If a different head appears**, [recheck automatically](#recheck-a-rebased-review). Separately establish that the intended successor landed, using verified history or a confirmed receipt. Identical files after a rebase cannot prove which push landed. Show **Publication unverified** until reconciled if proof is missing.

During that last GitHub check, a phone can post a new local comment without moving the remote branch. Before showing a clear result, take the series lock again and compare the current local inputs with the reviewed ones, accounting for the expected publication. If they changed, retain any proof of publication and repeat the affected checks. A fresh clone can read the recorded claim but still needs a current check.

### What survives later changes?

Extend [the Git history guard](../../Tools/CI/ci_review_history.py) and [portable validator](../../Apple/Apps/MrReview/Portable/README.md#independent-publication-check). Export the discussion, guidance, referenced evidence and check records alongside the relevant plan inputs. Compare each changed tree to its predecessor, including a squash. Reject edited history, lost events, changed immutable evidence or invalid transitions. Deleting an open file cannot resolve a thread. Archiving a page cannot exempt it from review.

A discussion can start before the first named revision. Today the history checker looks for `review/versions/`. Extend discovery and export to include series with review records even when that directory is absent. Check **new** claims against that tree. Accept ordinary open reviews and later reopenings. Only a live check can assess unpublished changes and current GitHub feedback.

A reopened thread or changed plan invalidates the current result. Recompute the effect of guidance changes even with identical prose. A new hint alone needs no approval. Invalidate decisions or evidence whose inputs changed and keep historical delivery evidence, including legacy completions. Investigate incorrect claims and reopen affected plans under [the existing contract](../AGENTS.md#structure-and-ownership). Link genuinely new scope to follow-up work.

## Enable immediate answers last

Keep credentials on the Mac. The service starts the [Codex ACP adapter](https://github.com/agentclientprotocol/codex-acp) over local pipes. Negotiate capabilities before opening a session. Ask for a fork with a distinct ID. Only an explicitly fresh binding can start an empty session. A batch may resume only the original. Test other adapters against the same permissions, context and interruption cases before offering them.

### Why a saved thread cannot start a job

Someone could commit a forged request, or an agent could quote a question in a reply. Require a separate authenticated action. This also applies when moving an existing message to **Ask now**.

Before writing the message or transfer event, save permission privately in the service store. Identify the owner and grant, exact private agent binding, checkout, branch, current opening of the thread, exact message, new assignment and source revision or draft digest.

Imagine moving a question away and back while the Mac restarts. The old job still refers to the right words. Sending them to the model again under the old permission would disclose them before the late reply check could help.

Reconcile both records on restart. Immediately before each model request, including retries after a pause, verify the original grant, source and live assignment against the saved permission and durable event. Skip stale work. Offer retry for a saved message missing permission. Keep scheduling and temporary failures private. Expose status through typed API operations.

### What the model can see and return

Explain that the configured Codex provider may receive conversation history, the question and relevant files. Show the destination before each send, transfer or retry. Recheck that binding after opening the session and before sending the question. A new link needs new consent.

Give the fork the original excerpt and recent discussion. Let it search and read the trusted checkout. Ask it to cite evidence and distinguish the selected version from today’s files. Limit inspection to read operations. Decline requests for elevated permissions, edits, publication and external actions. Verify the effective tools because ordinary local command approvals may be too broad. If that boundary cannot be established, withhold the question.

Only the Mac may append the attributed reply after a successful turn. Discard tool events, reasoning and historical replay. Keep incomplete output private. Never mark the thread resolved. Before publishing, inspect what the reply reveals from the conversation.

### What if the agent returns late?

- Recheck current permission on the service executor, the source identity and the open assignment under the same lock as local commands. Do the final check and append without suspension. If sources changed, use a clearly labelled original snapshot only when verifiable. Otherwise request fresh context.
- Suppress late delivery after cancellation, resolution, a checkout switch or revoked access. A restart may repeat the model call. Reconnect and retry by request ID. Only the matching saved answer proves delivery, even if private status says success.
- Process follow-ups in order or label which earlier replies each saw. Recover worker progress and replies through REST after reconnect, including missed notifications. Use the [shared queue](SYNC.md#when-a-save-is-interrupted) for interrupted saves. A synced draft, queued item or socket notification cannot authorize dispatch or publication.

## Verification and recovery

Rehearse in a disposable checkout with controlled Git and paginated GitHub responses. Pause deterministically at dispatch, final append, staging and publication. For each failure retain source versions, accepted events, exact Git diff and reported clearance. Exercise checkout commands with the listener both running and stopped.

### Conversation and batch

- Run the [storage example](README.md#ask-now-or-add-to-batch). Get an answer before any commit. Only the thread changes in tracked files. Three edits stay queued. Add the fourth request and handle all four in one revision. Preserve the immediate answer once. Repeat with discussion alone and verify publication leaves the revision list unchanged.
- Seed a disposable conversation with one fact and put another only in a checkout file. Ask for both while the original stays open. Verify a distinct fork, the evidence, one reply and no other edits. Try a changed binding during setup, refused permission, unsupported adapter, busy original and uncertain batch delivery.
- Verify only an explicit request reaches the authorized batch agent. Retries keep its identity. Copying a request still shows pending delivery. The immediate worker rejects batch requests.
- With the server stopped, handle an edit, a clarification and a decline. Restart, inspect the same threads and retry a failed push. Each answer appears once. A second clone cannot certify the first before publication. Afterwards it recovers the discussion and explanations.
- From a fresh chat follow changed-plan and discussion-only handoffs, including guidance and fallback links. Check both app layouts and ordinary Git. A hidden open thread blocks sign-off. A highlighted passage alone has no effect.

### Interruption and transfer

- Pause before dispatch and after append. Restart, retry from another window and inspect the thread. Test a forged Git request, a reply asking for another job, a malicious figure, a moved target, cancellation and resolution followed by reopening.
- Crash between saving private permission and writing the transfer. In separate runs revoke access or transfer away and back before dispatch. Inspect the fake adapter's calls. No stale or incomplete request may send context.
- With a reply in flight, switch branches while the app stays open. Repeat by switching to another checkout of the same branch. Verify no unintended invocation, misplaced write, stale answer or duplicate.
- Let both apps sleep through a reply. Recover it on reconnect. Demonstrate visible offline status and deliberate transfer to a batch.
- Pause each agent during the move to immediate and back. Race transfer against reply delivery and edit start in both orders. Disconnect mid-edit and replay a lost transfer receipt. Only the final assignment can post after transfer. The paused edit stays visible across restart until reconciled. Other requests survive.
- Interleave an immediate reply before a batch reply in the same file and withdraw an edit underway. Require refreshed review, surface conflicts, preserve later events and compare the push with exactly what was approved. Resolve during staging and reject a stale claim.

### Guidance

- Give a fresh agent the phase 3 example without chat. Find an inherited requirement after resolution, use a hint and explain a preference departure. Change the requirement during delegation. Reject stale evidence, show the missing criterion and continue independent work. Once acceptance is current, plan sign-off can precede delivery evidence.
- Cite a real rule, overstate it, propose a new one and forge an owner label in Git. Only verified obligations bind. Race adoption with amendment and withdrawal. Require one effective decision or a visible conflict. Try a detached target, later hint and declined proposal. None starts a thread.
- Request an edit from guidance alone. Check the criterion, named revision and reason. Withdraw the note while a separate rule still applies. Change that rule alone. Catch stale evidence before sign-off and reconcile the remaining sources.
- Publish guidance alone and recover it in a clean clone. Propose a recurring preference as a skill edit. Verify no write before authorization. Exercise the normal edit path and inspect the backlink.

### Sign-off and completion

- Answer without resolving. Resolve locally while GitHub stays open, then reverse the combination. Each blocks sign-off. Exercise missing pages, deleted threads, malformed events, stale heads, failed final pages of feedback and new replies between checking and completion. Withhold the claim and allow independent authorized work.
- Reproduce the merged plan PR and two open implementation PRs. Rebase with identical inputs and verify automatic refresh and evidence reuse. Resolve the answered, outdated thread on the merged PR without pushing. Verify refresh removes the blocker. Repeat with a changed base diff, inaccessible page and moving head during pagination. Never show stale clearance.
- Deliver a local comment during the final GitHub page fetch while the remote commit stays fixed. Keep the verified push and show the new blocker.
- Exercise the expected publication commit, a lost acknowledgement and unrelated drift separately. Remove proof of the successor and require **Publication unverified**. With discussion and guidance clear, publish the final resolution and satisfy delivery checks before recording completion.
- Start from a clear check and reopen a thread. Repeat from a clear check by delivering a previously offline comment. In both cases verify the result goes stale and history survives. Withhold implementation when only planning was requested.

### Rollout checks

Run the revised skill end to end, including fresh-session resume. Repeat [phase 3’s checks](03-discussion.md#how-to-check-the-result), guidance sync and checks, command, API and native app tests. Exercise CI classification and required fallback lint with an ordinary open review and an invalid completion claim.

Include a draft with an open thread and no named revisions. It should pass validation. Add a completion claim to that same tree and expect rejection. Run the following checks on the prepared fixture.

```sh
./sync-agents --check
python3 -m unittest Tools.CI.Tests.test_ci_review_history Tools.CI.Tests.test_ci_workflows
python3 -m Tools.CI.ci_review_history --staged
```

Record evidence, review and publish. Keep the existing review process until the complete workflow passes.

## Requirements and decisions

| Scope | Source |
| --- | --- |
| Save discussion, answer now or in batches, and link back from chat | [Stories 02–04 and 09](README.md#user-stories), [R-06, R-07, batch handoff for R-12 and R-19](README.md#requirements), [Q-15](README.md#immediate-discussion-decision) and [Q-38](README.md#planning-agent-decision) |
| Transfer requests and check both review channels | [R-08 and R-19](README.md#requirements), [original decisions](README.md#questions-and-resolutions), [Q-35 and Q-36](README.md#discussion-and-sign-off-decisions) |
| Carry guidance through delivery | [US-18 and R-36](README.md#carry-guidance-into-implementation), [guidance decision Q-26](README.md#guidance-decision) |

[Exclusions X-01 through X-03](README.md#not-required-and-explicitly-avoided) still apply. This phase runs locally on the Mac. It adds no public service, in-app plan editor, automatic publication or execution of plan content. Discussion and revision history must travel in Git.

## Progress and resume point

December 6, 2026 · Q-15 adds immediate replies. Q-26 adds guidance to handoff, acceptance and evidence while preserving separate local and GitHub checks. Refinement against 02 uses its exact-tree check and keeps private dispatch distinct from Git publication. The implementation results follow below.

**Ordering assessment.** The [transfer example](#change-who-answers) explains why checking the agent name can admit a stale answer. A fresh assignment ID and one checked append rule out that sequence. Reproduce it deterministically alongside cancellation and reopening.

No existing model covers the worker. If the actual adapter introduces an independent delivery path, revisit [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) before enabling it. Compare both designs under transfer, cancellation, restart and late return. Require at most one visible answer and none for a retired assignment. No local ordering can freeze remote feedback.

December 6, 2026 · Readiness review distinguished the expected publication commit from intervening changes and added an independent check of its live feedback.

December 6, 2026 · [Q-35–36](README.md#discussion-and-sign-off-decisions) make transfers immediate on acceptance and require automatic rechecks across rebases. A retired agent cannot append a late answer. An unchanged patch cannot resolve a thread.

December 6, 2026 · Reviewers found the decisions hard to distinguish from the build instructions. The revised page follows a storage question through a transfer, publication and sign-off, then explains how to implement and test those choices. The agreed behavior is unchanged.

Technical review added checks before sharing context with a model, before clearing a review after a push and before the first named revision. A late reply check alone cannot prevent a stale disclosure. A verified push alone cannot account for a new local comment.

### Implementation and review evidence

[#677](https://github.com/kyleve/Stuff/pull/677) lets you preview a batch, copy its reference to an authorized planning conversation and check whether a decision is clear. [#678](https://github.com/kyleve/Stuff/pull/678) adds immediate questions and optional direct delivery to Codex.

- **Review batch** keeps the copy-to-chat handoff available when the original is busy. Review caught omitted pages, invisible deletions and the possibility of carrying another commit. The preview pins the parent and shows removals. Verify the entire outgoing range before pushing.
- **Check review** follows the [clearance procedure](../../Apple/Apps/MrReview/Tools/Clearance.md). The operator confirms the designated checkout, all PR associations, authority and adequacy of evidence. An optional watch refreshes GitHub while the Mac serves. It never posts. The app treats old reports as historical. A check can become stale immediately after the reported time.
- The [publication test](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/ClearanceCommandTests.swift) uses real commits and simulated remote responses. Independent review found that a force push could restore the old comparison after removing the decision. Arrival and current eligibility now have separate checks. A local-only verification cannot establish a GitHub push. A disposable unlinked series passed the command sequence through verification. Both staged and push exports rejected the same decision introduced against changed plan bytes.
- The [planning procedure](../../.agents/skills/planning/references/local-review.md) explains how to resume with guidance and compare both review channels. Preserve private queues, pending batch references and proof before resetting a pre-release installation.

**Checks after separating the reviews.** The batch build uses `mr-review-0004-batch` so it rejects mismatched clients, including the earlier experimental build. Its host suite passed two API tests, 50 document tests, 19 service tests and the real command and HTTPS exercises. The simulator passed 52 Core, UI and app tests and matched 11 images. The unsigned Catalyst build passed. The installed walkthrough remains open.

The earlier combined build at `d4f6c6e8e` also exercised a stopped-service batch in a disposable checkout. Replaying the reply recovered the same event and left the thread open. Only the owner could adopt guidance. Resolution preserved it, and changing it invalidated earlier evidence. The [guidance example](../../Apple/Apps/MrReview/Portable/README.md#request-and-verify-a-batch) uses the latest event after starting an edit.

**Live feedback.** A read-only check of #665, #667, #669, #672, #675 and #676 found the three unresolved [owner discussions](README.md#planning-checkpoint) on #665. Treat this as a rehearsal. Reconcile links to examples and earlier work, refresh the comparisons and include the new implementation PR before a decision.

**Remaining acceptance.** Repeat the [installed reader walkthrough](03-discussion.md#implementation-and-review-evidence) and a fresh planning session with the owner’s real checkout. Exercise a real linked decision only after the owner settles the outstanding threads. The fixtures cover interruption and remote movement without posting a decision on the owner’s behalf. Keep sign-off and completion open. Use the clearance example when refining [04a](04a-pr-reader.md).

### Codex integration evidence

December 6, 2026 · [Q-38](README.md#planning-agent-decision) restores the original investigation requirement. We chose [ACP](https://agentclientprotocol.com/protocol/v1/session-setup) because the Mac can use one conversation protocol for both paths. The [Codex adapter](https://github.com/agentclientprotocol/codex-acp) starts the [Codex app server](https://developers.openai.com/codex/app-server). Forking, effective permissions and final-message metadata still need verification for each supported adapter version. See the [setup and trust boundaries](../../Apple/Apps/MrReview/Tools/Codex.md).

- A disposable Codex conversation stayed open while a second adapter forked it. The fork recalled a synthetic label and read a file. A competing resume failed. After release, the same conversation could resume. The Mac batch command also refused a repeat dispatch. No owner conversation was used for these tests.
- The [worker exercise](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/AnswerWorkerTests.swift) required both the public label from an earlier conversation and a random value stored only in tracked Swift code. The first prompt withheld the label as private. The revised fixture explicitly authorizes sharing that public example. Codex returned both, and replay preserved one reply and an open thread.
- Ordinary Codex settings can include command exceptions, inherited tools and automatic goals. In review, a project configuration added an unexpected tool even though the operator’s tool list omitted it. Questions now start in a private empty directory. A [regression check](../../Apple/Apps/MrReview/Tools/ACP/README.md) verifies that project settings cannot add that tool. The separate reader limits repository inspection to tracked text. It declines requests for client actions. The batch path disables automatic goal continuation so resuming cannot intentionally start an unrelated goal. Only a trusted operator can request workspace editing.
- The [protocol tests](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/ACPConnectionTests.swift) cover interrupted output, wrong destinations, refused permissions, cancellation, busy conversations and competing batch sends. Recheck the exact binding and assignment immediately before sending a question and before posting. Only the existing series writer can accept the reply. A durable reservation before sending a batch trades possible manual recovery for avoiding an automatic duplicate. Manual pastes and external effects still require reconciliation. Deterministic tests exercise these ordering choices. No existing formal model changes.

**Delivery.** [#678](https://github.com/kyleve/Stuff/pull/678) introduces Ask now with Codex. The [named revision](review/versions/0d6fe439-4ff9-4c58-9bcc-c518c323973b-ask-the-planning-agent-through-acp/README.md) records the earlier on-device experiment. The following results came from the original combined implementation at `77bab0d96`.

- On the combined branch, `./test MrReviewHostTests` passed, including 51 document tests, six policy checks and the command and HTTPS exercises. The service suite skips the signed-in worker by default. We ran it separately against a disposable conversation. The real adapter also passed the [tool inventory check](../../Apple/Apps/MrReview/Tools/ACP/README.md#verify-a-change) with a loopback provider.
- The simulator passed 56 Core, UI and app tests and 13 snapshot comparisons. The unsigned Catalyst build passed. These checks use sample review data. The paired installation and the owner’s conversation were left alone.
- Guidance sync, formatting and all six named revisions passed their checks. The private setup requires matching `mr-review-0005` builds. Keep the existing reader available until the owner is ready to switch.

The owner requested separate reviews of batch handoff and immediate answers. The implementation and all six named revisions match the original combined branch byte for byte. The [discussion review](https://github.com/kyleve/Stuff/pull/676) now introduces the pending list, the [batch review](https://github.com/kyleve/Stuff/pull/677) introduces the verified handoff, and [this review](https://github.com/kyleve/Stuff/pull/678) adds Codex.

After the split, `./test MrReviewHostTests` passed again. The simulator passed 56 Core, UI and app tests and matched 13 images. The batch slice also passed 75 review history and CI tests. We verified all six named revisions and checked 820 local links across the final plan. The signed-in exercise above used the same implementation before the split.

**Resume here.** Use the [laptop trial](05-tailscale.md) to verify a linked question and an approved batch with the owner on matching builds. Inspect what each reply shares before publishing. The original conversation may be busy and its saved history may lag. Test the actual desktop interaction, accessibility and linked clearance before acceptance. The [PR discussion design](04c-code-discussion.md#ask-about-code-in-private) covers linking a PR to its originating agent conversation. Keep its implementation outside this walkthrough.
