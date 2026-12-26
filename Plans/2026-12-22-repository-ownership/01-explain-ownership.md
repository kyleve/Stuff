# 01 — Explain and audit ownership before narrowing CI

- Status: complete
- Depends on: None. Start with the landed selector. [The pending path table in #807](https://github.com/kyleve/Stuff/pull/807) may change which routes are already safe to skip. Recheck its status before editing.
- Shared context: [Overview](README.md)

## Summary

An unexpected full test run gives contributors little help finding which changed file triggered it.

1. **Explain the path from a changed file to its consumers in text and JSON.**
2. **Audit missing ownership before reducing coverage.** This phase can add checks but cannot introduce new skips.

## Why a website change can select an iOS test

A developer changes the installer website and sees an iOS snapshot bundle in the preview. They need to know that the site builds the HTML captured by the bundle. An unexplained “full” result sends them searching through workflows. Give them the cause, the consumer chain and the same answer in JSON.

## How it works

| Stage | Existing owner | Proposed responsibility |
| --- | --- | --- |
| 1. Classify | Linux on GitHub and CircleCI | Keep only established skips with complete evidence. Send possible iOS work to CircleCI. |
| 2. Resolve native work | CircleCI Mac builder and local `./test` | Explain consumers with SwiftPM and Tuist. Widen on uncertainty and flag omissions. |
| 3. Verify execution | CircleCI verifier and GitHub job checks | Compare assignments with what ran. Keep failure reports separate from proof. |

### When a declaration is justified

Use source and resource roots, test hosts and reverse dependencies from [the Mac graph](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py). Read the [npm workspace list](../../package.json), existing test discovery patterns, registered artwork, model manifests and established build inputs before looking for overrides. A new workspace can be recognized as web code without proving that it is safe to skip iOS. Keep broad coverage until the consumers are known.

Take the installer case. If the fixture builder already exposes a machine-readable site input, use it. Otherwise the site can supply the missing relationship in a regular, non-executable `.ciconfig`. This illustrative JSON names an existing consumer.

```json
{"version": 1, "alsoTests": ["ToolsSnapshotTests"]}
```

A declaration covers its directory and descendants. Merge ancestor contributions by union with inferred obligations and deduplicate. Start with a bounded vocabulary of registered consumers and check types. Reject unknown keys, versions, consumers, malformed data, duplicate keys and nonregular files. Never evaluate commands or accept arbitrary paths, worker names, negation or skip directives. Explain redundant declarations so they can be removed. Avoid creating a file when inference already covers it.

### Which findings stop a PR

| Condition | Validation | Required result |
| --- | --- | --- |
| A changed path has no complete owner | Full, with the path and reason | Warn. The gap alone can pass. |
| A declaration is invalid or a planned skip drops a proven consumer | Discard the skip and request full work | Block with the offending input and expected consumer even if tests pass |
| Evidence or the comparison is unavailable | Full, record the failing stage | Preserve existing required-check failures, including unverifiable model obligations |
| A policy, manifest affecting ownership or declaration changes | Full comparison against the new graph | Pass only after required validation and safety checks |
| The operator requested full or the scheduled control runs | Keep intentional full scope | Do not count this as a fault |

Check the proposed assignment before combining it with the current coverage floor. A demonstrated omission blocks even in comparison mode. Compare obligations across providers and jobs. Multiple legitimate owners add work and do not imply a conflict.

Consider the same edit to an installer style in three illustrative situations.

- With no known relationship to a test, run the full suite and warn that the style has no owner.
- With a proven fixture dependency but no assignment for `ToolsSnapshotTests`, reject the proposal and run full. The missing assignment must be fixed before merge.
- With the bundle assigned on CircleCI and web checks on GitHub, both obligations are covered. GitHub need not repeat the snapshot.

## Steps

### 1. Establish the reference decisions

Read [Tools rules](../../Tools/AGENTS.md), [targets](../../.agents/references/targets.md), [CI](../../.agents/references/environments.md) and [running tests](../../.agents/skills/running-tests/SKILL.md). Record the actual main SHA, where reports live and whether #807 has landed. Preserve its table as a comparison source if present. If still pending, test its additional routes against the reviewed commit separately and reconcile before adopting them.

Extend the existing Git fixtures with a conventional new native module, test-only and production changes, both installer icons, website inputs, tooling, shared test fixtures, model-only, documentation, mixed changes, a host-only consumer and the snapshot plan. Capture baseline worker flags, models, host checks, bundles, suites and reuse eligibility. Use the same revisions, inventory and event for each comparison.

### Map suites to workers

A successful “Host-side regression tests” step currently wraps several checks behind `./test --skip-architecture PeriscopeMacrosTests`. For example, [the wrapper](../../test) skips the Flyover command if its script is missing. The [GitHub evidence reader](../../Tools/CI/Sources/ci_actions_evidence.py) can see a passing host step even though the command never ran.

1. Enumerate the commands in [GitHub Actions](../../.github/workflows/ci.yml), [CircleCI setup](../../.circleci/config.yml) and [continuation](../../.circleci/continue.yml). Follow wrappers and script calls. Record each command’s triggers, required toolchain, fixtures and setup dependencies. Cover lint, TLA+, tool discovery, web checks, architecture, host checks and native assignments. Identify orchestration, installation, publication and verification steps separately.
2. Derive a stable suite identity from its existing test target, workspace script, named model or discovery root. Expand wildcard workspace calls and discovery to the same identities as direct calls. For example, match a named Subway Mosaic publication case to that same Python test inside discovery. For commands with no discoverable identity, give the check one stable name at its existing owner. Reuse [the validation job catalog](../../Tools/CI/ci-validation-jobs.json) for provider and step names. Keep commands in trusted repository code. Never copy job names or executable commands into `.ciconfig`.
3. For each event, union required suites and retain all input reasons. Expand each suite into its required environments, including each configured Playwright project. Two viewports can use the same browser engine. Propose one assignment for each suite and environment per attempt. Distinct shards must partition their suites. Model intentional repetitions explicitly, including their purpose, and identify retries by attempt. Never accept another attempt’s partial output to fill a gap.
4. Compare expected work with the actual workflow conditions, invoked commands and reported coverage. Preserve a separate view of observed execution, including skipped, failed and unverified checks. Report existing repeats without failing or removing them in 01. Block a new unsafe omission or ineligible provider. Reject an unexplained duplicate in a proposed assignment before enabling it.

For a step that wraps multiple suites, have the existing runner report each child’s identity and result. Bind them to the job, attempt and checkout. Compare them with the effective assignment in a required verification step before the job can pass. Teach the catalog and evidence reader to require that step for reuse. A missing child, failed child or stale result must fail verification even when the wrapper exits successfully. Count every invocation so a repeat stays visible.

For example, an edit to Flyover’s web styles plus a Bumper rule test should propose both sets of checks without an iOS job when neither input has a native consumer. In 01 keep running any broader work required by the current classifier. In [05](05-weekly-audit.md), allow the narrower result only after verifying every omission. Adding an iOS test to the same diff must always include CircleCI.

| Illustrative check | Required execution | Where to look for proof |
| --- | --- | --- |
| Flyover workspace unit tests | Node, once even if the shell regression is needed | Selected GitHub step and workspace test result |
| `PeriscopeMacrosTests` | macOS host | GitHub host result |
| `WhereCoreTests` | CircleCI iOS simulator | Build manifest, unit report and verifier |
| `ToolsSnapshotTests` | CircleCI iOS simulator and fixture inputs | Assigned snapshot suites and all shard reports |

Include the suite key, command identity, required environment, provider, job and step or shard in the explanation. Show proposed and effective assignments separately while the old coverage floor applies. For dynamic assignments identify the resolving worker until it has selected the shard. A local preview cannot claim a hosted result.

### The iOS provider is mandatory

Route hosted iOS builds, simulator inventory, unit tests, UI tests and snapshots exclusively through [CircleCI](../../.circleci/continue.yml). Preserve the shared builder, unit worker, four snapshot workers including intake, explicit empty reports and Linux verifier. Keep focused Mr Review validation on its own CircleCI route. The GitHub nightly job requests and verifies CircleCI’s full run. Keep captures, audience builds and archives on their existing CircleCI paths with their separate gates.

Validate the provider **and** the pinned Xcode and applicable simulator runtime. Unavailable or mismatched infrastructure leaves iOS coverage unverified. Block success and retry on CircleCI. A GitHub Mac, host result, diagnostic or earlier attempt cannot supply a missing result for the current run. This applies equally to ordinary, mixed, focused, manual, nightly and fallback runs. Keep [verified reuse](#keep-documentation-reuse-honest) separate. It can excuse a new run only under the existing rules and must identify the original proof.

GitHub can run host Swift checks, conditional Mac Catalyst builds and the [unsigned installer preflight](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/signing_preflight.rb). That preflight queries schemes and iOS build settings. Check the operation and destination, since an SDK reference alone is not a build. GitHub’s assignment audit is read-only. It never compiles an iOS target or launches a simulator.

### 2. Resolve once and explain the result

Share path facts through [ci_paths.py](../../Tools/CI/Sources/ci_paths.py). Keep event and worker decisions in [ci_changes.py](../../Tools/CI/Sources/ci_changes.py) and native dependencies on macOS. Compute a single set of reasons with each consumer’s source, relevant edges and fallback category. Reuse that result for execution and display.

Extend [test](../../test) and [test_runner.py](../../Tools/Testing/Sources/test_runner.py). Document these proposed preview forms, the audit, exit codes and JSON examples in `./test --help` and the [tooling guide](../../Tools/README.md#testing). Run from the repository root.

```sh
./test --explain Web/InstallerKit/src/data.ts
./test --explain Web/InstallerKit/src/data.ts --json
./test --dry-run --json --base origin/main
```

The first two are read-only, single-path questions against the current checkout. Label them hypothetical. Reject escaping paths and incompatible execution or revision options. The third explains the actual diff, retaining staged, unstaged and untracked handling. With `--head` the diff is pinned but the [graph](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py) reads the current checkout’s manifests. Label both sources. If those inputs differ from the requested head, widen and require a matching checkout before using the result as proof.

Keep the version 2 top-level contract consumed by [CircleCI](../../.circleci/selection.py). Add an independently versioned explanation object keyed by path with owners, provenance, consumer chains, included checks and reason codes. Keep the selected and skipped inventories, base and head identity, and explain decisions made for the whole diff once. Stable ordering and one JSON document on stdout let tools compare runs. Send diagnostics to stderr.

For the example, both views should show site source → generated HTML → `ToolsSnapshotTests` plus the applicable web checks. Distinguish predicted checks from verified execution. An unknown input must name the gap and explain full coverage. Neither preview starts validation.

### 3. Protect shortcuts on both providers

Read old paths and declarations from the merge base and new ones from the pinned head, including deletions, copies into a different owner and both Git modes. Check the actual GitHub checkout for divergent policy or inputs. Local edits include working tree and index changes. A move must retain both obligations or widen. Never infer absence from [CircleCI’s sparse checkout](../../.circleci/config.yml). Batch Git tree and blob reads, restrict them to relevant regular inputs and widen on missing history or objects.

Before any skip, both Linux classifiers must account for applicable declarations, inherited policy and established roots. A possible native consumer sends the PR to the Mac. New or changed declarations, graph roots and selection policy force the full path. Compare native ownership with shortcut roots using `Graph.validate_shortcuts` on the Mac, including future files beneath globs. Only an existing validated route may bypass that builder. Recheck guidance, models, prospective merges, manual controls and nightly behavior. Reuse still requires the existing independent provider proofs on the exact revisions. Any unreadable or changed proof falls back.

### Keep documentation reuse honest

Resolve applicable declarations before classifying Markdown, including in the local preview. Keep top-level `Plans/` inert under the [tools contract](../../Tools/AGENTS.md). Never load a declaration from it or treat a plan artifact as a build input. A configuration change anywhere else must not take the documentation shortcut.

The `docs_only` callback in [ci_changes.py](../../Tools/CI/Sources/ci_changes.py) receives both revisions but passes only their diff to the classifier. Pass both identities through to the resolver so [follow-up reuse](../../Tools/CI/Sources/ci_followup.py) checks inherited consumers for each pair of branch commits **and** each pair of prospective merge trees. Reclassify the whole [landed range](../../Tools/CI/Sources/ci_merge_validation.py) with the same resolver. Decline reuse on uncertainty. In `Tools.Tests.test_ci_followup` add a passing mixed PR followed only by a Markdown edit in a directory whose `.ciconfig` names `ToolsSnapshotTests`. The earlier pass cannot cover it. Also test a rename on main that moves the Markdown into that directory only in the prospective merge, an unrelated guide that still qualifies and inert example files in `Plans/`.

### Where a blocking finding survives a full run

Today a failed Mac preview can become an ordinary full run. A shortcut assertion can also stop the builder before tests run. Preserve a proven policy violation independently of the decision to widen. Keep it in the required job result or validated handoff, never only in best-effort reporting data.

- **Linux** rejects malformed declarations and demonstrably missing independent work before any skip or reuse. Fail GitHub’s classifier verification so [required lint and the fallback workers](../../.github/workflows/ci.yml) run. Preserve the cheap documentation route when proven safe.
- **CircleCI setup** currently passes only `validation_scope` to [continuation](../../.circleci/continue.yml). A full scope bypasses the Mac preview, so a violation discovered only on Linux could disappear. Request full validation and pass the policy result separately through continuation. Bind it to the pipeline, event and checkout. Require the builder to validate and carry it forward even without a preview. Reject a missing or mismatched handoff. An unavailable comparison requests full without inventing a policy violation.
- **On GitHub’s existing Mac job**, check native roots against shortcuts on ownership changes and check the proposed assignment when native work is in scope. Fetch the necessary pinned revisions for that comparison. Respect the distinction between the head and GitHub’s prospective merge. Preserve a blocking result through the other host steps, then fail the required job. A Linux-only shortcut cannot depend on a later Mac check that it would skip.
- **On CircleCI’s Mac builder**, separate verified violations from ordinary preview errors in `preview` and `prepare`. For a violation from either setup or the Mac with a valid inventory, select full, bind the blocking result to the existing versioned selection record and validate it in the workers and verifier. After checking the full reports, `verify-coverage` must fail on the violation without publishing reusable success. Reject a missing or inconsistent required result. If the full inventory itself is invalid, fail immediately rather than claim coverage. Update both providers’ evidence readers and workflow fixtures with the new checks.

Do not start another Mac job for the audit. The providers can discover different failures on their own checkouts. Each must widen where possible and block on its own demonstrated violation. Neither may depend on the other finishing first.

### 4. Audit once and record early failures

Add `./test --audit-ownership --json` as a read-only operation over the tracked tree. Enumerate names and modes once, build the graph once and emit per-path findings, all consumers, intentional global inputs, redundant declarations and timing by stage. Include a readable form. Distinguish existing gaps in unrelated paths from affected inputs. Only affected uncertainty widens a diff. A newly discovered unsafe shortcut blocks and must be disabled before reuse.

Run cheap changed-path checks before skipping, and the full inventory on existing Mac builds for ownership changes and changed-main nightlies. Report findings even without a prior baseline. Compare five same-tree runs with [the measured baseline](README.md#how-expensive-is-an-ownership-check). Count Git and SwiftPM invocations. If the scan launches per-file processes or adds a runner, fix the design before enabling it.

Write a small versioned decision record in [GitHub classification](../../.github/workflows/ci.yml), [CircleCI setup](../../Tools/CI/Sources/ci_circleci.py) and [the builder](../../.circleci/selection.py) before expensive work. Preserve it with provider artifact steps that run on failure where possible. Record provider, repository, PR, base/head and checkout, pipeline or run, attempt/workflow, job, policy revision, stage, requested scope, stable reason and bounded repo-relative examples. Distinguish intentional full, global inputs, unsafe modes, unowned paths, invalid policy and unavailable evidence. Escape examples. Exclude raw exceptions, credentials and source contents.

Carry the decision reference and full inventory counts through [verified coverage](../../.circleci/verify_coverage.py). Capture actual units, snapshot bundles and suites separately, including explicit empty assignments. Keep diagnostics outside authorization and execution proof. A killed process can leave no record. Preserve that case as unknown. Retain fixtures for a verified selection, a failed setup, a retry and a missing artifact for [05](05-weekly-audit.md).

## Acceptance and verification

Run from the repository root. Add direct policy tests and public command fixtures to the indicated suites. Verify tests fail when a declared edge is deliberately dropped.

| Requirement | Procedure | Evidence |
| --- | --- | --- |
| R-01, R-02 | Run the three previews above and `python3 -m unittest Tools.Tests.test_test_selection Tools.Tests.test_selection_ownership Tools.Tests.test_test_runner` | Text and decoded JSON agree on owners and reasons. Registry-only additions work, overlapping owners survive, unknown and deleted paths explain widening. A pinned diff with locally altered manifests explains the mismatch and cannot justify a skip. No execution calls. |
| R-03, X-01, X-03 | `python3 -m unittest discover -s Tools/Tests -p 'test_ci_*.py'` | Sparse and complete checkouts agree. Exercise invalid and inherited declarations, unsafe modes, renamed inputs, diverging merge trees, missing proofs, manual and nightly runs. A gap warns. An omitted consumer blocks. |
| R-09, R-10, X-05 | In the CI suites above, exercise [the mixed web and Bumper case](README.md#which-tests-belong-to-which-job), add a native edit, then mutate the provider to GitHub with matching Xcode. Exercise missing CircleCI proof, wrong runtime, duplicate invocations and cross-attempt results. | The independent union has no proposed iOS assignment. The native variant requires CircleCI. Invalid assignments and missing required proof cannot pass. Legitimate host preflight and control jobs remain valid. |
| R-09 | In `Tools.Tests.test_ci_workflows` and `Tools.Tests.test_ci_actions_evidence`, make a successful wrapper omit, fail or repeat one child. Run the same publication test by name and via discovery. | A missing or failed child blocks success and reuse. Both calls to the same test share one identity and appear twice. An existing repeat is reported. A new proposed duplicate must be resolved before adoption. |
| R-03, R-04 | In `Tools.Tests.test_ci_circleci` and the CircleCI tests below, replay a setup-only violation and an unavailable comparison with identical successful full reports. Drop or alter the handoff. | Both request full. The violation still fails verification and prevents reuse. An ordinary fallback can pass. Missing or mismatched results cannot pass. |
| R-04 | `python3 -m unittest discover -s .circleci/Tests -p 'test_*.py'` and `./snapshot-shards check` | Inject a known native omission. Both Mac checks stay red despite complete full reports. An unavailable preview instead requests full with a diagnostic. Stale IDs, cancellation and missing evidence cannot authorize a skip. Check empty assignments and failures before coverage. |
| R-03, R-04 | Run `./test --audit-ownership --json` five times. Inspect the policy PR and replay an ordinary PR and a scheduled run in fixtures before merge. | Inventory agrees with Git and the existing graph. Record timings, provider links and proof of no new runner. Compare every baseline case before adopting any reduction. |
| X-02, X-04 | `./shellcheck`, `mise exec -- npm run lint`, `mise exec -- ./sync-agents --check` and inspect the diff | Existing delivery gates and weekly automation remain unchanged. |

After this implementation reaches main, inspect the first ordinary PR and first full nightly on changed main. Link the actual attempts and compare their records with the fixtures. Keep this follow-up visible in the execution record until observed. The existing schedule cannot test a proposed workflow before merge. Do not retire a corresponding legacy rule in 05 without live evidence.

## Recovery

If the comparison disagrees, retain the union or force full. Block a demonstrated omission and replay the same input after repairing it. If an artifact upload is interrupted, leave coverage authoritative and diagnosis unknown. Revert the failing integration independently, keep older records readable and rerun affected checks on the corrected revision. Never clear an invalid-policy failure just because full tests passed.

## User stories and requirements

[US-01, US-03 and US-04](README.md#user-stories) map to [R-01 through R-04, R-09 and R-10](README.md#requirements). [Q-02](README.md#q-02) establishes the warning and blocking behavior.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No directory moves or newly trusted omissions here.

## Decisions and revisions

2026-12-22 — The owner requested automatic inference, readable and machine explanations, cheap audits and recorded failures. Proposed command names and the declaration encoding are implementation choices.

2026-12-22 — [Q-03](README.md#q-03) expands the comparison beyond flags to the actual commands and makes CircleCI mandatory for hosted iOS.

## Progress

- [x] Capture the baseline and inventory commands, suites, environments, assignments and evidence.
- [x] Implement inference, assignment comparison and explanations.
- [x] Verify both providers, the audit and failure records.
- [x] Review and publish the implementation with acceptance evidence.

## Execution record

2026-12-22 — #807 landed at `f1138923d`. Merged it into #808 at `67fd596fb` and ran `./test`. Architecture and host checks passed with no iOS bundles selected. PR feedback at `febcd2693` was empty at 16:05 UTC.

The implementation on [#808](https://github.com/kyleve/Stuff/pull/808) adopts `6772d972-97c3-4486-8e26-ade02537ca3f`. The common graph produced the installer HTML chain in both previews. The actual PR preview against `origin/main` requested full coverage. Local selection and runner tests passed (88), as did CI discovery (256), a further five controls tests, CircleCI discovery (81), `./snapshot-shards check` (85 suites), ShellCheck, `npm run lint` and guidance checks. Replayed ordinary and scheduled decisions with fixtures. The provider handoff uses the existing pipeline and verifier. No new concurrent protocol or runner was added.

Five consecutive `./test --audit-ownership --json` passes took 785, 481, 471, 476 and 488 ms internally. The 481 ms median is about 100 ms above the [earlier sample](README.md#how-expensive-is-an-ownership-check). Each matched 4,505 tracked paths with one `git ls-files` and one `swift package dump-package`. The inventory found 181 gaps and 62 global inputs. Gaps widen only when affected. The nightly comparison proposed 88 assignments against 93 invocations. It identified two publication cases, the editor check and unit run and the Flyover unit run twice each.

Independent diff review found an empty selection could lose a known consumer, a broader run could be flagged in error, and the reduced CircleCI routes needed to verify the setup handoff. Regression tests and a second pass covered those fixes, nested declarations and the archive gate for guides. No change to signing permissions, publication or weekly automation. The first ordinary PR and changed-main nightly after merge remain live follow-ups before any phase 05 cutover.

## Resume point

Compare the first ordinary PR and changed-main nightly after merge. Keep the prior coverage floor pending phase 05.

## Outcome

Delivered at [a7e303a74](https://github.com/kyleve/Stuff/commit/a7e303a749d13a4346e283a82d4f35ce5c75d914) on [#808](https://github.com/kyleve/Stuff/pull/808). The [GitHub classifier](https://github.com/kyleve/Stuff/actions/runs/51109087023), [CircleCI setup](https://app.circleci.com/workflow/bd249852-53e5-477d-8c87-57637a81f845) and [iOS workflow](https://app.circleci.com/workflow/aef8aa2f-f033-407a-87b0-3b965e918169) passed their selection and native checks. Downloaded all three decision records, the selection and ownership audit. Both classifiers named the same five global inputs and requested full coverage on `a7e303a74` against `f1138923d`. GitHub used its merge tree `7b7b1351e`. CircleCI built the branch head and passed unit, snapshot and final verification. Its 583 ms inventory matched the local 4,505 paths and 181 gaps.

The completed-diff review found that a hypothetical checker change missed model discovery, a valid declaration beside a model was mistaken for model code and a pinned preview could silently use different local browser definitions. Regression tests cover all three fixes. `./test --explain tla-check --json` lists all 13 models. The follow-up changes passed 96 model and classifier tests, 64 graph and ownership tests, lint, ShellCheck and agent guidance checks. A second reviewer rechecked all three cases.
