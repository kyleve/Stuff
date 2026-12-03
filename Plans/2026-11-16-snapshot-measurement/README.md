# Snapshot measurement and readiness performance

A region card can have its final height while its map is still loading. The snapshot runner was waiting for stable pixels to measure the card, then waiting again to take the picture. We could measure some views earlier if we knew what could still change their size. Other views, such as Locations, needed time for native controls to finish drawing even after the app supplied all the content.

[PR #512](https://github.com/kyleve/Stuff/pull/512) changed fixtures in four WhereUI suites. In the matched local runs, the test runner finished **51.622 seconds earlier** with all 938 captures intact. The WebKit experiments helped explain another large wait but contributed none of that saving.

## Planning checkpoint

Complete. The user asked to pursue the largest remaining measured costs above [PR #511](https://github.com/kyleve/Stuff/pull/511). We ran the three investigations in order on one simulator. None depended on code from another step. PR #512 went through [stack #513](https://github.com/kyleve/Stuff/stack/513) and merged on November 17, 2026 as [0312c6294](https://github.com/kyleve/Stuff/commit/0312c629439cc4e6f3cf8ab31bdf344078b63b7d), directly above #511.

No step remains in this series. At handoff, [STU-121](https://linear.app/kve/issue/STU-121) tracked further measurement and settling work, and [STU-122](https://linear.app/kve/issue/STU-122) tracked WebKit navigation. The December 2 documentation review checked the merge and later source at `e7f6b738b`. The timings below belong to the original runs. Each plan notes which decisions still apply.

## Where the time went

The parent profile measured 181.684 seconds in intrinsic sizing across the suite. This is where the runner finds enough room to show the whole view. Later, while waiting for the final image, Locations and MainTabs together spent another 147.810 seconds settling. InstallerSite spent 49.000 seconds in its measurement callbacks alone.

Those totals suggested different questions. A view can supply its size immediately, need a shorter minimum wait for drawing, or depend on work outside the app. Changing the default delay would treat all three alike.

## Questions and resolutions

The November 16 source review and simulator runs resolved all three questions for R-01 through R-03. The [adaptive snapshots series](../2026-11-16-adaptive-snapshots/README.md) picked up MainTabs separately.

| Plan | Question | Decision |
| --- | --- | --- |
| [01 · WebKit](01-webkit-readiness.md) | Q-02 · closed. What took 49 seconds? | Navigation dominated. Neither experiment that kept a fresh view per capture saved enough to justify sharing storage. |
| [02 · Measurement](02-synchronous-measurement.md) | Q-01 · closed. Which views already knew their height? | Region cards, seeded flight reviews and the standalone month could measure immediately. The full calendar could still grow. |
| [03 · Locations](03-locations-floor.md) | Q-03 · closed. Could prepared cards use a shorter minimum wait? | The 0.25-second minimum passed twice and in the full run. We kept pixel checks and both accessibility passes. |

## Outcome

Both runs used `./test --no-generate --snapshots --timings --record never` on the same Apple M5 Pro with Xcode 27.2 (27B52) and an iPhone 17 simulator running iOS 27.2. Runner time excludes generation and build time. Each column represents **one full run**.

| Time in seconds | #511 at `f4e3b4c8c` | #512 at `da968a6b3` | Difference |
| --- | ---: | ---: | ---: |
| Test runner | 1,009.319 | 957.697 | 51.622 faster (5.11%) |
| All timed captures | 940.378 | 886.837 | 53.541 faster (5.69%) |
| Four affected suites | 215.339 | 159.671 | 55.668 faster (25.85%) |
| Remaining suites | 725.039 | 727.166 | 2.127 slower |

Across all captures, intrinsic measurement fell by 26.713 seconds and final settling by 27.871 seconds. The focused runs in plans 02 and 03 included extra image diagnostics and give separate measurements.

All 76 tests and 938 captures passed at the tested revision without retries. The capture names, pixel dimensions, sizing and tile counts matched the parent. The images passed against the existing references at the usual tolerances. Some pixels varied. In the focused diagnostics, every change larger than one channel step matched a difference already seen in successful baseline CI job 4413. The magnitude, affected pixel count and region all agreed.

## What counted as an improvement

**US-01.** A maintainer should get snapshot feedback sooner and still be able to trust that a passing image shows the entire, fully drawn view.

| ID | Agreement for the series |
| --- | --- |
| R-01 | Choose each candidate from measured costs and compare equivalent work before and after. A bounded experiment can also rule out a change. |
| R-02 | Preserve identities, dimensions, reference images, tolerances and readiness of native controls. |
| R-03 | Keep capture serialized. Failures and cancellation must still stop capture, report the problem and clean up the host. |
| R-04 | Review the combined result and publish above #511. |
| X-01 | Keep every configuration and the existing pixel stability checks. Looser image comparisons would hide regressions. |
| X-02 | Earlier measurements ruled out simulator parallelism and replacing pixel checks with heuristics for this series. |
| X-03 | Production appearance changes and recording new references were outside scope. |

## Plan review

The original review checked the experiment limits, the conditions for dropping a candidate and which code could change each view after it appeared. An independent reviewer then compared `f4e3b4c8c..da968a6b3`, including the plans, four Swift changes, shared renderer and focused, repeated and full capture results. No actionable findings remained. Only plan documentation differs between that tested source and the merge.

The implementation record reports passing architecture checks, `./swiftformat --lint`, `./sf-symbols --lint` and `git diff --check`. The initial WebKit run covered the applicable host checks. `./sync-agents --check` passed in a clean export of tracked files. An unrelated untracked skill exceeded the size limit in the working checkout.

The original session kept profiles, logs and comparisons outside Git in `snapshot-readiness-results` and `snapshot-next-results`. The [merge record](https://github.com/kyleve/Stuff/commit/0312c629439cc4e6f3cf8ab31bdf344078b63b7d) and the numbered plans preserve the commands, evidence and limits of the comparison.
