# 05 — Retire duplicated rules and investigate weekly fallbacks

- Status: superseded
- Depends on: [04 · Apple and specifications](04-apple-and-specifications.md) and the [01 evidence contract](01-explain-ownership.md)
- Replaced by: [Full validation on CircleCI](../2026-12-23-repository-boundaries/07a-ci-migration.md#after-the-switch) and the [weekly CI cost audit](../../Tools/README.md#weekly-ci-cost-audit)
- Shared context: [Overview](README.md)

## Summary

**December 28, 2026.** [#819](https://github.com/kyleve/Stuff/pull/819) removed the selector and the nightly run that checked its decisions. The weekly cost audit still measures validation time and spend. The historical procedure below also called for counting skipped tests and explaining why the selector sometimes ran more tests.

Duplicated CI rules can trigger unnecessary work or hide why a small change needed broad coverage.

1. **Run the affected tool and web suites under existing required checks.** Uncertain ownership still calls for broader validation.
2. **Show weekly costs, fallback reasons and missing evidence.**

## Which checks a Reports change should run

A Reports-only PR should run the Reports tests and any tests that consume the changed code, plus applicable lint and safety checks. It should keep the familiar required job names. If the selector cannot prove the boundary, run the broader checks and explain why. For web changes, run the affected sites on CircleCI macOS. Skip the web worker when the changed inputs have no web consumers. The weekly PR should show what ran, how much it cost and where a fix could help.

Use verified suite assignments to remove redundant selection rules. Move web execution to CircleCI macOS behind **Web Checks & Tests**. Use a single web Mac per attempt, including when both Flyover and Mosaic run. Extend the existing [CI cost report](../../CI_COST.md) to distinguish checks that ran less work, intentional full runs, failures and missing evidence. Prepare a separate fix PR for a reproducible cause.

The owner requested immediate adoption on December 22 after reviewing the preparation on #808. The first ordinary PR and changed-main nightly now verify the rollout after it lands. Preserve full coverage when selection is uncertain and block invalid handoffs. The existing weekly audit now uses the merged collector.

## Retire one rule at a time

### 1. Establish the coverage floor

Read the [CI contract](../../.agents/references/environments.md) and [tool rules](../../Tools/AGENTS.md). Refresh the 03 case lists and 04 native inventories from the accepted revision. Link the first ordinary PR and first full changed-main nightly after the 01 implementation lands. Check real attempts, both provider decisions, suite results and setup handoff against [01](01-explain-ownership.md#acceptance-and-verification). If the first PR is skipped, reused or focused, verify that route. It may have no shared builder or `coverage.json`. For a decision relying on ordinary native execution, inspect the first ordinary native PR as well as full nightly coverage. Use these observations to catch regressions and roll fixes forward. Do not manufacture a PR or dispatch a paid full run to satisfy this condition.

Replay the old and proposed paths at the same pinned base, head and merge checkout. Use retained representative diffs, translated to the current layout, plus fixtures for both sides of moves. For each reduction record the old jobs, proposed suites, reason for each omission, passing broader coverage on the same revision and observed cases for every retained consumer. Changes to discovery, inputs or environments invalidate that comparison. Keep a broader route when the evidence is unavailable.

### 2. Map required work to existing jobs

Today's `ci_suites.assignments` can remove duplicate assignments after picking a route. It cannot recover a suite missing from that route. Derive required suites from each input and every reachable consumer first. Combine by suite and required environment. Preserve all reasons, provider eligibility and the [existing proof requirements](01-explain-ownership.md#map-suites-to-workers). Only then project the union onto jobs. Reject missing, duplicate or ineligible assignments before a skip. Keep native graph evaluation on a Mac and all hosted iOS execution on CircleCI.

| Illustrative edit after 04 | Coverage after proof | Why the result might widen |
| --- | --- | --- |
| `Tools/Reports/ci_cost_selection.py` | Reports plus all downstream tests under the existing tool check | A test importing the reader in another group adds that group. A dynamic caller with unknown scope keeps broad coverage. |
| Flyover CSS and a Bumper rule test | Lint, tool consumers, web and Bumper | An iOS consumer adds iOS tests on CircleCI. |
| Installer site input | Web and affected native snapshots | A generated fixture crosses the platform boundary. |
| `Tools/Testing/Tests/test_snapshot_shards.py` | Proven test group and all consumers | Missing mode evidence, a rename or a shared launcher keeps broad coverage. |

Use the [Reports baseline](README.md#what-could-a-reports-edit-avoid) to verify the group and replay the full #806 fixture in `test_ci_workflows` with the new test paths. Lint, guidance, publication conditions and full manual and nightly coverage still apply. For a positive Reports fixture add a real cross-group import, run both groups and demonstrate that removing the consumer's assignment fails. Show that an unrelated test group stays out of a proven Reports-only run. Shared test helpers, unknown imports and changed declarations must be evaluated before any exclusion.

Work in separate verified commits for tool groups, independent mixed changes and each qualifying executable rule. Start at `ci_changes._inputs` and `Decision.outputs`. Update output consistency checks, independent omission checks, `ci_observation.by_step`, actual step evidence, the job catalog, workflows and CircleCI scope together. Check documentation follow-ups and landed-tree reuse against both providers at the actual revisions. Recompute expected groups from the pinned inputs. Reject missing, unknown or malformed group data. If prior results cannot prove the new grouping, run fresh validation.

For executables, carry the old and new path and Git mode through the raw diff, local index and working-tree readers. A single regular-file flag loses this distinction. Require an existing file at the same path with `100755` on both sides and a proven set of consumers. Keep additions, deletions, mode transitions, symlinks, submodules, missing history and shared launchers broad. A hypothetical preview cannot supply missing historical proof.

Remove a superseded branch only after matching the execution and evidence checks. Retain the independent safety checks including `Graph.validate_shortcuts`, audit costs on existing workers and a way to request full validation. Gaps warn and widen. Invalid declarations and unsafe omissions still block after full validation. A worker migration needs the same coverage on its required platforms and measured benefit. Leave unproven Linux candidates on the current workers.

### 3. Run selected web suites on one CircleCI Mac

[The full run on #808](README.md#why-move-the-selected-web-work) took 5m 21s on CircleCI macOS. The owner accepts a longer job when both browser suites run. [Q-06](README.md#q-06) retires the proposed split experiment. Share checkout, installation and verification across the selected sites.

#### Which sites should run?

Today an unrelated WhereCore edit still starts Flyover browsers. The same edit can safely skip all web execution once the selector proves there is no web consumer. A file under Apple code can also be a web fixture. Follow the consumer chain before making that decision.

These are the expected results for isolated changes after 04. A site includes its type check, units and every configured browser project. Retain applicable lint, tools, native and publication checks separately.

| Input | Sites on CircleCI macOS | Coverage to verify |
| --- | --- | --- |
| WhereCore `BuildInfo.swift` with no web consumer, or a Reports-only calculation | None | No web worker or browser run. Retain the owning tests and any dependencies needed for lint or host checks. |
| `Web/Flyover/src/` or its browser tests | Flyover | Run the real shell and atlas loader once. |
| `Web/SubwayMosaic/src/` or its rendering tests | Subway Mosaic | Editor lint, both publication layouts and the production build including rendering references. |
| `Web/InstallerKit/src/pages/apps/index.astro` | InstallerKit | Include the generated HTML and `ToolsSnapshotTests` on the native path. Skip Playwright installation for this site. |
| Flyover and Mosaic together | Both | Union their suites once. Retain native tests for any native consumers. |
| Shared npm lockfile, workspace manifest, shared launcher or uncertain ownership | All | Preserve broader validation, including native work where required. Record the cause. |

Use the workspace roots and scripts from `package.json`, configured Playwright projects and the consumer walk from 03. Extend `ci_suites` and the selection outputs with a versioned list of required suites and environments. Distinguish a verified empty list from a missing list. Explain the path to each consumer and the proposed and effective provider in text and JSON. Discover a new workspace from registration. An unsupported script or project must never silently disappear from full coverage.

Exercise both directions across roots. [Flyover’s catalog test](../../Web/Flyover/tests/catalog.test.ts) reads the shared `manifest-v1.json` under the Apple family after 04. Its [browser server](../../Web/Flyover/tests/browser/server.mjs) uses the Python site builder. [InstallerKit’s test](../../Web/InstallerKit/tests/site-data.test.ts) calls Python and reads shared fixtures. Change each dependency in turn. Add a second consumer and prove it joins the assignment. Recheck both sides of renames and model-only, docs-only and mixed changes.

When Flyover is omitted, skip its host shell and loader too. For a selected Flyover site, run both on the host if assigned there, otherwise on the web worker. Suppress the shell’s nested units only when web CI owns them. Preserve local command behavior. Run the two Mosaic publication cases through tool discovery when selected there, otherwise in web. Remove unnecessary host npm setup only after checking other host consumers.

#### Move execution without changing the required check

Keep the required GitHub **Web Checks & Tests** result. For example, a Flyover stylesheet change can produce **Validation skipped** for iOS. CircleCI still runs Flyover on a Mac. GitHub verifies the web results for that merge tree and attempt. The iOS status and an older green web run cannot satisfy this check.

1. **Select before allocating a web Mac.** In `ci_circleci`, carry web scope through the setup handoff independently of native `validation_scope`. Use pinned Git objects in the sparse checkout. A separate web workflow in [the continuation](../../.circleci/continue.yml) keeps the exact iOS job set intact. Skip the web worker for proven empty or reused work. Keep SwiftPM on an existing Mac. If a reduction requires unavailable graph evidence, retain broad web coverage. A Mac discovering a missing consumer must block success.
2. **Test the right checkout.** For PRs, fetch the prospective merge, verify its base and head parents and record its tree. Require the GitHub merge tree to match. Bind main and manual runs to their exact source and configuration revisions. Resolve any missing input to full coverage on the correct tree before starting work. An unverifiable checkout cannot pass.
3. **Run selected sites in one job.** Reuse `m4-pro-medium` (`m4pro.medium`), repository tool pins and a single `npm ci`. Enforce 30 minutes of wall time for the job, including setup. A silence timeout alone cannot bound a busy test. Budget for queueing separately in the verifier. Install browsers only for selected projects. Explicitly hydrate Mosaic’s Git LFS PNGs and reject pointers before rendering. The existing [fixture](../../Web/SubwayMosaic/tests/browser/renderings.spec.ts) fetches them only on GitHub. When both browser suites are selected, run Flyover then Mosaic on the same Mac. Keep two Playwright workers within each suite, the editor’s `/Stuff/subway-tile/` base, existing references and pixel tolerances. Retain failure images, traces and suite reports.
4. **Prove coverage before switching.** Make `ci_observation`, the npm shell and job catalog understand real CircleCI identities. Check actual child results against independently expected suites. Compare test IDs per project, expected skips, retries, failures and artifacts. Record a versioned result even on failure where possible. The benchmark supplied synthetic GitHub variables to the recorder. Those records cannot validate a PR. Compare focused and full results against the current jobs on the same tree before replacing GitHub execution. Verify the combined provider route on the cutover PR and inspect the first focused results as they become available.

#### What makes the required check pass?

Keep the GitHub job as a Linux verifier. When web work is required, match it to one successful setup and web workflow using the CircleCI bot status and read-only API checks from `ci_native_evidence`. Verify access to the result from an unprivileged PR job before switching. Never expose controller credentials to PR code. Before cutover verify PRs including forks, `NO-CI`, main pushes, manual gates and the changed-main nightly. Preserve intentional skips. If a required route lacks a safe trigger or verifiable result, keep the current workflow in place until resolved.

Bind the result to repository, event, PR and base/head where applicable, checkout tree, policy and config revisions, assigned suites, pipeline, setup job, workflow and worker IDs. Record the consuming GitHub run and attempt. Verify every expected project, worker and result exactly once. Bound polling and artifact reads. A delayed green result from an older attempt cannot override a failed retry. Fail on missing, stale, ambiguous, duplicate, canceled or incomplete proof. Link the jobs and failure artifacts. Do not silently switch runners after a failure.

- On a PR or main push, require one fresh matching CircleCI setup for the triggering event. Pin its pipeline and workflow IDs before reading results. For fresh execution require the same pipeline for native and web evidence. A SHA match alone cannot identify an attempt. If a retry has no unique fresh match, fail and start a new paired validation. Never search back for an older green status.
- For an empty assignment, compare the explicit empty set from the verified setup handoff against the independently computed GitHub expectation. A missing output, skipped job or absent web artifact proves nothing. Widen before dispatch if uncertain. Block a demonstrated omission.
- For reuse, the new setup must reference the earlier validated head and tree, GitHub attempt and CircleCI pipeline with its native and web results. Recompute the assignments and recheck both providers’ original proof, including web even if iOS skipped. Preserve the [documentation and landed-tree rules](01-explain-ownership.md#keep-documentation-reuse-honest). Missing prior evidence requires fresh work.
- For paired manual full gates, pass the fresh CircleCI pipeline ID to the GitHub dispatch and verify the manual trigger, full flag and pinned revision. For the changed-main nightly, extend `ci_nightly_native` to identify the web workflow from its single full CircleCI pipeline. Pass that identity to the GitHub verifier. Require both web and native results for **Nightly coverage**. Avoid a second dispatch or a dependency that waits for the verifier before releasing the pipeline ID. Keep daily audience builds, captures and archives independent.

Update `ci_actions_evidence`, `ci_controls`, `ci_followup`, `ci_merge_validation` and the nightly readers together. Document the new manual gate order, pipeline ID and web result in [the CI guide](../../.agents/references/environments.md#full-build--test-macos-only) and [Tools](../../Tools/README.md). Compare immutable results only. Test reversed completion order, a superseded head and overlapping retries with deterministic fixtures. Reassess protocol verification if implementation introduces shared mutable state or new coordination.

## What counts as avoided work

### 4. Keep identities through collection

Start with [the existing entry point](../../Tools/ci_cost.py) and `Tools/Reports`. Keep five complete Monday–Sunday UTC weeks, the means per PR check and distinct active PR, week-over-week changes, volumes, distribution, biggest drivers, failures, cancellations and time to success. Keep GitHub elapsed time separate. A CircleCI PR pipeline is one check even if it retries. Multiple pipelines for one PR increase the check count.

| Evidence | Where to retain it | Use |
| --- | --- | --- |
| CircleCI workflows | In `ci_cost_circleci` retain pipeline, trigger, revision, PR, workflow and job IDs through `_charges` and `_check`. Join Insights by unique workflow ID. | Charge each setup, native and web workflow attempt once. Keep workflow creation weeks for totals and pipeline start weeks for PR cohorts. Explain boundary differences. |
| CircleCI diagnostics | Read `comparison/setup-decision.json` and `comparison/builder-decision.json` for the actual jobs, including failed attempts. | Setup and continuation have different workflow IDs. Match each to its own workflow, the same pipeline and the recorded setup job when available. |
| Web execution | Match the web workflow and verified results to the setup assignment and the GitHub verifier. | Keep the declared sites, actual suites, worker IDs, credits and elapsed time. Separate empty scope from missing proof. |
| Native execution | Extend `ci_cost_selection._verified` to retain verified `comparison/coverage.json` v3 inventory counts and actual lists. | Match event, setup, revision, provider, environment and all job IDs. Preserve historical scope labels for older records without awarding avoidance. |
| GitHub | Keep run and attempt IDs in `ci_cost_actions`. Use immutable run and job SHAs plus the classifier's PR, base and tree markers from `ci_actions_evidence`. Historical PR associations can disappear or point to a newer head. Read `classification-<attempt>/classification.json`. | Match repository, PR, head, merge checkout, classifier and attempt separately. Show GitHub reasons with elapsed time and links. Never assign a CircleCI charge by matching SHA alone. |

In `ci_cost_circleci` update workflow discovery, `PR_WORKFLOWS`, `_charges`, `_clean`, `_controls`, `_check` and `pr_checks` together. Count setup, iOS and every web attempt once per workflow ID under one PR pipeline. A successful iOS shortcut alone cannot establish time to success. Use the last required completion of the first compatible successful set. Preserve historical two-workflow runs and weeks with no web jobs. Check the expected workflows at that revision before accepting a control. Update [the report definitions](../../CI_COST.md#how-to-read-the-weekly-audit) once with the collector. Explain that a native skip can still incur web charges. Keep subsequent weekly writes inside the marked block.

The GitHub Mac can find an unsafe omission in the prospective merge after Linux classification succeeds. In `ci_actions_ownership` record the preview and any inventory fallback with the existing decision writer. Pass the PR number to the step. Preserve both outcomes in bounded files under a separate attempt-specific artifact, uploaded even after failure when possible. Distinguish a proven violation, unavailable evidence and an unrelated host failure. Keep the existing final failure check independent of diagnostics. If the host was not assigned, expect no Mac result. Missing required diagnostics reduce reporting coverage only.

For version 1 decisions validate the stage, scope, reason and identity against provider data. Bound retrieved bytes, time and pagination. Use exact artifact paths, reject links and ambiguous or oversized members and escape at most five bounded path examples. Fetch just the required records where possible. The current CircleCI helper downloads all artifacts. Cache by immutable job or attempt within one collection. Missing, expired, malformed or stale diagnostics mean unknown evidence. Failed transport or incomplete billing must leave the prior report intact.

### 5. Add weekly evidence to the existing tables

Show these trends with sample sizes and links to representative attempts. No spending threshold.

| Signal | Calculation |
| --- | --- |
| Selection mix | Count full, affected, skipped, focused and unknown once per PR pipeline. Show missing evidence and distinguish intentional full scope from a fault. |
| Fallback rate | Count PR checks with at least one verified fallback divided by all PR checks. Show unknowns separately. Rank recurring stage, cause and path by distinct checks and associated credits. Avoid counting a builder echo of setup as another failure. |
| Native avoidance | For unambiguous successful ordinary full and affected checks, divide summed full inventory minus summed actual coverage by summed full inventory. Report unit bundles and snapshot suites separately with mean executed counts and verified sample size. |
| Web avoidance | Count verified PR checks by number of sites selected and mark full runs. Separate full controls and unknowns. Compare verified executed suite identities with the same revision’s full web inventory. Show excluded samples. Among verified web jobs show how many ran both browser suites and their median elapsed time. Missing evidence stays unknown. |
| Monetary estimate | Compare with the median of existing manual full controls at the same revision, web tree and policy. Both sides need one clean, verified set of expected workflows, including full web on the control and proof of any empty PR selection. Count unmatched checks separately and include losses. |

These illustrative PR checks all appear to run full. Only the second has a recorded fallback.

| What happened | Fallback count | Native avoidance | Action |
| --- | --- | --- | --- |
| Global build input, verified full | 0 | Zero | Keep expected coverage |
| Setup lost comparison data, verified full | 1 | Zero | Investigate the setup record |
| Missing decisions and coverage | Unknown | Unknown | Keep costs, flag the evidence gap |

A nonempty `fallback` string in the verifier is insufficient. Replay [the full run on #808](README.md#why-did-808-run-full) as an expected global input with zero avoidance. Treat `setup_full` in the builder as a reference to setup's reason. Count confirmed widening from unavailable evidence, gaps, unsafe modes or policy violations once per pipeline. Separate required global inputs, declared consumers and explicit full controls. Unknown reason codes remain unknown. Report blocked violations distinctly even when no test ran.

A preview proposing six bundles followed by a verified full run saved zero bundles. A verified empty worker contributes zero executed cases when its full inventory is known. Skips, focused routes without comparable inventories, retries with uncertain coverage, failed checks and previews alone earn no avoidance. Show unavailable for an empty denominator. A missing reason does not erase valid execution proof.

**Illustrative retry.** One pipeline spends 20 credits on setup, 100 on a failed fallback and 80 on a successful retry. Report one PR check, 200 credits, 100 failed credits and one check with a fallback. Preserve both attempts for diagnosis. With conflicting coverage, leave avoidance unknown. Another pipeline for the same PR counts as a second check and the same active PR. Associated spend is the cost of those checks. Only matched controls support a savings estimate.

## When to prepare a fix

### 6. Extend the existing audit after the collector lands

Update the [runbook](../../Tools/README.md#weekly-ci-cost-audit) alongside the collector. Test the prompt offline. Once the collector is on main, verify a read-only preview, save the existing **Weekly CI cost audit** settings and update that automation in place. Preserve Tuesday at 07:00 New York time, its permissions and the single report PR. Read back the saved schedule and instructions.

1. Reconcile the current report PR, published week and any related fixes before writing. Refresh only the marked block. Compare recurring or expensive fallback cases with their recorded tree and current main. Check open PRs, fixes and Linear first.
2. Prepare a fix when replay reproduces the fault, the missing edge or stale rule is understood, a regression fails before the change and every required consumer survives after it. A high charge alone is insufficient. Uncertain cases get evidence and a next investigation in the report.
3. Reuse an existing matching fix PR. Otherwise use a separate clean branch from main and a separate reviewed PR containing the regression, before and after explanations, test results and a link to the audit. Never put selector changes on the report branch. Do not merge, dispatch extra paid controls or let a failed fix suppress a valid report.
4. Inspect the first scheduled report against provider records and both PRs if a fix qualified. Record the links, any missing evidence and follow-up. Preserve this live check across the implementation merge.

## Acceptance and verification

Run from the repository root on each relevant commit. Use the full and named test commands delivered in 03.

| Requirement | Procedure | Expected result |
| --- | --- | --- |
| R-01–04, R-09–10 | Run CI, Testing, Reports and affected consumer suites plus `python3 -m unittest discover -s .circleci/Tests -p 'test_*.py'`. Replay step 2, mixed native edits, invalid declarations, missing outputs, a docs follow-up, merge, manual and changed-main nightly. | Old and new decisions reconcile per consumer. Only proven omissions pass. Missing evidence prevents reuse. No iOS work leaves CircleCI. |
| R-03, R-09 | Run `./test --audit-ownership --json` five times against the post-move baseline, `./test --dry-run --json`, `./test`, `./snapshot-shards check` and workflow fixtures for missing, wrong-attempt, repeated or canceled children. | Record median audit cost, gaps and job links. Required identities and forced full coverage survive. Defective proof cannot pass. |
| R-01, R-03, R-09–10 | Run `./test --explain <path> --json` for [each site and cross-root fixture](#which-sites-should-run). Compare pinned mixed diffs, `ci_suites` and both provider records. Remove a consumer, a browser project or a publication result in turn. | Exact verified union. Unrelated native edits allocate no web Mac. Each omission blocks. Shared and unknown inputs stay broad. |
| R-03, R-09–10, X-05 | Exercise [the verifier](#what-makes-the-required-check-pass) on focused Flyover, Mosaic, installer, mixed, full and empty routes. Check the merge tree, setup and job IDs, failed setup, unprivileged read failure, conflicting empty scopes, missing LFS files, late success, cancellation, retry, reuse and one nightly pipeline. | Same cases, skips, environments and outputs before switching. No synthetic identities, stale success, duplicate host work or changed images. Required check and iOS proof remain intact. |
| R-10, X-05 | Inspect the step 3 workflow and reports for no site, one site, both browser suites and a full run. Fail the second suite in a fixture. | Empty selections and verified reuse allocate no web Mac. Each fresh web attempt uses one CircleCI Mac, one install and every selected suite. Either browser failure blocks success. No split or benchmark trigger. |
| R-04, R-08 | Use offline fixture providers for the retry above, setup failure, intentional full, Linux success with a Mac-only omission, comparison-only full, verified empty worker, missing report, bad ID, stale attempt, duplicate charge, same head with a different merge tree, web-only failure after an iOS skip, web retry, historical and no-web weeks, week boundary, negative savings and failed pagination. | Exact denominators and totals. Unknown evidence stays visible. Incomplete required data leaves the prior file byte-identical. |
| R-08, X-04 | Preview `python3 -m Tools.ci_cost` with authenticated provider CLIs. In a disposable checkout run `python3 -m Tools.ci_cost --write` twice on frozen responses. Compare all workflow IDs and credits with the provider export. | Five complete weeks reconcile, stable repeated output, unchanged unmarked history, no dispatch or guessed GitHub rate. |
| R-08, X-04 | Simulate clear, ambiguous, already-fixed, already-open and failed-fix branches with fake PR writes. Run `mise exec -- npm run lint`, `./shellcheck` and `mise exec -- ./sync-agents --check`. Inspect the draft and verify step 6 on main. | One report, at most one PR per distinct proven fix, no automatic merges. Pending deployment and first live audit remain explicit. |

## Recovery

If a site exclusion loses coverage, restore all sites. If provider verification fails, block the check and restore GitHub web execution with its matching catalog and readers in one revert. Disable the corresponding CircleCI web route at the same time. Keep iOS on CircleCI. For other reductions restore a broader route and revert the affected routing, workflow and proof changes together. Recheck cancellation and reuse before trying again. If collection fails, keep the last valid report. Restore the previous automation settings if its update fails. On retry, reconcile both PRs and the week before editing. Never use a diagnostic to authorize a skip.

## User stories and requirements

[US-01, US-03 and US-04](README.md#user-stories) require [R-01 through R-04 and R-08 through R-10](README.md#requirements). Preserve the group boundaries and native identities verified in 03 and 04.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No second web Mac, split experiment, second scheduler, automatic merge, speculative savings or recurring benchmark.

## Decisions and revisions

2026-12-22 — After reviewing the work through #808, the owner authorized merging and cutting over directly. This changes the timing of live sampling. Missing proof still blocks reuse and a known omission still blocks a passing result.

2026-12-22 — [Q-01](README.md#q-01) authorizes separate reproducible fixes. [Q-02](README.md#q-02) and [Q-03](README.md#q-03) protect coverage and hosted iOS. [Q-07](README.md#q-07) sets the Reports boundary while preserving required checks.

2026-12-22 — [Q-09](README.md#q-09) selects CircleCI macOS and per-site execution in 05. The revised [Q-06](README.md#q-06) cancels the split comparison and keeps both browser suites on the same Mac.

## Progress

- [x] Refresh the inventory, compare tool and web consumers and exercise the proposed worker and verifier offline.
- [x] Record Mac diagnostics and implement the collector. Reconcile billing and rehearse the weekly procedure.
- [x] Review the integrated change and publish the preparation on [#808](https://github.com/kyleve/Stuff/pull/808).
- [x] Connect the selectors, one CircleCI Mac and the required GitHub verifier. Exercise mixed edits, retries, reuse and the nightly controller offline.
- [x] Verify the merged collector, update the existing Tuesday audit and confirm its saved settings.
- [x] Verify the combined provider check on [#809](https://github.com/kyleve/Stuff/pull/809) and reconcile the completed pipeline with the collector.

**Superseded before verification.** The outstanding comparisons covered the first main push after the fix, selected PRs with and without web tests, the next nightly run and the first scheduled report. The [cutover results](#cutover) cover a different sample.

## Execution record

[PR #808](https://github.com/kyleve/Stuff/pull/808) implements the independent work under revision `af856041-013f-45b4-9067-2c58c75fd623`. Phase 01 is on the same open PR. Neither post-merge sample exists yet. No additional paid controls were dispatched.

### What the comparison predicts

`d0ca5821a` projects tool and web work separately from the effective assignments. We replayed `./test --explain PATH` with and without `--json` on 18 paths before and after the moves. All retained the same native bundles, host tests and model concerns. At `8cc5ae32d` discovery found 1,126 tool cases. The Reports calculation proposes the 74 Reports cases, plus any downstream groups. The shared fixture reaches the installer site and native snapshots. The executable shard test stays broad.

These are case counts from the local Playwright reports for projects selected by each policy on the same inputs. They include expected skips. They do not measure actual avoidance or savings.

| Isolated edit | Current browser cases | Proposed browser cases | Proposed sites |
| --- | ---: | ---: | --- |
| WhereCore `BuildInfo.swift` | 204 | 0 | None |
| Apple Flyover `manifest-v1.json` | 204 | 204 | Flyover |
| Flyover `base.css` | 204 | 204 | Flyover |
| Mosaic `renderings.spec.ts` | 160 | 160 | Subway Mosaic |
| Installer `apps/index.astro` | 204 | 0 | InstallerKit |
| `package-lock.json` | 364 | 364 | All three |

Five `./test --audit-ownership --json` runs at `d7543379a` took 1.37 seconds at the median. All found 4,520 files, 181 gaps and zero violations. A repeat after review took 1.36 seconds with the same inventory. Both local and pinned previews for the whole migration retain 30 bundles and 13 concerns. The model root moved. Classification preserves the required full scope.

### What we verified

`34b1143a3` stages a single Mac worker and its attempt verifier. Workspace checks and 141 units passed locally. Playwright passed 199 Flyover cases with five expected skips and 160 Mosaic cases at the production subpath across nine projects. Offline tests reject a missing project, stale or synthetic identities, a failed second browser suite, absent LFS content and ambiguous setup. A read-only public download of the [setup artifact](https://app.circleci.com/workflow/286db10b-b064-425c-922d-67abb6709d9f) for job 8076 matched the pipeline and revision. At that revision the proposed web job had no live trigger.

`2040d3f86` retains the Mac comparison per attempt. `82d5fb8ce` adds weekly reporting and the [remediation procedure](../../Tools/README.md#weekly-procedure). Across the five weeks ending December 20, the authenticated preview and frozen replay reconciled 2,357 CircleCI workflows and 4,052,357 credits. Of these, 1,097 workflows cost 2,628,940 credits across 546 PR checks. The last week averaged $2.80 per check and $8.26 per active PR across 177 checks and 60 PRs. Older records could not establish avoidance. Two writes in an isolated checkout matched byte for byte and preserved unmarked history. Seven simulated outcomes and their retries retained the report and issued at most one separate fix per reproducible cause. No PRs were created by the rehearsal.

The [earlier full sample](README.md#why-did-808-run-full) verifies 24 of 24 unit bundles and 85 of 85 snapshot suites. Review found that missing builders, contradictory counts or empty affected work could inflate avoidance. Regression tests now deny credit for those cases and keep failed and retried charges. Missing evidence remains visible. Other fixes preserve mixed failure reasons, follow Python directory readers and check required groups against the assigned language steps. A failing Git batch read reproduced an aborted pinned preview. `412ac54f0` widens to full validation and discards partial assignments. The 72 focused checks passed. Following the failure through GitHub exposed a second problem. The Mac job could treat full scope as a complete comparison. `434bc30a8` requests the inventory when assignment evidence is missing. The 82 workflow, evidence, nightly and Actions reporting checks passed, including both a clean inventory and a blocking violation.

### Cutover

[#808](https://github.com/kyleve/Stuff/pull/808) merged on December 22 as `9e3c60df3` after the [final GitHub run](https://github.com/kyleve/Stuff/actions/runs/51145397307) and [CircleCI iOS workflow](https://app.circleci.com/workflow/07401ce4-80fd-4576-a8dd-955addfa35e0) passed. The follow-up activates the [reviewed revision](README.md#web-runner-revision) on that base. The worker, catalog and both providers’ evidence readers change together so neither provider can authorize a skip under the previous contract.

Commit `3207c9040` adds the missing reader edges. Commit `163405e54` activates the [cutover](https://github.com/kyleve/Stuff/pull/809). Verification included 82 CircleCI helper tests, 107 workflow, controller and verifier tests, 40 reuse tests and 36 site and ownership checks. The setup and continuation fixtures parse the rendered configuration and exercise its checkout commands. The separate CircleCI CLI validation request returned HTTP 403. The live setup is the remaining provider check.

The Mac preview selected Reports alone for `Tools/Reports/ci_cost_selection.py`. A separate fixture required Reports and its downstream reader and excluded an unrelated group. Neither the report nor WhereCore’s `BuildInfo.swift` selected web execution. Isolated Flyover, Mosaic and InstallerKit edits selected their respective sites. The ownership audit found 181 gaps and no violations.

Review reproduced missed consumers in computed directory reads, shell module launches and documentation read by a site. The first two now add the downstream group. The third prevents reuse of an unrelated earlier run. A generated installer fixture now shares its ownership rule with the Mac. A failed comparison requests the inventory again. Setup checks out the pinned source in one fetch to avoid hundreds of individual blob reads. The verifier also requires one stable iOS workflow in the same pipeline, even if iOS selected an explicit skip. Offline checks include an advanced merge ref with identical content, a missing or replaced workflow, and a skipped unchanged night.

An authenticated, read-only preview on the merged revision reproduced the five complete weeks ending December 20. The latest week still averaged $2.80 per check and $8.26 per active PR. On December 22 the existing **Weekly CI cost audit** was saved and updated in place. Readback confirmed the revised procedure, active status, project, model, permissions and Tuesday 07:00 New York schedule. The report remains separate from any verified fixes. No additional controls were dispatched.

[Cutover PR #809](https://github.com/kyleve/Stuff/pull/809) landed as `749eee226`. The [web worker](https://app.circleci.com/workflow/c9c0f4e2-b69f-4d4b-b733-e11ad85d00bb/job/d15f5dca-e50d-4418-bfa9-456fdbd87159) ran all three sites in 5m 50s. [GitHub verification](https://github.com/kyleve/Stuff/actions/runs/51152813336/job/157977980772) matched all 17 suites to the tested tree. The nine browser projects passed 199 Flyover cases with five expected skips and 160 Mosaic cases. [Native coverage](https://app.circleci.com/workflow/f71304d5-231a-4624-9093-c92106b07b08) confirmed 24 unit bundles, six snapshot bundles and 85 snapshot suites. The collector recognized one full check with 9,847 credits including 1,166 for web and one for setup.

### Main push handoff

The first [main push](https://github.com/kyleve/Stuff/actions/runs/51156819160) after #809 failed before testing. [Setup](https://app.circleci.com/workflow/1ffeae41-38af-4356-aef4-11f4d28e450a) saw `<nil>` in the three absent PR fields. [The builder](https://app.circleci.com/workflow/1708fa9a-b7db-4f30-97c2-c8343f240b36) received empty strings. Both workers correctly rejected the different handoff. The [previous main build](https://app.circleci.com/workflow/9ebf3a6b-0f6f-4c59-9d2d-be4efd2e2f9c) had the same failure. Replaying those field values reproduced it. The fix gives absent PR values one representation on pushes, API runs and schedules. Real PR identities still require exact matches. The 83 CircleCI helper and 138 setup, worker, evidence and workflow tests passed.

## Resume point

No further samples for this policy. [STU-407](https://linear.app/kve/issue/STU-407) tracks the broader ownership and reporting goals. [Phase 08](../2026-12-23-repository-boundaries/08-affected-checks.md) remains an outline for discussion.

## Outcome

[#809](https://github.com/kyleve/Stuff/pull/809) put selected sites on a shared CircleCI Mac and kept verification on GitHub. [#810](https://github.com/kyleve/Stuff/pull/810) fixed the [main push handoff](#main-push-handoff). The [cutover results](#cutover) document the checks completed under that policy. [#820](https://github.com/kyleve/Stuff/pull/820) later moved full validation to CircleCI.
