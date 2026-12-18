# 00 — Teach the four motion principles

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md) · [STU-383](https://linear.app/kve/issue/STU-383/use-motion-to-keep-dates-in-view-and-confirm-changes-in-where)

## What a contributor should be able to decide

In the proposed Calendar-to-Timeline switch, a recorded visit on the 15th appears in both views. A planned visit on the 17th has no matching mark on the ribbon. Carry the recorded colors to their dates and fade the plan with the grid. Moving both would make a plan look recorded. Contributors should be able to make that distinction on any screen.

The [UI skill](../../.agents/skills/building-ui/SKILL.md) already covers interrupted transitions and readiness. Add the design decisions beside that advice. Keep the rules usable across apps and the examples in [Where’s presentation guide](../../Where/Guidance/presentation.md).

## Steps

1. Teach the [four principles](README.md#four-motion-principles) in the shared skill. Cover significance, immediate and interruptible input, a meaningful still state, and spatial continuity when the same data changes form. Keep existing safety and cancellation conditions intact.
2. Illustrate each decision in Where, including when to skip an effect. Contrast a reliable date match with a missing one. Clearly label any example drawn from a proposed interaction. Keep the existing guidance routes and link the examples back to the shared principles.

## Acceptance and verification

For [R-07](README.md#requirements), follow the UI route in the [root contract](../../AGENTS.md) and the presentation route in the [Where contract](../../Where/AGENTS.md). A reader should be able to choose between a flourish, a quiet update and a spatial transition, explain how to interrupt it and describe what remains with Reduce Motion. Check that the two guides agree and that the Where examples distinguish shipped behavior from proposals.

Follow [agent maintenance](../../.agents/references/agent-maintenance.md) and [guidance budgets](../../.agents/AGENTS.md). Run from the repository root and inspect the changed paths and links.

```sh
./sync-agents
./sync-agents --check
git diff --check
```

## Recovery

If a link or size check fails, fix the canonical Markdown and repeat both sync commands. Keep the shared rules in one place. Leave unrelated local guidance alone.

## Scope and decisions

R-07 supports [all six stories](README.md#user-stories). The [exclusions](README.md#not-required-and-explicitly-avoided) still apply. This phase changes guidance only. All UI changes and runtime checks stay in 01–06.

On December 18, 2026 the owner asked to deliver the principles first, separately from the region editor. This preserves [Q-02’s placement decision](README.md#questions-and-resolutions) and moves the guidance work out of [01](01-region-ink.md).

## Progress

- [x] Write the four principles and Where examples.
- [x] Check both routes, review and publish the changes.

## Execution record

December 18, 2026 · started from [the reviewed split](https://github.com/kyleve/Stuff/commit/9db30b3df920c3ca613d829e1fae09b90a29fd63).

The shared skill and Where examples passed `./sync-agents`, `./sync-agents --check` and `git diff --check`. Verified both guidance routes and their local links. The checker covered 59 instruction files and 13 owned skills. The UI skill uses 5,191 of 12,288 bytes. No Swift or app behavior changed.

Independent review found no remaining issues. Published [`847aa7ee4`](https://github.com/kyleve/Stuff/commit/847aa7ee47813f6aa0a4c2e13f83d37549fe79df) on [PR #745](https://github.com/kyleve/Stuff/pull/745). Checked the PR at that revision on December 18 at 23:18 UTC. There were no review threads or comments. STU-383 remains In Review while the six app issues remain in Todo.

## Resume point

Complete in [PR #745](https://github.com/kyleve/Stuff/pull/745). No app work started.

## Outcome

Contributors can find the [motion principles](../../.agents/skills/building-ui/SKILL.md#motion-principles) and the [Where examples](../../Where/Guidance/presentation.md#motion-in-where) through the existing UI guidance routes.
