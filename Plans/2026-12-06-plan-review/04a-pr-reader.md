# 04a — Read the code and its plans in one PR

- **Status** outline
- **Depends on** [04 — Answer questions and review batches](04-review.md)
- **Shared context** [PR review example](README.md#review-a-pull-request)

## Summary

A moving branch or a revised plan can obscure which proposal accompanied the code under review.

1. **Read the full PR diff beside the plan revision it cites.** Code-only PRs and standalone plans still open independently.
2. **Return to the same lines after inspecting the plan.** A newer head prompts a refresh without silently changing the comparison.

## Following a dependency change back to its trial

Open a PR and see what changed, what the author intended and what is still being discussed. In the dependency upgrade example, jump from the changed package version to the trial results and back to the same diff. If the author updates the plan tomorrow, you can still tell which proposal accompanied the code you read today.

[US-07 and US-10](README.md#user-stories) need [R-13, R-14 and R-22](README.md#requirements). Use the [same review controls](README.md#read-just-the-focus-areas) for plan and PR focus. Preserve the earlier review rules and [exclusions](README.md#not-required-and-explicitly-avoided). Extend the local Mr Review reader. Keep it useful for an ordinary code-only PR and for a standalone proposal before a branch is published.

## Start at the pull request

Extend the Mac API to resolve a PR, pin both trees and provide the complete file inventory, focused ranges, diff content and plan associations. Keep Git and GitHub access on the service. Use the [PR route](README.md#open-the-change-from-chat) for repository and number. For a pinned comparison include the service-bound review ID, exact endpoints, file, side and range. Carry the optional thread in 04c. Recheck access and reveal the exact target on open. Use [native split navigation and toolbars](README.md#native-navigation-and-liquid-glass) in the shared app. Preserve the selection when the sidebar collapses.

In Mr Review, open a PR link or select a known PR on the Mac. Show repository, number, title, base, head, last refresh and a link to GitHub. Provide a changed-file navigator, readable old and new lines with context and a complete comparison. Reserve original coordinates for the discussion markers in 04c. Keep selections and any unfinished input scoped to this PR when moving between files, plans or another PR.

Use GitHub metadata through `gh` and the actual Git objects for the selected comparison. Pin the base tip, merge base and head. For a stack, compare against the PR's actual parent. Surface a moved base, force push or newer head and offer refresh. Never silently substitute the current branch, dirty files or a fresh base for the selected pair. Preserve the older target and warn if its objects are gone.

Retain the base tip separately for [R-25](README.md#requirements). The merge base supplies the old side of the patch. The pinned base tip supplies the default review settings for [04b](04b-diff-rules.md#which-rules-apply), including on a stack. Test a base-only advance that changes the settings while the patch stays identical.

Follow the [repository evidence](README.md#where-the-pr-diff-comes-from) for paths and coverage. Represent additions, removals, copies, renames, mode changes, binary files and submodules. Keep large or missing content discoverable with an explicit reason and a route to inspect it. A snapshot pointer is insufficient evidence for an image comparison. When both images are available, compare them at matched scale.

Treat PR objects as untrusted data. Load by verified repository, revision and path without switching checkouts, executing code, following repository symlinks or running external diff drivers. Restrict exposed repositories and PRs explicitly before adding private network access. Never let a URL become a shell command or arbitrary filesystem read.

Extend [change discovery](SYNC.md#one-api-on-the-mac-mini) to Git ref changes and refreshed GitHub state. Reconcile startup and missed events. Test a direct commit, an edited PR description with unchanged tips and a failed upstream refresh. Notify both clients of available updates without moving a pinned comparison or implying that GitHub is current.

## Highlight what the author wants checked

Read the optional `## Review focus` section of the PR description, as offered by the [existing template](../../.github/PULL_REQUEST_TEMPLATE.md). Keep ordinary Markdown readable. For example, an author reviewing the landed dependency change could write this one item with two targets.

> Check the [old minimum versions](https://github.com/kyleve/Stuff/blob/1678df6123dc49946284ae1de99b8c2c74050a06/Package.swift#L44-L45) against the [new minimum versions](https://github.com/kyleve/Stuff/blob/e19c63f7709320bd5d2e677d56f1ab44496b216c/Package.swift#L44-L45). Do both test dependencies need a higher minimum, or would changing the lockfile alone suffice?

This is illustrative wording against the landed comparison. At implementation, update [GitHub author guidance](../../.agents/skills/github-workflow/references/pr-writing.md) to explain the reason and link precise targets on the actual PR comparison. Preserve human edits, keep the section optional and recheck links after pushes.

- Parse the Markdown section through the next peer or higher heading. Ignore lookalike headings in examples and comments. Keep paragraphs, list items, order and links, including prose with no target.
- Match unambiguous repository file paths to whole changed files. For precise ranges, verify each GitHub permalink against repository, pinned old or new tree, path and lines. Recognize Markdown source links with `?plain=1` and line fragments. Support both sides, including removals and renames. Keep several targets per reason. Treat links as data. Never fetch an arbitrary destination to place a mark.
- A verified line can fall outside the visible hunks. Reveal the exact source context with a label if available. Otherwise retain a link to that revision and explain why the range is outside the patch. Never highlight a nearby edit or the whole file as a substitute.
- For a pinned Markdown heading link, verify the exact fragment against the headings on that side. Use the section's source extent to mark the changed lines it contains. If the heading is ambiguous, missing or its section has no changed lines, keep the reference with an explanation. Never silently broaden it to the whole file.
- Keep every reason discoverable. Label each ambiguous, missing, stale or unavailable target and retain its original reference. Never guess from nearby text, a basename or a matching line number after a push. One failed target must leave its valid siblings usable.

Label these reasons with the PR body source and refresh time. Recheck on a body edit even at an unchanged head, and on either comparison endpoint changing. Distinguish an unavailable body from an absent section. When viewing an older comparison, identify the body actually available. Never present today's body as historical evidence. Embedded plans use the section, paragraph and figure targets recorded in their selected Markdown revision. Show both sources distinctly when a PR reason points into a plan.

Highlight placed targets in the ordinary diff with reasons one action away. Label focus separately from discussion, importance and additions or deletions. Offer the same **Focus only** toggle as the plan reader. Keep file headings, reasons and both sides of a replacement together in diff order. Show reversible folds with counts elsewhere. Leave unplaced reasons, missing content and all thread navigation accessible. If nothing is placed, explain why there is nothing to isolate. In [04b](04b-diff-rules.md#when-focus-meets-criticality), show focused targets with the necessary context even inside a **Skim** preview or **Unimportant** fold. Explicit reveals always win.

## Embed the existing plan reader

| PR contents | What opens |
| --- | --- |
| No associated plan | A normal diff. No empty plan workflow to complete. |
| One or more changed series | Discover the owning series from both sides of the complete path list before filtering. Group changed pages, assets, history, guidance and threads under their overview. List each series once. |
| Relevant plan lives elsewhere in the repository | Allow an explicit association. Label its source and revision. Never guess by date or title. |
| Moved, deleted or incomplete plan | Offer the original side when available. Identify missing context. Do not silently display a similarly named plan. |

A **Plans** view opens the same reader, comparison controls and discussion identities used outside the PR. Start at the PR head, or label the original side for a deletion. Resolve unchanged siblings and figures from that tree. Keep the raw Markdown diff available. Never treat an archived copy as another live series.

Offer **Live draft** separately when the designated checkout exists. Label the source of the current conversation even beside historical content. A local comment on the PR version retains its original target and goes through the same checked writer and completion gate as standalone review. If the checkout is absent or mismatched, keep the immutable content readable and explain why local actions are unavailable. Never manufacture a second conversation to make a view writable.

Carry [R-19](README.md#requirements) into that same plan composer. Default each message to **Add to batch**. **Ask now** requests one contextual answer in the plan thread, including when the question concerns a historical figure. Keep it open for the owner. Edits and publication wait for a separate request. Questions on raw code follow [04c](04c-code-discussion.md#ask-about-code-in-private).

For [guidance](03-discussion.md#leave-guidance), distinguish notes in the pinned tree from the current checkout’s notes. Verify that a PR touching only a note still opens its plan. A proposed change to a requirement in the diff cannot replace the owner’s decision. Require separate access for live guidance and any linked private context.

## Which PRs count toward plan sign-off?

Extend [04’s check](04-review.md#when-can-the-agent-declare-success) from a linked PR to the full set associated with the series. Include existing links, changed series and explicit associations, even when the plan itself was unchanged. Keep confirmed associations discoverable in the series handoff across checkouts. Track their provenance. A navigation preference, filter, closed window or later push that drops the plan file must never remove a review obligation. Record corrections to mistaken associations and why they no longer apply.

Refresh every linked review for relevant feedback before sign-off. Record the checked set and revisions, flag inaccessible sources and show which PR still blocks. Keep private code questions and drafts separate from submitted feedback and clearance evidence. Show outstanding drafts separately. Let the owner raise a material plan question in the plan without copying a private exchange automatically.

## Refinement and proof

After 04, use the actual reader and checkout handoff to refine discovery, source selection and thread access. Exercise a code-only PR, a plan-only PR, multiple series, a deleted page and a PR with an unchanged linked plan. Switch from a pinned figure to a different dirty draft and back. A direct plan link and the embedded view must show the same saved thread. Preserve diff position through the round trip. Opening a plan from a chat link must still reach the precise review when its PR has closed.

Link the same series to two PRs, leaving a relevant unresolved thread only on the second. Verify that sign-off stays blocked from either entry point, including after filtering, reopening the checkout or losing access to that PR. Exercise an unrelated thread and a private draft separately.

Capture small fixtures for the existing formats. Use [#664](https://github.com/kyleve/Stuff/pull/664) for pinned heading links, [#661](https://github.com/kyleve/Stuff/pull/661) for prose with commit IDs and [#655](https://github.com/kyleve/Stuff/pull/655) for directory and external references. Keep the latter references readable without inventing line highlights. Also exercise an absent section, a file path, the two-sided example and a Markdown source link to unchanged lines beyond a hunk. Verify both the expanded context and the fallback when that context is unavailable.

Edit only the PR body, then push a rename with a stale link. Check partial placement, both line ranges, source labels and a historical plan whose own focus never changed. Toggle back to the full diff and verify identical coordinates.

Compare the complete file inventory with Git in a disposable stacked repository. Change the base and head independently, interrupt loading and withhold a large blob. Account for every missing item explicitly. An old response cannot replace a newer review. Include a malicious filename and a plan with unsafe markup. Reading a PR leaves the checked-out branch, index, working files and review decisions untouched.

## Resume point

December 6, 2026 · The owner suggested making plan review part of PR review and chose an independent tool after 04. Follow [Q-13 and Q-14](README.md#pr-review-decisions). This outline proposes a shared reader with both entry points. After 04, expand it around the observed revision and discussion contracts. No implementation has started.
