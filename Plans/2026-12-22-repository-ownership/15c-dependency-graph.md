# 15c — Make the dependency graph authoritative

- Status: ready
- Depends on: [15b · Standardize module boundaries](15b-module-boundaries.md#outcome)
- Shared decision: [What counts as a correct selection?](README.md#what-counts-as-a-correct-selection)

## Deliverable

Suppose a PR edits the [root `install` command](../../install). The [Where test](../../Apple/Apps/Where/Tools/Tests/Commands/where_install_command_test.rb) copies the executable into a temporary checkout and runs it. [RegionKit](../../Apple/Apps/Where/RegionKit/Tools/Sources/region_release.rb) creates a temporary directory named `install`. The old scanner treats both as readers. Phase 15b identified neither.

Which groups does this edit require **because they depend on the command**, before any safety rules broaden the run?

| Test group | Old scanner | 15b graph | Expected in 15c |
| --- | --- | --- | --- |
| PublicCommands | Yes | Yes | Yes |
| Where | Yes | No | Yes |
| RegionKit | Yes | No | No |

The proposed graph should name PublicCommands and Where. In the live `./test --explain install --json` preview, safety rules broaden the tool assignment to all 17 groups. **Omitting Where still fails the dependency check.** Counting RegionKit as a reader because its directory has the same name fails the opposite check.

A contributor adding another command test should supply its real inputs once. A reviewer should be able to follow each changed input to a required suite and see which version supplied each link. In 15c the graph answers this question in the comparison tool only. The live selector continues scheduling tests. [16](16-suite-assignment.md) chooses runners for the proposed requirements. [17](17-selection-cutover.md) switches live selection and removes the old scanner.

## How a change reaches a test

Build a directed acyclic graph (DAG) of production targets for each version of the repository. In this plan a tree is the set of files for one such version. A target is a module or executable with its own inputs. Record links from an input to the targets that consume it. Walking these links from a changed input finds its dependents. Stop at a test, then request its whole group, bundle, site suite or named check. Running the group cannot mark sibling products changed.

Illustrative walk for [the shipped region catalog](../../Apple/Apps/Where/RegionKit/Sources/Resources/regions.json). Each row follows the same edit. Other consumers are omitted.

| Input | Consumer | Required work |
| --- | --- | --- |
| `regions.json` | [RegionKit](../../Apple/Apps/Where/RegionKit) and downstream native targets | Affected bundles from the Mac graph |
| `regions.json` | [Backup upgrader](../../Apple/Apps/Where/Tools/upgrade-backup.rb) reads valid region IDs on load | [Backup host test](../../Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb) |
| `regions.json` | [Generator](../../Apple/Apps/Where/RegionKit/Tools/generate-regions.rb) verifies shipped output | Offline reproduction |

The host test also imports helpers from a [verification command](../../.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb) that can start `./test`. It exercises those helpers in isolation. Following every possible invocation of the test runner from there would pull unrelated suites back into selection. Separate the reusable helpers from the driver where the dependency would otherwise be ambiguous.

## Steps

### 1. Freeze the readers and the comparison

Use a clean Mac checkout of [`e63fee0a9`](https://github.com/kyleve/Stuff/commit/e63fee0a9681e99f70f89c9c466b6f3f85d56eca) to reproduce the [15b replay](README.md#what-do-the-235-differences-mean). Save the original JSON outside Git. Record the actual starting commit for 15c and use that SHA as the base for the implementation diff. Compare the same input identities across moves and splits. Report new inputs separately.

Write independent expectations from the actual consumers in the [reader inventory](README.md#which-readers-must-the-graph-preserve) before changing discovery. Include real reads alongside similar names, both positive and negative. Check each input separately before combining changes. A second input or a full assignment could otherwise hide a missing requirement.

### 2. Make the real inputs visible

- Use ordinary imports, SwiftPM and project targets, npm workspace metadata, TLA manifests, [tool layout](../../Tools/repository.py) and the existing resource owners first. Keep one owner for shared code or data. Prefer an additive local declaration when inference would be fragile. Preserve the private test boundary even between siblings.
- Move the Where test's file copies to a consumed adjacent `.inputs.txt` list, following [PublicCommands](../../Tools/PublicCommands/Tests/public_command_contract_test.inputs.txt). Include the real registry read, preserve the generated sample registration and keep the fake `ide` local. Account separately for what the real launcher executes. Use the same pattern for workflow readers, stamp tests and other fixture inputs. Validate missing, unsafe and private paths.
- Give the backup reader a verifiable resource input for `regions.json`. Prefer a shared input definition the reader itself uses. For relationships without a native owner, extend [additive declarations](../../Tools/CI/Sources/ci_declarations.py) only as needed. Validate the target, path, scope and relevant versions. A declaration cannot establish exclusive ownership or suppress other work.
- Split [temporary Git history](../../Tools/Tests/Support/git_repository.py) from the [CI checkout contents](../../Tools/Tests/Support/git_repository.inputs.txt). Opt into copying CI policy only where exercised. Verify a TLA history test without CI files and a continuation test that still needs them. Keep real CLI integration tests and ordinary `./test` coverage.

### 3. Build the graph without the old scanner

Extend [the inventory](../../Tools/CI/Sources/ci_inventory.py) and [affected modules](../../Tools/CI/Sources/ci_affected.py). Keep the existing reverse walk. Validate the graph before combining trees. Extract shared file reads and language import facts from the old heuristics so [boundary checks](../../Tools/CI/Sources/ci_test_boundaries.py) remain independent. Replace source-text guesses about commands, JSON, web readers and setup with the actual inputs from step 2. A command under test is a target. A runner's menu of suites is scheduling information.

Collapse references inside a single target. Treat the legacy signing entry point as part of Signing and preserve its callers and trusted controller checks. Keep source evidence for explanations and cross-target reads. For web inputs, prove which workspace consumes them, including styles, assets, generated HTML and test files used by production. An absent npm dependency alone cannot prove isolation. Detect an undeclared crossing with a boundary check or retain wider coverage when it cannot be ruled out.

Reject a cycle between distinct production targets on the execution tree with a diagnostic naming the chain and sources. Extend the [cycle test](../../Tools/CI/Tests/test_ci_affected.py) to require that failure while retaining reachable evidence. Retain conservative coverage for incomplete or cyclic historical data. Union the relevant versions' edges before walking, with a visited set. Two individually valid trees can reverse a dependency. Preserve both readers without reporting a cycle in either tree. Only the execution tree supplies runnable suites and setup.

An existing owner does not establish that all other readers are known. Rehearse [isolated execution](../../Tools/CI/Tests/Support/isolated.py) and a clean full checkout. Add a second group that computes a path to an already owned resource and tolerates its absence. Observe the attempted read independently, as in the [optional read test](../../Tools/CI/Tests/test_ci_affected.py) and [the Reports example](README.md#can-we-tell-which-file-a-test-reads). Call the candidate without injecting the expected reader. It must discover the consumer, reject forbidden access or widen the affected scope on its own. A green test with the file absent proves too little. For a boundary that cannot be enforced, keep that scope broad instead of interpreting arbitrary strings.

### 4. Separate the proposed answer from the comparison

Today [the replay](../../Tools/CI/Tests/Support/compare_affected.py) supplies old web edges, takes native facts from a live evaluation and adds disagreements to the proposal's fallback reasons. Compute the candidate independently from validated trees and the diff. Take native ownership from [NativeGraph](../../Tools/Testing/NativeGraph) on a Mac. Preserve platform uncertainty on Linux. Include direct policy checks such as both unsigned controllers even if no import reaches them.

Preserve [the manifest checks](../../Tools/CI/Tests/Support/compare_affected.py) before SwiftPM runs. Never evaluate a historical manifest. Widen native coverage when the relevant manifests differ. Derive unsafe file modes from the inventory, including the index and filesystem when Git ignores permission changes. Keep invalid declarations and unstable or incomplete input evidence distinct from a valid empty selection.

Test [declaration loading](../../Tools/CI/Sources/ci_declarations.py) by version. Pair an invalid declaration in a distinct ancestor with a valid repair. Widen for the damaged history and keep the current reader visible. An invalid declaration on the head, index, working tree or prospective merge still fails. Repeat with a merge conflict and verify the available versions independently.

Add a `--candidate-only` option to the test-only replay command and document it in [Tools](../../Tools/README.md#comparing-affected-suites). Retain per-input required suites, source and tree origins, reasons for broader work and violations in versioned JSON. Keep old results and differences in a separate comparison. Neither assigned jobs nor historical receipts can establish the requirement.

Exercise the independent path with old parsing, graph construction, projections and live evaluation disabled. Make the test fail on any call to a disabled function, even if the caller catches the error and selects everything. Check the inputs needed by [tool setup](../../Tools/CI/Sources/ci_controls.py), [web selection](../../Tools/CI/Sources/web_selection.py) and the [snapshot cache](../../.circleci/installer_snapshot_fixture.py) on the intended checkout. Repeat [the stylesheet test](../../Tools/CI/Tests/test_web_selection.py) without supplying the old edges or a precomputed snapshot answer. Keep the [TypeScript reader of Python data](../../Web/InstallerKit/tests/site-data.test.ts). Identify each remaining live caller, its replacement and the phase that will switch it.

## Acceptance and verification

Apply the [shared acceptance rule](README.md#what-counts-as-a-correct-selection) to every change. Use repository-root commands on a prepared Mac. Keep fixture runs offline.

| Test | Passing result |
| --- | --- |
| Run `mise exec -- python3 -B -m Tools.CI.Tests.Support.compare_affected --json` on both revisions, then on the changed checkout with `--base <start-sha>`. Repeat both post-change runs with `--candidate-only` and the scanner disabled. | The proposed answers with and without the scanner agree for each input on the same tree. Account for every difference in both directions, including the original 235, seven Flyover viewer tests, 46 paths with new requirements and any subsequent changes. Report positive requirements separately from fallback and actual coverage. |
| Query `install`, `regions.json`, a Mosaic unit and a production file, then mixed edits. Remove a known input or introduce a private import, invalid declaration or production cycle in isolated fixtures. | The examples above hold. Both Mosaic edits retain site tests. Only production requires Pages from this relationship. Each proven omission fails even under full coverage. Unknown ownership warns and widens. |
| Add a new command and a reader in another group. Move the reader, delete it, reverse a dependency between revisions and exercise staged and untracked changes. | One ordinary input definition suffices. No new routing entry. Historical readers survive. An unreachable current suite cannot silently vanish. |
| Repeat the optional read with no reader hint. Hide an executable change with `core.filemode=false` and stage an unsafe mode under a regular working copy. Break a declaration on a known input. | Preserve known readers and report unproven coverage. Neither unsafe transition permits a shortcut. The invalid declaration fails even if another owner covers the file. |
| Repeat [the cutover cases](17-selection-cutover.md#known-design-and-assumptions) at the requirement level, including the main-only stylesheet, private website test, signing, single concern and Flyover capture boundaries. | Keep all proven readers and separate direct checks. A historical style can require the snapshot while its bytes still come from the PR head. |
| Run `./test --audit-ownership --json`, `./test --explain install --json`, `mise exec -- python3 -B -m Tools.Testing.tool_tests`, `python3 -m unittest discover -s .circleci/Tests`, applicable lint and `./check-agents`. | Live policy still protects the migration. Preserve case identities, isolation, setup and ordinary command behavior. Explain any change in the live preview caused by moving a real input. |

Require a proven narrow case alongside the failures. A private Reports test edit must reach Reports alone without widening. A comparison that always requests everything fails. Check the same read counts as [14](14-repository-inventory.md#outcome) and preserve the existing preview while the proposal runs separately.

Report rules removed, remaining exceptions, production size and the shared edits needed to add that command. A lower line count or agreement with the old selector cannot excuse a missing reader. Hand [16](16-suite-assignment.md#refinement-trigger) the independent requirements and a list of unresolved boundaries with the broader work each still needs.

## Recovery

Keep the existing selector available. If a fixture move breaks a caller or narrows live coverage, restore broad coverage first. Revert the move and its consumers together, preserve the counterexample and repeat the pinned replay. Stop the handoff on a known missing requirement, a hidden scanner dependency or an unsupported narrowing.

## User stories and requirements

[US-01–04, US-06 and US-07](README.md#user-stories) use [R-01–04, R-22, R-24–26 and R-28–29](README.md#requirements) to establish independent dependency evidence and measure its maintenance cost.

## Not required and explicitly avoided

[X-01–08](README.md#not-required-and-explicitly-avoided) apply. No parallel hand-maintained graph, new general-purpose parser, per-test scheduling, new jobs, deployment changes or permanent comparison service. Keep [the deferred app policy](README.md#q-13) separate.

## Decisions and revisions

December 23. The owner requested [15c and revised acceptance](README.md#q-29) after the 15b investigation. Preserve the [completed comparison](15b-module-boundaries.md#matched-comparison) as historical evidence.

## Progress

- [ ] Reproduce the baseline and protect the real readers.
- [ ] Establish conventional inputs and validate the production graph.
- [ ] Prove independent selection, reconcile differences and review the handoff.

## Execution record

Planning only. The earlier in-memory experiments inform the design.

## Resume point

After execution is requested, check the linked PR and pin the baseline in step 1.

## Outcome

Pending execution.
