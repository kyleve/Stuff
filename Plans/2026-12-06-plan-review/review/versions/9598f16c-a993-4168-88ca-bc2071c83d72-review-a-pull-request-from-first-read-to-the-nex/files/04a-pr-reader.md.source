# 04a — Read the code and its plans in one PR

- **Status** ready
- **Depends on** [05 — Review from the laptop](05-tailscale.md), building on [04](04-review.md)
- **Shared context** [PR review example](README.md#review-a-pull-request)

Open a PR and see what changed, what the author intended and what is still being discussed. In the dependency upgrade example, jump from the changed package version to the trial results and back to the same diff. If the author updates the plan tomorrow, you can still tell which proposal accompanied the code you read today.

## Review focus

- [Open a review](#open-a-review-on-the-laptop). Can you read the full patch without clicking through GitHub’s file limits, then switch stack members and return to the same line?
- [Compare a snapshot](#compare-a-snapshot). Would a missing side or a size change be obvious enough to prevent a false match?
- [Save the first plan comment](#save-the-first-plan-comment). When two PRs share a plan, is it clear where the conversation lives and what happens after a rebase?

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

## Embed the existing plan reader

| PR contents | What opens |
| --- | --- |
| No associated plan | A normal diff. No empty plan workflow to complete. |
| One or more changed series | Discover the owning series from both sides of the complete path list before filtering. Group changed pages, assets, history, guidance and threads under their overview. List each series once. |
| Relevant plan lives elsewhere in the repository | Allow an explicit association. Label its source and revision. Never guess by date or title. |
| Moved, deleted or incomplete plan | Offer the original side when available. Identify missing context. Do not silently display a similarly named plan. |

A **Plans** view opens the same reader, comparison controls and discussion identities used outside the PR. Start at the PR head, or label the original side for a deletion. Resolve unchanged siblings and figures from that tree. Keep the raw Markdown diff available. Never treat an archived copy as another live series.

Offer **Live draft** separately when the designated checkout exists. Label the source of the current conversation even beside historical content. A local comment on the PR version retains its original target and goes through the same checked writer and completion gate as standalone review. If a writer cannot be prepared safely, keep the pinned content readable and the unsent text recoverable.

Carry [R-19](README.md#requirements) into that same plan composer. Default each message to **Add to batch**. **Ask now** requests one contextual answer in the plan thread, including when the question concerns a historical figure. Keep it open for the owner. Edits and publication wait for a separate request. Questions on raw code follow [04c](04c-code-discussion.md#ask-about-code-in-private).

For [guidance](03-discussion.md#leave-guidance), distinguish notes in the pinned tree from the current checkout’s notes. Verify that a PR touching only a note still opens its plan. A proposed change to a requirement in the diff cannot replace the owner’s decision. Require separate access for live guidance and any linked private context.

## Save the first plan comment

Imagine the reader PR and its child both change this plan. You select a sentence on the child and choose **Add to batch**. Show the source revision and the conversation destination. Reading alone creates no checkout. On the first save, reuse the designated conversation or let the mini prepare a private, persistent checkout automatically. Reopening the parent shows the same discussion beside its own older text.

The **writer** is the one checkout where this plan’s live conversation is saved. In this example it follows the child PR. If the child adds a test, the mini can advance and keep your unpublished comment. If the child is rebased, you can still read the new patch. The saved comment stays in the old checkout and unsent text stays in drafts while the agent reconciles the two histories.

**Find the conversation.** Treat a plan and its continuous history as one lineage. Start with explicit associations. Otherwise require the same authorized repository, verified stack relationship, an unbroken series path across the relevant ancestry and compatible history and discussion records. Shared titles or paths alone are insufficient. If there are competing writers, missing history, a move or a fork, show candidates with branch, source and pending work. Ask the owner to link or separate them. Never merge conversations automatically. Remember the decision. A new answer cannot redirect an old queued send.

**Create once.** Reserve one writer per lineage in the service before materializing anything. Recheck competing first saves under that reservation. Use the verified PR head as the starting tree for a new writer. For a deletion, require an explicit surviving destination or leave the text unsent with the original side attached. Keep a stable private local branch and registration, with the chosen upstream PR recorded separately. Expose only the designated series from a managed checkout. Never switch the owner’s working branch, follow a fork’s remote instructions, enable ACP or push as a side effect.

Use an isolated Git store with trusted configuration. Materialize only safe regular plan inputs. Reject unsafe paths, case collisions, symlink traversal, filters, hooks and submodules. Keep excluded paths outside the working set without staging deletions. Validate the series before registering it. Write through the existing checked discussion transaction. Record the target and operation ID before acknowledging the saved file. If interrupted, find the reserved writer and existing event before resuming. Keep the original draft on any failure. Show where the agent can find the checkout and which PR a later requested publication would target.

**Follow one upstream.** A visit to a sibling never retargets the writer. Advance only a managed checkout, along the designated PR’s verified ancestry. A separately registered human checkout stays under its owner’s control. The pinned view can always show a newer comparison independently. On retarget, deletion, rewritten history, unexpected local commits or overlapping changes, pause with both revisions, unpublished paths and an agent handoff. Keep the old discussion readable. Require reconciliation and an explicit destination before resuming. Never auto-stash, discard, merge, force push or copy an event into two conversations.

**Check the history even on a clean branch.** A push could drop a published thread or append a plausible resolution under the owner’s name. On import verify the provenance of owner decisions before relying on them. On advance also check that prior validated revisions, events and guidance survive intact as established history. A missing record, divergent history or unverified decision pauses reconciliation and withholds clearance. Retain both sources and ask the owner to verify disputed actions.

**Protect local saves.** Serialize managed updates with CLI and service writes using a stable lock outside the changing files. Pause during an agent editing handoff. Check local branch, index and working bytes, including untracked events. Stage the candidate privately. Permit only a fast-forward that preserves every local change, or finds its exact published bytes already present. Validate the resulting plan, history and discussion together.

Keep the registered root, physical series directory and symbolic branch stable. Replacing the series directory changes the identity used in links and receipts. Journal old and proposed tips, changed paths and verified recovery bytes privately before installing. Serve no mixed state. Recheck before each replacement and before committing the tip. On restart complete a proven transition or stop for reconciliation with both sets of bytes intact. External edits the service cannot exclude require a paused handoff.

**Recover before reading.** A sparse working tree can still list other indexed plans. Restrict enumeration, asset reads and CLI operations to the registered series. Make both service and CLI discover the same managed registration from trusted local state. Even with the listener stopped, enter the recovery check before reading or writing. Follow the [shared lock order](SYNC.md#what-swiftdata-stores) whenever both store and series are needed. A pending install must finish or remain visibly paused before a reader can see the result.

Keep managed checkouts and unfinished recovery records outside disposable caches. Before a [private reset](06-api.md#reset-private-state), finish or reconcile pending installs and preserve the writer mapping, unpublished inputs and obligations. Never abandon a half-installed tree.

**Retain the writer.** Closing or merging a PR ends automatic tracking of that upstream. Keep the checkout, standalone link, pending work and obligations. Let the owner explicitly choose a successor or retire the registration after inspecting unpublished work. The mini can explain where a batch belongs even when the intended upstream is read-only. Publication still requires the normal authorized branch and PR workflow.

## Which PRs count toward plan sign-off?

Extend [04’s check](04-review.md#when-can-the-agent-declare-success) from a linked PR to the full set associated with the series. Include existing links, changed series and explicit associations, even when the plan itself was unchanged. Keep confirmed associations discoverable in the series handoff across checkouts. Record discovered obligations privately until the next authorized handoff carries them into Git. Reconcile both sources before clearance. An incomplete discovery pass or missing handoff blocks a clear result. Track their provenance. A navigation preference, filter, closed window or later push that drops the plan file must never remove a review obligation. Record corrections to mistaken associations and why they no longer apply.

Discovery creates a possible obligation. It grants no authority to read another repository. Use the [operator-approved sources](../../MrReview/Tools/Clearance.md) for authenticated lookups. Withhold clearance for a candidate needing classification or access. Show a generic blocker when details are outside the paired library.

Refresh every authorized linked review for relevant feedback before sign-off. Record the checked set and revisions, flag inaccessible sources and show which PR still blocks. Keep private code questions and drafts separate from submitted feedback and clearance evidence. Show outstanding drafts separately. Let the owner raise a material plan question in the plan without copying a private exchange automatically.

## Build in this order

1. **List enabled sources.** Add a local setup command to enable, inspect and retire a canonical GitHub repository on the mini. Bind it to the verified host, account and stable repository ID. Extend the [existing service](README.md#what-already-works-on-the-mini) and authenticated REST inventory with paginated open PR summaries and a checked link resolver. Follow every page. Through the read-only GitHub adapter, page over the PR’s stack entries. Check size, positions, member access and actual base refs. Recheck membership after paging. Coalesce upstream refresh across devices, back off on errors and expose per-source freshness separately from connectivity. Fetch full comparisons on demand.
2. **Pin one comparison.** Read PR identity, target ref, base tip and head through GitHub. Fetch into a private bare store from the approved remote, including the PR head ref for forks. Verify object IDs, history and the merge base. If several bases are possible require a verified GitHub comparison base or show the gap. Recheck metadata before exposing the result. Retry a moving pair within a bound, then offer refresh. Never mix generations. Keep the body and focus version separate so a description edit needs no new patch.
3. **Serve the whole patch.** Build a paged manifest from NUL-separated Git records between merge base and head. Preserve raw path bytes, modes, blob IDs and both names. Give paths opaque handles so unusual names cannot alias. Keep rendering order stable. Fetch bounded file slices, context and image pairs by comparison and handle. Disable hooks, replacement objects, external diff, text conversion, filters and implicit network reads. Isolate trusted fetch from these local reads. Report incomplete inventory independently of individual blob failures.
4. **Keep a stable target.** Return the comparison ID, file handle, old or new side, original range and context digest with each selection. Keep canonical hunk boundaries independent of wrapping, extra context, layout and folds. Pin objects with private refs before exposing a comparison. On restart reconcile refs with saved records. Retain inputs for active readers, pending writes and later review baselines. Bound unused history, show expired destinations and never redirect an old link to today’s lines.
5. **Wire up the reader.** Extend the shared destination type, transport, cached reads and per-window navigation. Build the header, virtualized patch, images, focus, map and accessible destination list on that same manifest. Test adding and cancelling slow reads while switching PRs. Keep scroll and focus out of shared review marks. Use changed-line counts for text, one stop for non-text items, and the destination list for collisions. For plans count source characters once per owning section and include figures. Check the estimates at both widths.
6. **Open the plan and preserve its target.** Extend the portable series loader to read bounded, verified tree blobs for Markdown, history and assets. Add a Git revision target alongside draft and named revision targets in discussion validation, evidence, replay and agent context. Persist repository, commit, path, original excerpt or figure digest and the evidence needed after Git cleanup. Recheck the designated writer on every save. Test replay after losing the original commit. Extend the existing linked-review check with durable association sources and explicit corrections.

## Acceptance and verification

Use the [shared checks](README.md#how-to-build-and-check-each-pr-phase). Enable one of two accessible repositories. Create a fixture stack with a draft, an unrelated branch with a similar name and a closed parent. Verify automatic discovery, direct links, source removal, stack jumps and independent positions. Scroll across a synthetic 3,001-file patch and jump directly to the last deletion. Check identical coordinates in both layouts and after a delayed first image arrives.

Compare identical pixels with different file encodings, a one-pixel alpha change, a size change, a deleted image and corrupt or unavailable LFS data. Zoom, flip, sweep and check the difference mask at the same coordinate. Verify no false clean result and no unrequested bulk snapshot downloads.

Check [stories 07, 10 and 19](README.md#user-stories) against [R-13, R-14, R-22 and R-37](README.md#requirements) and the [scope boundaries](README.md#not-required-and-explicitly-avoided). Try the same comparison on a phone and a wide Mac window. Include a large file, a one-line deletion, a snapshot, an unavailable file and a plan with a figure. Compare positions before and after folding, resizing and opening the embedded plan. Scrub, cancel and jump using touch, pointer, keyboard and VoiceOver. Every destination must remain reachable. No navigation action records a review decision.

Exercise a code-only PR, a plan-only PR, multiple series, a deleted page and a PR with an unchanged linked plan. Switch from a pinned figure to a different dirty draft and back. A direct plan link and the embedded view must show the same saved thread. Preserve diff position through the round trip. Opening a plan from a chat link must still reach the precise review when its PR has closed.

Race the first save from two devices on adjacent stack members. For independent comments expect one writer and two separately anchored threads visible from both PRs after restart. Repeat with two versions of one shared draft on a compatible target. Expect both messages once in one thread. Repeat with an unrelated same-name series and an ambiguous fork. Verify the owner chooses before either ambiguous save. Advance the designated upstream past a disjoint local comment. Interrupt creation and update at each durable boundary, including just after saving the event. Reopen and check comment bytes, identity, pending sends and unchanged pairing. Try an overlap, history rewrite, closed PR, unsafe checkout path and a competing agent edit. Verify a visible pause, intact recovery inputs and no push. Reconcile and resume deliberately. Stop the listener mid-update. Try a CLI read and a replay with the old operation ID, with one sibling present only in the index and another on disk. Verify recovery runs first, both siblings stay inaccessible and the original app link and receipt still work.

On a clean writer, try dropping an open thread, forging an owner resolution and replacing an old revision during an otherwise valid advance. Verify the evidence survives and sign-off stays blocked. Interrupt an install and request a private reset. Verify the recovery record and unpublished work survive. Inject a reference outside the allowed sources and retire a previously allowed PR. Check the network log and paired response for unauthorized reads or disclosure.

Link the same series to two PRs, leaving a relevant unresolved thread only on the second. Verify that sign-off stays blocked from either entry point, including after filtering, reopening the checkout or losing access to that PR. Exercise an unrelated thread and a private draft separately.

Capture small fixtures for the existing formats. Use [#664](https://github.com/kyleve/Stuff/pull/664) for pinned heading links, [#661](https://github.com/kyleve/Stuff/pull/661) for prose with commit IDs and [#655](https://github.com/kyleve/Stuff/pull/655) for directory and external references. Keep the latter references readable without inventing line highlights. Also exercise an absent section, a file path, the two-sided example and a Markdown source link to unchanged lines beyond a hunk. Verify both the expanded context and the fallback when that context is unavailable.

Edit only the PR body, then push a rename with a stale link. Check partial placement, both line ranges, source labels and a historical plan whose own focus never changed. Toggle back to the full diff and verify identical coordinates.

Compare the complete file inventory with Git in a disposable stacked repository. Change the base and head independently, interrupt loading and withhold a large blob. Account for every missing item explicitly. An old response cannot replace a newer review. Include a malicious filename and a plan with unsafe markup. Reading a PR leaves the checked-out branch, index, working files and review decisions untouched.

## Progress and resume

December 7, 2026 · The owner selected discovery, layout, stack jumps and snapshot comparison in [the PR design discussion](README.md#designing-pr-review). This extends the earlier [compact map](README.md#compact-review-map-decision) and [independent reader](README.md#pr-review-decisions). Keep progress marks in 04d.

No implementation yet. After authorization and the 05 checks, start with repository discovery and verify stack metadata. Record results for each step, then run acceptance and publish as described in the shared checks.
