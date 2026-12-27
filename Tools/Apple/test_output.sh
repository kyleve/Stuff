#!/bin/bash
# Run one scheme in the caller's process group. The owner of a Flyover
# attempt must be able to stop its writers before disposing of the files.
set -uo pipefail

# Raw xcodebuild rather than `tuist test`, for two measured reasons. Both were
# re-verified on 2026-07-28 by corrupting one reference image and running the
# same single test each way on the same simulator.
#
#   1. Tuist's formatter *swallows the failure reason*, and there is no flag
#      that recovers it. Swift Testing's headline for a recorded issue is the
#      contentless "Issue recorded"; the reason arrives in the `↳` block that
#      follows it, carrying "does not match reference" plus the reference and
#      failure image paths. xcbeautify — which `tuist test` pipes through —
#      renders the headline and drops the block, so 100% of the diagnostic
#      content is lost (upstream: cpisciotta/xcbeautify#402, still open; a
#      Tuist maintainer's own advice for this is to run xcodebuild directly).
#      That is how the mismatch that reddened CI run 30367964813 reached the
#      log as "Recorded an issue" — no numbers, no image, no path. Raw output
#      keeps the block, and `--review` adds the magnitude beside it.
#
#   2. `-collect-test-diagnostics never`, which is worth ~10 minutes on every
#      *failing* run. Without it xcodebuild waits out
#      "Failure collecting diagnostics from simulator: Timed out after 600.0
#      seconds" before reporting. Same one-test failure: 28s here, 620s under
#      `tuist test` — 609s of it that fixed timeout, for a test that ran in
#      3.5s. The same stall is in CI run 30367964813, which took 24 minutes.
#      (The flag would pass through `tuist test --`; the point is that the
#      recipe people actually type doesn't.)
#
# The `--timings` / `--review` reports depend on raw output too: they harvest
# SNAPSHOT_TIMING / SNAPSHOT_DIFF lines from the log, and a formatter that
# discards Swift Testing's own detail lines is not one to trust with ours.
#

log=$1
shift
progress=()
while [ "$1" != -- ]; do
    progress+=("$1")
    shift
done
shift

# Invoke Xcode directly so a broken executable on PATH fails here.
xcodebuild test-without-building "$@" -collect-test-diagnostics never 2>&1 \
    | tee "$log" \
    | python3 -u -m Tools.Testing.test_runner progress "${progress[@]}"
# Keep Xcode's result first. A successful test cannot hide a broken log,
# failed progress reader or selection that matched no tests.
for status in "${PIPESTATUS[@]}"; do
    if [ "$status" -ne 0 ]; then exit "$status"; fi
done
