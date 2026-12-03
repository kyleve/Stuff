# Snapshot settling investigation

A full-content snapshot can wait twice for the same screen. First the test hosts the view to find out how tall the image should be. Then it hosts the view at that size and waits for the pixels it will save. A theme card can know its height before the map artwork arrives. In that case the first wait buys little. In Settings, measuring early made **all 16 images too short**, even with the data already loaded.

The user wanted faster feedback without losing content or changing the reference images (US-01). We found five providers that could measure immediately and still wait for the final image. Across their 62 captures, repeated local runs saved **18.938 seconds of capture work (34.69%)**. One full local comparison saved 2.30% of capture work. The CI runs confirmed the images and coverage but showed no overall time saving.

## What reached main

The original [#524](https://github.com/kyleve/Stuff/pull/524) and [#525](https://github.com/kyleve/Stuff/pull/525) both closed without merging. [#535](https://github.com/kyleve/Stuff/pull/535) merged at `bb454d094`. It took [the fixture changes and UIKit regression tests](https://github.com/kyleve/Stuff/commit/a9c080a3c48710d10389495133402ea4183aa4a8) from #525. The five provider files and the test file matched the tested revision `1ef9b92b7` byte for byte at extraction.

The detailed pass tracing, analyzer and CI collection from #524 stayed on the investigation branch. The historical links below preserve the first two plans and explain how those measurements were made. Running today's `--timings` alone will not reproduce those traces.

At `e7f6b738b`, all five providers still request immediate measurement. [The onboarding redesign](https://github.com/kyleve/Stuff/commit/f2a197cb688d306d4621c664847c8e6eed8029e1) moved artwork preparation into [a shared helper](../../Where/WhereUI/Sources/Onboarding/OnboardingSnapshot.swift). The counts and timings here describe the November experiment on the original stack.

## Execution order and planning horizon

Each step is complete. The first two established where time went. The last two tested which waits we could safely remove and checked the resulting change.

| Step | Requirement | Result |
| --- | --- | --- |
| [01 — Trace settling](https://github.com/kyleve/Stuff/blob/0c70aabfaffee08342c96deeec04d48b486fbe9a/Plans/2026-11-17-snapshot-settling-investigation/01-settle-tracing.md) | R-01. Account for every wait without changing its result. | #524 recorded the plan at `230c5048d` and tracing at `f60c1c974`. |
| [02 — Classify costs](https://github.com/kyleve/Stuff/blob/0c70aabfaffee08342c96deeec04d48b486fbe9a/Plans/2026-11-17-snapshot-settling-investigation/02-classify-costs.md) | R-02. Keep reproducible local and isolated CI evidence and measure diagnostic overhead. | The controls recorded at `2fd1cdfaa` identified repeated measurement and rendering as the best candidates. |
| [03 — Controlled experiments](03-controlled-experiments.md) | R-03. Check earlier results against both ordinary and deliberately delayed captures. | #525 recorded two rejected renderer changes, the Settings failure and the UIKit tests at `433450cba`. |
| [04 — Validated improvements](04-validated-improvements.md) | R-04. Keep dimensions, references, tolerances, failures, cancellation and fresh retries intact. | #525 tested the five providers at `1ef9b92b7`. #535 carried the change to main. |

## Starting evidence

On Xcode and iOS 27.2 an initial local run passed 935 captures in 78 test functions without retries. The test phase took 809.765 seconds. Capture settling took 352.494 seconds and intrinsic measurement, including its own waits, took 130.496 seconds. This run omitted `--review`. Plan 04 uses the matching review-enabled run from plan 02 for comparison.

The initial totals counted 6,010 passes through the settling loop. They could not tell us whether a particular pass measured a view, waited for final content, reconciled native insets, followed an action, restored scrolling or prepared accessibility output. They also hid how much time went into drawing each sample.

The loop compares samples with a fixed frame, allowing one unit of noise per channel. It needs two matches and at least 120 ms from that frame to the last match. It also enforces a minimum wait, normally 250 ms. A screen can satisfy the first condition while the second still protects against a late update. Seven local calls did exactly that and changed again.

## Shared decisions

On November 17 we added tracing to the existing timing switch on the experimental branch. Each capture identified its own attempt and numbered its calls, so retries and repeated stages could be told apart without global state. The observer reported the same comparison it already used to decide when to stop. It buffered pass records in memory and emitted one line when the call ended. Printing, encoding or drawing again inside the loop could change the very timing we wanted to measure.

We counted elapsed operations separately from the conditions keeping a wait open. A single draw can fall inside both the minimum wait and the quiet interval. Adding those intervals would double-count time. A suspension can also give the app time to publish content, so its full duration is a poor estimate of possible savings.

## Exclusions

- **X-01.** Keep policy, minimum waits, sampling frequency, quiet intervals and image comparisons unchanged while establishing the control.
- **X-02.** Keep every variant and existing reference. A faster capture that hides a loading state cannot qualify.
- **X-03.** Keep pixel checks. [Earlier trials](../../Shared/SnapshotKitTesting/Guidance/experiments.md) found that an idle run loop could precede new content and detached hosts could miss UI update callbacks altogether.
- **X-04.** Run local trials serially. Competing simulators on one Mac share a render server and distort the timings.

The [earlier WebKit study](../2026-11-16-snapshot-measurement/01-webkit-readiness.md) had already traced most of that wait to navigation. Its follow-up belongs to [STU-122](https://linear.app/kve/issue/STU-122).

## Questions and resolutions

| ID | Status | Question and resolution |
| --- | --- | --- |
| Q-01 | closed | Could execution start? The user requested both the plan and the investigation on November 17 and renewed that direction. |
| Q-02 | closed | How could we identify repeated calls and retries? Plan 01 used the timing switch, capture identity and call order (R-01). |
| Q-03 | closed | What dominated the waits? Plan 02 measured drawing at 72.9% locally and 79.8% on CI. Many measurement calls repeated work before another wait for content (R-02, R-03). |
| Q-04 | closed | Where was earlier completion safe? Plans 03 and 04 accepted five explicit sizing decisions and earlier onboarding preparation. Settings failed on height. Neither renderer trial saved elapsed time consistently (R-03, R-04). |
| Q-05 | closed | Did tracing distort the ranking? Two runs per mode on a static and a native suite showed 0.471 seconds more test work (0.594%) with combined diagnostics. That sample cannot isolate tracing overhead or bound it across the suite (R-02). |

## Plan review

The November 17 review at `cd293e851` covered dependencies and the first two experiments. It required unchanged verdict timestamps, limits and cleanup. Reviewers also checked that failed attempts stayed identifiable and an incomplete log could never pass for zero work.

At `f60c1c974` local, GitHub and CircleCI checks passed. Independent review checked the source, overlapping timings, overhead controls and seven late changes. Recomputing the CI records confirmed the same 935 captures, 78 test identities and geometry. CI already doubled the maximum timeout. For the later reviews, `/root/review_settling_candidates` checked source lifecycles and the local images. `/root/watch_settle_ci` reconciled CI records and the coordinating reviewer repeated the inventory checks. [Plan 03](03-controlled-experiments.md) and [plan 04](04-validated-improvements.md) retain those results and their limits.

## Planning checkpoint

The four steps requested on November 17 are complete. The December 2 history check traced the accepted changes through #535 and the later onboarding move. There is no outstanding implementation or review of the original stack in this series.

[STU-121](https://linear.app/kve/issue/STU-121) is the place to check broader work on readiness and CI rendering. The [later branch experiments](https://github.com/kyleve/Stuff/blob/f12cb58d8940a3e21b74e4d633a7bbe08044cb28/Plans/2026-11-17-snapshot-settling-investigation/README.md) did try changing the sampling frequency locally. They found no repeatable elapsed benefit. Those results and the [separate Calendar changes](../2026-11-18-settlement-clocks/README.md) are outside the five-provider comparison.
