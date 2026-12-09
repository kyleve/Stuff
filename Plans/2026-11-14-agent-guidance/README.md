# Keep repository instructions small enough to reach local rules

An agent changing how Where saves a day needs to know that `CalendarDay.description` is for diagnostics. Saving that string as a key could break lookups when its formatting changes. At the start of this work, the repository's root instructions alone took 52,692 bytes. That exceeded the 32 KiB project limit described in the [instruction discovery guide](https://learn.chatgpt.com/docs/agent-configuration/agents-md). Adding the rule at the end of a longer chain would do little good if the reader never reached it.

Today the [WhereCore contract](../../Where/WhereCore/AGENTS.md) directs anyone working on day keys, including callers and tests, to the [day rules](../../Where/WhereCore/Sources/Days/AGENTS.md). Someone changing an unrelated feature can skip those details. The same principle guides the skills. Each entry point says when to read the more specific instructions.

## Planning checkpoint

All seven plans shipped in [PR #499](https://github.com/kyleve/Stuff/pull/499), merged as [`c954dd31e`](https://github.com/kyleve/Stuff/commit/c954dd31e00b85b7a473ec341d193e188106867e). The user first requested complete coverage with offline checks, then asked for recurring maintenance, shared Claude instructions, and less repetition across files read together.

On 2026-12-02 we reconciled this record with merged history and `e7f6b738b`. No implementation or PR review remains in this series. Future audits use [04](04-monthly-maintenance.md).

The original Linear lookup lacked credentials and the record contains no linked issue. If issue tracking needs reconciliation, search the Stuff team under the [backlog policy](../../BACKLOG.md) before creating or closing anything.

## How much guidance fits?

A chain combines the selected instructions from the repository root down to a directory. The checker counts UTF-8 bytes, including two newline bytes between files. The chain limit leaves 4 KiB below the original default. A skill entry point has its own limit. References read for a particular task do not count toward the chain.

| Repository measure | Initial study `b629d56ac` | Merged #499 | Checked `e7f6b738b` | Limit |
| --- | ---: | ---: | ---: | ---: |
| Root bytes | 52,692 | 5,946 | 6,319 | 8,192 |
| Largest chain in bytes | 99,292 | 24,315 | 24,817 | 28,672 |
| Largest owned skill entry in bytes | 28,934 | 10,188 | 7,855 | 12,288 |
| Instruction files | 40 | 57 | 57 | |

The largest chain ran through WhereUI in the study and InstallerKit's Site directory in the later check. Both `github-workflow` and `building-ui` exceeded the skill limit at the start. Splitting files explains how instruction counts could rise as chains shrank.

The user also wanted less total text to maintain. Against its actual parent, #499 removed **30,043 bytes and 491 lines** across the guidance inventory. [07 explains the different comparisons](07-loaded-duplication.md).

The [skill authoring guide](https://learn.chatgpt.com/docs/build-skills) informed the split. As the [evaluation guide](https://developers.openai.com/blog/eval-skills) explains, a structural check can establish which inputs are available. Whether an agent chooses a skill or performs better would need separate evidence.

## Outcome and requirements

The first three plans established the rules, repaired installed skills, and made the checks repeatable. Plans 04–07 followed requests during review. The links are in execution order. Each plan records its own evidence and dependencies.

| Plan | What the user needed | Acceptance |
| --- | --- | --- |
| [01. Move rules to their owners](01-guidance.md) | US-01. Reach local instructions. US-02. Read relevant skill detail. | R-01. Every root and chain fits its limit with exceptions intact. R-02. Owned entries fit, keep their names and invocation policies, and explain when to read references. |
| [02. Repair installed skills](02-installation.md) | US-03. Get one valid copy of a pinned skill. | R-03. Repair duplicate packaging at the same revision and preserve the previous installation on failure. |
| [03. Check guidance in CI](03-validation.md) | US-04. Catch broken instructions even in a documentation PR. | R-04. Check budgets, discovery, and links offline without modifying the checkout. Plan 06 updates what counts as valid Claude setup. |
| [04. Audit monthly](04-monthly-maintenance.md) | US-05. Catch growth and duplication over time. | R-05. Schedule a reusable audit that uses the existing checks. |
| [05. Consolidate repeated rules](05-deduplication.md) | Keep exceptions visible after moving text. | Preserve R-01 through R-05 and fix routes from the PR template. |
| [06. Share instructions with Claude](06-native-claude.md) | US-06. Edit guidance in one place. | R-06. Read shared instructions, link skill directories, and preserve unrecognized local content during migration. |
| [07. Remove repetition across common tasks](07-loaded-duplication.md) | Reduce the total amount a maintainer has to keep consistent. | Preserve R-01 through R-06 and show where each remaining obligation lives. |

## Exclusions

- **X-01.** Leave Swift, app APIs, rendering, and behavior unchanged.
- **X-02.** Use offline validation. Exclude model credentials, live evaluations, and claims about improved activation.
- **X-03.** Keep Codex loading limits, external revisions, and engineering and publication policies intact.
- **X-04.** Keep generated Claude files out of Git. Linear remains the only backlog.

## Shared decisions and questions

The user made these decisions during implementation and review on 2026-11-14. All ten questions are closed.

| ID | User decision and effect |
| --- | --- |
| Q-01 | Cover every instruction chain, including directories outside Where. Plans 01 and 03 use that scope. |
| Q-02 | Restrict evaluation to offline checks. This sets R-04 and X-02. |
| Q-03 | Approve the initial design and authorize implementation of 01–03. |
| Q-04 | Explicitly approve public publication after the initial approval check blocked it. The branch reached #499 over SSH because OAuth lacked workflow scope. |
| Q-05 | Reuse the audit in fresh Stuff project tasks. Plan 04 keeps its procedure in a skill. |
| Q-06 | Approve the monthly cadence and reviewable PRs for supported fixes. The task must leave them open. |
| Q-07 | Accept the independent review's focused cleanup in 05. Preserve evidence and leave CI expression tests intact. |
| Q-08 | Stop maintaining separate Claude copies. Plan 06 replaces the earlier mirror checks under R-04 and adds R-06. |
| Q-09 | [Rename the Linux bootstrap](https://github.com/kyleve/Stuff/pull/499#discussion_r4576693763) because Cursor was retired. Plan 06 updates its caller too. |
| Q-10 | Count all maintained guidance and remove rules repeated across files commonly read together. Plan 07 reports both totals and retained owners. |

## Shared contracts and recovery

For current behavior, start with [guidance ownership](../../.agents/AGENTS.md), [installation and discovery](../../.agents/references/agent-maintenance.md), and the [tool contract](../../Tools/README.md#agent-guidance-tools). Plans 01–05 mention generated copies because that was how Claude worked during those steps. Running sync now migrates those copies.

For a disputed deletion, use the [relocation map](relocations.md) to recover the original rule and follow the later consolidations before restoring it. For an interrupted installation, check which migration or skill replacement already committed. Retry after reconciling conflicting local files. Preserve recovery material if rollback itself failed.

## Plan review

The original review used the user-approved design and `b629d56ac`. [03](03-validation.md) records the independent review of the first three changes. [04](04-monthly-maintenance.md) records the separate review of the skill and schedule. The later reviews compared 05 with `a650676ba`, 06 with `aaae5b0f8`, and 07 with `6a52313e8`. Each plan records corrections and verification limits.

The December check compared merged files, tests, CI conditions, and the local schedule with those records. `mise exec ruby -- ./sync-agents --check` passed for 57 instructions and 13 owned skills. [PR #507](https://github.com/kyleve/Stuff/pull/507) and other later edits changed the inventory again. The measurements above identify their revisions so later audits can choose a consistent baseline.
