# 04a — Read the code and its plans in one PR

- **Status** executing
- **Depends on** [05 — Review from the laptop](05-tailscale.md), building on [04](04-review.md)
- **Shared context** [PR review example](README.md#review-a-pull-request)

## Summary

A moving branch or a revised plan can obscure which proposal accompanied the code under review.

1. **Read the full PR diff beside the plan revision it cites.** Code-only PRs and standalone plans still open independently.
2. **Return to the same lines after inspecting the plan.** A newer head prompts a refresh without silently changing the comparison.

## Following a dependency change back to its trial

Open a PR and see what changed, what the author intended and what is still being discussed. In the dependency upgrade example, jump from the changed package version to the trial results and back to the same diff. If the author updates the plan tomorrow, you can still tell which proposal accompanied the code you read today.

## Review focus

- [Open a review](#open-a-review-on-the-laptop). Can you read the full patch without clicking through GitHub’s file limits, then switch stack members and return to the same line?
- [Compare a snapshot](#compare-a-snapshot). Would a missing side or a size change be obvious enough to prevent a false match?
- [Follow a plan through a stack](#follow-a-plan-through-a-stack). When the next proposal opens, can you still see exactly what the earlier code was meant to implement?
- [Save the first plan comment](#save-the-first-plan-comment). Can you tell where it lands if the implementation PR has moved?
- [Find your place](#find-your-place). Can you jump to a small change inside a folded file without losing your place or mistaking distance for work completed?

## Open a review on the laptop

Enable **Stuff** once on the mini. When an agent opens a PR there, it appears on the laptop, including if it is a draft. You can also paste a GitHub PR link. A link outside enabled repositories explains what to enable on the mini. Opening a link never enables a repository. Closed work stays reachable by authorized link when available.

Start with a short header showing the author’s summary, branch pair, plans, focus and stack. Let the reader expand the full description. Immediately below it, scroll through **one continuous diff**. Jump to any file without loading intervening files first. Load neighboring changes as you scroll. Reserve space for slow content and keep the visible line steady as it arrives. Offer retry at a gap. A large PR must never require repeated clicks to uncover ordinary text.

Start unified. In a wide window offer side by side, with aligned unchanged lines and empty space opposite a one-sided edit. Compact windows use unified. Preserve the same side, source line, selection, return destination and any later draft through resizing and layout changes.

Show the actual stack in order, with the current PR identified and jumps to its neighbors or any member. Each opens its own comparison against its parent and retains its own position and later progress. Going back restores the earlier PR. There is no combined patch. Use verified stack membership when available. Label incomplete or unavailable membership, and leave individual PRs usable. Matching branch names alone cannot establish a stack.

## Compare a snapshot

Start with **Before** and **After** at the same scale. Pan and zoom together, flip in place, drag a divider over the aligned images or choose **Pixel difference**. Give the divider a keyboard and accessible value control. Show dimensions, which side is visible and how to return to the original images. Make changes identifiable without color alone.

For static repository snapshots, align the top left at native resolution. Compare decoded pixels in a common sRGB representation including opacity, before zooming. Ignore invisible RGB under zero alpha. Highlight unequal pixels on a dim reference and mark the area present on just one side separately. Never resize one side to manufacture a match. Explain that a pixel difference says nothing about intent. Keep additions and removals readable on their sole side.

Load only visible or requested images. For LFS, resolve by object ID through the enabled repository’s trusted provider, check length and SHA-256, then decode with byte and pixel limits. Ignore repository-specified transfer commands and hosts. A pointer, unsupported format, oversized image or failed download gets its own explanation and retry where possible. Never report identical pixels when either input is missing. Keep these basic comparisons independent of the post-v1 viewer framework.

## Find your place

You follow a comment straight to the last file in a PR. You are near the end of the diff, but you may have read almost none of it. A single compact strip beneath the title should make that distinction clear.

Above the strip, show the filename and a short position such as **File 4 of 7 · Change 2 of 4**. A change is a group of edited lines (a hunk) or a standalone item such as an image.

Each segment represents one file in patch order. A blue marker moves **within** the current segment as you scroll. Its position in the whole strip also shows how far through the comparison you are. Keep both cues in the same strip, even on a wide display.

Start with neutral segments. [Phase 4d shows the same map with review marks](04d-incremental-review.md#read-the-review-map). Scrolling moves the marker only.

### How much space does a file get?

Give more space to larger changes. For example, a patch with 60 changed lines should occupy about three times the width of one with 20. Try counting added and removed lines, excluding unchanged context. Anchor the marker to the visible source position so wrapping, font size and window width do not change the underlying distances.

Use the full comparison you have access to. Keep segments in place through **Focus only**, folding and later filters. A hidden destination can reveal its context temporarily. Back restores the previous position and folds. If the source is unavailable, explain the gap at its original location.

For an image, rename or change of unknown size, reserve a discoverable stop. Treat these widths as estimates. Refine the weighting and minimum visible size with real reviews.

### Jump without losing your place

Tap to jump. Drag along the strip to preview the path and change under your finger or pointer. Leave the blue marker at your reading position until you release. Cancelling preserves your selection, position and draft. If the comparison or your access changes during a drag, discard the preview. Check access again before opening the destination.

On a phone, a folded one-line deletion might share a pixel with its neighbor. When you land between them, offer both destinations by name. Pick the deletion to reveal it, then use Back to return with the fold restored.

Keep the strip slim inside a generous touch target. Use native Liquid Glass navigation and controls. Provide previous and next actions, a searchable or browsable destination list and a VoiceOver value that names the current file and change. Support the same destinations with a keyboard and without precise dragging.

### What about plans?

Use the same control in standalone and embedded plans. Within a page, divide the strip by section, including introductory material. Across a series, use pages in reading order and locate the current section within its page. Label the scope. When you return to the raw PR diff, restore its own map and position.

Try sizing prose by source length and give figures a reachable stop. Each passage contributes once. For example, a diagram under a subheading belongs to that subsection even if a focus mark covers the entire parent section.

## Pin the source behind each view

Extend the Mac API to resolve a PR, pin both trees and provide the complete file inventory, focused ranges, diff content and plan associations. Keep Git and GitHub access on the service. Use the [PR route](README.md#open-the-change-from-chat) for repository and number. For a pinned comparison include the service-bound review ID, exact endpoints, file, side and range. Carry the optional thread in 04c. Recheck access and reveal the exact target on open. Use [native split navigation and toolbars](README.md#native-navigation-and-liquid-glass) in the shared app. Preserve the selection when the sidebar collapses.

In Mr Review, open a PR link or select a known PR on the Mac. Show repository, number, title, base, head, last refresh and a link to GitHub. Provide a changed-file navigator, readable old and new lines with context and a complete comparison. Reserve original coordinates for the discussion markers in 04c. Keep selections and any unfinished input scoped to this PR when moving between files, plans or another PR.

Use GitHub metadata through `gh` and the actual Git objects for the selected comparison. Pin the base tip, merge base and head. For a stack, compare against the PR's actual parent. Surface a moved base, force push or newer head and offer refresh. Never silently substitute the current branch, dirty files or a fresh base for the selected pair. Preserve the older target and warn if its objects are gone.

Retain the base tip separately for [R-25](README.md#requirements). The merge base supplies the old side of the patch. The pinned base tip supplies the default review settings for [04b](04b-diff-rules.md#which-rules-apply), including on a stack. Test a base-only advance that changes the settings while the patch stays identical.

Follow the [repository evidence](README.md#where-the-pr-diff-comes-from) for paths and coverage. Represent additions, removals, copies, renames, mode changes, binary files and submodules. Keep large or missing content discoverable with an explicit reason and a route to inspect it. A snapshot pointer is insufficient evidence for an image comparison. When both images are available, compare them at matched scale.

Treat PR objects as untrusted data. Load by verified repository, revision and path without switching existing checkouts, executing code, following repository symlinks or running external diff drivers. Restrict PR reads to enabled repositories and verified PRs on both connection routes. Never let a URL become a shell command or arbitrary filesystem read.

Extend [change discovery](SYNC.md#one-api-on-the-mac-mini) to Git ref changes and refreshed GitHub state. Reconcile startup and missed events. Test a direct commit, an edited PR description with unchanged tips and a failed upstream refresh. Notify both clients of available updates without moving a pinned comparison or implying that GitHub is current.

## Highlight what the author wants checked

Read the optional `## Review focus` section of the PR description, as offered by the [existing template](../../.github/PULL_REQUEST_TEMPLATE.md). Keep ordinary Markdown readable. For example, an author reviewing the landed dependency change could write this one item with two targets.

> Check the [old minimum versions](https://github.com/kyleve/Stuff/blob/1678df6123dc49946284ae1de99b8c2c74050a06/Package.swift#L44-L45) against the [new minimum versions](https://github.com/kyleve/Stuff/blob/e19c63f7709320bd5d2e677d56f1ab44496b216c/Package.swift#L44-L45). Do both test dependencies need a higher minimum, or would changing the lockfile alone suffice?

This is illustrative wording against the landed comparison. At implementation, update [GitHub author guidance](../../.agents/skills/github-workflow/references/pr-writing.md) to explain the reason and link precise targets on the actual PR comparison. Preserve human edits, keep the section optional and recheck links after pushes.

- Parse the Markdown section through the next peer or higher heading. Ignore lookalike headings in examples and comments. Keep paragraphs, list items, order and links, including prose with no target.
- Match unambiguous repository file paths to whole changed files. For precise ranges, verify each GitHub permalink against repository, pinned old or new tree, path and lines. Recognize Markdown source links with `?plain=1` and line fragments. Support both sides, including removals and renames. Keep several targets per reason. Treat links as data. Never fetch an arbitrary destination to place a mark.
- A verified line can fall outside the visible hunks. Reveal the exact source context with a label if available. Otherwise retain a link to that revision and explain why the range is outside the patch. Never highlight a nearby edit or the whole file as a substitute.
- For a pinned Markdown heading link, verify the exact fragment against the headings on that side. Use the section's source extent to mark the changed lines it contains. If the heading is ambiguous, missing or its section has no changed lines, keep the reference with an explanation. Never silently broaden it to the whole file.
- Keep every reason discoverable. Label each ambiguous, missing, stale or unavailable target and retain its original reference. Never guess from nearby text, a basename or a matching line number after a push. One failed target must leave its valid siblings usable.

Label these reasons with the PR body source and refresh time. Recheck on a body edit even at an unchanged head, and on either comparison endpoint changing. Distinguish an unavailable body from an absent section. When viewing an older comparison, identify the body actually available. Never present today's body as historical evidence. Embedded plans use the section, paragraph and figure targets recorded in their selected Markdown revision. Show both sources distinctly when a PR reason points into a plan.

Highlight placed targets in the ordinary diff with reasons one action away. Label focus separately from discussion, importance and additions or deletions. Offer the same **Focus only** toggle as the plan reader. Keep file headings, reasons and both sides of a replacement together in diff order. Show reversible folds with counts elsewhere. Leave unplaced reasons, missing content and all thread navigation accessible. If nothing is placed, explain why there is nothing to isolate. In [04b](04b-diff-rules.md#when-focus-meets-criticality), show focused targets with the necessary context even inside a **Skim** preview or **Unimportant** fold. Explicit reveals always win.

## Follow a plan through a stack

You open an implementation PR for a registered plan after the team has revised the design. **Implemented plan** should still show the proposal that guided this patch. Choose **Live draft** to see where the discussion has gone since. Either view can reach the same conversation. The raw diff and GitHub threads stay with the PR.

![Illustrative stack. Two code PRs point to revision A. A later proposal B governs the next code PR. Both revisions share one registered conversation.](illustrations/plan-stack.svg)

### How the agent opens PRs

1. **Register the plan and open a planning PR.** Check the [designated checkout](#save-the-first-plan-comment) on the mini when preparing a plan for this library. Keep the proposal, illustrations, named history, discussion, guidance and execution record together. Name the proposal before handing it over. The planning PR can merge as soon as it is ready.
2. **Stack implementation above its prerequisites.** Keep code, tests and ordinary module documentation in the implementation PR. Reference the exact named plan and phase in the description. If the planning PR already merged, use the normal current base. An unrelated PR needs no plan.
3. **Keep later design work separately reviewable.** Keep refining the current proposal in its open planning PR while it has no dependents. When the design moves beyond the code under review or substantially revises a proposal that other work relies on, open a new planning PR above the relevant lower work. Keep existing code references pinned. If code deliberately adopts a new design, update the reference and record why.
4. **Record delivery back on the plan.** Include code PR links, tested revisions, results and remaining work at the owning phase. Publish that record through the appropriate planning PR or a follow-up if the earlier one merged. A progress note or a batch of comments alone needs no new named revision. Never reopen an old proposal just to keep its conversation alive.

Keep earlier mixed PRs readable. Apply this convention going forward without rewriting existing stacks. Review ordinary PRs in any enabled repository, including PRs that omit the convention entirely.

### What connects the code to the plan?

Propose this small Markdown section in the PR description. This illustrative implementation targets the ninth Mr Review proposal. Each field stays readable on GitHub.

```md
## Plan

- Plan: Plans/2026-12-06-plan-review
- Phase: 04a
- Revision: 9598f16c-a993-4168-88ca-bc2071c83d72
- Planning PR: #687
```

Use one list per association, separated by an explanatory paragraph when there are several. Use one phase per list on an implementation PR. A PR proposing a named revision identifies itself and uses a comma-separated list of phase IDs, opening the overview when there are several. Fill in its own number after creation. Before the first named proposal, use standalone draft review. If a follow-up only records evidence or discussion, omit the structured section. Link the original proposal and standalone conversation in ordinary prose. Open the normal patch. Record the follow-up for clearance. The original planning PR retains credit for the revision.

Keep the reference separate from **Review focus**. Update it without disturbing the owner’s prose.

Check the full revision ID and phase against the named inventory in the registered checkout. The plan path locates the series. The planning PR gives the proposal’s provenance and a way back. Use the captured bytes, including reused figures. A squash or restack changes Git commits without changing that revision. Remember the reference alongside the PR body version. A changed description must prompt a fresh lookup, even with the same head. Keep an open view pinned and disclose the change.

Verify the planning PR separately. Check that the PR in this repository actually introduced the named entry. Compare the registered inventory with the published inventory by digest of the complete file. A revision ID alone can survive a rewrite. Retain verified publication evidence with that digest so an older proposal A remains verifiable when the PR moves to B. Inheriting an archive proves nothing about who proposed it.

If evidence is missing, label the association unverified. If the inventories disagree, report the conflict in both the app and CLI. In either case keep the raw diff and separately labeled registered history available. Withhold the shortcut claiming that a local page is the implemented proposal. Only the registered reader renders the plan.

Apply the [historical description rule](#highlight-what-the-author-wants-checked) to plan references too. When only today’s description survives, label the reference as current and leave the earlier intent unknown. A changed reference cannot move existing comments.

## Embed the existing plan reader

Keep the raw PR diff available. To read a rendered plan, open the series registered on the mini. That gives you the same history, figures and threads as a standalone plan link. A dirty draft can differ from the PR. Label the source each time you switch.

| What Mr Review can verify | What opens |
| --- | --- |
| Registered implementation reference | Open the named phase, even when the patch has no plan files. Offer the proposal, later revisions, the live draft and a way back to the same diff line. |
| Registered planning reference | Open the named proposal with its explanation and parent comparison. Keep direct links to the ongoing discussion and the raw patch. |
| Several references | List each verified plan and phase. Keep valid ones usable when another fails. |
| Changed files in a registered series without a reference | Keep the diff. Offer a separate link to the registered plan and history. Leave the governing version unknown. |
| Unregistered plan | Show the ordinary Markdown diff, including deletions. For a reference, explain how the planning agent can register the plan and keep the GitHub link. |
| Conflicting references, stale registration or missing named inputs | Explain the failed check. Keep the available diff and GitHub link. Never substitute the live draft. |

Verify the inventory, phase and assets together in the registered reader. Never reconstruct a plan from PR blobs or infer a writable destination from filenames, stack position or ancestry. The raw patch can receive a GitHub code comment in 04c. To leave a Git-backed plan comment, open a verified named version or live draft. Show which guidance belongs to the selected revision and which notes apply today.

## Save the first plan comment

When the planning agent creates or resumes a plan for this library, it prepares or reuses **one durable checkout on the mini** and registers it through trusted local setup. Keep the directory and branch stable across PR changes. Several plans may share a checkout. One plan has one active conversation. The registration can exist before a PR and survive its merge. A new series can already appear in the standalone library when the reader scans a served checkout. Keep that discovery and its links working. Associating the series with PRs requires the explicit repository and series registration below.

Use the [agent CLI](README.md#tools-for-agents) to look up the repository, series and optional named revision on the mini. Return the registration status, verified target and app link when available. A missing registration is a setup task. Only register a trusted checkout with operator authorization. Opening a PR, inspecting a reference or retrying a lookup cannot add anything to the paired library. Repeating identical setup returns the same destination. Report a conflicting binding and leave it in place.

An implementation PR supplies a reference. Only local registration determines where files may be written. Match the enabled repository and series to that registration, then verify the exact named revision there before attaching a historical comment. Bind the save to the registration, target and original selection. Show the destination before sending. Open the same thread through another PR or a standalone link, retaining its original passage or figure.

Use the existing checked discussion writer, including retries and stale checks. Default to **Add to batch**. Offer **Ask now** only for a separately connected conversation under [R-19](README.md#requirements). A plan link never grants access or chooses the agent. Private questions on code follow [04c](04c-code-discussion.md#ask-about-code-in-private).

If registration is absent, ambiguous, retired or missing the revision, keep the text as an unsent draft. Explain what the planning agent needs to register or reconcile. Require a fresh choice before moving a draft to a different destination. Opening or commenting never creates a branch, switches a checkout, pulls changes, rebases or publishes.

### When the PR moves

The mini can refresh a read-only patch independently. A push, merge or rebase leaves the conversation in place. The agent reconciles Git during an authorized review or publication pass.

- Inspect the registered checkout, including unpublished files and outstanding sends, before changing anything. Distinguish the checkout serving comments from the branch that will publish them. Keep the existing pairing and series directory intact.
- Use the existing discussion locks, checked writes and history validation. A separate worktree can prepare ordinary plan edits. Reconcile those edits with the registered copy before handing off. If the registered files themselves need a multi-file repair, take the series out of service first. Use a persistent maintenance flag checked under the same lock by both the CLI and service. Keep drafts, report unavailable reads and reject ordinary saves until the agent verifies the repair and explicitly resumes. Never attempt Git repair on restart. Apply the pause to all affected series before changing a shared checkout.
- Compare both histories and recheck for new arrivals before publication. Preserve unselected work. Stop on a fork, missing events, disputed owner decisions or conflicting edits. Show both sources and request reconciliation. An apparent owner resolution in a PR cannot establish authority.
- A rename, replacement or transfer needs an explicit local decision. Recheck the source, retain outstanding work and retire the old binding without redirecting pending writes. After a private reset, re-register and verify the preserved Git files before resuming.

### Publish a batch or a decision

The [batch check](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/BatchCommand.swift) and [clearance check](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/ClearanceCommand.swift) inspect the live discussion, index and HEAD in one checkout. Running them in a clean copy could miss an unpublished objection.

For a requested batch publication or decision, the agent must bring those inputs together in the registered checkout. Use a dedicated stable local branch for new registrations. Preserve unpublished work and reconcile to the exact reviewed publication parent there, keeping the branch name and directory identities intact. Never reset away local work. If safe alignment is impossible, withhold publication and arrange an explicit handoff. Keep private proof with the original registration.

After reconciliation, resume normal checked operations. Stage only authorized inputs there. Run the applicable batch check or [decision procedure](../../Apple/Apps/MrReview/Tools/Clearance.md). Publish the very same checked commit through the planning PR branch and stack workflow. Verify the remote result against that commit. If a new arrival, rebase or moving parent invalidates evidence, repeat the affected checks. Merely copying reviewed files between worktrees establishes no clearance.

## Which PRs count toward plan sign-off?

Keep [04’s check](04-review.md#when-can-the-agent-declare-success) across the whole series. The planning agent records planning and implementation PRs in the tracked handoff, including the governing revisions, before sign-off. Reconcile that list with earlier records, existing links, observed references and relevant changes to plan files. The current stack alone misses merged or retargeted work. Preserve earlier obligations when a description changes, a filter hides work or a registration retires. Record corrections and their reasons. Missing coverage blocks clearance.

Discovery creates a possible obligation. It grants no authority to read another repository. Use the [operator-approved sources](../../Apple/Apps/MrReview/Tools/Clearance.md) for authenticated lookups. Withhold clearance for a candidate needing classification or access. Show a generic blocker when details are outside the paired library.

Refresh every authorized linked review for relevant feedback before sign-off. Record the checked set and revisions, flag inaccessible sources and show which PR still blocks. Keep private code questions and drafts separate from submitted feedback and clearance evidence. Show outstanding drafts separately. Let the owner raise a material plan question in the plan without copying a private exchange automatically.

## Build in this order

1. **List enabled sources.** Add a local setup command to enable, inspect and retire a canonical GitHub repository on the mini. Bind it to the verified host, account and stable repository ID. Extend the [existing service](README.md#what-already-works-on-the-mini) and authenticated REST inventory with paginated open PR summaries and a checked link resolver. Follow every page. Through the read-only GitHub adapter, page over the PR’s stack entries. Check size, positions, member access and actual base refs. Recheck membership after paging. Coalesce upstream refresh across devices, back off on errors and expose per-source freshness separately from connectivity. Fetch full comparisons on demand.
2. **Pin one comparison.** Read PR identity, target ref, base tip and head through GitHub. Fetch into a private bare store from the approved remote, including the PR head ref for forks. Verify object IDs, history and the merge base. If several bases are possible require a verified GitHub comparison base or show the gap. Recheck metadata before exposing the result. Retry a moving pair within a bound, then offer refresh. Never mix generations. Keep the body and focus version separate so a description edit needs no new patch.
3. **Serve the whole patch.** Build a paged manifest from NUL-separated Git records between merge base and head. Preserve raw path bytes, modes, blob IDs and both names. Give paths opaque handles so unusual names cannot alias. Keep rendering order stable. Fetch bounded file slices, context and image pairs by comparison and handle. Disable hooks, replacement objects, external diff, text conversion, filters and implicit network reads. Isolate trusted fetch from these local reads. Report incomplete inventory independently of individual blob failures.
4. **Keep a stable target.** Return the comparison ID, file handle, old or new side, original range and context digest with each selection. Keep canonical hunk boundaries independent of wrapping, extra context, layout and folds. Pin objects with private refs before exposing a comparison. On restart reconcile refs with saved records. Retain inputs for active readers, pending writes and later review baselines. Bound unused history, show expired destinations and never redirect an old link to today’s lines.
5. **Wire up the reader.** Extend the shared destination type, transport, cached reads and per-window navigation. Build the header, virtualized patch, images, focus, map and accessible destination list on that same manifest. Test adding and cancelling slow reads while switching PRs. Keep scroll and focus out of shared review marks. Use changed-line counts for text, one stop for non-text items, and the destination list for collisions. For plans count source characters once per owning section and include figures. Check the estimates at both widths.
6. **Connect the existing reader.** Extend local CLI registration and the service catalog with a unique active destination per authorized repository and series. Scope private data, links and receipts to its registration. Preserve existing standalone links. Parse the optional reference as inert Markdown outside examples and comments. Resolve named archives only through the registered reader. Reuse this lookup for JSON output from `mr-review` and for the app. Recheck the binding and authority on save.
7. **Teach the workflow.** In this delivery update the [planning skill](../../.agents/skills/planning/SKILL.md), [plan contract](../AGENTS.md) and [PR writing guide](../../.agents/skills/github-workflow/references/pr-writing.md) together. Cover registration, publication from a separate branch, the reference format and recording all associated reviews. Keep the template optional for ordinary PRs. Follow [guidance ownership](../../.agents/AGENTS.md) and retain the existing stack, authorization and clearance checks. Exercise authoring and parsing with the same fixture.

## Acceptance and verification

Use the [shared checks](README.md#how-to-build-and-check-each-pr-phase). Enable one of two accessible repositories. Create a fixture stack with a draft, an unrelated branch with a similar name and a closed parent. Verify automatic discovery, direct links, source removal, stack jumps and independent positions. Scroll across a synthetic 3,001-file patch and jump directly to the last deletion. Check identical coordinates in both layouts and after a delayed first image arrives.

Compare identical pixels with different file encodings, a one-pixel alpha change, a size change, a deleted image and corrupt or unavailable LFS data. Zoom, flip, sweep and check the difference mask at the same coordinate. Verify no false clean result and no unrequested bulk snapshot downloads.

Check [stories 07, 10, 19 and 20](README.md#user-stories) against [R-13, R-14, R-22, R-37 and R-38](README.md#requirements) and the [scope boundaries](README.md#not-required-and-explicitly-avoided). Try the same comparison on a phone and a wide Mac window. Include a large file, a one-line deletion, a snapshot, an unavailable file and a plan with a figure. Compare positions before and after folding, resizing and opening the embedded plan. Scrub, cancel and jump using touch, pointer, keyboard and VoiceOver. Every destination must remain reachable. No navigation action records a review decision.

Exercise a code-only PR, a plan-only PR, multiple series, a deleted page and a PR with an unchanged linked plan. Switch from a pinned figure to a different dirty draft and back. A direct plan link and the embedded view must show the same saved thread. Preserve diff position through the round trip. Opening a plan from a chat link must still reach the precise review when its PR has closed.

Start with an unregistered series whose entire named history is present in the PR. Check that only the ordinary patch opens, with no rendered preview or implicit registration. Discover the same path in a served checkout and open its standalone link. The PR still shows only the patch. Register it explicitly, repeat setup, and compare the CLI target with the app. Try a conflicting checkout. Remove the reference and verify the separately labeled route to the registered plan. Withhold a named figure locally while leaving it available in GitHub. The reader must report the missing input. Try two individually valid inventories with one revision ID and different contents. Check that both clients report the conflict and neither directs a comment to the disputed proposal. Repeat with missing publication evidence and expect an unverified association.

Reproduce the illustrated stack. Merge the first proposal, open a results-only follow-up, restack its code and publish a later proposal. Check that the follow-up links the original without claiming a new revision. Open each reference and compare the exact phase and figure. Edit only the description. Verify an open reader stays pinned. Reopen an old comparison without its historical body. Try a correct revision with an unrelated, inaccessible or subsequently revised planning PR. Check the source labels independently. Remove the reference, duplicate it inconsistently, put a fake one inside a code fence and point another at an unauthorized source. Check the network log, displayed warning and absence of write access.

Save independent comments from two PRs on different named versions. Expect two anchored threads in one checkout. Repeat with two versions of one shared draft on a compatible target. Expect both messages once in one thread. Verify a missing registration preserves unsent work. Try a registration replacement while an old device is offline. No stale send may land in the replacement.

Simulate preparing a proposal in a separate worktree with unpublished comments and a late arrival. Interrupt a paused reconciliation, restart and try a CLI save. Verify the pause survives, the agent can reconcile explicitly and every event survives exactly once. Try a dropped thread, forged resolution, conflicting revision and private reset. Check the old link and pairing after ordinary publication. Inspect refs, index and worktree during browsing, commenting and a force push. Only authorized discussion files may change in the registered checkout. No service operation advances its branch.

Start with different registered and publication heads. Verify the decision is withheld. Align the parent safely in a disposable registered checkout. Run the real batch check and exercise claim, prepare-push and verify with controlled remote responses. Inject a late objection and a changed parent separately. Require fresh evidence. Check that an unrelated pending event survives and cannot ride along in the outgoing commit.

Link the same series to two PRs, leaving a relevant unresolved thread only on the second. Verify that sign-off stays blocked from either entry point, including after filtering, reopening the checkout or losing access to that PR. Exercise an unrelated thread and a private draft separately.

Capture small fixtures for the existing formats. Use [#664](https://github.com/kyleve/Stuff/pull/664) for pinned heading links, [#661](https://github.com/kyleve/Stuff/pull/661) for prose with commit IDs and [#655](https://github.com/kyleve/Stuff/pull/655) for directory and external references. Keep the latter references readable without inventing line highlights. Also exercise an absent section, a file path, the two-sided example and a Markdown source link to unchanged lines beyond a hunk. Verify both the expanded context and the fallback when that context is unavailable.

Edit only the PR body, then push a rename with a stale link. Check partial placement, both line ranges, source labels and a historical plan whose own focus never changed. Toggle back to the full diff and verify identical coordinates.

Compare the complete file inventory with Git in a disposable stacked repository. Change the base and head independently, interrupt loading and withhold a large blob. Account for every missing item explicitly. An old response cannot replace a newer review. Include a malicious filename and a plan with unsafe markup. Reading a PR leaves the checked-out branch, index, working files and review decisions untouched.

## Progress and resume

December 7, 2026 · The owner selected discovery, layout, stack jumps and snapshot comparison in [the PR design discussion](README.md#designing-pr-review). This extends the earlier [compact map](README.md#compact-review-map-decision) and [independent reader](README.md#pr-review-decisions). Keep progress marks in 04d.

December 8, 2026 · The owner revised [Q-41](README.md#designing-pr-review). Explicit named references and agent registration replace ancestry matching, automatic checkout creation and service-driven Git updates. The example is a proposed authoring format.

December 8, 2026 · The owner simplified registration in [Q-41 and Q-47](README.md#designing-pr-review). Reuse the registered reader for rich plans so an agent can prepare one verified destination. Ordinary diffs still work without setup.

The owner authorized the five implementation PRs and kept installed trials open for acceptance.

The isolated reader opened #687 with 55 changed files, the eleven-member stack and revision twelve. A disposable Git fixture reached the final deletion in a 3,001-file comparison. The #539 trial verified both sides of an LFS snapshot. The first simulator pass exposed a cold-link positioning bug. The focused rerun passed after tracking the visible rows. Independent review found that a retired PR binding could still use a standalone plan. Queued sends now carry the original binding and recheck it before delivery. No installed service or pairing changed.

Published [the native PR reader in #689](https://github.com/kyleve/Stuff/pull/689) at [3a8ee2757](https://github.com/kyleve/Stuff/commit/3a8ee2757d41c8e88a246894a5d36abae6827b1b). The host, native reader and authoring guidance have separate commits. After independent review, a retired binding rejects old sends even if the same checkout is registered again. Discovery retains clearance obligations from PRs the owner has never opened. Confirmed account loss retires access. Historical recovery, focus bounds and translucent pixel comparisons have regression coverage.

`mise exec -- ./test --base codex/mr-review-pr-plan` passed architecture, host and transport checks, 76 simulator tests and four snapshot suites. The hosted jump reached the last deletion without reading intervening patches. A fresh disposable HTTPS pairing rejected anonymous and mismatched requests, opened #687, checked its plan association and fetched a pinned patch. That trial caught a missing route, now covered by the transport suite. The [two simulator captures](https://github.com/kyleve/Stuff/pull/689#discussion_r4844947215) show the same fixture.

Keep acceptance open. Exercise the installed laptop, physical controls, VoiceOver, coordinated publication and remaining cross-device cases against the checklist above. No upgrade was installed.
