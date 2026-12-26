# Review instruction growth once a month

Status: complete

Dependencies: [03](03-validation.md)

Scope: [US-05 and R-05](README.md#outcome-and-requirements), preserving R-01–R-04 and X-01–X-04. The user selected the destination and publication policy in [Q-05 and Q-06](README.md#shared-decisions-and-questions).

## Summary

A byte limit cannot spot repeated instructions or tell when an edit lost an exception.

1. **Review guidance on the first Monday of each month.** The local schedule depends on the computer and app being available.
2. **Leave fixes open for review.** A clean audit makes no tracked changes.

## Why review guidance before it reaches the limit?

The checker can reject a chain that crosses its limit. It cannot tell whether two files repeat the same advice or a shorter version dropped a useful exception. At this point the largest chain had only 871 bytes to spare. The user wanted someone to review that growth periodically, while there was still room to make a considered edit.

## What the audit does

The [normalization skill](../../.agents/skills/normalize-agent-guidance/SKILL.md) uses the existing Git inventory and byte checker. It follows representative tasks through instructions and references, looks for duplication or broken routes, and compares proposed deletions with the rules and tests that remain. [Maintenance](../../.agents/references/agent-maintenance.md) points to the skill. The scheduler owns the cadence.

Each run starts from current main in an isolated worktree or continues a matching audit PR. If the selected revision lacks the skill or checker, the run reports the missing prerequisite. Otherwise it reports revisions, coverage gaps, remaining space, changes in size, checks, blockers, and any PR. A clean audit leaves tracked files alone. Supported fixes may go into a ready-for-review PR. **The task must leave the PR open.**

## Which schedule was approved?

The first attempt targeted the current chat. Automatic review declined it pending explicit agreement on destination, timing, and recurring publication. It created no task. On 2026-11-14 the user chose fresh Stuff project tasks and approved the first Monday of each month at 09:00 America/New_York, including permission to open PRs for fixes.

The local automation `normalize-agent-guidance` targets the stable Stuff checkout at `/Users/kve/Development/Stuff`. The setup used `gpt-6-astra` with high reasoning effort. Readback confirmed the project, recurrence, isolated worktree instruction, and prohibition on merging.

On 2026-12-02 the saved local configuration still showed active status, a first-Monday 09:00 recurrence, and the same project and prompt policy. The recurrence contains no explicit time zone. America/New_York records the approved intent. The configuration alone cannot establish the effective time zone or whether a run completed. Local execution depends on the app and computer being available.

## Evidence and handoff

The skill landed on the branch in `005cfd4fa` and the schedule record in `a650676ba`. This step also restored the decisions, requirements, order, and review history from `2aeb63e0b` after an earlier publication edit truncated the overview. [PR #499](https://github.com/kyleve/Stuff/pull/499) merged the repository changes. The automation itself lives outside Git.

At introduction the entry used 5,393 bytes. The checker passed for 57 instructions and 13 owned skills. The root used 6,783 bytes, the longest chain 27,801, and the largest entry (`code-review`) 10,188. Attribution, YAML inspection, and whitespace checks passed. Independent static review found no remaining issue with the skill, metadata, routes, or restored overview.

The bundled Python quick validator could not import PyYAML. Automatic review rejected the download under the offline constraint. The repository checker and direct inspection supplied the recorded structural evidence. No live model evaluation ran. Future audits can use the merged skill and checker without reopening this plan.
