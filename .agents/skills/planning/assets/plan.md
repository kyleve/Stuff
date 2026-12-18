# [NN — Deliverable]

<!-- Copy beside the series README as NN-deliverable.md. Replace placeholders and remove instructions. -->
<!-- For later work outside the planning horizon, start with the outline template instead. -->
<!-- When expanding an outline, add these sections to its existing file and preserve decisions, question links, and history. -->

- Status: draft
- Depends on: [Relative links to prerequisite plan files, or None]
- Shared context: [Overview](README.md)

## Summary

[In one sentence, explain the problem this phase solves and how it fits the larger goal.]

1. **[What someone will be able to do or rely on.]** [Include the detail that matters most for judging this outcome.]
2. **[Another outcome, if needed.]** [Link to the explanation below when useful.]

<!-- For an experiment, summarize the decision and the evidence needed to make it. -->

<!-- Show consequential choices with a useful diagram, matched comparison or measured example. Explain the result and limits in prose. Link local chart data under Review inputs. -->

<!-- At a proposal handoff include changes to this page in the series revision and link the captured source. -->

## Review focus

<!-- Optional. Replace the example with a linked decision and a reason, or remove this section. A nested quote can select a unique passage. See Plans/README.md. -->

- [Decision](#replace-with-heading) [What should the reviewer check, and what could go wrong?]

## Experiment design

<!-- Keep this section only for an experiment deliverable. It uses the same status and execution sections as other plans. -->

- Question: [Decision to resolve, with a Q-ID link in the overview]
- Method and bounds: [Investigation or prototype, representative inputs, and effort or resource limit]
- Evidence criteria: [Measurements or observations that support or reject the approach]
- Inconclusive outcome: [Whether acceptance permits it, required evidence, and how the unresolved decision will be retained]
- Artifacts: [What to retain as evidence, what to remove, and any explicitly authorized production changes]

<!-- Put experiment completion criteria in Acceptance and verification. A negative result can satisfy them. -->

## How it works

[Walk through a representative case from the user's point of view. Show what happens when something goes wrong. For a small change, omit this section if the summary already covers the case.]

### [A question the reviewer needs to decide]

[Explain the choice, its consequences and why it fits. Say what is settled and what remains open. Include constraints that affect the decision here. Repeat for other important choices.]

## Context and constraints

[Describe the current behavior and the change at its existing owner, where one exists. Link the affected source paths.]
[Link applicable AGENTS.md rules, existing guards, and required skills.]
[Specify interfaces this plan consumes or produces.]
[Record material assumptions without requiring prior chat history.]
[Link relevant Q-IDs in the overview, including any question that blocks this plan.]

<!-- Add a Mermaid flow or high-level Swift sketch here when it helps a reviewer judge ownership, ordering, or data flow. -->

## Steps

<!-- A short sequence can be a numbered list. For substantial steps use a heading like the one below for each step. -->

### 1. [Name the change or the question this step resolves]

[Explain the situation that motivates the change and why this approach fits. Show how a tricky case should play out.]

[Describe what to change, where it belongs and how to check the result. Cover integration and documentation where relevant. Map the work to IDs in the reference tables below.]

## Acceptance and verification

| Requirement or exclusion | Acceptance criterion | Command or manual procedure, with working directory | Expected result |
| --- | --- | --- | --- |
| R-01 | [Observable behavior] | [Exact command or procedure] | [Evidence of success] |
| X-02 | [Excluded approach remains absent] | [Focused source review or relevant check] | [Evidence the boundary holds] |

## Recovery

[Describe how to detect partial completion and safely continue or recover. Write Not applicable for steps without partial-state risk.]

## User stories and requirements

| Story | Requirement | Behavior delivered by this plan |
| --- | --- | --- |
| [US-01](README.md#user-stories) | [R-01](README.md#requirements) | [Concrete part of the requirement implemented here] |

<!-- Link shared definitions. Add new series requirements to the overview before using them here. -->

## Not required and explicitly avoided

[Link applicable X-IDs from the overview and state any boundaries specific to this deliverable.]
[Distinguish unnecessary capabilities from prohibited implementation approaches. Do not treat either category as future work.]

## Decisions and revisions

| Date | Decision or revision and reason | Source |
| --- | --- | --- |
| [YYYY-MM-DD] | [Initial decision or later revision] | [Request or GitHub comment URL] |

## Progress

- [ ] [Meaningful implementation step]
- [ ] Verify acceptance criteria.
- [ ] Review and publish the completed work.

## Execution record

[Not started. Append concise dated results, commands, revisions, deviations, and remaining validation limits.]
[When reassessment changes the design or remaining work, link the decision and the checks that establish the revised result.]
[If a revision invalidates evidence, label it stale and state which verification must repeat.]

<!-- For local review link applicable note IDs to criteria, source versions and delivery evidence. Record separate sign-off and completion results, time, outstanding items and publication proof. -->

## Resume point

[Next action, partial work, and any blocker. At completion, record Complete and the implementation PR or requested local-only handoff.]

## Outcome

[Not started. At completion, describe the result and link any deferred backlog items.]
[For an experiment, record the conclusion, supporting evidence and limitations. Link the resulting decision, affected questions and dependent plan revisions.]
