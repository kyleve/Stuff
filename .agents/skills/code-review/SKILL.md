---
name: code-review
description: Review Stuff PRs, branches, or local diffs, including the completed-diff review before publication.
---

# Code review

[github-workflow](../github-workflow/SKILL.md) owns publication and replies.
Review-only requests do not authorize product edits, posting, or merging.
Implementation tasks include correcting supported findings within their scope.

## Scope and evidence

- Record base/head revisions and uncommitted changes. A stack slice uses its parent as the base.
- Review the complete diff and affected callers against the request and applicable module contracts. Report any unreviewed scope.
- Before probing failure paths, ask what you could remove without losing a guarantee. Which supported scenario requires the extra state, repeated validation, or recovery step?
  For example, could the existing owner keep only the current value, make a single attempt, or check a prerequisite when it commits the change?
  In Swift, consider whether [a type or an operation’s lifetime](../../../.agents/references/swift-conventions.md#modeling-state) could rule out the failure.
  Even when tests pass, flag unnecessary complexity if you can show how a simpler design preserves behavior and compatibility.
- Trace the ordinary path from a caller to its result. Check that names and comments describe what the caller can read or change. Use the [ordinary-path examples](references/repository-checks.md#ordinary-path) when reviewing enum decisions or display text.
- Check explanations beside changed code against the behavior that motivates them. If a maintainer could remove a necessary check because its purpose is obscure, identify the case it protects. Apply the [writing guidance](../../../AGENTS.md#writing).
- For changed contracts, identify the owning rule and actual guard or coverage gap. Use relevant sections of [repository checks](references/repository-checks.md) for known failure mechanisms.
- Inspect fix history when a change touches a guarded regression or the current contract leaves a consequential decision unclear. Current instructions own policy; historical fixes supply counterexamples.
- When a test simulates failure on a numbered call, identify the event that count represents. Drive the failure at the named phase and assert the observable result. Keep counts when the count itself is a requirement, such as a retry limit.
- Use [running-tests](../running-tests/SKILL.md) for changed inputs. For guard changes, verify the actual failing form, diagnostic, valid exception, file selection, and CI invocation. A test name or an installed linter does not establish coverage.
- Keep snapshot, runtime, and physical-device evidence distinct.

## Independent review

For implementation work that changes behavior or contracts, run one fresh subagent review before publication or handoff when available.
Mechanical and documentation-only changes do not require a separate agent by default.
Supply the request, scope, revisions, governing instructions, and raw artifacts before offering the author's conclusions.
For broad work, assign coherent slices and identify who reviews their shared boundaries.
Report unavailable independent review as a validation limit.

## Findings and handoff

Report actionable findings by severity with file/line, trigger, consequence, and supporting evidence.
Distinguish introduced defects, pre-existing issues, design preferences, and missing validation.
After fixes or a material base change, review the resulting diff and affected consumers; rerun only checks whose evidence changed.

Include reviewed revisions, coverage, checks, and limits in the response or PR's Review focus/Testing sections.
Retain confirmed findings fixed during the review. For reusable lessons, record trigger, mechanism, correction/commit, and regression evidence or remaining gap in that existing summary.
During authorized publication, retain those lessons in the PR description or authorized reply for [review-lessons](../review-lessons/SKILL.md).
A review record does not authorize another post or sharing private chat.
File deferred work through [todo-triage](../todo-triage/SKILL.md) and link the issue.
