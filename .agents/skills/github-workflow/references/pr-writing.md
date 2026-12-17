# PR descriptions

### Writing the PR body

Squash merges use the title/body as the commit message. Write for both the reviewer opening the PR and someone reading the history months later.
Preserve human edits.
Prefer `type(scope): imperative description` using [BACKLOG.md](../../../../BACKLOG.md) conventions; prose titles suit cross-cutting work.

Start every PR body with the `## Change counts` section and the Markdown table from `./pr-change-counts`. Use `--base <ref>` for the actual PR base, including the parent branch for a stack slice, and `--head <ref>` when describing a different committed head. Regenerate the table whenever the PR diff changes.

#### Write a summary that stands on its own

Describe the situation that prompted the change, what happens now, and why the approach works. For a plan or groundwork PR, make clear what becomes possible later.
Use the names a reader already knows. Introduce implementation details when they explain a decision. A simple fix may take one sentence. Give a subtle failure enough room to show how it happens.

Here is an illustrative summary for a fix to stale search results.

> When someone types quickly, the search for “New” can finish after the search for “New York” and replace the results on screen. Even a cancelled search can return a response. The view now checks that the response belongs to the current request before showing its results.

Before publishing or updating, read the summary with the links and diff closed. Can you tell who is affected, what this PR changes and why? Move lists of files, commands and detailed review instructions to the relevant sections when they interrupt the explanation.

#### Link a plan

Follow the [planning PR rules](../../../../Plans/AGENTS.md#keep-proposals-reviewable). When proposing a named revision or implementing one, include this exact list under a top-level Markdown section. Replace the illustrative values. Keep each association in its own list, separated by prose.

```md
## Plan

- Plan: Plans/2026-12-06-plan-review
- Phase: 04a
- Revision: 6720353f-524e-48fe-b4ac-1081ac7f8b8e
- Planning PR: #687
```

Use one list per series. Pin the full named revision and set `Planning PR` to the PR that introduced it. When the same PR proposes and implements the revision, fill in its own number after opening. List phase IDs for that revision separated by commas. Link earlier revisions in prose so the reader sees one current reference per series.

For evidence-only or discussion-only follow-ups use ordinary links to the proposal and conversation. Unrelated PRs need no section.

Keep **Review focus** separate and optional. Explain why each target matters. Prefer a GitHub permalink to a file, heading or line range on the actual old or new comparison commit. Check both sides after a push. Clearly label background links that point elsewhere. Preserve the author’s prose.

#### Pick a tier

Use the [template](../../../../.github/PULL_REQUEST_TEMPLATE.md) selectively.
Small changes usually need Summary and Testing. Add Why, Design decisions, or Review focus when they answer a real review question.
Stack slices also identify position, parent PR, and whether the slice is groundwork or activates behavior.

For API or architecture changes, explain who owns the behavior and how the contract changes for callers. Name symbols when reviewers need to find a decision, follow a replacement or handle a removal. Omit inventories of changed symbols.
When review order matters, suggest where to start and explain what to look for there.
Persistence/wire changes explain old-data and parallel-install compatibility, losses, and upgrade order.
Call out breaking changes and dependent rollout steps.
Backlog changes include Linear links and remaining work.

Testing records exact commands, executed counts, and behavior covered. Label source-inspection conclusions, skipped checks, and runtime/device gaps.

#### Explain visible changes

For new screens or meaningful UI changes, include a representative set of reviewed screenshots/snapshots, usually one to three.

- Use synthetic/demo data and the reviewed revision. Follow [building-ui](../../building-ui/SKILL.md) and [running-tests](../../running-tests/SKILL.md).
- Before/after comparisons match device, appearance, data, and framing.
- Caption behavior, fixture/live capture, revision, and relevant settings; include alt text and a full-resolution link.
- Use persistent GitHub attachments or revision-pinned image URLs, including LFS images. Avoid local paths, expiring artifacts, and copies committed solely for the PR.
- Open the published PR to verify rendering/links; replace stale images after UI changes.
- Images do not prove interaction, motion, or VoiceOver behavior. Report unavailable visual evidence and remaining limits.

#### Explain complex flows with diagrams

Use Mermaid when it clarifies ownership, data flow, or lifecycle.
Name real components and relevant failure/cancellation paths; distinguish durable/in-memory state and async/atomic operations.
State omissions and avoid stronger guarantees than the implementation.
Verify syntax/rendering when available; otherwise report that limit.
