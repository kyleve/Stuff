# 11 — Select suites before choosing jobs

- Status: complete
- Depends on: [10](10-region-generators.md)
- Shared context: [Overview](README.md)

## Deliverable

A Reports edit currently asks for the Reports group, CircleCI helper tests and the snapshot shard check because the last two run whenever Tool Tests runs. A contributor should see exactly which checks the change requires and which job will run them. Adding an unrelated site edit should add that site's checks once.

## How it works

Use the existing suite IDs, consumer chains and environment requirements. Classifying an edit as “web” or “tools” loses information about the tests inside each job. Collect required checks for each changed file first. Deduplicate by suite and required environment while retaining every reason. Assign to eligible jobs only after forming the union.

| Illustrative diff | Checks in addition to applicable lint | Assignment after proof |
| --- | --- | --- |
| Reports source alone | Reports and all downstream groups | GitHub Tool Tests |
| Same edit plus a private fourth-site unit test | Same groups plus the site's checks | Tool Tests plus one CircleCI web worker, verified by GitHub |
| Same edits plus a shared selector change | Full validation with the model set required by the trigger | All required workers and verifiers |

The site’s empty contribution to tool groups cannot erase Reports. The helper and shard checks need a reason of their own to run. This phase changes which suites run. Phase 12 preserves those choices while removing redundant ways of expressing them.

## Steps

