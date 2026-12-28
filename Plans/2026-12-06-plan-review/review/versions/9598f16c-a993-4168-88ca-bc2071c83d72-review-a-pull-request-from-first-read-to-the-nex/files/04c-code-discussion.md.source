# 04c — Submit code comments to GitHub

- **Status** ready
- **Depends on** [04b — Diff rules](04b-diff-rules.md)
- **Shared context** [PR review](README.md#review-a-pull-request)

A question on a removed line is still useful after the author rewrites the function. Write a reply, check which PR will receive it and submit it from Mr Review. Later, open it from the discussion list, reveal the original side even inside a folded range and return to your reading position. Show when the current code differs. A plan discussion stays a plan discussion when opened from a PR.

[US-07 through US-09](README.md#user-stories) need [R-17 and R-20](README.md#requirements). Carry forward the [scope boundaries](README.md#not-required-and-explicitly-avoided). Keep GitHub, local review and any unsubmitted draft clearly labeled.

## Review focus

- [Where will this go?](#make-the-destination-obvious-before-anyone-types) Check the difference between a comment on a rendered plan, a draft on its Markdown diff and a private question.
- [Recover a submission](#if-the-connection-drops). If the phone loses the acknowledgement, can you finish on the laptop without posting twice?

## Keep the conversation tied to the right code

Load relevant GitHub review threads, replies, summaries and PR conversation using the [existing feedback procedure](../../.agents/skills/planning/references/github-review.md). Keep links to their originals. Distinguish resolved, outdated and unreadable. Show incomplete retrieval and the last successful refresh. Never silently convert a partial result into zero discussions.

Use the original comparison, commit, path, side, source line range and quoted context. Display row numbers change when a rule folds a block. They cannot anchor a comment. A file-level comment also needs a home when no line is available. Retain the original context if a force push makes the current match ambiguous. Opening a thread reveals its target without modifying the repository rules or a temporary PR override.

Test a thread hidden by reduced context in **Skim**, then by an **Unimportant** fold. Verify the discussion count and expand to the exact original lines, including during a preview of proposed settings. A change of importance cannot hide a sign-off blocker, narrow required review, authorize submission or resolve a thread.

Keep local plan threads in the files from 03. Show separate source counts and actions in the shared view. A GitHub thread on a plan file stays on GitHub. If submitted feedback changes the plan, link that GitHub discussion when revising the plan through 04. Preserve owner resolution and the separate checks for relevant feedback. Reviewing code alone cannot complete a plan. A clear plan cannot approve a PR.

## Make the destination obvious before anyone types

In the rendered plan, **Comment on plan** uses the existing Git-backed thread workflow. In the raw diff, **Comment on GitHub** prepares a GitHub review comment, including on Markdown. Show the destination and visibility beside the composer and on the submit action. Cross-link related discussions without copying them. Changing views can never convert a private draft to a public or repository-visible post.

Keep unsent code comments private on the Mac, outside the working tree, scoped to the owner, repository, PR, comparison and target. Recover drafts after interruption. Show a pending count even when their files are folded. Distinguish a local draft, a GitHub pending review and a submitted comment. GitHub owns delivered code threads. Refresh their status there.

Add scoped API operations for private drafts, questions, GitHub thread reads and explicit submission. Use the [shared native controls](README.md#native-navigation-and-liquid-glass) for navigation, thread presentation and the submission preview. Keep a private reply draft intact if the owner changes windows or dismisses the preview.

Extend [private draft sync](SYNC.md#when-a-save-is-interrupted) to code. The Mac owns confirmed drafts. A device can hold protected unsynced edits. Test editing the same draft on both devices, a send racing an offline edit and a GitHub reply arriving outside the app. Preserve conflicting text and its visibility. Require explicit online submission. Reconcile a lost response before retrying.

## Ask about code in private

On the version change in [04b](04b-diff-rules.md), ask “Did the snapshot library change how it draws accessibility labels?” Choose **Ask now** for this message. Show the answer beside the selected change and label it private. The owner can follow up without preparing a GitHub comment.

Explain that private questions stay outside Git and GitHub. The configured Codex provider may receive the selected context and retain history.

Privately link each repository and PR to its originating agent conversation. Reuse the [read-only ACP fork from 04](04-review.md#connect-the-planning-conversation) with a private destination. Let the reviewer choose the correct origin when a PR and its plan have different conversations. Pin the question, conversation and original comparison, including side and range. Supply permitted source context as data. If evidence is missing, say what could not be checked. Save the exchange and retry identity with the private code drafts, outside tracked files. Never route it into a plan batch, change code, resolve a thread or call a GitHub write operation. Keep late answers with their original comparison.

A code-only PR can have no checkout. Replace the plan worker’s working-copy tools for this question with bounded reads of the permitted pinned trees, or restrict it to the selected excerpt and disclose that limit. Recheck the origin and authorization before each read and before releasing an answer. Test with an unrelated dirty plan checkout, no PR checkout and access revoked or rebound mid-answer. The dirty bytes must never enter the request.

To share an excerpt, explicitly select text and **Copy to draft**. Show the pending private code draft, preserve existing text and identify agent-authored material through editing, preview and submission. Distinguish who wrote the excerpt from who posts the comment. Leave other messages and private metadata behind. Copying sends nothing. Only the separate submission below publishes the reviewed text.

## Submit exactly what the owner inspected

1. Select added or removed lines, start a thread or reply to an existing one. Offer a review of staged comments including the account, repository, PR, head, original lines, recipients' visibility and complete text. Stage replies alongside new comments. Allow any subset of private drafts, including a single reply. An [existing GitHub review](#include-an-existing-pending-review) has to go out as a whole. Show what stays private.
2. Require an explicit **Submit to GitHub** action for the displayed items. No GitHub write on typing, saving, viewing, navigating, reconnecting or asking the agent to review local plan comments. Never include an existing pending GitHub review implicitly. Keep approvals, requests for changes and merging outside this delivery.
3. Run only the authorized GitHub operation on the Mac through a narrow, authenticated interface using `gh`. Bind submission to the displayed account, repository, PR, base ref and tip, merge base, head, targets and exact draft contents. A retarget can change the patch even with an identical head. Recheck access and anchors against the actual GitHub diff. Require renewed review on drift. A changed or unsupported location keeps its draft. Never guess a nearby line. Keep credentials, command execution and arbitrary API forwarding out of the client.
4. Show confirmed GitHub links and retain any failed or uncertain items. Refresh both endpoints after submission. If the comparison changed during delivery, report the actual destination and any outdated or uncertain status. Reconcile remote IDs and results before any retry. When delivery is ambiguous, show what to check and withhold automatic replay. Serialize competing submissions for the same drafts across devices.

[GitHub review comments](https://docs.github.com/en/rest/pulls/comments) use original line and side information. [Review submission](https://docs.github.com/en/rest/pulls/reviews) distinguishes pending from submitted reviews. Mr Review must preserve the owner's own words. Agent-authored GitHub work continues through [github-workflow](../../.agents/skills/github-workflow/SKILL.md), including authorization, attribution, reply and explicit resolution rules. No new automatic resolution follows from a reply.

## Include an existing pending review

Suppose you already drafted two comments in GitHub and wrote a third on the laptop. The default preview keeps the two groups separate. GitHub submits a pending review as a unit. Show its account, commit, summary, all comments, replies, targets and current status. Offer **Include this pending review** only after a complete read and a compatible comparison check. Make the final button count everything that will go out. Selecting the existing review includes both of its comments. Include it and select the laptop draft to submit all three together. To send just one of the first two, edit the pending review on GitHub first. To send just the laptop draft, deal with the existing review first. Until then the third stays private.

If you decline, keep the private drafts and link to the existing review. Never submit around it, delete it or recreate its contents. If it was created from another head, cannot be inspected in full, has an unsupported event or changes during preview, stop and explain what needs another look. Require fresh consent for any changed set. Adding a selected draft after confirmation can leave it pending on GitHub even if final submission fails. Label that state and keep it out of subsequent new additions.

## Resolve or reopen separately

Offer **Resolve on GitHub** or **Reopen on GitHub** when the current viewer has permission. Show the exact thread and recheck permission, latest replies and state before the owner acts. Use a distinct online operation addressed to its thread ID. Reconcile an uncertain result by reading the thread again. Show concurrent changes and the observed final state. Never infer resolution from posting, ask a worker to resolve, or propagate a GitHub action into the plan. Refresh outstanding feedback and clearance inputs.

## If the connection drops

Suppose you submit two comments from your phone. GitHub saves the first into a pending review, then the mini loses the second response. The laptop should show one confirmed pending comment and one uncertain result. Neither has confirmed publication. Keep both drafts. Offer **Check GitHub**. Never start a second review to get past this state.

| Last evidence | What the mini does next |
| --- | --- |
| No request left the mini | Show the unsent items. Retry only within the same confirmed operation and unchanged scope. |
| GitHub may have accepted a write | Freeze those draft versions and remote review across devices, even under a new operation ID. Fetch the review, members, thread replies and submitted state. A timeout or an empty partial page proves nothing. |
| A pending review is partly populated | Show the exact confirmed members. Offer to continue only after checking identity, outstanding items and current owner intent. Leave uncertain items for reconciliation. |
| The review was submitted | Save each verified result and permalink. Retire only matching draft versions. Keep newer edits and unmatched items available. |
| Another client changed the review or PR | Stop before the next write. Show what changed and the remote link. Require a new inspection. If already submitted, disclose what actually went out and where. |

GitHub can change between our last read and its write. The [GraphQL inputs](https://docs.github.com/en/graphql/reference/pulls#submitpullrequestreviewinput) offer no atomic condition on both the head and membership. Explain that last-moment race in the preview. Check before and after. A client mutation ID helps correlate a response. Never assume GitHub deduplicates it. If a lost create cannot be identified uniquely, show the candidates, require the owner to inspect GitHub and leave the operation uncertain. Matching text alone cannot authorize another send.

## Build in this order

1. **Read discussion.** Extend the mini’s [GitHub reader](README.md#what-already-works-on-the-mini) with typed pages for PR conversation, reviews, threads and replies, including original coordinates and viewer permissions. Bind freshness and pagination to the account and PR. Add markers, an all-discussion list and a route back from detached or outdated context. Keep general conversation readable with links to GitHub.
2. **Keep drafts private.** Extend the service’s `PrivateDrafts` and device outbox with stable IDs and expected versions. Preserve competing text for the owner to reconcile. Retain the original source through restart. Add the private ACP destination below the plan-specific worker. Leave it unavailable with setup instructions when there is no authorized origin. Ordinary drafts work without ACP.
3. **Preview and deliver.** Freeze selected draft versions and targets. Serialize writes per host, account and PR on the mini. Persist the intent and next operation before each network call, then save the returned IDs and status before advancing. Keep network waits outside the library lock. Use a fixed set of GraphQL operations via `gh`, send text as input data and redact diagnostics. Never enable blind transport retries for mutations.
4. **Verify the remote review.** Reuse only the exact pending review the owner included. Otherwise create one at the inspected commit, omitting the submission event. Stop if an unexpected pending review appears. Address its exact ID for [file or range comments](https://docs.github.com/en/graphql/reference/pulls#addpullrequestreviewthreadinput) and [thread replies](https://docs.github.com/en/graphql/reference/pulls#addpullrequestreviewthreadreplyinput). Validate the entire pending body and membership against the preview before submitting that ID as `COMMENT`. Fail closed on incomplete data, access changes or an unsupported target. No fallback to a different posting method. Recover the journal on startup and after a disconnect. Refresh both devices from confirmed receipts.
5. **Prove the API behavior.** On a separately authorized disposable PR, verify that file, old-side, multiline and reply inputs really remain pending together and appear only as expected on submission. Inspect visibility with a second reader if available. If GitHub publishes any operation early or cannot represent a target, disable that path, retain its draft and revise the promise before release.

## Acceptance and verification

Run the [shared checks](README.md#how-to-build-and-check-each-pr-phase). Use a scripted GitHub adapter with a durable call ledger. At every remote step stop before send, after remote acceptance and after local receipt. Restart and race the other device. Count actual mutations, including a second identical comment by another client. Confirm a known result or a visible hold with no duplicate attempt. Exercise including an existing review, declining it, changing its summary externally and trying to include only part. Verify summary preservation and exact membership. Resolve and reopen with permission, then remove permission or add a reply mid-action. Verify fresh inspection and unchanged plan threads. Inject an external pending edit just before and just after the final check. The first stops submission. The second requires an accurate account of the race.

Exercise an old-side comment, a multiline range crossing a fold, a code-only PR, a plan with both comment types, incomplete pagination, a force push and a base-only change before or during submission. Test cancellation, wrong account, lost permission, an unrelated pending review and an interrupted reply after remote success. Verify zero writes before explicit submission, accurate partial results, preserved drafts and no accidental approval or resolution. Use controlled fixtures for failures and a separately authorized test PR for actual delivery. Confirm the GitHub permalink and the same conversation after refresh. A local plan comment must stay out of this submission. Test a pending review created elsewhere. Verify its summary, replies and selected additions on GitHub. A permission or API limitation must leave an explicit path to finish there.

For [Q-15](README.md#immediate-discussion-decision), interrupt a private question, reopen it after a new push and recover one attributed reply at the old target. Include a source comment that asks the worker to publish or edit. Check the working tree and outgoing requests after asking, copying one paragraph and finally submitting. Only the last step can send feedback to GitHub. Verify the selected excerpt, attribution and owner edits, with the rest of the exchange still private.

## Progress and resume

December 7, 2026 · [The PR decisions](README.md#designing-pr-review) extend Q-10, Q-15 and [the ACP decision](README.md#planning-agent-decision). A busy original conversation and a distinct plan conversation both need tests. No implementation or real GitHub write is authorized by this design. After authorization and 04b, verify read pagination and anchor mapping first. Record each result, any outstanding live trial and publication here.
