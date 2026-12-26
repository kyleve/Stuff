# Remove repetition across the files a task brings together

Status: complete

Dependencies: [06](06-native-claude.md)

Scope: [Q-10](README.md#shared-decisions-and-questions), preserving [R-01–R-06 and X-01–X-04](README.md#outcome-and-requirements). Review baseline `6a52313e8`.

## Summary

Shortening the root file alone could leave contributors reading the same advice twice elsewhere.

1. **Give each obligation one home across the guides a task requires.**
2. **Preserve exceptions where they matter.** For example, onboarding can prepare a store to discover recording devices.

## What contributors read for a whole task

Moving a paragraph out of the root makes the root smaller. If every contributor still reads that paragraph in two required references, the maintenance problem remains. The user wanted to know whether the whole repository had less guidance to keep consistent.

We followed common Swift, UI, testing, review, publication, and planning tasks through the files they require. We removed duplicate obligations, inventories that the source already supplied, and explanations that had gone stale. This pass added no replacement reference files and changed no executable code, external skills, or earlier execution records.

## When the specific rule was more accurate

A global example said onboarding opened no store. In fact, [recording-device discovery](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) can prepare a store to find devices and reuse it when assembling services. Keeping the inaccurate example would have encouraged someone to break that path. The [launch guidance](../../Where/Guidance/launch.md) explains the narrower boundary.

## Where to find the retained decisions

| Subject | What still governs it |
| --- | --- |
| Versions, commands, icons, attribution, and builds | [Pinned tools](../../.mise.toml), manifests, command help, [root rules](../../AGENTS.md), [Tools](../../Tools/AGENTS.md), and [build constraints](../../.agents/references/build-system.md) |
| Python target and Safari exceptions | [Ruff configuration](../../ruff.toml) and the compatibility comments and exceptions in [Stylelint](../../stylelint.config.mjs) |
| State, composition, errors, and Where layering | [Swift conventions](../../.agents/references/swift-conventions.md), [Where](../../Where/AGENTS.md), and scoped launch and [logging](../../Where/Guidance/logging.md) rules. [WhereCore](../../Where/WhereCore/AGENTS.md) retains its import boundary. Module READMEs and code describe types. |
| Planning states, questions, checkpoints, and readiness | [Plan contract](../AGENTS.md). The [skill](../../.agents/skills/planning/SKILL.md) explains procedures and authorization. |
| Snapshot coverage, frames, motion, and readiness | [SnapshotKit](../../Shared/SnapshotKit/AGENTS.md) covers case design. [SnapshotKitTesting](../../Shared/SnapshotKitTesting/AGENTS.md) covers capture. The [experiment record](../../Shared/SnapshotKitTesting/Guidance/experiments.md) and Git retain historical measurements. |
| PR compatibility, rollout, visuals, and validation | [PR writing](../../.agents/skills/github-workflow/references/pr-writing.md) |

The author's comparison restored Core's import restriction and kept adversarial testing advisory. Independent review found a missing route from authoring guidance to asynchronous capture readiness. It also found an old Inspector image described as a current regression guard. Both were corrected. Re-review found no remaining actionable issue.

## Why the reduction has two different totals

Count each tracked instruction, owned Markdown file under `.agents/` (including templates), and module `Guidance/` document once. Exclude the execution records in this series, installed external skills, and local links. These totals measure maintained text. A single task usually reads only a fraction.

| Comparison | Files | Lines | UTF-8 bytes |
| --- | ---: | ---: | ---: |
| Start of this pass, `6a52313e8` | 106 | 6,380 | 451,943 |
| End of this pass, `c47b49c37` | 106 | 5,697 | 405,477 |
| Actual parent of #499, `8d433cde9` | 61 | 6,162 | 435,334 |
| Merged #499, `c954dd31e` | 106 | 5,671 | 405,291 |

**This pass** removed 683 lines and 46,466 bytes (10.3%). Against the then-current PR base `2e27fc5ba`, the branch was already 445 lines and 26,457 bytes smaller. At that point the root used 5,946 of 8,192 bytes, the largest chain 24,315 of 28,672, and the largest entry (`code-review`) 10,188 of 12,288.

**The merged PR** removed 491 lines and 30,043 bytes against its actual parent. Between the two comparisons, `7b6c8a5bc` incorporated product discovery and delegated handoff requirements from [#498](https://github.com/kyleve/Stuff/pull/498) and [#502](https://github.com/kyleve/Stuff/pull/502). Review feedback in `f7e1b786b` cut another 48 lines, including generic prompting advice, and left a short [maintenance index](../../.agents/README.md). Both the comparison base and the branch changed.

## Verification and handoff

At this step, `mise exec ruby -- ./sync-agents`, its `--check` mode, and `git diff --check` passed for the changes. The checker covered 57 instructions and 13 owned skills. The bundled Python validator still lacked PyYAML. Repository metadata and link checks passed offline. No app build or live model evaluation ran.

A final independent review covered the six Markdown files changed during integration and feedback. Guidance and whitespace checks passed again. [PR #499](https://github.com/kyleve/Stuff/pull/499) merged the work. The [overview](README.md#how-much-guidance-fits) distinguishes these measurements from the later checkout. Future reductions belong in the [recurring audit](04-monthly-maintenance.md).
