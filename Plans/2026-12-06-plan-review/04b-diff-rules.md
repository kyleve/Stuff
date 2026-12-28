# 04b — Set review criticality with inherited repository rules

- **Status** executing
- **Depends on** [04a — Read a PR](04a-pr-reader.md)
- **Shared context** [Matched before and after](README.md#review-a-pull-request) and [owner decision](README.md#configuration-decision)

## Summary

Treating every changed line alike makes consequential edits harder to spot among generated changes.

1. **Highlight critical edits, preview smaller changes and fold low-priority ones in place.** Reviewers can always restore context.
2. **Explain which inherited rule applied.** Reusable rules travel with the repository and temporary overrides stay with one PR.

## Four kinds of edits in one diff

You are halfway through a diff. A dependency change deserves close inspection, the next edit needs an ordinary read, a manifest only needs a skim and a generated hash can wait. Keep them in place so the surrounding code still makes sense.

[US-08, US-10, US-12 and US-20](README.md#user-stories) need [R-15, R-16, R-22, R-25 and R-38](README.md#requirements). Q-19 updates Q-12. Commit every reusable rule. Keep only temporary file overrides local to a PR. Preserve the [scope boundaries](README.md#not-required-and-explicitly-avoided).

## Review focus

- [Keep light and dark](#keep-light-and-dark). Would the proposed exception leave the ordinary snapshots you expect to inspect?
- [Change a rule](#change-a-rule-from-the-app). Can you tell what changes immediately in this PR and how to ask an agent for a lasting exception?
- [Read a mixed hunk](#read-a-mixed-hunk). Can you see why the version stayed open and recover exactly what folded?

## What the reviewer sees

| Criticality | Initial presentation at the original position |
| --- | --- |
| **Critical** | Expand the change. Add a labeled mark in the gutter and highlight the relevant code. Indicate files containing critical edits so the reviewer can find them. |
| **Regular** | Show the ordinary diff, with its usual context. This is the default. |
| **Skim** | Show a compact preview of the changed lines with minimal surrounding context. Expand in place for the full hunk. |
| **Unimportant** | Collapse the file or matching edits in place. Show the reason, counts and a way to expand. |

Never sort or group files, hunks or lines by criticality. A mixed file can contain all four levels. Leave regular neighbors visible. A skim preview keeps the actual changes readable and labels omitted context. For an image, use a thumbnail pair when available. Keep necessary file and hunk headings, both sides of replacements and a clear way to restore context. When a compact preview would lose the change, show the ordinary view. Use native menus and accessible labels. Preserve addition and deletion marks, review focus and discussion indicators even when they coincide. A reviewer can inspect **Why this rule?** on a highlighted line, an ordinary line or a fold.

## Which rules apply?

Use the same directory convention throughout the repository. Use one declarative `review.toml` per `.mrreview` directory. A missing file inherits. No repository setup is required to see a normal diff. The examples below illustrate possible preferences for #539.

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

### Keep light and dark

For a different policy, fold snapshot PNGs first, then reopen the standard light and dark variants. Here is an independent example for Stuff’s iPhone and iPad filenames. An ordinary light snapshot often has **no** appearance suffix. The optional size class in this example covers the phone and tablet spellings in the checkout.

```toml
[[rules]]
name = "Other snapshot variants"
path = '(^|/)__Snapshots__/.*\.png$'
criticality = "unimportant"

[[rules]]
name = "Inspect the standard pair"
path = '(^|/)__Snapshots__/.*_(iPhone|iPad)(_(phone-compact-regular|tablet-regular-regular))?(_dark)?\.png$'
criticality = "regular"
```

A file ending in `_iPhone.png` or `_iPhone_dark.png` stays open. Both `_iPhone_ax5.png` and `_iPhone_dark_ax3_contrast.png` fold. New naming conventions may need another exception. Show representative matches **and misses** before adopting the rule. These examples install no defaults. At `4e41c2fe9`, applying just these two patterns to the 990 tracked PNG paths under `__Snapshots__` would leave 563 open and fold 427. Reproduce by listing paths with `git ls-tree -r --name-only 4e41c2fe9` and counting the last matching rule per snapshot PNG. This measures filenames across the repository. The smaller #539 example uses different rules and counts only changed files.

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
3. A reviewer can temporarily assign one level to a whole changed file. Apply it last to both sides and show which inherited levels it replaces, including any critical edits. Key the override by reviewer, repository, PR and exact file identity on the mini. Resetting it restores all inherited distinctions.
4. Show the source revision, config path, rule and reason, including applicable overrides. Evaluate once in the Mac service. Return the effective ranges, explanations and warnings with the comparison, configuration source and override revision. Advance the override revision on edits and resets. Discard replies for superseded inputs. Both app installations should explain a decision identically.

For example, a Where image can inherit **unimportant**, become **critical** in the nested file and be temporarily set to **skim** in one PR. Resetting that override restores **critical**. It never edits the shared file.

## Read a mixed hunk

![The version remains visible when its adjacent hash is folded. Expanding the hash reveals two more lines in the same change.](illustrations/mixed-hunk.svg)

These are the AccessibilitySnapshot values at lines 9–10 in the [landed example](#reproduce-the-example), with shortened hashes and simplified labels. The two views have identical source coordinates. The fold covers two lines here. The [whole-file review action](04d-incremental-review.md#finish-a-file) counts all six folded lines in this lockfile, including those outside the illustration.

## Match files and individual edits

Treat `path` and `content` as regular expressions. Search case-sensitively by default. Paths use forward slashes relative to the directory containing `.mrreview`. A path pattern can match a basename anywhere in that relative path. A leading `^` anchors at that scope. Require at least one pattern per rule. A path alone covers the file, including binary changes. Content narrows the match to changed source lines within the path scope. Strip diff markers, preserve source indentation and ignore unchanged context.

Evaluate the old and new paths and lines separately against the same configuration tree. Use the sole side for additions and deletions. For a confidently paired replacement, show both sides together using whichever needs more context, in this precedence order.

1. **Critical** highlights both sides if either is critical.
2. **Regular** preserves ordinary context if either remaining side is regular.
3. **Skim** shows the pair compactly if either remaining side is skim.
4. **Unimportant** folds the pair only when both sides are unimportant.

This choice affects presentation at the original position. Leave ambiguous replacements visible and preserve known critical marks. Keep a rename across a rule boundary discoverable under both names. Keep exceptions visible inside repository folds. Only an explicit whole-file override can replace those inherited levels.

## Read the rules from a known revision

Use the pinned PR **base tip** for configuration, including the actual parent of a stacked PR. The merge base still defines the patch. The head contains proposed changes. Read config blobs from the selected Git tree even when there is no checkout. Ignore dirty settings and other branches. Show which base supplied the active rules.

Always show changes to root and nested `.mrreview` files in full, including deletions and renames. Label them as settings even in a filtered view. A PR adding a rule that hides itself must never silently change its own review. Offer a clearly labeled preview of the proposed settings, with the affected counts and examples. Set temporary overrides aside when comparing proposed and base rules. Leaving preview restores the active rules. If the reviewer cannot trust the selected base, allow reviewing with rules off. Never execute configuration, follow symlinks, fetch includes or let a setting change credentials, pairing, permissions, agent scope or publication.

Bound file size and matching work off the UI thread. For missing required input, invalid config, unsupported versions, invalid patterns or timeouts, explain the failure at its source and leave affected content visible. A genuinely absent optional file is normal inheritance. Recompute on a base or head change, discard stale results and call out new folds. Revalidate overrides against the new comparison. Suspend an override if the file changes, its identity is uncertain or it would conceal a newly critical edit. Show why and offer to apply it again.

## Change a rule from the app

Suppose a PR contains dozens of snapshot variants. You want to fold one image today and keep only the ordinary light and dark variants open in future reviews. Those are two different actions.

**Only this PR.** Choose a level from the file menu. Before lowering a file with critical edits, show how many will lose their highlight. Save the override on the mini until reset or PR closure. Sync it across devices, preserving the reading position. Opening a fold still affects only the current window. The app offers no temporary regexes or controls for disabling individual inherited rules.

**Future reviews.** Select an example file or passage. Inspect **Why this rule?** and copy a request for the agent, such as “In Where, fold the extra snapshot variants but keep standard light and dark open.” Include the repository, PR, pinned comparison, file, side, optional range and rule source. Show the text before sharing. Copying starts no work and needs no connected conversation.

The agent checks the example, chooses the narrowest useful scope and edits ordinary TOML in an authorized checkout. It can add, revise or remove rules while preserving unrelated settings. Return the proposed Git diff and examples of what stays visible and what folds. The app previews proposed rules on a PR head. Git review and publication follow the normal authorized workflow. The app never generates patches or edits shared files.

### Let the agent check its work

Here is an illustrative preview for four variants of the same screen. The base shows all four. Two would fold. Check both standard variants before accepting the rule.

| Filename ending | Base | Proposed |
| --- | --- | --- |
| `_iPhone.png` | Open | Open |
| `_iPhone_dark.png` | Open | Open |
| `_iPhone_ax5.png` | Open | Folded |
| `_iPhone_dark_ax3_contrast.png` | Open | Folded |

A settings-only PR may contain no snapshots. Let the [agent CLI](README.md#tools-for-agents) test the proposal against the original review. Use the same bounded evaluator on the mini for the app and CLI.

- **Explain** a pinned file or selection. Return the ordered matches, winning level on each side, any temporary override and the resulting presentation. Include the comparison and settings revisions.
- **Preview** candidate repository rules against that comparison. Accept explicit replacements or removals for allowed configuration paths, with bounded input bytes and the expected base. Never accept an arbitrary server path. Compare the base and candidate rules on the same patch with temporary overrides set aside on both sides. Label the scope. Return counts of affected files and changed lines, representative matches and misses, and any unavailable inputs. Mark incomplete counts.
- Return JSON from `mr-review` with a route back to the example. Reject stale or inaccessible inputs. Neither operation applies settings, changes progress, posts comments or grants authority to publish.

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

## Build in this order

1. **Parse the pinned files on the mini.** Document a small TOML schema with the fields in the examples. Require unique names, a known level and at least one selector per rule. Reject unsupported fields or versions with a file and location. Use a data-only parser.
2. **Bound the matcher.** Start with a regular expression subset supporting literals, classes, anchors, grouping, alternation, escapes in the examples and ordinary repetition. Reject backreferences and lookaround. Use a bounded non-backtracking engine or a killable worker with a hard deadline including compilation. Cancelling a Swift task alone cannot stop a synchronous match. Start trials at 64 KiB per file, 256 rules per file, 1 KiB per pattern and a one-second worker budget per changed file. Measure the large fixture and tune before release. On exhaustion or an undecodable path or line, keep affected material visible with a reason, even under a file override. Publish the exact dialect and budgets.
3. **Project the original patch.** Pair replacement lines only within a uniquely aligned edit, including equal-length substitutions with unambiguous neighbors. Otherwise expose both runs. Return source intervals, reasons, original totals and failures keyed by comparison, settings tree, preview mode and override version. Cache by those inputs. Stream large results without applying a partial fold that might cover a later exception. Reuse the same intervals for search reveals, the map and later discussion.
4. **Apply and explain.** Expose read-only explanations and isolated previews through the CLI. Key preview results by the actual candidate inputs. Build the native controls above. Save overrides through a version-checked service operation. Keep a reset or close generation so a delayed write cannot recreate a deleted override. Disable rules and discard derived results to recover from a broken classifier. Preserve review state, explicit reveals and original data.

## Acceptance and verification

Run the [shared checks](README.md#how-to-build-and-check-each-pr-phase). Verify both TOML examples against actual 04a paths, including the standard light and dark pair and excluded variants. Use small fixtures alongside #539. Retain matched captures with keyboard, VoiceOver and touch evidence.

- Compare the complete ordered path and line identities before classification and after expanding every fold. Exercise all four levels in one hunk and all pairs of old and new levels. Include a critical edit late in it and an open thread in omitted skim context. Verify nothing moves and regular neighbors retain their ordinary presentation.
- Exercise no config, root only, the nested example, a deeper explicit reset, an unaffected sibling, overlapping rules and an override on just one of two PRs. Inspect the explanation on both devices. Lower a mixed file and check the critical count before applying. Reset to recover the individual levels. Close and reopen. Race a stale offline write against reset and require a fresh choice. Delay a folded result until after reset without changing either commit. Verify it cannot reinstate the override and that no reusable settings remain outside Git.
- Include a removed-only change, one matching side of a replacement, a cross-boundary rename, Unicode paths, a binary, a hidden open thread, an all-folded result and malformed or expensive rules. Preserve full access and sign-off blockers.
- Change the base without moving the head, then propose a self-hiding rule on the head. Verify preview isolation, visible config changes, override invalidation and rejection of late responses. Check that focus, warning and configuration visibility survive even a whole-file override.
- Copy the snapshot request. Verify no message, file or review state changes. Compare the CLI explanation with the selected app example. In a disposable checkout, have the agent propose the light and dark exception. Use the four illustrative variants above for this test. Preview against their original comparison with a temporary override present. Expect exactly two folds with that override set aside. Check examples on both sides of the rule. Put those same candidate rules on the head of the test PR alongside the four files. Check that the app preview agrees with the CLI for identical settings and snapshot inputs, even with the override present. Leaving preview must restore the active view. Reject stale input and an escaping path. Review the settings diff and preview the head, then verify activation on the base.

## Progress and resume

December 7, 2026 · The mixed hunk and snapshot exception make [Q-19](README.md#configuration-decision) testable. See the [PR design decisions](README.md#designing-pr-review) for editing.

December 8, 2026 · The owner simplified rule editing in [Q-42 and Q-47](README.md#designing-pr-review). Keep frequent file adjustments in the app. Let the agent maintain shared settings with the same explanations and previews, removing the need for a second TOML editor.

The isolated evaluator trial against 990 historical PNG paths left 563 standard variants visible and folded 427. The nested exception on the #539 patch reopened 88 images. These trials use fixture settings.

The first version of [#690](https://github.com/kyleve/Stuff/pull/690) was a5ac20b44. The [matched captures](https://github.com/kyleve/Stuff/pull/690#discussion_r4845088789) show the same change folded and expanded. The review found races in refresh and suspension, misleading explanations for mixed folds and a long preview occupying the Git queue. The fixes preserve pending reads, guard competing updates, show the contributing rules and yield between files.

`mise exec -- ./test --base codex/mr-review-pr-reader` passed architecture, host, 85 simulator tests and four snapshot suites. After a mock update, all 16 Core tests passed again. A disposable paired client saved an override, rejected a stale write, previewed all 55 files in #687 independently and reset the choice. The four-variant CLI fixture folded exactly two images. No shared defaults were installed. Keep physical input, installed handoff and remaining acceptance cases open.

**CI follow-up at [a46a7a1d2](https://github.com/kyleve/Stuff/commit/a46a7a1d24375164825d2e8c5c24e47f3e37e3dd).** The macOS job once exited during shutdown after the transport checks passed. A focused ServiceLifecycle probe reproduced a cancellation race in 540 of 10,000 attempts. Moving the shutdown wait outside the cancellable startup step yielded zero in 10,000. This supports a possible cause. The original process log could not establish it. The host suite passed with an added stop and restart immediately after readiness.