1. **Separate facts from routing.** Capture the [existing decisions](../../Tools/CI/Sources/ci_changes.py), [predicted suites](../../Tools/CI/Sources/ci_suites.py) and observed children for the examples below. Extend these owners with one result per family of checks. Represent a verified set, including empty, or uncertainty with a reason. Preserve the distinction between full policy, invalid policy, documentation, authenticated reuse and ordinary work. Missing history, a mismatched merge or a global input keeps the existing full fallback.
2. **Combine the whole diff.** Preserve old and new consumers, pinned modes, named TLA+ models, tool group and language pairs, generator checks, workspace projects, named publication cases, host tests, architecture and installer preflights. Use the Linux result only for proven independent work. Resolve SwiftPM, hosted tests and snapshot bundles on the Mac before narrowing them. Keep the two providers' pinned recomputation. Select hosted iOS only on CircleCI and preserve the measured focused route's eligibility. A private tool edit with no web consumer must still provide verified empty web evidence.
3. **Make currently bundled checks selectable.** Trace readers of `.circleci/Tests`, the shard checker and its plan, lint guards, production commands and their fixtures. Require those checks on ownership changes and any unresolved relationship. Prove a Reports-only diff can omit unrelated children. Require an explicit empty result for a language only if it has no tests across all selected groups. Deduplicate the two InstallerKit publication cases across the selected web and tool workers. Derive npm, Bundler, GIS and browser setup from the selected suites.
4. **Share the decision with local execution.** Update [the local runner](../../Tools/Testing/Sources/test_runner.py), [root command](../../test), [routing](../../Tools/CI/Sources/ci_routing.py) and [observations](../../Tools/CI/Sources/ci_observation.py). Plain affected runs use selected groups and workspaces. Preserve explicit bundle, test, model, snapshot and full scopes. Show local prerequisites and hosted-only work separately in text and versioned JSON. For unavailable local prerequisites give a clear failure or explicit setup instruction. Never record a skipped prerequisite as a pass.
5. **Cut over by family.** Compare the old and new assignments on the same fixture diffs first. Explain every removed check by a proven unrelated reader or equivalent execution elsewhere. Block missing or duplicate coverage. Keep coarse worker flags for allocation until [12](12-ci-configuration.md). Today `run_tools` also gates the helper, shard and lint-rule checks. In this phase change the owning steps to consume or recompute their specific suite IDs. Verify them in the runner, and have [Actions evidence](../../Tools/CI/Sources/ci_actions_evidence.py) require the matching verified assignment for reuse. A green wrapper step alone cannot prove a child ran. Update the command help and [selection guide](../../Tools/README.md#testing).

## Acceptance and verification

Run from the root using the [test policy](../../.agents/skills/running-tests/SKILL.md) and [tool contract](../../Tools/AGENTS.md#ci-selection).

| Requirement | Check | Expected result |
| --- | --- | --- |
| R-20, R-09 | Run `./test --explain PATH --json` for Reports, the shard plan, selected tool helpers, web production and tests, generator inputs, models and a native source. Replay the mixed table with `./test --dry-run --base BASE --head HEAD --json` on fixture commits with matching manifests. | All reasons retained. Assignments equal the required union. Only proven omissions shrink. Changing the shard plan still runs its checker. |
| R-20, R-03 | Run `python3 -m Tools.Testing.tool_tests --group Testing --group CI --group Reports` and `python3 -m unittest discover -s .circleci/Tests`. Mutate an old import, drop a model, double-assign publication, substitute a provider and remove an empty result. Try reusing a green wrapper after suppressing a required result. | Both trees contribute. Omissions, duplicates and invalid evidence fail. A classifier outage widens without hiding the error. |
| R-02, R-10 | In fixture checkouts run plain `./test` on an isolated group and a mixed edit. Compare command capture with the preview. Exercise explicit flags with existing command fixtures and check real hosted results for the actual PR diff. | Local work matches its declared scope. One selected web worker at most. Hosted records identify every assigned child in the required environment. |
| R-20, X-03 | Compare `./test --audit-ownership --json` with the pre-change record. Check missing evidence, full, nightly, documentation and verified reuse fixtures. | Reasons for widening remain inspectable. No new unsafe skip. A verified empty set and missing evidence produce different outcomes. |

## Recovery

If required and observed suites disagree, restore the affected family's broad assignment and retain the failing diff. Keep the previous provider interface until every consumer handles empty and full outcomes. Recompute after a retry using fresh evidence.

## User stories and requirements

[US-01, US-03 and US-04](README.md#user-stories) use [R-20](README.md#requirements) to predict work and understand changes. R-02, R-03, R-09 and R-10 govern explanation, fallback and execution.

## Not required and explicitly avoided

[X-01, X-03–06](README.md#not-required-and-explicitly-avoided) apply. No permanent second selector, provider change, audit redesign or new per-suite job.

## Decisions and revisions

On 2026-12-22 the owner approved combining suite requirements before assigning jobs. See the [planning horizon](README.md#planning-horizon) and [shared constraints](README.md#shared-decisions).

The [post-merge selection review](README.md#when-one-site-changes-another) reopened this guarantee. Compare the local checks for one installer source edit with the same edit plus a global input. Every site required by the first edit must survive the second.

## Progress

- [x] Complete the ordered steps and record the [short comparison](README.md#adding-a-project-after-phase-07).
- [x] Verify the original examples and publish.
- [x] Recheck the additional selection cases after #815, review and publish.

## Execution record

Verified the mixed Reports, downstream Ruby reader and InstallerKit unit fixture through plain `./test`. The unrelated broken group stayed out. A Flyover test selected its own Python reader even on its own. The hosted fixtures rejected absent child receipts, a reused wrapper and a missing language. All 85 CircleCI cases passed after the cache regression. The 183-case focused run exposed a stale fixture expectation for an untracked module. Its corrected broad run and 27 focused cases passed, including the isolated group and mixed runs. The ownership audit remained at 164 unowned inputs and no violations.

At `b40f639f6`, the [local command fixture](../../Tools/Testing/Tests/test_test_runner.py) selected only InstallerKit for a source edit. Adding a tool or configuration change selected every registered site once. The mixed run captured Astro and unit commands with test doubles. Browser tests stayed in CI and `--skip-host-tests` suppressed local site checks. See the [shared decision](README.md#when-one-site-changes-another).

## Resume point

Complete on [#814](https://github.com/kyleve/Stuff/pull/814). See the [overview](README.md#planning-checkpoint).

## Outcome

A Reports-only edit now omits CircleCI helpers, snapshot planning and lint-rule tests. It retains Reports and any actual readers. Tool Tests and Lint & Formatting kept their required names. One shared command map and explicit child verification added roughly 90 net production lines, plus about 25 for the [workspace reader fix](https://github.com/kyleve/Stuff/commit/f7505eeee). Review of the old site-only route identified a future external reader case for the allocation cleanup in 12.
