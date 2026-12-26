---
name: review-lessons
description: Learn from recurring review feedback, designs simplified after review and defects that escaped into main. Use for historical PR audits.
---

# Review lessons

What did the owner have to catch that a reviewer could reasonably have caught earlier?

Use [code-review](../code-review/SKILL.md) for a live diff. An audit never authorizes replying to or resolving old threads. For advice-only requests, return recommendations without edits or publication.

## Start with what changed

Honor the requested scope. For a scheduled run, use current `origin/main` and continue any matching open audit PR. Set a UTC cutoff before collecting.

For each source, start at the last collection cutoff for the same scope, including reports with no edits. If no matching cutoff is available, start with the past month. Revisit gaps from incomplete collections and older examples relevant to a suspected pattern. Count only new occurrences.

Use [github-workflow](../github-workflow/SKILL.md) to find PRs updated in the window, including open and closed work. Page through results, split capped searches and filter individual events by date. Look for three kinds of evidence.

- Repeated owner corrections in reviews, conversations and inline threads, including resolved ones. AI posts can share the owner’s login.
- Code removed or simplified during review or soon after merge. What assumption made it seem necessary?
- Follow-up fixes, even without review comments. Compare with findings that agents caught before publication.

Follow promising leads into earlier revisions, tests and relevant [Linear history](../../../BACKLOG.md) or module audits. Count the same problem once across replies, stacked PRs and rewrites.

## Explain the miss

Trace each selected finding from the original decision to its outcome. What did the author and reviewer know then? Check the guidance and guards in force at the time. Distinguish an overlooked requirement from a changed product decision, a declined suggestion or an unverified claim.

Would following the rule have helped? If it made a design harder to follow, narrow or remove it. Resolve conflicts at the owner. Repair discovery if a useful rule was hard to find. Prefer a compiler check or regression test when it can reliably distinguish the mistake from a valid alternative. A judgment call can be worth reporting without changing anything.

Keep history in the report. When a lesson changes how one reviewer investigates, update that [reviewer's brief](../code-review/SKILL.md#independent-review). Keep [repository examples](../code-review/references/repository-checks.md) shared and link to them from relevant briefs. Add or replace an example only when it shows a decision a future reviewer might still miss after existing checks pass. Respect explicit preferences. Route separate product work through [todo-triage](../todo-triage/SKILL.md).

## Report the result

Lead with the strongest evidence and what, if anything, should change. Link the original concern and outcome. Count comparable later changes and recurrences before judging a past correction. Say when there were none.

Record the source revision, UTC window, coverage, collection cutoff and any gaps in the run summary or PR. Keep an incomplete source’s last reliable cutoff so the next run can retry it. Verifying only selected outcomes still allows a complete collection to advance.

A useful report can finish the audit. For authorized changes, follow the [guidance checks](../../../.agents/AGENTS.md), validate edited skills and exercise affected guards. Publish verified corrections through github-workflow and leave the PR open.
