# Review plans locally

[Implementation sequence](#execution-order) · [Sample Git diff](#what-goes-into-git) · [Owner decisions](#questions-and-resolutions) · [Checkpoint](#planning-checkpoint)

Imagine reading a plan for offline city guides. The diagram shows a successful download. You highlight a sentence and ask what happens if the train goes through a tunnel. Later, you ask the agent to review your comments. It changes the plan, draws the failure path and replies where you asked. You can go back to the original, see exactly what changed and decide whether the answer is good enough.

![Illustrative reader showing deleted and added text, the revised download diagram, an agent reply and one thread awaiting your decision](reader.svg)

*Design sketch with fictional content.* You are comparing two named revisions. The yellow mark connects a passage to the discussion after reattachment. Turn off changes to read v2 cleanly, or choose **Latest draft** to follow work in progress. The reply leaves one thread open.

## What a review feels like

1. **Read.** Start with the latest files in this checkout. Move between the overview and numbered plans. Expand a diagram, inspect its source or read the takeaway beside it.
2. **Comment.** Select words or a figure. Post into the margin. “Saved locally” means the file is on disk. You can close the tab and stop the server. Nothing calls an agent or pushes a branch.
3. **Request a batch.** For example, “Use $planning to review the local comments on this series.” The agent reads the discussion, asks about conflicts, revises the Markdown, explains each change, names the revision and replies in the same threads. It checks and publishes the requested batch. A discussion-only answer needs no artificial plan revision.
4. **Return.** Follow a reply to the revision it discusses. Step backward or forward, compare any two versions or return to the draft. A rewritten passage may need your help to reconnect it. It stays in the open list.
5. **Decide.** Reply again, resolve or reopen. Only you close local threads. Independent authorized work can continue. Sign-off and completion wait for all discussion to clear, including a separate check of relevant GitHub feedback. Implementation still needs authorization and delivery evidence.

## Execution order

| Order | Deliverable | What you can try |
| --- | --- | --- |
| 1 | [Read a visual plan](01-reader.md) · ready | Read an existing series locally and judge a new figure in the context of the decision. |
| 2 | [Name and compare revisions](02-history.md) · ready | Recover the old figure after a squash merge and see why it changed. |
| 3 | [Discuss a passage or figure](03-discussion.md) · outline | Leave, resume and resolve a durable thread, including one whose passage disappeared. |
| 4 | [Review a batch and check completion](04-review.md) · outline | Get replies through the skill and verify that an open thread prevents sign-off. |

### Planning horizon

Detail 01 and 02 first. Both have independent reader outcomes. A version needs a reliable set of pages and figures, and a comment needs a reliable way back to its original context. Revisit 02 after seeing the reader's actual document boundaries. Refine 03 and 04 together once comparisons work. Ship the review workflow to users with both parts in place. Until then label any comment UI experimental and keep the existing review process.

## What goes into Git

The current overview and numbered files stay where people already edit them. The proposed additions below are **illustrative**. Open the change log directory in a regular Git browser to read a revision. Open one thread file to see its whole conversation. A fresh checkout needs no local database.

```text
README.md                      Current overview and link to review/versions/
02-downloads.md                Current plan, including a Mermaid diagram
review/
  versions/
    001-first-draft/            Rationale, inventory and original sources
    002-safer-updates/
      README.md                What changed, why and which thread prompted it
      files/02-downloads.md    Only new or changed source bytes are copied
  threads/
    t7.md                      Original target, messages and resolution history
```

Here is the substance of a review diff. The exact thread grammar belongs to [03](03-discussion.md). The revision inventory is omitted.

```diff
--- 02-downloads.md
-Delete the saved guide when the download starts.
+Keep the saved guide until the new copy passes verification.

+++ review/versions/002-safer-updates/README.md
+# Safer updates
+Keep the last verified guide. Losing signal used to leave the traveler
+without a copy. Added the failure branch and an interrupted-download check.
+See [the question](../../threads/t7.md).

--- review/threads/t7.md
 Target · v1 · 02-downloads.md · “Delete the saved guide”
 Reviewer · What if the download stops halfway through?
+Agent · The old guide stays available. See [v2](../versions/002-safer-updates/).
+Reviewer · Reattached to “Keep the saved guide” in v2.
```

That diff still describes an **open** thread. A later owner resolution adds a dated event. Another reader can tell who made the decision without starting a server. The [review rules](04-review.md#when-can-the-agent-declare-success) explain how this affects delivery.

## User stories

| ID | Who needs what |
| --- | --- |
| US-01 | As a reader I want the agent to illustrate consequential choices so I can find gaps in the proposed behavior. |
| US-02 | As a reviewer I want to leave several precise questions, walk away and return to answers in context. |
| US-03 | As a maintainer I want to reconstruct the proposal, its discussion and reasons from a checkout or PR diff. |
| US-04 | As the owner I want control over resolution and confidence that a stale or missing review cannot pass. |

## Requirements

| ID | Observable result | Stories | Owner |
| --- | --- | --- | --- |
| R-01 | The skill chooses and verifies useful visuals. Existing and new Markdown, diagrams and figures remain understandable in a browser and Git. | 01, 03 | [01](01-reader.md) |
| R-02 | One local command serves a checkout safely. Opening older plans needs no migration. Keep a clear boundary for possible hosting. | 01, 03 | [01](01-reader.md) |
| R-03 | A named revision preserves the whole series as read, including figures. Its Git-readable log explains each change and links its source. A live draft remains distinct. | 03 | [02](02-history.md) |
| R-04 | Navigate in both directions, view clean pages or compare revisions including the draft. Show changes to text, structure and visuals even after squash. | 01, 03 | [02](02-history.md) |
| R-05 | Select text or a figure, converse inline, find all threads, reattach, resolve and reopen. Ambiguous, old and detached discussions remain accessible. | 02, 04 | [03](03-discussion.md) |
| R-06 | Save attributed events immediately in readable files. Distinguish local, committed and published state. Detect stale writes and retries. | 02, 03 | [03](03-discussion.md), [04](04-review.md) |
| R-07 | On request the skill handles a batch, updates affected plans and history, answers every thread and commits and pushes the reviewed files. | 02, 03 | [04](04-review.md) |
| R-08 | Only the owner resolves local threads. Check local and GitHub review before sign-off and completion. Preserve independent authorized work and existing acceptance rules. | 04 | [03](03-discussion.md), [04](04-review.md) |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | No hosted service, LAN mode, accounts or simultaneous multi-user editing in this delivery. | The request is local first. |
| X-02 | No browser prose editor, automatic agent run, commit or push on comment, or GitHub thread synchronization. | The owner chose an explicit batch and separate reviews. |
| X-03 | Avoid executing plan code, storing discussion only in browser state, or relying on retained PR commits to recover versions. | A page can contain untrusted text. The durable record must travel with Git. |

## Research and evidence

At `7264ab46a`, [Plans](../README.md) already has stable paths, decision records and a [question lifecycle](../AGENTS.md#questions). The [revision procedure](../../.agents/skills/planning/references/revise-plan.md) updates affected decisions together. The [GitHub procedure](../../.agents/skills/planning/references/github-review.md) runs on request. Keep both. A thread can prompt a question, and closing that question does not resolve the thread.

The [installer trial](../2026-11-21-installer-snapshot-fixture/README.md) already explains an experiment with Mermaid and measurements. The [selection study](../2026-11-21-affected-test-selection/README.md) includes separate evidence. These make better compatibility checks than assuming every old plan follows the latest template.

The [prototype launcher](../../Tools/README.md#browser-prototypes) runs a chosen Astro project and can expose it to the LAN. A reader must treat the selected series as data. Reuse the [web workspace](../../package.json) and [browser test pattern](../../Shared/Flyover/Web/playwright.config.ts) with a small dedicated loopback command. Follow the [tool contract](../../Tools/AGENTS.md) and extend [CI selection](../../Tools/ci_changes.py) before consuming plan Markdown.

[Merge validation](../../Tools/ci_merge_validation.py) already accounts for disappearing PR commits. Commit lookup alone loses the review sequence after squash. Full copies of every file obscure the diff. The proposal stores only changed files with an inventory per named revision. Measure the extra diff in 02. Avoid a patch chain that would need an unchanged draft or replay to read a single page.

### If the reader is hosted later

Keep rendering and comparison functions independent of the checkout. Give them a bounded set of documents, asset bytes and relative IDs. Put reads, conditional writes and reviewer identity behind the local command. Keep absolute paths, port numbers and session tokens out of tracked links. Test against a temporary directory moved between runs.

A shared deployment would need authenticated actors, repository and branch permissions, isolated rendering, encrypted transport, durable serialized writes, conflict handling across clones and a controlled Git publisher. Resolve who owns an unpublished draft before choosing storage. Exposing the local port would grant access to the owner's working tree. No deployment or provider choice is part of this plan.

### Ordering and recovery

No existing repository TLA+ specification covers plan review. Start with one cooperating writer at a time per series, short operations and explicit stale-input checks. Keep every acknowledged reply exactly once across retries. Tie clearance to the inputs actually checked. Test pauses at the write, retry and final check in [03](03-discussion.md) and [04](04-review.md). A remote GitHub change can still arrive after a check. Record the checked head and time. Reassess [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) if independent writers or asynchronous publication make ordering a design choice.

## Questions and resolutions

The owner answered both rounds on 2026-12-06. All six answers were integrated and checked against the linked deliverables that day. None remains blocking.

| ID | Closed decision and source | Where it matters |
| --- | --- | --- |
| Q-01 | First reply chose an explicit request to review a batch. | [04](04-review.md), R-07 |
| Q-02 | First reply reserved resolution for the owner. Block sign-off and completion, allow independent work. | [03](03-discussion.md), [04](04-review.md), R-08 |
| Q-03 | First reply chose named revisions with explanations plus the live draft. | [02](02-history.md), R-03–04 |
| Q-04 | Second reply made local review primary. Check GitHub separately before sign-off. | [04](04-review.md), R-08 |
| Q-05 | Second reply chose comments on text and figures. The agent edits Markdown and names revisions. | [01](01-reader.md) through [04](04-review.md), X-02 |
| Q-06 | Second reply chose immediate file saves and a later requested commit and push. | [03](03-discussion.md), [04](04-review.md), R-06–07 |

## Change log

- **2026-12-06 · Initial proposal.** The owner's request adds visual reading, inline review, explained history and a completion gate to the planning skill. Discovery narrowed the first delivery to a local reader with owner resolution and requested batches. The proposed series-wide revisions preserve links across numbered plans. The original request and both answer rounds are summarized above. Storage layout, command names, order and sketch are design proposals.

## Planning checkpoint

- **Operation** · Create a plan only, requested December 6, 2026. [STU-368](https://linear.app/kve/issue/STU-368) tracks implementation and links here. The issue stays open.
- **Stage** · Published for review in [PR #665](https://github.com/kyleve/Stuff/pull/665). The [review record](#plan-review) covers all four deliverables.
- **Next** · Await a separate execution request before starting [01](01-reader.md#resume-point). No implementation has begun.

## Plan review

On December 6, 2026 we traced the four stories, eight requirements, exclusions and six decisions across the series at `7264ab46a`. We checked the ordered dependencies, local links and heading targets, rendered both illustrations and reviewed 01 and 02 for execution. Both are ready in sequence. The later outlines need the reader and history evidence described in their refinement sections.

Independent review found that a clean clone can miss local comments and that edited digests can conceal rewritten history. The plan now requires a checkout handoff and comparison with a prior tree. We also clarified retry identity, dependency installation order and the Node-only browser job.

Repository sources establish the current constraints. Package selection, browser behavior, diff size and recovery remain implementation checks. The drawings and example diff are illustrative. No server, planning rule or CI behavior changes in this proposal.
