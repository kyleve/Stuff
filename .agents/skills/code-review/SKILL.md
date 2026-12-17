---
name: code-review
description: Review Stuff PRs, branches, or local diffs, including the completed-diff review before publication.
---

# Code review

Review the complete diff and affected callers against the request and local contracts. Record the base (parent for a stack slice), head, working changes and any unreviewed scope. Review alone does not authorize edits, posting or merging.

## Can a maintainer follow the behavior?

Trace an ordinary use from caller to result. Check that names and [explanations](../../../AGENTS.md#writing) match what happens. For enum decisions, display text and failure injection, see [ordinary path](references/repository-checks.md#ordinary-path).

Judge simplicity by what a reader has to keep in mind. A named view with explicit inputs or a concrete type can make a longer implementation easier to follow. If flags and callbacks hide a [state machine](../../../.agents/references/swift-conventions.md#modeling-state), identify the valid states and who can move between them. Could an old completion still make a forbidden transition?

Challenge unnecessary complexity even when tests pass. Show a simpler design that preserves the supported behavior and compatibility. If it needs a product tradeoff, make that choice explicit. Ask which reachable failure justifies each extra safeguard, including one you propose.

## What evidence distinguishes success from failure?

Check the owner and actual coverage of changed contracts. Use matching [repository checks](references/repository-checks.md) and consult fix history for guarded regressions or consequential ambiguities. Use [running-tests](../running-tests/SKILL.md) to select checks. Distinguish snapshot, runtime and device evidence.

For an executable rule, verify the actual failing form, diagnostic, valid exception, file selection and CI invocation.

For implementation work that changes behavior or contracts, run one fresh subagent review before publication or handoff when available. Give the reviewer the request, scope, revisions, governing rules and raw artifacts before the author’s conclusions. Cover shared boundaries across slices. Report unavailable review. Mechanical and documentation-only changes are exempt by default.

## Findings and handoff

Order actionable findings by severity. Give file and line, trigger, consequence and evidence. Separate introduced defects, existing issues, preferences and validation gaps. Flag existing problems when the change exposes or relies on them. During implementation, fix supported findings in scope. After fixes or a material base change, review the resulting diff and consumers and repeat affected checks. Link deferred work through [todo-triage](../todo-triage/SKILL.md).

Report revisions, coverage, checks, limits and material findings fixed during review. For [review-lessons](../review-lessons/SKILL.md), explain what led to each material correction and how a recurrence would be caught. Include that evidence in the authorized PR summary or reply when publishing, otherwise in the response. [github-workflow](../github-workflow/SKILL.md) owns publication. Never share private chat or create an extra post for the record.
