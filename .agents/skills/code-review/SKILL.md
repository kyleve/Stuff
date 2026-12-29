---
name: code-review
description: Select independent reviewers for substantial or performance-sensitive design work and review Stuff PRs, branches or local diffs, including the completed diff before publication or handoff.
---

# Code review

For early design input, use [independent review](#independent-review). For a change review, cover the complete diff and affected callers against the request and local contracts. Check shared boundaries across stack slices. Record the base (parent for a stack slice), head, working changes and any unreviewed scope. Review alone does not authorize edits, posting or merging.

## Independent review

The lead selects reviewers and owns the combined result. Give each reviewer a fresh context with the request, scope, decisions, governing rules and relevant source or raw artifacts at the revisions under review. Pass the original example change to later architecture reviewers. Withhold the author's conclusions and other reviews.

Use the table for planned and ad hoc work. Give each reviewer the link to their brief. Reviewers follow their assigned brief and the shared [findings guidance](#findings-and-handoff), skip the other briefs and return findings to the lead without delegating further.

| Reviewer | When to assign | Main question |
| --- | --- | --- |
| [Correctness](reviewers/correctness.md) | Before publication or handoff of behavior or contract changes | What could fail across the whole diff and its callers? |
| [Architecture](reviewers/architecture.md) | Before choosing a substantial design and again after major phases or substantial implementation | What would the next similar change require? |
| [Simplicity](reviewers/simplicity.md) | After major phases or substantial implementation, separately from architecture | What could disappear while preserving the guarantees? |
| [State and lifecycle](reviewers/state-and-lifecycle.md) | Complex state or risks around ownership, lifetime or timing | Which states can exist, and who can move between them? |
| [Performance](reviewers/performance.md) | Reported slowdowns, optimization work or changes that could materially affect latency, throughput or memory use | What work grows with each edit, frame or item, and what could we avoid? |
| [Test design](reviewers/test-design.md) | Significant test or harness changes, including test-only work | Which defects could escape and which dependencies does the test need? |
| [Readability and style](reviewers/readability-and-style.md) | Consequential API or convention changes | What could a maintainer reasonably misunderstand? |

Choose state, performance, test design and readability specialists by risk. Mechanical and documentation-only changes are exempt from independent diff review by default.

Assess performance risk from the workload. A small change can block startup, repeat I/O for every record or add shading to every pixel on each edit. Assign a performance reviewer for qualifying changes before publication or handoff. If cost could shape the design, also get early input and use the same workload for both reviews.

Early design input leaves the [planning](../planning/SKILL.md) readability and technical passes intact. A final phase review can also cover the whole delivery when it examines both.

Use independent subagents when available. Otherwise follow each selected brief separately and report the limitation. Reconcile disagreements against the same case and constraints. Flag product tradeoffs for decision.

## Can a maintainer follow the behavior?

Trace an ordinary use from caller to result. Check that names and [explanations](../../../AGENTS.md#writing) match what happens. For exhaustive decisions, display text and failure injection, see [ordinary path](references/repository-checks.md#ordinary-path).

Challenge unnecessary complexity even when tests pass. Check who owns each decision and which transitions flags and callbacks permit. Show how any proposed simplification preserves supported behavior and compatibility. For substantial changes, [reassess the resulting system](../../../.agents/references/architecture.md#reassess-the-result).

## What evidence distinguishes success from failure?

Check the owner and actual [coverage](../../../.agents/references/test-design.md) of changed contracts. Use matching [repository checks](references/repository-checks.md) and consult fix history for guarded regressions or consequential ambiguities. Use [running-tests](../running-tests/SKILL.md) to select checks. Distinguish snapshot, runtime and device evidence.

For an executable rule, verify the actual failing form, diagnostic, valid exception, file selection and CI invocation.

## Findings and handoff

Order actionable findings by severity. Give file and line, trigger, consequence and evidence. Separate introduced defects, existing issues, preferences and validation gaps. Flag existing problems when the change exposes or relies on them. During implementation, fix supported findings in scope. After fixes or a material base change, review the resulting diff and consumers and repeat affected checks. Link deferred work through [todo-triage](../todo-triage/SKILL.md).

Report revisions, coverage, checks, limits and material findings fixed during review. For [review-lessons](../review-lessons/SKILL.md), explain what led to each material correction and how a recurrence would be caught. Include that evidence in the authorized PR summary or reply when publishing, otherwise in the response. [github-workflow](../github-workflow/SKILL.md) owns publication. Never share private chat or create an extra post for the record.
