# 04 — Precompute region artwork

- Status: executing
- Depends on [03](03-picker-outlines.md) and its frames. Parent [PR #657](https://github.com/kyleve/Stuff/pull/657). [STU-367](https://linear.app/kve/issue/STU-367) covers R-06 in the [overview](README.md).

## Decision and evidence

On December 5 the owner approved shipping all three simplified sizes in a separate stacked PR. Reviewed the picker, card requests, projection and source cache at `9926e2b39`. A card requests a watermark even when its stamp and border are already available. Leaving the watermark dynamic would still load the source. Decoding the requested simplified rings lets Where keep its existing projection math, path cache, styles and live dots.

The isolated Swift prototype used the production simplifier on an M5 Pro Mac. Across 21 optimized fresh processes per case, the median for all 77 picker requests fell from 101 ms to 0.60 ms. About 39 ms originally went to simplification. The immediate process footprint increase fell from 100 MiB to 0.73 MiB. The two default cards saved only 0.91 ms. Existing path hits were already cheap. These are preparation measurements on a Mac. The full picker is a stress case. Phone latency, peak memory and download size remain unmeasured.

## Implementation and acceptance

Generate an indexed, versioned resource from the same Swift framing and simplification used for recovery. Keep the original projection, ordered rings and display coordinate precision. Include the Hawaii picker and both Iberian watermark frames. Decode only requested entries off the main actor. Use source geometry for full detail and recover from missing or invalid records. Keep maps, tracking, user records and credit surfaces unchanged.

Rebuild during verification and reject drift. Compare every path and projection, test invalid input and recovery, measure actual bytes, and run the WhereUI unit and image suites without updating references. Document regeneration alongside boundary refresh and include the derived data in the distribution handoff. Removing the archive lookup and resource restores source-only rendering.

## Progress

Implement on `codex/where-bundled-outlines`, verify, review and publish above #657. Plan 02 retains the physical and distribution checks.
