# 04d — Resume an incremental review

- **Status** outline
- **Depends on** [04c — Code discussion](04c-code-discussion.md)
- **Shared context** [Returning to a review](README.md#return-to-a-review) and [Q-20](README.md#incremental-review-decision)

You reviewed the download logic on Monday, skipped a generated snapshot and stopped before the tests. On Tuesday the author changes one retry condition and updates that snapshot. You want just the new edit to the retry logic, the changed image and the **whole** test diff. A single “since Monday” comparison would lose tests you never read.

## Review focus

- [Read the review map](#read-the-review-map). After a push, can you spot the two changes that need another look, even when one is folded?

## Read the review map

Keep the [single strip from phase 4a](04a-pr-reader.md#find-your-place). Its blue marker follows your reading position. Marks across the strip show what you have explicitly reviewed, skipped or still need to inspect. You can already have reviewed file five while reading file four. Moving backward leaves those marks alone.

![Illustrative compact map before and after a refresh. The marker stays in file four. An earlier reviewed edit and a skipped snapshot return, raising the remaining count from eight to ten.](illustrations/compact-map.svg)

In this example the author pushes two changes while you read `RetryPolicy.swift`. Offer to refresh the pinned comparison. Once you switch, keep your place if the same passage can be identified. Highlight both changes to your left. The snapshot may still be folded. You can jump back to it and return to the retry code.

The strip answers two different questions.

- **How far through the material am I?** Width follows content. The example gives the seven files 12, 18, 8, 30, 10, 16 and 6 percent of the available strip. Each change within a given file happens to be the same size here. Both versions have the same sizes so you can see just the changes in review state.
- **How much remains?** Count individual changes (hunks or standalone items such as an image). Count sections when reading plans. Marking a whole file updates the items it covers. Never count both the file and its children. Here 7 reviewed + 1 skipped + 8 remaining becomes 6 reviewed + 0 skipped + 10 remaining. The two returning items are already in that ten.

Show compact counts beside the map. Distinguish mixed states within a segment. Use shape or pattern as well as color, with named states and counts in the accessible destination list. In the scrub preview, say what changed since a review or skip. Keep new work and unavailable items identifiable too. If coverage is uncertain, say so before claiming nothing remains.

**Next remaining** should find earlier gaps too. Offer to wrap at the end. Use the whole authorized review even when the current filter hides work. Reveal a hidden target on request and restore the previous view on return. Keep deliberate skips separately reachable. A change of position, a filter or a new reply alone never changes the counts of reviewed items.

What if the author drops the last change in a file, or deletes an entire plan section? It may have no segment in the new map. Count a pending removal once and keep it reachable through the list and **Next remaining**. Label it as removed and show the earlier context when available. Never point to neighboring live text as a substitute.

## What comes back into view?

![Illustrative return to a review. Retry logic opens at the latest edit, an unchanged section stays reviewed, a changed skip returns and unseen tests open in full.](illustrations/incremental.svg)

Offer **Mark reviewed**, **Skip** and **Mark unreviewed** on plan sections, files and individual hunks. Allow undo. Show mixed progress within a file. A file action must state its scope and disclose folded or skimmed changes before including them. Keep unavailable material outstanding. Opening, scrolling, commenting, folding and following a link make no marks.

Offer **Resume review** at the last reliable location with a jump to the next outstanding item. If the location disappeared, explain and open the remaining list. Keep original document and patch order. The reviewer can switch between the full review and what remains, or inspect just changes since the last explicit review of each item. Show counts, including skips, hidden work, new replies and unavailable comparisons, even when nothing visible remains.

| Prior action | What to show on return |
| --- | --- |
| Reviewed and unchanged | Keep the mark. Fold in the remaining view. A new reply stays reachable even here. |
| Reviewed and changed | Bring it back. Label the exact earlier and current versions. Show the difference from what I reviewed, with a way to open the entire current item. |
| Skipped deliberately | Keep a separate count and a way to revisit. If changed, bring it back with the full current item and label the earlier skip. |
| Unseen, reset or new | Offer the full section or original PR comparison for that item. An earlier visit elsewhere gives no baseline. |
| Removed, ambiguous or missing | Show the removal or uncertainty explicitly, including old context when available. Offer full inspection or report the missing input. Never silently inherit a mark. |

Keep [focus and criticality](04b-diff-rules.md#when-focus-meets-criticality) independent. A changed folded snapshot can stay folded with a visible **Changed since skip** row. Count remaining items outside **Focus only**. **Show everything** restores context at the same location. Keep all threads discoverable, including detached ones. Keep the full review available to the agent. No progress action approves, resolves, publishes, changes required agent coverage or adds a [sign-off condition](04-review.md#when-can-the-agent-declare-success).

Try changing only a [requirement](README.md#carry-guidance-into-implementation) on a folded, reviewed passage. Surface the guidance change separately and reveal its target on demand. Keep the mark on unchanged prose. The note’s own Git diff still follows ordinary patch rules. Reading it cannot accept a proposal or satisfy a requirement.

## Compare what the reviewer actually saw

Use the [plan inventory](02-history.md) and [pinned PR comparison](04a-pr-reader.md). Each explicit mark refers to the exact material on screen. Two hunks in one file can have different baselines. A later file edit must preserve an unaffected hunk. A newly added hunk must never inherit an older file mark.

- **Plans.** Include the section's text and referenced figures, even if only image bytes changed. Cover introductory text outside headings. Retain enough private context to compare a reviewed live draft after it changes without forcing a named revision. Share progress between standalone and embedded readings of the same verified plan content. Keep the raw Markdown patch a separate review.
- **Code.** Compare both sides of the original patch, including deletions, path and relevant metadata. A rebase or line shift with the same identifiable edit preserves progress. If the old side changes at an identical head, show how the base changed the patch. Comparing the two heads alone would show nothing. Reconcile against the complete inventory before filtering, including edits withdrawn entirely. Let the reviewer mark an inspected removal against that revision. Bring the item back if it reappears. When hunks split, merge or repeat, carry marks only for provably identical material. Fall back to the full item when uncertain.
- **Comment targets.** A personal comparison can include lines that have no position in the current PR diff. Label its endpoints. Map back to the real pinned source before composing or submitting. Follow [04c](04c-code-discussion.md) when no current GitHub target exists. Preserve historical links and drafts.
- **Interrupted work.** Propose storing marks, comparison inputs and the last reading position privately on the Mac, outside Git, shared settings and GitHub. Scope them to the owner, service, repository and authorized plan or PR. Persist across restarts. Let the owner reset progress. Bound retention and explain when an old comparison expires. Losing progress must leave the underlying review usable.

A mark from a stale window can describe only the revision it displayed. Check the expected item and prior mark on save, reconcile retries and reject conflicting updates visibly. A navigation update must never write a review mark. An explicit deep link takes precedence over automatic resume. Recheck access to retained material before returning even a title, count or excerpt.

Implement [explicit handoff](SYNC.md#continue-on-another-device) alongside progress. Share per-window locations, pinned endpoints, filters, expansions and confirmed private drafts through the Mac. Offer a choice to continue from another session. Test two windows on different hunks, a late position update and a conflicting draft. Neither window should move until the reviewer chooses a destination. Surface this choice on Home in 04e.

## Refinement and proof

Apply [R-26 and R-37](README.md#requirements) to [stories 13 and 19](README.md#user-stories) within the [scope boundaries](README.md#not-required-and-explicitly-avoided). Reproduce the seven-file map on both platforms.

- Preview an unread hunk and cancel. Check that the reader, marker and saved handoff stayed put. Repeat and release. The destination opens and the marker follows. Neither action changes review marks.
- Mark that hunk and undo. Refresh with the two earlier changes hidden. Check the counts, changed indicators and round trip through **Next remaining**. Repeat in an embedded plan with a changed figure under a nested heading. Check that its section returns once, even with overlapping focus marks.
- Withdraw the only change in a file. Find the removal in the count, list and next action even though its segment disappeared. Check a rebase with identical inputs, a moved target and a missing comparison.

After 04c, inspect real section boundaries, hunk identities, draft lifetimes and storage costs. Use those results to choose the matching and retention details. Refine the controls with a mixed review before extending the API to a phone.

1. Reproduce the illustration. Review two hunks on different revisions. Change one and insert an unseen third. Check each comparison and count, undo a mark, restart and restore the same location. Repeat with a plan section, a figure-only edit, a deleted section and a new reply inside unchanged text.
2. Rebase without changing the patch, then move only the base so the old side changes. Try duplicate headings, split hunks, a withdrawn edit that returns after review and a missing old blob. Account for each item and check real comment coordinates from both views.
3. Hide a pending item with focus or a rule, then reveal it. Verify that a skip remains distinguishable, an open discussion still blocks clearance and zero remaining items grants no approval. Check Git and GitHub for unintended writes.
4. Race two local windows, lose a save acknowledgement, reset and replay an old mark. Confirm recovery never marks newer material. Carry these cases into [the phone trial](05a-phone.md), [matching builds and resets](06-api.md) and [delivery](07-ios.md).

## Resume point

December 6, 2026 · The owner chose the [compact map](README.md#compact-review-map-decision). Add review states and jumps to the navigation introduced in 4a. Refine the visual treatment against the actual reader.

The owner selected incremental review on December 6, 2026. Refine after the combined local review works. No matching, persistence or device behavior has been implemented.
