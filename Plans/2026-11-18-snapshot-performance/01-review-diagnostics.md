# 01 — Skip unchanged rows when describing a difference

Status: complete. No dependencies. This covers [R-01 and R-03](README.md#stories-requirements-and-exclusions).

## Summary

A small label change made the review report calculate channel differences across an entire screenshot.

1. **Skip detailed calculations for identical rows.**
2. **Report the same changed pixel count, largest channel difference and bounding rectangle.**

## A one-pixel example

Consider the 19 × 7 black image in the [regression tests](../../Shared/SnapshotKitTesting/Tests/SnapshotReferenceDiffTests.swift). Turn just the bottom right pixel white. The review should report one changed pixel out of 133, a maximum channel difference of 255 and a one-pixel rectangle at (18, 6). There is no need to calculate red, green and blue differences across the first six rows.

## How the report skips a row

With `--review`, [SnapshotReferenceDiff.swift](../../Shared/SnapshotKitTesting/Sources/SnapshotReferenceDiff.swift) already returned early for identical PNG files. When the files differ and their dimensions match, it draws both images into the same four-byte RGBA layout. This works for ordinary captures and for sheets containing multiple panels.

We considered comparing blocks of bytes. One whole row makes a convenient block even for an odd image width. The existing loop already knows the row's position, and there is no partial block at the right edge. The only new decision inside that loop is this guard.

```swift
guard memcmp(captured + row, reference + row, bytesPerRow) != 0 else { continue }
```

If the bytes match, no pixel in the row can contribute to the report. Otherwise the original loop checks every pixel in that row and counts only differences in the normalized RGB channels.

That distinction matters for transparency. Make the black image half transparent and the alpha bytes change, so the row reaches the loop. The RGB values are still black. The report correctly says the files differ and gives zero changed pixels, zero maximum difference and an empty rectangle. The snapshot assertion still decides whether the image passes.

## Did the same inputs give exactly the same report?

We required exact agreement and a speedup in representative tests before adopting the guard. The replay used 93 ordinary capture and reference pairs from [#528](https://github.com/kyleve/Stuff/pull/528), totaling 597,279,951 pixels. A macOS Swift debug build ran both calculations on the same decoded images and alternated which ran first.

**All 93 results matched**, including counts, maximum differences and rectangles in the historical reports. Total scan time fell from 76.992 s to 6.799 s (91.2%). Decoding and normalizing took another 6.253 s outside the scans. A framework build shared the machine. Temporary benchmarks and raw logs stayed outside Git.

The simulator also passed all eight functions in `./test --only SnapshotKitTestingTests/SnapshotReferenceDiffTests`, including the last pixel, a smaller patch, a full-image change and the alpha case. SwiftFormat and whitespace checks passed.

## How much sooner did tests finish?

The focused runs covered RegionSummaryCard, EstimatedTimeFeaturesView and WhereLifecycleFailureView with `--review --timings --record never`. The full run used Xcode 27.2 and `./test --snapshots --no-generate --review --timings --record never`. Its control was the retained run at `05bb537a1`, which had the same implementation as `4f5b9d520`.

| Measurement | Before | With the row check |
| --- | ---: | ---: |
| Three suites, summed test bodies | 65.425 s | 52.354 s |
| Three suites, elapsed test phase | 81.091 s | 64.622 s |
| Full run, elapsed test phase | 805.560 s | 757.995 s |
| Full run, summed comparison work | 103.120 s | 49.726 s |

Elapsed time excludes build and simulator preparation. For test body totals the repository's result reader counts each execution of a parameterized test. The experimental branch could compare images in the background, and individual capture timings missed some sheet work. The most useful estimate for a developer waiting on that branch is the **47.565 s (5.90%)** saved in the full test phase. We had one run per revision on the same Mac, using a separate simulator for each checkout. The benefit applies when review diagnostics run.

### What stayed the same across live captures?

The three suites passed both times and spent 20.0% less time in test bodies. Both runs covered the same 77 captures, 215,727,762 pixels, 85 tiles and 149 calls to wait for stable images, with no retries. Of 45 reports per run, 44 matched exactly. Each run also had a sheet with different PNG bytes from its reference and zero differing RGB pixels.

Both full runs passed all 935 captures and 78 functions without retries. Capture identities matched including repetitions, as did the 4,797,647,739 pixels, 1,014 tiles and all 1,818 wait policies and outcomes. Counting duplicates, 145 reports matched exactly out of 150 before and 151 after. Live images can vary between runs, which is why we used saved pairs to establish exact agreement.

On the [four active CI workers](02-shard-references.md#ci-verification), summed comparison work for ordinary captures fell from 174.848 s to 91.136 s (47.9%). Summed test phases fell from 1,282.131 s to 1,206.366 s. That pair included both plans.

## Outcome

[PR 530](https://github.com/kyleve/Stuff/pull/530) tested the guard alongside background comparison. [PR 535](https://github.com/kyleve/Stuff/pull/535) carried over the guard and tests after [independent review](README.md#horizon-and-review). At `e7f6b738b` both still match the extraction at `82b775cf7`. Main kept synchronous comparison. This step is complete.
