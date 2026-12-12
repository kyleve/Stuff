# 04c — Submit code comments to GitHub

- **Status** outline
- **Depends on** [04b — Diff rules](04b-diff-rules.md)
- **Shared context** [PR review](README.md#review-a-pull-request)

A question on a removed line is still useful after the author rewrites the function. Write a reply, check which PR will receive it and submit it from Mr Review. Later, open it from the discussion list, reveal the original side even inside a folded range and return to your reading position. Show when the current code differs. A plan discussion stays a plan discussion when opened from a PR.

[US-07 through US-09](README.md#user-stories) need [R-17 and R-20](README.md#requirements). Carry forward the [scope boundaries](README.md#not-required-and-explicitly-avoided). Keep GitHub, local review and any unsubmitted draft clearly labeled.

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

To share an excerpt, explicitly select text and **Copy to draft**. Show the pending private code draft, preserve existing text and identify agent-authored material through editing, preview and submission. Distinguish who wrote the excerpt from who posts the comment. Leave other messages and private metadata behind. Copying sends nothing. Only the separate submission below publishes the reviewed text.

## Submit exactly what the owner inspected

1. Select added or removed lines, start a thread or reply to an existing one. Offer a review of staged comments including the account, repository, PR, head, original lines, recipients' visibility and complete text. A reply may have different publication timing from a new review. Label separate actions explicitly.
2. Require an explicit **Submit to GitHub** action for the displayed items. No GitHub write on typing, saving, viewing, navigating, reconnecting or asking the agent to review local plan comments. Never include an existing pending GitHub review implicitly. Keep approvals, requests for changes and merging outside this delivery.
3. Run only the authorized GitHub operation on the Mac through a narrow, authenticated interface using `gh`. Bind submission to the displayed account, repository, PR, base ref and tip, merge base, head, targets and exact draft contents. A retarget can change the patch even with an identical head. Recheck access and anchors against the actual GitHub diff. Require renewed review on drift. A changed or unsupported location keeps its draft. Never guess a nearby line. Keep credentials, command execution and arbitrary API forwarding out of the client.
4. Show confirmed GitHub links and retain any failed or uncertain items. Refresh both endpoints after submission. If the comparison changed during delivery, report the actual destination and any outdated or uncertain status. Reconcile remote IDs and results before any retry. When delivery is ambiguous, show what to check and withhold automatic replay. Serialize competing submissions for the same drafts across devices.

[GitHub review comments](https://docs.github.com/en/rest/pulls/comments) use original line and side information. [Review submission](https://docs.github.com/en/rest/pulls/reviews) distinguishes pending from submitted reviews. Check the current API and existing pending-review behavior during refinement. Mr Review must preserve the owner's own words. Agent-authored GitHub work continues through [github-workflow](../../.agents/skills/github-workflow/SKILL.md), including authorization, attribution, reply and explicit resolution rules. No new automatic resolution follows from a reply.

## Refinement and proof

After 04b, use its actual anchors to specify draft storage, the submission preview, the Mac operation boundary and recovery after partial delivery. Follow [Q-10](README.md#pr-review-decisions). Reassess ordering for “two devices submit the same draft while the first response is lost”. Require evidence that the second cannot silently duplicate a post. If local serialization and deterministic failure tests leave a material ordering choice, apply the [protocol assessment](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) before settling it.

Exercise an old-side comment, a multiline range crossing a fold, a code-only PR, a plan with both comment types, incomplete pagination, a force push and a base-only change before or during submission. Test cancellation, wrong account, lost permission, an unrelated pending review and an interrupted reply after remote success. Verify zero writes before explicit submission, accurate partial results, preserved drafts and no accidental approval or resolution. Use controlled fixtures for failures and a separately authorized test PR for actual delivery. Confirm the GitHub permalink and the same conversation after refresh. A local plan comment must stay out of this submission.

For [Q-15](README.md#immediate-discussion-decision), interrupt a private question, reopen it after a new push and recover one attributed reply at the old target. Include a source comment that asks the worker to publish or edit. Check the working tree and outgoing requests after asking, copying one paragraph and finally submitting. Only the last step can send feedback to GitHub. Verify the selected excerpt, attribution and owner edits, with the rest of the exchange still private.

## Resume point

December 6, 2026 · Q-15 adds private questions before the existing explicit GitHub submission. Expand after 04b. No live review action is authorized by this planning request.

December 6, 2026 · [Q-38](README.md#planning-agent-decision) extends conversation linking to this outline. Test a busy original and distinct plan and PR conversations when refining 04c. No PR dispatch ships in 04.
