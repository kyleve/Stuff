# 07 · Decide which CI checks should run together

- Status: complete
- Depends on: [07.4 · Scheduling recommendation](07.4-ci-modes.md#outcome)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Today `Tool Tests` combines the results of a Mac job and a Linux job in one GitHub workflow. Moving only the Mac job to CircleCI would leave GitHub without its result.

1. **Use Fast for every full run.** Build the iOS tests once. Keep one unit worker, three snapshot workers and the worker for new suites. Use the same assignment on bottom PRs, main and manual runs.
2. **Put validation on CircleCI.** Bring the two Linux checks along with the four remaining Mac jobs. Keep Linux lint and models independent. Leave signing, publication and scheduled work outside validation.
3. **Merge from the bottom.** Upper PRs run lint only. A promoted PR needs fresh full validation. Prove the replacement on [#820](07a-ci-migration.md#how-do-we-switch-required-checks) before switching. Verify main and the next promotion afterward.

## What would a contributor see?

For a PR targeting `main`, the proposal is one required CircleCI result for full validation. Opening it would show which job failed. For example, if a TLA+ model fails, the contributor could go straight to its trace. The job needs no npm install. The repository tools could pass on a Mac, but validation would still fail.

![Proposed Fast layout. Seven independent jobs start alongside one iOS build. Units and snapshots share its products. A Linux verifier checks all five worker reports. The full result requires every job.](illustrations/ci-fast-layout.svg)

**One workflow simplifies ownership.** Today [Actions combines models and repository tools](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L117-L133) using [`needs`](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#needs-context), which reads jobs in the same workflow. In [the timed Fast runs](ci-layout-results.md#can-one-result-cover-validation) Actions instead combined models and web lint. Each run still needed a separate CircleCI result. Moving both Linux jobs puts the whole attempt in one place. The owner chose consolidation for simplicity. We have no measured speedup from moving Linux.

### Where does each required check go?

The left column lists the six names required on `main` on December 28. GitHub Actions owns the first five (app 15368). CircleCI owns the last one (app 18001). The target jobs below are proposed names. All feed the same full result.

| Required today | CircleCI jobs in the proposed full run | What must pass |
| --- | --- | --- |
| [Lint & Formatting](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L24-L47) | Mac lint | Guidance, Ruby imports, ShellCheck, SwiftFormat, SF Symbols, string catalogs and attribution. |
| [Web Checks & Tests](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L49-L66) | Python and web lint · Linux | `npm run lint` and the separate rule tests in `npm run test:lint`. |
| [Tool Tests](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L68-L133) | Repository tools · Mac, TLA+ models · Linux | Both jobs. Models run `./tla-check`. Tools cover direct Swift imports, Python including offline Pages, Fastlane, the installed catalog, RegionKit resources and GIS, CircleCI helpers and the shard plan. |
| [Bumper Bowling](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L135-L159) | Bumper · Mac | Validate configuration, test rules and enforce them on the source. |
| [Build & Test (macOS)](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L161-L235) | Mac host tests | CreditKit, Where backup upgrades, macros, both unsigned controller checks and each applicable Mr Review check. |
| [iOS CI - 5f599fdc](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L619-L643) | Website tests · Mac, Build iOS tests · Mac, Unit tests · Mac, Snapshot tests · Mac, iOS coverage · Linux | [All sites](#what-proves-the-web-checks-survived) and [all native bundles](../../Tools/README.md#native-handoff-on-circleci), including grouped suites. The worker for new snapshot suites (intake) must report even when it has no tests. |

Keep the [Swift layout and implicit dependency checks](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L149-L155) on the builder. It [builds both iOS schemes once](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L451-L499). The unit worker also compares the compiled snapshot suites against the inventory. A missing suite must fail even if every assigned test passes.

There are two `Web Checks & Tests` jobs today. The Actions job lints code. The [CircleCI job](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L350-L361) runs website tests inside the required iOS workflow. Give each a descriptive name so a passing lint cannot be confused with passing browsers.

Counting 11 green jobs would miss an omitted command inside one job. For instance, a host job can still be green with one controller missing. The [current iOS verifier](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/verify_coverage.py#L22-L40) owns native inventory. Its success alone says nothing about models, tools or websites.

## What does each event need?

Keep the [existing event policy](01-run-every-test.md#how-it-works). Each run must identify its source and purpose. An earlier successful check on the same commit can cover different work.

| Event | Source and checks | What the result means |
| --- | --- | --- |
| Upper PR targeting another branch in the stack | GitHub’s proposed stack merge. Mac lint including guidance, plus Python and web lint without `test:lint`. | Separate lint result. No simulator, browser setup, models or full suite. |
| Bottom PR targeting `main`, including promotion | Verify both parents of the proposed merge. Full validation includes [two unsigned probes](#how-do-we-know-the-host-checks-came-across) on the exact head. | Only a result for this PR and merge can count. A promotion needs a new full run even at the same head. |
| PR with `NO-CI` in its title | No validation at either position. | Opt-out only. No passing result. Distribution policy remains independent. |
| Push to `main` | Run Fast on each pushed commit, even after a green PR. | A fresh main result. Measure it separately from eligible archives and Pages. |
| Explicit full run | Run Fast on the selected revision. | Manual evidence only, even when the selected SHA matches an open PR head. |
| Release or schedule | Keep distribution, Pages, Flyover and audience builds on their existing trusted paths. | No validation credit. No release credentials, writes or shared release products in validation. |

**Reuse the two lint definitions** in the upper and full workflows. A new string catalog check should need one change. Running [all of `./lint`](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/lint.py#L17-L40) on an upper PR would also run architecture and workspace checks. Keep the lint rule tests a separate full-only step.

### Why does promotion need a rehearsal?

**Merge one PR at a time, starting at the bottom.** Suppose PR B targets PR A. B’s lint passes, but its full result remains outstanding. The owner merges A first. When B targets `main`, it needs fresh full validation even if its head stayed the same. Do not support merging both in one action on the strength of B’s lint alone.

[GitHub applies the stack base’s requirements to each PR](https://docs.github.com/en/pull-requests/reference/stacked-pull-requests). A lint result cannot be used as a successful full result. [A conditional Actions job may count as successful when skipped](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks). Keep the original jobs running under their original names while rehearsing distinct candidate results.

[Both observed upper merges](ci-observations.md#two-upper-runs-on-820) had a first parent combining main and the immediate base. CircleCI supplied the immediate base alone. [The current two-parent check](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L78-L92) would reject both. The rehearsal keeps upper lint on Actions while [07a](07a-ci-migration.md#which-tree-should-lint-use) verifies the stack relationship. Do not bypass the check or infer a promotion from a branch name.

The [CircleCI trigger list](https://circleci.com/docs/guides/orchestrate/github-trigger-event-options/) alone does not establish delivery when only the base changes. The original rehearsal called for observing a real promotion, including a prior manual success on the same head, before the switch. Leave [Q-13](README.md#questions-and-resolutions) open for trigger, name and app verification.

**December 28 follow-up.** During [07a](07a-ci-migration.md#how-do-we-switch-required-checks), the owner revised the order above. Prove full validation on #820, switch once with the owner, then verify the first real promotion. [Q-86](README.md#q-86) records why and when to push an update.

## What does a good result look like?

Aim for **under 15 minutes and usually under 10** from a contributor’s request to green. Prefer speed, then simplicity. About $3 per full run is a soft goal. [The first three full PR runs](ci-observations.md#what-fits-inside-ten-minutes) showed that either units or snapshots could finish last. [07.2](07.2-test-performance.md#outcome) found no credible change to the tests alone worth 30 seconds on the whole PR.

## What would we compare?

[07.3](ci-layout-results.md#what-changed-the-wait) ran the same proposed merge twice per layout. The clock here starts at manual dispatch. Compute covers CircleCI only. GitHub runtime and storage are [separate estimates](ci-layout-results.md#how-did-we-check-cost).

| Layout | Dispatch to green | CircleCI compute |
| --- | --- | --- |
| A · Current split | 20:12 / 18:45 | $7.49 / $5.75 |
| B · Fast with Linux still on GitHub | 14:18 / 14:40 | $6.91 / $6.99 |
| C · Three additional test Macs | 13:10 / 13:04 | $8.57 / $8.32 |

**What got faster?** [Tools and models](ci-layout-results.md#did-the-mac-move-help) finished by 5:12 and 4:26 on B, compared with 13:08 and 11:07 on A. Two [unusually slow Git transfers](ci-layout-results.md#why-did-git-delay-the-result-twice) delayed A on CircleCI. We cannot credit the Mac move with the entire difference. C cost more and finished sooner. [Waiting for Macs](ci-layout-results.md#what-changes-with-the-measured-worker-times) can erase that time advantage. For [Eco](ci-schedule-results.md#what-would-we-actually-save) with two active workers, we estimate savings of 24–26 cents at the cost of over two minutes. Use Fast without a mode switch.

**What is still unmeasured?** The separate [CircleCI Linux trial](ci-layout-results.md#can-one-result-cover-validation) took 3:36 including its final check and used 64 credits, about four cents. It did not run alongside the full Mac workload. The combined layout has no observed end-to-end time, bill or typical queue. No tested layout reached ten minutes.

## Why does an iOS build install npm dependencies?

The iOS builder runs Astro to generate pages for InstallerKit’s WebKit snapshots. Meanwhile the web worker is already setting up the same npm workspaces. Moving page generation there could shorten the Mac build, or leave it waiting behind browser setup.

Keep the [four independent installs](README.md#what-do-the-four-web-installs-buy) on these jobs. [05.2](05.2-offline-assembly.md#outcome) added Flyover to the two-site integration test without another install.

| Job | What the installation supports |
| --- | --- |
| Python and web lint | Python and web lint run together. ESLint, Stylelint and the lint rule tests use the npm install. |
| Repository tools | [05.2’s integration test](../../Tools/Pages/Tests/test_stage.py#L110-L145) builds InstallerKit, Station Type and Flyover using a synthetic Where capture. |
| Website tests | Workspace checks and unit tests, the Flyover command and browser projects. |
| Build iOS tests | The test project generates 12 offline pages for WebKit from synthetic catalogs. |

[07.3’s separate trial](ci-layout-results.md#can-the-installer-pages-move-off-the-builder) supplied identical pages from another checkout. The actual snapshot bundle passed on a builder with no npm install. Waiting for a whole web job would give up the time saved. Keep [fresh generation on the builder](../../Tools/AGENTS.md#install-site-snapshots). All four installations ran in each layout.

Revisit sharing if earlier delivery can save time after transfer, validation and retry costs. Release jobs must build from their own trusted inputs.

## Which checks actually require a Mac?

The [Linux probes](ci-layout-results.md#which-tool-checks-need-a-mac) identified portable checks alongside the Python skips and Fastlane’s Xcode requirement. Keep full Python and Fastlane coverage on Mac. Keep Xcode-sensitive lint, host tests and simulator work there too. Revisit [WebKit’s earlier Linux stall](../../CI_COST.md#measured-complete-validation-after-consolidation) before moving browser coverage. Require the same tests and assertions.

### How do we know the host checks came across?

[CreditKit attribution, Where backup upgrades and Periscope macros](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L171-L178) have separate commands. Keep each visible. Check Mr Review’s API and Catalyst app independently when present. Neither was present for the comparison.

For a PR, run the host suites on the merge. For the [two unsigned probes](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L191-L219), generate the project from the exact PR head. Check it with main’s deployed controller and the proposed controller from the head. For main and manual runs the tested source is the pushed or selected commit. Identify both controller revisions. Only trusted distribution may sign.

[07.3](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) exercised separate failures in CreditKit, backups, macros and the two controller checks. It also found a failure path that lost two crash files. Keep the directory copy and require a real hosted download in [07a](07a-ci-migration.md#what-has-to-fail-on-both-sides).

### What proves the web checks survived?

Keep the [web worker](../../Tools/CI/web_worker.py#L137-L169) on Mac. It discovers the workspaces, checks them, runs their unit tests, tests the Flyover command and runs the browser projects. Across all six trials [nine projects returned the same 364 results](ci-layout-results.md#did-website-coverage-change), with five intentional Flyover skips. Keep [fresh reports and per-project passes](06b-web-tooling.md#4-discover-suites-and-check-their-results), and verify traces on failure.

## How can a green result hide a missing test?

[`circleci config validate` accepted two configurations](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) with Bumper absent or models filtered out. We did not launch them. An offline comparison caught both. That comparison used an expected inventory independent of the jobs each configuration would start. The Linux trial rejected missing model output, but only the separate comparison checked the reported job IDs against the provider.

A full pass needs the expected commands, cases and outcomes on the right source and attempt. Compare job identities and the tested merge against independent evidence. For example, remove just the deployed-controller command and leave the host job green. Then remove the final verifier itself. Neither can produce an acceptable full result. Do not put provider credentials in PR code. If one protected result cannot enforce this, keep the existing requirements and return the gap to the owner.

**Retries.** A new PR push can supersede older work. Rerunning an older attempt cannot cancel or replace newer results. Keep main and manual attempts independent. For merge approval, require one complete attempt with a matching build and worker evidence. Start over if that cannot be proven. A targeted diagnostic rerun cannot complete the old evidence.

**Costs.** Count every started attempt, including failures and cancellations. The [weekly collector](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L176-L210) filters by name and expects `iOS CI`. [Renaming just a failed attempt](ci-schedule-results.md#would-the-report-catch-a-missing-failure) hid 11,516 credits in replay. Account for upper lint separately so a quick lint pass cannot improve the reported full-run time.

[07.4’s retry estimate](ci-schedule-results.md#what-happens-to-the-bill-when-a-run-stops) restarted the CircleCI workflow and reused passing GitHub checks. Restarting the proposed workflow would repeat Linux lint and models too. Measure that cost in [07a](07a-ci-migration.md#would-the-weekly-report-notice-a-lost-job).

## What can we decide before rollout?

This phase records a layout decision. It authorizes no hosted trial, provider edit, protection change, rollout or skip. Compare these records from the repository root before handing off to [07a](07a-ci-migration.md#refinement-trigger-and-resume-point).

| Requirement | Evidence for the decision |
| --- | --- |
| US-01, US-05 · R-01, R-06, R-16, R-21 | Compare [the four investigations](#what-would-we-compare), label measured and estimated costs separately, and record the owner’s schedule and placement choices. |
| US-02–04 · R-03, R-10, R-12, R-15, R-19 | Trace all six required results through [the job map](#where-does-each-required-check-go). Preserve the separate unsigned probes, site consumers, tool suites and failure evidence. |
| US-01, US-05 · R-01, R-16 | Compare [events](#what-does-each-event-need), retries and missing results. Hand unproved behavior to [07a](07a-ci-migration.md#what-has-to-fail-on-both-sides). Leave protection and triggers alone. |

Apply the [requirements](README.md#requirements), [exclusions](README.md#not-required-and-explicitly-avoided) and [rule for grouping checks](README.md#how-should-we-group-ci-checks). The [diagram](illustrations/ci-fast-layout.svg) uses the proposed jobs above and [Fast’s fixed assignment](07.4-ci-modes.md#outcome). It shows dependencies. Available machines and elapsed time can vary.

## Review focus

- [Required results](#where-does-each-required-check-go) If the tools pass but the model job disappears, which evidence must be missing?
- [Stack promotion](#why-does-promotion-need-a-rehearsal) Could a manual or upper pass at the same head hide missing full validation?
- [Timing](#what-would-we-compare) Which parts of the proposed layout actually ran together?

## Decisions and revisions

December 28, 2026. Under [Q-44](README.md#questions-and-resolutions) the owner chose Fast for all full runs, then asked to move Linux validation to CircleCI for simplicity. The owner also confirmed bottom-up merges with lint only on upper PRs. This settles the schedule and replaces the two-provider split used for measurement. The 11 jobs and one protected full result are the proposal for rehearsal. Final names and trigger behavior belong to [Q-13](README.md#questions-and-resolutions).

## Progress

- [x] Compare the four investigations and record the Fast and Linux choices.
- [x] Map the six current results and identify gaps in hosted proof.
- [x] Record the owner’s decision to merge bottom-up.
- [x] [Review the handoff](README.md#reviewing-the-full-validation-layout) and publish it on [#820](https://github.com/kyleve/Stuff/pull/820).

## Execution record

December 28, 2026. At [`f1c317d9c`](https://github.com/kyleve/Stuff/tree/f1c317d9cd5b56613973bcb55a65fa21d51f9ac1), `gh pr checks 820 --required` agreed with `gh api repos/kyleve/Stuff/branches/main/protection/required_status_checks` on all six names. We matched the [jobs and commands](#where-does-each-required-check-go) with both workflow files and checked the proposed diagram at 350 and 700 pixels. [Independent review](README.md#reviewing-the-full-validation-layout) covered the map and the handoff.

`Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --group CI --group Reports` passed 78 tests of the current workflows and reporting. [A separate offline replay](README.md#what-did-the-workflow-rename-hide) exposed a failure after a workflow rename. `./snapshot-shards check` confirmed 85 suites on three active workers and an empty fourth. `./sync-agents --check`, `git diff --check` and plan link and dependency checks passed.

## Refinement trigger and resume point

The schedule, validation provider and [bottom-up merge policy](#why-does-promotion-need-a-rehearsal) are settled. [07a](07a-ci-migration.md#outcome) records the rehearsal and the checks for omitted results. Follow its [owner handoff](07a-ci-migration.md#how-do-we-switch-required-checks) before retiring the six requirements. [08](08-affected-checks.md#would-a-smaller-run-help) needs a verified full-run baseline.

## Outcome

**Use one Fast schedule on CircleCI.** A second schedule fell short of the savings target. Bringing Linux validation along lets one provider report the entire attempt. Merge bottom-up so upper PRs can stay lint-only. [#820](https://github.com/kyleve/Stuff/pull/820) records this decision. The [single required result](#where-does-each-required-check-go) still needs a rehearsal. Live jobs, required checks and test coverage are unchanged.
