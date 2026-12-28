# 02 — Compare the Mac selection with full CI

- Status: complete
- Depends on: [01 · Shared decision](01-shared-decision.md)
- Shared context: [Overview](README.md) · [R-01 and R-03 to R-06](README.md#requirements) · [US-01 to US-03](README.md#user-stories)

## Summary

A narrower CI run could appear green while omitting a failing test.

1. **Compare predicted selections with what the full native suite actually ran.** Keep all native tests enabled during the comparison.
2. **Report failures that selection would have missed.** Missing evidence blocks rollout.

## What the comparison would run

For a production edit, a reviewer can see the affected tests, what the full run actually executed and which tests would have been omitted. Keep running the complete native suite during this comparison. Removing the special WhereCore job temporarily increases its cost. The same [#398 change](README.md#discovery-and-evidence) illustrates the transition on the current graph.

| Stage | Proposed iOS work | Executed iOS work |
| --- | --- | --- |
| #799 today | Dedicated WhereCore job | 1 unit bundle, no snapshots |
| Phase 02 | 1 unit bundle, no snapshots | 24 unit and 6 snapshot bundles |
| Phase 03, once approved | 1 unit bundle, no snapshots | 1 unit bundle, no snapshots |

Include omitted failures in the CI comparison summary alongside the full job's result link. A failing test fails the job. A missing comparison with a valid full result blocks rollout and leaves full validation in force.

A model edit should add one independent check to any change set. A model-only PR still avoids native runners. A documentation update can still reuse verified work. The job names that protect main stay stable.

## Steps

### Separate independent checks from native selection

[The classifier](../../Tools/ci_changes.py) currently encodes which product changed and [GitHub](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) repeats negative combinations of flags. A new scope can accidentally make a required check disappear. Keep the existing Linux preflight on both providers and describe the actual work each provider must do.

- Use 01's shared path rules on the complete pinned PR diff and the verified landed range on main. Keep eligibility, previous-run evidence and manual overrides separate. Emit positive decisions for the existing GitHub workers and conditional steps, the sorted model set and whether native work is required. Missing or conflicting outputs run the full jobs. Keep the guidance check before skipping and its failure path through required lint.
- Preserve documented behavior for safe documentation, Subway Mosaic, Mr Review when its runner exists, mixed editor changes, RegionKit tools and installer preflight. Preserve the existing web and host requirements for ordinary native work during comparison. Run [01’s overlap guard](01-shared-decision.md#collect-all-owners) with the existing Mac import checks on every graph or path-policy change. Treat an unverifiable overlap as a failure. An unrecognized input cannot narrow coverage. The sparse [CircleCI setup](../../.circleci/config.yml) reads Git objects for missing paths. It never evaluates Swift or receives the registry of Swift modules.
- Keep `./tla-check` on GitHub Linux with one explicit, safely passed set of affected models, including on mixed PRs. Surface failure or timeout through a required check even if selection fails. Test a timeout of the entire classification job with no outputs. Required lint must still run and fail if it cannot establish that the model obligation was satisfied. Never infer success from an absent failure flag. Use full safe discovery for global or unavailable inputs as specified in 01. Keep the model step's successful identity and exact names available to the verifier. The existing ten-minute classification step limit may be too short for the full catalog. Measure before moving full-catalog work there. Full nightly checks can use a separately timed invocation.
- Remove `where_core_only`, `where-core-ios`, the companion-path exception and the mutually exclusive `tla_only` route across [continuation](../../.circleci/continue.yml), [CI dispatch](../../Tools/ci_circleci.py), GitHub, [job declarations](../../Tools/ci-validation-jobs.json), documentation and tests. Derive native absence from the remaining work. A model list can accompany any selection. Do not remove the underlying WhereCore test registration. Keep direct imports, Swift layout, implicit dependency checks and snapshot inventory checks covered.

**Require an explicit candidate decision.** Today [ci_circleci.py](../../Tools/ci_circleci.py) sends both ordinary native changes and failed classification through `full`. Introduce a distinct `candidate` continuation value only for a successfully classified, nonempty, eligible PR. It runs the same build jobs as `full` in this phase. Keep `full` as the unconditional default. Carry the provider's PR number, base, head and checkout identities through the builder and workers. A Mac preview cannot override a missing or failed preflight.

**Check what GitHub actually runs.** The classifier inspects the branch head, but GitHub checks out a prospective merge. Recheck every selected concern and its files against that checkout before executing. Bind the exact model list to the successful step and checked-out tree. If a base-only rename, deletion or link changes the inputs, prohibit reuse and fail on unsafe or unresolved models. Test a safe head with an unsafe unchanged sibling introduced by the base.

Change producers, consumers, reuse checks and their contract fixtures together. Preserve the existing required job names and the single continuation boundary. Keep publication parameters inherited. Missing history or classifier failure cannot turn into a successful empty selection.

### Compute on the builder

The existing [CircleCI builder](../../.circleci/continue.yml) already has the pinned Xcode and the full source checkout. That is the first place CircleCI can evaluate the same SwiftPM graph as a developer. The continuation has already declared the workers by this point. Track setup and queue costs even when an assignment would be empty.

For ordinary native PRs, bring the event base and head from the pipeline into the builder. Verify the clone's commit matches the head and both objects and their merge base exist. Never substitute a moving `origin/main`. On the checked-out Mac, before compilation, run the existing preview once.

```sh
./test --dry-run --json --base "$CI_BASE_SHA" --head "$CI_HEAD_SHA"
```

Use the pinned head's manifests. A change to graph declarations, a failed parser, an unknown version, a mismatched checkout or a missing object disallows narrowing. Preserve the reason and run the explicit full path from a valid checkout. A wrong checkout must fail before building. Keep credentials, model downloads and simulator operations out of the selector.

Make a small adapter beside [.circleci/test_artifacts.py](../../.circleci/test_artifacts.py) consume that report. It should validate the identities, disjoint inventories and exact partition into selected and skipped names. Require an explanation for each selected name. Persist a versioned selection file beside `ci-test-build/manifest.json` in the builder workspace and publish a readable summary. Include the following fields.

- repository, PR number, event base, merge base, head and tree, mode, policy version, pipeline and builder identity,
- candidate unit bundles, snapshot bundles and suites per shard, models, host checks, reasons and fallback,
- actual requested coverage, explicitly **full** during comparison, and the artifact manifest identity.

Keep names as validated data. Do not interpolate path text into shell commands or expand it as flags. Keep artifact validation of commit, Xcode, SDK, architecture, roots, scheme files and grouped ownership intact. A missing candidate can never select zero tests. For a manual or fallback run attempt the explicit full invocation without a preview. A broken parser shared by the required import, artifact or inventory checks still fails the gate and prohibits reuse.

### Compare before skipping

The existing `./test --everything --build-artifacts` producer, `--all` consumer and all snapshot assignments remain in force. Preserve the shared unit scheme and the inventory gate after unit result export. Continue using [the existing snapshot tool](../../Tools/snapshot_shards.py) for assignment, hydration and verification.

1. Record the candidate's intersection with each existing shard, including intake. Compare the union to every suite in every selected snapshot bundle. An empty intersection is different from a missing assignment. Keep the checked-in shard plan unchanged.
2. Check results **before** trusting [JUnit export](../../.circleci/xcresult_to_junit.py). Today an unreadable result can be dropped and an unknown outcome can look successful. Require strict CI conversion for expected result bundles. Reject unreadable files, unknown outcomes, interrupted or incomplete actions and mismatches between the result summary and parsed cases even when a sibling test passed. Require the artifact's [grouped ownership map](../../Tools/grouped_tests.py) for grouped results. Disable the repository-scanning fallback in this path. Then read the logical JUnit names. Check for every expected bundle with actual non-skipped cases and every assigned snapshot suite. Record missing, duplicate, unexpected, failed and skipped-only results. Treat unreadable or partial test output as missing evidence. Keep existing failures visible.
3. Join the full results to the candidate on the same revision. List any failing tests that would have been omitted, including failures in the host and independent jobs. Report candidate, full, actual and omitted counts separately. Keep elapsed build and test time, queue time and billed usage separate from bundle counts. Exclude failed or incomplete comparisons from the acceptance sample and retain the cause.
4. Store a concise dated record here with the revision pair, graph revision, provider links and assessment. A green full run can show a candidate was a subset. Only explicit consumer fixtures and failure tests show whether particular omissions were justified.

### Protect reuse while the decision changes

Keep [documentation follow-ups](../../Tools/ci_followup.py) and [landed validation](../../Tools/ci_merge_validation.py) as readers of successful work. Share a comparison of expected jobs and steps with [GitHub evidence](../../Tools/ci_actions_evidence.py) and [CircleCI evidence](../../Tools/ci_native_evidence.py). Require actual successful attempts, the authorized skip reasons, named model checks and the correct native workflow. Test missing and contradictory evidence. Treat legacy WhereCore evidence as insufficient for this new policy.

During comparison, only verified full native work or the retained, explicitly verified shortcuts can count. Keep the same-PR and same-base tests for documentation updates, including both branch and prospective merge-tree diffs. A skip on a mixed final head is insufficient proof for main. Retain the full fallback, bounded lookup and existing retry behavior. [Phase 03](03-verified-rollout.md#verify-before-reusing-results) adds proof for selected runs before enabling them.

## Acceptance and verification

From the root, use [Tools validation](../../Tools/AGENTS.md#validation), [CI selection rules](../../Tools/AGENTS.md#ci-selection) and [running tests](../../.agents/skills/running-tests/SKILL.md). Extend public-command and workflow fixtures together. Update [the tooling guide](../../Tools/README.md) and [environment description](../../.agents/references/environments.md) with comparison behavior and how to force full work.

```sh
python3 -m unittest discover -s Tools/Tests -p 'test_ci_*.py'
python3 -m unittest Tools.Tests.test_flyover_workflows Tools.Tests.test_test_selection \
  Tools.Tests.test_direct_imports Tools.Tests.test_grouped_tests Tools.Tests.test_snapshot_inventory
python3 -m unittest discover -s .circleci/Tests -p 'test_*.py'
./snapshot-shards check
mise exec -- npm run lint
git diff --check
```

| Contract | Required result |
| --- | --- |
| R-01, R-04 | Replay [01's examples](01-shared-decision.md#replay-real-changes) on a Mac against identical inputs. Local and builder candidate names and reasons agree. Adding a fixture module changes no CI config. Linux tests run without Swift. |
| R-03, R-04 | Exercise docs, model-only, tests plus models, production, editor, reader, mixed, forced, empty and broken classification through both provider entry points. Check continuation requests, actual job conditions, exact model arguments, failure visibility and publication isolation. Inject a failed preflight followed by a valid Mac preview. Only full execution may result. |
| R-05 | Collect a full hosted comparison including grouped tests and all shards. Show test-only, production, shared helper and fallback candidates against full results. Inject one failing omitted case and one missing report. Both must prevent promotion. Include a mixture of good and unreadable results, an unknown case outcome and a missing grouped map. Require strict export to fail. |
| R-06 | Reject a cancelled attempt followed by a green skip, mismatched bases, missing workers, wrong model names and a late result from an older pipeline. Reuse a verified documentation follow-up and a qualifying landed tree. |

This PR itself changes CI, so its real comparison must widen. On that full build, replay pinned paths and synthetic cases against the same graph and full inventory as separate diagnostics. Label these as replays. Never let replay output drive execution or reuse. The December 22 [rollout decision](03-verified-rollout.md#compare-ordinary-changes-during-rollout) moves ordinary PR comparisons to the first eligible run of each class.

## Recovery

If the adapter fails, keep full coverage and log a failed comparison. Do not hide a broken worker or a failed model. If setup cannot continue, start a fresh pipeline. Never continue twice or substitute a stale workspace. Revert routing and evidence readers together if required checks disappear.

## Boundaries and decisions

[Q-01 and Q-02](README.md#questions-and-resolutions) place graph evaluation on a Mac and require a comparison period. [X-01 to X-04](README.md#exclusions) apply. This phase grants no new authority to skip native tests.

## Progress

- [x] Verify provider routing, Mac output and comparison reports locally.
- [x] Record full-run evidence, review and publish.

## Execution record

December 21, 2026. The real grouped run on `0d62ce1dd` produced 3,314 Xcode cases but only 23 of the 24 declared unit bundles. BroadwayCatalogTests contained an empty type. The [Catalog contract](../../Shared/Broadway/BroadwayCatalog/AGENTS.md) requires an app host with iPhone and iPad destinations. The built host passed the new packaging test in `4e316c975` on iOS 27.2. Every missing assignment still fails. No product, grouping or scheme change is needed.

The [#799 delivery](https://github.com/kyleve/Stuff/pull/799) follows proposal `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac`. `a06f4974b` added strict export. Review reproduced and fixed wrong checkout reuse, missing merge-only models after a global checker change, loss of the logical suite when suite and bundle share a name, and a missing report for an empty intake. The new fixtures also reject stale worker results, missing reports, failed host jobs and failed cases outside the proposed selection.

The Mac adapter reproduced the four pinned [01 replays](01-shared-decision.md#replay-real-changes). Production change #735 kept six unit bundles and all 76 WhereUI snapshot suites across the four workers (29, 21, 22, 4). Each test-only example kept one unit bundle. The real PR diff widens to both schemes and all 13 models. This is local evidence on the current graph. None of the replays drove CI or reuse.

The provider change is `f6d49976a` and the diagnostic is `545cc0fa5`. Local checks passed on December 21. These included 148 CI tests, 42 CircleCI helper tests, the 63 selection, import, ownership and workflow tests and 110 runner, shard, pipeline and artifact tests. The sets overlap. The shard check covered 85 suites. ShellCheck, SwiftFormat lint, npm lint, guidance, plan links and diff checks passed. The earlier [Tool Tests failure](https://github.com/kyleve/Stuff/actions/runs/50891809323/job/157090208975) on `0d62ce1dd` was an older graph constructor missing the new resource argument. `a06f4974b` restored compatibility and the corresponding CircleCI helper test now passes. A local build on that revision bound both schemes and the actual ownership map to the Mac proposal. The hosted comparison follows below.

The isolated `./test --everything` on `0d62ce1dd` passed. Its strict snapshot export found 93 cases in all 85 suites. The full unit rerun from `./test --everything --build-artifacts` and `./test --all --test-artifacts` on `a06f4974b` found 3,315 Xcode cases and all 24 logical bundles. Neither export reported missing, skipped-only, duplicate, failed or unexpected assignments. Against those local results the test-only replays each omitted 23 unit bundles and 85 suites. The production replay omitted 18 bundles and nine suites. The shared TestStore helper selected both WhereUI bundles. These diagnostics use two local builds. They cannot replace one complete hosted attempt.

### Hosted comparison on December 21

[GitHub attempt 1](https://github.com/kyleve/Stuff/actions/runs/50898672865/attempts/1) and [iOS CI](https://app.circleci.com/workflow/5ddcacac-aaf2-4af2-bf9e-03d4f001e996) passed for `b8ce6a3af...994d6e0b2` on [#799](https://github.com/kyleve/Stuff/pull/799). The Mac builder's saved preview exactly matched the local preview on that head. The executable change to `test` required full coverage. The five reports accounted for 24 unit bundles (3,315 cases) and all 85 snapshot suites (93 cases across four workers). No omissions, skipped-only assignments, failures, unexpected or duplicate results. All 13 model concerns passed. Both schedule-only jobs skipped.

The [classifier](https://github.com/kyleve/Stuff/actions/runs/50898672865/job/157113210664) actually checked out `28e4571ca`, merging this head with `7abac31f1`. Reconstructing the merge from the earlier event base initially rejected the run. With the pinned checkout, [the diagnostic](../../Tools/README.md#affected-tests-on-the-mac-builder) verified the parent order, unchanged merge base, identical classification, reconstructed tree `aca7ed682`, job marker and entire attempt. This correction applies only to offline comparison. Reuse still requires exact evidence.

The four historical replays and shared helper matched the full hosted inventory and had no omitted failures. These remain diagnostics. The live run covered changes to CI itself. CircleCI Insights recorded 907 seconds and 8,913 credits for native CI plus 17 seconds and two credits for setup. Builder, unit and snapshot elapsed times were 241, 504 and 571 seconds with observed gaps of 39, 42 and 55 seconds before starting. The workers overlapped. This single full run cannot establish savings.

## Resume point

Continue [03](03-verified-rollout.md#resume-point) with the policy set to comparison.

## Outcome

Full comparison is verified on #799 at `994d6e0b2`. No native filtering was enabled.
