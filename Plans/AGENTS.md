# Plans

This directory holds durable execution plans. See [README.md](README.md) for usage and the root [AGENTS.md](../AGENTS.md) for repository rules.
Use the [planning skill](../.agents/skills/planning/SKILL.md) to create, review, revise, execute, or resume plans.

## Structure and ownership

- Keep each series in `YYYY-MM-DD-<topic>/`, with one `README.md` overview and numbered `NN-<deliverable>.md` plans.
- Keep each reviewed filename and plan number stable.
  For inserted work, use an ordered suffix such as `01a-prerequisite.md` and update the overview.
- Keep execution order in the overview and explicit dependency links in each plan.
  Dependencies must exist and form an acyclic graph.
- Each numbered plan owns its status, progress, evidence and resume point. The overview owns shared context and the operation checkpoint.
- Record a decision and its rationale once. Use the numbered plan's **Decisions and revisions** for local choices and the overview's **Shared decisions** for choices affecting multiple plans.
- Track plans and concise execution records in Git.
  Keep completed plans at their original paths.
- When scope changes, preserve completed history.
  Add a linked follow-up plan for new work after completion.
  If a completion claim was incorrect, reopen the plan and record why.
- Link selected work and work deferred outside the series to Linear issues under [BACKLOG.md](../BACKLOG.md).
  Plans describe execution of selected work, not a second backlog.

## Keep proposals reviewable

Keep a plan series and its implementation in one PR. While it is open, add later phases, revisions, discussion, code, tests and verification evidence there. Use focused commits so reviewers can follow what changed since their last pass. Open another PR for the series only after the current one merges.

