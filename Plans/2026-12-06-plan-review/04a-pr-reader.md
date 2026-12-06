# 04a — Read the code and its plans in one PR

- **Status** outline
- **Depends on** [04 — Answer questions and review batches](04-review.md)
- **Shared context** [PR review example](README.md#review-a-pull-request)

Open a PR and see what changed, what the author intended and what is still being discussed. In the dependency upgrade example, jump from the changed package version to the trial results and back to the same diff. If the author updates the plan tomorrow, you can still tell which proposal accompanied the code you read today.

[US-07](README.md#user-stories) needs [R-13 and R-14](README.md#requirements). Preserve the earlier review rules and [exclusions](README.md#not-required-and-explicitly-avoided). Extend the local Mr Review reader. Keep it useful for an ordinary code-only PR and for a standalone proposal before a branch is published.

## Start at the pull request

In Mr Review, open a PR link or select a known PR on the Mac. Show repository, number, title, base, head, last refresh and a link to GitHub. Provide a changed-file navigator, readable old and new lines with context and a complete comparison. Reserve original coordinates for the discussion markers in 04c. Keep selections and any unfinished input scoped to this PR when moving between files, plans or another PR.

Use GitHub metadata through `gh` and the actual Git objects for the selected comparison. Pin the base tip, merge base and head. For a stack, compare against the PR's actual parent. Surface a moved base, force push or newer head and offer refresh. Never silently substitute the current branch, dirty files or a fresh base for the selected pair. Preserve the older target and warn if its objects are gone.

Follow the [repository evidence](README.md#where-the-pr-diff-comes-from) for paths and coverage. Represent additions, removals, copies, renames, mode changes, binary files and submodules. Keep large or missing content discoverable with an explicit reason and a route to inspect it. A snapshot pointer is insufficient evidence for an image comparison. When both images are available, compare them at matched scale.

Treat PR objects as untrusted data. Load by verified repository, revision and path without switching checkouts, executing code, following repository symlinks or running external diff drivers. Restrict exposed repositories and PRs explicitly before adding private network access. Never let a URL become a shell command or arbitrary filesystem read.

## Embed the existing plan reader

| PR contents | What opens |
| --- | --- |
| No associated plan | A normal diff. No empty plan workflow to complete. |
| One or more changed series | Discover the owning series from both sides of the complete path list before filtering. Group changed pages, assets, history and threads under their overview. List each series once. |
| Relevant plan lives elsewhere in the repository | Allow an explicit association. Label its source and revision. Never guess by date or title. |
| Moved, deleted or incomplete plan | Offer the original side when available. Identify missing context. Do not silently display a similarly named plan. |

A **Plans** view opens the same reader, comparison controls and discussion identities used outside the PR. Start at the PR head, or label the original side for a deletion. Resolve unchanged siblings and figures from that tree. Keep the raw Markdown diff available. Never treat an archived copy as another live series.

Offer **Live draft** separately when the designated checkout exists. Label the source of the current conversation even beside historical content. A local comment on the PR version retains its original target and goes through the same checked writer and completion gate as standalone review. If the checkout is absent or mismatched, keep the immutable content readable and explain why local actions are unavailable. Never manufacture a second conversation to make a view writable.

Carry [R-19](README.md#requirements) into that same plan composer. Default each message to **Add to batch**. **Ask now** requests one contextual answer in the plan thread, including when the question concerns a historical figure. Keep it open for the owner. Edits and publication wait for a separate request. Questions on raw code follow [04c](04c-code-discussion.md#ask-about-code-in-private).

## Which PRs count toward plan sign-off?

Extend [04’s check](04-review.md#when-can-the-agent-declare-success) from a linked PR to the full set associated with the series. Include existing links, changed series and explicit associations, even when the plan itself was unchanged. Keep confirmed associations discoverable in the series handoff across checkouts. Track their provenance. A navigation preference, filter, closed tab or later push that drops the plan file must never remove a review obligation. Record corrections to mistaken associations and why they no longer apply.

Refresh every linked review for relevant feedback before sign-off. Record the checked set and revisions, flag inaccessible sources and show which PR still blocks. Keep private code questions and drafts separate from submitted feedback and clearance evidence. Show outstanding drafts separately. Let the owner raise a material plan question in the plan without copying a private exchange automatically.

## Refinement and proof

After 04, use the actual reader and checkout handoff to refine discovery, source selection and thread access. Exercise a code-only PR, a plan-only PR, multiple series, a deleted page and a PR with an unchanged linked plan. Switch from a pinned figure to a different dirty draft and back. A direct plan link and the embedded view must show the same saved thread. Preserve diff position through the round trip. Opening a plan from a chat link must still reach the precise review when its PR has closed.

Link the same series to two PRs, leaving a relevant unresolved thread only on the second. Verify that sign-off stays blocked from either entry point, including after filtering, reopening the checkout or losing access to that PR. Exercise an unrelated thread and a private draft separately.

Compare the complete file inventory with Git in a disposable stacked repository. Change the base and head independently, interrupt loading and withhold a large blob. Account for every missing item explicitly. An old response cannot replace a newer review. Include a malicious filename and a plan with unsafe markup. Reading a PR leaves the checked-out branch, index, working files and review decisions untouched.

## Resume point

December 6, 2026 · The owner suggested making plan review part of PR review and chose an independent tool after 04. Follow [Q-13 and Q-14](README.md#pr-review-decisions). This outline proposes a shared reader with both entry points. After 04, expand it around the observed revision and discussion contracts. No implementation has started.
