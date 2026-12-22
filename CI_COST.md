# Weekly CI costs and runtime

<!-- weekly-ci:start -->
## Week ending 2026-12-20

CircleCI validation averaged **$2.80 per PR check** and **$8.26 per active PR** across 177 checks on 60 PRs.

### CircleCI PR validation

| Week starting | PRs | Checks | Estimate | Mean per check | Change | Mean per PR | Change |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-12-14 | 60 | 177 | $495.64 | $2.80 | +73.1% | $8.26 | +77.6% |
| 2026-12-07 | 24 | 69 | $111.62 | $1.62 | -44.9% | $4.65 | -42.5% |
| 2026-11-30 | 37 | 102 | $299.44 | $2.94 | +12.1% | $8.09 | +16.3% |
| 2026-11-23 | 38 | 101 | $264.54 | $2.62 | -37.4% | $6.96 | -33.1% |
| 2026-11-16 | 39 | 97 | $406.13 | $4.19 | — | $10.41 | — |

Highest PR costs this week (42.8% of PR spend)

- [#714](https://github.com/kyleve/Stuff/pull/714) · $117.01 across 48 checks
- [#754](https://github.com/kyleve/Stuff/pull/754) · $58.64 across 19 checks
- [#656](https://github.com/kyleve/Stuff/pull/656) · $36.53 across 10 checks

### PR economics

| Week starting | Checks per PR | Median per PR | Median per check | P90 per check | Canceled | Failed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-12-14 | 2.95 | $4.94 | $2.50 | $5.58 | $83.83 (16.9%) | $70.03 (14.1%) |
| 2026-12-07 | 2.88 | $4.60 | $0.67 | $4.97 | $5.66 (5.1%) | $9.51 (8.5%) |
| 2026-11-30 | 2.76 | $4.83 | $4.50 | $4.85 | $35.42 (11.8%) | $28.86 (9.6%) |
| 2026-11-23 | 2.66 | $4.63 | $3.84 | $4.76 | $40.65 (15.4%) | $18.19 (6.9%) |
| 2026-11-16 | 2.49 | $6.96 | $4.87 | $7.31 | $53.66 (13.2%) | $43.21 (10.6%) |

### Test selection and time to success

| Week starting | Full | Affected | Skipped | Mr Review | Unknown | Passed | Median | P90 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-12-14 | 56.5% | 0.0% | 25.4% | 18.1% | 0.0% | 135 | 7.80 min | 14.37 min |
| 2026-12-07 | 27.5% | 0.0% | 24.6% | 47.8% | 0.0% | 65 | 5.71 min | 13.57 min |
| 2026-11-30 | 73.5% | 0.0% | 26.5% | 0.0% | 0.0% | 78 | 12.54 min | 13.74 min |
| 2026-11-23 | 67.3% | 0.0% | 32.7% | 0.0% | 0.0% | 78 | 11.87 min | 13.25 min |
| 2026-11-16 | 89.7% | 0.0% | 10.3% | 0.0% | 0.0% | 63 | 13.40 min | 16.26 min |

#### Cost and elapsed time by selection

| Selection | Checks this week | Total this week | Mean cost before | Mean cost now | Mean time before | Mean time now |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Full | 100 | $467.99 | $4.71 | $4.68 | 13.54 min | 12.63 min |
| Affected | 0 | $0.00 | — | — | — | — |
| Skipped | 45 | $0.06 | $0.0014 | $0.0013 | 0.34 min | 0.28 min |
| Mr Review | 32 | $27.59 | $0.67 | $0.86 | 5.98 min | 7.48 min |
| Unknown | 0 | $0.00 | — | — | — | — |

No verified affected checks in these five weeks. Savings cannot be estimated yet.

### All workflows

CircleCI used **$717.29** in estimated compute (+233.6% from the previous week). The preceding four weeks averaged **$428.53** per week. GitHub Actions recorded **131.5 h** across completed attempts (+118.0%).

### CircleCI compute

| Week starting | Runs | Credits | Estimate | Weekly change | Mean per run | Mean change | Unsuccessful |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2026-12-14 | 817 | 1,195,485 | $717.29 | +233.6% | $0.88 | +36.8% | $169.31 |
| 2026-12-07 | 335 | 358,308 | $214.98 | -50.4% | $0.64 | -41.0% | $23.76 |
| 2026-11-30 | 398 | 722,048 | $433.23 | +25.2% | $1.09 | +26.5% | $70.54 |
| 2026-11-23 | 402 | 576,503 | $345.90 | -52.0% | $0.86 | -51.6% | $58.84 |
| 2026-11-16 | 405 | 1,200,013 | $720.01 | — | $1.78 | — | $131.94 |

#### What changed in CircleCI

| Workflow | Runs | Count change | Total | Change in total | Mean before | Mean now |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| <code>iOS CI</code> | 232 | +146 | $613.37 | +$454.62 | $1.85 | $2.64 |
| <code>Installer Archive</code> | 163 | +95 | $81.09 | +$50.76 | $0.45 | $0.50 |
| <code>Flyover Export</code> | 7 | -1 | $11.74 | −$6.80 | $2.32 | $1.68 |
| <code>Daily Where Audiences</code> | 7 | +2 | $10.79 | +$3.55 | $1.45 | $1.54 |
| <code>Select workflows</code> | 408 | +240 | $0.31 | +$0.18 | $0.0007 | $0.0008 |

### GitHub Actions elapsed time

| Week starting | Completed attempts | Total | Weekly change | Mean per attempt | Unfinished |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2026-12-14 | 2,120 | 131.5 h | +118.0% | 3.72 min | 0 |
| 2026-12-07 | 1,025 | 60.3 h | +8.9% | 3.53 min | 0 |
| 2026-11-30 | 944 | 55.4 h | -12.5% | 3.52 min | 1 |
| 2026-11-23 | 1,034 | 63.4 h | +35.2% | 3.68 min | 0 |
| 2026-11-16 | 1,045 | 46.9 h | — | 2.69 min | 0 |

#### What changed in GitHub Actions

| Workflow | Attempts | Count change | Total | Change in total | Mean before | Mean now |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| <code>CI</code> | 407 | +223 | 72.9 h | +37.1 h | 11.67 min | 10.75 min |
| <code>App Install Site</code> | 1,287 | +681 | 39.3 h | +23.9 h | 1.53 min | 1.83 min |
| <code>App Dev Distribution</code> | 419 | +192 | 17.5 h | +11.1 h | 1.69 min | 2.50 min |
| <code>Daily Flyover Atlases</code> | 7 | -1 | 1.8 h | −0.9 h | 20.35 min | 15.58 min |
<!-- weekly-ci:end -->

### How to read the weekly audit

The tables cover the last five complete Monday–Sunday weeks in UTC. Each change compares consecutive weeks. Workflow rows are ordered by the size of the change in spend or elapsed time. Compare the run count and the two means to distinguish higher traffic from more expensive runs. A dash means there is no comparable baseline.

- **Mean per PR check** divides CircleCI validation spend by the number of PR-triggered pipelines that ran setup, iOS or web validation. A native skip can still incur web charges. Each check belongs to the week its pipeline started, while individual workflow totals use each workflow’s creation week. A Sunday pipeline whose retry starts on Monday can therefore appear in two different weeks in the two tables. Its cost includes retries, skips, failures and cancellations through the reporting cutoff. A push that starts another pipeline counts as another check.
- **Mean per active PR** divides the same spend by the number of distinct PRs checked that week. A long-running PR can appear in multiple weeks. Both PR averages exclude manual runs, main pushes, schedules and publication.
- **PR economics** shows the median weekly total per active PR and the distribution of check costs. P90 is the smallest observed value that covers at least 90% of observations. Canceled and failed spend includes only the charges for those workflow attempts, even when a retry passed. Failed includes errors and unauthorized attempts. Both percentages use all PR spend.
- **Test selection** shows the share of all PR checks in each category. Full includes the earlier full-suite jobs. After rollout, the verifier’s coverage record identifies full and affected checks. Mr Review uses a dedicated product check. Skipped checks still run setup. Unknown includes missing evidence and retries with conflicting selections. [Selection evidence and controls](Tools/README.md#weekly-ci-cost-audit) explain when savings can be measured.
- **Time to success** runs from CircleCI pipeline creation until setup, iOS and any required web workflow have all passed, including waits, retries and successful skip decisions. Only checks that passed contribute to the median and P90. Mean time by selection runs through the last workflow attempt and includes failed and canceled checks. Before and now compare the two latest complete weeks.
- **Selection diagnostics** counts a confirmed fallback once per CircleCI check or GitHub PR attempt, even on failure. The rate divides by all such checks or completed attempts. Blocked policy violations count as fallbacks. A global input or a declared consumer can require full coverage without a fallback. A missing or stale decision leaves the cause unknown unless another decision confirms a fault. A builder following an explicit setup decision adds no second cause. A check can appear under several paths, so the associated totals overlap.
- **Verified execution** counts only successful, unambiguous checks. Avoidance divides the total omitted work by the total inventory across those checks. The counts are unit bundles, snapshot suites or web suites on the tested revision. A verified empty assignment counts as zero executions. A preview, an older scope label or a skipped job without an inventory earns no avoidance.
- **Web execution** shows how many checks ran each number of sites. Full means the assignment covered the entire inventory. Both browsers counts jobs that ran both sites’ browser suites and reports their median job duration. Excluded checks include weeks before web verification. Credits include all web attempts, even when proof is missing.
- **Estimated savings** compares only clean, verified affected checks to the median of clean, full manual controls at the same revision, native environment, web tree and policy. Unmatched checks still count toward spend. Estimates can be negative.
- **CircleCI** counts each workflow ID once across all branches, including setup, skips, retries and publication workflows. The estimate uses [the report’s historical rate](#machines-and-rates) of $0.0006 per compute credit. The unsuccessful column covers failed, canceled, errored and unauthorized workflows. These credits are included in the total. Storage, plan fees and GitHub charges are excluded. The mean is per workflow, so a shift toward inexpensive setup jobs can lower it even when iOS validation costs more.
- **GitHub Actions** counts completed attempts, including retries and cancellations, in the original run’s creation week. Elapsed time is the interval from `run_started_at` to `updated_at`. It includes waiting and overlapping workflows. It cannot establish billed runner minutes or dollars. Unfinished attempts are excluded from the totals and means.

The Tuesday audit refreshes this section with [the cost tool](Tools/README.md#weekly-ci-cost-audit). Git history retains earlier weeks.

<details>
<summary>Historical measurements, rates and provider comparisons</summary>

All dates are UTC. Costs are in USD.

## Test selection baseline on December 22, 2026

**Full iOS validation cost $5.10–$5.42 on CircleCI** in four successful runs during the rollout. The [first full nightly](https://github.com/kyleve/Stuff/actions/runs/50999057993/attempts/1) cost **$5.15** for its native work. Savings from filtering ordinary PRs are still unknown.

### What a full run costs

All four runs verified 24 unit bundles (3,315 cases) and 85 snapshot suites (93 cases). The changes to CI itself required full coverage on #799 and #801. The nightly and manual checks explicitly requested it. Each row links the setup and native workflows for one pipeline.

| Run and commit | Setup | Build | Units | Snapshots | Verify | Total credits | USD | Elapsed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [#799 · `517ef9226`](https://app.circleci.com/workflow/6ebed074-35e2-4325-91d5-daaa560dcc1a) | [1](https://app.circleci.com/workflow/7b65bfe6-8264-48bc-9fe4-7fcac7102e13) | 1,552 | 1,892 | 5,581 | 3 | 9,029 | $5.4174 | 14m 23s |
| [#801 · `89bb45690`](https://app.circleci.com/workflow/70a3325f-2af1-4add-b1d9-3cdab62bc7c4) | [1](https://app.circleci.com/workflow/46aac17b-5c4d-4082-8f9d-e217148ae8af) | 1,356 | 1,864 | 5,280 | 2 | 8,503 | $5.1018 | 13m 44s |
| [Nightly main · `0cc221a17`](https://app.circleci.com/workflow/2b688151-7012-4081-9229-a8ceae057088) | [1](https://app.circleci.com/workflow/470f7b65-690d-4065-a96b-4c0ea9f91873) | 1,339 | 1,842 | 5,401 | 3 | 8,586 | $5.1516 | 14m 22s |
| [#804 manual · `9a3b46e87`](https://app.circleci.com/workflow/df9c4a62-eaec-4697-b03e-67da0fdade89) | [1](https://app.circleci.com/workflow/3ddd8650-15de-4925-bf5c-da8c08c9f38a) | 1,354 | 1,735 | 5,402 | 3 | 8,495 | $5.0970 | 13m 16s |

CircleCI Insights reports compute credits across all workers, including the empty intake shard. Elapsed time runs from setup creation to native workflow completion. Dollar values use this report’s [historical rate](#machines-and-rates) of $0.0006 per credit. They exclude GitHub Actions, storage, distribution and plan fees.

Snapshots accounted for **62.6%** of these credits. The [coverage verifier](https://app.circleci.com/workflow/df9c4a62-eaec-4697-b03e-67da0fdade89/job/29d0f787-6cb8-489a-8f57-a05a6639b7e3) used 2–3 credits and took 24–31 seconds per run. Narrowing a selection can still require both shared builds and all four snapshot workers. A lower suite count alone cannot predict the bill.

The documentation follow-up to #801 (`ed84c7d02`) reused earlier validation. [Setup](https://app.circleci.com/workflow/0078a923-a1ce-429f-b8f2-e59658319bc4) and [Validation skipped](https://app.circleci.com/workflow/a23771be-4959-41bf-8751-c2c7642d1b64) together took **17 seconds and two credits** ($0.0012). CircleCI started no Mac. This measures reuse of a verified result. Filtering still requires a fresh build.

### Weekly usage before filtering

From December 15 through 21, the `iOS CI` workflow used **1,226,576 credits ($735.95)** across all branches. Failed and canceled runs accounted for **30.6%** of compute. Counting only successful runs would miss $225.10.

| Outcome | Workflows | Compute credits | USD |
| --- | ---: | ---: | ---: |
| Successful | 188 | 851,417 | $510.8502 |
| Canceled | 48 | 242,963 | $145.7778 |
| Failed | 16 | 132,196 | $79.3176 |
| **Total** | **252** | **1,226,576** | **$735.9456** |

To reproduce the sample, page through [CircleCI Insights](https://circleci.com/docs/api/v2/) for `iOS CI` with `all-branches=true`. Count each workflow ID once by `created_at` from `2026-12-15T00:00:00Z` up to but excluding `2026-12-22T00:00:00Z` and sum `credits_used` by status. This includes skips, retries and runs that finished after midnight. It excludes the separate setup workflow. The week includes rollout work such as #799 and #801, so the two tables overlap.

### What to compare after activation

The [nightly check](Tools/README.md#nightly-full-validation-on-changed-main) runs in full unless recent scheduled history proves coverage for the current main revision. The first run took **21m 02s** end to end, including CircleCI and all 13 model concerns. Seven nights at that native cost would add **60,102 credits ($36.06)**. This illustration assumes seven due nights and no retries. The daily Where audience builds run separately.

For [test-only and production filtering](Plans/2026-12-21-shared-test-selection/03-verified-rollout.md#enable-one-class-at-a-time), pair the first ordinary filtered run in each class with a full run at the same commit. Compare actual credits and elapsed time. Over seven days, account for PR volume and mix, retries, additional main runs and nightly checks. Report one-time control costs separately.

## Installer snapshot fixture cache

The iOS test builder can reuse the generated installer-site HTML while running all of its WebKit snapshots. In [the ordinary #555 build](https://app.circleci.com/workflow/4d564cf3-6055-4f7d-8335-8ec870e3c961/job/54de3385-fff7-4e48-af42-f1680c346db8), installing site dependencies took 28.720 seconds. A [cold builder](https://app.circleci.com/workflow/19ab3f24-001b-465c-8483-8e6ab67568a4/job/6b37ed11-f9fc-4e43-b24c-a6ffec530a99) fingerprinted the inputs, missed, rendered and saved the fixture in 35.875 seconds. Its snapshot scheme compiled in 11.575 seconds versus 15.653 seconds previously, for an observed 3.077-second increase across the comparable steps on this miss.

A [warm restore on a fresh large Mac](https://app.circleci.com/workflow/b61de2b1-56eb-4baa-a16a-f99b63c48033/job/4af30fe7-c1f9-4d19-90e0-d82583248689) spent 1.929 seconds fingerprinting, restoring the 3.4 MiB archive and verifying the 19,340,117-byte fixture. This probe ended before compilation or a cache-save check. The [trial record](Plans/2026-11-21-installer-snapshot-fixture/01-fixture-cache.md) links the end-to-end PR evidence and distinguishes setup time from the complete native workflow.

## Daily Where audience builds

The Where Beta and App Store compile checks run on CircleCI's daily schedule when the latest main revision needs a successful build. PRs, regular main pushes and manual PR validation omit those two workers.

The pair consumed 1,320–1,343 credits ($0.79–$0.81) per full validation in PRs #542–544. The daily policy removes that cost from each full PR run and pays for one pair on a day that needs it, plus the Linux selector. Actual savings depend on how many full PR runs occur between daily builds. [PR #542 workflow](https://app.circleci.com/workflow/68ba3889-8541-4297-8772-df3b15e01673) · [PR #544 workflow](https://app.circleci.com/workflow/22a9f2e2-f7c0-42d5-8977-9794274de94e)

## Snapshot inventory validation

When snapshot definitions change, the unit worker uses its booted simulator to compare every compiled snapshot suite with the source inventory. Four [earlier builders](Plans/2026-11-21-snapshot-inventory/01-unit-worker.md#baseline) averaged 106.6 seconds on a large Mac, about 711 credits. The [unit worker trial](https://app.circleci.com/workflow/d882ce18-1c04-40b2-a563-8c7628a15d71/job/b37a8532-1c9d-4046-85a3-79a9ef70e690) took 39.2 seconds on a medium Mac, about 131 credits, and found the same 73 suites. That saves roughly **580 credits on a run that needs the check**. In the historical sample, 24 of 89 paid final PR builds had an eligible change. [Measurement and whole-workflow comparison](Plans/2026-11-21-snapshot-inventory/01-unit-worker.md#results)

## Snapshot worker reduction on November 20, 2026

Three active snapshot workers saved **1,293 compute credits ($0.7758, 23.2%)**
in the measured run. Snapshots took **1m 06s longer**. The iOS unit tests
finished last in both native workflows.

| CircleCI native validation | Main `dd612e9c4` | PR #542 `291111cfa` |
| --- | ---: | ---: |
| Snapshot workers running suites / allocated | 5 / 5 | 3 / 4 |
| Snapshot job elapsed (CircleCI Insights) | 6m 52s | 7m 58s |
| Snapshot job compute | 5,578 credits · $3.3468 | 4,285 credits · $2.5710 |
| Elapsed from workflow selection through native validation | 12m 19s | 11m 59s |
| Native validation compute, including selection | 9,973 credits · $5.9838 | 8,546 credits · $5.1276 |

Both runs included the capture improvements from PR #541. Each ran the same
80 tests across 73 suites exactly once on Xcode 27.2 and `m4pro.medium`.
On main, four workers ran planned
suites and the intake worker ran two new suites. PR #542 assigned all 73 to
three workers (25, 24 and 24). The empty intake worker exited after checkout.
[Main snapshot job](https://app.circleci.com/workflow/de858c30-7f1c-4696-864d-cbf380c36750/job/3f6fc6a6-667e-4bbb-a04d-2cdfb320b372)
· [PR snapshot job](https://app.circleci.com/workflow/68ba3889-8541-4297-8772-df3b15e01673/job/a583fe20-5f53-4934-95ae-940d4017ccc6)

Snapshots finished 1m 27s before the iOS unit tests on main and 12s before
them on the PR. The full native gate finished 20s sooner from selection in
this pair of runs. Builder and unit-test durations also varied, so the
snapshot job gives the closest comparison of the shard change.

CircleCI Insights reports compute credits across all workers. The dollar
values use the Performance plan's additional-credit rate of $15 per 25,000
credits. The comparison covers native validation and excludes storage,
archives, GitHub Actions and plan fees. [CircleCI pricing](https://circleci.com/pricing/)
· [Insights data](https://circleci.com/docs/guides/insights/insights/)

## November 6, 2026 provider comparison

Production used GitHub Actions and CircleCI at
[`main` commit `ea950e0f`](https://github.com/kyleve/Stuff/tree/ea950e0f8272750e674929d7b01f83350cff4496).
The CircleCI consolidation in [PR #484](https://github.com/kyleve/Stuff/pull/484)
was unmerged and its publication pipeline was not activated.
Its tested revision was
[`8a59f872`](https://github.com/kyleve/Stuff/tree/8a59f8728bbf12e667e47802e82c6152c8233dec).

| Scope | Cost | Evidence |
| --- | ---: | --- |
| Production native validation on CircleCI | $6.27 median | Eight successful main workflow runs |
| Production merge example, CircleCI portion | $6.87 | Usage export: native validation, signed archive, and storage |
| Complete validation after consolidation | $7.21 per full run | One successful complete run, including selection |
| Merge after consolidation | About $8; budget $7.80–$8.10 | Measured validation and archives, estimated publication and storage |

The production figures exclude GitHub's validation runner costs.
The consolidated merge estimate is additional to the PR's earlier validation runs.
None of these figures includes fixed plan fees, taxes, or failed reruns.
Plan allowances and negotiated prices can change the amount paid.

## Machines and rates

CircleCI credits are valued at **$0.0006 each**, or $15 per 25,000 credits.
The following rates were checked against the
[CircleCI price list](https://circleci.com/pricing/price-list/) and
[credit documentation](https://circleci.com/docs/guides/plans-pricing/credits/).

| CircleCI resource class | CPU | RAM | Credits/minute | USD/minute | Use |
| --- | ---: | ---: | ---: | ---: | --- |
| `m4pro.large` | 12 | 56 GB | 400 | $0.240 | Shared iOS test builder |
| `m4pro.medium` | 6 | 28 GB | 200 | $0.120 | iOS tests, snapshots, app builds, archives, Flyover; migrated lint and host checks |
| x86 Docker `small` | 1 | 2 GB | 5 | $0.003 | Workflow selection and lightweight preparation |
| x86 Docker `medium` | 2 | 4 GB | 10 | $0.006 | Migrated web checks and publication |

The measured CircleCI Mac jobs used Xcode 27.2. Linux jobs used
`cimg/python:3.12`. These describe the measurement environment; current pins
remain in the repository configuration.

Production GitHub validation used the custom `xcode-27` runner label.
Its CPU, RAM, and exact billing SKU were not established during this investigation.
Its cost must remain unknown until account billing confirms those details.
The retained Pages deployment uses standard `ubuntu-latest` in this public repository.
Its runner compute is free under
[GitHub's public-repository billing rules](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

## Measured complete validation after consolidation

[CircleCI pipeline 2112](https://app.circleci.com/workflow/0c1fe8ea-79eb-42bc-b83d-424467ea1529)
passed all seven validation jobs at `8a59f872`.
The workflow took **12m 01s**. From selection starting to validation finishing,
elapsed time was about **12m 14s**.

Times below are job elapsed times, rounded to the nearest second.
Credits cover all workers in each job. Dollar values retain four decimal places
so the total can be reproduced.

| Job | Job number | Machine | Workers | Elapsed | Credits | USD |
| --- | ---: | --- | ---: | ---: | ---: | ---: |
| Build iOS Tests | 3734 | `m4pro.large` | 1 | 3m 33s | 1,424 | $0.8544 |
| Snapshot Tests (iOS) | 3735 | `m4pro.medium` | 5 | 8m 07s | 6,206 | $3.7236 |
| Build & Test (iOS) | 3736 | `m4pro.medium` | 1 | 5m 47s | 1,158 | $0.6948 |
| Lint and Tool Tests | 3737 | `m4pro.medium` | 1 | 2m 42s | 540 | $0.3240 |
| Build Where Audiences | 3738 | `m4pro.medium` | 2 | 4m 30s | 1,690 | $1.0140 |
| Architecture and macOS Tests | 3739 | `m4pro.medium` | 1 | 4m 53s | 978 | $0.5868 |
| Web Checks and Tests | 3740 | Docker `medium` | 1 | 2m 39s | 27 | $0.0162 |
| Validation subtotal | | | | | **12,023** | **$7.2138** |
| Select workflows | 3733 | Docker `small` | 1 | About 10s | 1 | $0.0006 |
| Total compute | | | | | **12,024** | **$7.2144** |

The large Mac builds both test schemes once. Unit and snapshot workers attach
those products and run without compilation. Two additional workers build Where
Beta and Where App Store. See the
[measured job configuration](https://github.com/kyleve/Stuff/blob/8a59f8728bbf12e667e47802e82c6152c8233dec/.circleci/jobs.yml).

Snapshots account for **51.6%** of validation compute cost.
Four snapshot workers ran for roughly seven to eight minutes each.
The fifth, reserved for newly added suites, had no assigned suites and exited
after about nine seconds. Multiplying the slowest worker's time by five would
overstate its cost.

Web tests are a small part of the total. The WebKit step took about 75 seconds
on the Mac host worker, including browser installation: approximately **$0.15**.
The entire Linux web job cost **$0.0162**. Together, these represent about **$0.17**,
or 2–3% of validation compute. This excludes shared Mac setup time.

The browser suite reported 193 passes and five existing skips across Chromium
and WebKit, each with desktop, portrait, and landscape projects.
WebKit remained on macOS after Linux runs stalled during high-density atlas rendering.
The passing configuration retained the existing assertions and timeouts.

### Incremental cost of moving GitHub validation

The three migrated jobs are lint/tools, architecture/host/WebKit, and Linux web.
They cost **$0.9270** in pipeline 2112.
The same three jobs cost **$0.8352** in
[pipeline 2111](https://app.circleci.com/workflow/39723efe-cd69-42b6-b369-6cf640102b28).
Only those three jobs completed there; downstream native jobs were canceled.

Thus, the measured addition to CircleCI validation compute is **$0.84–$0.93 per
full run**. This excludes publication and any savings from GitHub billing.
It supersedes the earlier $1.75 estimate derived from GitHub durations.

## Production baseline before consolidation

Between November 2 and November 6, eight successful main validation workflows
had median compute usage of 10,446.5 credits: **$6.2679**.
Their costs ranged from **$6.0636 to $6.4764**, with median elapsed time **13m 04s**.
These workflows covered native work only; GitHub ran the remaining validation.
The [latest sampled native workflow](https://app.circleci.com/workflow/6ad48156-1648-440a-9edc-c8065f4d7f49)
used 10,172 credits, or $6.1032.

Seven successful signed archives in that window had median compute usage of
730 credits: **$0.4380**. Their costs ranged from **$0.3960 to $0.5028**.
Median workflow elapsed time was **3m 46s**.
The [latest sampled archive](https://app.circleci.com/workflow/fcf7bbf0-c82a-4752-843a-43b17caff946)
used 838 credits, or $0.5028.

Six successful GitHub validation attempts gave these median job times:

| GitHub job, all using `xcode-27` | Median elapsed |
| --- | ---: |
| Lint & Formatting | 1m 56s |
| Tool Tests | 4m 25s |
| Bumper Bowling | 3m 36s |
| Build & Test (macOS) | 4m 16s |
| Web Checks & Tests | 7m 11s |

The [saved timing samples](https://github.com/kyleve/Stuff/blob/8a59f8728bbf12e667e47802e82c6152c8233dec/.circleci/cost-estimate.json)
contain all six run URLs and individual durations.
These jobs overlap, so their times do not sum to PR turnaround time.
Different commits, machines, caches, and job grouping prevent a controlled speed comparison.

Production configuration at the measurement revision:
[GitHub validation](https://github.com/kyleve/Stuff/blob/ea950e0f8272750e674929d7b01f83350cff4496/.github/workflows/ci.yml),
[CircleCI jobs](https://github.com/kyleve/Stuff/blob/ea950e0f8272750e674929d7b01f83350cff4496/.circleci/continue.yml).

## What a merge costs

### Recorded production usage

The November 4 merge of [PR #474](https://github.com/kyleve/Stuff/pull/474),
commit `a22b6095`, provides a concrete example from CircleCI's usage export:

| Work | Pipeline | Compute credits | Storage credits | Total credits | USD |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Native validation](https://app.circleci.com/workflow/57ef23c1-c34d-449e-ba09-92eba9d83a6a) | 1991 | 10,528 | 89 | 10,617 | $6.3702 |
| [Where signed archive](https://app.circleci.com/workflow/560b868f-2cc3-42e0-a5e6-64df606352c3) | 1992 | 798 | 33 | 831 | $0.4986 |
| Total | | **11,326** | **122** | **11,448** | **$6.8688** |

Storage contributed **$0.0732**. The matched records had no network or Docker
layer caching charges. This is the CircleCI portion of that production merge;
GitHub validation costs remain unmeasured.

### Forecast after consolidation

The tested migration would repeat full validation after a merge.
It would also run publication work associated with main and the closed PR.

| Work per healthy merge | USD | Basis |
| --- | ---: | --- |
| Complete validation, including selection | $7.2144 | Pipeline 2112 |
| One Where Development signed archive | $0.40–$0.50 | Seven successful production archives |
| Linux publication, site updates, and PR retirement | $0.10–$0.25 | Estimate from existing site timings and proposed job graph |
| Storage | $0.07–$0.10 | Recorded $0.0732 example, with allowance for additional artifacts |
| GitHub Pages runner compute | $0 | Standard Ubuntu runner in a public repository |
| Planning total | **$7.80–$8.10** | Rounded budget range |

Publication was not activated, so its Linux cost and extra storage remain forecasts.
The total assumes one successful run and the current app set.
Both app distribution flags were enabled, but Throw's source was absent.
Consequently, main produced only a Where archive.

The [proposed publication graph](https://github.com/kyleve/Stuff/blob/8a59f8728bbf12e667e47802e82c6152c8233dec/Tools/ci_publication.py)
can request six site updates around a normal same-repository merge.
Main requests progress, completion, and an independent site update.
Closing the PR requests Where retirement, Throw retirement, and another site update.
Retirement can run even when an app's source is absent.
Concurrent updates can supersede one another, so six is a potential count.

Existing GitHub site runs illustrate the timing uncertainty:

| Site run | Deployment job | Pages deployment step |
| --- | ---: | ---: |
| [42270303433](https://github.com/kyleve/Stuff/actions/runs/42270303433) | 1m 51s | 28s |
| [42264460159](https://github.com/kyleve/Stuff/actions/runs/42264460159) | 7m 24s | 6m 04s |

Dependency installation took about 37–38 seconds in both examples.
Most of the difference came from waiting for Pages.
The proposed CircleCI publisher waits for deployment acknowledgement for up to
ten minutes, charging Linux time while it waits.

### Daily work outside merge costs

Flyover runs daily or manually; it is not triggered by every merge.
The [November 5 sample](https://app.circleci.com/workflow/86540a60-cc3d-4b25-85cd-034a9f510d1a)
ran on `m4pro.medium` for **14m 43s**.
Its export used 2,944 compute credits and 147 storage credits:
**$1.8546 total**. This excludes its separate publication and site jobs.

## Run frequency and comparison limits

Under the [November 6 consolidation proposal](#november-6-2026-provider-comparison), one full PR validation would cost about **$7.21**
in compute. Three full validations cost about **$21.64**.
Adding an approximately $8 merge gives about **$15.20** or **$29.60**, respectively.
PR storage and optional `installable` publication add to those examples.
Canceled runs consume the work completed before cancellation.

Documentation-only PRs, including eligible changes under `Plans/`, skip expensive validation on both providers.
At the November 6 baseline, main pushes repeated full validation. A merge can now reuse verified PR coverage when the landed tree, base and validation inputs match.
If the provider APIs do not yet show the merge or its verified PR run, the Linux selectors check again after 65 seconds before allocating test runners.
A documentation-only merge can reuse its lightweight PR checks when both providers passed them on the landed tree and the full main push also qualifies.
Between PRs #469 and #544, 10 of 47 main changes met the earlier Markdown-only policy. Their full native workflows used 111,580 compute credits ($66.95 at the report's rate), before the latest snapshot savings. [Example main run](https://app.circleci.com/workflow/6c276bee-f086-49a1-9862-e20b625de925)
The documented [CI selection contract](Tools/AGENTS.md#ci-selection) owns eligibility.

The October 7–November 5 GitHub sample contained 1,199 CI attempts:
770 successful, 370 canceled, and 59 with other outcomes.
These are attempts across PRs and main, not unique PRs or full-run equivalents.
They exclude separate archive and site workflows.
Multiplying 1,199 by a full-run price would overstate validation usage.

CircleCI Insights supplies compute credits and elapsed times.
The [API documentation](https://circleci.com/docs/api/v2/) distinguishes Insights
from billing data; the usage export is the stronger billing evidence.
The export requested through November 6 contained only November 4–5 data when
retrieved. The final migration run therefore has compute measurements, but no
complete usage export yet.

For runtime estimates, CircleCI rounds duration up to the next second, then
rounds credits up. Parallel workers contribute their own runtime.
See the [billing rounding FAQ](https://circleci.com/docs/reference/faq/#if-a-container-is-used-for-under-one-minute-do-i-have-to-pay-for-a-full-minute).
Reported credits are preferable to multiplying job elapsed time by parallelism.

A provider comparison needs the same commit, test coverage, cache conditions,
toolchain, and artifact handoff. Relevant capabilities include:

- Apple Silicon macOS with the pinned Xcode and iOS Simulator runtime.
- Shared compiled test products, parallel snapshot workers, and Git LFS references.
- Both browser engines and all viewport projects, including macOS WebKit behavior.
- Signed archives with isolated signing credentials and trusted publication code.
- Workspaces, caches, artifacts, retention, transfer costs, and concurrency limits.
- Required PR checks, cancellation, API failure reporting, and deployment acknowledgement.

The complete migrated validation is one successful sample, not a long-term median.
Queue delay, cache misses, retries, additional apps, and provider-specific fixed
fees can change both turnaround time and total cost.

</details>
