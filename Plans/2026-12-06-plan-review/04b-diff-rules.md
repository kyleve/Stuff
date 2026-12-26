# 04b — Set review criticality with inherited repository rules

- **Status** outline
- **Depends on** [04a — Read a PR](04a-pr-reader.md)
- **Shared context** [Matched before and after](README.md#review-a-pull-request) and [owner decision](README.md#configuration-decision)

## Summary

Treating every changed line alike makes consequential edits harder to spot among generated changes.

1. **Highlight critical edits, preview smaller changes and fold low-priority ones in place.** Reviewers can always restore context.
2. **Explain which inherited rule applied.** Reusable rules travel with the repository and temporary overrides stay with one PR.

## Four kinds of edits in one diff

You are halfway through a diff. A dependency change deserves close inspection, the next edit needs an ordinary read, a manifest only needs a skim and a generated hash can wait. Keep them in place so the surrounding code still makes sense.

[US-08, US-10 and US-12](README.md#user-stories) need [R-15, R-16, R-22 and R-25](README.md#requirements). Q-19 updates Q-12. Commit every reusable rule. Keep only temporary PR overrides local. Preserve the [scope boundaries](README.md#not-required-and-explicitly-avoided).

## What the reviewer sees

| Criticality | Initial presentation at the original position |
| --- | --- |
| **Critical** | Expand the change. Add a labeled mark in the gutter and highlight the relevant code. Indicate files containing critical edits so the reviewer can find them. |
| **Regular** | Show the ordinary diff, with its usual context. This is the default. |
| **Skim** | Show a compact preview of the changed lines with minimal surrounding context. Expand in place for the full hunk. |
| **Unimportant** | Collapse the file or matching edits in place. Show the reason, counts and a way to expand. |

Never sort or group files, hunks or lines by criticality. A mixed file can contain all four levels. Leave regular neighbors visible. A skim preview keeps the actual changes readable and labels omitted context. For an image, use a thumbnail pair when available. Keep necessary file and hunk headings, both sides of replacements and a clear way to restore context. When a compact preview would lose the change, show the ordinary view. Use native menus and accessible labels. Preserve addition and deletion marks, review focus and discussion indicators even when they coincide. A reviewer can inspect **Why this rule?** on a highlighted line, an ordinary line or a fold.

## Which rules apply?

Use the same directory convention throughout the repository. Propose one declarative `review.toml` per `.mrreview` directory. A missing file inherits. No repository setup is required to see a normal diff. The examples below illustrate possible preferences for #539.

### Repository defaults

Commit reusable settings in `.mrreview/review.toml` at the repository root. These four illustrative rules produce the [comparison](README.md#review-a-pull-request).

```toml
criticality = "regular"

[[rules]]
name = "Accessibility snapshots"
path = '(^|/)__Snapshots__/.*_accessibility\.png$'
criticality = "unimportant"

[[rules]]
name = "Lockfile hashes"
path = '^Package\.resolved$'
content = '^\s*"(originHash|revision)"\s*:\s*"[0-9a-f]{40,64}",?$'
criticality = "unimportant"

[[rules]]
name = "Pre-1.0 versions"
path = '^Package\.resolved$'
content = '^\s*"version"\s*:\s*"0\.'
criticality = "critical"
reason = "Check the compatibility of both versions before accepting the upgrade."

[[rules]]
name = "Manifest preview"
path = '^Package\.swift$'
criticality = "skim"
```

### A narrower exception

Suppose Where changes how it draws accessibility annotations. For future reviews, commit this file at `Where/WhereUI/SnapshotTests/.mrreview/review.toml`. It applies only within that subtree. The illustration above excludes this extra rule.

```toml
[[rules]]
name = "Inspect Where accessibility images"
path = '^__Snapshots__/.*_accessibility\.png$'
criticality = "critical"
reason = "Check whether the new labels obscure the controls."
```

Applied to the same 105 files, this changes 88 Where images from folded to highlighted. The 11 InstallerKit images stay folded. All paths keep their original positions. For a whole subtree, a nested file can instead set just `criticality = "critical"`. Setting `regular` explicitly restores ordinary presentation, even under an inherited fold.

### Resolution order

1. Start each changed path at **regular**. Walk its ancestors from the root to its containing directory. At each level read only that directory’s `.mrreview/review.toml`. A sibling can never affect the path.
2. Apply an explicit directory default to the subtree, then its matching rules in file order. Later assignments win. Omitted settings inherit independently. A child that only adds a pattern leaves unmatched changes alone. Carry the winning reason with the assignment. Show overridden matches separately.
3. Apply temporary **Only this PR** overrides last. Identify the repository, PR and reviewer on the Mac. An override can set a level, suppress a particular inherited rule or restore ordinary presentation. A suppressed rule drops out before resolving the remaining matches. Identify that rule by config path, name and expected definition. Require distinct names within each file.
4. Show the source revision, config path, rule and reason, including applicable overrides. Evaluate once in the Mac service. Return the effective ranges, explanations and warnings with the comparison, configuration source and override revision. Advance the override revision on edits and resets. Discard replies for superseded inputs. Both app installations should explain a decision identically.

For example, a Where image can inherit **unimportant**, become **critical** in the nested file and be temporarily set to **skim** in one PR. Resetting that override restores **critical**. It never edits the shared file.

## Match files and individual edits

Treat `path` and `content` as regular expressions. Search case-sensitively by default. Paths use forward slashes relative to the directory containing `.mrreview`. A path pattern can match a basename anywhere in that relative path. A leading `^` anchors at that scope. Require at least one pattern per rule. A path alone covers the file, including binary changes. Content narrows the match to changed source lines within the path scope. Strip diff markers, preserve source indentation and ignore unchanged context.

Evaluate the old and new paths and lines separately against the same configuration tree. Use the sole side for additions and deletions. For a confidently paired replacement, show both sides together using whichever needs more context, in this precedence order.

1. **Critical** highlights both sides if either is critical.
2. **Regular** preserves ordinary context if either remaining side is regular.
3. **Skim** shows the pair compactly if either remaining side is skim.
4. **Unimportant** folds the pair only when both sides are unimportant.

This choice affects presentation at the original position. Leave ambiguous replacements visible and preserve known critical marks. Keep a rename across a rule boundary discoverable under both names. Never let a file-level fold swallow an exception inside it.

## Read the rules from a known revision

Propose using the pinned PR **base tip** for configuration, including the actual parent of a stacked PR. The merge base still defines the patch. The head contains proposed changes. Read config blobs from the selected Git tree even when there is no checkout. Ignore dirty settings and other branches. Show which base supplied the active rules.

Always show changes to root and nested `.mrreview` files in full, including deletions and renames. Label them as settings even in a filtered view. A PR adding a rule that hides itself must never silently change its own review. Offer a clearly labeled preview of the proposed settings, with the affected counts and examples. Leaving preview restores the active rules. If the reviewer cannot trust the selected base, allow reviewing with rules off. Never execute configuration, follow symlinks, fetch includes or let a setting change credentials, pairing, permissions, agent scope or publication.

Bound file size and matching work off the UI thread. For missing required input, invalid config, unsupported versions, invalid patterns or timeouts, explain the failure at its source and leave affected content visible. A genuinely absent optional file is normal inheritance. Recompute on a base or head change, discard stale results and call out new folds. Revalidate overrides against the new comparison. Suspend stale ones instead of transferring them to unrelated lines.

## Change a rule from the app

Offer **Set criticality** on a file or selection. Prefill an escaped pattern, show its scope, preview matches and inspect the inheritance chain. Keep rule editing in a native sheet. Distinguish a temporary reveal of one fold from changing how matching edits are classified.

- **Only this PR** saves a temporary override on the Mac. It can survive an app restart during that review. Clear it on reset or when the PR closes. Never promote it to a reusable private profile. Opening a fold in one window changes only that view.
- **Repository rule** prepares a reviewable edit to the chosen root or nested file. Support adding, changing and removing rules while preserving unrelated settings. Show the exact path and proposed diff. Hand it to the ordinary authorized Git workflow for a commit. Without a writable checkout, offer a copyable patch. Distinguish proposed, committed and active settings. A preview or a local override never publishes anything.

Propagate temporary overrides and resets through [sync](SYNC.md). Recompute both views even when Git tips are unchanged. Preserve the active reading anchor and explicit reveals. Test a stale offline override racing a reset. Require a fresh choice on conflict.

## When focus meets criticality

Keep criticality and [author focus](README.md#read-just-the-focus-areas) separate. A focused edit inside a skim preview or an unimportant range opens with its question and the needed context. Its underlying classification stays the same. Reveal only the necessary range and context. A critical change can also have a focus question. Show both reasons.

**Focus only** remains an explicit way to isolate the author’s targets. Show the count of critical changes outside that selection with a way to reveal them. Always surface configuration changes, missing-data warnings and discussion counts. Following a thread, search result or direct link reveals the original target in any mode. **Show everything** opens all folds and restores full skim context without erasing settings. Leaving the mode restores the prior reading position and ordinary presentation.

Exercise focus on both sides of the AccessibilitySnapshot hash at line 9. With the root rules and **Focus only** off, six of ten changed lockfile lines should now be visible. Four remain folded. Turn **Focus only** on, check the notice for the critical version outside focus, then follow a thread on the other dependency. Show everything and verify all ten lines return. In [04c](04c-code-discussion.md#ask-about-code-in-private), verify a private question still points to the original side and range.

## What the counts mean

Count overlapping marks once per unit and distinguish hidden edits from unavailable data. Preserve original coordinates for navigation, review, totals and plan discovery. Criticality never marks anything viewed, reviewed, skipped, approved or resolved. It adds no sign-off gate. Keep the complete comparison available to the reviewer and agent. The [code review skill](../../.agents/skills/code-review/SKILL.md) still requires full coverage or disclosure of unreviewed scope.

## Reproduce the example

Run from a checkout containing the historical merge. These commands measure the landed change against its parent. The old review head may differ. Apply the illustrative rules as a fixture. The historical PR did not need these files.

```sh
git diff --name-only e19c63f77^ e19c63f77 | wc -l
git diff --name-only e19c63f77^ e19c63f77 | grep -cE '/__Snapshots__/.*_accessibility\.png$'
git diff --numstat e19c63f77^ e19c63f77 -- Package.resolved
git diff -U0 e19c63f77^ e19c63f77 -- Package.resolved Package.swift
```

With just the root rules, 99 of 105 files fold. Five files stay expanded. One file, `Package.swift`, gets a skim preview of both dependency declarations. Its two removals and two additions remain readable. In the lockfile, three hash replacements fold six changed lines. The two pre-1.0 version lines at line 10 are critical. Both version lines at line 82 stay regular. The pattern matches the version text regardless of package name.

## Refinement and proof

After 04a, refine the format, supported regex dialect, resource bounds and API against real comparisons. Document the convention and safe defaults in the tool guidance. Use small fixtures alongside #539. Retain matched captures with keyboard, VoiceOver and touch evidence.

- Compare the complete ordered path and line identities before classification and after expanding every fold. Exercise all four levels in one hunk and all pairs of old and new levels. Include a critical edit late in it and an open thread in omitted skim context. Verify nothing moves and regular neighbors retain their ordinary presentation.
- Exercise no config, root only, the nested example, a deeper explicit reset, an unaffected sibling, overlapping rules and an override on just one of two PRs. Inspect the explanation on both devices. Reset, close and reopen. Delay a folded result until after reset without changing either commit. Verify it cannot reinstate the override and that no reusable settings remain outside Git.
- Include a removed-only change, one matching side of a replacement, a cross-boundary rename, Unicode paths, a binary, a hidden open thread, an all-folded result and malformed or expensive rules. Preserve full access and sign-off blockers.
- Change the base without moving the head, then propose a self-hiding rule on the head. Verify preview isolation, visible config changes, override invalidation and rejection of late responses. Inspect the proposed config patch before and after an authorized commit.

## Resume point

December 6, 2026 · [Q-19](README.md#configuration-decision) sets the levels, original ordering and storage. The TOML shape and pinned-base policy are proposals. Expand after 04a supplies real comparison coordinates. No repository preferences or implementation are installed by this plan.
