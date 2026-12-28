# 03 — Enable affected tests behind verified coverage

- Status: superseded
- Depends on: [02 · Compare on CI](02-compare-on-ci.md)
- Replaced by: [01 · Run every test](../2026-12-23-repository-boundaries/01-run-every-test.md#summary)
- Shared context: [Overview](README.md) · [R-05 to R-07](README.md#requirements) · [US-03](README.md#user-stories)

## Summary

**December 28, 2026.** [#819](https://github.com/kyleve/Stuff/pull/819) removed automatic selection and reuse. Measuring the savings required a filtered run and a full run on the same revision. Ordinary bottom PRs now run the full suite. The steps below describe the retired rollout.

A test-only change can still affect snapshots when both bundles compile the same helper.

1. **Narrow PR runs only where the dependency graph and verified results support it.** Uncertain coverage keeps the full suite.
2. **Show what actually ran and check changed main revisions in full overnight.**

## When a test edit still needs snapshots

Editing a WhereUI demo test can omit all snapshots. Editing TestStore.swift in the same test tree must still run WhereUISnapshotTests because that bundle also compiles the helper. The graph decides this for both tests and production dependencies. Reviewers can tell what actually ran. Uncertain coverage keeps the full gate. Every night with a new main revision gets a full check independent of PR shortcuts.

The new schedule and comparison mode must work on main before ordinary PRs can lose coverage. Deliver the safeguards first, leaving filtering disabled. While #799 is open, keep work there. After a merge, link the follow-up to the planning PR and adopted revision under [the series rules](../AGENTS.md#keep-proposals-reviewable). This plan does not authorize a merge.

## Steps

### Prove the nightly run

As recorded in the [planning horizon](README.md#planning-horizon), the unconditional nightly controller and its fixtures can be prepared alongside the hosted 02 comparison. This uses the existing manual full gate. It cannot enable a filter. The rest of this phase still requires the preceding comparison and its review.

The [current daily CircleCI schedule](../../Tools/README.md#daily-where-audience-builds) compiles two audiences. It cannot establish test coverage. Keep it independent.

1. Add an off-hour daily `schedule` to [GitHub CI](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml), for example `17 7 * * *` UTC. Use a distinct concurrency group so a main push cannot cancel a scheduled run. Pin the scheduled main commit and require the default branch. Before allocating expensive workers, check the last successful full nightly coverage for that SHA. Inspect actual jobs and a successful completion marker. A skipped, failed or partial night cannot count. Missing history means run.
2. For a due night force every GitHub validation job and conditional suite, including all registered models. Give the full catalog a measured timeout and retain model failures in a required check. Use an isolated, schedule-only job on trusted main to trigger CircleCI's existing `manual_full_gate` with the [shared transport](../../Tools/circleci_pipeline.py). Follow [the existing controller's credential boundary](../../.github/workflows/flyover-daily.yml). Keep the token out of PR jobs, model processes and artifacts. Send no signing, archive or publication parameters.
3. The existing transport resolves a branch. Compare the returned pipeline's checkout and configuration SHAs with the scheduled SHA. If main moved, fail the comparison visibly and let a fresh run cover the new tip. Use bounded polling and surface setup failure, timeout and an incomplete worker set. Wait for the full iOS workflow and all GitHub jobs before writing a successful nightly marker. Never use a nightly run as a PR attempt.
4. In [workflow tests](../../Tools/Tests/test_ci_workflows.py) and [job declarations](../../Tools/ci-validation-jobs.json), distinguish schedule-only jobs from the expected PR attempt, including jobs GitHub reports as skipped. Preserve required PR names. Verify an unchanged successful night skips the expensive work and a failed night retries on the same SHA. Keep both manual full entry points unconditional.
5. After the schedule lands, verify a real changed-main night on both providers. Record links, exact SHA, test and model totals and actual cost. Test unchanged and failed-night decisions with recorded responses if main keeps moving. A missing, delayed or failed run cannot qualify as a success. The next scheduled check uses the latest main tip.

### Compare ordinary changes during rollout

For each switch, pair the first PR it newly filters with a manual full run on the same SHA. Use [02's matched cases](02-compare-on-ci.md#compare-before-skipping) to exercise shared support, generated inputs, grouped units, multi-shard snapshots, model mixtures and global fallback. Leave a class unverified until it has a real example. Never infer eligibility from a pipeline that only tested its own workflow edits.

For each class require agreement with the same-input local preview, correct assignment of every known consumer, complete full-run results and no unexplained failures outside the selection. Investigate any omitted failure on the same SHA and follow [recovery](#recovery) for a missed consumer. Add a regression and repeat affected comparisons if it reveals a missing edge. Record the reviewed sample, omissions, timings and known blind spots here. These proposed minimum checks leave some dependencies untested. Keep the nightly guard active.

### Run exactly the assigned work

Keep three policy settings in reviewed source — compare, filter test-only changes and filter eligible production changes too. Require the explicit `candidate` decision from [02](02-compare-on-ci.md#separate-independent-checks-from-native-selection) as well as an enabled policy. Default an absent or invalid setting to full. Implement both filters behind comparison mode. Manual full runs, nightly runs, main without qualifying reuse, changes to the selector or build graph, unsafe paths and unknown ownership always bypass filtering.

- **Units.** [The builder and workers](../../.circleci/continue.yml) keep their stable responsibilities. Build the existing grouped unit scheme when units are needed. Pass validated logical names as an argument array to `./test` with `--test-artifacts`, `--shared`, the pinned OS and `--skip-architecture`. Let [the runner](../../Tools/test_runner.py) translate grouped names from the manifest. Reject a missing owner. Require [strict result export](02-compare-on-ci.md#compare-before-skipping) and compare non-skipped JUnit bundle names with the assigned set. A zero-test result cannot clear a nonempty assignment.
- **Snapshots.** Build the snapshot scheme when there is image work or inventory enumeration requires it. Keep installation fixture preparation whenever that scheme builds. Intersect [the existing assignments](../../Tools/snapshot_shards.py) with selected bundle owners, including intake. Run `./snapshot-shards hydrate`, the existing `./test --snapshots --only-file` artifact command and `./snapshot-shards verify-execution` on each nonempty assignment. Preserve recorded references. Perform [inventory validation](../../.circleci/validate_snapshot_inventory.sh) once even when unit execution is empty. Pin its comparison to the same event revisions. Preserve the full inventory for enumeration.
- **Build scope.** Use `./test --all`, `--snapshots` or `--everything` with the existing build-artifact flags according to the required schemes. Never omit a needed scheme to optimize compilation. If neither scheme appears necessary in an ordinary native job without an explicit non-native decision, run full. Keep the full producer when selection is uncertain.
- **Empty assignments.** Validate the builder's decision before an early exit. Arrange workspace attachment before filtering, hydration and simulator preparation. Record an explicit empty result for that worker. Never pass an empty filter to `./test` or silently treat a missing file as empty. Distinguish runner startup from avoided execution when reporting savings.

Exercise the filtered path on the Mac with a full build and the known unit, snapshot-only and mixed assignments before enabling it. Compare the same revision, Xcode build, simulator runtime and grouping. Capture actual executed names in addition to counts. A dry run is insufficient.

### Verify before reusing results

A green status with a familiar name used to mean every test ran. After filtering, that inference would let an incomplete run satisfy a larger change.

- Add one generic final coverage check to the native workflow after the unit worker and every snapshot shard. Have each write a distinct result file, including empty assignments. Tie each result to the validated builder record from 02, the pipeline, workflow attempt, policy version, assigned names and shard index. Verify actual coverage, disjoint shards, complete union, grouped identities and model obligations at their respective providers. Fail on missing, malformed, extra, stale, skipped-only or mixed-attempt data. Publish the human-readable decision and result summary. A failed check must fail the workflow.
- Require this positive check in [native evidence](../../Tools/ci_native_evidence.py) for any workflow capable of filtering. Verify its exact job identity and success alongside the other jobs in one workflow and pipeline. Check config and checkout identity, trigger, PR, repository and base. Never accept an older successful attempt behind contradictory newer evidence. Require the corresponding successful GitHub attempt, guidance tree marker, independent workers and exact model set. Legacy evidence without the new proof cannot attest to selected work.
- A Linux reader need not recompute Swift dependencies. Accept selected coverage only when the successful verifier attested to the same deterministic inputs. Require the same policy and graph inputs, same base and identical non-documentation changes, including modes. For follow-ups compare the previous and current branch and merge trees and recheck the complete PR, as in [ci_followup.py](../../Tools/ci_followup.py). The classifier still checks guidance. For [main](../../Tools/ci_merge_validation.py), require the actual previous main SHA to equal the verified PR base, the PR to contain that base, the exact landed tree and matching reclassified range. If a necessary identity is unavailable, keep the full run. Never promote a skipped mixed head, a partial result or a manual run to full evidence.
- Extend [both provider tests](../../Tools/Tests/test_ci_merge_validation.py) with renamed files, changed bases, worker retries, lost artifacts, wrong scope, missing check, provider disagreement and cancelled follow-ups. Prove an identical verified selection can be reused. Prove that changing just one required bundle, model, input mode or configuration invalidates the proof.

### Enable one class at a time

Require a successful changed-main night and successful worker and reuse checks. Under [Q-05](README.md#questions-and-resolutions), submit two independently reviewable switches together. A missed dependency could go unseen until the first full control or the next successful night. First enable inputs owned exclusively by ordinary test targets, with optional eligible documentation or validated models. Determine this from actual graph ownership. A helper shared with snapshots cannot take a unit-only path. Keep all other native changes in comparison.

Check the next eligible hosted run against its assignment and a manual full control on that same SHA. For each class, compare the first seven days of enabled runs with the preceding seven days in comparison mode. Separate changes in PR volume and mix. If the baseline is shorter than a week or has no example, use the same-revision full control as the baseline and flag the small sample. If there is no enabled example yet, continue observing. Count actual worker minutes or billed credits, including scheduled workers with empty assignments, additional verification, retries, extra main runs and nightly costs. Report the one-time cost of the control and end-to-end latency separately.

Enable production and other eligible changes in the PR stacked on the test-only switch. This second PR can proceed before the first measurements are available. [GitHub](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) and [CircleCI](../../.circleci/config.yml) trigger automatically for PRs targeting main. While the production PR targets #801, request GitHub CI dispatch and CircleCI’s `manual_full_gate` on the same tip. Check normal PR validation when it targets main. These rollout changes force full runs and cannot serve as ordinary examples.

If no execution is saved or matched runs increase billed cost, report the tradeoff and restore full coverage for the affected class. The settings are cumulative. For a production-only cost regression, return to `test-only`. For a test-only regression or any missed coverage, return to `compare` for both classes. If evidence is inconclusive, keep collecting it without claiming savings.

## Acceptance and verification

Run [02's checks](02-compare-on-ci.md#acceptance-and-verification) and these additional checks from the root.

```sh
python3 -m unittest Tools.Tests.test_snapshot_shards Tools.Tests.test_snapshot_shard_hydration \
  Tools.Tests.test_grouped_tests Tools.Tests.test_circleci_pipeline \
  Tools.Tests.test_test_runner Tools.Tests.test_xcode_command_contracts
./shellcheck
./test --everything
```

Use the [snapshot validation guide](../../.agents/skills/running-tests/references/snapshots.md) for the full run and the [CI procedure](../../.agents/skills/github-workflow/references/ci.md) for hosted evidence. Update the [CI guide](../../Tools/README.md), [environment reference](../../.agents/references/environments.md) and tests with schedule, eligibility, result interpretation and recovery. Keep [X-01 to X-04](README.md#exclusions) intact.

| Contract | Evidence required before completion |
| --- | --- |
| R-05 | Reviewed full comparisons, live filtered execution for each enabled class, a matched control, timing and cost limits. |
| R-06 | Positive and negative provider fixtures plus actual grouped, snapshot, intake and empty-worker results. A broken handoff, partial check or stale retry cannot be reused. |
| R-07 | Changed-main scheduled success on both providers, unchanged skip and failure retry evidence, forced full runs and a tested return to comparison. |

## Recovery

Before any build, an unusable candidate chooses explicit full coverage. A broken prerequisite of that full run fails validation. Once a partial build exists, fail on invalid handoff or unexpected results. Start a fresh full pipeline with GitHub's manual CI and CircleCI's manual full gate at the same revision. Never infer complete coverage from partial artifacts. On a missed consumer or nightly regression, revert the policy to comparison, reject affected evidence, reproduce the miss and repeat the gate before re-enabling. Do not change audience, signing or publication gates.

## Decisions and progress

[Q-02 and Q-04](README.md#questions-and-resolutions) set the production and nightly requirements on December 21. The December 22 decision [Q-05](README.md#questions-and-resolutions) supersedes the December 21 draft hold.

- [x] Implement and test the independent full nightly safeguard locally.
- [x] Deploy and verify the safety net.
- [x] Exercise workers and reuse locally with deployment set to comparison.
- [x] Verify the four-job workflow and coverage artifact on CircleCI.
- [x] Prepare the test-only switch in #801.
- [x] Prepare the production switch for review above #801.

**Superseded before verification.** The [first-week comparison](#enable-one-class-at-a-time) for test-only and production changes was still outstanding when the selector was removed.

## Execution record

December 21, 2026. For [#799](https://github.com/kyleve/Stuff/pull/799) and proposal `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac`, `d80e4d6c0` shares CircleCI polling and `283f64fbe` adds the [07:17 UTC schedule](../../Tools/README.md#nightly-full-validation-on-changed-main). The controller checks both revisions, setup, final workflow and worker identities. No signing or publication parameters are sent. Only a complete successful GitHub attempt and its marker can skip an unchanged night. Review reproduced two cases now covered by regressions. Verification rejects a partial model list and a retry reruns full even when an older night succeeded. The existing PR workflow supplied a real example of the setup tag and worker names, but no scheduled run has occurred.

A simulated schedule on `283f64fbe` ran the actual classifier without a history token. It selected every worker and conditional suite. `./tla-check` matched all 108 expected outcomes across 13 concerns and `python3 -m Tools.ci_changes --verify` accepted the complete record. This verifies the local invocation and model expectations. It does not establish provider behavior or model the CI protocol.

The CI discovery command passed 171 tests, including unchanged, failed and repeated nights. The combined runner, distribution, shard, import and selection checks passed 197 tests. CircleCI helper discovery passed 42. Shard inventory, ShellCheck, npm lint, guidance and diff checks passed. These test sets overlap. `./test --everything` and [the full artifact checks](02-compare-on-ci.md#execution-record) describe the preceding comparison work.

On `f7fb2956a`, the two-scheme build ran only CreditKitTests and WhereCoreTests through `./test` with the artifact manifest, exporting 1,040 Xcode cases and exactly these two logical owners. Xcode enumeration matched all 85 suites. The intake replay hydrated 16 references and `./snapshot-shards verify-execution` confirmed all four assigned suites. These are manual worker checks with a local simulator. They do not prove the future filter, final coverage job or cost.

### Worker and reuse checks on December 21

On [#799](https://github.com/kyleve/Stuff/pull/799), `d34bf1671` lets the builder ask whether inventory enumeration needs the snapshot scheme. `6e8a95933` pins the merge base and checks prior attempts in order. `03237342e` adds the [worker assignments and final verifier](../../Tools/README.md#affected-tests-on-the-mac-builder) under `POLICY = "compare"`. The proposal remains `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac`. A previous three-job run can inform diagnostics but cannot supply the new proof.

On the working changes over `fa5957782`, the Mac builder prepared and bound both schemes for the actual PR. To exercise each assignment, the local replay supplied test paths to the graph and changed the policy in memory. Each row used iOS 27.2 and the same checkout, Xcode build and grouping. It used the artifact build for the required schemes and ran the assigned tests on an isolated simulator with recording disabled.

| Simulated edit | Schemes built | Executed unit cases | Executed snapshot cases | Explicit empty reports |
| --- | --- | ---: | ---: | ---: |
| CreditKit attribution tests | Unit | 11 | 0 | 4 |
| Inspector snapshots | Snapshot | 0 | 1 | 4 |
| Both files | Both | 11 | 1 | 3 |

The executed names were `CreditKitTests` and `InspectorSnapshotTests/InspectorSnapshotTests` as applicable. The strict exporter, snapshot execution check and five-report verifier passed. Separately, replaying saved unit and snapshot JUnit through the worker commands and `python3 .circleci/verify_coverage.py` accounted for 3,315 unit cases and 93 snapshot cases. Removing the intake report failed the command and cleared the previous success. This replay combined earlier results with local workflow identities. It cannot prove a hosted attempt.

Independent review reproduced a failed coverage job hidden by an earlier success on a documentation update. Reuse now stops at the first unverified run. It checks up to three previous runs and crosses an intervening skip only when both providers confirm that skip. Regression tests cover failed or cancelled attempts, retries with different job dependencies, changed inputs and bases, malformed records and returning to comparison. The reviewer rechecked the fix. The recorded three-job workflow was rejected. The four-job success case used a simulated verifier.

The [CI discovery command](../../Tools/README.md#reusing-pr-validation-on-main) passed 186 tests. The related runner, distribution, shard, import and selection checks passed 198 tests. `python3 -m unittest discover -s .circleci/Tests` passed 61 tests. These groups overlap. `./snapshot-shards check`, `./shellcheck`, `mise exec -- npm run lint`, `mise exec -- ./sync-agents --check` and `git diff --check` passed.

### Hosted verifier on December 21

[#799](https://github.com/kyleve/Stuff/pull/799) merged at `7ae4980d3`. On its head `517ef9226`, [GitHub CI](https://github.com/kyleve/Stuff/actions/runs/50907097086/attempts/1) passed all six validation jobs, including 13 model concerns. Both scheduled jobs skipped. The offline diagnostic verified GitHub's exact merge checkout `c173c9f88` and the Mac preview matched the local preview.

[CircleCI](https://app.circleci.com/workflow/6ebed074-35e2-4325-91d5-daaa560dcc1a) ran all four jobs. The [verifier](https://app.circleci.com/workflow/6ebed074-35e2-4325-91d5-daaa560dcc1a/job/8d1d13aa-45ca-486c-8d07-49004d57714e) accepted five reports for 24 unit bundles (3,315 cases) and 85 snapshot suites (93 cases). The native evidence reader accepted the real job IDs and dependencies. Insights attributed 31 seconds and three credits to the verifier including startup and workspace attachment, within 850 seconds and 9,028 credits for iOS CI. Setup added 13 seconds and one credit. The executable change forced the full fallback. This validates the verifier without measuring savings.

### Test-only draft on December 21

The follow-up on `codex/ci-test-only-filtering` adopts phase 03 of [#799](https://github.com/kyleve/Stuff/pull/799), revision `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac`. `b2460f65b` keeps full production comparisons readable and rejects filtered runs as controls. `40af1ca9d` checks every declared snapshot Swift source when deciding whether to enumerate the compiled scheme. The previous directory check missed suites added through shared helpers. Regression cases cover additions, moves, deletions and missing history. `6d6079d5d` stages the policy switch and documents rollback. Review also corrected the scheme and reuse guidance.

Local Mac replay used isolated Git changes over `7ae4980d3` with `./test --dry-run --json --base <merge> --head <edit>` through the builder. The merged policy requested all 24 unit bundles and 85 snapshot suites in every row. The table shows the draft assignments on the same inputs after [#798](https://github.com/kyleve/Stuff/pull/798) rebalanced the shards.

| Illustrative input | Unit bundles | Snapshot suites |
| --- | ---: | ---: |
| CreditKit attribution test | 1 | 0 |
| Inspector snapshot test | 0 | 1 |
| WhereUI shared TestStore helper | 1 | 76 |
| CreditKit test with README and LaunchLifecycle model | 1 | 0 |
| CreditKit production source, alone or with its test | 24 | 85 |
| Each registered Where icon separately | 24 | 85 |
| Selection policy with a unit edit | 24 | 85 |

The model stayed selected. The 76 WhereUI suites were assigned 30, 20, 26 and zero. The empty intake still requires a report. These nine previews establish assignment behavior only. The draft changes CI code, so it also requires full validation.

Local verification passed 186 CI tests, 64 CircleCI helper tests and 202 related tests with overlap. Shard inventory, ShellCheck, npm lint, guidance and diff checks passed. The independent reviewer rechecked the policy, manual and forced-full routes, comparison rollback and documentation. The draft did not repeat the earlier simulator executions.

### First nightly and rollout decision on December 22

The [scheduled GitHub run](https://github.com/kyleve/Stuff/actions/runs/50999057993/attempts/1) passed in 21m02s on `0cc221a17d7b1e7ffd5433e8c5ea98af3581c7f7`. All 108 outcomes across 13 model concerns matched. [CircleCI](https://app.circleci.com/workflow/2b688151-7012-4081-9229-a8ceae057088) checked out that revision for both configuration and tests. The [verifier](https://app.circleci.com/workflow/2b688151-7012-4081-9229-a8ceae057088/job/17fdeece-aeec-4475-9fea-bfc2f386484e) accepted 24 unit bundles (3,315 cases) and 85 snapshot suites (93 cases), including an empty intake report. GitHub recorded the [completion marker](https://github.com/kyleve/Stuff/actions/runs/50999057993/job/157458976071). CircleCI used 8,585 credits over 856 seconds plus one credit and seven seconds for setup. Those jobs overlap the GitHub run.

On [#801](https://github.com/kyleve/Stuff/pull/801), [GitHub](https://github.com/kyleve/Stuff/actions/runs/50926399778/attempts/1) and [CircleCI](https://app.circleci.com/workflow/70a3325f-2af1-4add-b1d9-3cdab62bc7c4) passed on `89bb45690` with the same full native totals. Changes to CI itself forced full coverage. Neither run establishes an ordinary filtered result. The owner chose to proceed with two ready PRs and use the full controls and nightly runs to detect misses.

### Production switch on December 22

`codex/ci-production-filtering` builds on [#801](https://github.com/kyleve/Stuff/pull/801) at `ed84c7d02` and adopts phase 03 of [#799](https://github.com/kyleve/Stuff/pull/799), revision `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac`. Only the policy changes execution. The Mac still needs an eligible event, a valid preview and a nonempty assignment.

The local Mac replay repeated the nine isolated edits above and added a production edit with a test and model, an unowned file and an unsafe mode. For each preview from `./test --dry-run --json --base <base> --head <edit>`, the builder evaluated all three settings on the same input. The table counts logical unit bundles and snapshot suites. Comparison mode requested all 24 and 85 in every case.

| Illustrative changes | Test-only policy | Production policy |
| --- | ---: | ---: |
| Four test-owned examples above | Affected | Same assignments |
| CreditKit source, alone or with its test and optionally LaunchLifecycle | 24 and 85 | 7 and 76 |
| Each registered Where icon | 24 and 85 | 1 and 1 |
| CI policy, unowned tooling or executable Swift file | 24 and 85 | 24 and 85 |

CreditKit reached its own bundle and six downstream unit bundles. WhereUI snapshots covered 30, 20, 26 and zero suites across the four shards. The model stayed selected. Either icon reached WhereTests and ToolsSnapshotTests. Separately, replaying [#735](https://github.com/kyleve/Stuff/commit/7da7dcbc8b9e626a40710d8ddd3cf3f9020ae7a8) against its first parent with today’s graph selected six unit bundles and 76 suites. These are assignment checks. They do not measure live coverage or savings.

Local verification passed 186 CI tests and 202 related tests with overlap. The 66 CircleCI helper tests passed with the production setting and again with each rollback setting in memory. Full comparison fixtures now set their policy explicitly. The verifier rejected a missing selected suite, extra unit results and production evidence after a policy change. Shard inventory, ShellCheck, npm lint, guidance, plan links and diff checks passed. This switch did not repeat the simulator run.

## Resume point

No further sampling for this rollout. [Phase 08](../2026-12-23-repository-boundaries/08-affected-checks.md) outlines a separate trial that would predict affected checks while full validation continues.

## Outcome

[#799](https://github.com/kyleve/Stuff/pull/799) added full comparisons and nightly verification. [#801](https://github.com/kyleve/Stuff/pull/801) enabled test-only filtering and [#804](https://github.com/kyleve/Stuff/pull/804) extended it to eligible production changes. The [local replay](#production-switch-on-december-22) established which bundles each policy would run. It did not measure a week of ordinary PRs.
