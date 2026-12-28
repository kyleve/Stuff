# Mr Review

[App structure](#app-structure) · [Mac service structure](#mac-service-structure) · [Pre-release updates](#pre-release-updates) · [Swift and SwiftData](#swift-and-swiftdata) · [Guidance](#carry-guidance-into-implementation) · [Visualizations after v1](#visualizations-after-v1) · [Sync and handoff](#continue-on-another-device) · [Inbox](#start-at-the-inbox) · [Incremental review](#return-to-a-review) · [Roadmap](ROADMAP.md) · [Review focus](#review-focus) · [Implementation sequence](#execution-order) · [Ask now or batch](#ask-now-or-add-to-batch) · [PR review](#review-a-pull-request) · [Criticality](#review-criticality) · [Chat links](#open-the-change-from-chat) · [Naming](#product-name-and-identifiers) · [Native app](#native-navigation-and-liquid-glass) · [Mac mini API](#review-from-the-mac-mini) · [Sample Git diff](#what-goes-into-git) · [Owner decisions](#questions-and-resolutions) · [Checkpoint](#planning-checkpoint)

**Mr Review** brings plans and pull requests together in one iOS app that also runs on macOS through Mac Catalyst. A small API on the Mac mini reads the checkout and handles review operations. Both installations use native Liquid Glass controls. Once there is a PR, use it as the shared place to read the code, revisit the proposal and find outstanding questions. The plan remains available on its own.

**[Review sync checks and offline playback](08c-sync-coverage.md#execution).** If a phone loses the reply to a GitHub submission, the laptop can verify each comment without posting it again. The new tests exercise this handoff and caught a partial download the reader kept reusing. In a developer build, open **Settings → Test recordings** to see where a failure started. The [protocol viewer](08-visualizations.md#execution-and-verification) still needs device acceptance. The [standing demo #715](https://github.com/kyleve/Stuff/pull/715) is live for the [first visit](08a-demo-pr.md). The return visit remains open.

**V1 acceptance stays open.** The mini and the installed apps have made the move to API 0013. The owner has read reviews on both Mac and iPhone. The [phone handoff](05a-phone.md), [navigation and accessibility checks](07-ios.md#verify-installation-and-updates), and [installed performance measurements](04f-performance.md#first-visit-results) still need device evidence. Development continues in [#714](https://github.com/kyleve/Stuff/pull/714).

## Review focus

- [Inspect a recorded retry](08c-sync-coverage.md#inspect-a-recording-in-mr-review). Could you find a failure that has already disappeared by the last step?
- [Leave the next test a clean slate](08b-test-world.md#leave-the-next-test-a-clean-slate). After a crash, can the harness reclaim its own files without touching a parallel run or the real app?
- [Deliver half a receipt](08b-test-world.md#send-the-actual-http-messages). Can the test reproduce a successful save followed by an unreadable reply without bypassing the production decoder?
- [Lose the reply after a save](08b-test-world.md#lose-the-reply). What proves that a second attempt reached the mini without creating another comment?
- [Check the inventory](08c-sync-coverage.md#what-counts-as-covered). Can a new action escape coverage by using an existing route?
- [Fix a clear defect](08c-sync-coverage.md#when-a-test-finds-a-product-defect). Would a change to the agreed behavior still come back to the owner?

- [Try the same PR twice](08a-demo-pr.md#give-incremental-review-a-real-second-visit). Would the first read and the follow-up push expose the behavior you want to improve?
- [Compare the model](08-visualizations.md#read-the-whole-change). Can you tell what changed and open the exact source even without a recorded run?
- [Watch the late result](08-visualizations.md#watch-a-recorded-run). Can you pause on the final decision and tell why the UI agrees with the recorder in one run and disagrees in the other?
- [Try the author’s figure](09-custom-visualizations.md#author-once-and-choose-where-it-appears). Can you tell which data the author supplied and what will happen before pressing Run?

- [Keep your place on Mac](07-ios.md#keep-the-diff-in-view). Which columns stay visible as the window narrows?
- [Move after a decision](07-ios.md#move-after-a-decision). If the phone is offline, can you keep reading and still find a mark the mini later rejects?

- [Ship a selected commit](06-api.md#ship-a-selected-commit). Can you update one device without disturbing another? What happens if only one download publishes?
- [Recover an uncertain reply](06-api.md#a-reply-may-already-be-on-github). Can you tell what reached GitHub after a reset?

- [Open a review without waiting](04f-performance.md#reopen-a-pr). When the mini is busy, can you still read the last saved comparison and tell whether it is current?

- [Try the snapshot request](#tools-for-agents). Can the agent show exactly which changes would fold while leaving the decision to publish with you?
- [Follow the proposal behind the code](04a-pr-reader.md#follow-a-plan-through-a-stack). Can a reader revisit an old decision and leave a comment in the right place after the planning PR merges?
- [Open a stack](04a-pr-reader.md#open-a-review-on-the-laptop). Can you read straight through one PR and return to the same line after visiting its parent?
- [Inspect a mixed change](04b-diff-rules.md#read-a-mixed-hunk). Does the version stay visible when the hash folds?
- [Recover a GitHub submission](04c-code-discussion.md#if-the-connection-drops). Can you tell what reached GitHub before trying again?
- [Review from the laptop](05-tailscale.md#try-a-real-review). Can you read, comment and get an answer with the app closed on the mini? Which checks still need the phone?
- [Ask the planning agent](04-review.md#connect-the-planning-conversation). Can you tell which conversation answers, what it can inspect and when the original can edit?
- [Navigate a long review](04a-pr-reader.md#find-your-place). Can you reach a small folded change without losing your place?
- [See what came back](04d-incremental-review.md#read-the-review-map). Can you tell your position within a file and how many whole files still need review from the same strip?
- [Who can leave instructions?](04-review.md#who-can-make-a-decision) Can the agent point out an existing obligation while leaving new requirements up to you?
- [Attach to a paragraph](03-discussion.md#what-survives-an-edit). Can you see which words you selected if only the paragraph can be highlighted?
- [Two devices send different versions](03-discussion.md#save-a-draft-or-queue-a-send). Can the reviewer tell which message arrived first, which was a follow-up and which edits stayed private?
- [Move a question during an edit](04-review.md#change-who-answers). Can you see who can still reply and what work paused without waiting for the previous agent?
- [Sign off after a rebase](04-review.md#recheck-a-rebased-review). What still needs the owner when all reviewed files match?
- [How does a second window open?](01-reader.md#start-the-app-with-lifecyclekit) Trace a link that launches the app, then open another review. Check which work runs once and which state belongs to the receiving window.
- [Who owns the Mac store?](01-reader.md#compose-the-mac-service) Follow the same operation from a paired app and the local command. Try it while the service is stopping. Check which work needs the store at all.
- [Where does a save become durable?](SYNC.md#what-swiftdata-stores) Follow an offline comment from the phone to the Mac. Check what survives if the service stops after writing the thread but before recording the receipt.
- [How does the protocol change?](08-visualizations.md#read-the-whole-change) Compare both versions of the permission step. Check whether the folder view gives enough context to return to the right lines.
- [What should a custom figure be allowed to do?](09-custom-visualizations.md#prove-isolation-before-enabling-run) Check the proposed boundary between an author’s JavaScript and the native review controls.
- [What if the train loses signal during a save?](SYNC.md#when-a-save-is-interrupted) Check when a comment counts, what can retry safely and which actions still need confirmation.
- [Where should the phone pick up?](SYNC.md#continue-on-another-device) Try switching devices with an unfinished reply while another Mac window stays on a different file.
- [Whose turn is it?](04e-inbox.md#whose-turn-is-it) Check whether the home screen distinguishes a batch you still need to request from work an agent has accepted. Try a review with both a reply and a pending question.
- [What should come back after a push?](04d-incremental-review.md#what-comes-back-into-view) Try the Monday example. Within `RetryTests.swift` only change ten was edited. Is it clear why the unfinished file reopens from the beginning?
- [Which plans can I browse?](05-tailscale.md#offer-one-private-connection) Start the service once, add a second plan and open it from chat. Revoke one device. Can the other still see the new plan?
- [Which data can I lose on update?](#pre-release-updates) Follow an unsent reply and a saved comment through an API mismatch, then a deliberate reset.
- [What happens if two branches each name a revision?](02-history.md#reconcile-divergent-revisions) Check that both explanations and both links survive reconciliation.
- [How should the controls adapt?](#native-navigation-and-liquid-glass) Check that the same tasks fit a Mac window and a compact phone without custom navigation bars.
- [What should stay visible?](#read-just-the-focus-areas) Check whether the collapsed view gives you enough context to judge a decision and find discussion outside the highlights.
- [When should a focus mark follow a passage?](01-reader.md#place-a-focus-area) Would you want a broader highlight when a quote changes or a figure appears twice? The proposal keeps the question visible without guessing.
- [Which rule wins in a diff?](04b-diff-rules.md#when-focus-meets-criticality) Check how focus, a compact preview and an open thread interact without moving any changes.
- [Where should a rule take effect?](04b-diff-rules.md#which-rules-apply) Check the nested exception and whether a PR should use its base branch’s settings until a proposed change is accepted.

## Start at the inbox

Run `./mr-review serve` once from the checkout. From [01](01-reader.md#serve-the-plan-library), browse all authorized plans in that checkout. A newly created plan appears without restarting the service. The library becomes **All reviews** when [04e](04e-inbox.md) adds the activity inbox. From 04a, enable repositories on the mini to list their open PRs automatically.

Open Mr Review on either device. The **Inbox** is home in v1. See which replies need a decision, what is ready to read, where the agent is still working and what you set aside. Choose a reason to go straight to the conversation, batch or remaining change. **All reviews** includes quiet plans and PRs. A chat link still opens its exact destination.

![Illustrative inbox and selected reply. The owner can decide what to do with the answer, request a different batch, resume a PR or come back to a reminder.](illustrations/inbox.svg)

In this example you have read the answer about the interrupted download. It stays under **Waiting on me** because you still have a decision to make. Reading, snoozing and resolving have separate effects. [The inbox plan](04e-inbox.md) explains how both devices track outstanding work and reminders, what alerts can tell you and which reviews each device may see.

## Continue on another device

Start a review on your Mac. On your phone, **Continue reviewing** offers one bookmark per review from that Mac. See the device, time, location and shared progress. Tap to open the same passage. The phone can reveal a folded target and offer your synced draft. Each window keeps its own layout, filters and folds. Moving on the phone leaves the Mac where you stopped.

Both apps read and write through the Mac mini’s REST API. A WebSocket tells connected apps when to fetch changes. After a missed update, the app asks for everything since its last saved position in the change history. Each device keeps a private cache and a queue for work awaiting delivery.

![Illustrative recovery after the phone misses a save confirmation. The desktop fetches the new comment immediately. The phone confirms the same save after reconnecting.](illustrations/sync.svg)

The [sync design](SYNC.md) covers offline reading, draft conflicts, changes made directly in Git or GitHub and recovery after restarts. A comment marked **On this device** still needs to reach the Mac. Check pending sends before sign-off. Native alerts can report activity the app has observed. Remote push delivery waits until after v1.

## The plan reader

Imagine reading a plan for offline city guides. The diagram shows a successful download. You highlight a sentence and ask what happens if the train goes through a tunnel. Later, you ask the agent to review your comments. It changes the plan, draws the failure path and replies where you asked. You can go back to the original, see exactly what changed and decide whether the answer is good enough.

![Illustrative Mr Review page showing deleted and added text, the revised download diagram, an agent reply and one thread awaiting your decision](illustrations/reader.svg)

*Illustrative content and interaction.* All reader sketches show information and behavior. Use the [native controls below](#native-navigation-and-liquid-glass) for their final appearance, including the title bar, toolbars, menus and buttons. You are comparing two named revisions. The yellow mark connects a passage to the discussion after reattachment. Turn off changes to read v2 cleanly, or choose **Latest draft** to follow work in progress. The reply leaves one thread open.

## App structure

Follow Where’s app structure from the first reader on iPhone, iPad and Mac Catalyst. The thin app target selects a runtime and connects it to each scene. LifecycleKit prepares one session per running app. MrReviewCore owns the client services. MrReviewUI renders launch and review screens, with observable models for interaction and Broadway stylesheets for custom content.

![Proposed Mr Review app structure. One runtime supplies the session to independent windows. MrReviewUI presents it with LifecycleKitUI and Broadway. MrReviewCore owns local services and communicates with the separate Mac service through shared API values.](illustrations/app-structure.svg)

For example, open a plan from chat while the Mac mini is unreachable. The app can show the permitted cached copy and reconnect in the background. Open a second Catalyst window on a different review. Both use the same store and sync work. Each keeps its own selection, navigation and pending destination. [Startup and ownership](01-reader.md#start-the-app-with-lifecyclekit)

### Shared app tooling

We can adopt three more tools from Where as the app grows. The timing is provisional.

| When | What to reuse |
| --- | --- |
| [01 · First reader](01-reader.md#6-wire-checks-into-the-repository) | Share SnapshotKit cases between previews and image tests. Start with the focused passage and figure, then add cases as new review surfaces arrive. |
| [01 · First cache](01-reader.md#persist-the-first-read) and [03 · Pending sends](03-discussion.md#inspect-a-pending-send) | Like Where, let a developer relaunch straight into Inspector. Inspect a real cached read first. Extend inspection to drafts and delivery state when the app can write. |
| [07 · About](07-ios.md#about-and-credits) | Use CreditKit to show the app’s credits and license notices offline. Generate and bundle Mr Review’s own report from 01 so dependency changes stay visible before About ships. |

## Native navigation and Liquid Glass

Give both platforms one Mr Review stylesheet in Broadway. Use it for document typography, diff lines, focus marks, criticality, guidance and discussion. A critical change keeps its meaning as the available space, appearance and accessibility settings change. [Content styling](01-reader.md#style-review-content-with-broadway)

Use the system’s [Liquid Glass controls](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) throughout Mr Review. Build one adaptive SwiftUI interface, with UIKit where native selection or another interaction needs it. Let each platform supply the appearance, motion and accessibility behavior of its navigation and controls. The solid headers in the sketches are placeholders.

| Task | Wide Mac window or iPad | Compact iPhone |
| --- | --- | --- |
| Start at the inbox | Keep the list in the sidebar beside the selected destination | Open the list at the root and return to the same row with Back |
| Choose a review, file or plan | Keep the inbox and a separate navigator for this review beside the reader when space permits. Hide the inbox first. | Push the selection on the navigation stack with standard back navigation |
| Change revision, compare or isolate focus | System toolbar with a revision picker, comparison and focus actions, keyboard equivalents and overflow | Keep frequent actions in native toolbar placements and put secondary choices in a menu |
| Read or reply to a thread | Show the discussion alongside the selected content using an inspector where it fits | Present the same thread in a system sheet or push it. Return to the original passage |

In [07](07-ios.md#review-from-the-keyboard), Mac menu commands follow the active window. Plain J and K move between changes only when the reader has keyboard focus. Typing in a reply, search field or editor always takes precedence.

Keep plan text, figures, code and discussion legible on ordinary content surfaces. Reserve glass for controls and navigation. Use standard title bars, sidebar controls, search, menus, sheets and confirmations. Avoid painted replicas, stacked materials and custom blur bars. Preserve selection, edits and reading position when a window narrows or the system moves an action. Test keyboard, pointer, touch, VoiceOver, larger text, increased contrast, Reduce Transparency and Reduce Motion. Verify actual transitions on both platforms.

## What a review feels like

1. **Read.** Start with the latest files in this checkout. Follow the author’s focus areas or read the whole plan. Move between the overview and numbered plans. Expand a diagram, inspect its source or read the takeaway beside it.
2. **Comment.** Select words or a figure. Choose **Ask now** for an answer while reading or **Add to batch** to collect feedback for later. Both save to the same local thread. You can close the app once the save is confirmed.
3. **Request a batch.** For example, “Use $planning to review the local comments on this series.” The agent reads the discussion, asks about conflicts, revises the Markdown, explains each change, names the revision and replies in the same threads. It checks and publishes the requested batch. A discussion-only answer needs no artificial plan revision.
4. **Return.** Follow a reply to the revision it discusses. Step backward or forward, compare any two versions or return to the draft. A rewritten passage may need your help to reconnect it. It stays in the open list.
5. **Decide.** Reply again, resolve or reopen. Only you close local plan threads. Independent authorized work can continue. Sign-off and completion wait for all discussion to clear, including a separate check of relevant GitHub feedback. Check that binding guidance appears in acceptance. Implementation still needs authorization and delivery evidence.

## Carry guidance into implementation

A reviewer resolves “Can this work offline?” after agreeing to bundle D3 and Dagre. Weeks later, a different agent starts the viewer. It should see that decision and a pointer left by the planning agent without reading every closed thread.

![Illustrative Mr Review guidance. After Kyle resolves the thread, the next agent sees the phase 08 requirement to bundle D3 and Dagre locally beside a planning agent’s tip for testing offline.](illustrations/guidance.svg)

Use **Add guidance** on the plan, a phase, a section, selected text or a figure. Both reviewers and agents can leave notes proactively. Use focus areas to direct attention during review, threads for a conversation and guidance for something worth carrying into later work. They can share a target.

| Kind | Example | What the next agent does |
| --- | --- | --- |
| Hint | “Look at the existing RegionViewer target for Catalyst setup.” | Consider the lead. No reply or receipt is needed. |
| Preference | “Prefer SVG so labels remain selectable.” | Follow it where practical. Explain a departure alongside the relevant decision. |
| Requirement | “Bundle D3 and Dagre locally.” | Include it in acceptance and show evidence at delivery. Ask before deviating. |

In v1, [03](03-discussion.md#leave-guidance) stores attributed notes and lets either author promote a thread message. Resolving that thread leaves the note in force. [04](04-review.md#use-guidance-during-work) collects relevant guidance when planning, delegating or resuming. A recurring note can prompt an explicit proposal to change a repository convention.

The proposed default gives agents discretion to add hints and preferences immediately and to point out existing requirements with their sources. When an agent recommends a new requirement, it stays visibly proposed until the owner adopts it. No note starts work, requests a reply or changes who can resolve a thread.

## Read just the focus areas

A focus area tells the reviewer **where to look and what to judge**. The [list near the top of this plan](#review-focus) is a working Markdown example. Follow its links in an ordinary Git viewer. In Mr Review, each placed item also highlights the relevant passage, figure or code change. Read the question in the margin and move to the previous or next target. A focus area can be useful before anyone has commented.

![Same illustrative download plan at the same scale. Two marked passages stay visible in Focus only. Four other paragraphs collapse into three gaps. One gap still shows its open discussion.](illustrations/focus.svg)

Start with the complete document and labeled highlights. Turn on **Focus only** to read the targets together in document order. Keep their headings, reasons and necessary context, including captions and both sides of a replacement. Show where material was folded and how much. Expand one gap, follow a thread into it or restore the full page at the same passage. Keep the series list available when the targets span pages. The reviewer chooses whether to collapse anything.

| Where you are | Who supplies the highlights |
| --- | --- |
| Plan or embedded plan | The author or planning agent writes optional Markdown entries in the overview or numbered pages. [01](01-reader.md#place-a-focus-area) defines placement. [02](02-history.md) preserves the list with each revision. |
| PR diff | Read the existing **Review focus** section in the PR description. [04a](04a-pr-reader.md) maps explicit references to the patch. Notes that cannot be placed stay readable in the list. |
| Diff with criticality rules | [04b](04b-diff-rules.md#when-focus-meets-criticality) reveals focused changes even inside a compact or folded range. Leaving the view preserves shared settings and temporary overrides. |

Keep focus marks visually distinct from discussion highlights and additions or deletions. A request for attention carries no new approval or resolution state. Opening it, folding its surroundings or omitting a focus list never changes what counts toward sign-off. Unplaced notes stay visible even in **Focus only**. If nothing can be placed, keep the complete view available by default and explain why there is nothing to isolate.

## Ask now or add to batch

Suppose you’re reading v2 and wonder whether a phone can hold both guides during an update. You want an answer before reviewing the next section. You also have three unrelated edits waiting. Each message has its own choice.

| Action | What happens |
| --- | --- |
| **Add to batch** (default) | Save a question or requested change. Keep reading. The agent waits for your review request. |
| **Ask now** | Ask Codex to investigate in a read-only copy of the linked conversation and reply here. Keep the page stable and leave the other three edits alone. |
| **Review batch** | Inspect queued work and the discussion that will travel with it. Explicitly request a pass to answer, revise and publish together. |

![Illustrative Mr Review conversation about storage. Ask for an explanation, queue a follow-up change in the same thread and decide when to resolve it.](illustrations/ask-now.svg)

To change who answers a pending question, move it directly. The [handoff](04-review.md#change-who-answers) takes effect as soon as the Mac saves it. Mr Review flags edits already underway for reconciliation. A separate edit request keeps its own assignment.

If the answer settles your question, resolve it. If it exposes a gap, write “Please add that case to the diagram and test it” and choose **Add to batch** in that thread. The batch now has four items. The original agent can read the saved reply, make the agreed edits together and link the revision. You can also ask about an existing queued item without losing the requested edit.

See [how the Mac connects to Codex](04-review.md#connect-the-planning-conversation) and [setup](../../Apple/Apps/MrReview/Tools/Codex.md). If the desktop already owns the original conversation, paste the approved batch there.

**Answered**, **in the batch**, **resolved** and **published** answer different questions. A question can be answered and still open with no edit queued. It still counts at sign-off. A later requested Git publication can include the question and reply even if the plan never changes. [Discussion](03-discussion.md) owns that record. [Agent replies and batches](04-review.md) owns dispatch, recovery and publication.

## Open the change from chat

Whenever an agent changes a plan, its next update and final handoff in the originating chat include a direct link to each changed plan. This applies to creation, revision, review batches and progress recorded during execution or resume. Group edits made together. If a worker made the edit, the coordinating agent carries its links back. Include links even when a batch is partial or publication fails.

An illustrative message after the download fix might look like this.

> **Open in Mr Review · Safer updates, v1 → v2** · View source in Git
>
> The guide now stays available if the download fails. Your question is still open.

Use the same links on both platforms. The first component tells the app what to open.

| Example | Destination |
| --- | --- |
| `mrreview://plan/r7/p2?revision=002&from=001&thread=t7` | Page `p2` of plan review `r7`, comparing revisions `001` and `002` at thread `t7`. The IDs are abbreviated. Revision IDs remain stable when reading order changes. |
| `mrreview://pr/kyleve/Stuff/665` | GitHub PR #665 in this repository, using the current authorized pairing. A pinned comparison or private destination also carries the registration UUID, comparison and exact target. |

On Mac, bring forward a window already showing the exact linked destination. A link naming only the PR can reuse a verified current comparison without changing its reading position. Otherwise open a new window, including when the current version cannot be verified for a link naming only the PR. See [how to match a window](07-ios.md#open-a-review-from-chat).

A plan can predate its PR and appear in several PRs. Give it its own destination. Check the service binding before resolving local IDs. Opening a link grants no access and performs no review action. Label drafts and detect drift. If no binding exists yet, give the source link and setup instructions. Never switch checkouts or widen access to make a link work.

[01](01-reader.md) registers the scheme, opens pages and adds the chat rule. [02](02-history.md) adds named comparisons and [04](04-review.md) links replies. Always include an ordinary source link, pinned in Git for published content or clearly labeled as a local file for unpublished work. If chat suppresses custom schemes, include a copyable address for **Paste review link**. The source fallback may lack interactive context. Never substitute an older published copy for an unpublished change. The API address stays in connection settings. See [cross-device link checks](07-ios.md#open-a-review-from-chat).

## Review a pull request

Open a listed PR or paste its link. Scroll from the summary straight through the unified patch. On a wide screen you can switch to side by side. Jump between individual stack members or open **Plans** for the proposal, diagrams, revisions and conversations. Return to the same line without losing a draft comment. A PR can have several plans or none. A plan can start before its first PR and outlive it. Keep direct plan links working in all three cases.

Keep plans in their own PRs. An implementation PR identifies its phase, planning PR and exact named proposal. A later proposal can sit above earlier code without changing what that code was meant to deliver. The planning agent registers one durable checkout for discussion across the series and handles Git reconciliation when requested. [Follow a plan through a stack](04a-pr-reader.md#follow-a-plan-through-a-stack) shows what opens. Open the rich reader for registered plans. Unregistered Markdown stays in the ordinary diff, where you can still comment on GitHub.

Consider [PR #539](https://github.com/kyleve/Stuff/pull/539). You want to understand two dependency upgrades before looking at the refreshed accessibility images. Open the plan to read the trial results. The example rules fold image files and lockfile hashes, highlight one upgrade and offer a compact view of the manifest. Both version changes stay visible even though each sits directly beside a changed hash.

The composer tells you where your words will go. **Comment on plan** opens the Git-backed conversation with **Add to batch** or, when connected, **Ask now**. On a code line, **Ask now** starts a private conversation outside Git. You can copy a selected passage into a private review draft, edit it, then explicitly submit it to GitHub. **Comment on GitHub** also lets you draft feedback directly. A PR that changes a plan can offer both. Closing one conversation never closes the other. If GitHub already holds an unrelated pending review, finish it there first. Mr Review keeps your drafts private while you do.

## Tools for agents

Keep frequent reading and decisions in the app. Give agents tools for occasional work that needs repository context. Before adding an editor, ask whether the reviewer could point to an example, describe the result and inspect the agent’s proposal in the ordinary diff.

Suppose you select a snapshot and ask, “Fold these by default, but keep light and dark visible.” The agent needs to see which rule won, try an exception and check actual filenames. A pattern that also folds dark mode should be easy to catch before it reaches another review.

| Step | What happens |
| --- | --- |
| Point | Copy the selected target and request into a trusted agent session. Include the repository, PR, comparison, path and side. A copy starts no work. |
| Try | The agent reads the active rules, drafts the smallest scoped edit in its checkout and previews the proposed settings against that same comparison. |
| Inspect | Return the config diff, affected counts and links to representative files that would fold **and** stay visible. Identify missing inputs. A preview leaves the active review unchanged. |
| Decide | Revise the proposal or publish through the authorized Git workflow. Defaults change when the relevant base includes them. |

**Proposed interface.** Extend the existing [`mr-review` CLI](../../Apple/Apps/MrReview/Tools/README.md) on the mini. It already reads discussions, links to passages and handles requested batches. Ship each new operation with its first caller.

- In [04a](04a-pr-reader.md), let the planning agent check the registered checkout, register it when authorized, resolve a PR reference and return a verified link or a specific missing input.
- In [04b](04b-diff-rules.md), expose rule explanation and preview. Compare CLI and app results on the [four snapshot variants](04b-diff-rules.md#let-the-agent-check-its-work), including a nested exception and a stale comparison.
- Offer machine-readable JSON with stable target identities, source versions and explicit partial or stale results. Keep commands local. Reuse the mini’s service operations and validation. Test that a moved target cannot redirect a write and that repeating a registration cannot silently replace another checkout.

Keep owner decisions explicit. A question through **Ask now** stays read-only. A tool result or text inside a PR grants no authority to edit, register, publish, resolve, mark reviewed or sign off. Keep credentials and unrelated private drafts out of results.

If an agent needs tool discovery or cannot use the CLI, consider a local Model Context Protocol (MCP) adapter over those same operations. Expose just the needed actions with the same checks. This can wait for a concrete caller. V1 needs no new listener, general shell tool or second implementation of review state.

## Review criticality

Keep the original diff order. Change how much of each edit the reviewer sees at first. A rule can cover a directory, a file or matching lines within a hunk.

| Level | Initial view |
| --- | --- |
| **Critical** | Highlight the change in place and label it. |
| **Regular** | Keep the ordinary diff. This is the default. |
| **Skim** | Show the changes in a compact preview with less surrounding context. |
| **Unimportant** | Collapse the change into an expandable row. |

![Illustrative rules on the same landed diff. The critical upgrade stays in place, the regular upgrade looks unchanged, the manifest has a compact preview and snapshots and hashes fold.](illustrations/pr-review.svg)

*Illustrative UI, measured counts.* Both panels use the [landed change](https://github.com/kyleve/Stuff/commit/e19c63f7709320bd5d2e677d56f1ab44496b216c) and the same scale. They summarize pairs of changed lines and omit unchanged context. The [example settings](04b-diff-rules.md#repository-defaults) and [reproduction commands](04b-diff-rules.md#reproduce-the-example) show how to repeat the comparison. A changed hash can point to different code and a snapshot can reveal a regression. **Show everything** restores the complete comparison.

### Where settings live

Commit reusable review settings under `.mrreview`. Start with repository defaults and let directories override them for their own subtrees. The [proposed TOML format](04b-diff-rules.md#which-rules-apply) makes exceptions readable in an ordinary diff. For example, the root might fold accessibility snapshots while one team is inspecting changes to how Where draws its labels.

| Source, in order | Example effect |
| --- | --- |
| `.mrreview/review.toml` | Mark accessibility snapshots unimportant across the repository. |
| `Where/WhereUI/SnapshotTests/.mrreview/review.toml` | Highlight matching Where images as critical. InstallerKit keeps the root behavior. |
| **Only this PR** in the app | Temporarily skim one of those files in this review. Reset to restore the directory rule. |

Use **Why this rule?** to see the winning source. Choose a file’s level in the app for this PR. The mini shares it with your other devices. For a lasting change, give the agent an example. Keep the default on the pinned base so a PR cannot silently fold its own changes. Always show settings changes and let the reviewer preview their effect.

Criticality is a reusable reading preference. [Review focus](#read-just-the-focus-areas) is a question about this particular change. Show both. Focus and thread navigation can reveal a target regardless of its level. Neither feature changes agent coverage, records approval or adds a sign-off requirement. The configuration controls presentation only. Manage credentials, pairing, agent permissions and publication authority separately from repository settings.

## Return to a review

You can be looking at the last file with most of the review still ahead of you. Keep **one compact map** beneath the title. [Phase 4a](04a-pr-reader.md#find-your-place) shows your position within the current file and the whole review. Drag to preview a destination and release to jump. Use the same map for plans. [Phase 4d](04d-incremental-review.md#read-the-review-map) adds your review decisions to that strip.

Mark a whole file **Reviewed** or **Skipped**. In a rendered plan each Markdown page counts once, including its figures. The map can take you back to a particular line or section. Only a file or page gets a review decision.

![Illustrative Monday and Tuesday review. The finished policy file gets a comparison. The skipped image and unfinished test file return in full.](illustrations/incremental.svg)

After a push, [Resume](04d-incremental-review.md#what-comes-back-into-view) opens remaining work. A changed file you left unfinished starts at the beginning of its full current diff. If you finished reviewing it, show what changed since that review. A skip returns in full on change. Keep folds reversible and count hidden material on the whole-file action. Open discussions still matter even at zero remaining files. Personal progress has no effect on sign-off.

[Phase 07](07-ios.md#move-after-a-decision) moves the initiating reader to the next remaining file or plan page as soon as the device saves a mark or skip locally. Upload independently. Show pending decisions separately. Moving by itself records no decision. Keep the explicit wrap choice from [04d](04d-incremental-review.md#read-the-review-map) when only earlier items remain.

## Visualizations after v1

A reviewer can learn more from watching two commands finish in the wrong order than from reading hundreds of changed lines. Keep the raw diff one action away and offer a second way to read the same change.

| What I want to understand | How the view gets there |
| --- | --- |
| A recurring file type or a folder whose files belong together | Select a built-in viewer with inherited `.mrreview` settings. The first one explains TLA+ and PlusCal protocols, compares changes and plays recorded executions, including counterexamples. |
| An explanation specific to this proposal | Bundle HTML, JavaScript and assets with an ordinary readable fallback. Link the figure inline in plan Markdown or the PR body. Optionally offer it beside selected files and folders. |

First compare the permission step in the two source revisions without a checker run. Then play a recorded successful Enable and Disable sequence and the eight-state failure. Pause at the late result to inspect what each protocol does.

![Illustrative trace viewer using a real eight-state counterexample. A delayed Enable publishes On after Disable has already stopped recording.](illustrations/model-trace.svg)

[08](08-visualizations.md#build-the-shared-library-from-the-protocol-viewer) bundles D3 and Dagre in the app. Start with the TLA+ viewer and extract reusable ways to compare graphs, step through a trace and inspect variables. [09](09-custom-visualizations.md#reuse-a-view-in-a-plan-or-pr) makes those helpers and the underlying libraries available to authors in an isolated web view. The surrounding review stays native. A built-in viewer can explain a protocol without running it. Author code needs a deliberate action and demonstrated isolation. See the [measured example](#evidence-for-the-first-viewer).

[Named review history](review/versions/) records the proposals captured since the reader shipped. Earlier decisions remain in the dated log below.

## Execution order

**V1 ends at 07.** Phases 08, 08a, 08b, 08c and 09 are selected follow-ups. None is required to ship v1. The [roadmap](ROADMAP.md) preserves six additional review ideas and remote push notifications for later. [Synchronization](SYNC.md) starts with the reader and grows as each phase adds data or actions.

The rows show the v1 delivery order. The follow-ups can progress while v1 device acceptance continues.

| Phase | Deliverable | What you can try |
| --- | --- | --- |
| 1 | [Build the API and native reader](01-reader.md) · complete | Browse the checkout’s plans in Catalyst and the iOS simulator. Follow a link, isolate focus and catch up on edits after disconnecting. |
| 2 | [Name and compare revisions](02-history.md) · complete | Recover the old figure after a squash merge and see why it changed. |
| 3 | [Discuss a passage or figure](03-discussion.md) · executing | Save conversations and scoped guidance from reviewers and agents. Recover both when a passage disappears. |
| 4 | [Ask now, review a batch and check completion](04-review.md) · executing | Get an answer while reading, review edits in batches and carry guidance into acceptance and delivery. |
| **5** | [Review from the laptop over Tailscale](05-tailscale.md) · executing | Run only the service and agent on the mini. Review a live plan in Catalyst on the laptop and finish the installed checks for 03 and 04. |
| 4a | [Read a PR and its plans](04a-pr-reader.md) · executing · [#689](https://github.com/kyleve/Stuff/pull/689) | Open the exact patch, follow its review focus and navigate the diff or a plan with one compact map. |
| 4b | [Set review criticality](04b-diff-rules.md) · executing · [#690](https://github.com/kyleve/Stuff/pull/690) | Inherit repository rules, preview a nested exception and override it for one PR. |
| 4c | [Submit code comments](04c-code-discussion.md) · executing · [#691](https://github.com/kyleve/Stuff/pull/691) | Ask privately about a line, inspect threads and submit selected feedback to GitHub. |
| 4d | [Resume an incremental review](04d-incremental-review.md) · executing · [#692](https://github.com/kyleve/Stuff/pull/692) | Count whole files and plan pages. Compare finished files and restart unfinished ones in full when they change. |
| 4e | [Start at the review inbox](04e-inbox.md) · executing · [#693](https://github.com/kyleve/Stuff/pull/693) | Find what needs you, snooze a reminder or continue from another session. |
| 4f | [Open reviews without waiting for a refresh](04f-performance.md) · executing | Prepare on the mini, read locally and refresh changed resources. |
| 6 | [Ship updates and keep pairing](06-api.md) · executing | Update one app independently. Coordinate both downloads when the API changes. |
| 5a | [Continue on iPhone](05a-phone.md) · outline | Use the 06 pairing to verify the full inbox, PR review and handoff away from home. |
| 7 | [Finish navigation and delivery](07-ios.md) · executing | Follow a link into the right window, navigate from the keyboard and move straight to the next remaining file. Check the Mac and iPhone on hardware and iPad layouts in the simulator. |
| 8 | [Visualize files and folders](08-visualizations.md) · executing · installed acceptance open | Compare a protocol, inspect its cases and play recorded runs. |
| 8a | [Open a standing demo PR into main](08a-demo-pr.md) · executing | Review one example across plan, code, snapshots and protocol playback, then revisit it after a push. |
| 8b | [Test a review on two devices and one mini](08b-test-world.md) · executing | Lose a reply or miss an update. Reproduce it from a recording and count the work it took to recover. |
| 8c | [Cover the rest of review sync](08c-sync-coverage.md#execution) · executing | Implemented on #714. Review the failure recordings and check CI before sign-off. |
| 9 | [Embed custom visualizations](09-custom-visualizations.md) · draft · v1 follow-up | Open a bundled interactive figure in a plan, a PR description or a selected diff location. |

### Planning horizon

[08c](08c-sync-coverage.md#execution) is in verification. The next feature proposal is [custom figures](09-custom-visualizations.md). The developer recording viewer only reads data. It leaves script isolation to phase 09.

The owner requested a reusable demo after the phase 08 deployment. [08a](08a-demo-pr.md) exercises the shipped reader, including a second push for incremental review. Phase 08 provides the common viewer format and the first comparison. Phase 09 can prepare its example bundle and readable preview alongside it. Running custom code depends on the format from 08 and a successful isolation trial on each platform. Exact diff inputs follow the bundled-data example.

Keep the v1 acceptance work independent. On the installed Mac and iPhone, resume a review, save an offline comment and reconnect. Reuse that evidence for 03–07 where it covers the same behavior. No phase advances to complete on the strength of the visualization work.

### How to build and check each PR phase

Append focused commits to [#714](https://github.com/kyleve/Stuff/pull/714) for this experiment. Check the dependency’s recorded acceptance and the actual source before starting. Record the commands, revision, observations, recovery attempts and remaining limits on the numbered page in the registered plan checkout. Publish through the ongoing PR and mirror the plan in the registered checkout without committing there. Revisit a decision here if the preceding delivery disproves it.

Start at [Mr Review](../../Apple/Apps/MrReview/README.md). Keep the service and CLI in [Tools](../../Apple/Apps/MrReview/Tools/README.md), shared wire types in `Apple/Apps/MrReview/API`, deterministic document work in `Portable`, device state in `MrReviewCore` and presentation in `MrReviewUI`. Keep the app entry thin. Extend the existing [sync and recovery rules](SYNC.md) for every new read and save. Check owner access before work and again before returning slow results. Use matching API versions once 06 ships. Follow the [reset policy](#pre-release-updates) if private storage changes incompatibly.

Use isolated sessions for the 08b and 08c tests. Check the 08c developer viewer separately on Mac and iPhone as described in [Inspect a recording](08c-sync-coverage.md#inspect-a-recording-in-mr-review). The following installed trials apply to product changes.

For each product step, add a deterministic fixture for its failure case. From the repository root run `./test MrReviewHostTests` for Mac changes. For a change spanning the service and reader, run `./test MrReviewHostTests MrReviewCoreTests MrReviewUITests MrReviewTests MrReviewUISnapshotTests --record never`. Update the owning module guides and the mini setup instructions alongside the feature. Recheck [native controls](#native-navigation-and-liquid-glass), large text, keyboard and VoiceOver on wide Catalyst and compact iOS. Use the paired laptop against a disposable library for the end-to-end checks. Repeat critical reads over loopback. Test a restart, missed updates and revocation during a slow read. For the earlier PR work, use 05a for the full physical phone trial. Keep the installation checks in 06 and final device checks in 07.

Keep test actions away from the owner’s live discussions, working branches and actual PRs unless separately authorized. Save sanitized evidence and record any missing trial. After verification review and publish through the repository workflow. A successful feature test leaves [plan sign-off](04-review.md#when-can-the-agent-declare-success) with the owner.

## Product name and identifiers

Use **Mr Review** on iOS and macOS, in command help and in agent handoffs. The owner chose the display name. The proposed technical spellings follow the repository’s conventions.

| Surface | Name |
| --- | --- |
| App display name | Mr Review |
| Repository command | `./mr-review` |
| App sources and resources | `Apple/Apps/MrReview/App` |
| Mac host and command implementation | `Apple/Apps/MrReview/Tools` |
| Product libraries | Siblings under `Apple/Apps/MrReview/`, including `MrReviewCore`, `MrReviewUI`, `MrReviewServiceCore` and shared API values |
| Shared app target and scheme | `MrReview` |
| Base bundle identifier | `com.stuff.mrreview` |
| App URL scheme | `mrreview://` |
| Chat action | **Open in Mr Review** |

Keep the root command as a thin launcher. The existing package, app and test manifests still own their respective targets. Verify effective identifiers and signing for each built destination. Keep the existing plan paths, Git records and `$planning` skill name.

## Review from the Mac mini

The owner reads on a laptop. The Mac mini stays home with the checkout, service and agent. Close the laptop during a question and the mini can still save the reply. Reopen the laptop and the reader catches up. A queued comment counts toward sign-off once the mini saves it.

![The laptop uses Tailscale to reach Mr Review on the Mac mini. The mini runs without a review window. The iPhone joins later.](illustrations/private-review.svg)

The Mac service controls app access to the designated worktree. The CLI and service share parsing, validation and writes so an agent can still handle a requested batch with the service stopped. The app owns navigation, native rendering, selection and draft input. Closing it never retires the checkout. Keep private code questions, unsent drafts, personal progress and temporary PR overrides outside Git. Read reusable rules from the selected repository revision. Only explicit submission sends code feedback to GitHub.

Start with one checkout. Each paired installation has full owner access to the entire configured library, including future additions. [05](05-tailscale.md) pairs the laptop. [04a](04a-pr-reader.md) adds enabled repositories and explicit references to registered plans. [04e](04e-inbox.md) adds more selected standalone worktrees under the same service identity. [06](06-api.md) pairs each device at the switch. [05a](05a-phone.md) verifies the same phone pairing away from home. A future host could implement the same operations if it could supply the checkout, permissions and publication workflow.

## Mac service structure

Give the Mac mini its own small entry point and service library, following Where’s separation of startup from day-to-day operations. The proposed `MrReviewServiceCore` serves both the CLI and the API. It owns review behavior on the Mac. The app’s `MrReviewCore` owns the client session. Both use the same portable rules and API values.

![Proposed Mr Review service structure. The app reaches the running Mac service. Local commands share its operations. One process owns private storage. Phase 06 keeps pairing across review resets. Checkout commands can run independently.](illustrations/service-structure.svg)

For example, an agent can record a named revision while the phone is reading the draft. That command needs the checkout and its series lock. The service notices the revision and the phone can fetch it. Looking up a private delivery receipt needs the Mac store. The local command asks the running service or, when stopped, takes exclusive ownership for the duration of the command.

Reuse Where’s way of assembling focused services, injecting test dependencies and waiting for work to stop. Try PeriscopeCore directly for diagnostics. Keep LifecycleKit driving the app. On the Mac, use typed startup steps and give [Swift Service Lifecycle](https://github.com/swift-server/swift-service-lifecycle) responsibility for the running process. A stop must release the store and exit cleanly. [Proposed wiring and checks](01-reader.md#compose-the-mac-service) · [Supervision in 05](05-tailscale.md#run-the-same-service-under-launchd)

## Swift and SwiftData

Use Swift for the Mac service, agent CLI and shared app. Start with Hummingbird for REST and WebSocket updates. Share review rules and wire values across releases with the same API. Keep the network server, checkout access and process execution on the Mac. [Phase 01](01-reader.md#use-swift-for-the-service-and-cli) establishes those boundaries.

Use **SwiftData** for private persistence on the Mac and in each app installation. This lets us reuse the repository’s [Inspector](../../Apple/Shared/Inspector/README.md) and established store and test patterns. Save threads in the checkout immediately and publish them through Git on request. A draft waiting on the phone belongs to that installation until delivered. The [storage design](SYNC.md#what-swiftdata-stores) explains how the two writes survive a crash.

![Proposed Mr Review storage. Each app has a local SwiftData store and talks to the Mac service. The Mac keeps private state in SwiftData, plan review in Git and submitted code review on GitHub.](illustrations/persistence.svg)

This choice fits the always-on Mac mini. Plan on replacing SwiftData and Mac-specific services if we later target a Linux host. Keep those dependencies behind the operations used by the service so a different host could preserve the API and Git format. No second host or database backend is planned.

## Pre-release updates

Require the **same API version** on the mini and each connected device. Each app can ship independently while the API stays compatible. On mismatch explain which side needs updating, offer the trusted update route and pause sync without clearing data.

The owner accepted one final pairing when leaving 0011. Until the [phase 06 transition](06-api.md#upgrade-guidance), follow the [installed recovery instructions](../../Apple/Apps/MrReview/Tools/README.md#continuity-and-recovery). The table describes later updates.

| Situation | What to expect in phase 06 |
| --- | --- |
| A connection drops, an app quits or the service crashes | Recover drafts, queued sends and receipts under the [ordinary sync rules](SYNC.md). |
| Only the laptop updates, or both sides update together | Keep the existing pairing. If their review stores still work, resume normally. |
| A breaking change needs fresh review storage | Incompatible caches, progress and preferences can reset. Preserve private work when possible. Explain any potential loss of drafts, pending actions or receipts and ask before discarding them. Keep valid pairings and fetch a fresh snapshot. Hold old sends for reconciliation. |
| The owner forgets a Mac, revokes a device or replaces the service identity | Explain which connections will stop working. Request a new code only where trust has ended or cannot be verified. |
| A review was saved to the checkout or submitted to GitHub | Keep the checkout, including uncommitted work, and all remote records intact. Rebuild from those sources. Verify uncertain outcomes before deliberately resubmitting anything. |

We can skip general review store migrations. Revisit compatibility before distributing more broadly.

## What goes into Git

The current overview and numbered files stay where people already edit them. The proposed additions below are **illustrative**. The short numbers in paths stand for unique IDs. Capture against the exact draft and parent used to prepare the explanation. If two branches publish siblings, [record their reconciliation](02-history.md#reconcile-divergent-revisions) and keep both originals. Open the change log directory in a regular Git viewer to read a revision. Open one thread file to see its whole conversation. Guidance has its own readable history, including its author and any source message. A fresh checkout needs no local database to recover published plan reviews. GitHub retains submitted code threads.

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
  guidance/
    g3.md                      Scope, author, advice, decisions and evidence links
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

An immediate exchange and its follow-up should also be clear in a plain thread diff. For example, a later publication could include these lines together.

```diff
+++ review/threads/t8.md
+Target · v2 · 02-downloads.md · “Keep the saved guide”
+Reviewer · Ask now · What if both copies won’t fit?
+Agent · Reply to the question · v2 keeps the old copy but leaves the error message unspecified.
+Reviewer · Add to batch · Please add that case to the diagram and test it.
+Agent · Batch reply · Added the low-storage path and its acceptance check in [v3](../versions/003-storage/).
```

Keep the readable intent and attribution alongside stable event IDs. Machine-local job records and credentials never enter this diff. Checking it out elsewhere cannot launch an agent.

## User stories

| ID | Who needs what |
| --- | --- |
| US-01 | As a reader I want the agent to illustrate consequential choices so I can find gaps in the proposed behavior. |
| US-02 | As a reviewer I want to leave several precise questions, walk away and return to answers in context. |
| US-03 | As a maintainer I want to reconstruct the proposal, its discussion and reasons from a checkout or PR diff. |
| US-04 | As the owner I want control over resolution and confidence that a stale or missing review cannot pass. |
| US-05 | As the owner I want to review a live plan on my laptop while the Mac mini hosts the checkout and agent without an open app window. |
| US-06 | As a mobile reviewer I want to move between my Mac and phone without losing my place, duplicating a reply or changing which checkout I am reviewing. |
| US-07 | As a reviewer I want the PR and its plans together so I can compare the proposed behavior with the patch and follow each conversation. |
| US-08 | As a reviewer I want to set repetitive changes aside temporarily and recover them with their original context. |
| US-09 | As a reviewer I want an answer while reading, then the choice to turn it into a change request without interrupting the rest of my review. |
| US-10 | As a reviewer I want the author’s review questions beside the relevant plan passages and code changes so I can read those first and restore context as needed. |
| US-11 | As a reviewer I want the same app on my Mac and phone, with familiar navigation and controls that adapt to each device. |
| US-12 | As a reviewer I want shared defaults and narrower exceptions to show where to look closely, what to skim and what can wait, without rearranging the diff. |
| US-13 | As a returning reviewer I want to pick up on either device, inspect what changed since I finished each file and still find anything I skipped or never read. |
| US-14 | As a reviewer I want one home screen across plans and PRs so I can tell whose turn it is, act in context or set a reminder and continue on either device. |
| US-15 | As a reviewer moving between devices I want changes to arrive promptly, interruptions to preserve my work and control over when to resume the other device’s location. |
| US-16 | As a code reviewer I want to understand a protocol and how it changed across related files, then watch a recorded execution and inspect the source at a step I choose. |
| US-17 | As an author I want to illustrate one decision interactively in a plan or PR and place the same explanation beside the relevant changes. |
| US-18 | As a reviewer or agent I want to leave guidance where it matters so the next agent sees useful leads, respects decisions and can explain what it did even after discussion ends. |
| US-19 | As a reviewer I want to see where I am in a file and the full review, jump to another passage and spot work I still owe, even behind me. |
| US-20 | As a reviewer I want to show the agent an example and check the result of a reusable change before sharing it. |
| US-21 | As a developer I want to reproduce a review across two devices and the mini in a short Swift test so I can catch lost or duplicate work before shipping. |
| US-22 | As a developer investigating a failure I want to see the first wrong result, reproduce it and check the work it took, even if the last screen looks right. |

## Requirements

| ID | Observable result | Stories | Owner |
| --- | --- | --- | --- |
| R-01 | The skill chooses and verifies useful visuals. Existing and new Markdown, diagrams and figures remain understandable in the native app and Git. | 01, 03 | [01](01-reader.md) |
| R-02 | One local command serves the selected checkout’s plan library through a safe loopback API. Discover new plans automatically and list only authorized reviews. Opening older plans needs no migration. Keep a clear boundary for possible hosting. | 01, 03 | [01](01-reader.md) |
| R-03 | A named revision preserves the whole series as read, including figures. Its Git-readable log explains each change and links its source. A live draft remains distinct. | 03 | [02](02-history.md) |
| R-04 | Navigate in both directions, view clean pages or compare revisions including the draft. Show changes to text, structure and visuals even after squash. | 01, 03 | [02](02-history.md) |
| R-05 | Select text or a figure, converse inline, find all threads, reattach, resolve and reopen. Offer paragraph placement with the original quote when exact mapping fails. Keep ambiguous, old and detached discussions accessible. | 02, 04 | [03](03-discussion.md) |
| R-06 | Save received plan events immediately in readable files. Label offline sends pending until then. Distinguish local, committed and published state. Recover retries once. Keep distinct sends of a shared plan draft together in one thread. | 02, 03 | [03](03-discussion.md), [04](04-review.md) |
| R-07 | On request the skill handles a batch, updates affected plans and history, answers pending batch items and commits and pushes the reviewed files. | 02, 03 | [04](04-review.md) |
| R-08 | Only the owner resolves local plan threads. Check local and GitHub review before sign-off and completion. Automatically recheck rebases. Relevant unresolved threads still need the owner. Preserve independent authorized work and existing acceptance rules. | 04 | [03](03-discussion.md), [04](04-review.md) |
| R-09 | Opt in to private HTTPS review over Tailscale. Reach the designated Mac mini checkout first from the laptop and later from the phone, pair each owner installation with a single-use code, allow individual revocation and retain standalone local operation. | 05 | [05](05-tailscale.md), [05a](05a-phone.md) |
| R-10 | Authenticate the API and require the same API version from the first read. Offer the appropriate update on mismatch. After the one-time transition from 0011, preserve valid owner pairings through updates and explicit [review data resets](#pre-release-updates). Honor revocations. Identify the exact review, retry interrupted writes without duplicates and reject stale actions. | 05, 06 | [01](01-reader.md), [03](03-discussion.md), [06](06-api.md) |
| R-11 | Review from a mobile app, including draft and history, figures, inline conversations, owner resolution and recovery after losing connectivity. | 06 | [05a](05a-phone.md), [07](07-ios.md) |
| R-12 | Every plan change gets a [direct chat link](#open-the-change-from-chat) when registered. Otherwise give the source and setup steps. Preserve the target across publication and both installations of Mr Review. Provide a Git or local source fallback. Open an external Mac link in an exact matching window or a new one. | 02, 03, 05, 06 | [01](01-reader.md), [02](02-history.md), [04](04-review.md), [05](05-tailscale.md), [05a](05a-phone.md), [06](06-api.md), [07](07-ios.md) |
| R-13 | List open PRs from enabled repositories and accept links. Read each stack member separately in one continuous patch. Start unified and offer side by side on wide screens. Show the actual base, head, changed files, source lines and gaps. Zoom, flip, overlay and compare snapshot pixels. | 07 | [04a](04a-pr-reader.md) |
| R-14 | Embed the same plan reader for registered series. Show unregistered pages as ordinary diffs. Keep plans in separate PRs. Pin the phase and named proposal in each associated implementation PR. Share one agent-registered conversation across PRs. Leave branch preparation and reconciliation to the planning agent. Preserve standalone access, raw diffs, revision identity, local discussions and return position. | 07 | [04a](04a-pr-reader.md) |
| R-15 | Let reviewers collapse by file name or path and by changed content. Use committed regex rules with temporary per-file overrides in each PR. Fold matching edits within a mixed hunk, explain matches and restore the full comparison. | 08 | [04b](04b-diff-rules.md) |
| R-16 | Distinguish folded, unavailable and reviewed changes. Preserve discussion reachability and original coordinates. Reevaluate on refresh. | 07, 08 | [04b](04b-diff-rules.md) |
| R-17 | Read and reply to GitHub threads in context, including outdated ones. Submit selected feedback explicitly. Recover only a verified submission started here. Finish unrelated or changed pending reviews on GitHub. Let the owner resolve or reopen separately when permitted. Preserve local plan discussion. | 07, 08 | [04c](04c-code-discussion.md) |
| R-18 | Bring the combined PR and plan review to a paired device over the same API. Use the same rules, anchors, draft ownership and explicit GitHub submission. | 05–08 | [04a](04a-pr-reader.md)–[04e](04e-inbox.md), [05a](05a-phone.md), [06](06-api.md), [07](07-ios.md) |
| R-19 | Use the planning agent through ACP. Choose a read-only question or a batch per message. Keep answers and later requests together. Transfer pending questions immediately, suppress superseded replies and flag work underway. Recover interrupted work without duplicate replies or implicit edits. | 02, 04–06, 09 | [03](03-discussion.md), [04](04-review.md), [05](05-tailscale.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-20 | Ask privately about code. Copy selected text into a private review draft by choice. Submit to GitHub separately. | 07, 09 | [04c](04c-code-discussion.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-21 | Author optional, Git-readable plan focus areas. Highlight them in the full reader and isolate them on demand. Preserve reasons, context, history, access to discussion and the complete review obligation. | 01, 03, 04, 06, 10 | [01](01-reader.md), [02](02-history.md), [03](03-discussion.md), [04](04-review.md), [06](06-api.md), [07](07-ios.md) |
| R-22 | Surface existing PR review focus in code review. Highlight verifiable targets, retain unplaced notes, offer the same reversible view and preserve effective criticality and original coordinates. | 07, 08, 10 | [04a](04a-pr-reader.md), [04b](04b-diff-rules.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-23 | Use Swift for the Mac service, CLI and one iOS app with Mac Catalyst. Start both in 01. Follow Where’s thin app, Core and UI split. Use LifecycleKit and LifecycleKitUI for app launch. Share Mac operations between CLI and API. Share wire values with the app. Use SwiftData for private persistence and reuse repository inspection tooling. Keep the checkout on the Mac. | 05, 06, 11 | [01](01-reader.md), [05](05-tailscale.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-24 | Use Broadway stylesheets for custom content and native Liquid Glass navigation, toolbars and app chrome across plan and PR review. Preserve review state and accessible controls through layout changes. Keep the inbox and review navigator together when wide. Hide the inbox first. Offer Mac menu shortcuts and reader keys that respect typing. | 04, 06, 07, 11 | [01](01-reader.md#build-the-native-reader), [07](07-ios.md) and every intervening UI change |
| R-25 | Inherit committed `.mrreview` settings from root to directory. Share temporary file overrides privately across paired devices for that PR. Explain the effective level. Highlight critical changes, leave regular changes alone, preview skim changes compactly and fold unimportant changes by default. Preserve order and full review. | 07, 08, 10, 12 | [04a](04a-pr-reader.md), [04b](04b-diff-rules.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-26 | Mark, skip or reset whole files and rendered plan pages only. Resume on either device. Preserve identical marks across unrelated edits and rebases. Compare a changed file with its completed review. Start changed unfinished or skipped files in full. Explain uncertain matches. Keep progress independent of clearance. Queue a mark or skip locally and immediately advance that window to the next remaining file or page. Distinguish pending and rejected decisions. Sync never moves a reader. | 06, 13 | [04d](04d-incremental-review.md), [05a](05a-phone.md), [06](06-api.md), [07](07-ios.md) |
| R-27 | Make the inbox home in v1. Group open PRs with remaining work by stack. Show what needs me, what is ready to review, what awaits the agent and what I snoozed. Open exact targets. Share actions and reminders. Omit per-event read state. Offer native notifications. Respect access, report stale sources and keep progress and sign-off independent. | 05, 06, 11, 13, 14 | [04e](04e-inbox.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-28 | Start REST, authenticated WebSocket change hints, persistent caches and incremental recovery in 01. Detect outside edits. Recover after missed hints, expired cursors, restarts or changed access using REST alone. | 05, 06, 15 | [01](01-reader.md#keep-the-local-reader-current), [02](02-history.md), [sync design](SYNC.md), [05](05-tailscale.md), [05a](05a-phone.md)–[07](07-ios.md) |
| R-29 | Keep pending writes through disconnection and ordinary restart. Warn before discarding them during a pre-release reset. Reconcile retries, conflicts and actual delivery. Preserve independent comments and newer activity. Require explicit publication and GitHub submission. | 02, 04, 06, 15 | [03](03-discussion.md), [04](04-review.md), [04c](04c-code-discussion.md), [06](06-api.md) |
| R-30 | Share progress and private unsent drafts. Offer Continue reviewing with the originating device, time and one bookmark per device and review. Pin the comparison and location. Keep presentation local. Preserve concurrent edits and independent active windows. | 06, 13–15 | [03](03-discussion.md), [04c](04c-code-discussion.md)–[04e](04e-inbox.md), [07](07-ios.md) |
| R-31 | In 08, select built-in file and folder viewers through inherited settings. Share a versioned format and build reusable views with bundled D3 and Dagre. Preserve source, accessibility, comments, review state, access and fallback. | 08, 10, 11, 12, 16 | [08](08-visualizations.md) |
| R-32 | Compare TLA+ and PlusCal structures, cases, assumptions and changes across pinned trees. Distinguish expectations from verified run inputs. Play, pause and step through a recorded successful execution and available counterexamples. Show source references and state changes. | 16 | [08](08-visualizations.md) |
| R-33 | In 09, embed custom HTML and JavaScript bundles inline in plans or PR descriptions and optionally beside selected files or folders. Offer the shared libraries, documented helpers and examples. Preserve exact historical inputs and a readable alternative. | 01, 03, 16, 17 | [09](09-custom-visualizations.md) |
| R-34 | Keep author execution isolated, explicitly activated, bounded and revocable. Preserve native control of navigation, discussion, publication and review decisions. Use inert fallback wherever isolation is unverified. | 04, 11, 17 | [09](09-custom-visualizations.md) |
| R-35 | Let reviewers and agents create attributed hints, preferences and requirements at a chosen scope. Preserve origin, changes and placement in Git across resolution, revisions and devices. | 02, 03, 15, 18 | [03](03-discussion.md#leave-guidance) |
| R-36 | Collect applicable guidance on every handoff. Distinguish suggestions from decisions, explain deviations, check acceptance against current requirements and offer deliberate promotion to repository guidance. | 04, 18 | [04](04-review.md#use-guidance-during-work) |
| R-37 | One compact map shows local and overall position in a plan or PR. Size segments by content. Preview and jump across the full review through folds and filters. Show one state per file or page and mark returning files on the same map. Navigation never marks work. | 13, 19 | [04a](04a-pr-reader.md#find-your-place), [04d](04d-incremental-review.md#read-the-review-map) |
| R-38 | Give agents structured access to registration, PR targets, rule explanations and previews. Reuse the same operations and enforce the same checks. Keep owner decisions explicit. See [tools for agents](#tools-for-agents). | 07, 12, 20 | [04a](04a-pr-reader.md), [04b](04b-diff-rules.md) |
| R-39 | Open saved reviews immediately. Prepare current content in the background, refresh selectively and verify access and targets before acting. | 13, 14 | [04f](04f-performance.md) |
| R-40 | Connect two real clients to one isolated service. Exercise production routing, encoding and decoding through an injected in-memory connection. Recover from a lost or unreadable receipt and a missed PR update. | 21 | [08b](08b-test-world.md) |
| R-41 | Check a machine-readable inventory against routes and actions. Give each implemented shared behavior evidence for normal use, failure and recovery, including bad messages and inconsistent HTTP metadata where applicable. Keep regression tests for unsafe orders. | 21 | [08c](08c-sync-coverage.md#what-counts-as-covered) |
| R-42 | Isolate each test world. Verify teardown, recover abandoned runs safely and fail on leaked resources or disk growth. Keep these checks as coverage expands. | 21 | [08b](08b-test-world.md#prove-cleanup-works), [08c](08c-sync-coverage.md#finish-the-phase) |
| R-43 | Produce a readable, bounded failure report and reproduce controlled events on a fresh Mac test run. Count requests, body bytes, GitHub calls, storage saves and visible updates. Demonstrate a budget failure. | 22 | [08b](08b-test-world.md#explain-a-failure-after-teardown) |
| R-44 | Distinguish concurrent operations, check safety throughout the run and keep the first violation. Reuse synthetic large, stacked, discussion-heavy and mixed reviews in coverage and performance tests. | 21, 22 | [08c](08c-sync-coverage.md#extend-the-test-world) |
| R-45 | Inspect a local recording offline in a developer build of Mr Review. Follow an operation, step through events and jump to the first failure. Keep executable replay in tests. | 22 | [08c](08c-sync-coverage.md#inspect-a-recording-in-mr-review) |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | Keep 01–04 local. In 05 opt in to Tailscale Serve for the laptop. Keep later PR features usable over that connection and locally. No public hosting, Funnel, LAN listener, general account system or multi-user editing. | The owner chose a private route to the existing Mac. |
| X-02 | No in-app plan editor, **Apply now**, automatic publication or mirroring to GitHub. Only an explicit question can request an immediate answer. | The owner wants to discuss while reading and collect edits for a deliberate pass. |
| X-03 | Keep plan code inert except for explicitly activated, isolated figures under R-34 in 09. Avoid storing discussion only in app state or relying on retained PR commits to recover versions. | A page can contain untrusted text. The durable record must travel with Git. |
| X-04 | No separate cloud store for unpublished drafts, mobile Git credentials or general remote command access. | The Mac owns the checkout. A paired device can request a scoped reply. |
| X-05 | Never run repository commands from review. Keep PR code inert apart from the same narrow R-34 exception. Display rules cannot change Git, submit, suppress blockers or narrow required review. | Reading preferences provide no evidence about correctness. |
| X-06 | No Mobius dependency, automatic importance ranking, approval, request-changes submission or merge controls required in this extension. | Explicit rules determine presentation. No model ranking or sorting is needed. |
| X-07 | Keep review native. No web review site or parallel desktop app. In 08 and 09 allow embedded web views solely for visualization regions under R-31–34. | The owner wants one native client to build, test and maintain. |
| X-08 | Keep fakes and fault controls in tests. Use live defaults in production with no test switches. Isolate simulations from live accounts, devices, network services and the registered checkout. Retain real transport, UI and installed checks. | An isolated test can reproduce event order. It cannot certify real network delivery or device behavior. |

## Research and evidence

### Test a review across devices

**December 18 · From two examples to coverage at `4e879f9fe`.** The [router](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/Listener.swift) has 36 method and path pairs, including the HTTP rejection path for WebSocket events. The [client](../../Apple/Apps/MrReview/MrReviewCore/Sources/Transport.swift) can send distinct reads and writes through the same URL. The [recorder](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldRecording.swift) follows one operation and the [fixture](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldRepository.swift) rejects GitHub writes. That is why [08c](08c-sync-coverage.md#extend-the-test-world) needs action-level checks and separate labels for simultaneous sends.

**December 18 · Diagnose failures at `41497a01f`.** The [client](https://github.com/kyleve/Stuff/blob/41497a01f7c8b50eed44ce1818acfe400db36028/MrReview/MrReviewCore/Sources/Transport.swift#L368-L393) can turn a [bodyless 304](https://github.com/kyleve/Stuff/blob/41497a01f7c8b50eed44ce1818acfe400db36028/MrReview/Tools/Sources/MrReviewServiceCore/ReadResponse.swift#L19-L34) into cached data. The [session](https://github.com/kyleve/Stuff/blob/41497a01f7c8b50eed44ce1818acfe400db36028/MrReview/MrReviewCore/Sources/PullSession.swift#L116-L130) can finish a read without replacing visible rows. The [checkout](https://github.com/kyleve/Stuff/blob/41497a01f7c8b50eed44ce1818acfe400db36028/MrReview/Tools/Sources/MrReviewServiceCore/Library.swift#L506-L523) can already contain a comment before the mini saves a checkpoint. Measure these separately. The [trace controls](https://github.com/kyleve/Stuff/blob/41497a01f7c8b50eed44ce1818acfe400db36028/MrReview/MrReviewUI/Sources/TraceControls.swift) operate on protocol runs today. Reuse the interaction in 08c with a distinct recording type.
**December 18 · Cleanup at `3be2486c7`.** [Client tests](https://github.com/kyleve/Stuff/blob/3be2486c7dcc240dd23f3ab3e00517d49bf6a81c/MrReview/MrReviewCore/Tests/SessionRecoveryTests.swift#L914-L939) use a fresh folder but ignore deletion errors. A thrown test skips the explicit session shutdown. [Catalog setup](https://github.com/kyleve/Stuff/blob/3be2486c7dcc240dd23f3ab3e00517d49bf6a81c/MrReview/Tools/Tests/MrReviewServiceCoreTests/PullCatalogTests.swift#L187-L240) can fail before its caller registers cleanup. These are risks found by inspection. We have no measurements of disk growth. [08b](08b-test-world.md#recover-after-a-crash) borrows the [directory lock and identity checks](https://github.com/kyleve/Stuff/blob/3be2486c7dcc240dd23f3ab3e00517d49bf6a81c/MrReview/Tools/Sources/MrReviewServiceCore/ServeSocket.swift#L52-L85) for test-owned directories only.

**December 18 · Where to inject the connection.** At [93e6ad667](https://github.com/kyleve/Stuff/commit/93e6ad6670609260013018774344233b26885391), [PairedTransport](https://github.com/kyleve/Stuff/blob/93e6ad6670609260013018774344233b26885391/MrReview/MrReviewCore/Sources/Transport.swift) builds requests, checks status and headers and decodes receipts. [Listener](https://github.com/kyleve/Stuff/blob/93e6ad6670609260013018774344233b26885391/MrReview/Tools/Sources/MrReviewServiceCore/Listener.swift) registers the routes and parses the body. A typed fake between them would bypass both. [ReviewSession](https://github.com/kyleve/Stuff/blob/93e6ad6670609260013018774344233b26885391/MrReview/MrReviewCore/Sources/ReviewSession.swift) already accepts storage and connection dependencies, but its polling and reconnect tasks sleep on real time. Let the test supply those waits too.

The [pinned Hummingbird 2.29.0](https://github.com/kyleve/Stuff/blob/93e6ad6670609260013018774344233b26885391/MrReview/Tools/Package.resolved) router test client builds a request with a fixed local address. The [08b adapter](08b-test-world.md#pass-the-request-through-unchanged) must preserve the address the client actually requested so the listener can reject a wrong one. This approach still needs a compilation and routing check.

At `52239e4ed` on December 18, [session recovery tests](https://github.com/kyleve/Stuff/blob/52239e4ed936c87d079a6ffcd0dafc2e2e034646/MrReview/MrReviewCore/Tests/SessionRecoveryTests.swift) already gave a real client a scripted service. [Catalog tests](https://github.com/kyleve/Stuff/blob/52239e4ed936c87d079a6ffcd0dafc2e2e034646/MrReview/Tools/Tests/MrReviewServiceCoreTests/PullCatalogTests.swift) ran a real service with temporary Git and scripted GitHub responses. The [transport checks](https://github.com/kyleve/Stuff/blob/52239e4ed936c87d079a6ffcd0dafc2e2e034646/MrReview/Tools/Tests/discussion_transport.rb) exercised the network separately. We found no shared fixture that can lose a specific response between those real components and inspect both devices afterward.

[08b](08b-test-world.md#what-the-tests-established) now runs the client core and service in one host test process without changing the serving protocol. [08c](08c-sync-coverage.md#replay-a-dangerous-order) uses the [existing models](../../Apple/Apps/MrReview/Tools/Specifications/README.md) to choose failure orders. Revisit the relevant model if a later fix changes an ordering guarantee.

At `7264ab46a`, [Plans](../README.md) already has stable paths, decision records and a [question lifecycle](../AGENTS.md#questions). The [revision procedure](../../.agents/skills/planning/references/revise-plan.md) updates affected decisions together. The [GitHub procedure](../../.agents/skills/planning/references/github-review.md) runs on request. Keep both. A thread can prompt a question, and closing that question does not resolve the thread.

The [installer trial](../2026-11-21-installer-snapshot-fixture/README.md) already explains an experiment with Mermaid and measurements. The [selection study](../2026-11-21-affected-test-selection/README.md) includes separate evidence. These make better compatibility checks than assuming every old plan follows the latest template.

[RegionViewer](../../Apple/Apps/Where/RegionViewer/README.md#running-it) already opts one [app target](../../Apps/Project.swift) into [Mac Catalyst](https://developer.apple.com/documentation/uikit/mac-catalyst). It also records an SDK mismatch that can break launch. Reuse the destination pattern, keep Mr Review independent of Where and verify a real launch on the target Mac. Follow [native UI guidance](../../.agents/skills/building-ui/SKILL.md), the [tool contract](../../Tools/AGENTS.md) and [CI checks](../../Tools/README.md#continuous-integration) for rendered Markdown.

The [plan history check](../../Tools/CI/ci_review_history.py) accounts for PR commits that disappear after a squash. Commit lookup alone loses the review sequence after squash. Full copies of every file obscure the diff. The proposal stores only changed files with an inventory per named revision. Measure the extra diff in 02. Avoid a patch chain that would need an unchanged draft or replay to read a single page.

### Existing review focus

The [PR template](../../.github/PULL_REQUEST_TEMPLATE.md) already offers **Review focus**. [Writing guidance](../../.agents/skills/github-workflow/references/pr-writing.md) makes it optional. In the December 6 sample, [#664](https://github.com/kyleve/Stuff/pull/664) links a Markdown heading, [#655](https://github.com/kyleve/Stuff/pull/655) links a directory and [#661](https://github.com/kyleve/Stuff/pull/661) explains a concern in prose. A list can be valuable even when it has no line coordinates. Preserve it and ask future authors to link precise targets when available.

The [planning overview template](../../.agents/skills/planning/assets/overview.md) already has a free-text **Review focus** field under delivery. Build on it with ordinary linked bullets that survive Git diffs and named revisions. Keep placement independent of comment anchors so the first read-only phase can ship this feature.

### Where the mobile boundary belongs

[Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) can proxy HTTPS to a local service under tailnet access rules. Its identity headers depend on the originating device and the trustworthiness of the proxy path. These are documented capabilities checked December 6, 2026. On December 7 we also checked the [Serve CLI reference](https://tailscale.com/docs/reference/tailscale-cli/serve) for forwarding TCP without terminating TLS. Verify support and configuration on the actual mini in 05.

Reuse the reader’s document map, stable relative IDs and conditional writes across clients. Keep checkout paths, hostnames and credentials in local configuration. The Mac remains the authority for unpublished files. A public deployment would also need to coordinate drafts and permissions across machines. That problem falls outside the selected private deployment.

### Where the PR diff comes from

[GitHub compares from the merge base](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/proposing-changes-to-your-work-with-pull-requests/about-comparing-branches-in-pull-requests). Its [changed-files endpoint](https://docs.github.com/en/rest/pulls/pulls#list-pull-requests-files) caps results at 3,000 files. The repository’s [change counter](../../Tools/Reports/pr_change_counts.py) already resolves both tips, uses a three-dot diff, recognizes renames and accounts for LFS snapshot pointers. Its totals alone cannot locate a comment. Preserve original paths, sides and lines before applying any display rule.

The [code review skill](../../.agents/skills/code-review/SKILL.md) requires complete diff review or disclosure of unreviewed scope. The [GitHub feedback procedure](../../.agents/skills/planning/references/github-review.md) already reads paginated and outdated discussions. Filters must leave both inputs intact. An unavailable file, a folded file and a reviewed file mean different things.

The earlier [Mobius plan and prototype](https://github.com/kyleve/Stuff/blob/8a186698b27f15035204f3976df3e1f0247c2d14/Plans/2026-11-14-mobius/README.md) distinguish folding a group, deliberately skipping it and reviewing it. That distinction helps here. [PR #497](https://github.com/kyleve/Stuff/pull/497) and [PR #500](https://github.com/kyleve/Stuff/pull/500) closed without merging. Their simulated reviews are design evidence only. Per Q-13 this work is independent of [STU-329](https://linear.app/kve/issue/STU-329) and [STU-330](https://linear.app/kve/issue/STU-330). It borrows grouping and recoverable reading context. Their window model and iCloud sync remain outside the selected scope. Q-20 adds explicit skips here.

[Reviewable](https://docs.reviewable.io/files) tracks review by file and revision. [GitLab](https://docs.gitlab.com/user/project/merge_requests/changes/) can hide files unchanged since review. We originally extended this to hunks and sections. Under [Q-44](#designing-pr-review), a file left unfinished needs a fresh read when it changes. We can drop all fragment matching for progress.

### What already works on the mini

At the ninth proposal (`8b2a3f917`), ten of the eleven PRs in stack #679 touched this plan directory. Seven of those also touched other paths. These counts compare each member against its own base. A changed path alone gives the reader no reliable destination for the next comment. [Q-41](#designing-pr-review) now uses an explicit reference. It also reuses the draft and named targets already understood by the discussion writer.

Source checked at `4e41c2fe9` on December 7. [Checkout](../../Apple/Apps/MrReview/Portable/Sources/MrReviewDocuments/Checkout.swift) includes the symbolic Git HEAD in the registration. Switching a served worktree to read another PR can break a paired reader. Use a separate Git object store for browsing. Bind each writable conversation to a designated checkout. Keep this distinction in links, pending work and recovery.

[Library](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/Library.swift) owns one library today. Give the service a stable identity and keep separate registrations beneath it. Preserve the first checkout’s valid destinations when adding another source. Scope reads, receipts, worker selection, drafts and clearance by registration. Reusing a path cannot inherit authority. Keep large comparison data outside the inventory checkpoint. A brief history of refresh cursors cannot preserve yesterday’s review.

[GitHubReview](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/GitHubReview.swift) already follows nested pages for clearance. Its conservative treatment of pending reviews matters there. Browsing needs partial results and more fields. Share validation and pagination while keeping those projections separate. Adding display fields must leave the meaning of a clearance fingerprint intact.

A read-only query on [#686](https://github.com/kyleve/Stuff/pull/686) returned all ten then-current members of stack #679 in the same order as `gh stack view --json`. Use `PullRequest.stack.entries`, each entry’s position and its PR’s actual base ref. This works without a local stack checkout. Missing members and a stack changing between pages still need tests.

GitHub’s [review thread inputs](https://docs.github.com/en/graphql/reference/pulls#addpullrequestreviewthreadinput) and [reply inputs](https://docs.github.com/en/graphql/reference/pulls#addpullrequestreviewthreadreplyinput) can address a pending review by ID. [Submission](https://docs.github.com/en/graphql/reference/pulls#submitpullrequestreviewinput) takes a review and event. There is no atomic guard on its membership and current PR head. This supports the preview and reconciliation design in 04c. Documentation checked December 7. Verify pending visibility, recovery and that unrelated reviews stay untouched on an authorized fixture before shipping.

### Evidence for the first viewer

At `ffc3d62ab` the [specification folders](../../Specifications/Where/README.md) contain 12 PlusCal manifests with 86 cases. **54 expect failure** and 32 expect a pass. A single red or green verdict would mislead the reviewer. Show the named expectation, actual observation and whether the run supports the intended claim.

For [#263](https://github.com/kyleve/Stuff/pull/263), we compared `4a3b56bee` with `3f22b9e02`. In TrackingReconciliation only the module and manifest changed. The [migration report](https://github.com/kyleve/Stuff/blob/3f22b9e022e53678fb06e8b6d49039cf1c4cd27f/Where/Specifications/README.md#L68-L81) records the same six outcomes despite different counts in two early exits. For example, the broken case generated 33 states before and 35 after. Its older folder README still quotes 33. Keep author reports distinct from a run matched to exact inputs. Neither counts nor matching outcomes establish equivalence.

On December 6, 2026 we ran `./tla-check TrackingReconciliation` at `ffc3d62ab`. The module, manifest and six configurations match the migration head byte for byte. The command used the repository’s pinned tools release 1.7.4 (TLC banner 2.19), PlusCal 1.11 and Temurin 21.0.8. The [source and case bounds](../../Specifications/Where/TrackingReconciliation/README.md) limit these findings to the model. This run did not test Swift, rerun the historical base or demonstrate viewer behavior.

| Case | Observation | Generated / distinct / depth |
| --- | --- | --- |
| broken | Expected violation of `CorrectAtQuiescence`, illustrated above | 35 / 26 / 8 |
| stale-reachability | Expected violation of `StalePermissionNotObserved` witnesses the rejection branch | 6 / 6 / 4 |
| current | Passed within bounds | 22 / 16 / 8 |
| current-denied | Passed within bounds | 22 / 16 / 8 |
| current-repeated | Passed within bounds | 96 / 56 / 12 |
| current-reversed | Passed within bounds | 17 / 12 / 8 |

The [checker](../../Tools/TLA/tla_check.py) keeps its generated module, summary and logs in ignored run storage. The illustration uses selected values from the actual difference trace. [Phase 08](08-visualizations.md#execution-and-verification) reran both revisions, imported their receipts and reproduced the graph and recorded states in the app.

### Where’s app structure

Where selects the regular or Inspector runtime before constructing services. Its regular runtime owns the runner. WhereUI assembles a typed launch plan and renders the resulting session with a lifecycle container. WhereCore supplies services. This gives us a working example for opening the client store once and keeping window navigation independent. [App runtime](../../Apple/Apps/Where/Where/Sources/RegularApplicationRuntime.swift) · [Launch plan](../../Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Session presentation](../../Apple/Apps/Where/WhereUI/Sources/WhereSessionLaunch.swift) · [Services](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift)

WhereUI resolves its own stylesheet from Broadway and tests propagation through a hosted view. Mr Review can use the shared packages with its own review semantics. [Where stylesheet](../../Apple/Apps/Where/WhereUI/Sources/Shared/WhereStylesheet.swift) · [Stylesheet tests](../../Apple/Apps/Where/WhereUI/Tests/WhereStylesheetTests.swift)

### What carries over to the Mac service

[WhereServices](../../Apple/Apps/Where/WhereCore/Sources/WhereServices.swift) builds a group of focused services with production and test dependencies. [A second entry point](../../Apple/Apps/Where/WhereCore/Tests/WhereServices+IntentsTests.swift) exercises the same collaborators. [Shutdown](../../Apple/Apps/Where/WhereCore/Sources/WhereShutdownable.swift) is terminal and safe to repeat. Adapt those patterns locally. Keep the Mac executable independent of Where, scene state and UI packages.

[LifecycleKit](../../Apple/Shared/LifecycleKit/README.md) has valuable typed ordering. Its runner coordinates foreground promotion and relaunches after successful teardown. A server instead needs to handle termination during startup, drain work and return an exit status. Use one supervisor for signals and running tasks. Revisit direct reuse of startup steps only if it simplifies that ownership.

[PeriscopeCore](../../Apple/Shared/Periscope/PeriscopeCore/README.md) separates structured events and spans from presentation. Verify the native macOS target and macros before adopting it. Its [OSLog sink](../../Apple/Shared/Periscope/PeriscopeCore/Sources/Pipeline/OSLogSink.swift) makes early redaction important. Its [store contract](../../Apple/Shared/Periscope/PeriscopeCore/AGENTS.md) rules out a shared on-disk log store with concurrent CLI writers.

### What we can reuse for persistence

[Inspector](../../Apple/Shared/Inspector/README.md) already browses explicitly registered SwiftData schemas. [Where](../../Apple/Apps/Where/Where/Sources/WhereInspectorApplicationRuntime.swift) runs it in a separate debug mode. [PeriscopeStore](../../Apple/Shared/Periscope/PeriscopeCore/Sources/Store/PeriscopeStore.swift) exposes a container factory and tests schema parity. These are concrete reuse points for [01](01-reader.md#persist-the-first-read). Inspector has destructive controls and UI dependencies. Keep it out of the headless service. Exercise destructive operations on disposable data and protect pending work when inspecting the device. The service and Catalyst build still need their own compatibility checks.

### Ordering and recovery

In 04a the agent handles Git outside the reader. Keep the existing checked discussion writes. Exercise a save during publication, interrupted handoff and retirement with an offline draft. No service transaction now spans a Git branch update. In 04c serialize submissions per account and PR. Never blindly repeat an uncertain GitHub write. A model cannot settle which pending content GitHub actually exposed. Verify that with the authorized trial. Keep version checks for personal actions in 04d and 04e.

A lost final socket hint can leave a client stale forever if it waits only for another hint. A crash after saving a cursor but before saving its page can skip an update permanently. These two direct counterexamples settle the initial design. Poll periodically and commit each page with its cursor. Exercise both orderings in 01. The Mac remains the sole authority for accepted writes. Reassess modeling at 03 if independent queues or the eventual storage boundaries leave duplicate delivery, revocation or recovery uncertain.

At initial planning, no repository TLA+ specification covered plan review. [Seven models](../../Apple/Apps/MrReview/Tools/Specifications/README.md) now cover specific ordering risks. Keep the original design constraints below and use [08c](08c-sync-coverage.md#replay-a-dangerous-order) to check them against the software. Start with one cooperating writer at a time per series, short operations and explicit stale-input checks. Keep every acknowledged reply or guidance action exactly once across retries. Bind adoption to the exact proposal and scope the owner saw. Tie clearance to the inputs actually checked. Test pauses at the write, retry and final check in [03](03-discussion.md) and [04](04-review.md). Apply the same care to explicit [GitHub submissions](04c-code-discussion.md) from two devices. A remote GitHub change can still arrive after a check. Record the checked head and time. The proposed reply worker reads context and prepares its answer outside the lock. Its only write goes through the same conditional append as every other participant. During 04 refinement, test cancellation, recovery and late delivery at that boundary. Reassess [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) if the chosen runner needs competing writers or a separate queue whose ordering cannot be settled by these tests.

## Questions and resolutions

The owner answered the original two rounds on 2026-12-06. All six answers were integrated and checked against the linked deliverables that day. None remains blocking.

| ID | Closed decision and source | Where it matters |
| --- | --- | --- |
| Q-01 | First reply chose an explicit request to review a batch. Q-15 adds a separate way to ask questions. | [04](04-review.md), R-07 |
| Q-02 | First reply reserved resolution for the owner. Block sign-off and completion, allow independent work. | [03](03-discussion.md), [04](04-review.md), R-08 |
| Q-03 | First reply chose named revisions with explanations plus the live draft. | [02](02-history.md), R-03–04 |
| Q-04 | Second reply made local review primary. Check GitHub separately before sign-off. | [04](04-review.md), R-08 |
| Q-05 | Second reply chose comments on text and figures. The agent edits Markdown and names revisions. | [01](01-reader.md) through [04](04-review.md), X-02 |
| Q-06 | Second reply chose immediate file saves and a later requested commit and push. | [03](03-discussion.md), [04](04-review.md), R-06–07 |

The owner subsequently selected Tailscale for private remote access. Q-17 brings the shared app into 01. This narrows X-01 to permit private access starting in 05. Q-01–06 remain closed. The same publication and resolution rules apply on every device.

### Later decisions

#### How should Mr Review pair devices and choose which reviews to offer them? Which device layouts and private install routes need coverage?

These questions were initially deferred on December 6, 2026. The v1 inbox settles the discovery direction in Q-08. Pairing and distribution still need evidence from the local workflow. Neither blocks work through 04e.

| ID | Status and decision | Evidence, impact and next action |
| --- | --- | --- |
| Q-07 | Closed · The owner chose one six-digit exchange and full owner access on every paired device. | [05](05-tailscale.md#offer-one-private-connection) uses Serve HTTPS and a revocable Keychain credential. This supersedes earlier plan filters and read-only pairings. Keep administrative commands on the mini. |
| Q-08 | Closed · Which reviews should the paired app offer? | With [Q-21](#inbox-decision), plan for discovery across explicitly selected worktrees, shared by every paired device. A single selection still works. Refine selection and retirement in [04e](04e-inbox.md). Test one checkout in [05](05-tailscale.md), multiple selections in 04e and independent revocation in [05a](05a-phone.md) and preserved pairing after a review data reset in [06](06-api.md). |
| Q-09 | Closed · Which devices must pass for v1? | Originally deferred to 05a. On December 9 the owner chose physical Mac and iPhone checks plus iPad simulator layouts. This settles coverage for R-11 and R-24 in [07](07-ios.md#verify-installation-and-updates). Installed evidence is still due. |

### PR review decisions

#### How should Mr Review present PR changes, apply diff rules and submit code comments? When should PR review arrive in the rollout?

The owner answered these questions on December 6, 2026. We incorporated the answers in the linked outlines and checked their agreement with the earlier decisions. All five are closed. GitHub submission here is a future user action in Mr Review. This planning request authorizes no submission of code feedback.

| ID | Owner decision | Integration |
| --- | --- | --- |
| Q-10 | GitHub owns code threads. Submit explicitly from Mr Review. Keep the local plan discussion workflow. | [04c](04c-code-discussion.md), R-17. A comment on rendered plan content and one on its raw PR diff have different destinations. |
| Q-11 | Fold individual matching edits inside a hunk. Leave nearby unrelated changes visible. | [04b](04b-diff-rules.md), R-15. The lockfile case tests this boundary. |
| Q-12 | Originally chose personal reusable rules. Q-19 moves all reusable rules into Git and retains temporary PR overrides. | [04b](04b-diff-rules.md), R-15–16. Preview effects and allow explicit reveals. |
| Q-13 | Borrow useful ideas from Mobius. Keep this tool independent. | [04a](04a-pr-reader.md) and [04b](04b-diff-rules.md). No dependency on the prototype or adoption of its entire scope. |
| Q-14 | Originally place PR review after 04. [Q-39](#laptop-first) moves laptop access ahead of it. Keep the shared app chosen in Q-17. | [Execution order](#execution-order), R-18. Preserve the numbered links. |

### Immediate discussion decision

#### Can reviewers get an immediate reply while keeping edits and GitHub submissions as explicit actions?

**Q-15 · Closed, December 6, 2026.** In chat the owner chose immediate conversation and batched changes. This extends Q-01 and Q-10. Keep the batch as the default. A question can get a reply before any commit. Only an explicit review or publication pass publishes plan discussion. Code questions stay private unless the reviewer selects text for a draft and submits it. See [the interaction](#ask-now-or-add-to-batch), R-19–20 and the [review findings](#plan-review). [Q-38](#planning-agent-decision) selects the agent and how to share context.

### Focus decision

#### How should plans and PRs highlight review focus, and how can a reader collapse the rest of a plan?

**Q-16 · Closed, December 6, 2026.** The owner requested highlights for existing PR focus areas, the same authoring opportunity in plans and a way to collapse the rest of a plan. [R-21 and R-22](#requirements) cover both. The linked bullet format, highlight styling, priority over configured folds and offering **Focus only** on code too are proposed design choices. See the [matched example](#read-just-the-focus-areas) and [review findings](#plan-review).

### Platform and controls

#### Which devices should run Mr Review, and which controls should they use?

- **Q-17 · Closed, December 6, 2026.** The owner replaced the web reader with an API and one iOS app running on macOS via Mac Catalyst. R-23 and X-07 supersede the previous delivery design. The original order followed Q-14. [Q-39](#laptop-first) moves laptop access earlier. Q-27 subsequently selects Swift and SwiftData. Local pairing details and the rollout split remain implementation choices.
- **Q-18 · Closed, December 6, 2026.** The owner requires native iOS Liquid Glass controls for navigation, toolbars and chrome. [R-24](#requirements) applies from the first screen through [delivery](07-ios.md). The [layout examples](#native-navigation-and-liquid-glass) are proposals within that requirement.

Both decisions are integrated in the [execution order](#execution-order) and [reviewed below](#plan-review). Earlier entries describing a browser rollout are historical.

### Configuration decision

#### Where should Mr Review store reusable settings and temporary PR overrides, and which presentation levels should it offer?

**Q-19 · Closed, December 6, 2026.** The owner requested root and nested `.mrreview` settings, committed reusable rules and temporary local PR overrides. The owner kept original order and then restored the fourth level, **Skim**, for compact previews. This revises Q-12. The four [presentation levels](#review-criticality) leave sign-off and agent review unchanged. R-15, R-22 and R-25 cover the result. TOML, matching precedence and the pinned base policy are proposals in [04b](04b-diff-rules.md). See the [review findings](#plan-review).

### Incremental review decision

#### Which review ideas belong in the current plan, and how should reviewers pick up where they left off across devices?

**Q-20 · Closed, December 6, 2026.** After comparing review and planning tools, the owner selected incremental review for this plan and requested a separate [roadmap](ROADMAP.md) for the other seven ideas. [R-26](#requirements) covers explicit marks, skips, comparisons, resume and continuity across devices. Under [Q-39](#laptop-first), [04d](04d-incremental-review.md) follows laptop pairing and precedes the phone trial. Keep personal progress on the mini outside Git. The existing Git record of plan discussion and the owner’s resolution rule stay intact.

### Inbox decision

#### Should the first release of Mr Review open to an inbox for both plan and PR reviews?

**Q-21 · Closed, December 6, 2026.** The owner moved the review inbox from the roadmap into v1 as the home screen. [R-27](#requirements) applies to both plan and PR review. This settled Q-08. Under owner pairing the same configured library is available to every paired device. Q-40 and Q-45 specify which PRs appear. The proposed [04e](04e-inbox.md) uses Mac-held personal state, native reminders and alerts when a device learns of new activity. Immediate delivery to a closed app is outside this proposal. Validate refresh and delivery limits in the phone trial.

### Sync decision

#### How should Mr Review sync progress and drafts between devices and recover after offline use or a restart?

**Q-22 · Closed, December 6, 2026.** The owner accepted REST plus live WebSocket updates from 01, persistent local caches, offline queues, cross-device progress and drafts, explicit handoff and restart recovery for v1. [R-28 through R-30](#requirements) share the [sync design](SYNC.md). Apple Push Notification service (APNs) moves to the roadmap. The exact cursor format, storage, refresh cadence and conflict controls are implementation proposals. Existing publication and resolution decisions stand.

### Visualization decisions

#### Which built-in protocol viewers and custom embeds should Mr Review support? Which tools should authors use to build them?

**Q-23 · Closed, December 6, 2026.** The owner selected built-in viewers through `.mrreview`, a common format for future types and TLA+ and PlusCal first. Explain how a protocol works and what changed. Step through counterexamples when available. Deliver [08](08-visualizations.md) after v1 under R-31–32. The exact TOML, parser coverage and evidence export are proposals.

**Q-24 · Closed, December 6, 2026.** The owner also selected arbitrary bundled HTML and JavaScript, embedded inline in plan Markdown or a PR description and optionally attached to diff files or folders. Use a visualization framework in a web view. This narrows X-03, X-05 and X-07 after v1 while preserving the native app decision. [09](09-custom-visualizations.md) owns R-33–34. Its placement after 08, manifest, activation controls and live authorization proposal await implementation evidence. Isolation is an acceptance condition.

**Q-25 · Closed, December 6, 2026.** The owner endorsed D3 for custom drawing and Dagre for automatic graph layout. Keep Mermaid for ordinary diagrams. Add Observable Plot only if a chart warrants it. Derive reusable helpers from the first viewer in [08](08-visualizations.md#build-the-shared-library-from-the-protocol-viewer) and teach authors through a skill and examples in [09](09-custom-visualizations.md#reuse-a-view-in-a-plan-or-pr). The sample calls are illustrative. This affects R-31 and R-33 after v1.

### Guidance decision

#### How should reviewers and agents capture guidance and apply it to the relevant implementation work?

**Q-26 · Closed, December 6, 2026.** The owner accepted [scoped guidance](#carry-guidance-into-implementation) for v1 and explicitly included agent authors. R-35–36 cover both. The distinction between citing an existing rule and proposing a new requirement is a design default. Check the wording and authority controls in 03–04 before implementation. No change to execution authorization or owner resolution.

### Service and persistence decision

#### Which language and persistence framework should Mr Review use for its app and Mac service?

**Q-27 · Closed, December 6, 2026.** The owner endorsed the Swift stack and chose SwiftData to reuse repository tooling. This settles the language and local persistence under R-23 and R-28–30. [01](01-reader.md#use-swift-for-the-service-and-cli) starts with Hummingbird. Confirm package versions, deployment support and exact schema boundaries during implementation. [05](05-tailscale.md) adds service supervision. [Q-32](#pre-release-scope) simplifies updates for personal use.

### App structure decision

#### Should both Mr Review app destinations follow Where’s module structure, startup pattern and styling conventions?

**Q-28 · Closed, December 6, 2026.** The owner chose Where’s general structure for both app destinations, including LifecycleKit startup, a Core and UI split and Broadway for custom styles. R-23 and R-24 apply throughout. The module paths and exact launch steps are proposals to verify in 01. [App structure](#app-structure)

### Shared tooling guidance

#### Which existing Stuff tools should Mr Review reuse for its About screen, launch diagnostics and snapshot tests?

**Q-29 · Closed, December 6, 2026.** The owner suggested CreditKit for About, Where’s launch-time Inspector and SnapshotKit for testing. Treat these as [implementation guidance](#shared-app-tooling) for the shared app. Revisit the proposed timing as each feature lands.

### Mac service guidance

#### Which existing repository patterns should the Mac mini service reuse for startup, process supervision and logging?

**Q-30 · Closed, December 6, 2026.** The owner asked to draw on the repository’s proven architecture for the Mac mini process. Apply that direction to R-02 and R-23. The [service structure](#mac-service-structure), library names, supervisor integration and logging choice are proposals to verify in 01.

### Final reader and history review

#### How should Mr Review organize its shared app, reuse capture inputs and distinguish plan review links from PR review links?

**Q-31 · Closed, December 6, 2026.** The owner accepted the readiness findings and the three PR changes. [Start with a library](https://github.com/kyleve/Stuff/pull/665#discussion_r4819233660), [group the product](https://github.com/kyleve/Stuff/pull/665#discussion_r4819236018) and [distinguish plan and PR links](https://github.com/kyleve/Stuff/pull/665#discussion_r4819123456). Apply one input map to reading and recording. Test Git helpers, stale explanations, divergent captures and CI evidence. This updates Q-08 and the proposed handoff format.

### Pre-release scope

#### How should personal installations handle version matching and local review state across breaking pre-release updates?

**Q-32 · Closed, December 6, 2026.** The owner accepts exact build matching and loss of private state on breaking changes for personal installations. The [pre-release policy](#pre-release-updates) supersedes the earlier migration and independent upgrade proposals. Explicit local reset with a loss warning is the proposed interaction. Keep ordinary offline recovery and durable review records.

**Q-32 amendment · December 8, 2026.** After the 0006 to 0011 upgrade required another code, the owner kept exact build matching and made pairing independent of disposable review data. Implement this in [06](06-api.md). Earlier releases retain their original reset behavior.

**Q-32 amendment · December 9, 2026 · Closed.** The owner chose one final pairing from 0011, independent downloads with exact API matching, separate trust storage and one explicit release command. This supersedes the proposed credential import and moves 06 ahead of 05a. See [release and recovery](06-api.md) for R-10 and R-29.

### Discussion and sign-off decisions

#### How should the reader handle uncertain placement, conflicting messages and changes to who answers? What should sign-off require after a rebase?

The owner answered these four questions in the December 6, 2026 review of phases 03 and 04. Each answer is integrated below. None blocks the first placement exercise.

| Decision | Owner choice and effect |
| --- | --- |
| Q-33 · Closed · What if exact placement fails? | Offer the paragraph and preserve the selected quote. [03 placement](03-discussion.md#what-survives-an-edit) refines R-05. |
| Q-34 · Closed · What if both devices send different versions? | Post the second as a follow-up in the same thread. [03 delivery](03-discussion.md#save-a-draft-or-queue-a-send) and [sync](SYNC.md#when-a-save-is-interrupted) distinguish retries, sends and private edits under R-06 and R-29–30. |
| Q-35 · Closed · Can a busy agent delay a transfer? | Move the question immediately, suppress the old answer and flag work in progress. [04 handoff](04-review.md#change-who-answers) refines Q-15 and R-19. |
| Q-36 · Closed · Does a rebase require another manual review? | Automatically repeat checks. Unchanged inputs can retain review evidence. The owner still resolves relevant threads, including answered or outdated ones. [04 sign-off](04-review.md#recheck-a-rebased-review) refines Q-02, Q-04 and R-08. |

### Compact review map decision

#### How can one strip show both the current reading position and progress through the review?

**Q-37 · Closed, December 6, 2026.** The owner chose the second of two interactive sketches because a single strip conveyed both distances in less space. Keep proportional segments, drag previews and jumps, the full map through filters, and visible changes after a push. Scrolling never marks a review. Apply the same idea to plans. [R-37](#requirements) starts with navigation in 4a and adds personal progress in 4d. The exact weighting, narrow targets and visual treatment remain design proposals for refinement. Nothing here blocks phases 3 or 4.

### Planning agent decision

#### Which agent should answer an immediate question, and when can it make edits?

**Q-38 · Closed, December 6, 2026.** The owner wants the agent that knows the project to answer questions. The first implementation could only interpret an excerpt. It could not explain a decision from the planning conversation or check a claim against the code. Use the Agent Client Protocol (ACP), starting with Codex. Fork the linked conversation for a read-only question. Resume the original for an explicitly requested batch when available. Make a fresh session an explicit choice. Apply this to [plans now](04-review.md#connect-the-planning-conversation) and [private PR questions later](04c-code-discussion.md#ask-about-code-in-private). This revises how we implement Q-15 and R-19. It leaves publication and resolution with their existing owners.

### Laptop first

#### How should the laptop reach the Mac mini before phone support is ready?

**Q-39 · Closed, December 7, 2026.** The owner explained in chat that the Mac mini is the server and the laptop runs the Mac app. This changes the order in Q-14. Bring private plan review forward under [05](05-tailscale.md) so the owner can use it to review 04a. Keep the full iPhone handoff after the inbox in [05a](05a-phone.md). See Q-07 for the subsequent pairing decision.

### Designing PR review

#### How should reviewers discover, read and resume PRs with associated plans? Which work belongs to the agent, the mini and the reader?

The owner requested the full PR review design on December 7, 2026. Decisions here come from that chat and the December 8 follow-up. Each choice blocked its linked behavior until review. See the [original review](#review-of-the-pr-workflow) and the [revised convention](#review-of-the-pr-convention). The implementation steps and test budgets are engineering proposals.

- **Q-40 · Closed.** Automatically list open PRs in enabled repositories and accept links. Keep each stack member separate. Start with a summary and continuous unified patch, with optional split on wide screens. Include flip, zoom, overlay and pixel differences. See [04a](04a-pr-reader.md#open-a-review-on-the-laptop) and [04e](04e-inbox.md#which-reviews-can-appear).
- **Q-41 · Reopened and closed December 8.** On December 7 the owner chose automatic checkout creation and safe advances. After reviewing the cost, the owner replaced that design in chat. Keep one conversation across PRs. The agent registers its checkout and reconciles Git. Separate planning PRs carry proposals and delivery records. Associated code PRs reference named revisions explicitly. [04a](04a-pr-reader.md#follow-a-plan-through-a-stack) owns the proposed Markdown format and workflow changes. [04e](04e-inbox.md#which-reviews-can-appear) groups by registration. This supersedes the earlier checkout design for R-14 and R-27.
- **Q-42 · Reopened and closed December 8.** The owner replaced copying an app-generated patch with [agent-authored rules](04b-diff-rules.md#change-a-rule-from-the-app). Preview the effect across the whole comparison. Each temporary override covers one file in one PR. Q-19 owns levels and storage.
- **Q-43 · Reopened and closed December 8.** Keep selective submission of private comments and replies, plus separate permitted resolve and reopen actions. The owner dropped combining drafts with an existing outside review. [Finish that review on GitHub](04c-code-discussion.md#finish-other-pending-reviews-on-github) so the app only recovers submissions it can account for.
- **Q-44 · Reopened and closed December 8.** The owner replaced the December 7 hunk decision with [whole-file review](04d-incremental-review.md#finish-a-file). Treat each rendered Markdown page as one file. If a file changes before the reviewer finishes, reopen its entire current diff even when individual hunks are unchanged. Keep the single action, folded count and remaining-first resume. This revises Q-20, R-26 and R-37. It leaves Q-37’s precise navigation intact.
- **Q-45 · Closed.** [Home](04e-inbox.md#find-the-next-pr) includes every open PR with remaining work, grouped by stack.
- **Q-46 · Closed.** Limit optional [alerts](04e-inbox.md#notifications-in-v1) to direct replies, decisions or failures needing the owner, and due reminders. Ordinary pushes stay quiet.
- **Q-47 · Closed December 8.** The owner accepted all five simplifications in chat and suggested a CLI or MCP. Limit rich PR plan reading to registrations (Q-41), delegate reusable edits (Q-42), separate outside submissions (Q-43), share one bookmark per device and review (Q-22) and derive Home from outstanding work without read flags (Q-45). Keep Q-46 alerts. These decisions govern 04a–04e and R-14–17, R-25, R-27 and R-30. The [proposal to start with the CLI](#tools-for-agents) for R-38 is an engineering choice. MCP can wait without blocking v1.

**Q-48 · Closed December 9, 2026.** After measuring multi-second waits on the mini, the owner approved [prepared reads](04f-performance.md) and requested execution now. Use conventional private HTTP caching, incremental refresh and selective device storage. Keep expensive source checks out of routine navigation. Retain strict checks for writes.

**Q-49 · Closed December 9, 2026.** The owner requested the [first visit changes](04f-performance.md#shorten-the-first-visit). Keep the architecture. Reuse exact Git objects, let requested work proceed alongside discovery and prepare one text patch. The owner chose to rely on the mini’s persistent store and skip local imports.

### Moving through a review

#### How should links, keyboard actions and file decisions move a reviewer through a PR without losing unfinished work?

The owner answered these in chat on December 9, 2026 while refining [07](07-ios.md). They settle the interaction choices for the reader. The physical trial remains open.

- **Q-50 · Closed.** A Mac link should bring forward an exact destination already on screen. Otherwise give it a new window so the current work stays put. See [link routing](07-ios.md#open-a-review-from-chat) for R-12 and R-30.
- **Q-51 · Closed.** Keep both the inbox and this review’s navigator visible where they fit. Hide the inbox first as the window narrows so the file list, change and reply can stay together. See the [width comparison](07-ios.md#keep-the-diff-in-view) for R-24 and R-27.
- **Q-52 · Closed.** Offer native menu shortcuts and single keys such as J and K in the focused Mac reader. Leave typing alone. See [keyboard behavior](07-ios.md#review-from-the-keyboard) for R-24 and R-37.
- **Q-53 · Closed.** Marking or skipping should move directly to the next remaining file. A separate advance action on every file would slow a long review. Keep whole-file decisions from Q-44. See the [advance rule](07-ios.md#move-after-a-decision) for R-26.

The owner settled three follow-up cases in the same discussion.

- **Q-54 · Closed · R-26.** [Advance after saving locally](07-ios.md#when-to-move). Queue the upload and move immediately so a poor connection never stalls reading. Show a later rejection beside the affected item without moving the current window.
- **Q-55 · Closed · R-26.** [Advance on plan pages](07-ios.md#move-after-a-decision) exactly as on code files. The whole page is the unit of review.
- **Q-56 · Closed · R-12.** For a [link naming only the PR](07-ios.md#open-a-review-from-chat), bring forward a window showing its verified current comparison and preserve the reading position. Open a new window if there is no verified match. This keeps an older or uncertain comparison available.

### Inputs for the first custom figure

#### Can the first custom figure use bundled data, or does it need the exact PR diff?

**Q-57 · Closed, December 10, 2026 · R-31–34.** The owner selected 08 and 09 for refinement while installed v1 checks remain open. For the first custom figure, the owner chose bundled data. Add exact, separately declared diff inputs afterward. File and folder placement alone gives a figure no access to source.

### Watch the protocol operate

#### How should reviewers play back successful runs and counterexamples?

**Q-58 · Closed, December 11, 2026 · R-32.** The owner approved Play/Pause and one recorded successful execution alongside the broken case. In both examples recording permission is granted and Enable is followed by Disable. A reviewer can follow the late result through to its effect on the recorder and UI.

### Test both ends of a review

#### Which interactions should the first two-device tests demonstrate?

**Q-59 · Closed, December 18, 2026 · R-40–41.** In chat the owner chose a readable Swift harness with two examples first, followed by full coverage. We interpret coverage as every implemented shared behavior and its applicable failure and recovery paths. The proposed API and test target can change as we learn from the examples. Future integrations enter scope when implemented.

### Keep the real client and server in the test

#### How can tests replace external dependencies and still exercise the real client, server and wire format?

**Q-60 · Closed, December 18, 2026 · R-40–41 and X-08.** The owner approved real request and response conversion and dependency injection in chat. Replace revision 24’s typed connection with in-memory HTTP. Keep the examples readable, the fake implementations in the test target and production behavior unchanged. Small changes to expose dependencies and share existing routes are in scope. No public API change is needed.

### Keep test runs independent

#### How should tests protect other runs and reclaim temporary data after a crash?

**Q-61 · Closed, December 18, 2026 · R-42 and X-08.** The owner requested verified cleanup, isolation and recovery after an interrupted run. [08b](08b-test-world.md#leave-the-next-test-a-clean-slate) owns this work inside `ReviewTestWorld.run`. The proposed lock and directory layout are implementation choices. [08c](08c-sync-coverage.md#finish-the-phase) keeps the checks as scenarios grow. Cleaning the live library or unrelated temporary files is outside scope.

### Diagnose a failing test

#### Which tools should help reproduce a failed test and explain why it failed?

**Q-62 · Closed, December 18, 2026 · R-43–45 and X-08.** The owner selected all five deterministic additions in chat. [08b](08b-test-world.md#explain-a-failure-after-teardown) owns the readable timeline, replay and work budgets. [08c](08c-sync-coverage.md#catch-a-failure-that-disappears) owns continuous checks, reusable reviews and the interactive viewer. This brings playback forward from the later visualization idea. A local data file keeps playback independent of 09. The developer entry point is a proposed design choice.

The owner deferred randomized actions and automatic shortening of failing runs. Revisit those together under [STU-368](https://linear.app/kve/issue/STU-368) and [STU-369](https://linear.app/kve/issue/STU-369) after 08c demonstrates deterministic replay. Neither gates the current work.

### Cover the rest of review sync

#### How should the tests cover the remaining sync operations, and which defects can the agent fix immediately?

**Q-63 · Closed, December 18, 2026 · 08c, R-41–45.** The owner approved the six-step sequence and [defect rule](08c-sync-coverage.md#when-a-test-finds-a-product-defect) in chat. During authorized implementation, fix clear violations of agreed behavior with regression tests. Ask before deciding ambiguous behavior or making a significant architectural change. This replaces the requirement to ask about every product defect. Run critical scenarios on every applicable change and keep expensive stress and performance runs separate. This decision settles scope for planning only.

## Change log

- **December 18 · [Cover shared behavior](08c-sync-coverage.md).** The owner approved a checked inventory, overlapping actions and the order of the six steps. One URL can carry several operations, and a successful retry can hide a temporary duplicate. [Q-63](#cover-the-rest-of-review-sync) lets straightforward fixes travel with their tests.
- **December 18 · [Keep recordings on failure](08b-test-world.md#retrieve-the-recording-from-ci).** The owner agreed in chat to retire the successful-run upload check. Local replay covers synthetic failures, and the Mac job has delivered two real failure recordings.
- **December 18 · Catch a failure before it disappears.** Added [recording and work counts](08b-test-world.md#explain-a-failure-after-teardown) and [continuous checks, shared fixtures and playback](08c-sync-coverage.md#catch-a-failure-that-disappears). A final screen can hide a duplicate or an unnecessary refresh. [Q-62](#diagnose-a-failing-test) keeps the tests scripted.
- **December 18 · Clean up between runs.** Added [08b cleanup checks](08b-test-world.md#prove-cleanup-works) and [08c follow-up checks](08c-sync-coverage.md#finish-the-phase). A normal teardown alone cannot recover a crashed runner’s checkout or prove disk use stays bounded.

- **December 18 · Exercise the production HTTP path.** Updated [08b](08b-test-world.md#send-the-actual-http-messages) to carry bytes and damage a real receipt. Added [08c checks](08c-sync-coverage.md#check-the-exchange) for request and response failures that a fake returning Swift values would miss.

- **December 18 · Test the phone, Mac and mini together.** Added [08b](08b-test-world.md) to reproduce a lost save reply and a missed update. Added [08c](08c-sync-coverage.md) to find untested handoffs and replay ordering failures. Updated the next step because the demo is already live.

- **December 11 · Review the same example after each update.** Added [08a](08a-demo-pr.md) so the owner can try shipped features together and link a reproducible example when iterating on #714.
- **December 11 · Watch the protocol operate.** The playback controls and successful recording in [08](08-visualizations.md#watch-a-recorded-run) let reviewers learn the current behavior before exploring the failure.

- **December 10 · Make the two viewer proposals implementable.** Use the pinned model in #263 to define the common format, source links and trace evidence. Deliver the custom download example with its own data before exposing selected diff inputs. Keep the installed v1 trial on the schedule.

- **Make the page easier to read.** After seeing the phase 07 layout, the owner approved the [reader redesign](07-ios.md#read-the-page-and-keep-the-discussion-beside-it). The page uses adjustable serif prose. The sidebars keep navigation and conversation close by. A reviewer can fold noisy edits and mark or skip a whole file or page from the bottom of the reader. The device trial still needs to check these controls.

- **December 9 · Implement navigation before the device trial.** The owner requested [07](07-ios.md#implementation-and-checks). The app now keeps the selected change and an unfinished reply together as the window narrows. A short last file can be fully visible below another file, so review actions follow the selected destination while it remains visible. General PR links ask the mini for a fresh comparison. Normal inbox reads still use the fast path. Keep the installed checks open.

- **December 9 · Keep your place during a review.** The owner chose the device checks, Mac columns, link behavior, keyboard navigation and automatic advance in [07](07-ios.md). [05a](05a-phone.md) now collects evidence for that design. Phase 06 still owns the scheduled upgrade.

- **December 9 · Reuse InstallerKit.** The owner simplified the phone step in [06](06-api.md#ship-a-selected-commit). Keep the shared publication label and existing signing rules. Mac updates can proceed independently.

- **December 9 · Ship app fixes independently.** The owner agreed to move [06](06-api.md) ahead of the phone trial. A UI change no longer needs a coordinated service update under the proposed rules. Preserve private work and rehearse recovery before touching the installed devices.

- **One ongoing Mr Review PR.** The owner consolidated the experimental app, service and plans on `codex/mr-review`. Continue there across phases. Earlier PR links preserve the original reviews and named proposals. Closing a PR does not resolve its discussion. Retire the #696 InstallerKit listing, keep its historical releases and leave the combined PR unlabeled until a release is requested.

- **December 9 · Measure the first visit.** The [matched runs](04f-performance.md#first-visit-results) distinguish a neighboring PR, a prepared comparison and an empty store. The first two benefit from work the mini has already done.

- **December 9 · Shorten the first visit.** Q-49 extends R-39 above #709. The mini spent most of a fresh open acquiring history. Even with that history present, another PR could delay the one you picked.

- **December 9 · Measure the implemented reader.** The [04f results](04f-performance.md#what-the-mini-measured) separate cold GitHub work, prepared reads and device checks. Sharing exact patches also removes repeated Git work when two readers open the same file.

- **December 9 · Open saved reviews immediately.** Q-48 adds 04f before the phone trial. The mini can prepare the same comparison once for both devices. Keep the shipped phases tied to their original revisions.

- **December 8 · Keep devices paired through a review data reset.** The owner wants to change pre-release storage without reconnecting every device. Q-32 now separates trust from review data. Phase 06 must show that a phone can reconnect without replaying a reply the mini already accepted.

- **December 8 · Move the mini and both downloads to 0011.** The owner requested the upgrade so the laptop and phone can review the same work. The [installed service](05-tailscale.md#installed-service) kept the checkout and retired the old pairing. The [phone rollout](05a-phone.md#first-phone-download) records what shipped and what still needs a device.

- **Prepare the first phone download.** The owner asked to publish the existing 0011 app ahead of the full phone trial. The [delivery checkpoint](05a-phone.md#first-phone-download) separates public installation from the later private service upgrade. The trial and acceptance criteria stay open.

- **Implement PR review.** The owner moved installed trials to acceptance so implementation could proceed in order. Each phase now links its PR, checks and remaining trials. The proposal is still revision twelve. These edits record execution without changing the requested behavior.

- **2026-12-08 · Keep common decisions in the reader.** Q-47 removes a second plan loader, settings editor, combined GitHub submission, window replication and unread tracking. Extend the mini’s commands so an agent can prepare changes and show their effects. Updated the phone trials and inbox illustration to match.

- **2026-12-08 · Review whole files.** Q-44 removes partial marks and matching individual hunks across pushes. The new map counts files, the return example shows an interrupted review, and the inbox and phone checks use the same rule.

- **2026-12-08 · Give each plan one conversation.** Revised Q-41 so the agent handles branch changes during a requested pass. The reader can open the exact proposal from any associated code PR without maintaining its own writable copy. Earlier mixed PRs stay intact. Incremental review remains a separate discussion.

- **2026-12-07 · Design the full PR workflow.** The laptop now reopens a plan. The owner asked to work through all five PR deliveries before implementation. [Q-40 onward](#designing-pr-review) connect the choice of patch, destination for a comment, personal marks and what comes back on Home. The original discussion phase stays in progress.

- **2026-12-07 · Review from the laptop first.** Updated the dependency order, private access diagram, sync and acceptance checks for [Q-39](#laptop-first). The original same-Mac tests still cover loopback. They provide no evidence of a working laptop connection.

- **2026-12-06** · Q-38 replaces the excerpt-only worker in 04. The conversation diagram explains what reaches each agent and how a reply returns. The 04c outline keeps code discussion private when we reuse this connection.

- **2026-12-06 · Initial proposal.** The owner's request adds visual reading, inline review, explained history and a completion gate to the planning skill. Discovery narrowed the first delivery to a local reader with owner resolution and requested batches. The proposed series-wide revisions preserve links across numbered plans. The original request and both answer rounds are summarized above. Storage layout, command names, order and sketch are design proposals.
- **2026-12-06 · Private review from other devices.** The owner already has an always-on Mac mini and Tailscale. Added 05–07 so the browser can reach the original checkout first, then a stable API can support an installed client. Revised X-01 and added X-04 to keep the public network and a second writable store out of scope. The phase split and iPhone-first design are proposals.
- **2026-12-06 · Open the change from chat.** The owner requested a link whenever an agent changes a plan and iOS registration to open that review. Added R-12 across handoff, navigation and app delivery. The owner explicitly chose to keep both changes in this plan for later implementation. The later naming decision sets the app link label and proposed scheme.
- **2026-12-06 · Review code alongside the plan.** Added the PR view, reversible diff rules and discussion outlines. The example uses real changes from #539 to show why a whole-file rule alone can lose useful detail. Integrated the five owner decisions above. The later Tailscale, API and iOS outlines now cover both workflows. The original plan discussion and completion rules remain in force.
- **2026-12-06 · Name the tool Mr Review.** Applied the owner’s name to the web and app experience, diagrams and chat handoffs. Updated the [technical identifiers](#product-name-and-identifiers) and command examples together. Kept the reviewed plan directory and filenames stable so existing links still work.
- **2026-12-06 · Ask while reading.** The owner wanted an answer without first submitting all outstanding comments. Added a per-message choice, a local worker for replies and a way to queue the resulting change in context. Extended the private code, Tailscale and iOS outlines. X-02 and X-04 now allow this narrow action. Immediate edits remain outside the rollout.
- **2026-12-06 · Highlight review focus.** Added real review questions above, a matched illustration and guidance for authoring, mapping and testing highlights. Start plan focus in 01 so readers can use it before discussion exists. Preserve it in 02, carry it into PR review and keep collapsed content reachable on every client. The change gives reviewers a starting point while retaining complete review and sign-off checks.
- **2026-12-06 · One app and API.** Moved the API, app target and scheme registration into 01 to remove the separate web UI. Reworked 05–07 around pairing, compatibility and delivery. Replaced the browser fallback with a source link and a paste action. Kept the plan files, discussion rules, PR features and Tailscale boundary.
- **2026-12-06 · Native Liquid Glass.** Added the owner’s control requirement across platforms. The sketches describe content, highlights and workflows. Validate navigation, materials and accessibility in the actual app.
- **2026-12-06 · Share review settings and preserve diff order.** Moved reusable rules into inherited repository configuration. Replaced the earlier private rule library with temporary PR overrides. Added four levels, a matched illustration and a nested example so reviewers can see how much context each rule keeps. This changes the review design in 04b. The example policies are illustrative and install no defaults in Stuff.
- **2026-12-06 · Resume a review.** A single comparison since the last visit can hide work the reviewer never reached. Added 04d to remember progress per item, carried it through pairing, upgrades and delivery, and separated the other ideas into the roadmap to keep this release bounded.
- **2026-12-06 · Make the inbox home in v1.** The owner needs a starting point across reviews. Moved the inbox from the roadmap into 04e after progress tracking, clarified discovery and added cross-device checks. Six possibilities remain outside the release.
- **2026-12-06 · Keep both apps in sync.** Switching devices should preserve the exact review and unfinished work. Start incremental REST recovery and socket hints in 01. Add queued writes, draft sharing and explicit handoff alongside the features they serve. Keep private access in 05 and defer APNs.
- **2026-12-06 · Explain a change visually after v1.** A folder can hold the evidence needed to read a single changed file. Added built-in views, a measured TLA+ example and a separate path for authors to bundle interactive explanations. Kept the v1 boundary and native review shell.
- **2026-12-06 · Reuse the protocol viewer’s drawing tools.** Selected local libraries so authors can share interactions without copying dependencies into each diff. Pin the release used by a figure so an app update cannot silently change an older review.
- **2026-12-06 · Keep instructions after discussion closes.** Added reviewer and agent guidance to 03–04 and carried it through handoff and completion. A later agent can distinguish a useful lead from an agreed constraint and see where each came from. Aligned 01–04 with [the merged CI policy](https://github.com/kyleve/Stuff/pull/666) so checking review records can stay lightweight on documentation changes.
- **2026-12-06 · Share Swift code and reuse SwiftData tooling.** Chose Swift for the service and CLI. Mapped private state to separate SwiftData stores and documented how to inspect them, recover interrupted saves and upgrade devices independently. Git and GitHub retain their review records.
- **2026-12-06 · Group illustrations.** Moved the diagrams into `illustrations/` so the plan directory is easier to scan. The artwork is unchanged.
- **2026-12-06 · Follow Where’s app structure.** Assigned startup to LifecycleKit, client services to Core and presentation to UI. Added Broadway styling, window ownership and checks for offline launch, trait changes and native controls on both platforms.
- **2026-12-06 · Stage the shared app tooling.** Share preview and test examples from the first screen. Extend debug inspection as local state grows. Keep credits current from the first build so the About screen can wait.
- **2026-12-06 · Design the Mac process.** App requests and agent commands need the same decisions even when the listener is stopped. Added shared Mac operations, startup and shutdown ownership, scoped change notifications and checks for competing processes.
- **2026-12-06 · Group the product.** Group the app, libraries and Mac tools in one directory with a thin public launcher at the root. The [product directory](../../Apple/Apps/MrReview/README.md) moved from the repository root to `Apple/Apps` during the repository reorganization.
- **2026-12-06 · Apply the readiness review.** Start the service once per checkout so new plans can be opened from chat. Give plans and PRs distinct routes. Bind explanations to reviewed bytes and preserve both sides of a history fork.
- **2026-12-06 · Simplify pre-release updates.** With only the owner’s devices to update, require matching builds. Replace migration work with a short mismatch and reset rehearsal. Preserve the records people can read in Git and GitHub.
- **2026-12-06 · Read and compare real reviews.** Recorded what worked in the signed reader and what a second capture costs. Refined 03 and 04 around a failure the history work makes concrete. A write can succeed even if the caller never receives the answer. Both the next device and an agent working with the service stopped need to recover the same decision.
- **2026-12-06 · Keep the conversation intact.** [Q-33–36](#discussion-and-sign-off-decisions) cover four places where an edit or retry could lose a reviewer’s intent. Updated placement, shared sends, assignment and sign-off checks in 03, 04 and the sync design.
- **2026-12-06 · Make the next two phases easier to judge.** The owner found the design hard to review even after splitting out [the planning PR for phases 3 and 4](https://github.com/kyleve/Stuff/pull/672). Reorganized both pages around the choices a reviewer faces. Kept the implementation checks and decision references available after the walkthroughs.
- **2026-12-06 · One compact review map.** Following [the layout choice](#compact-review-map-decision), added navigation to 4a and progress to 4d. The [before and after example](04d-incremental-review.md#read-the-review-map) keeps the reading position fixed while two earlier changes return.
- **2026-12-06 · Review each feature once.** Consolidated the planning changes and separated batch review from the Codex integration. The original on-device experiment survives in the decision history. Its limited context ruled it out for the reader.

- **Owner pairing** · The owner requested implementation after revising 05. One code enrolls one installation with full access. Dropping roles simplifies recovery and makes it especially important to warn the owner before connecting a new device.

## Planning checkpoint

**December 18, 2026 · [Execute 08c](08c-sync-coverage.md#execution).** The owner asked to implement revision 28 after both 08b examples passed. Codex checked the paired library and [#714](https://github.com/kyleve/Stuff/pull/714) at `a0d019eb9`, then integrated the inventory, recovery, fixtures and viewer on `codex/mr-review` through [`c75097c56`](https://github.com/kyleve/Stuff/commit/c75097c5674624264ca6099c3cd5e19dc1dcc051). A damaged transfer now fails before entering the cache. The six steps have local evidence. Recheck the Mac job, paired review and GitHub feedback before sign-off. Installed trials stay with the owning phases.

**December 18, 2026 · [Expand 08c](08c-sync-coverage.md).** The owner agreed in chat to six steps and a rule for fixing clear defects. Plan revision only. Codex checked revision 27 against the paired checkout and [#714](https://github.com/kyleve/Stuff/pull/714) at `4e879f9fe`. Integrated [Q-63](#cover-the-rest-of-review-sync) and completed both [review passes](#plan-review). The proposal is ready for review on #714. Before starting step 1, follow the [08c resume point](08c-sync-coverage.md#finish-the-phase). Implementation requires a separate request.

**December 18, 2026 · [08b implementation and checks](08b-test-world.md#execution).** The owner requested revision 27 in chat. Codex verified the paired plan and [#714](https://github.com/kyleve/Stuff/pull/714) at `3988c5d82` and led delivery on `codex/mr-review` in the `mr-review-pr-reader` worktree. The transport, isolation and recording workers returned their code and checks to Codex. The [host examples](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorldTests.swift) passed, including lost replies, a missed update and the conditional read budget. The [CI handoff](08b-test-world.md#failure-only-uploads) is verified. Owner acceptance for 08b remains open.

**December 18, 2026 · Diagnose a failing review test.** The owner chose all five deterministic additions in chat and deferred randomized testing. Verified #714 and the paired checkout at revision 26. Reviewed the [recording and work budgets](08b-test-world.md#explain-a-failure-after-teardown) and the [continuous checks, playback and fixtures](08c-sync-coverage.md#catch-a-failure-that-disappears). Publish the named revision in #714 and mirror it to the paired plan. Planning only, as confirmed by the owner. When requested, start with [08b’s host test](08b-test-world.md#build-and-verify). Expand 08c after the examples, recording, measurement and cleanup checks pass.

**December 18, 2026 · Test cleanup.** The owner requested a plan revision in chat after discussing isolation and disk use. Checked #714 and the paired checkout at revision 25. Drafted teardown, isolation and crash recovery in 08b and kept those checks in 08c. Both review passes are complete. Publish the named plan in #714 and mirror it to the paired checkout. [08b](08b-test-world.md#build-and-verify) is ready. Keep [08c](08c-sync-coverage.md#finish-the-phase) in outline until the examples and cleanup checks pass. No implementation requested.

**December 18, 2026 · Revise the test connection.** The owner requested real encoding and decoding plus injected dependencies in chat. Checked #714 and the paired plan at revision 24. Reviewed [08b](08b-test-world.md#inject-the-connection) and the [08c outline](08c-sync-coverage.md#check-the-exchange). Hand off the named revision in #714 and the paired checkout. Planning only. When authorized, begin with the [host test](08b-test-world.md#build-and-verify).

**December 18, 2026 · Planning tests across devices.** The owner requested two plan phases in chat. Codex checked the paired plan and the client, server and transport tests at `52239e4ed`. Both review passes are complete. [08b](08b-test-world.md#build-and-verify) is ready and [08c](08c-sync-coverage.md#finish-the-phase) awaits evidence from both examples. Hand off the named proposal on #714 and in the paired checkout. This request covers planning only. On implementation approval, start with the native Mac compilation check.

**Continue in the [single Mr Review PR](https://github.com/kyleve/Stuff/pulls?q=is%3Apr+head%3Acodex%2Fmr-review).** Append commits to `codex/mr-review` for this experiment, including plan changes. Keep the paired discussion checkout on its existing branch and mirror plan changes there without committing them. Treat the stack links below as history.

**Demo execution · December 11.** Visit A is live in the [standing demo #715](https://github.com/kyleve/Stuff/pull/715) at [c63ea385d](https://github.com/kyleve/Stuff/commit/c63ea385d05aaa25476a070e18b0f7fd1bff0a2e). The mini resolved both code focus links and the registered plan. Both snapshot versions load. The model viewer has a successful late-permission witness and the counterexample in which a late start publishes On after the recorder stops. The owner can now mark the replay and dark Paused snapshot, then open the model README and leave it unfinished. After those marks sync, edit the replay and README on the same branch, update the focus links, capture and import evidence for that head, and verify Resume on the owner’s devices. Preserve the first comparison. [Phase 08a](08a-demo-pr.md) stays in execution through the return visit.

**Demo PR proposal · December 11.** The owner requested a plan step for a separate demo into `main`. [08a](08a-demo-pr.md) describes the sample, the two review visits and how to reuse the PR. The demo awaits a request to execute. Product work and this proposal stay on #714.

**Phase 08 execution · December 11.** Codex implemented revision 22 on `codex/mr-review`. The [verification record](08-visualizations.md#execution-and-verification) covers both Git revisions of #263, six model cases, a separately recorded successful execution and playback in Catalyst and the iPhone simulator. The owner’s installed Mac and iPhone trial, including VoiceOver, remains open. The [next feature](09-custom-visualizations.md) stays draft.

**Prior planning handoff · December 11.** The owner asked what it takes to implement 08 and 09. Codex owns the proposal, review and handoff on `codex/mr-review`. Start with a read-only comparison of the two #263 trees. Then capture and replay the [successful and broken runs](08-visualizations.md#watch-a-recorded-run) under Q-58. Use the resulting format for the custom interruption example. [Q-57](#inputs-for-the-first-custom-figure) fixes its initial data scope. No viewer or isolation trial has shipped in this planning pass.

**Keep the installed checks open.** The 0013 switch happened and both devices have opened a private review. Use the existing pairings for [05a](05a-phone.md), the outstanding [06 recovery checks](06-api.md#evidence-before-moving-on), the [07 hardware checks](07-ios.md#verify-installation-and-updates) and the [04f measurements](04f-performance.md#first-visit-results).

**PR review implementation.** The owner requested 04a through 04e against revision twelve in [#687](https://github.com/kyleve/Stuff/pull/687). Codex coordinated the service, client and UI changes in the Mr Review reader worktree, ran the checks and published one draft per phase. The owner approved the dependent rebase after CI exposed two issues. The five review features come together in [#693](https://github.com/kyleve/Stuff/pull/693) at [944c9982a](https://github.com/kyleve/Stuff/commit/944c9982ac662d9199624d891a85d218091ce8c6). The coordinator keeps the paired copy of these notes uncommitted.

| Read in order | What to verify | Evidence and remaining trials |
| --- | --- | --- |
| [#689](https://github.com/kyleve/Stuff/pull/689) | Open the exact diff and its registered plan | [Reader](04a-pr-reader.md#progress-and-resume) |
| [#690](https://github.com/kyleve/Stuff/pull/690) | Reveal changes hidden by repository rules | [Rules](04b-diff-rules.md#progress-and-resume) |
| [#691](https://github.com/kyleve/Stuff/pull/691) | Submit selected feedback and recover an uncertain send | [Discussion](04c-code-discussion.md#progress-and-resume) |
| [#692](https://github.com/kyleve/Stuff/pull/692) | Resume after a push or an interrupted review | [Progress](04d-incremental-review.md#progress-and-resume) |
| [#693](https://github.com/kyleve/Stuff/pull/693) | Find work across plans, PRs and devices | [Home](04e-inbox.md#progress-and-resume) |

**Keep acceptance open.** The earlier laptop pairing and relaunch passed on 0006. Repeat those checks on the next installation and finish the [laptop trials](05-tailscale.md#resume-point), including off-LAN use, logout, reboot and recovery. Exercise the phase checklists on the laptop. Carry phone checks into 05a.

The paired checkout reported twelve revisions and no local threads or guidance at this check. GitHub still had three answered threads awaiting resolution on [#665](https://github.com/kyleve/Stuff/pull/665) and an open hosting thread on [#686](https://github.com/kyleve/Stuff/pull/686). Only the owner resolves review threads. Check every linked review again before sign-off, including the implementation screenshots and any new feedback. No clearance or completion was claimed.

**Earlier checkpoints** follow in reverse order.

- **December 8 · Simplify the review loop.** The owner accepted five changes and suggested tools agents can call. Integrated Q-47 across 04a–04e and the device checks. Both reviews are complete. Hand off the named proposal on #687 and refresh the paired copy. Next, review the proposed CLI with the owner. Implementation awaits a separate request.

- **December 8 · Simplify incremental review.** The owner chose whole files in chat. Revised Q-44, 04d and dependent checks. Precise navigation and comment anchors remain. Published revision eleven on #687.

- **December 8 · PR convention ready for review.** The owner accepted a structured PR workflow in chat. Revised Q-41 to replace automatic checkout management with agent registration. Both design reviews are complete. [#687](https://github.com/kyleve/Stuff/pull/687) owns this revision. The planning skill changes belong to 04a implementation.

- **December 7 · Design ready for owner review.** The owner requested refinement of 04a through 04e in chat. The laptop reopened the library, which let us design the whole journey. The [initial seven decisions](#designing-pr-review) are integrated. Ready means the steps are specified. Implementation awaits a separate request, acceptance of 05 and each preceding delivery.
- **Where to review** · Publish this proposal above [#686](https://github.com/kyleve/Stuff/pull/686) on `codex/mr-review-pr-plan`. At the owner’s request copy the same pages and named history to the paired [#685 checkout](05-tailscale.md#installed-service) without committing there. Reconcile new comments from that checkout onto the planning branch before any later publication. Keep the pairing on its registered branch. Local discussion and guidance were empty at the start of this pass.
- **Earlier execution stays open.** Continue the [installed discussion review](03-discussion.md#implementation-and-review-evidence), [batch checks](04-review.md#implementation-and-review-evidence) and [laptop checks](05-tailscale.md#resume-point). The earlier plan review is [#672](https://github.com/kyleve/Stuff/pull/672). Implementation reviews are [#676](https://github.com/kyleve/Stuff/pull/676), [#677](https://github.com/kyleve/Stuff/pull/677), [#678](https://github.com/kyleve/Stuff/pull/678), [#684](https://github.com/kyleve/Stuff/pull/684) and [#685](https://github.com/kyleve/Stuff/pull/685). Keep Ask now off unless the owner opts into the [Codex walkthrough](04-review.md#codex-integration-evidence).
- **Before sign-off** · Recheck all sources through the [decision checks](../../Apple/Apps/MrReview/Tools/Clearance.md). Earlier review flagged three answered threads for the owner on [URLs](https://github.com/kyleve/Stuff/pull/665#discussion_r4819123456), [serving the library](https://github.com/kyleve/Stuff/pull/665#discussion_r4819233660) and [file layout](https://github.com/kyleve/Stuff/pull/665#discussion_r4819236018). This design pass claims no clearance.
- **Tracking** · Keep [STU-368](https://linear.app/kve/issue/STU-368) for plan review, [STU-369](https://linear.app/kve/issue/STU-369) for PR review and [STU-370](https://linear.app/kve/issue/STU-370) and [STU-371](https://linear.app/kve/issue/STU-371) for the post-v1 viewers.

## Plan review

**December 18, 2026 · [Cover review sync](08c-sync-coverage.md).** Reviewed 08c, the 08b handoff and the overview against `4e879f9fe` and [Q-63](#cover-the-rest-of-review-sync).

- **Readability.** An independent reader mistook pending GitHub IDs for proof of publication. Separated those steps and compared retries, a second device sending the same version and independent drafts with the same words. The reader verified the three outcomes. Clarified the final cancellation check.
- **Technical feasibility.** A second reviewer found that counting only operation IDs could miss duplicate posts. Linked attempts to the shared draft version. Split the seven model cases, distinguished device bookkeeping from review changes and added a guard for actions sharing a route. Rechecked these fixes against the client, router, models and plan links. Checked the timeline at 340 and 720 points. This review covers the proposal. The new tests and viewer have not run.

**December 18, 2026 · Diagnose a failing review test.** Reviewed the overview, 08b and the 08c outline against `41497a01f` and [Q-62](#diagnose-a-failing-test).

- **Readability.** An independent reader asked how the reconnect delay elapses and why two seven-step examples disagreed. Named the signal controls, clarified the separate GitHub case and aligned the text report with the sketch. The reader confirmed all seven steps, the CI handoff and offline playback now read clearly.
- **Technical feasibility.** A second reviewer found a missing handoff from the Swift test process to the Mac job. Required a downloaded recording to reproduce the failure after teardown. Rechecked the runner, collection path and UI boundary. Checked the illustration and existing sequence diagrams at 360 and 820 pixels. Replay controls test inputs only. The production protocol and its models stay unchanged. No harness, measurements or viewer have been implemented in this revision.

**December 18, 2026 · Test isolation.** Reviewed the overview, 08b and 08c against `3be2486c7` and [Q-61](#questions-and-resolutions).

- **Readability.** An independent reader identified the gap between creating a directory and recording ownership. Put the lock file first and explained recovery when only that file exists. The reader confirmed the revised order, the retry timing and the R-17 coverage example.
- **Technical feasibility.** A second reviewer checked the revised design against the fixtures and service lifecycle. Added the surviving helper case and clarified how a failed removal stays recoverable. Rechecked the two cases, focus links and existing diagrams. These are test-only controls. The production sync rules and protocol models are unchanged. Execution, crash trials and disk measurements remain open.

**December 18, 2026 · In-memory HTTP.** Reviewed the overview, 08b and the 08c outline against `93e6ad667` and [Q-60](#questions-and-resolutions). This replaces the typed connection in revision 24.

- **Readability.** An independent reader had to infer when both readers subscribe and when GitHub assigns comment IDs. Named both setup steps and compared identical text under different IDs. The reader confirmed the distinction on a second pass.
- **Technical feasibility.** A second reviewer checked the production request paths and Hummingbird 2.29.0. Specified per-request address handling, separated test fixes from product changes and checked the file list for the live test. Rechecked scope, links and both diagrams at 360 and 820 pixels. This was source review. Compilation and real exchanges remain implementation checks.

**December 18, 2026 · Two-device tests.** Reviewed the overview, [08b](08b-test-world.md) and the [08c outline](08c-sync-coverage.md) against source `52239e4ed` and the owner’s request in [Q-59](#questions-and-resolutions).

- **Readability.** An independent first reader could not tell which response was lost or whether the phone retried. Named the sender and recipient, showed the durable post before retry and compared two GitHub receipt checks. The reader rechecked the examples and could distinguish all three failures.
- **Technical feasibility.** A separate reviewer traced the session, catalog, GitHub submission and package boundaries. Preserved pairing during network loss, separated the mini’s check from the device poll, and counted each original GitHub operation. Updated the historical model note and kept installed trials with product changes. The reviewer rechecked the revised steps. Checked focus links and rendered the sequence at 360 and 820 pixels. The proposed Swift has not been compiled or run. The first build tests the package boundary.

December 11, 2026 · Reviewed the [standing demo PR](08a-demo-pr.md) against the deployed reader at `ec2167e60`. The readability pass separated one-time author setup from the tour and made both expected playback outcomes explicit. Technical review checked the distinction between proposed and active rules, the need for fresh focus links and checker evidence on each head, and the initial mark required for incremental review. The demo awaits execution.

December 11, 2026 · Reviewed the playback revision against `17a966f28`. The independent readability pass clarified that permission refers to recording. The technical review traced the successful schedule through late rejection and completion in the current model. The existing shorter witness and the bounded pass are recorded separately. Capturing the full successful execution and testing playback on both platforms belong to phase 08.

December 10, 2026 · Reviewed phases 08 and 09 against the reader at `8064a88ac`. The independent readability pass clarified the difference between comparing source and playing a recorded trace, and made the sample download outcome explicit. The technical pass verified the two changed files, six unchanged case configurations and source locations in #263. It identified two missing checks. Open unchanged context read-only, and keep archived figures out of current PR attachments. The revised plan also uses one input inventory for both live and historical figures. Phase 08 is ready for implementation. Phase 09 stays draft while the common format and platform isolation are unverified. No viewer implementation or device acceptance is claimed here.

### Review of Mac navigation and device coverage

December 9, 2026 · Reviewed the phase 07 proposal, phone trial and overview against `d84cfb14b`. The owner settled the remaining questions about offline movement, plan pages and general PR links during review. Applied those answers throughout the draft.

An independent readability pass found that pairing appeared to happen twice and the fate of a rejected mark was unclear. Rechecked the revised sequence and the worked example. It now follows the same files from an offline mark to an issue the reviewer can reopen.

A separate technical pass found that the current map stops at files, in-app links can pass through the external handler and a receipt can arrive before the updated file list. The draft adds a two-hunk keyboard test, separates internal jumps and covers restart between acknowledgement and refresh. Checked both illustration widths. Small labels benefit from zoom on a phone. Fixed a pre-existing overview focus link that pointed to the whole performance page. Both reviewers rechecked the affected passages after the owner confirmed immediate local movement, page behavior and PR window reuse. The reader placed all 71 focus entries. Installed navigation, accessibility and handoff remain unverified.

### Review of independent updates

December 9, 2026 · Two independent passes reviewed the proposal above `4b5f35d8c`. The readability pass found it unclear when each app can reconnect. The switch table now names the phone as the first test client, explains when Sparkle changes and places export after stopping the service. The phone trial reuses those pairings.

Technical review traced an uncertain GitHub send, lost review associations, rollback and partial publication through the current tools. The revised checks preserve holds and earlier obligations, reject delayed work after restore and separate Mac staging from activation. We rechecked the order, recovery examples and links. The existing inbox model covers pairing changes. Testing replacement under a surviving grant and installed trials remain implementation work.

The owner subsequently dropped the separate phone channel. We checked the simpler instructions against the distribution workflow. They now explain when the shared label republishes or retires downloads and what to do if the listing moves before the mini switches.


### Review of first visits

The readability pass clarified where the initial download goes. The owner dropped the proposed checkout import after checking how much history persists. Technical review separated two cases. A direct open should share the first download with discovery, while a later request can overlap an unrelated transfer. [The measurements and tests](04f-performance.md#first-visit-results) cover both. Installed acceptance remains open.

### Review of the simpler workflow

December 8, 2026 · Reviewed 04a–04e and the shared design against `a4185cb77`. The independent readability pass separated a temporary choice for one file from a preview across the full comparison. The new example uses four illustrative variants because the historical PR lacks the light and dark controls.

The subsequent technical pass found that a revision ID alone cannot establish which bytes were proposed. Check the full inventory against publication evidence before offering that shortcut. Keep standalone discovery separate from PR registration. The same reply can also require different actions. Derive Home from thread state and test identical text in both cases. Rechecked the fixes, cross-page links, dependency order and revised inbox at 360 and 960 pixels. Zoom helps at phone width.

The existing commands support plan links and discussion. PR registration, rule previews, submission recovery and the device checks remain planned. The revisions keep one mini responsible for writes. Exercise the existing interruption and race checks in each delivery. No new coordination protocol or model result is assumed.

### Review of whole-file progress

December 8, 2026 · Reviewed the Q-44 change against `d41be6681`. The readability pass separated three actions. Resume picks a file, Last position restores a location, and refresh leaves an active window in place. Only opening an outstanding file can interrupt a rereview. A background fetch cannot.

The subsequent technical pass caught a revert. If the reader starts B and leaves it unfinished, restoring the previously reviewed A still requires a fresh read. We gave interruption precedence and added a disconnected test where a later scroll cannot erase the opening. Checked the revised counts against the seven segments and inspected the map, return example and inbox at 360 and 960 pixels. Device behavior remains to be implemented and tested.

### Review of the PR convention

December 8, 2026 · Reviewed the change to 04a and 04e against `8b2a3f917`. The independent readability pass found that today’s PR description could be mistaken for historical intent. We now label the reference and verify its source separately. The technical pass checked the revised design against the batch and clearance commands. Both need the registered inputs and publication parent together. We kept those checks in one checkout and added a divergent-head trial. A results-only follow-up links the original proposal in prose.

This supersedes the automatic checkout and recovery steps in the earlier review. The phone trial still tests independent revocation and stale destinations. The stack figure was checked at 360 and 960 pixels. Registration, authoring integration and publication trials remain implementation work.

### Review of the PR workflow

December 7, 2026 · Reviewed the five PR phases against `4e41c2fe9`, the earlier discussion and pairing work, and the later phone, delivery and visualization boundaries. The independent readability pass caught three ambiguities. We followed a parent and child through a rebase, explained why folded lines belong to a mark and showed exactly when GitHub submits all three example comments together.

The independent technical pass on that revision found that replacing a series directory can break its identity. We kept it stable and required the stopped CLI to recover interrupted updates before reading. We separated two independent first comments from versions of one draft. The updated checks cover unauthorized links, loss of trusted history even on clean advances and reset during recovery. Code questions now read only the permitted pinned source, even when another checkout is dirty. Rechecked those paths against the current checkout, discussion and clearance contracts.

The stack read, example counts and narrow and wide diagram checks support the design. The larger existing diagrams need zoom on a phone. Their adjacent prose gives the same decisions. No PR reader, checkout update, notification or GitHub write was exercised as a running feature. The authorized pending-review trial in 04c remains an implementation check.

### Owner pairing review

The readability review of 05 caught obsolete restricted-device examples and an unclear setup order. We revised the walkthrough, phone and inbox checks. The subsequent technical review against `69876080c8` identified a route that could survive deletion of the socket directory. We added lifetime protection for the path and translated earlier checks to independent revocation. The exchange has a single serialized decision. Deterministic competing requests can test both orders without a separate protocol model.

The mini has Tailscale 1.104.5. Its [proxy implementation](https://github.com/tailscale/tailscale/blob/v1.104.5/ipn/ipnlocal/serve.go) supports Unix sockets and rewrites their Host header. The installed App Store extension reached the runtime socket in the live trial. macOS denied its connection to the home directory socket. The owner authorized phase 05 with full owner pairing. The earlier Q-07 question below records the outline review.

### Laptop review order

The December 7 readability pass against `51a06d5bd` found that “on the Mac” could mean two different machines. We named the laptop and mini in the handoff, separated device queues from confirmed saves and added a chat link check without a laptop checkout. The technical pass checked the revised order against the listener, credential exchange, client transport and single-pairing store. We corrected earlier pairing references, used the actual save label and added protection for drafts before replacing a grant. Both passes cover the outline. We inspected the diagram at 360 and 960 pixels. Q-07 still needs a decision and a trial on the real devices.

### Review of the ACP revision

The December 6 readability pass followed the question and batch separately. We clarified who can see checkout data, when a paste can duplicate a request and how to use a fresh conversation. The corrected guide has a distinct filename on case-insensitive Macs. The technical pass found that an adapter warning could be mistaken for an answer and that the two paths conveyed different publication instructions. Require a final answer with an identity and use one shared batch request. A copy indicator can report only clipboard activity. The [named revision](review/versions/0d6fe439-4ff9-4c58-9bcc-c518c323973b-ask-the-planning-agent-through-acp/README.md) records the experiment. See the [latest verification](04-review.md#codex-integration-evidence).

### Compact map review

On December 6, 2026 we reviewed the additions to 4a and 4d against `37e6b11a5`. Both remain outlines.

**Readability.** A fresh reader could follow the two returning changes. We defined “change” at first use and showed how to reach a folded deletion too small to tap precisely. The reader rechecked those examples and the distinction between previewing and jumping.

**Technical review.** A separate reviewer checked the revised pages against focus, filtering, incremental review and handoff. We clarified that previewing preserves the saved position, nested passages count once and a withdrawn item can still need review after its segment disappears. The reviewer rechecked the proposed tests for each case.

We inspected the illustration at phone and desktop widths. The weighting and interaction still need trials with real diffs, assistive controls and long plans.

### Review of phases 3 and 4

On December 6, 2026 we applied the [two review passes](https://github.com/kyleve/Stuff/pull/674) to the rewrite of `2bd370f5c`. The implementation baseline was the [reader](https://github.com/kyleve/Stuff/pull/667) and [history](https://github.com/kyleve/Stuff/pull/669) at `9919b6806`.

**Readability.** A fresh agent read the numbered pages before the overview, without our conversation. The reader could explain retries but missed which choices were settled. We highlighted the proposed rule for agent guidance, compared both placements of the same quote and followed one question through a transfer. The reader could then explain the decisions and what work pauses.

**Technical review.** A different agent checked the revised design against source, requirements and adjacent phases. We tightened retry identity, checked permission before sending context to a model, and covered a comment arriving during publication. Validation must also catch an invalid completion before the first named revision. We clarified draft identity after another reading and rechecked the affected technical cases.

Both phases are ready in order. This review covers the proposal. Dispatch isolation, interruption tests and delivery evidence still belong to implementation. We inspected the two figures at 360 and 960 pixels. The publication labels are small on a phone, so the text also walks through the result.

### Earlier reviews

Earlier entries record the design at the time. Q-17 and Q-18 supersede browser-specific verification and move API and app work into the first phase.

In the initial December 6, 2026 review we traced the four stories, eight requirements, exclusions and six decisions across the series at `7264ab46a`. We checked the ordered dependencies, local links and heading targets, rendered both illustrations and reviewed 01 and 02 for execution. Both are ready in sequence. The later outlines need the reader and history evidence described in their refinement sections.

Independent review found that a clean clone can miss local comments and that edited digests can conceal rewritten history. The plan now requires a checkout handoff and comparison with a prior tree. We also clarified retry identity, dependency installation order and the Node-only browser job.

For the December 6 extension from `a212b0872`, we checked the new stories, requirements, exclusions and dependencies against 01–04. Independent review led to explicit checks for certificate disclosure, isolation from other services and retention of private phone data. We inspected the new diagram and checked links across the expanded series. The planning horizon is unchanged. Phases 03–07 remain outlines.

For the December 6 chat-link revision from `82842e890`, we traced R-12 from the first local handoff through app routing. Independent review identified short-lived local links and stale drafts. We added restart recovery, source fallbacks and a draft digest that survives pairing. The two illustrative URLs select the same page, comparison and thread. Actual chat handling, app registration and device behavior remain untested. Phases 01 and 02 remain ready in sequence.

For the December 6 PR extension from `43db57c9d`, we traced R-13–18 through the three new local outlines and the later clients. Independent review identified three gaps. Sign-off must account for every associated review. Submission must detect a changed base even when the head stays fixed. Private PR access must work without a plan checkout and must never expose an unpublished draft by association. Added all three cases to verification.

We reproduced the #539 counts and version changes from Git, inspected the matched illustration and checked links and dependencies across all ten phases. Only 01 and 02 are ready in sequence. The example establishes the input and expected result. It does not demonstrate working filters, GitHub submission or mobile behavior.

For the December 6 naming revision from `2710f35bb`, we checked the command and workspace examples across the series, inspected all four rendered illustrations and compared the two link forms. Both examples select the same review, revision pair and thread. The iOS target, bundle and URL scheme still need registration and device checks during implementation.

For the December 6 discussion revision from `782749450`, we traced Q-15 and R-19–20 through local threads, code review and both remote clients. The earlier batch-only assumption no longer applies. Independent review found two races. A request can switch handlers while a reply is being prepared. A new message can also arrive between the reviewed input and the batch reply in the same file. [04](04-review.md) now checks the current assignment before delivery and pauses publication if it would skip a thread event. Rehearse both cases when choosing the runner. The illustration and Git example describe the intended behavior. Dispatch, cancellation and publication still need implementation evidence. The first two phases remain ready in order.

For the December 6 focus revision from `296117ab7`, we traced US-10 and R-21–22 through authoring, version capture, discussion, PR review and both remote clients. We checked the four focus entries in this overview, inspected the matched illustration and compared the proposed placement rules with three existing PR descriptions. Independent review clarified that only the selected version supplies plan entries and that a verified line outside a hunk needs context or an explanation. Added both cases to the checks. We rechecked 01 and 02 for execution in sequence. Both remain ready. Parsing, accessibility and fold behavior still need working reader tests.

For the December 6 platform revision from `2f7e619cf`, we traced Q-17–18 and R-23–24 through every phase and replaced the deployment diagram. Checked the target plan against RegionViewer, the repository test split and native UI guidance. Independent review identified two risks. A link could select the wrong review after pairing with another service. A checkout could supply its own executable. Phase 01 now binds links to the paired service and separates trusted tools from untrusted inputs, with checks for both. We reviewed 01 and 02 again for execution. They remain ready in sequence. Later outlines depend on actual app, API and device evidence. Earlier browser tests and the paired browser URL example no longer apply.

For the December 6 configuration revision from `897111b54`, we traced Q-19 and R-25 through PR loading, presentation, discussion and both clients. We parsed the example TOML and applied it to the landed #539 diff. The root example leaves five files expanded, one compact and 99 folded. The nested exception highlights 88 of those 99 without moving them. Independent review clarified mixed replacements and stale overrides. The design now chooses one presentation for a pair and rejects results from before an override reset even when Git revisions are unchanged. The examples and illustration establish expected results. Prove the actual parser, API and app behavior in 04b and later phases. The first two phases remain ready in sequence.

For the December 6 incremental review revision from `cb78260c3`, we traced the Monday example through plan sections, mixed hunks and paired devices. Independent review found that comparing heads alone can miss a changed base and that a withdrawn edit needs a way to leave the remaining list. Added both cases and checked the privacy boundary for a phone that can see a PR but cannot read a prior draft. Verified the links, dependency order and separation of the seven roadmap ideas. Inspected the rendered illustration. Matching, storage, interruption recovery and cross-device behavior still need implementation evidence. The first two phases remain ready in sequence.

For the December 6 inbox revision from `1859964ae`, we checked the home screen against the request, batch, discussion and progress states. Independent review identified a late read racing an edit to the same GitHub comment and a linked PR hidden from discovery. Added both cases. Checked links, the twelve-phase sequence and the six remaining roadmap ideas. Inspected the rendered inbox illustration. The initial reader still serves one series. Phases 01 and 02 remain ready in sequence. Cross-device freshness, privacy and actual notification delivery need runtime evidence.

For the December 6 sync revision from `1417cb14b`, we checked the shared design against every phase and re-reviewed 01 and 02 for execution. Independent review found that two devices could send one draft under different operation IDs and that a figure version could disappear between pages of a refresh. Added checks for both. Verified the revised links, dependency order, requirement coverage and rendered diagrams. Phases 01 and 02 remain ready in sequence. The recovery examples describe intended behavior. No transport, persistence or handoff has been exercised in an app.

For the December 6 visualization revision from `ffc3d62ab`, we checked the post-v1 dependencies, updated exclusions and kept the first two phases ready in sequence. Independent review identified unchanged manifests, stale author data and hostile fallback text as gaps. Added discovery on both sides, explicit limits on data access and inert preview checks. Compared the diagrams with pinned sources and the six-case run, parsed the example settings and manifest, and checked the links and dependency order. The first checker invocation completed despite an unrelated Ruby setup warning. Repeating it with the same pinned Java executable via `TLA_JAVA` reproduced all six outcomes and the illustrated trace without that warning. We did not exercise the proposed app, evidence importer or isolation. Phase 09 needs actual containment evidence on each platform.

For the December 6 library revision from `42484c270`, we traced a protocol selection into a custom simulation, checked links and dependencies and reviewed historical playback. Added checks for a missing or mismatched library and kept live authorization separate from local asset loading. Both phases remain outlines. The helper interface, packaging and isolation still need implementation evidence.

For the December 6 guidance revision from `5155cce6d`, we followed both authors through saving a note, resolving the source thread, offline handoff and acceptance. Independent review found that a note could need an edit without a thread and a cited rule could change outside the plan. Added a direct edit request and checks for changed sources, withdrawals and independent obligations. Checked links, focus targets, dependency order and the rendered illustration. The first two phases remain ready in sequence. Authorship, stale decisions and delivery evidence need working tests in 03–04.

For the December 6 Swift revision from `a7a1931c1`, we checked R-23 and R-28–30 against the package graph, Inspector, Periscope and the existing sync rules. Independent review identified two gaps. Recording a revision must work while the service owns its private store. A failed lightweight history check must reach a required CI result. Added both cases, checked links and dependencies and inspected the new storage illustration. Revisited 01 and 02 for execution in sequence. Both remain ready. No package resolution, store migration, process locking or platform build was attempted for this planning change.

For the December 6 app structure revision from `f91a834f3`, we traced Where’s process startup, session presentation and stylesheet lookup into 01 and the installed checks in 07. Independent review identified a session that finishes local work before its first scene activates. Added explicit foreground promotion and a check for interrupted launch from a link. The shared test host disables multiple scenes, so the two-window check uses the installed Catalyst app. Checked links, dependency order and the rendered illustration. The first two phases remain ready in sequence. Verify the actual target graph, session behavior and Broadway propagation during implementation.

For the December 6 tooling revision from `00b5837a6`, we traced Where’s launch selection and About screen to the shared modules. Independent review caught an inspection copy that could survive a crash. Added cleanup before either runtime starts and a revocation check. Checked snapshot target boundaries, Inspector deletion paths, attribution ownership, links and phase order. Phases 01 and 02 remain ready in sequence. Verify the bundled notices, captures and debug launches in the app during implementation.

For the December 6 Mac service revision from `cddbbbd41`, we traced service construction, startup, shutdown, storage and notifications against Where and the shared packages. Independent review caught a private checkout path that supervised startup could print into logs. Restricted detailed output to local operator use and added a capture check in 05. Added a restart test for a helper that outlives the process and could retain a lock. Reviewed the diagram, links, CLI paths and phase dependencies. The first two phases remain ready in sequence. Native package compatibility, process ownership, failure recovery and log privacy need executable checks.

On December 6 at 22:44 UTC we checked [PR #665](https://github.com/kyleve/Stuff/pull/665) at `c1cd39204` and matched all three comments to their original passages. The owner accepted the review findings. Rechecked 01 and 02 against the later outlines. Both remain ready in sequence. Test discovery and handoff together, including a newly created plan, a restricted device and an unregistered checkout.

Two local probes informed the revised checks. Git invoked a configured filesystem monitor during a status read in a disposable checkout. The CI evidence matcher rejected a simulated passing history job alongside skipped workers. Added both cases, stale capture retries and reconciliation after a fork. Independent review also identified an offline phone reset after the Mac accepted a send. Phase 06 now checks the original outcome and retires the old grant. Verified links, focus placement, examples and dependencies. Build matching, destructive reset, archive recovery and revised CI behavior still need implementation evidence.

On December 6 we reviewed the next two plans against the implemented checkout command, conditional reads, archive verification and app cache. Independent review found two points where a successful write can look like a different operation. In 03, recover a displaced file before accepting the installed event. In 04, verify the exact successor after a clearance commit changes the head. We also traced missing draft figures and changed guidance through recovery. Both plans include failure fixtures. Reassess modeling if multiple stores or workers can accept the same operation.

On December 6 we checked [Q-33–36](#discussion-and-sign-off-decisions) against selection mapping, the series lock, current grants and the rebased PRs. Independent review caught two more races. Two devices can choose different actions for the same version, so show the existing message and require an explicit transfer to change handlers. A transfer can coincide with the first edit, so record edit intent while checking the assignment. Reviewed the changed diagram and local links. The proposed write and dispatch checks remain implementation work. Neither phase depends on InstallerKit.

The drawings and example diff are illustrative. See [reader evidence](01-reader.md#progress-and-evidence) and [history evidence](02-history.md#progress-and-evidence) for measured results and limits.
