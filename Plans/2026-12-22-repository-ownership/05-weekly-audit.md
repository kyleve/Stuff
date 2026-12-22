# 05 — Retire duplicated rules and investigate weekly fallbacks

A Reports-only PR should run the Reports tests and any tests that consume the changed code, plus applicable lint and safety checks. It should keep the familiar required job names. If the selector cannot prove the boundary, run the broader checks and explain why. The weekly PR should show how often this happened and where a fix could help.

- Status: ready
- Depends on: [04 · Apple and specifications](04-apple-and-specifications.md) and the [01 evidence contract](01-explain-ownership.md)
- Shared context: [Overview](README.md)

## Deliverable

Use verified suite assignments to remove redundant selection rules. Try one hosted comparison of the combined and split web job. Extend the existing [CI cost report](../../CI_COST.md) to distinguish checks that ran less work, intentional full runs, failures and missing evidence. Prepare a separate fix PR for a reproducible cause.

Prepare comparisons and ship the collector even if the first ordinary PR or changed-main nightly after phase 01 has yet to run. Wait for both before enabling any reduction. Wait for the collector to reach main before changing the weekly automation. Record missing evidence beside each pending decision. Reject proposals that lose coverage.

## Retire one rule at a time

### 1. Establish the coverage floor

Read the [CI contract](../../.agents/references/environments.md) and [tool rules](../../Tools/AGENTS.md). Refresh the 03 case lists and 04 native inventories from the accepted revision. Link the first ordinary PR and first full changed-main nightly after the 01 implementation lands. Check real attempts, both provider decisions, suite results and setup handoff against [01](01-explain-ownership.md#acceptance-and-verification). If the first PR is skipped, reused or focused, verify that route. It may have no shared builder or `coverage.json`. For a decision relying on ordinary native execution, inspect the first ordinary native PR as well as full nightly coverage. Keep each rule until the applicable evidence is available. Do not manufacture a PR or dispatch a paid full run to satisfy this condition.

Replay the old and proposed paths at the same pinned base, head and merge checkout. Use retained representative diffs, translated to the current layout, plus fixtures for both sides of moves. For each reduction record the old jobs, proposed suites, reason for each omission, passing broader coverage on the same revision and observed cases for every retained consumer. Changes to discovery, inputs or environments invalidate that comparison. Keep a broader route when the evidence is unavailable.

### 2. Map required work to existing jobs

Today's `ci_suites.assignments` can remove duplicate assignments after picking a route. It cannot recover a suite missing from that route. Derive required suites from each input and every reachable consumer first. Combine by suite and required environment. Preserve all reasons, provider eligibility and the [existing proof requirements](01-explain-ownership.md#map-suites-to-workers). Only then project the union onto jobs. Reject missing, duplicate or ineligible assignments before a skip. Keep native graph evaluation on a Mac and all hosted iOS execution on CircleCI.

| Illustrative edit after 04 | Coverage after proof | Why the result might widen |
| --- | --- | --- |
| `Tools/Reports/ci_cost_selection.py` | Reports plus all downstream tests under the existing tool check | A test importing the reader in another group adds that group. A dynamic caller with unknown scope keeps broad coverage. |
| Flyover CSS and a Bumper rule test | Lint, tool consumers, web and Bumper | Adding a native consumer also requires CircleCI. |
| Installer site input | Web and affected native snapshots | A generated fixture crosses the platform boundary. |
| `Tools/Testing/Tests/test_snapshot_shards.py` | Proven test group and all consumers | Missing mode evidence, a rename or a shared launcher keeps broad coverage. |

Use the [Reports baseline](README.md#what-could-a-reports-edit-avoid) to verify the group and replay the full #806 fixture in `test_ci_workflows` with the new test paths. Lint, guidance, publication conditions and full manual and nightly coverage still apply. For a positive Reports fixture add a real cross-group import, run both groups and demonstrate that removing the consumer's assignment fails. Show that an unrelated test group stays out of a proven Reports-only run. Shared test helpers, unknown imports and changed declarations must be evaluated before any exclusion.

Work in separate verified commits for tool groups, independent mixed changes and each qualifying executable rule. Start at `ci_changes._inputs` and `Decision.outputs`. Update output consistency checks, independent omission checks, `ci_observation.by_step`, actual step evidence, the job catalog, workflows and CircleCI scope together. Check documentation follow-ups and landed-tree reuse against both providers at the actual revisions. Recompute expected groups from the pinned inputs. Reject missing, unknown or malformed group data. If prior results cannot prove the new grouping, run fresh validation.

For executables, carry the old and new path and Git mode through the raw diff, local index and working-tree readers. A single regular-file flag loses this distinction. Require an existing file at the same path with `100755` on both sides and a proven set of consumers. Keep additions, deletions, mode transitions, symlinks, submodules, missing history and shared launchers broad. A hypothetical preview cannot supply missing historical proof.

Remove a superseded branch only after matching the execution and evidence checks. Retain the independent safety checks including `Graph.validate_shortcuts`, audit costs on existing workers and a way to request full validation. Gaps warn and widen. Invalid declarations and unsafe omissions still block after full validation. A worker migration needs the same coverage on its required platforms and measured benefit. Leave unproven Linux candidates on the current workers.

### 3. Try the web split once

On [the #807 retry](02-web-workspaces.md#browser-cost-on-807), the combined job finished 13 seconds before its timeout. A projection saved 3m53s of web elapsed time at a cost of 1m41s of extra Mac time. A longer queue could erase the gain. [Q-06](README.md#q-06) authorizes one actual matched comparison during execution.

Use a temporary read-only workflow limited to one marked push on a non-main branch before opening its PR. If the implementation PR is already open, point a temporary benchmark ref with no PR at that exact commit. Check the current triggers first. Keep the ordinary manual full gate, publication, secrets and iOS out of the benchmark. Restrict the trial to its first run attempt.

At that same SHA, run the grouped arm first. Once it finishes or times out, run both split jobs together unless canceled. Match Mac labels, pins, cache state, timeouts and broad web inputs. Isolate concurrency and output paths. Record any contention. No repeat to improve a result.

| Arm | Hosted Mac work | Measure |
| --- | --- | --- |
| Current | One worker executes the combined sequence | Queue through final verification and total occupied runner time |
| Proposed | One worker for checks, units and Flyover, another for Subway Mosaic build and browsers | Last completion including both queues and verification, plus summed runner time |

Keep actual loader and shell coverage consistent with the selected host route. Preserve additional workspace scripts, the editor Pages base `/Stuff/subway-tile/`, `--workers=2` and browser installation. Compare actual case IDs per project, skips, retries, failures, diagnostics and child results. Compare queue, repeated setup, run and cleanup, slowest worker's timeout margin and estimated effect on the whole PR using the same other job durations. Record runner availability and distinguish a measured web result from an estimated PR finish.

Prefer a split only for equivalent coverage with a clear gain such as several minutes saved on the critical path or several minutes of restored timeout margin for a small increase comparable to the projection. A single comparison cannot establish long-term reliability. Keep the combined job for marginal, incomplete or conflicting results. Record both links, measurements, limitations and the decision. That completes the experiment even if inconclusive. Remove the temporary trigger, benchmark jobs and any temporary ref before final publication.

If adopted, preserve `Web Checks & Tests` as the required result. Verify each expected child and its attempt before passing or reusing it. Test cancellation, one failed or absent arm, a retry, focused editor coverage and the no-web route. Update the completion and reuse readers with the workflow. The experiment never counts as validation or a recurring weekly control.

## What counts as avoided work

### 4. Keep identities through collection

Start with [the existing entry point](../../Tools/ci_cost.py) and `Tools/Reports`. Keep five complete Monday–Sunday UTC weeks, the means per PR check and distinct active PR, week-over-week changes, volumes, distribution, biggest drivers, failures, cancellations and time to success. Keep GitHub elapsed time separate. A CircleCI PR pipeline is one check even if it retries. Multiple pipelines for one PR increase the check count.

| Evidence | Where to retain it | Use |
| --- | --- | --- |
| CircleCI workflows | In `ci_cost_circleci` retain pipeline, trigger, revision, PR, workflow and job IDs through `_charges` and `_check`. Join Insights by unique workflow ID. | Charge every setup, native workflow and retry once. Keep workflow creation weeks for totals and pipeline start weeks for PR cohorts. Explain boundary differences. |
| CircleCI diagnostics | Read `comparison/setup-decision.json` and `comparison/builder-decision.json` for the actual jobs, including failed attempts. | Setup and continuation have different workflow IDs. Match each to its own workflow, the same pipeline and the recorded setup job when available. |
| Native execution | Extend `ci_cost_selection._verified` to retain verified `comparison/coverage.json` v3 inventory counts and actual lists. | Match event, setup, revision, provider, environment and all job IDs. Preserve historical scope labels for older records without awarding avoidance. |
| GitHub | Keep run and attempt IDs in `ci_cost_actions`. Use immutable run and job SHAs plus the classifier's PR, base and tree markers from `ci_actions_evidence`. Historical PR associations can disappear or point to a newer head. Read `classification-<attempt>/classification.json`. | Match repository, PR, head, merge checkout, classifier and attempt separately. Show GitHub reasons with elapsed time and links. Never assign a CircleCI charge by matching SHA alone. |

The GitHub Mac can find an unsafe omission in the prospective merge after Linux classification succeeds. In `ci_actions_ownership` record the preview and any inventory fallback with the existing decision writer. Pass the PR number to the step. Preserve both outcomes in bounded files under a separate attempt-specific artifact, uploaded even after failure when possible. Distinguish a proven violation, unavailable evidence and an unrelated host failure. Keep the existing final failure check independent of diagnostics. If the host was not assigned, expect no Mac result. Missing required diagnostics reduce reporting coverage only.

For version 1 decisions validate the stage, scope, reason and identity against provider data. Bound retrieved bytes, time and pagination. Use exact artifact paths, reject links and ambiguous or oversized members and escape at most five bounded path examples. Fetch just the required records where possible. The current CircleCI helper downloads all artifacts. Cache by immutable job or attempt within one collection. Missing, expired, malformed or stale diagnostics mean unknown evidence. Failed transport or incomplete billing must leave the prior report intact.

### 5. Add weekly evidence to the existing tables

Show these trends with sample sizes and links to representative attempts. No spending threshold.

| Signal | Calculation |
| --- | --- |
| Selection mix | Count full, affected, skipped, focused and unknown once per PR pipeline. Show missing evidence and distinguish intentional full scope from a fault. |
| Fallback rate | Count PR checks with at least one verified fallback divided by all PR checks. Show unknowns separately. Rank recurring stage, cause and path by distinct checks and associated credits. Avoid counting a builder echo of setup as another failure. |
| Native avoidance | For unambiguous successful ordinary full and affected checks, divide summed full inventory minus summed actual coverage by summed full inventory. Report unit bundles and snapshot suites separately with mean executed counts and verified sample size. |
| Monetary estimate | Retain the median of existing successful manual full controls at the same revision. Require one successful setup and one successful iOS workflow on each side. Report matched differences including losses and unmatched counts. |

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
| R-10, X-05 | Evaluate step 3 once. Inspect grouped and split results and verify cleanup in the diff. | Evidence supports adopting or retaining the grouping. No ongoing experiment or new per-module job. |
| R-04, R-08 | Use offline fixture providers for the retry above, setup failure, intentional full, Linux success with a Mac-only omission, comparison-only full, verified empty worker, missing report, bad ID, stale attempt, duplicate charge, week boundary, negative savings and failed pagination. | Exact denominators and totals. Unknown evidence stays visible. Incomplete required data leaves the prior file byte-identical. |
| R-08, X-04 | Preview `python3 -m Tools.ci_cost` with authenticated provider CLIs. In a disposable checkout run `python3 -m Tools.ci_cost --write` twice on frozen responses. Compare all workflow IDs and credits with the provider export. | Five complete weeks reconcile, stable repeated output, unchanged unmarked history, no dispatch or guessed GitHub rate. |
| R-08, X-04 | Simulate clear, ambiguous, already-fixed, already-open and failed-fix branches with fake PR writes. Run `mise exec -- npm run lint`, `./shellcheck` and `mise exec -- ./sync-agents --check`. Inspect the draft and verify step 6 on main. | One report, at most one PR per distinct proven fix, no automatic merges. Pending deployment and first live audit remain explicit. |

## Recovery

Restore a broader route and revert the affected routing, workflow and proof changes together. Recheck cancellation and reuse before trying again. If collection fails, keep the last valid report. Restore the previous automation settings if its update fails. On retry, reconcile both PRs and the week before editing. Never use a diagnostic to authorize a skip.

## User stories and requirements

[US-01, US-03 and US-04](README.md#user-stories) require [R-01 through R-04 and R-08 through R-10](README.md#requirements). Preserve the group boundaries and native identities verified in 03 and 04.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No second scheduler, automatic merge, speculative savings or recurring benchmark.

## Decisions and revisions

2026-12-22 — [Q-01](README.md#q-01) authorizes separate reproducible fixes. [Q-02](README.md#q-02) and [Q-03](README.md#q-03) protect coverage and hosted iOS. [Q-06](README.md#q-06) permits one comparison and modest overhead for a meaningful gain. [Q-07](README.md#q-07) sets the Reports boundary while preserving required checks.

## Progress

- [ ] Reconcile live comparisons, current inventories and evidence for each rule.
- [ ] Apply verified reductions and record the single web comparison and decision.
- [ ] Implement and reconcile weekly reporting. Exercise the remediation branches.
- [ ] Review and publish with evidence. Update the existing automation after merge and verify the first live report.

## Execution record

No implementation, hosted comparison or automation change yet. Record separate outcomes for each rule, experiment, collector and live follow-up.

## Resume point

After authorization and acceptance of 04, inspect the post-merge evidence in step 1. Work on collection independently if a live comparison is missing.

## Outcome

Pending implementation.
