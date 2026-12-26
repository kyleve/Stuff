# 05. Share a library test host in full iOS runs

Status: complete. [PR 554](https://github.com/kyleve/Stuff/pull/554) merged as `ddb0a8546` ([STU-342](https://linear.app/kve/issue/STU-342)). On November 21 the owner selected a paired CI trial after reviewing the prototype and the loss of process isolation. The implementation and review used `3d33d33f6` as their baseline, after [plans 01–04](README.md#what-merged) had merged.

## Summary

Launching twelve test hosts took longer than much of the library testing itself.

1. **Share one host for twelve libraries in full runs.** The unit worker saved 58 seconds, but the full workflow cost more in the trial.
2. **Report and rerun failures by their original module and full test name.**

## What the CI comparison can tell us

Running twelve small libraries used to launch twelve test host processes. That gave each library a clean start, but the launches took longer than much of the work inside them. Sharing a host raised two questions. Could one suite leave behind state that broke another? And if CI reported a failure, could a developer still rerun just that test by its original name?

The unit worker saved **58.042 seconds** in its test phase and used **298 fewer credits**. The complete native workflow cost **279 more credits** in that pair. A separate inventory check ran only on the changed builder, so the comparison leaves the recurring workflow cost open.

## Why try a shared process?

The prototype at `9dd17d9b5` ran the same 922 tests in 147 suites twice per configuration. Twelve hosts took 46.83 and 47.61 seconds. One host took 12.48 and 12.42 seconds. Restoring the original project also let us compare full actions. The original took 303.91 seconds and the grouped version took 271.48 seconds. All 3,009 results matched.

That justified trying one serial host for the measured libraries. X-05 kept the group to those twelve. App-hosted tests, the snapshot renderer regression bundle and image snapshot workers kept their own isolation. Even when suites run one at a time, a suite can leave a window or other shared state behind for the next one.

## How a failure keeps its original name

A worker that receives only compiled products still needs to run the same cases, accept focused selectors and preserve retry commands and module timing history (US-05, R-05). [Project.swift](../../Project.swift) keeps each library's standalone target as the owner of its sources, resources and dependencies. It combines those inputs into `GroupedLibraryTests` for the full scheme. Named and change-based runs from source can still select the original targets.

For example, a developer might request `ModuleTests/Views/Nested/works()` from full build products. Xcode needs the grouped bundle name there. The [runner](../../Tools/test_runner.py) translates the selector to `GroupedLibraryTests/Views/Nested/works()`. The [ownership map](../../Tools/grouped_tests.py) in the artifact manifest lets [JUnit export](../../.circleci/xcresult_to_junit.py) and failure reporting translate back. The trial manifest mapped 147 suites to twelve modules. The build derives the map from source, so the count can change.

Independent review caught a failure summary that dropped part of a nested path. Retrying that failure could run a broader suite. The fix preserves the full path. [Runner tests](../../Tools/Tests/test_test_runner.py) cover nested selection and [export tests](../../.circleci/Tests/test_xcresult_to_junit.py) check the original module name.

## Did the same cases run?

On November 21, the two full Xcode actions used the same booted iPhone 17 simulator on iOS 27.2. The original took 262.615 seconds and the grouped action took 247.142 seconds. All 3,009 identifiers and JUnit outcomes matched across 513 suites. Both had 3,003 passes, four expected failures and two skips.

A rerun from the full build artifact selected a whole module, a grouped suite that reads a JSON resource and a separate WhereUI suite together. All 35 selected tests passed. This checked resource lookup as well as filtering.

The [first clean CI build](https://app.circleci.com/workflow/4b6bd235-ec88-4872-8f4c-2fdb35c20ec5/job/d2769107-8c35-402a-8eed-f1c7fd75f7fe) exposed a compilation problem. In the larger module, `LogAttachmentTests` could no longer infer the Periscope macro fixture's inherited `Encodable` conformance. Replaying the same 13-file compiler batch reproduced both diagnostics. Declaring `Codable` explicitly on the [test event](../../Shared/Periscope/PeriscopeCore/Tests/PeriscopeCoreTestSupport.swift) fixed that batch while retaining the production macro and attachment round trip. All 922 grouped tests passed locally after the rebuild.

## State isolation result

Requesting random order from Xcode still produced the same chronological suite order. Repeating that run could miss a dependency between suites. A dedicated [CircleCI trial](https://app.circleci.com/workflow/31db980c-cfb6-4500-8be8-6538c4349c63/job/ddb0462f-f628-4a28-aacd-6fc4cb189cc5) at `6190b4f16` therefore compiled byte-identical test files in two seeded orders and compared both with the ordinary order.

The [recorded orders](https://output.circle-artifacts.com/output/job/ddb0462f-f628-4a28-aacd-6fc4cb189cc5/artifacts/0/grouped-order/results.json) confirmed that 46.2–46.5% of suite pairs reversed order in each pairwise comparison. All 922 tests in all 147 suites passed each time. Case identifiers, parameter outcomes and repetitions matched across 2,766 executions.

Those runs found no order dependence in the tested arrangements. The merged scheme keeps the ordinary order. Adding another library still warrants checking shared state, resources and reporting.

## Paired CircleCI result

The [control at the trial's parent](https://app.circleci.com/workflow/6c61ffb3-475e-4ead-89f5-959d43ffb223) and the [grouped implementation](https://app.circleci.com/workflow/53d5f3f4-4dae-4334-908c-0b14cbeaf808) both passed. All 3,009 unit identities, filenames and JUnit outcomes matched, including the grouped cases. All 80 snapshot cases matched too.

| Measurement | Separate hosts | Shared host |
| --- | ---: | ---: |
| Unit worker test phase | 377.051 s | 319.009 s |
| Unit worker compute | 1,627 credits | 1,329 credits |
| Builder compute | 1,432 credits | 2,168 credits |
| Snapshot workers combined | 4,489 credits | 4,330 credits |
| Complete native workflow compute | 7,548 credits | 7,827 credits |
| Complete native workflow duration | 742 s | 904 s |
| Compressed products passed to workers | 399 MiB | 391 MiB |

The unit test phase was 15.4% faster. The sum of case durations also varied by 24.778 seconds, and simulator startup and workspace attachment times varied separately. We cannot attribute every second to fewer launches.

Changing the target manifest triggered a snapshot inventory check that the control skipped. It took 113.174 seconds on the large builder, about 755 credits at its nominal rate. Simply subtracting that estimate would leave the other differences uncontrolled.

[PR 558](https://github.com/kyleve/Stuff/pull/558) later [moved inventory validation](../2026-11-21-snapshot-inventory/README.md) to the unit worker's booted simulator. A new comparison of grouping costs should hold inventory work and worker placement constant on both sides.
