# 07c · Try small native selections on one Mac

**Status** · `complete` · Depends on [05 cutover](05-weekly-audit.md#cutover), [07a](07a-app-ownership.md) and [07b](07b-app-registration.md). The timing trial uses published Mr Review independently of the registry migration. Use the fourth app to verify the resulting selection rules later.

The Mr Review iOS app currently has a dedicated CircleCI job, bundle list, scheme selection and coverage checks. The owner approved investigating a common focused mode on December 22. Even a few tests can compile an entire Xcode scheme. Compare actual build costs before deciding when one Mac helps. Keep [US-01–04, R-02–03, R-09–10 and R-16](README.md#requirements) and [X-01–05](README.md#not-required-and-explicitly-avoided).

## Preserve coverage

Compare a small selection on one CircleCI Mac with the existing builder and workers at the same revision. Measure elapsed time, runner minutes, full scheme build work and actual test and snapshot coverage. Require complete evidence before removing any dedicated route. Keep larger and uncertain assignments on the existing verified path. Select host packages, renderer and Catalyst by their real inputs, including shared dependencies. Declare only obligations the graph cannot infer.

## Verification and recovery

Check preview, execution, verification, merge reuse and full nightlies together. Last, evaluate product-local Tuist declarations against identical graph and workspace inventories. Retain literal manifests if discovery would lose coverage. A conventional fourth app must need no new shared workflow, selector branch or publication code.

## Matched comparison

For [Q-12](README.md#q-12), use the published [reader](https://github.com/kyleve/Stuff/pull/714) at `b54af9877`. It already has focused unit and snapshot schemes. This isolates build strategy from directory changes. Use a disposable experiment branch with only trial configuration, no signing or deployment, no PR and no changes to the reader branch. Launch one paired CircleCI trial at one commit with identical runtime and image inputs. Use `./test` for both arms. One Mac runs the focused schemes. In both arms select `MrReviewCoreTests`, `MrReviewUITests`, `MrReviewTests` and `MrReviewUISnapshotTests`. The control builds aggregate artifacts and sends the same selected unit and snapshot work to workers. Check executed test identities and actual snapshot inventory. Include transfer time, exclude queue time and sum occupied Mac minutes. Record job links. Remove the experiment branch after collecting evidence.

Allow one repair of a failed trial setup and a repeat for transient infrastructure failure. Mismatched coverage invalidates timing. Keep the established route if no reliable result is available. A faster or equally fast focused run with fewer Mac minutes and complete evidence supports that measured workload. One sample cannot establish a universal cutoff. Do not extrapolate to larger selections.

## Steps and checks

1. Trace [local selection](../../test), Linux classification, the Mac graph, [CircleCI](../../.circleci/continue.yml) and GitHub evidence. Replace hardcoded bundle lists and name prefixes with verified target membership. Keep app-specific obligations for standalone tools and Catalyst. Prove unaffected work can skip and missing inputs widen. The trial is independent. Final routing depends on 07a and 07b.
2. Verify the same bundle, snapshot and host obligations in previews, workers, retries and merge checks. Incomplete proof must never authorize a skip. From the root run `python3 -m Tools.Testing.tool_tests --group CI --group Testing`, `python3 -m unittest discover -s .circleci/Tests`, `./test --audit-ownership --json`, `./shellcheck` and lint. Rehearse a conventional fourth family. If evidence diverges, restore the preceding worker mapping and retain broad fallback.
3. Compare what the current manifest parser can verify with product-local target declarations. Record why to keep or change the ownership boundary and any trial limits. Keep the [earlier coverage and provider guarantees](README.md#requirements).

## Outcome

[CircleCI pipeline 4565](https://app.circleci.com/workflow/89f08095-46db-4857-b293-c8156af32d97) passed all seven jobs on `55e57c7b9`, a trial configuration on the published `b54af9877` reader. Both arms used Xcode 27.2 build 27B52 and iOS 27.2. Both executed the same 513 distinct JUnit file and test ID pairs with no skips, duplicates or failures. That includes 501 ordinary tests and 12 snapshot tests in 10 suites rendering 86 images. The temporary branch was removed and its absence verified.

| Observed measure | [Focused Mac](https://app.circleci.com/workflow/89f08095-46db-4857-b293-c8156af32d97/job/c9dbd0e8-bd4f-4d62-a491-f33dd292b8a1) | [Aggregate builder](https://app.circleci.com/workflow/89f08095-46db-4857-b293-c8156af32d97/job/73976f2e-f5c1-4994-938e-397a7a4ed939) and workers |
| --- | ---: | ---: |
| Elapsed excluding queue | 459.53 s | 524.76 s |
| Occupied Mac minutes | 7.66 | 13.05 |
| Unit and snapshot scheme targets | 50 and 25 | 90 and 71 |
| Unit and snapshot build seconds | 129.32 and 9.03 | 97.89 and 8.86 |

The larger builder compiled faster. Its 270.54 seconds included 36.12 seconds of installer fixture preparation and 55.55 seconds uploading the workspace. The [unit worker](https://app.circleci.com/workflow/89f08095-46db-4857-b293-c8156af32d97/job/8f5e20cf-c87c-4d64-8bd2-fc1d60262093) used 168.00 seconds and the [snapshot worker](https://app.circleci.com/workflow/89f08095-46db-4857-b293-c8156af32d97/job/6d2b30f6-9f21-4235-a915-ee59f8e9e57b) used 254.22. Three empty shards used 29.29, 32.63 and 28.32 seconds. Elapsed time adds the longest worker to the builder. Occupied time sums all workers. Both arms omitted the initial routing decision. The builder used a large Mac. The focused job and workers used medium Macs. The different sizes prevent a direct cost comparison from runner minutes alone.

### Decision

Keep the one-Mac route for the measured reader workload. It saved 65.22 seconds (12.4%) and 41.3% of occupied time. A conventional fourth app uses the existing aggregate route. One comparison cannot establish a general threshold.

[#814](https://github.com/kyleve/Stuff/pull/814) at `bb4ac970b` takes family membership from target source paths. It verifies the generated schemes before execution and reconciles the actual bundle and snapshot inventory. On the moved reader fixture all 930 paths together selected exactly four iOS bundles plus the host tests. A WhereCore test selected one bundle and skipped reader host work. A shared BroadwayCore change reached 19 bundles and retained reader host checks. Full validation and nightlies retain both Mac steps.

Independent review caught a missing family lookup in the GitHub verifier and a mixed local request that dropped unrelated checks. The corrected verifier accepts a focused preview, rejects a substituted bundle and requires same-attempt proof for a Mac skip. A request for both Where and reader host tests retains both sets of checks.

### Tuist declarations

Keep literal target declarations in [Apps/Project.swift](../../Apps/Project.swift) and [Tests/Project.swift](../../Tests/Project.swift). The app manifest yielded seven targets. Replacing its literal array with an expression combining product-local declarations failed the same inventory check. Revisit after a generated or exported inventory can preserve all source, resource, script, host and dependency edges before CI needs them.

## Resume point

Delivered in [#814](https://github.com/kyleve/Stuff/pull/814) under the [07a–c revision](README.md#review-and-delivery). Keep the reader’s existing resource classification when integrating its separate source branch. Repeat a matched comparison before extending the one-Mac route to another workload.
