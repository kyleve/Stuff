# 04d — Resume an incremental review

- **Status** executing
- **Depends on** [04c — Code discussion](04c-code-discussion.md)
- **Shared context** [Returning to a review](README.md#return-to-a-review) and [Q-20](README.md#incremental-review-decision)

## Summary

Showing only changes since the last visit can hide entire files a reviewer never read.

1. **Resume with the remaining files and plan pages first.**
2. **Compare changed files with the versions you reviewed.** A changed file you skipped or left unfinished reopens in full.

## Returning after a new push

On Monday you finish reviewing `RetryPolicy.swift`, skip a snapshot and read six of the ten changes in `RetryTests.swift`. On Tuesday all three files change. Show what changed since you finished the policy, show the updated snapshot and open the **entire current test diff from the beginning**. You can still find the line where you stopped.

One file gets one decision. In a rendered plan, one Markdown page counts as a file. The reader can remember a line, hunk, section or figure as precisely as before. Only an explicit whole-file decision changes progress.

## Review focus

- [Resume after a push](#what-comes-back-into-view). If you were halfway through a file when it changed, can you start fresh without losing your old place?
- [Read the review map](#read-the-review-map). Can you tell which files returned while the marker stays inside the file you were reading?

## What comes back into view?

![Illustrative return to review. A completed file gets a comparison. An unfinished file opens in full even though the reviewer reached change six.](illustrations/incremental.svg)

After a push, **Resume review** opens **Remaining** on the latest verified comparison. Start at the first outstanding file in the original order, including earlier files behind the marker. For each file use the following rules.

| Previous decision | What opens |
| --- | --- |
| Reviewed, still identical | Keep it reviewed. Leave new discussion reachable. |
| Reviewed, now changed | Return it to Remaining. Show the difference since that file’s completed review. Offer the full current patch alongside it. |
| Skipped | Count it separately while identical. On change return it with **Changed since skip** and the full current patch. |
| Never finished, new or reset | Show the full current patch. If the file changed, start at the beginning even when some hunks are identical. |
| Withdrawn or uncertain | Explain what disappeared or could not be compared. Show available evidence and keep the file outstanding until inspected. |

This applies on repeated pushes too. Suppose you finish version A, start reviewing the changes in B and get another update C before finishing B. Open the full C patch. A remains available for comparison. If B passed by without anyone opening the file, compare C with A. A background refresh alone cannot interrupt a review. If you did start B, review C in full even when C restores the exact contents of A. An interrupted review or a withdrawal takes precedence over an older matching mark until you decide again.

**Full patch** means the complete change for that file against the PR’s current comparison base. For a plan it means the whole page. Normal reversible folds still apply. Leave **Show everything** available and disclose what is hidden. Never restrict an unfinished file to changes since a visit.

Resume chooses the first remaining file after a push. Within that file, restore your place if its patch is unchanged. For example, a push elsewhere leaves your place in B intact when you next open it. Without a new comparison, resume directly at the last reliable place. A direct link, **Last position**, explicit [device handoff](SYNC.md#continue-on-another-device) or already open window keeps its requested target. Offer refresh without moving an active reader. Explain a lost location. If refresh fails, label the last known comparison and offer retry.

## Finish a file

Offer **Mark file reviewed**, **Skip file** and **Mark unreviewed**, with undo. Use **page** in the plan reader. Put the action within reach anywhere in the file. Opening, scrolling to the end, commenting, folding and following links never finish work. Provide no hunk or section checkboxes, partial credit or automatic carryover for matching fragments of a changed file.

In the [lockfile example](04b-diff-rules.md#read-a-mixed-hunk), two lines fold beside the version. The whole example file has **six** folded lines across three replacements. Offer **Mark file reviewed · includes 6 folded lines**. One action covers the entire file. Include offscreen, skimmed and filtered material in the disclosure, with the same scope clear to VoiceOver. No extra confirmation is required. Changing a display rule leaves the decision intact. If a required image, page asset or part of the patch is unavailable, explain the gap and keep the file outstanding.

Keep discussion, [guidance](README.md#carry-guidance-into-implementation) and clearance separate. A new reply or changed requirement can need attention on an unchanged reviewed page. The note’s own Git diff follows ordinary file rules. No mark accepts guidance, approves, resolves, publishes, narrows agent coverage or changes [sign-off](04-review.md#when-can-the-agent-declare-success).

## Read the review map

Keep the [single strip from 04a](04a-pr-reader.md#find-your-place). Size segments by content. Give each file one state across its whole width. In a plan, section boundaries can still guide a jump within a page. They all share that page’s state.

![Illustrative seven-file map. File two was reviewed and file three was skipped. Both change and return, taking the remaining count from three files to five. The blue marker stays in file four.](illustrations/compact-map.svg)

In this separate example only files two and three change. The seven files occupy 12, 18, 8, 30, 10, 16 and 6 percent of the strip, excluding gaps. Keep the same sizes in both panels. The blue marker locates the second of four changes in `RetryPolicy.swift`. That file still counts as one remaining file. The two diamonds are already included in the five remaining after refresh.

Use labels and shapes as well as color. Give accessible counts and names in the destination list. Scrub to any change. **Next remaining** jumps by file and offers to wrap. Include folded files and count work outside **Focus only**. Keep skips separately reachable. When nothing remains, still show unresolved discussion and any uncertainty about coverage.

## Compare against what you marked

Use the [pinned PR comparison](04a-pr-reader.md) and [plan inventory](02-history.md) to keep one saved comparison per reviewed file. Different files can have different review dates. The following inputs decide whether a review or skip survives.

- **Code.** Use the registered repository, PR and file paths. Check both sides of the unfiltered patch, including additions, deletions, canonical source context before any personal expansion, modes, renames and binary identities. Ignore display settings and commit IDs alone. An identical patch survives a rebase. A changed old side at an identical head brings the file back. When showing the personal comparison, identify both endpoints and show which side changed. If only the old side changed, show that difference even when comparing heads would look empty. Keep the actual PR patch one action away.
- **Plans.** Use the authorized series, page path, full Markdown and referenced figures, including changes to image bytes alone. A shared figure change returns each affected page once. Retain the inputs for a reviewed live draft without forcing a named revision. Share a decision between standalone and embedded views of the same verified page version. Keep the raw Markdown patch separate. Visiting history cannot move the live review backwards.
- **Withdrawals.** A deletion in the patch has its own old side. If a file drops out of the patch entirely, or a plan page disappears, list the withdrawal once even without a map segment. Keep it reachable through **Next remaining**. Allow acknowledgement against that version. Reappearance requires a fresh review. When a rename or match is uncertain, show the full available change and explain the uncertainty.
- **Comments.** A personal comparison may contain lines absent from today’s patch. Verify the real pinned target before composing or submitting through [04c](04c-code-discussion.md). Keep historical links and drafts. File progress never changes a thread’s side, range or audience.

## Build in this order

1. **Inventory whole files.** Use the service’s complete PR manifest and plan inventory before applying filters. Fingerprint the ordered patch and metadata for a file, or the page and assets for a plan. Count a rename pair once when established. Never match individual hunks across pushes. Verify coverage independently from a fold or a mark.
2. **Save explicit decisions.** Store progress privately in SwiftData on the mini, scoped to the owner, registration and review. Bind the action to the file version, prior decision version and operation ID. Commit the checked decision and receipt together. Reject stale or conflicting writes visibly. A delayed save can never finish newer work. Undo restores the previous decision and interruption state only if still current. Advance the generation on reset or undo. Reconcile retries through [sync](SYNC.md).
3. **Refresh by file.** Compare each saved version with the new complete inventory. Remember the version when a reader actually opens an outstanding file in the current review. Ignore background fetches, scrub previews and historical views. If that version changes before the next decision, default to full until a decision. One interrupted file needs only this flag and its last completed comparison. Keep the flag through restart. A late opening from another device can return a changed file to Remaining within the same decision generation. It cannot undo a newer mark. If history is uncertain, default to full. Rebuild map counts, filters and inbox reasons from the same result.
4. **Restore on demand.** Share [one bookmark per device and review](SYNC.md#continue-on-another-device). Keep the pinned comparison and a precise reading anchor. Reveal that location on request using this window’s settings. Keep synced drafts and evidence of interrupted reading independent of the bookmark. Recheck access before showing a title or count.

### What survives cleanup?

Keep the inputs needed for completed comparisons, retained undo, outstanding removals and unresolved sends. Deduplicate identical private bytes. Start with one undo per review and expire unreferenced comparisons after 30 days. Warn before releasing baselines. Refuse a mark if its evidence cannot be saved. Never discard a draft to make space. On restart verify retained bytes. If a required input is lost, explain the gap, count the file as outstanding and offer full inspection. No cleanup publishes to Git or GitHub.

## Acceptance and verification

Run the [shared checks](README.md#how-to-build-and-check-each-pr-phase) for [R-26 and R-37](README.md#requirements), [stories 13 and 19](README.md#user-stories) and the [scope boundaries](README.md#not-required-and-explicitly-avoided).

1. Reproduce Monday and Tuesday. Change only the tenth hunk of the unfinished test file. Verify all ten are available from the beginning, with no carried marks on the first six. Repeat on a second device after restart. Finish the file, push again and check the comparison starts from that completed version. Repeat the A–B–C interruption with C identical to A. Open B offline, visit another file and reconnect late. Expect full review once the mini learns about B. Mark C and undo. Verify the interruption returns. Repeat after a newer explicit decision and verify it survives the late event. Then leave B unopened while the mini refreshes twice. Expect C compared with A. Push an unrelated edit and verify the unchanged reading position.
2. Reproduce the seven-file strip. Cancel a scrub, then jump into file four. Check marker and Back behavior. Verify the totals before and after the push. Fold a returning file, use **Focus only** and reach it through **Next remaining**. Check the whole-file disclosure on the lockfile with changes offscreen. Mark, undo and reset. Verify one mark per file throughout.
3. Exercise identical rebases, base-only changes, split hunks, a renamed file, withdrawal and reappearance. Check both source sides and real comment targets. Change one referenced image shared by two plan pages and one unrelated reply. Verify exactly two pages return and the reply stays visible. Repeat on an unfinished page and an older named view.
4. Race two windows, lose a receipt, insert a hunk before a delayed save and replay an old action after reset. Simulate disk exhaustion, missing inputs and cleanup during submission. Check visible conflicts, intact drafts and independent window positions. Verify that two windows on the Mac share only one outgoing bookmark for that review. A delayed save cannot replace the newer location. Verify no unintended Git or GitHub writes, including at zero remaining.
5. Record retained bytes and any unnecessary rereads on a real laptop review. Carry the cases through [the phone trial](05a-phone.md), [matching builds and resets](06-api.md) and [delivery](07-ios.md).

## Progress and resume

December 7, 2026 · The earlier design combined the [compact map](README.md#compact-review-map-decision) with independent hunk and section histories.

December 8, 2026 · Q-47 keeps window presentation local. Changing a bookmark cannot hide unfinished work.

December 8, 2026 · The owner simplified [Q-44](README.md#designing-pr-review) to whole files. Reopening an unfinished file costs some rereading and removes the need to infer how individual edits moved. Keep [Q-20](README.md#incremental-review-decision) and precise handoff.

[Implementation and verification](https://github.com/kyleve/Stuff/pull/692) cover whole-file marks, withdrawals, saved comparisons, late visits and ordered device positions. Before the rebase, `mise exec -- ./test --base codex/mr-review-code-discussion` passed against #691. After tightening window ordering, 102 simulator tests and four snapshot suites passed. An isolated paired client opened #687, checked the named revision and verified mark, retry and reset for the PR and live plan. Still measure retained bytes and extra rereads during installed review. Exercise two windows, disconnected devices, keyboard and accessibility.

**Resume at [062ef6279](https://github.com/kyleve/Stuff/commit/062ef6279057c7a3640d2c5a9b59f576f9f9c1d6).** The [seven-file example](https://github.com/kyleve/Stuff/pull/692#discussion_r4845399512) keeps the reading position while two files return. Review fixes cover withdrawals between visits, missing evidence, a visit delayed by 90 days, cross-window bookmark order and retry after one failed mark. The isolated #687 exercise retained 40 progress inputs totaling 646,959 bytes, excluding Git pins and database overhead. Repeat with a real review on the laptop.
