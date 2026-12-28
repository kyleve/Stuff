# 03 — Group tools without losing their callers

- Status: complete
- Depends on: [02 · Web workspaces](02-web-workspaces.md)
- Shared context: [Overview](README.md)

## Summary

Tests far from the tools they cover made it hard to find and run one group’s checks.

1. **Keep each tool group’s tests beside its implementation.** Shared fixtures and cross-cutting checks stay in `Tools/Tests`.
2. **Discover conventional groups through existing commands without adding a CI job per group.**

## Tracing a Reports change

A contributor fixing a CI cost calculation will find the code in `Tools/Reports` and its tests in `Tools/Reports/Tests`. They can run that group locally and ask `./test --explain Tools/Reports/ci_cost_selection.py` which other checks depend on it. CI still runs the existing set of checks during this move. [Phase 05](05-weekly-audit.md#retire-one-rule-at-a-time) decides when that set can shrink.

Move each group's tests beside its implementation. Keep shared fixtures and cross-cutting contract tests in `Tools/Tests`. Teach existing commands, CI and the ownership audit to find the same cases in both layouts during migration. A new conventional group should appear without an extra workflow job or a declaration listing its own tests.

### Why compare individual cases?

The editor can run two installer publication tests by name. Broad CI runs those same cases through discovery. After moving the tests, a stale named import breaks the editor route. A stale discovery root can silently leave a green broad run. Adding another test can even restore the old total.

Compare `InstallerUpdateSiteTests.test_editor_uses_the_feed_directory_on_a_custom_domain` in two separate runs.

| Same publication case | Before | After |
| --- | --- | --- |
| Module | `Tools.Tests.test_installer_update_site` | `Tools.InstallerKit.Tests.test_installer_update_site` |
| Focused editor check | Named once | Named once |
| Broad check | Discovered once | Discovered once |

The two runs must identify the same case. When a single CI attempt needs both routes, discovery already covers the named case. Execute it only once in that environment. Repeat the comparison for `test_published_catalog_command_builds_an_empty_site_before_first_publication`.

## Steps

### 1. Freeze the caller and test inventory

From the repository root at the accepted 02 revision, follow the [tool contract](../../Tools/AGENTS.md), [installer contract](../../Tools/InstallerKit/AGENTS.md) and [test guidance](../../.agents/skills/running-tests/SKILL.md). Read local instructions on both sides of each move. Save the Git revision, `git ls-files -s`, pins, case lists, failures and skips outside the checkout. [Planning counts](README.md#what-will-move) are a cross-check only.

- Flatten Python's `unittest.TestLoader().discover` at `Tools/Tests` and `.circleci/Tests` with `test_*.py`. Record every `case.id()` and module file. Run discovery with the same interpreters as CI. Use the RegionKit environment below for its separate tree.
- Under `mise exec -- ruby` load the workflow's sorted `Tools/Tests/**/*_test.rb` files. Collect each Minitest runnable class, method and source file. Compare this list with actual results, including skips.
- Trace imports, Ruby requires, subprocess paths, commands, fixture reads and sparse checkouts with `git grep`. Include root scripts, package scripts, workflows, skills, automation prompts, generated inputs and tests that copy only part of a checkout. Use the [suite inventory](01-explain-ownership.md#map-suites-to-workers) to record each command, result and consumer before moving it.

### 2. Change discovery before moving the first test

Use one convention for the existing `Tools/Tests` and each immediate `Tools/<group>/Tests`. Enumerate sorted Python `test_*.py` modules and Ruby `**/*_test.rb` files in those roots. Exclude fixtures and vendor trees. Use standard unittest with qualified module names and Minitest with explicit file paths. Keep module imports inert. Check the resolved files against tracked tests and include local new tests. Preserve source paths in the inventory because identically named Ruby classes can appear in separate commands. Detect load failures, duplicate identities, shadowed modules and missing roots with tests. An explicitly requested empty or unknown group must fail.

Expose a shared group selector to local and hosted callers. A proposed local invocation is `python3 -m Tools.Testing.tool_tests --group Reports` once the discovery helper is in place. Run the applicable languages for that group and document full, group and language choices in [Tools](../../Tools/README.md). A local run must work without GitHub variables or any result file. CI wraps the same discovery with `ci_observation` and requires the full attempt identity and output path. Test that missing hosted metadata fails verification instead of silently selecting local behavior.

Keep the ordinary full invocation and named unittest support. Compare case lists by file, class and method, translating only the reviewed moves. Account for new regression cases separately. Test a new group, identical basenames in two groups, a missing import and an all-skipped required suite.

Change [the local runner](../../test), [GitHub steps](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml), [observation](../../Tools/CI/ci_observation.py), [suite catalog](../../Tools/CI/ci_suites.py), expected step results and named imports together. Replace the hardcoded `Tools.Tests.` prefix with actual module identity. Check each invocation against its own expected cases. Keep historical result readers compatible. Update the testing guidance in `.agents/references/environments.md` and the running-tests skill if its commands change. Run the union of both layouts during migration and continue discovering shared tests afterward. Update the current flat-layout rule in `Tools/README.md` in the same change.

### 3. Move one group per verified commit

Paths below are relative to `Tools/`. Move group-only supports with tests. Shared inputs such as `Tests/Fixtures/installer_update_site_snapshots.py` stay put. Update imports, load paths, command contracts, fixture builders, guidance links and the group's callers in the same commit. Use `Tools.repository.repository_root` or `Repository.root` for checkout resources. Check installed and sparse callers before removing an old import.

| Destination | Move with its tests and direct consumers |
| --- | --- |
| `Reports` | Existing implementation. Move `test_ci_cost*.py` and `test_pr_change_counts.py`. Keep `python3 -m Tools.ci_cost` and `./pr-change-counts`. |
| `InstallerKit` | Existing implementation. Group installer, signing, GitHub release and CircleCI distribution tests, including the publication pair. Update the flat test rule and signing guard paths in `Tools/InstallerKit/AGENTS.md`. Keep both deployed and proposed controller checks. |
| `Agents` | `agent_*.rb`, installer, guidance and sync tests. Verify installation into a temporary destination. |
| `Flyover` | `flyover_*.py`, supports, export and workflow tests. Leave the Swift exporter with its family. |
| `Web` | `astro_site.py`, `prototype.py` and web command tests, including `lint_rules.test.mjs`. Update npm and lint inputs. |
| `Environments` and `Icons` | Group device selection, simulator registry, worktree cleanup and IDE tests together. Move `icon_catalog.rb` and tests separately. |
| `Architecture` | Swift layout lint, `SwiftLayoutLint.swift`, direct import checks and `Tests/SwiftImports.swift`. Update compiler and Bumper callers and the named direct-import test in CircleCI's focused job. |
| `TLA` | `tla_*.py` and checker, capture and command tests. Preserve the checker input list and current model root. |
| `Testing` | Test runner and selection, grouped tests, `GroupedTestSuites.swift`, macro package, flaky, profile, snapshot and Xcode result tools. Update shard hydration and inventory. |
| `CI` last | Remaining `ci_*.py` except `ci_cost.py`, `ci_npm_shell.sh`, `ci-validation-jobs.json` and policy tests. Migrate workflow imports and bootstrap together. Update `.circleci/Tests/test_compare_selection.py`, which imports `test_ci_actions_evidence`. |

Leave shared repository helpers, `file_transaction.rb`, `circleci_pipeline.py`, `setup-linux.sh` and genuinely shared tests at their current level. Keep Linear, BacklogMigration, SnapshotTests and product-specific tooling with their owners. Keep the five product-specific tool tests for attribution, region generation and the Where commands at their current paths through 03. [Move them with their families in 04](04-apple-and-specifications.md#product-command-tests). Classify remaining tests by the implementation they exercise. Keep tests spanning independent commands in the common suite and list their consumers.

The [CircleCI setup](../../.circleci/config.yml) sees only `Tools` and `.circleci`. The [skip job](../../.circleci/continue.yml) reads only the policy and decision modules. Update these paths and test the exact minimal checkout with no preloaded modules. Avoid eager package imports. Fix direct script imports in CircleCI helpers, ownership inputs in `ci_declarations`, browser and signing inputs in `ci_changes`, snapshot caches and TLA checker inputs. Preserve old Git paths when reading historical results. Keep scheduled entry points stable until the new code reaches main.

### Give each tool suite a visible owner

Separate Python, Ruby, CircleCI helpers, snapshot inventory and conditional RegionKit discovery into observable steps on their existing workers. Expose the Flyover shell and loader, attribution generator, backup upgrader and macro tests currently reached through the host command. Reuse the local child commands so each still runs once in its intended environment. Passing `--skip-host-tests` alone also suppresses macros.

Infer the group and walk imports and consumers backwards, including tests, literal requires, fixtures, shell callers and shared helpers. Record each reason in text and JSON. Use additive local declarations only for edges the available inputs cannot express. Unsupported dynamic access widens coverage. A Reports edit proposes Reports plus every consumer. Editing the shared installer fixture must still reach the web generator and CircleCI snapshot tests. Compare proposals without trusting new omissions.

Record setup, execution and queue time separately. Compare the portable subset on Linux with the same cases, skips, generated output and failure behavior on macOS where both are available. List Mac-only cases with their prerequisites. Missing parity leaves placement unchanged. Keep all hosted iOS work on CircleCI.

### Which executable edits might narrow later?

Use `Tools/Testing/Tests/test_snapshot_shards.py` as the first candidate after migration. Prove the consumers of an edit retaining mode `100755` at the same path. Replay a separate edit to `Shared/Flyover/Tools/Tests/flyover_test.sh`. Trace the host and web routes through the loader and site unit tests. Contrast the root `test` launcher, `snapshot_shards.py`, npm shell and Linux setup, which have broader responsibilities. Save both Git modes, both paths and actual consumers with the replay cases for 05. The move itself is ineligible.

## Acceptance and verification

Run from the repository root after each affected slice. Finish with all groups together and compare with step 1.

| Requirement | Check | Expected result |
| --- | --- | --- |
| R-06, R-09 | Run old discovery at the baseline, then the new full and per-group invocations, focused publication pair and `python3 -m unittest discover -s .circleci/Tests -p 'test_*.py'`. Remove, repeat and fail one child in fixtures. | The translated case multisets and skip reasons agree. Each required child has a result for that attempt. The three mutations fail verification. |
| R-06 | In a temporary directory set `venv` to a fresh path. Run `mise exec python@3.12 -- python -m venv "$venv"`, `"$venv/bin/python" -m pip install --only-binary=:all: -r Where/RegionKit/Tools/requirements-boundaries.txt` and `mise exec -- "$venv/bin/python" -B -m unittest discover -s Where/RegionKit/Tools -p 'test_*.py'`. | Same converter cases and generated fixtures. Missing GIS dependencies fail setup. |
| R-06, X-02 | Run public command contracts and fake child processes from a different directory containing spaces and Unicode. Cover `flyover`, `signing`, `prototype` and `pr-change-counts` separately. | Same supported help, environment, stdout, stderr, exit status and interruption behavior before device, install or network work. |
| R-01–04 | Compare `./test --audit-ownership --json` and `./test --explain <path> --json` with text and both provider fixtures. Replay Reports, a shared fixture rename, shell change, selector change and executable becoming a link. | No newly missing consumer. Both sides count. Uncertainty remains broad and known violations block. |
| R-09–10, X-05 | Run `./test`, `./snapshot-shards check`, `./tla-check --list`, `./shellcheck`, `mise exec -- npm run lint`, `mise exec -- npm run test:lint` and `mise exec -- ./sync-agents --check`. Replay both sparse checkouts and inspect hosted jobs. | Stable interfaces, named checks, provider boundaries and verified results. |

## Recovery

Stop at the first inventory difference. Compare the recorded files and result IDs with the last verified commit. Revert that group with its callers and proof expectations, rerun discovery and both routes, then retry. Preserve full coverage while evidence is incomplete. Never drop a platform-specific case to make the lists match.

## User stories and requirements

[US-01, US-02 and US-03](README.md#user-stories) map to [R-06, R-09 and R-10](README.md#requirements). R-01 through R-04 protect discovery, diagnosis and validation during the move.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No new command framework, per-group job, worker switch or trusted skip.

## Decisions and revisions

2026-12-22 — The owner chose Tools after Web. [Q-04](README.md#q-04) replaces the tentative flat layout with adjacent group tests. [Q-07](README.md#q-07) requires evidence for downstream tests before 05 can narrow. [Q-02](README.md#q-02) applies to gaps.

## Progress

- [x] Capture cases and callers, then prove discovery in both layouts.
- [x] Migrate each group and verify its public and sparse callers.
- [x] Compare assignments, portability and executable candidates.
- [x] Verify the whole change, review and publish with evidence.

## Execution record

Execution on [#808](https://github.com/kyleve/Stuff/pull/808) follows planning revision `af856041-013f-45b4-9067-2c58c75fd623`. The baseline at `888f8a35b` has 885 Python tool cases, 82 CircleCI cases and 153 Minitest cases. The pre-move inventory includes source paths, method identities, tracked modes and caller references.

Qualified discovery in `8687a7cc2` precedes the group commits from `0e5421bd7` through `1d1e3a34d`. Each group ran with `python3 -m Tools.Testing.tool_tests --group GROUP`. Comparing `--list` after every move preserved all 1,038 original (source file, class, method) identities. The 17 GIS cases passed on Python 3.12. The first baseline run hit a mise shim on a minimal PATH and overlapped fixture edits. Isolated reruns using the OS Python passed all affected cases.

The named installer pair and both discovery guards passed. CircleCI discovery passed 82 cases. A fresh process loaded the sparse setup and the two-file skip checkout and rejected a stale head. The Flyover shell passed including its 15 web units. Snapshot shard validation found the original 85 suites. ShellCheck, lint, all eight lint-rule tests and agent sync passed. No Linux parity was established. Direct imports and Swift layout need Xcode, so keep the original workers.

Review caught a stale Flyover copy glob, standalone script imports, a lint input and a shortcut that could cover excluded fixtures. Corrected each and added regressions. In `887c7b3f3` and `42287325b`, the Reports calculation proposes Reports only. Adding a consumer through an import, Python script argument or directory scan includes its group. Removing a required group fails the projection fixture. Both the shard test and Flyover shell have mode `100755`. Command, policy, mode-transition and incomplete comparisons still widen. The projection is advisory through the [05 gate](05-weekly-audit.md#1-establish-the-coverage-floor).

The grouped tree at `e5ee6b57a` passed [GitHub checks](https://github.com/kyleve/Stuff/actions/runs/51134875440) and [CircleCI iOS verification](https://app.circleci.com/workflow/5df2c99e-6e83-4538-8aff-6efbd947f6b2). Two interruption fixtures failed in a local 905-case repeat during the move. After isolating command fixtures, the full Python rerun passed 971 cases at `d7543379a` and Minitest passed 154 cases with 1,682 assertions. The final [05 review](05-weekly-audit.md#execution-record) added a missing-object regression and rechecked all 1,038 original identities. The combined `python3 -m Tools.Testing.tool_tests` then passed 972 Python and 154 Ruby cases across 15 groups. All 88 additions are accounted for.

## Resume point

No remaining move. Use `python3 -m Tools.Testing.tool_tests --list` on the revision being evaluated. Recheck case identities for any proposed reductions in 05.

## Outcome

[PR #808](https://github.com/kyleve/Stuff/pull/808) groups each tool’s tests with its implementation and keeps shared fixtures in `Tools/Tests`. Required jobs and public root commands are unchanged.
