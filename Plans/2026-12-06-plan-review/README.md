# Review plans locally

[Implementation sequence](#execution-order) · [Chat links](#open-the-change-from-chat) · [Mac mini and mobile](#review-from-the-mac-mini) · [Sample Git diff](#what-goes-into-git) · [Owner decisions](#questions-and-resolutions) · [Checkpoint](#planning-checkpoint)

Imagine reading a plan for offline city guides. The diagram shows a successful download. You highlight a sentence and ask what happens if the train goes through a tunnel. Later, you ask the agent to review your comments. It changes the plan, draws the failure path and replies where you asked. You can go back to the original, see exactly what changed and decide whether the answer is good enough.

![Illustrative reader showing deleted and added text, the revised download diagram, an agent reply and one thread awaiting your decision](reader.svg)

*Design sketch with fictional content.* You are comparing two named revisions. The yellow mark connects a passage to the discussion after reattachment. Turn off changes to read v2 cleanly, or choose **Latest draft** to follow work in progress. The reply leaves one thread open.

## What a review feels like

1. **Read.** Start with the latest files in this checkout. Move between the overview and numbered plans. Expand a diagram, inspect its source or read the takeaway beside it.
2. **Comment.** Select words or a figure. Post into the margin. “Saved locally” means the file is on disk. You can close the tab and stop the server. Nothing calls an agent or pushes a branch.
3. **Request a batch.** For example, “Use $planning to review the local comments on this series.” The agent reads the discussion, asks about conflicts, revises the Markdown, explains each change, names the revision and replies in the same threads. It checks and publishes the requested batch. A discussion-only answer needs no artificial plan revision.
4. **Return.** Follow a reply to the revision it discusses. Step backward or forward, compare any two versions or return to the draft. A rewritten passage may need your help to reconnect it. It stays in the open list.
5. **Decide.** Reply again, resolve or reopen. Only you close local threads. Independent authorized work can continue. Sign-off and completion wait for all discussion to clear, including a separate check of relevant GitHub feedback. Implementation still needs authorization and delivery evidence.

## Open the change from chat

Whenever an agent changes a plan, its next update and final handoff in the originating chat include a direct link to each changed plan. This applies to creation, revision, review batches and progress recorded during execution or resume. Group edits made together. If a worker made the edit, the coordinating agent carries its links back. Include links even when a batch is partial or publication fails.

An illustrative message after the download fix might look like this.

> **Review Safer updates · v1 → v2** · Open in app
>
> The guide now stays available if the download fails. Your question is still open.

The review title opens the changed page with the comparison and relevant thread selected. **Open in app** takes you to that same place. Label live drafts explicitly. An old link to v2 should still open v2 after v3 arrives. A PR link alone would leave the reader searching for the change.

[01](01-reader.md) introduces the chat rule with a local reader or direct file fallback. [02](02-history.md) adds named comparisons and [04](04-review.md) adds thread context. With [05](05-tailscale.md), prefer the verified private HTTPS address in the owner's chat. [06](06-api.md) preserves that destination across clients. [07](07-ios.md#open-a-review-from-chat) registers the app scheme and adds the app link where supported. Links locate a review. Opening one grants no permission and performs no review action.

## Execution order

| Order | Deliverable | What you can try |
| --- | --- | --- |
| 1 | [Read a visual plan](01-reader.md) · ready | Read an existing series locally and judge a new figure in the context of the decision. |
| 2 | [Name and compare revisions](02-history.md) · ready | Recover the old figure after a squash merge and see why it changed. |
| 3 | [Discuss a passage or figure](03-discussion.md) · outline | Leave, resume and resolve a durable thread, including one whose passage disappeared. |
| 4 | [Review a batch and check completion](04-review.md) · outline | Get replies through the skill and verify that an open thread prevents sign-off. |
| 5 | [Review over Tailscale](05-tailscale.md) · outline | Open the Mac mini’s live review in Safari away from home. |
| 6 | [Share the review API](06-api.md) · outline | Read and reply from a second client with the same permissions and retry behavior. |
| 7 | [Review in an iOS app](07-ios.md) · outline | Compare revisions and resolve a thread from the phone. |

### Planning horizon

Detail 01 and 02 first. Both have independent reader outcomes. A version needs a reliable set of pages and figures, and a comment needs a reliable way back to its original context. Revisit 02 after seeing the reader's actual document boundaries. Refine 03 and 04 together once comparisons work. Ship the review workflow to users with both parts in place. Until then label any comment UI experimental and keep the existing review process.

Keep 05–07 as outlines. Try the actual review loop on a phone in 05 before deciding which parts need native controls. Use those findings to stabilize the existing browser API in 06. The original four phases stay usable on a Mac without Tailscale or an app.

## Review from the Mac mini

The owner runs the agent on an always-on Mac mini and already has Tailscale on every device. With private access enabled, the phone can reach the same uncommitted draft the agent is editing. A comment saved from the train lands in the designated worktree and immediately counts toward the open total. If the connection drops, the phone must verify the save before claiming success.

![Proposed private access. Safari and the iOS app reach one reader on the Mac mini through Tailscale Serve. The agent uses the same checkout and publishes to GitHub on request.](private-review.svg)

The [private browser](05-tailscale.md) is useful on its own. The [API](06-api.md) gives an independently updated [app](07-ios.md) stable ways to address the same revision, selection and thread. A convenient next design to evaluate is one bookmark listing reviews from several explicitly selected worktrees. [Q-08](#later-decisions) keeps that choice open.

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
| US-05 | As the owner away from my desk I want to review the live draft on my Mac mini from my existing devices. |
| US-06 | As a mobile reviewer I want to move between the browser and an app without losing my place, duplicating a reply or changing which checkout I am reviewing. |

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
| R-09 | Opt in to private HTTPS review over Tailscale. Reach the designated Mac mini checkout from another device, restrict access to the owner and retain standalone local operation. | 05 | [05](05-tailscale.md) |
| R-10 | Browser and mobile clients share an authenticated, versioned interface. Identify the exact review, retry interrupted writes without duplicates and reject stale actions. | 05, 06 | [06](06-api.md) |
| R-11 | Review from a mobile app, including draft and history, figures, inline conversations, owner resolution and recovery after losing connectivity. | 06 | [07](07-ios.md) |
| R-12 | Every plan change gets a [direct chat link](#open-the-change-from-chat). Preserve the target across publication, private browsing and the registered iOS URL scheme. Provide a usable fallback. | 02, 03, 05, 06 | [01](01-reader.md), [02](02-history.md), [04](04-review.md), [05](05-tailscale.md), [06](06-api.md), [07](07-ios.md) |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | Keep 01–04 local. From 05 allow optional private access via Tailscale Serve. No public hosting, Funnel, LAN listener, general account system or multi-user editing. | The owner chose a private route to the existing Mac. |
| X-02 | No browser prose editor, automatic agent run, commit or push on comment, or GitHub thread synchronization. | The owner chose an explicit batch and separate reviews. |
| X-03 | Avoid executing plan code, storing discussion only in browser state, or relying on retained PR commits to recover versions. | A page can contain untrusted text. The durable record must travel with Git. |
| X-04 | No separate cloud copy of pending review, mobile Git credentials or remote agent execution. | The Mac mini already holds the working files and runs the requested batches. |

## Research and evidence

At `7264ab46a`, [Plans](../README.md) already has stable paths, decision records and a [question lifecycle](../AGENTS.md#questions). The [revision procedure](../../.agents/skills/planning/references/revise-plan.md) updates affected decisions together. The [GitHub procedure](../../.agents/skills/planning/references/github-review.md) runs on request. Keep both. A thread can prompt a question, and closing that question does not resolve the thread.

The [installer trial](../2026-11-21-installer-snapshot-fixture/README.md) already explains an experiment with Mermaid and measurements. The [selection study](../2026-11-21-affected-test-selection/README.md) includes separate evidence. These make better compatibility checks than assuming every old plan follows the latest template.

The [prototype launcher](../../Tools/README.md#browser-prototypes) runs a chosen Astro project and can expose it to the LAN. A reader must treat the selected series as data. Reuse the [web workspace](../../package.json) and [browser test pattern](../../Shared/Flyover/Web/playwright.config.ts) with a small dedicated loopback command. Follow the [tool contract](../../Tools/AGENTS.md) and extend [CI selection](../../Tools/ci_changes.py) before consuming plan Markdown.

[Merge validation](../../Tools/ci_merge_validation.py) already accounts for disappearing PR commits. Commit lookup alone loses the review sequence after squash. Full copies of every file obscure the diff. The proposal stores only changed files with an inventory per named revision. Measure the extra diff in 02. Avoid a patch chain that would need an unchanged draft or replay to read a single page.

### Where the mobile boundary belongs

[Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) can proxy HTTPS to a local service under tailnet access rules. Its identity headers depend on the originating device and the trustworthiness of the proxy path. These are documented capabilities checked December 6, 2026. The Mac mini’s actual configuration remains to be verified in 05.

Reuse the reader’s document map, stable relative IDs and conditional writes across clients. Keep checkout paths, hostnames and credentials in local configuration. The Mac remains the authority for unpublished files. A public deployment would also need to coordinate drafts and permissions across machines. That problem falls outside the selected private deployment.

### Ordering and recovery

No existing repository TLA+ specification covers plan review. Start with one cooperating writer at a time per series, short operations and explicit stale-input checks. Keep every acknowledged reply exactly once across retries. Tie clearance to the inputs actually checked. Test pauses at the write, retry and final check in [03](03-discussion.md) and [04](04-review.md). A remote GitHub change can still arrive after a check. Record the checked head and time. Reassess [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) if independent writers or asynchronous publication make ordering a design choice.

## Questions and resolutions

The owner answered the original two rounds on 2026-12-06. All six answers were integrated and checked against the linked deliverables that day. None remains blocking.

| ID | Closed decision and source | Where it matters |
| --- | --- | --- |
| Q-01 | First reply chose an explicit request to review a batch. | [04](04-review.md), R-07 |
| Q-02 | First reply reserved resolution for the owner. Block sign-off and completion, allow independent work. | [03](03-discussion.md), [04](04-review.md), R-08 |
| Q-03 | First reply chose named revisions with explanations plus the live draft. | [02](02-history.md), R-03–04 |
| Q-04 | Second reply made local review primary. Check GitHub separately before sign-off. | [04](04-review.md), R-08 |
| Q-05 | Second reply chose comments on text and figures. The agent edits Markdown and names revisions. | [01](01-reader.md) through [04](04-review.md), X-02 |
| Q-06 | Second reply chose immediate file saves and a later requested commit and push. | [03](03-discussion.md), [04](04-review.md), R-06–07 |

The owner subsequently selected Tailscale and requested later outlines for remote access and a mobile app. This narrows X-01 to permit private access starting in 05. Q-01–06 remain closed. The same publication and resolution rules apply on every device.

### Later decisions

All three questions were deferred on December 6, 2026 because their answers depend on the local workflow. They leave 01–04 unblocked. Resolve them at the indicated refinement points before declaring the affected work ready.

| ID | Status and decision | Evidence, impact and next action |
| --- | --- | --- |
| Q-07 | Deferred · How will the owner authorize and revoke a browser or app session? | Blocks [05](05-tailscale.md) and clients. After 04, inspect the local session, Serve configuration and device identities. Choose and test a revocable owner check. |
| Q-08 | Deferred · Should the private address open one selected review or a list across worktrees? | Blocks the routing choice in [05](05-tailscale.md) and discovery in [06](06-api.md). After 04, check simultaneous review use with the owner and test retirement of a checkout. |
| Q-09 | Deferred · Which devices, reading interactions and install route should the first app cover? | Blocks finalizing [06](06-api.md) and refining [07](07-ios.md). After mobile Safari use in 05, confirm priorities and private installation with the owner. Start evaluation on iPhone. |

## Change log

- **2026-12-06 · Initial proposal.** The owner's request adds visual reading, inline review, explained history and a completion gate to the planning skill. Discovery narrowed the first delivery to a local reader with owner resolution and requested batches. The proposed series-wide revisions preserve links across numbered plans. The original request and both answer rounds are summarized above. Storage layout, command names, order and sketch are design proposals.
- **2026-12-06 · Private review from other devices.** The owner already has an always-on Mac mini and Tailscale. Added 05–07 so the browser can reach the original checkout first, then a stable API can support an installed client. Revised X-01 and added X-04 to keep the public network and a second writable store out of scope. The phase split and iPhone-first design are proposals.
- **2026-12-06 · Open the change from chat.** The owner requested a link whenever an agent changes a plan and iOS registration to open that review. Added R-12 across handoff, navigation and app delivery. The owner explicitly chose to keep both changes in this plan for later implementation. The example scheme and link labels are proposals.

## Planning checkpoint

- **Operation** · Create and revise a plan only, requested December 6, 2026. [STU-368](https://linear.app/kve/issue/STU-368) tracks implementation and links here. The issue stays open.
- **Stage** · Revised [PR #665](https://github.com/kyleve/Stuff/pull/665) for the December 6 request to link each changed plan in chat and open the review in the iOS app. Both changes await future implementation. Revisit [Q-07–09](#later-decisions) when the local workflow exists.
- **Next** · Await a separate execution request before starting [01](01-reader.md#resume-point). No implementation has begun.

## Plan review

In the initial December 6, 2026 review we traced the four stories, eight requirements, exclusions and six decisions across the series at `7264ab46a`. We checked the ordered dependencies, local links and heading targets, rendered both illustrations and reviewed 01 and 02 for execution. Both are ready in sequence. The later outlines need the reader and history evidence described in their refinement sections.

Independent review found that a clean clone can miss local comments and that edited digests can conceal rewritten history. The plan now requires a checkout handoff and comparison with a prior tree. We also clarified retry identity, dependency installation order and the Node-only browser job.

For the December 6 extension from `a212b0872`, we checked the new stories, requirements, exclusions and dependencies against 01–04. Independent review led to explicit checks for certificate disclosure, isolation from other services and retention of private phone data. We inspected the new diagram and checked links across the expanded series. The planning horizon is unchanged. Phases 03–07 remain outlines.

For the December 6 chat-link revision from `82842e890`, we traced R-12 from the first local handoff through app routing. Independent review identified short-lived local links and stale drafts. We added restart recovery, source fallbacks and a draft digest that survives pairing. The two illustrative URLs select the same page, comparison and thread. Actual chat handling, app registration and device behavior remain untested. Phases 01 and 02 remain ready in sequence.

Repository sources establish the current constraints. Package selection, browser behavior, diff size and recovery remain implementation checks. The drawings and example diff are illustrative. No server, planning rule or CI behavior changes in this proposal.
