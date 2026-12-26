# Repository plans

Plans in this directory describe how to implement selected work.
Each series contains an overview and one or more numbered Markdown files.
Git preserves the plans, review changes, and execution records across sessions.

```text
Plans/
  YYYY-MM-DD-topic/
    README.md
    01-first-deliverable.md
    02-second-deliverable.md
```

The [planning skill](../.agents/skills/planning/SKILL.md) supports planning, review, revision, execution, and resumption.
For substantial proposals, a reader first checks whether the decisions make sense from the pages alone. A technical reviewer then checks the revised design against the source and requirements. You can request either pass separately, for example “Use $planning to review phase 3 for readability and report where you got lost.”
The [directory contract](AGENTS.md) defines structure, ownership, and status.

## Start a plan

Ask the agent to use `$planning` and describe the desired outcome.
For example: "Use $planning to plan the backup migration. Publish the plan for review."

The agent starts by discovering requirements and current behavior. For substantial work, an architecture reviewer examines the existing system while the approach is still open.
If the next ordinary change would require another exception, the agent compares doing the work directly with removing the cause first. Independently verifiable prework can be a numbered plan with its own acceptance checks.

The agent researches material unknowns, asks focused questions and records evidence, assumptions and shared decisions in the overview.
Before marking plans ready, it reviews contradictions, missing requirements, scope additions, and agreement with repository constraints.
Unresolved decisions remain visible with their impact and next action.
The overview records the current operation, scope, planning stage, and next action before numbered plans exist.
Questions have stable IDs and progress through `open`, `answered`, and `closed`, or become explicitly `deferred`.
The agent integrates answers into the plan and reviews consistency before closing questions.
Deferred questions retain a reason, revisit condition, and next action. Blocking questions continue to block their plans.

The skill starts with the [overview template](../.agents/skills/planning/assets/overview.md).
A small change needs only one numbered plan.
Plans inside the current horizon use the [executable template](../.agents/skills/planning/assets/plan.md).
They include acceptance criteria, progress, decisions, and a resume point.
User stories and requirements have stable IDs for review and acceptance checks.
Plans can illustrate an ownership decision, sequence, or data flow with a Mermaid diagram or Swift pseudocode.
Plans also state unnecessary capabilities and explicitly avoided approaches to constrain implementation scope.
Planning alone does not start implementation.

## Illustrate a decision

Suppose a download replaces an offline guide. A reviewer wants to know whether a failed update can destroy the last good copy. Show both outcomes and put the review question beside the decision.

````markdown
## Summary

Travelers may lose their connection while updating an offline guide.

1. **Keep reading during the download.** The saved guide stays available even if the download stops halfway.
2. **Open the new guide only after it passes verification.** If the check fails, the previous copy remains available.

## Review focus

- [Replacement](#replace-the-guide) Can the traveler still open the old guide after a failed check?

  > Keep the old guide until the replacement passes verification.

## Replace the guide

Keep the old guide until the replacement passes verification.

```mermaid
flowchart LR
    A[Download to temporary storage] --> B{Verified?}
    B -->|Yes| C[Replace saved guide]
    B -->|No| D[Discard download and keep guide]
```
````

Use a relative image such as `![The failed check keeps the old guide](illustrations/failure.svg)` when a drawing conveys more. Give the source and units for measurements. For a chart backed by a local file, add a `## Review inputs` section with a bullet such as `- [Measurements](illustrations/timings.csv)`. This includes the file in the review. Ordinary references outside the series stay links.

## Rolling-wave planning

The planning horizon usually covers the next one or two deliverables in detail.
Later selected work uses the [outline template](../.agents/skills/planning/assets/outline.md) in numbered files with status `outline`.
These outlines retain outcomes, known requirements, exclusions, dependencies, assumptions, questions, and a trigger for refinement.
Outlines can sketch known boundaries. Unresolved details link to questions instead of speculative interfaces or implementation steps.

After a major phase and before completion, the agent looks again at the resulting system, including earlier deliveries. A simpler design may become apparent once the callers are in place.
After each deliverable, the agent uses its actual results to reconsider the next horizon.
It expands selected outlines in place, resolves relevant questions, and reviews them before implementation.
Agreed requirements and exclusions remain in force as the design develops.
GitHub comments can refine either detailed plans or outlines without changing their paths.

The whole series receives a scope and dependency review. Executable detail is required for plans that must be ready now.
A later question blocks earlier work only when its answer affects that work's implementation or acceptance.
Questions awaiting later selected work link to the outline and its refinement trigger. Work outside the series stays in Linear.

## Experiment deliverables

An early deliverable can be a bounded experiment that answers a feasibility question.
Use the executable template's optional Experiment design section to define its method, bounds, evidence, and artifact handling.
Evidence that rules out an approach can complete the experiment. Dependent product plans still need a supported design and acceptance criteria.
The agent records the conclusion and revises affected plans before advancing the horizon.

## Review on GitHub

The plan PR links the overview and numbered files.
Add inline comments in **Files changed**, review summaries, or PR conversation comments.
Then ask: "Use $planning to revise Plans/YYYY-MM-DD-topic from the comments on PR #123."

The agent reads the complete relevant discussions and revises affected plans.
It records comment links and decisions, then pushes changes and replies with the revision commit.
The agent resolves threads only when requested.
Comments do not automatically start an agent run.

## Execute or resume

Ask: "Use $planning to execute Plans/YYYY-MM-DD-topic."
To limit scope, name a numbered plan file.
Ask: "Use $planning to resume Plans/YYYY-MM-DD-topic" to continue existing authorized work.

The agent reconciles recorded progress with the current source before continuing.
Outlines become executable drafts before plan review. Only reviewed, ready plans can start implementation.
Material changes require another review of the affected plan.
Plan files retain verification results, partial work, and the next action.
Completed plans remain available at their original paths.

## Backlog

Linear owns actionable issues under [BACKLOG.md](../BACKLOG.md), with links to their execution plans.
The agent searches existing issues before creating one for a direct request.
Work deferred outside the series belongs in Linear, with a link from the plan.
A completed plan can have an open implementation PR. Its Linear issue stays In Review until merged acceptance conditions are verified.
