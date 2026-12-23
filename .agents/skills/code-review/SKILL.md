---
name: code-review
description: Select independent reviewers for substantial design work and review Stuff PRs, branches or local diffs, including the completed diff before publication.
---

# Code review

For early design input, use [independent review](#independent-review). For a change review, cover the complete diff and affected callers against the request and local contracts. Check shared boundaries across stack slices. Record the base (parent for a stack slice), head, working changes and any unreviewed scope. Review alone does not authorize edits, posting or merging.

## Independent review

The lead selects reviewers and owns the combined result. Give each available reviewer a fresh context with the request, scope, decisions, governing rules and relevant source or raw artifacts at the revisions under review. Withhold the author's conclusions and other reviews. Delegated reviewers return their findings to the lead without starting further reviews.

- **Before committing to a substantial design**, ask an architecture reviewer to start with the requirements and existing subsystem. No diff is needed. This input informs [planning](../planning/SKILL.md) or ad hoc work and leaves the plan's readability and technical passes intact.
- **When implementation changes behavior or contracts**, run a fresh correctness review of the whole diff before publication or handoff.
- **For a major phase or substantial implementation with or without a plan**, add separate architecture and simplicity reviewers of the result. A final phase review can cover the whole delivery when it examines both.

Select other specialists by risk, including test design for significant test-only changes. Mechanical and documentation-only changes are exempt from independent diff review by default.

| Reviewer | Question to investigate |
| --- | --- |
| Correctness | Which input, failure or existing caller could expose a regression, data loss or broken guarantee? |
| Architecture | Trace the [next similar change](../../../.agents/references/architecture.md). Where do owners disagree or repeat decisions? Show the consequence and what moving a decision would cost. |
| Simplicity | What could disappear? Check which reachable failure justifies each safeguard, including any you propose. |
| State and lifecycle | When ownership or timing changes, who can transition state, and what if cancellation, replacement or teardown happens first? |
| Test design | For significant test or harness work, which defects can escape and which [test boundaries](../../../.agents/references/test-design.md) add avoidable machinery? |
| Readability and style | For consequential APIs or convention changes, can a maintainer follow ordinary use and recognize the local conventions and exceptions? |

Use independent subagents when available. If unavailable, perform the relevant passes separately and report the limitation. Reconcile disagreements against the same case and constraints. Verify proposed simplifications preserve required behavior and compatibility. Flag product tradeoffs for decision.

## Can a maintainer follow the behavior?

Trace an ordinary use from caller to result. Check that names and [explanations](../../../AGENTS.md#writing) match what happens. For enum decisions, display text and failure injection, see [ordinary path](references/repository-checks.md#ordinary-path).

Judge simplicity by what a reader has to keep in mind. A named view with explicit inputs or a concrete type can make a longer implementation easier to follow. If flags and callbacks hide a [state machine](../../../.agents/references/swift-conventions.md#modeling-state), identify the valid states and who can move between them. Could an old completion still make a forbidden transition?

Challenge unnecessary complexity even when tests pass. Show what a simpler design would remove and which guarantees it preserves. For substantial changes, [reassess the resulting system](../../../.agents/references/architecture.md#reassess-the-result).

## What evidence distinguishes success from failure?

Check the owner and actual [coverage](../../../.agents/references/test-design.md) of changed contracts. Use matching [repository checks](references/repository-checks.md) and consult fix history for guarded regressions or consequential ambiguities. Use [running-tests](../running-tests/SKILL.md) to select checks. Distinguish snapshot, runtime and device evidence.

For an executable rule, verify the actual failing form, diagnostic, valid exception, file selection and CI invocation.

## Findings and handoff

Order actionable findings by severity. Give file and line, trigger, consequence and evidence. Separate introduced defects, existing issues, preferences and validation gaps. Flag existing problems when the change exposes or relies on them. During implementation, fix supported findings in scope. After fixes or a material base change, review the resulting diff and consumers and repeat affected checks. Link deferred work through [todo-triage](../todo-triage/SKILL.md).

Report revisions, coverage, checks, limits and material findings fixed during review. For [review-lessons](../review-lessons/SKILL.md), explain what led to each material correction and how a recurrence would be caught. Include that evidence in the authorized PR summary or reply when publishing, otherwise in the response. [github-workflow](../github-workflow/SKILL.md) owns publication. Never share private chat or create an extra post for the record.
