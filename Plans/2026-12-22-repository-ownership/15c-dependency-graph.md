# 15c — Select tests from the repository’s own targets

- Status: executing
- Depends on: [15b · Standardize module boundaries](15b-module-boundaries.md#outcome)
- Shared decisions: [Design principle](README.md#where-should-a-new-dependency-live) · [Acceptance](README.md#what-counts-as-a-correct-selection)

## Deliverable

A contributor adds a command that produces examples for another language. They should be able to name its inputs once, run it in isolation and see the dependent tests in a preview. Adding the next command should require no change to the selector.

Consider [InstallerKit’s TypeScript test](../../Web/InstallerKit/tests/site-data.test.ts). It embeds Python to turn example catalogs into JSON. A [separate builder](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py) renders those same catalogs through Astro for Swift snapshots. [Tuist sees the snapshot script](../../Tests/Project.swift) but its input and output lists are empty. Today even the [fixture cache](../../.circleci/installer_snapshot_fixture.py) has to rediscover the renderer’s inputs.

Give both operations real inputs and outputs. Here is the proposed impact on just these two consumers. Other tests and policy are omitted.

| Edit | Site tests | Swift snapshots | Why |
| --- | --- | --- | --- |
| Shared example catalog | Run | Run | Both operations read the examples. |
| Private TypeScript test | Run | Skip | The renderer consumes no test code. |
| Snapshot builder alone | Skip | Run | Only the Swift bundle consumes the generated pages. |

The [old scanner](../../Tools/CI/Sources/tool_consumers.py) guesses which files a command reads from strings in the source. An ordinary import names a dependency. The word `install` might just name a temporary directory. Reuse import syntax and stop asking the live selector to identify readers.

The new proposal answers **which suites are required and why**. The live selector continues scheduling until [17](17-selection-cutover.md). [16](16-suite-assignment.md) will assign these requirements to existing runners and verify the results. No CI jobs change here.

## What belongs in the graph?

A target is something that consumes inputs, such as a library, command, generator or test suite. A file can feed several targets. Follow changes from inputs through products and generated outputs to whole suites. Stop there. Running a test group does not make its other products change.

| Source of truth | Facts to use |
| --- | --- |
| SwiftPM and Tuist on a Mac | Native products, sources, resources, test bundles and dependencies |
| npm workspaces and the Pages registry | Site production inputs, private tests, dependencies and participation in assembly |
| Tools layout and ordinary Python and Ruby imports | Module ownership, shared code and private tests |
| Existing TLA+ manifests and compiler input lists | Model inputs and the sources actually compiled |
| An owner’s input list or additive local declaration | Runtime data, commands or generated outputs that the build metadata cannot describe simply |

Prefer the smallest change to the owner. Make the real consumer read the same definition when possible. Keep setup requirements on runnable targets. Ordering a build before a test does not by itself tell us which files affect that test. No target needs to name a provider or CI job.

## Steps

### 1. Establish independent expectations

Start with a clean, prepared Mac. Pin the execution start SHA. Save the [current replay](../../Tools/README.md#comparing-affected-suites) and [15b comparison](README.md#what-do-the-235-differences-mean) outside Git with their revisions. Use the same examples and path identities through moves and splits. Record additions separately.

Write expectations from the [actual readers](README.md#which-readers-must-the-graph-preserve), the table above and [cutover cases](17-selection-cutover.md#known-design-and-assumptions). Check each input before combining edits. For [`install`](../../install), require PublicCommands and [Where](../../Apple/Apps/Where/Tools/Tests/Commands/where_install_command_test.rb). The Where test copies and runs the command. The old scanner also counts [RegionKit](../../Apple/Apps/Where/RegionKit/Tools/Sources/region_release.rb) because it creates a directory with the same name. Drop that false match. A full run that happens to include Where cannot prove that the graph knows about the copy.

### 2. Test how much the build tools can own

Run two bounded comparisons, up to one working day each. Record versions, commands, timings, inputs, counterexamples, setup and maintained code including adapters. Use disposable directories, pinned tooling, local data and no cloud service or publication. Keep the evidence and regression cases. Remove temporary projects, installations, locks and exports. [Planning measurements](README.md#what-can-the-build-tools-already-tell-us) give a starting point.

**Native discovery.** On a trusted Mac checkout, export `mise exec -- tuist graph --format json --no-open --output-path <empty-directory>`. Compare it with [NativeGraph](../../Tools/Testing/NativeGraph/Sources/native_graph.py) on the same tree. Normalize checkout paths, local product aliases and the aggregate bundle. Repeat with a new file under a glob, a removed resource, a changed link, a generated fixture and a missing package checkout. Verify host tests, extensions, source ownership and actual cache inputs. Measure cold and repeated previews, including preparation.

Prefer the export for the facts it proves. Keep a narrow existing reader for gaps, including historical glob membership where necessary. If export cannot run before today’s setup or changes another caller’s guarantees, record that limit and retain the verified path. Check [architecture and archive consumers](../../Tools/Testing/NativeGraph/README.md) before proposing deletions. Linux widens native work when proof requires a Mac.

[Existing checks](../../Tools/CI/Tests/Support/compare_affected.py) guard `Package.swift` and alternate manifests. Tuist evaluates more code and expands globs on disk. Before invoking it, verify the trusted execution checkout, including `Tuist.swift`, `Tuist/` manifests and helpers, `Workspace.swift`, both project files, plugin inputs and source membership. Pin the build settings that affect the export and recheck stability before use. Never execute historical manifests or plugins for discovery. When identity or trust cannot be established, decline the export and use only verified facts. Widen the remaining scope.

Test a dirty helper and an untracked Swift file under a glob. Neither may supply evidence for a pinned HEAD. A valid local preview should see the untracked file in its working tree. Exercise historical manifest drift and prove the historical code never ran.

**Affected tests.** Compare a minimal reverse walk over the same target definitions with a pinned Nx 24 trial. In a scratch copy, model Mosaic tests versus production and Pages, the two InstallerKit outputs above, `install`, a private Reports test, and a moved or deleted reader. Use explicit task inputs and outputs. Run the installed `nx affected -t test --base=<base> --head=<head> --explain` against matched revisions. Compare reasons as well as suites. Include adapters for loading non-JavaScript facts, local changes and historical data in the cost. Never execute code from a historical tree.

Use Nx in the proposal only if it preserves all required evidence and boundaries, removes maintained decisions overall and needs no new setup for ordinary commands or Linux classification. Otherwise use the small walk. A negative or inconclusive trial is acceptable with evidence and a safe working alternative. Neither trial can excuse a missing reader. If retaining a new tool, pin it and follow [attribution](../../.agents/references/build-system.md#attribution). A build-system migration is outside this phase.

### 3. Move hidden dependencies to their owners

- Give [Website](../../Tools/InstallerKit/Website) a runnable scenario export. Have the TypeScript test consume its JSON. Connect the snapshot builder’s HTML output to the native bundle. Derive fixture inputs and cache invalidation from the same definition, including styles, registered artwork, configuration and tool versions. Compare cache keys on the execution checkout without changing live reuse yet.
- Give the Where test a [consumed input list](../../Tools/PublicCommands/Tests/public_command_contract_test.inputs.txt). Include the real registry and file copies. Keep the synthetic app and fake `ide` local. Apply the convention to the workflow, stamp and release tests. Name the shipped `regions.json` read by the [backup upgrader](../../Apple/Apps/Where/Tools/upgrade-backup.rb). Separate [temporary Git history](../../Tools/Tests/Support/git_repository.py) from copying CI policy. Prove a TLA history test needs no CI files and a continuation test still gets them.
- Cover the [launcher, data and Flyover cases](README.md#what-is-left-without-source-text-guesses) by actual inputs or explicit policy. Keep the simulated export for exporter and viewer production changes and edits to the check. Preserve Signing’s compatibility launcher and both unsigned controllers. Keep membership in a broad check distinct from a dependency. Trial PublicCommands for all production tool and launcher edits. Keep private tests scoped and record incremental setup and time. Retain broader coverage only where justified.
- Keep [private boundaries](../../Tools/CI/Sources/ci_test_boundaries.py) enforceable. Test missing and unsafe inputs, sibling test imports and a cross-site stylesheet outside npm metadata. Prefer a shared package for genuinely shared code. Rehearse [isolated tests](../../Tools/Tests/Support/isolated.py) and a full checkout. Isolation today still exposes production files. Add a second group that computes a path to an owned resource and tolerates its absence. Observe the attempted read independently. With no hint from the test, the proposal must find it, reject the crossing or keep that scope broad. Do not invent a parser for arbitrary path expressions.

### 4. Walk each version independently

Reuse [the inventory](../../Tools/CI/Sources/ci_inventory.py) once per distinct tree. Extract ordinary import and file-reading support from `tool_consumers`. Build and validate a directed acyclic graph (DAG) per version. Collapse internal links. Report a cycle between distinct production targets with its chain and sources. Reject it on the execution tree. Keep reachable requirements and widen for incomplete or cyclic history.

Today [one test](../../Tools/CI/Requirements/Tests/test_ci_affected.py) combines two imports that never coexist. Change the proposed selection test to distinguish these cases. Each arrow below points to a consumer.

| Version in the example | Dependency present | Suites due to a Ledger edit |
| --- | --- | --- |
| Index | Ledger → Prices | Ledger, Prices |
| Working copy | Prices → Invoice | Ledger |
| Either version, combined answers | No complete path to Invoice | Ledger, Prices |
| Separate control where the merge contains both imports | Ledger → Prices → Invoice | Ledger, Prices, Invoice |

The actual local diff also adds Invoice’s test, so Invoice must still run for its own edit. Keep [the Reports example](../../Tools/Testing/Selection/Tests/test_selection_ownership.py) separate. Two files belonging to one production module can still establish a reader in a single version.

For the [relevant revisions](README.md#how-a-change-reaches-a-runner), check ownership, applicable inherited declarations, safety and reachability independently. Include both sides of moves and historical readers. Combine **required suites per changed input**, retaining every reason and version. Only then combine inputs. Neither an additional reader nor a broad check proves ownership. Check each version that contains the input. Check the applicable rules even for a removed path. An invalid declaration on the head, index, working copy or prospective merge fails. Damage confined to a distinct ancestor widens coverage while retaining repaired readers. Preserve known results on missing history and merge conflicts.

### 5. Produce one answer before comparing

Use [affected modules](../../Tools/CI/Requirements/Sources/ci_affected.py) for requirements. Add a scanner-free `--candidate-only` mode to the [test replay](../../Tools/CI/Tests/Support/compare_affected.py) and document it in [Tools](../../Tools/README.md#comparing-affected-suites). In versioned JSON separate proven dependencies, mandatory policy, wider work and violations. Include source, version and changed path. Keep [short human notes](README.md#q-26) for surprising cases. Missing evidence is distinct from an empty selection.

Only the execution checkout supplies runnable suites, environments and setup. Flag a vanished reader and widen if its current replacement cannot be established. Keep setup, fixture inputs and reasons available to [16](16-suite-assignment.md#refinement-trigger). Generate the old answer separately for investigation. A disagreement cannot change the proposal.

## Acceptance and verification

Use the [shared rule](README.md#what-counts-as-a-correct-selection). Run from the repository root with offline fixtures. Commit each verified step separately.

| Proof | Procedure and expected result |
| --- | --- |
| Independent selection | Run `mise exec -- python3 -B -m Tools.CI.Tests.Support.compare_affected --json` for all paths and with `--base <start-sha>` for the diff. Repeat with `--candidate-only`. Trap calls to legacy parsing, web discovery, graph construction, live selection and assignments, including caught failures. Require zero calls on the independent path and identical candidate results in both modes. |
| Every real reader | Compare each side with independent expectations before fallback. Account for the 235 disputed paths, seven Flyover cases, 46 reverse differences and subsequent changes in both directions. Group evidence by common cause. Remove a known input and require failure even under a full run. A private Reports test must select only Reports. |
| Same inputs throughout | Exercise [setup](../../Tools/CI/Sources/ci_controls.py), the [stylesheet fixture](../../Tools/CI/Tests/test_web_selection.py) and HTML keys without injecting old edges or a snapshot answer. A stylesheet consumed only on main still requires the snapshot. Its bytes come from the PR head. Verify all three InstallerKit edits above and the fourth-site control. |
| Changing versions | Rehearse the Ledger cases, a reversed dependency, deleted reader, staged rename, untracked file, broken and repaired declaration, missing blob, conflict and unsafe index and filesystem modes with `core.filemode=false`. No invented chain, lost consumer, silent shortcut or false cycle. Repeat [14’s four comparisons](14-repository-inventory.md#measured-results). Keep its source and workspace read limits. Replace the combined graph count with at most one graph per distinct needed tree per invocation. Setup reuses the execution graph. |
| Maintainability | Add a new command and cross-language consumer with only owner changes. Record retained rules, production size, exceptions and what the next module must change. For each remaining scanner caller identify its replacement and removal step. Hand 16 the tool decisions and unresolved boundaries with their required coverage. |

Check `./test --audit-ownership --json`, `./test --explain install --json`, `mise exec -- python3 -B -m Tools.Testing.tool_tests`, `python3 -m unittest discover -s .circleci/Tests`, applicable lint and `./check-agents`. Repeat `mise exec -- npm run test:unit --workspace stuff-installer-site` and `./test ToolsSnapshotTests --review --record never`. Compare the nine offline examples with [15b](15b-module-boundaries.md#verification-and-review) and use [repository commands](../../.agents/skills/running-tests/SKILL.md) for other affected suites. Explain any change in live coverage caused by moving a real input. Preserve ordinary test cases and command behavior.

## Recovery

Stop the handoff on a missing reader, hidden scanner dependency or unsupported skip. Restore broad coverage first if an input move affects a live caller. Revert the move with its callers, keep the failing fixture and rerun the same comparison. A rejected experiment leaves no runtime dependency.

## User stories and requirements

[US-01–04, US-06 and US-07](README.md#user-stories) use [R-01–04, R-22, R-24–26 and R-28–29](README.md#requirements) for independent selection and maintenance evidence.

## Not required and explicitly avoided

[X-01–08](README.md#not-required-and-explicitly-avoided) apply. No second hand-maintained graph, universal packaging requirement, general-purpose interpreter, individual test scheduling, new jobs, provider changes or permanent comparison service.

## Decisions and revisions

December 23. [Q-30](README.md#q-30) revises the [first 15c proposal](https://github.com/kyleve/Stuff/blob/2472d9c43fc03f352ff6a7eb1937f9e002a24cf9/Plans/2026-12-22-repository-ownership/15c-dependency-graph.md). Keep [Q-29](README.md#q-29). Earlier review covered the original design. No implementation had begun.

## Progress

- [x] Pin inputs and independent expectations.
- [x] Record the Tuist and Nx decisions and limits.
- [x] Make real dependencies visible at their owners.
- [ ] Verify separate walks, independent answers and the handoff.

## Execution record

### Starting evidence

December 23 at 09:40 Eastern. The owner requested execution on [#814](https://github.com/kyleve/Stuff/pull/814) at `c28f39d94`. The PR named revision `b4107b29-fa61-4eff-9a77-33a041ccda98` and had no conversation, review or inline feedback.

On the clean Mac, `compare_affected --json` reproduced all 4,665 previous rows after excluding Git identities. Only this plan page was new. [The 235 disputes](README.md#what-do-the-235-differences-mean), seven viewer cases and 46 reverse differences remain. `./test --audit-ownership --json` found 4,666 paths, 197 gaps, 85 global inputs and no violations. `tool_tests --list` found 1,230 Python and 163 Ruby cases. Saved both replays and the `install` preview outside Git. Pinned expectations from the [reader inventory](README.md#which-readers-must-the-graph-preserve), generated outputs, independent policy and adjacent negative controls before changing discovery. Of 48 required pairs the proposal missed 19. One of seven negative controls failed because the snapshot builder also selected the site tests.

### Build tool trials

Both trials used `c28f39d94` files in disposable directories on the same Mac. Times are wall seconds for discovery on this machine. They exclude the comparison assertions. Neither tool changes the setup of a preview.

**Keep NativeGraph.** The step 2 command with Tuist 4.200.5 failed in 1.22 s before `tuist install`. The existing SwiftPM and project reader took 0.51 s in the same clean checkout and 0.19 s on repeat. Cloning the prepared local package directory took 0.85 s, excluding any downloads. Its absolute checkout paths initially gave a successful export with only 37 local targets. After correcting the scratch package state, export took 1.63 s then 0.71 and 0.70 s. Removing SFSafeSymbols broke export again. Previews must work before that setup.

After flattening local product aliases and excluding the aggregate test bundle, both paths found the same 61 targets, 31 test bundles including hosted tests, extensions, 226 local links and 1,784 Swift ownership pairs. Both gained one pair under a glob and lost one link after editing a product dependency. Tuist omitted the deleted Flyover example. The reader retained its owner. A before and after check of membership and Swift blobs rejected a changed helper and untracked test for pinned discovery. The untracked test counted in its own local tree. Both settings of `TUIST_PREBUILT_INSTALLER_SITE_FIXTURE` produced a script with empty input and output lists. Export alone cannot identify the HTML dependencies. Adding an export adapter would keep the existing historical reader and [other native consumers](../../Tools/Testing/NativeGraph/README.md) and need checkout validation, path and product normalization and missing-resource recovery.

**Use the small reverse walk.** Installed Nx 24.1.1 with Node 24.22.0 in the trial only. Installation added 91 packages in four seconds. With daemon and cloud disabled, `nx affected -t test --base=<base> --head=<head> --explain` and `--explain=stdout` read nine project definitions, 149 lines including explicit task inputs, dependencies and generated outputs. No task ran. Discovery took 0.44 s cold and 0.15–0.18 s on repeat. A Python walk over the same loaded definitions took 0.36 ms for eleven paths, excluding fact collection. This measures different amounts of work.

The eight isolated edits agreed. Mosaic tests stayed local, production reached Pages, the two InstallerKit consumers followed their respective outputs, `install` reached PublicCommands and Where, and the private Reports and Where tests stayed local. Nx named both the changed input and the producer for the generated examples. Deleting Where's reader and project selected all six surviving test tasks. Nx explained the removed configuration but lost Where as a reader of `install`. A Reports dependency on `install` added only to the index did not appear with `--base=<base>` and the file changed on disk. We would still have to translate the non-JavaScript inputs for each version, preserve removed readers, merge answers and implement the safety checks. The walk costs less to maintain and needs no npm install for classification.

### Making inputs visible

[InstallerKit](https://github.com/kyleve/Stuff/commit/c4929b9ee) exports the nine prepared examples on stdout. An additive rule names the website reader. Tuist names the builder and bundle output, and both script branches write that output. The 12 rendered pages matched the initial 19,340,227 bytes. All four TypeScript cases, Astro checks, 222 Python and 29 Ruby InstallerKit cases passed. `ToolsSnapshotTests --review --record never` passed. Seven images differed by at most three channel levels. No references changed.

The Where, CI, release, Flyover, Pages and stamp tests read the same lists as selection. The upgrade test checks the shipped catalog. Removing the implicit CI copy from temporary histories exposed missing inputs in the snapshot inventory test. It now copies just the repository helper and native reader in addition to its own inputs. TLA history runs without CI. Tests that launch a CI command use [CI's private fixture](../../Tools/CI/Tests/Support/ci_repository.py). The sparse continuation test imports the copied command before testing the two-file shortcut.

[The shared site input](https://github.com/kyleve/Stuff/commit/f245454e2) makes the prepared catalog visible to both Astro configuration and rendering. The first spelling of the read widened every live web selection. Keeping the environment binding explicit restored narrow live coverage. The 12 rendered pages still matched byte for byte. The website checks and snapshots passed.

[Model discovery](https://github.com/kyleve/Stuff/commit/27a9aa520) now checks for files under each supported root. Git commit trees include directory entries while the index and working tree omit them. The TLA group checked both layouts and rejected an ambiguous checkout without requiring CI in its temporary history.

## Resume point

Verify the assembled implementation on the full path set and execution diff, record the independent reviews and check the hosted run on #814. Keep 16 and 17 as outlines.

## Outcome

Pending execution.
