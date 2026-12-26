# 01 — Measure and reduce WebKit readiness waits

- Status: complete
- Depends on: None. The baseline was #511 at `f4e3b4c8c`.
- Shared scope: [US-01, requirements and exclusions](README.md#what-counted-as-an-improvement)

## Summary

Installer snapshots spent about 49 seconds waiting for WebKit before measuring pages.

1. **Identify navigation as the main cost.** It took about 46 seconds in the baseline.
2. **Keep the existing readiness checks.** Neither trial justified changing how fresh views load.

## Where the wait might come from

The installer snapshots spent about 49 seconds waiting for WebKit before the runner could measure the pages. If painting accounted for most of that time, a better signal for when the page was visible might help. If navigation dominated, changing the paint check would save little and risk capturing a page before it reached its final height.

## Where the page had to be ready

At the time, `assertHTMLSnapshots` created a fresh offline web view for each configuration. Once the runner mounted it, the measurement hook waited for navigation, fonts and two animation frames before reading the document height. Resizing the viewport could change the layout, so the hook repeated the paint and height check until the size stopped changing. The shared runner then settled and compared the final image.

We kept that contract throughout the experiment. Navigation failure, cancellation, an unsafe size or a height that never converged still had to abort the capture and restore the host. A faster result also had to preserve page isolation, fonts, edges and full height against the same references.

## What the timers showed

On November 16 we added temporary timers to [the original page wrapper](https://github.com/kyleve/Stuff/blob/7874e429213b46b5b48e3e5f043b2c4e5a9141f8/Shared/SnapshotKitTesting/Sources/SnapshotWebPage.swift). All 24 InstallerSite captures passed.

| Phase across 24 captures | Seconds | What the timer included |
| --- | ---: | --- |
| Setup | 0.383 | Outside the capture timer. Compiling content rules accounted for 0.173 seconds. |
| Navigation | 46.192 | Typically 1.7 to 2.1 seconds per capture. |
| Paint | 1.712 | 38 waits because some pages needed another layout pass. |

The full-suite callback total and this focused breakdown came from separate runs. The focused command was `./test --no-generate --only ToolsSnapshotTests/InstallerSiteSnapshotTests --timings --record never`.

## Why neither experiment shipped

We limited the investigation to two alternatives. Both cleared website data before each fresh view and left the paint and height checks in place.

1. We shared one ephemeral store within the profiling process. Navigation still took roughly 1.5 seconds per capture.
2. We also kept the previous stopped page alive until the next view existed. This gave WebKit a chance to keep its process alive without carrying the page into the next capture.

Both variants passed all 24 captures. Navigation still cost roughly 1.5 to 1.9 seconds per capture across the trials. [Apple’s website data store documentation](https://developer.apple.com/documentation/webkit/wkwebsitedatastore) explains why a nonpersistent store still matters for isolation. Pages using the same store can share cookies and caches in memory. A permanent change would need a clear owner for that state and a reliable reset between configurations.

That tradeoff resolved Q-02. We removed the timers and both prototypes. Independent review confirmed that [PR #512](https://github.com/kyleve/Stuff/pull/512) left WebKit source unchanged. The results went to [STU-122](https://linear.app/kve/issue/STU-122) for further navigation work.

## What changed later

[PR #559](https://github.com/kyleve/Stuff/pull/559) tried something outside our experiment. The [installer suite](../../Tools/SnapshotTests/InstallerSiteSnapshotTests.swift) now sends an ordered batch of documents to [one assertion](../../Shared/SnapshotKitTesting/Sources/AssertHTMLSnapshots.swift). That call owns one offline web view and reuses the view itself. The single-document overload still gives each configuration a fresh view.

At `e7f6b738b`, [SnapshotWebPage](../../Shared/SnapshotKitTesting/Sources/SnapshotWebPage.swift) clears website data between uses, loads each document and waits for embedded images to decode on the batch path. The [batch regression test](../../Shared/SnapshotKitTesting/Tests/AssertHTMLSnapshotsTests.swift) switches height, width and appearance to check that a previous page does not determine the next image. [Page tests](../../Shared/SnapshotKitTesting/Tests/SnapshotWebPageTests.swift) cover viewport reflow, edges and failure to converge.

This experiment is complete. Its timings describe fresh views only. Use the batch path as the starting point for any new installer profile.