Follow the [PR reference format](../.agents/skills/github-workflow/references/pr-writing.md#link-a-plan). Record which PR and named revision guided each delivery in the series. When work continues after a merge, link back to the earlier PR and preserve its history and discussion.

## Status

Use `outline`, `draft`, `ready`, `executing`, `blocked`, `complete`, or `superseded`.
`outline` means later selected work deliberately awaits further learning or refinement.
`draft` means the executable plan is under development.
`ready` means that the plan is executable, not that the user authorized implementation.
`blocked` requires a recorded blocker and next action.
`complete` requires acceptance evidence and the required review and publication.
Plan completion records delivery of the plan, not closure of its Linear issue.
An open implementation PR keeps its issue In Review. Issue closure follows [BACKLOG.md](../BACKLOG.md#state-and-closure).
`superseded` requires a replacement link or a recorded cancellation reason.
Implementation requires a current plan review and status `ready` or `executing`.

## Rolling-wave planning

The overview identifies the planning horizon: the selected plans to detail now, usually the next one or two deliverables.
Later numbered outlines retain intended outcomes, known requirements, exclusions, dependencies, assumptions, question links, and refinement triggers.
Each outline states what evidence will support refinement and what would demonstrate the intended outcome.
Distinguish agreed requirements from provisional design choices.
An outline is selected work within the series. Unselected possibilities belong in Linear.
Detailed steps, interfaces, recovery instructions, and verification procedures are required before readiness, not for every later outline.
Review the whole series for scope and dependency consistency, and the current horizon for executable detail.
Later uncertainty blocks an earlier plan only when it affects that plan's implementation or acceptance.
Refinement preserves reviewed filenames, IDs, decisions, and completed history.
Changing the horizon does not expand implementation authorization or remove agreed requirements and exclusions.

## Experiment deliverables

An experiment uses the same plan lifecycle and records evidence for a decision rather than promising a product capability.
Define its question, method, bounded effort, evidence criteria, and prototype cleanup or retention before readiness.
A supported negative result can complete an experiment. An inconclusive result completes it only if its acceptance criteria allow that outcome.
The unknown being investigated does not block the experiment when its method and execution prerequisites are ready.
Before refining dependent work, record the result and its limitations. Link the decision it supports or the question it leaves open.
An experiment's completion does not establish feasibility or satisfy downstream product requirements by itself.
Keep affected questions and plans unresolved until the evidence supports their required decisions.

## Planning checkpoint

Keep a checkpoint in the overview before substantial discovery or research, even when numbered plans do not exist yet.
Record the operation, requested scope and its source, current stage, completed work, pending work, and next action.
Update it at stage changes and stopping points.
Link question records and numbered-plan resume points instead of duplicating them.
The checkpoint records existing user intent, not additional authorization.

## Questions

Keep a question register in the overview with stable `Q-NN` IDs and these statuses:

| Status | Meaning |
| --- | --- |
| `open` | Needs investigation or an answer. |
| `answered` | Answer recorded, but integration into the plan remains incomplete. |
| `closed` | Resolution incorporated into affected plan sections and reviewed for consistency. |
| `deferred` | Deliberately postponed with a reason, revisit condition, and next action. |

Use `### Q-NN` for each new question record so its ID is the link target. Immediately below it, use a `####` heading to state the question in one or two short, self-contained sentences.
Keep the summary visible at every status. Put context and the answer below it.

Record each question's affected requirements or plans, blocking impact, answer source, and resolution history.
For deferred questions within selected work, link the affected plan and its refinement trigger.
Link work deferred outside the series to its Linear issue.
Keep closed questions and their IDs. If new evidence invalidates a resolution, reopen the same question and preserve its history.
Deferral does not remove a blocker. An `answered` blocking question remains blocking until its resolution is integrated.
Question closure does not authorize resolution of its GitHub review thread.

## Reviewable design

Open each numbered plan or outline with a short `## Summary` after the metadata.
State the problem in one sentence, then give each outcome its own numbered item.
Lead with the outcome in bold. Add a short sentence when a decision, limit or exception changes what someone should expect.
Keep implementation steps and detailed reasoning below. Recheck the summary against the body when revising the phase.

Before prescribing a tricky step, explain what happens today, where it can go wrong, and why the proposed change helps.
For example, a plan to identify the store behind a sync event could start with a person switching accounts while an import is running.
If the old import finishes late, the new account could appear to have synced. That explains why matching the event to the open store matters.

Give each paragraph one idea. Use headings that name the decision or the question a reviewer is likely to ask.
Introduce unfamiliar terms in context. Briefly repeat a premise when it lets someone read a numbered plan on its own.
Keep checkpoints and execution records compact. For each consequential choice, ask what the reader needs to see. A flow can reveal a missing failure path. A sequence can show who owns a write. Plot measured data with units and provenance. For comparisons keep the same example, framing and scale. Label illustrative examples, state the takeaway in prose and make the plan readable in Git. Text alone is fine for a simple choice.

Use repository-native Mermaid fences or tracked relative figures with descriptive alternative text. Keep assets under the series, usually in `illustrations/`. Link supplementary Markdown from a page. Declare extra chart inputs explicitly. Keep private scratch material outside the series. See the [worked example](README.md#illustrate-a-decision).

Under `## Review focus`, lead each bullet with a relative link to the affected heading or unique embedded figure. Ask a concrete question and explain why it matters. A nested quote can narrow a heading to a unique excerpt. Refresh targets, reasons and supporting evidence when the design changes. Omit the section when there is nothing specific to inspect. Focus never limits the full review.

Use tables for lookups and comparisons. When a cell needs a paragraph of reasoning, move the explanation into the surrounding prose.

- Give user stories, requirements, and exclusions stable IDs within each series.
  Keep shared definitions in the overview and link them from each implementing plan.
  Map requirements to deliverables and intended outcomes, with detailed acceptance criteria before readiness.
- Start with the existing owner when there is one. If ownership should change, explain why and how callers migrate. Include a Mermaid flow or high-level Swift sketch when it helps a reviewer judge ownership, ordering, or data flow.
  In outlines, sketch only known boundaries and link questions for deliberately unresolved design details.
  Label existing components, proposed components, and omitted details.
- State what is not required and what implementation approaches are explicitly avoided.
  Keep these exclusions consistent across requirements, diagrams, sketches, and steps.
  An exclusion remains in force until the user authorizes its revision.

## Review

Keep discovery findings, research evidence, unresolved questions, and the plan review record in the overview.
Before marking a plan ready, complete the [readability and technical reviews](../.agents/skills/planning/references/develop-plan.md#review-the-plan) and resolve material findings from both.
Distinguish observed facts, inferences, and user decisions.
Do not mark a plan ready while an unresolved question blocks its implementation or acceptance, including answered or deferred questions.
Verify links, dependencies, status, and agreement between requirements, design, steps, exclusions, and acceptance criteria.
When revising plans from GitHub comments, preserve decisions and execution evidence.
