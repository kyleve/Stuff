# Mr Review roadmap

On December 6, 2026 the owner selected [incremental review](04d-incremental-review.md) and then moved the [review inbox and home screen](04e-inbox.md) into v1. Six other review ideas remain here. The [v1 sync decision](README.md#sync-decision) also leaves remote push notifications for later. They add no dependencies, deadlines or sign-off conditions to the [current plan](README.md#execution-order). The related work lives in [STU-368 for plans](https://linear.app/kve/issue/STU-368) and [STU-369 for PRs](https://linear.app/kve/issue/STU-369). Use [Linear](../../BACKLOG.md) to select and track any future work.

Two visualization projects are already in the [post-v1 sequence](README.md#visualizations-after-v1). [08](08-visualizations.md) covers built-in views of files and folders, starting with TLA+ and PlusCal. [09](09-custom-visualizations.md) lets authors attach their own HTML and JavaScript. The richer screenshot tools below could reuse that framework and remain a separate idea.

## Notify a closed app

After trying private sync on real devices, measure how often an important reply waits until the next foreground refresh. If the delay matters, consider having the Mac mini send an opaque alert through Apple Push Notification service (APNs). Fetch private details over the existing authenticated connection. This would keep the review API private.

Check signing, token rotation, permission, revocation and what metadata leaves the Mac. Apple describes [background delivery as best effort](https://developer.apple.com/documentation/usernotifications/pushing-background-updates-to-your-app). Retain [REST recovery](SYNC.md) for missed alerts. V1 already includes live updates while connected, native alerts for observed changes and scheduled local reminders.

## Verify a fix from the conversation

Imagine asking what happens when a download fails. The agent replies that the old guide now stays available. Beside that reply, open the revised paragraph, the exact change in the downloader and the test result for an interrupted download. See which revision the test ran against and whether the code has changed since.

The [planned reply](04-review.md) already links back to the discussion and revision. A future view could collect just the evidence for each answer and step through fixes one by one. The reviewer could reply, resolve the thread where it lives or move on. A passing test would leave the decision with the reviewer.

## Follow a requirement into the code

From a requirement in the plan, jump to the decisions, edits, tests, screenshots and discussions that explain how the PR meets it. From a changed line, go back to the requirement. A single requirement might span several PRs.

For example, the download tests might cover interruption but say nothing about cancellation. Show that gap. An agent could flag missing or stale evidence, changes outside the agreed scope and possible contradictions with earlier decisions. Keep each finding inspectable. A missing link alone cannot establish that a behavior is missing. [OpenSpec verification](https://github.com/Fission-AI/OpenSpec/blob/main/docs/commands.md) explores similar questions.

## Inspect visual changes

The [PR reader](04a-pr-reader.md) already pairs images at the same scale. The [calendar example](../2026-11-17-snapshot-reviewability/README.md) shows why a reviewer might still need help finding three dots in a full year.

- Swipe between captures, overlay them or highlight changed pixels. Zoom both images together and jump between changed regions.
- Draw a rectangle around a problem and discuss that region at the captured revision.
- View light, dark, accessibility and device variants together. Jump to the producing test and relevant source.
- Flag an unusual difference on a folded row, such as **Only AX5 changed**. Reserve that claim for cases where the other variants could be checked. Keep the reviewer's folding preference and original file order.

[GitHub image comparisons](https://docs.github.com/en/repositories/working-with-files/using-files/working-with-non-code-files) and [Chromatic's Diff Inspector](https://docs.chromatic.com/docs/diff-inspector/) illustrate ways to inspect small differences.

## Make decisions inside a plan

The [discussion workflow](03-discussion.md) already supports questions and requested edits. A few more interactions could keep the reasoning beside the plan.

| When reviewing | Possible interaction |
| --- | --- |
| I know the exact wording | Suggest a replacement, preview it in context and queue it for the agent's next batch. |
| The agent needs a choice | Compare options and tradeoffs inline. Pick one or write another answer. Follow the decision to the resulting revision. |
| A question spans several places | Link one discussion to multiple passages, figures or files. |
| I want to know why we chose this | Browse a decision history with rejected alternatives, reasoning and links to later decisions that superseded earlier ones. |
| The idea belongs in another project or release | Explicitly create or link a Linear follow-up and return to the original thread to decide whether to resolve it. |

[Google Docs suggestions](https://support.google.com/docs/answer/6033474) and [Confluence decision reports](https://support.atlassian.com/confluence-cloud/docs/insert-the-decision-report-macro/) illustrate the editing and history interactions. The agent could continue to own Markdown edits throughout.

## Navigate large diffs and try rules

Hide formatting-only edits on demand. Recognize moved code and show edits within the move. Leave a route to the complete patch when either interpretation is uncertain. Follow symbols and references, inspect CI failures beside affected lines, bookmark arbitrary locations and step between PRs in a stack. Offer Mac keyboard shortcuts for frequent review actions.

The [rules plan](04b-diff-rules.md) already explains which rule won and previews proposed settings. A playground could start with a selected edit, help write a rule and measure its effect across the current PR or a sample of historical reviews before anyone commits it.

## Combine review filters

The current plan covers focus areas, criticality and returning to unfinished or changed material. A future reader could combine these with other ways of looking at the same review.

| Filter | What it would show |
| --- | --- |
| Since my last review | Changes relative to each item's last review |
| Addressed feedback | Edits linked to my comments |
| Critical only | Changes marked critical by the effective rules |
| Visual changes | Snapshots, screenshots and other rendered artifacts |
| Requirement | Material linked to a selected requirement |
| Outstanding decisions | Questions still awaiting my input |
| Unreviewed | Material I have yet to inspect, with deliberate skips distinguishable |

For example, combine **Visual changes** and **Since my last review** to inspect just the updated screenshots. Preserve document and diff order, show what the filters omit and keep a way back to the full review. Filters would leave approval, thread resolution and sign-off unchanged.
