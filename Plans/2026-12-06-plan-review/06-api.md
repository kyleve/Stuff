# 06 — Share the Mr Review API between the browser and app

- **Status** outline
- **Depends on** [05 — Private browser access](05-tailscale.md)
- **Shared context** [Review from the Mac mini](README.md#review-from-the-mac-mini)

Suppose the phone posts a comment and loses its connection before receiving the response. The browser already shows the question. When the phone retries, it should learn that the original comment was saved. It must never create a second question or attach it to a different plan.

This delivers [US-05 and US-06](README.md#user-stories) through [R-10, shared link targets for R-12 and PR support for R-18](README.md#requirements). Preserve R-03–09 and [X-01–06](README.md#not-required-and-explicitly-avoided). The proposed interface is versioned JSON over the same private HTTPS origin.

## Stabilize what the browser already does

By this point the reader can already load pages and save discussion. Document and test those operations for a separately installed client that may lag behind the server. Reuse the same parsing, anchor matching, authorization, validation and file writes as the browser and local agent. Keep the CLI usable with the server stopped. Avoid a second implementation of review policy.

| A client needs to | Contract to prove |
| --- | --- |
| Find or reopen a review | Return only explicitly exposed reviews. Bind live plan identities to the checkout, branch and plan. A pinned PR can open independently. Let a link select the same page, comparison or thread on either device. |
| Read the draft or a named revision | Supply revision identity, content digest, change explanations, safe figure access and a consistent comparison. Never mix a new figure into an old page. |
| Inspect [review focus](README.md#read-just-the-focus-areas) | Return ordered reasons, placements, unplaced references and source identity. Tie plan entries to the selected version. Identify the PR body read and the comparison it was mapped against. Refresh a changed body even at the same head. |
| Discuss a passage | Provide canonical text and figure targets that both clients can address, including detached threads. Preserve the original selection across rendering differences. |
| Prepare a plan batch | Preview the exact items and publication scope. Support a copyable handoff. If connected, require separate authorization and explicit confirmation to deliver the identified batch once. |
| Request an answer | Distinguish an ordinary saved message from an explicit **Ask now** for that message. Return a durable request ID and observable progress, including failure or cancellation. Let a reconnect recover the answer without requesting it again. |
| Reply, reattach, resolve or reopen | Authenticate the actor on the Mac. Require an expected target and state plus an operation ID. Return the prior result on an identical retry. Reject changed payloads, stale decisions and wrong destinations without losing typed text. |
| Refresh and assess status | Expose changes and removals since a known state or offer a full refresh. Separate saved, committed and published evidence. Distinguish open, unknown and last checked. Keep the agent's separate live GitHub check. |

Define one versioned review destination for the [chat links](README.md#open-the-change-from-chat). Include an opaque review ID, page, draft or named revision, and optional comparison base, anchor and thread. For a draft carry the expected content digest through both URL forms and authentication so each client can flag later edits. Use that same destination in the private web URL and the [`mrreview://` app link](07-ios.md#open-a-review-from-chat). Keep the host and credentials in client configuration. Round-trip fixtures through link generation, browser navigation and a second decoder. Check encoding, unknown versions, deleted targets and older links after an upgrade. An unavailable target must never silently open another checkout or revision.

For PR destinations include the repository, PR, comparison identity and original path, side and range where applicable. Scope code drafts to that identity even without a plan. Require separate permission before crossing into unpublished plan content. Resolve identity on the Mac and check exposure before returning any source. Serve the complete inventory, fold explanations and original coordinates from 04a–04b. Evaluate the owner’s rules once on the Mac so two regex engines cannot disagree. Scope overrides by repository and PR. A direct code link temporarily expands its target.

Supply full content and discussion coordinates independently of **Focus only**. Check both clients against [04b’s precedence example](04b-diff-rules.md#when-focus-meets-a-personal-rule), including counts and explicit reveals. Change one PR reason without a push and verify that neither client alters the selected plan's focus.

Distinguish saving a plan event, retaining a private code draft and submitting identified feedback to GitHub in [04c](04c-code-discussion.md). Validate the actor and expected state for each. Return individual outcomes and permalinks or an explicit unknown result. Test two clients trying to send the same draft during a refresh. No general credentials or arbitrary GitHub operations belong in this API.

For [R-19 and R-20](README.md#requirements), the Mac binds a question to its authenticated owner, permitted discussion, exact input and revision. It controls what the worker can read and where it may return one answer. Clients cannot supply commands, extra context paths or a different destination. Check permission even on retries and status reads. Distinguish a saved question from acceptance by the worker. Reusing an operation ID with different input fails.

Keep **Copy to draft** separate from asking and submitting. Bind the selection to the original private message and expected draft version. Preserve attribution on the Mac. Test a lost response and concurrent edits from a second device. Recover one answer and one selected excerpt without overwriting edits or sending feedback.

A phone may read cached content while disconnected. It cannot certify completion or claim that a pending write has reached the Mac. Make incompatible versions, lost authorization and unavailable reviews distinguishable so clients can recover without guessing. Never accept arbitrary paths, Git operations, actor labels or commands from a client.

## Evidence needed for refinement

After 05, trace a browser session against the actual private route. Use [Q-07–09](README.md#later-decisions) to settle credentials, discovery and the minimum mobile reading experience before freezing the contract. Decide how long links and retries survive a server upgrade. Preserve the single-writer guarantees in [03](03-discussion.md) and revisit protocol verification if a new queue or writer changes the ordering.

During implementation, drive the same disposable series from the browser and an independent HTTP client. Compare revision bytes, anchor placement, thread state and the resulting Git diff. Also compare the same mixed PR in both clients, including a rule override, a hidden-range link and interrupted GitHub submission. Repeat with no exposed worktree. Exercise overlapping resolves and replies, an interrupted acknowledgement across restart, revocation and an older client. Verify that the agent sees each accepted event once and that stale clients cannot clear a newer discussion.

## Resume point

December 6, 2026 · A separate contract check lets the web workflow settle before an installed client depends on it. Once private browser review works, expand this file with actual request and response examples, compatibility rules and repeatable contract tests. No API changes have been made.
