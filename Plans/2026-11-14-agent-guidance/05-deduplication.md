# Keep one copy of each rule and preserve its exceptions

Status: complete

Dependencies: [04](04-monthly-maintenance.md)

Scope: [Q-07](README.md#shared-decisions-and-questions), preserving [R-01–R-05 and X-01–X-04](README.md#outcome-and-requirements). Review baseline `a650676ba`.

## Summary

Contributors could follow different versions of the same rule depending on which guide they opened.

1. **Find each rule in one place.** Task tables point to the guide that owns the decision.
2. **Keep specialized exceptions discoverable.** Reviewers can trace retained requirements to their owners.

## How we chose what to remove

After the first split, contributors could still encounter the same publication or testing advice in several places. Updating one copy risked leaving the others behind. The user approved an independent review's focused cleanup. Each deletion needed an identifiable owner for any obligation that still mattered.

## Retained owners

The cleanup replaced repeated directions with task tables and fixed both stale links in the [PR template](../../.github/PULL_REQUEST_TEMPLATE.md). The template now points to the guidance on choosing a tier and explaining visible changes.

| Decision a contributor needs to make | Where to look |
| --- | --- |
| Which checks apply, including host and macro exceptions? | [Running tests](../../.agents/skills/running-tests/SKILL.md) absorbed the earlier testing reference. |
| When should work be branched, committed, pushed, and published? | [Root contract](../../AGENTS.md#working-in-this-repo) |
| Who owns instructions and how does Claude find them? | [Guidance ownership](../../.agents/AGENTS.md) and [maintenance](../../.agents/references/agent-maintenance.md), updated again in [06](06-native-claude.md) |
| Where should a view declare its trait reads? | [Broadway guidance](../../.agents/skills/building-ui/references/broadway.md) |
| What should a PR explain? | [PR writing](../../.agents/skills/github-workflow/references/pr-writing.md) |
| Which fixtures belong in WhereCore tests? | [Shared testing guidance](../../Where/Guidance/testing.md) and [Core test rules](../../Where/WhereCore/Tests/AGENTS.md) |
| How can someone recover a moved rule? | [Shared recovery guidance](README.md#shared-contracts-and-recovery) and the original [map](relocations.md) |

Review of the shortened text caught two losses. The author restored where trait reads must be declared and the architecture and compatibility details expected in PRs. That comparison mattered even though all the links resolved.

## Why one test could go

The [public command test](../../Tools/Tests/sync_agents_command_test.rb) makes a fetch fail and checks exit status, diagnostics, and the files left on disk. That covered the preservation assertion in the deleted helper test and exercised the command a maintainer runs. The CI expression tests stayed intact. This step changed no production tooling, external pin, invocation policy, or schedule.

## Evidence and handoff

Before consolidation the checker passed for 57 instructions and 13 owned skills. After sync, the largest chain fell from 27,801 to 27,691 bytes. The root used 6,673 bytes and the largest entry 10,188. The affected sync suites passed 10 tests and 82 assertions. Template links, unchanged metadata, guidance, and whitespace checks passed. The [Python validator limitation](04-monthly-maintenance.md) still applied.

Review found no remaining actionable issue after the restorations. [PR #499](https://github.com/kyleve/Stuff/pull/499) merged the work from `76aa17e62`. [07](07-loaded-duplication.md) records the later review across whole tasks. For a suspected omission, recover the original block from the baseline and compare it with its retained owner.
