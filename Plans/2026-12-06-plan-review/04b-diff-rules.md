# 04b — Fold repetitive changes without losing the diff

- **Status** outline
- **Depends on** [04a — Read a PR](04a-pr-reader.md)
- **Shared context** [Matched before and after](README.md#review-a-pull-request)

A file path can tell you that a change is a snapshot reference. It cannot tell you which lines of a lockfile are worth reading. A content rule can fold the hash replacements inside the same block as a dependency upgrade. You can read the versions first, then reopen the exact hashes before deciding.

[US-08 and US-10](README.md#user-stories) need [R-15, R-16 and R-22](README.md#requirements). Respect the [exclusions](README.md#not-required-and-explicitly-avoided). Apply rules to presentation after loading the full comparison. Keep a single set of original line coordinates for navigation, review and comments.

## Start with the reviewer’s own rules

[Q-11 and Q-12](README.md#pr-review-decisions) settle the granularity and ownership. In Mr Review, let the reviewer name, create, edit, enable and remove personal regex rules. Start with the complete diff when no rules are enabled. Offer **Fold similar changes** from a file or selection as a shortcut to a prefilled, editable pattern. Show exactly what it would affect before applying it. Escape literal selections by default. No model needs to decide which code matters.

Offer **Only this PR** and **Reuse this rule**. A PR override can add a rule, turn off a reusable rule or keep specific content expanded. Show which scope supplied the result. Resetting the rules for one PR removes its overrides without deleting reusable preferences. Keep personal settings on the Mac, outside the reviewed branch, and evaluate them once in the Mac service. Return the effective rules, matched ranges and reasons through the API. Use a native toolbar menu for view choices and a sheet for editing rules. Keep explicit reveals local to the reading window. Never let a PR author ship a rule that silently hides their own changes.

## What the two example rules do

These illustrative regular expressions explain the [landed example](README.md#review-a-pull-request). Neither is a default judgment about a change's importance.

```text
Accessibility snapshot paths
  File path     /__Snapshots__/.*_accessibility\.png$
  Action        Collapse matching files

Lockfile hashes
  File path     ^Package\.resolved$
  Changed line  ^\s*"(originHash|revision)"\s*:\s*"[0-9a-f]{40,64}",?$
  Action        Fold matching edits inside those files
```

Search repository-relative paths, including the basename. A path condition combined with content limits where the content rule applies. Match added and removed source text without diff markers, line numbers or unchanged context. In a replacement, fold a safely matched old/new pair together. If only one side matches or pairing is ambiguous, keep the edit visible. For example, a hash replaced with a branch name must remain visible. Pair by reliable local structure or leave both sides open. For pure additions or deletions fold only matching lines. Never swallow neighboring unmatched lines because one line matched. Keep a rename across a rule boundary visible with both names.

Preview matches with examples, counts and reasons before saving. Let the reviewer temporarily reveal one range, exempt a file, disable one rule or choose **Show everything** without deleting rules or losing position. A compact view can omit folded rows from the reading flow while retaining a visible inventory and a reversible route back. Always identify active rules, including when every change matches. Count overlaps once. Explicit reveals win over a collapse, even inside a folded file. When rules overlap, list the contributing rules. If some content cannot be loaded, keep its warning visible.

Reserve visible markers and counts for discussions inside folded ranges. Exercise them with fixture targets here and live thread data in 04c. Following a thread, search result or direct link temporarily reveals its exact target. New pushes invalidate stale line matches. Recompute against the new pair and call out newly folded changes, including previously expanded files. Invalid, unsupported or expensive patterns must give a useful diagnostic and leave affected content visible. Bound matching work away from the UI and cancel stale previews. Never load executable rules from the PR.

In [04c](04c-code-discussion.md#ask-about-code-in-private), use those original coordinates for private questions too. A folded hash beside a visible version may explain the upgrade. Changing a display rule must never change which code the agent was asked about or expose a private answer in a GitHub thread.

## When focus meets a personal rule

Combine [R-22](README.md#read-just-the-focus-areas) with folds after locating every target on the complete diff. Explicit reveals, including following a hidden thread, always win. Next keep highlighted targets visible, even inside a file or range a personal rule would fold. Then apply **Focus only** and personal rules to the remainder. Show the reason for each fold and count each hidden change once. Leaving **Focus only** restores ordinary browsing with saved preferences. **Show everything** opens all folds without erasing those preferences.

Test this variation on the example. Highlight both sides of the AccessibilitySnapshot revision at line 9. With the hash rule enabled and **Focus only** off, six of ten changed lockfile lines should now be visible. Four remain folded. Turn **Focus only** on, follow a discussion on the other dependency and check its exact side opens without losing either marker. Show everything and verify all ten lines return. Repeat with a whole-file rule. Neither focusing nor revealing changes the review totals, thread state or evidence required for full review.

## What the counts mean

Use the immutable original comparison for comments, review evidence, PR totals and plan discovery. Collapsing a change never marks it viewed, reviewed, skipped, approved or resolved. Keep unavailable data separate from deliberate folds. The agent's complete-diff review still follows [code-review](../../.agents/skills/code-review/SKILL.md). If only a subset was examined, say which subset. A clean-looking screen cannot clear the plan gate.

## Reproduce the example

Run from a checkout containing the historical merge. These commands measure the landed change against its parent. The old review head may differ.

```sh
git diff --name-only e19c63f77^ e19c63f77 | wc -l
git diff --name-only e19c63f77^ e19c63f77 | grep -cE '/__Snapshots__/.*_accessibility\.png$'
git diff --numstat e19c63f77^ e19c63f77 -- Package.resolved
git diff -U0 e19c63f77^ e19c63f77 -- Package.resolved
```

Of 105 files, 99 paths match, leaving six expanded. In the lockfile, five lines were removed and five added. Three hash replacements account for six changed lines. Both sides of the version edits at lines 10 and 82 remain visible. These counts use different units. Never infer saved review time from them.

## Refinement and proof

After 04a provides stable coordinates, replay this case and use a small synthetic equivalent in automated tests. Check a mixed replacement, a removed-only change, an unchanged matching context line, a cross-boundary rename, conflicting rules, Unicode paths, a binary, an open thread and a pattern that exceeds its budget. Test an all-folded result, a stale response after refresh and a new edit to a previously folded file. Turning off all rules and **Focus only** must restore the original comparison and comment coordinates exactly. Retain matched captures and keyboard and touch evidence.

## Resume point

December 6, 2026 · The owner proposed matching paths and content. Expand after inspecting 04a's file and line model. Choose the supported regex dialect, case behavior, resource limits and persistence format against real samples. Demonstrate saving a rule, reopening the PR, overriding it in just one of two PRs and resetting that override. Verify the same decisions after refresh and on the later clients. No filtering code exists in this proposal.
