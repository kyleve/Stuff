# 07c · Try small native selections on one Mac

**Status** · `executing` · Depends on [05 cutover](05-weekly-audit.md#cutover), [07a](07a-app-ownership.md) and [07b](07b-app-registration.md). The timing trial uses published Mr Review independently of the registry migration. Use the fourth app to verify the resulting selection rules later.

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

## Resume point

Prepare the isolated comparison alongside the move. Integrate the decision after checking the common registry and graph.
