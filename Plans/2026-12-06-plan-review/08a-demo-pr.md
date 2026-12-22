# 08a — Give Mr Review a standing demo PR

- **Status** executing
- **Builds on** the [PR reader](04a-pr-reader.md), [plan discussion](03-discussion.md), [whole-file progress](04d-incremental-review.md) and [built-in protocol viewer](08-visualizations.md).
- **Tracking** [PR review](https://linear.app/kve/issue/STU-369) and [protocol visualizations](https://linear.app/kve/issue/STU-370)

## Summary

Changing the review example with every build makes it hard to tell whether the reader improved.

1. **Revisit the same draft PR on Mac and iPhone.** Compare the plan, code, snapshots, diff rules and protocol viewer against one familiar example.
2. **See which files return after a follow-up push.** Check a changed file, an unfinished file and an unchanged file against the first visit.

## A late reply to a recording request

Open one familiar PR on the Mac or iPhone after a Mr Review update. Read its plan, inspect the same change and answer one question. If permission arrives after someone turns recording off, what should the screen show? Returning to the same files makes it easier to notice when navigation, readability or playback gets better or worse.

## Keep one PR to come back to

When this step is executed, branch from current `main` and open a draft PR **into `main`**. Identify it in the title as a standing demo and leave it open and unmerged. Its diff contains the example under review. Changes to Mr Review itself continue on [#714](https://github.com/kyleve/Stuff/pull/714). Give the demo PR a short tour in its description with a starting file, a question for each stop and links to exact examples. Use its GitHub URL as the stable entry point. Record the current Mr Review comparison link here or in chat. Putting that link into the PR description would itself create a new comparison.

### Prepare the example once

Use a readable code hunk with one behavior change and one generated value. Link the behavior change from **Review focus** in the PR description. Supply head rules covering the four criticality levels and a nested exception for light and dark snapshots alongside an extra variant that folds. Make a small, visible change to an image already on `main`, keeping its framing and dimensions. Confirm that both image versions load on the mini.

Change the tracking model or a case under `Where/Specifications/TrackingReconciliation`. Run the trusted checker against the exact demo commit, requesting the successful `current` witness as well as the broken case. A passing summary alone has no states to play. Finalize the PR description and focus links, open the current comparison, then import the receipt there. Capture again for a new head. A description-only edit also creates a comparison and needs a fresh import of the matching receipt. [Capture and import](../../Apple/Apps/MrReview/Tools/README.md#record-a-protocol-execution)

Give the sample plan its own series, a figure and two named revisions with change notes. Include a **Review focus** link to a unique heading or figure in the selected revision. Use fictional discussion throughout. Register that series in the mini’s primary review checkout, include its matching files and history in the demo diff, and name the series, phase, revision and planning PR in the demo’s **Plan** section. Once the PR has a number it can identify itself as the planning PR for this example. Verify the association from the PR before leaving comments. On later updates, preserve the registered checkout, drafts and discussion when copying new revisions. [Plan registration](../../Apple/Apps/MrReview/Tools/README.md#connect-a-plan)

## What to try

| Stop | Reviewer action and visible result |
| --- | --- |
| Home and the diff | Find the demo in **All reviews**, then reopen it by link. When it has remaining work, look for its grouped row on **Home**. Jump between files using the file list, compact progress strip and Mac keyboard controls. Inspect the same hunk in unified and wide side-by-side layouts. |
| Focus and folding | Follow a PR focus link to the behavior change. Open **Preview head rules** and inspect the proposed changes. It shows a bounded sample. Link the snapshot exception in the proposed TOML so it is easy to find even when the preview omits that file. Only settings already on the PR base affect individual lines in the live diff. Try a temporary whole-file criticality override in the reader, expand the file and clear the override. If a matching content rule later lands on `main`, revisit the mixed hunk and reveal just the folded edit. |
| Images | Flip between Before and After, move the overlay slider, then choose Pixel difference. All three should point to the same changed region. |
| Plan and discussion | Open the linked plan from the PR, compare its revisions and isolate its focus areas. Comment on a sentence or figure, add guidance and inspect a batch. Stage a code comment separately, confirm the draft is private and submit deliberately to the demo PR. Open the resulting GitHub thread, stage a reply and submit it. The reviewer can resolve or reopen it. Demonstrating **Ask now** requires an explicitly connected demo conversation. |
| Protocol playback | Open the model folder and follow the permission step to source. If the PR base has no viewer rule, choose **Enable protocol views for this PR** in the rule preview screen. Play both recordings. In the successful run the recorder and UI end Off. In the broken run the UI says On while the recorder is Off. Pause where they diverge and share that state. |

## Give incremental review a real second visit

Pause after the first push so the reviewer can mark two files and leave another partly read. Then push a small follow-up to the same branch. Edit one marked file and the partly read file, and leave the other marked file alone. Refresh and open the current comparison, or use **Resume** from Home. An already-open window stays on its pinned version. The edited mark returns to Remaining with a comparison to what was reviewed. The unchanged mark stays complete. The unfinished file opens in full. Open a shared link to the earlier comparison and verify it still names that version.

After each push, update the PR’s **Review focus** links to matching lines on its current head or merge base. Keep both commit IDs and their historical comparison links separately in the tour. To repeat the exercise later, mark the current files and append another small change. Preserve the original commits and discussions. Try the Mac-to-iPhone handoff with a saved draft or an offline mark on the owner’s paired devices. Reconnect and let the mark sync before checking it on the other device. They share progress. A Mr Review link reopens the target on a device that already has access. When reporting a problem, include the app build, device, exact target link and expected and observed behavior. For example, “On Mac, this state link opens the right run but starts at state 1 instead of the shared state.” Retest that same link after the fix lands on #714.

## When the demo is useful

A reviewer can start from Home or the PR link, follow the tour without finding another PR, and describe a UI issue with a link another reviewer can reopen. Record what worked on Mac and iPhone, any setup an optional stop needs and any missing coverage. Keep the main tour short. Add optional stops for returning via a bookmark, snoozing a reminder, and asking the mini’s CLI to explain a folded edit. Link an existing stack for stack navigation. Add the [custom figure](09-custom-visualizations.md) to this same tour when phase 09 ships. Use the demo to collect evidence for the [device trials](05a-phone.md) where the checks match.

**Resume point · December 11, 2026.** Visit A is live in the [standing demo #715](https://github.com/kyleve/Stuff/pull/715) at [c63ea385d](https://github.com/kyleve/Stuff/commit/c63ea385d05aaa25476a070e18b0f7fd1bff0a2e). The mini resolved both code focus links and the registered plan. Both snapshot versions load. The model viewer has a successful late-permission witness and the counterexample in which a late start publishes On after the recorder stops.

The owner can now mark the replay and dark Paused snapshot, then open the model README and leave it unfinished. After those marks sync, edit the replay and README on the same branch, update the focus links, capture and import evidence for that head, and verify Resume on the owner’s devices. Preserve the first comparison. The PR description contains the tour. The private app links were shared in chat. Physical Mac/iPhone interaction and the return visit are still open.
