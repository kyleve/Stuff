# 01. Check the compiled snapshot inventory on the unit worker

**Status: complete.** [PR #558](https://github.com/kyleve/Stuff/pull/558) kept the move after two ordinary PR runs. This was the only step, with no prerequisite. It covered [R-01 through R-03 within X-01](README.md#what-the-trial-had-to-prove).

## Summary

Checking the compiled snapshot inventory on the builder delayed both test jobs while another simulator started.

1. **Run discovery on the unit worker’s existing simulator.** Two trials reduced the cost of the check, with no reliable estimate for overall turnaround.
2. **Fail the required job if discovery fails or the compiled and expected suites disagree.**

## What moving the check could cost

While the builder checked which snapshot suites Xcode could see, both test jobs waited for the compiled products. We could release those products earlier and pay a lower rate for discovery on the unit worker. The risk was that moving work there could delay the last required result.

## Baseline

Four large builders each found 73 suites. The last two columns show time spent within the inventory step. Starting a simulator accounted for about 37 seconds before Xcode even listed the suites.

| CircleCI builder | Entire check | Simulator setup | Xcode discovery |
| --- | ---: | ---: | ---: |
| [#5008](https://app.circleci.com/workflow/53d5f3f4-4dae-4334-908c-0b14cbeaf808) | 113.505 s | 37.888 s | 59.515 s |
| [#5014](https://app.circleci.com/workflow/81111211-41a1-41ec-bd91-0305e8b0f8d0) | 100.614 s | 37.560 s | 58.852 s |
| [#5036](https://app.circleci.com/workflow/19ab3f24-001b-465c-8483-8e6ab67568a4) | 103.897 s | 37.048 s | 61.522 s |
| [#5041](https://app.circleci.com/workflow/2ac4fe06-ecb5-44bf-af06-7407d08595b3) | 108.457 s | 37.924 s | 56.705 s |

The unit job finished 26–91 seconds before snapshots in those workflows. That left room to absorb some or all of the check if reusing a simulator made it quick enough.

The old check ran only for changes to the project or snapshot Swift sources. In the [100-PR replay](https://github.com/kyleve/Stuff/pull/556), 24 of 89 paid final revisions and 23 of 68 paid earlier revisions matched that rule. The replay PR closed without merging. Those counts describe how often the opportunity arose in that sample.

## How the worker detects a missing suite

The [inventory script](../../.circleci/validate_snapshot_inventory.sh) checks what changed since the branch diverged from `origin/main`. It keeps both old triggers, `Project.swift` and Swift files under any `SnapshotTests` directory. An edit to the script itself also triggers discovery so a PR like this one exercises the real handoff.

After exporting unit results, the worker uses `./test --enumerate-suites` with the attached snapshot products and the shared simulator. It supplies no shard filter. Listing tests this way leaves the image comparisons to the snapshot workers.

The [comparator](../../Tools/snapshot_shards.py) includes new suites waiting for a permanent assignment. If Xcode sees a suite absent from source discovery, the comparator reports an omission. If the source list names a suite Xcode cannot find, it reports a stale entry. Either fails the required job.

Discovery itself can also fail before there are names to compare. In that case the worker stops before comparison. The attached build manifest, simulator selection and enumeration log help distinguish a broken handoff from a suite mismatch.

The [workflow test](../../Tools/Tests/test_ci_workflows.py) checks that the script runs once, between unit result export and failure diagnostics. The [script tests](../../Tools/Tests/test_snapshot_inventory.py) make real Git changes in a temporary repository. They substitute a small command for Xcode and exercise all three triggers, an unrelated change, failed discovery and both directions of disagreement in the real comparator.

[PR #558](https://github.com/kyleve/Stuff/pull/558) recorded 55 passing workflow, shard and inventory tests and 14 passing CircleCI helper tests. Configuration validation, lint and shell checks passed. At the time, `./snapshot-shards check` found 73 suites on three active shards with none waiting for assignment.

## Results

Both revisions passed all 17 applicable checks. Xcode listed the same 73 suites as the source scanner each time. We compared individual test names and outcomes with both [PR #555](https://github.com/kyleve/Stuff/pull/555) and the workflow containing builder #5014. All 3,009 unit results matched, including 3,007 passes and two skips. All 80 snapshot cases matched and passed.

| Unit worker | Entire check | Simulator check | Xcode discovery | Estimated credits |
| --- | ---: | ---: | ---: | ---: |
| [First run #5046](https://app.circleci.com/workflow/d882ce18-1c04-40b2-a563-8c7628a15d71/job/b37a8532-1c9d-4046-85a3-79a9ef70e690) | 39.176 s | 1.025 s | 35.594 s | 131 |
| [Final run #5050](https://app.circleci.com/workflow/60cba11c-9eb0-4739-bb91-3add7fdb785a/job/ef6fdb7f-e79d-42c8-a8c6-51ae9fdcb96b) | 38.9 s | 1.0 s | 34.8 s | 130 |

The four builders averaged 106.618 seconds. At the [trial rates](../../CI_COST.md#machines-and-rates), that was about 711 credits on a large Mac at 400 credits per minute. The medium worker cost 200 per minute. Pricing the entire check on each machine gives an estimated saving of **580–581 credits per affected run**.

## Why the last workflow still cost more

On the first run, the builder started publishing products 0.09 seconds after compilation. The unit job finished 40.8 seconds after snapshots. Moving discovery can change which job finishes last, even as both jobs get their products earlier.

| iOS workflow | Builder credits | Unit credits | Snapshot credits | Total credits | Elapsed |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Before, builder #5014](https://app.circleci.com/workflow/81111211-41a1-41ec-bd91-0305e8b0f8d0) | 2,064 | 1,363 | 4,229 | 7,656 | 14m 02s |
| [First run](https://app.circleci.com/workflow/d882ce18-1c04-40b2-a563-8c7628a15d71) | 1,365 | 1,641 | 4,023 | 7,029 | 12m 36s |
| [Final run](https://app.circleci.com/workflow/60cba11c-9eb0-4739-bb91-3add7fdb785a) | 2,424 | 1,461 | 4,488 | 8,373 | 16m 13s |

The first workflow saved 627 credits overall, including 206 on the unchanged snapshot workers. The final workflow cost 717 more than the baseline. Project generation and package resolution alone rose from 20.5 seconds on the first run to 173.0 on the final run. The test step on snapshot shard 0 also took 90.7 seconds longer.

We kept discovery on the unit worker because both runs preserved coverage and repeated the saving on the check itself. These runs give no reliable estimate of the change in end-to-end turnaround. No further trial is pending.
