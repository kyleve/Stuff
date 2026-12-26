# 15b — Standardize module boundaries

- Status: complete
- Depends on: [15 · Affected modules](15-affected-modules.md#outcome)
- Shared context: [Modules and test groups](README.md#modules-and-test-groups) and [matched comparison](README.md#why-does-signing-reach-architecture)

## Deliverable

Edit `signing_preflight.rb` and the Phase 15 comparison asks for eleven tool groups, including Architecture. Follow the same edit through two designs.

| Step | Phase 15 comparison | Proposed split |
| --- | --- | --- |
| What changed? | All of InstallerKit is marked affected, including app registration. | Signing changed. App registration is a separate module. |
| Does that affect Testing? | Selection reads app registrations. All of Testing is marked affected, including the native graph. | The registry is unchanged, so this path stops. Selection reads no signing code. |
| Does Architecture need to run? | Yes. Its tests import the native graph. | This edit gives it no reason to run. A graph change still reaches it. |
| What about archives? | The archive checks signing profiles. | Keep that dependency. An edit in Signing reaches Distribution, which owns archives. |

A **module** is code or data that another product can depend on. A **test group** is what we run together. An edit to signing still runs all InstallerKit tests, including website tests. Running those tests should never turn into a change to the website that spreads to its consumers.

| Edit | What should follow the change | What should stop |
| --- | --- | --- |
| Signing preflight | InstallerKit, both unsigned controller checks and genuine consumers such as command tests | The path through app registration to the native graph and Architecture |
| Native graph reader implementation | Testing, the Architecture tests that import it and real archive readers | Unrelated consumers of Testing's other modules |
| Private InstallerKit website test | The full InstallerKit group and its setup | Product propagation, HTML regeneration and publishing |

These are expected dependencies. A live job can still run for a broader policy reason. Keep the existing scheduler in charge. Repair its paths and preserve coverage through moves. Measure the proposed requirements before broader safety checks add work. [16](16-suite-assignment.md) owns runner assignment and [17](17-selection-cutover.md) owns switching and retirement.

## What identifies a module?

Illustrative tree. Each line ending in braces shows sibling directories. Keep the short form for a tool with one responsibility.

```text
Tools/
  Reports/                 {Sources,Tests}
  InstallerKit/
    Registry/              {Sources,Tests}
    Signing/               {Sources,Tests}
    Distribution/          {Sources,Tests}
    Catalog/               {Sources,Tests}
    Website/               {Sources,Tests,Fixtures}
  Testing/
    NativeGraph/           {Sources,Tests}
    ToolRunner/            {Sources,Tests}
    Selection/             {Sources,Tests}
```

For ordinary tools the first name below `Tools` identifies the group. The directory containing `Sources` identifies the module. Permit one named level and a group's own sources and integration tests alongside it. Keep `Sources` and `Tests` together. Include [README and AGENTS](../../.agents/references/repository-docs.md#per-module-docs) at the module and group levels, with shared rules in one place. Preserve the existing `Tools/Tests` convention for repository-wide Shared tests and the separate Apple command, GIS, snapshot and CircleCI test roots.

An ordinary production import can cross modules. A private test or its helper cannot be imported by another module, even a sibling. Promote genuinely shared helpers to [shared support](../../Tools/Tests/Support) or [fixtures](../../Tools/Tests/Fixtures) and follow their actual readers. Keep a module's explicitly shared example distinct from its private tests.

For each tree, derive these facts once. Union the edges across the relevant versions, then resolve suites on the execution tree. Verify both old and new paths when an import moves. Follow changed production modules to their consumers, including real resource declarations. Require each affected group's applicable language suites in full. A test reader adds its group and stops. A dependency cycle must retain every member and reachable consumer. Report the actual edges with source paths and tree origins so a reviewer can tell a real cycle from an accidental import through a package initializer.

## What belongs in InstallerKit?

Moving all of signing to a new directory alone left the [modeled count](README.md#why-does-signing-reach-architecture) unchanged. The archive uses signing profiles. Pages needs to read a catalog, but the original reader also imported the code that publishes one. Give readers smaller interfaces.

| Proposed module | Responsibility and allowed direction |
| --- | --- |
| Registry | Read app registrations and enumerate presentation inputs. Supply Icons, selection and rendering without importing their implementations. |
| Signing | Own profile validation, Match and preflight. Preserve the profile checks that an archive actually calls. |
| Catalog | Own offline release data, installation rules, parsing, validation and pure release tag and URL functions. A read must work without loading a publisher or credentials. |
| Distribution | Own requests, planning, setup, grants, local installation, archives, mutations and publication. Use the smaller modules and pure input rules. Keep provider routing out of those rules. |
| Website | Own renderer inputs, preview and shared catalog examples. Use Registry and Catalog. Keep the examples consumable by existing website and snapshot tests. |

Separate the authenticated catalog fetch in [Pages](../../Tools/Pages/Sources/build.py) from offline assembly. Pass the resulting data to the renderer. The site registry must be usable without importing the builder. Preserve a real dependency on any fetch adapter where credentials are actually needed. Keep the app registry authoritative for artwork.

## Which changes could silently lose coverage?

### Unsigned preflight

The original [live classifier](../../Tools/CI/Sources/ci_changes.py) could return on a tool shortcut before considering preflight. A moved signing file can look like an ordinary tool edit. The [comparison](https://github.com/kyleve/Stuff/blob/c28f39d945b9cc946fc6447c7542769ebe9e4e31/Tools/CI/Sources/ci_affected.py) also needs independent requirements for the deployed controller and the proposed controller.

1. Exercise a real two-commit move with the old controller on the base. Classify old and new signing inputs, wrappers and dependencies before a tool shortcut. A tools-only decision cannot carry a valid preflight flag and would skip the [macOS job](../../.github/workflows/ci.yml). Verify the live outputs keep a native or full route with `run_native` and `run_installer_preflight` true on a signing-only PR. Check the job condition and both commands, then repeat with a mixed edit.
2. Exercise the [old controller entry point](../../Tools/InstallerKit/signing_workflow.rb) as well as the moved implementation. Keep the current unsigned validator capable of reading the old two-file descriptors and the new registry. Load each signing workflow from its pinned controller against the same generated PR source. Preserve the descriptor checks and never load the PR's Fastfile or Gemfile in a privileged job.
3. Require distinct [installer:deployed and installer:proposed](../../Tools/CI/Sources/ci_suites.py) results. Remove one obligation at a time, including when another path supplies it. The guard must identify the omission on the original path before aggregation or fallback can hide it.

### Website snapshot

The original [HTML cache](../../.circleci/installer_snapshot_fixture.py) excluded only the old InstallerKit test root. Check cold rendering and cache reuse against actual renderer inputs. A nested private test must leave the key unchanged. A shared example, registered icon or renderer change must invalidate it and retain the snapshot. Keep conservative inputs until the shared input list proves complete.

A missing input cannot authorize reuse. A stylesheet read only on main can require a check while the HTML still comes from the PR head. Compare output bytes and distinguish existing snapshot differences from new ones.

## Implementation order

Keep each verified move with its callers, tests, documentation and recovery path in one commit. Split independent moves into separate commits.

### 1. Freeze the evidence

Pin the implementation base, merge base and supported deployed controller. Save the current case inventory, ownership audit, direct obligations, active assignments and proposed results for every tracked path. Keep the [Phase 15 cohorts](15-affected-modules.md#matched-comparison) identifiable through renames. Capture command, signing, archive, catalog and HTML examples before moving code.

### 2. Teach the convention once

Start at [repository discovery](../../Tools/repository.py). Use the same path facts for the comparison, language boundary checks, isolation tests, fixture lists, live policy, native overlap guards and setup. Keep supported historical paths readable. Update the Python and Ruby boundary guards, including [isolated exports](../../Tools/Tests/Support/isolated.py) for private siblings and `.inputs.txt` lists beside their readers.

Verify the [policy input list](../../Tools/CI/Sources/ci_declarations.py), runner-specific loader exceptions and group shortcuts on both layouts. Merely discovering a module must never authorize a narrower live route. Exercise a new bilingual family without adding a routing entry. Include duplicate basenames, an illegal sibling import, a legitimate shared helper, a future glob match and a missing module whose siblings still pass.

### 3. Extract the four shared interfaces

Separate Registry, NativeGraph, ToolRunner and the Pages site registry first. ToolRunner includes discovery and execution. Keep Testing selection separate from graph reading and test execution. Move command tests with Selection or extract `SelectionCommandFixture` from its test case file. Split or share `installer_source_fixtures.py` before Registry and Distribution become separate owners.

Migrate commands, explicit imports, sparse checkouts, observations and declared inputs together. Check that editing each policy interface still forces full validation on either layout. Keep root commands thin. Test help, errors and child status from outside the checkout with a minimal environment. Check that package initializers do not import controllers. Remove the broad CI, Testing, Pages and InstallerKit production cycle and show the surviving dependencies.

### 4. Move two archive responsibilities

Keep the [fake CircleCI server](../../Tools/Tests/Fixtures/circleci_distribution_fixtures.py) shared. Put archive requests and IPA builders with Distribution's private tests. Import the shared server in isolation and confirm it loads neither archive helpers nor InstallerKit's package initializer.

Move the archive assertions from the [old graph test](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_native_graph.py) to [Distribution](../../Tools/InstallerKit/Distribution/Tests/test_installer_dependencies.py). The original test passed the same commit twice to [archive planning](../../Tools/InstallerKit/Distribution/Sources/installer_dependencies.py), which deduplicates it. Use distinct last-release and previous-push commits. A pending app edit followed by an unrelated push must still trigger its archive. Assert one trusted package read across apps per head. Leave invalid attribution cases with Testing and record the group change.

### 5. Finish InstallerKit and the smaller splits

Apply the ownership table and both migration checks. Exercise [Where's stamp script](../../Apple/Apps/Where/App/Scripts/stamp-build-info.sh) against the moved `stamp-installer-info.sh`.

Separate Shared's Ruby file transaction from its Python CircleCI client, TLA manifest parsing from model execution, and shared Astro build support from lint and prototype commands. A transaction edit must still require the [RegionKit offline check](15-affected-modules.md#matched-comparison). Verify site consumers and PublicCommands smoke tests separately. Update [checker inputs](../../Tools/TLA/Manifest/Sources/tla_selection.py) so a parser or runner edit on either layout still selects every concern. A single concern edit keeps its named scope. Keep broad live coverage until narrower rules are proven.

### 6. Resolve the six dynamic loads

Give the three CircleCI tests for Mr Review, artifacts and JUnit conversion importable implementations behind their existing commands. Make the agent sync command load a normal Ruby implementation. Replace the installer dependency test's dynamic execution with an isolated import that still detects forbidden dependencies.

Verify the legacy signing controller in its own pinned unsigned process. Keep trust checks intact if compatibility still requires a special entry point. Verify that none of these six still widens every comparison on the migrated tree. Add a seventh unknown loader as a negative control. It must still widen coverage and explain why. Retain broad coverage for unresolved historical versions.

### 7. Repeat the comparison and hand off

Record remaining edges and exceptions with their readers. For example, distinguish a backup helper tested in isolation from a command that actually launches `./test`. Check real command imports beside lookalike text. Keep unresolved differences visible to the next phases.

## Acceptance and verification

- Compare `python3 -B -m Tools.Testing.tool_tests --list` before and after with an independent old-to-new case list. Require every original Python case and Ruby class/method exactly once, including the transferred case. Exercise named cases, whole groups, both full language runs and `python3 -m unittest discover -s .circleci/Tests`. Preserve fixture isolation, language setup and [historical receipt readers](../../Tools/CI/Sources/web_evidence.py). Check a deliberately missing case against expectations independent of discovery.
- Run `./test --audit-ownership --json`, representative `./test --explain PATH --json` previews, affected lint and `./check-agents`. Exercise base, head, index and worktree changes, additions, deletions, both sides of moves and mixed edits. Unknown ownership warns and widens. Invalid declarations, forbidden reads and proven omissions block. Check the two unsigned obligations and run `./test ToolsSnapshotTests --review` on a Mac. Use local fixtures for publication and signed operations.
- Run `mise exec -- npm run test:unit --workspace stuff-installer-site`. The [TypeScript test](../../Web/InstallerKit/tests/site-data.test.ts) imports both the example and its Python reader. Exercise a local installer build and combined offline Pages assembly. Run `mise exec -- ruby Apple/Apps/Where/RegionKit/Tools/generate-regions.rb --check` and verify the output is unchanged.
- On a Mac run `mise exec -- python3 -B -m Tools.CI.Tests.Support.compare_affected --json` and [repeat with a pinned base](../../Tools/README.md#comparing-affected-suites) via `--base SHA`. Match the frozen edits by identity and report new files separately. Count additional path/check pairs against the frozen assignments as well as current ones. Show fewer additional checks on matched inputs, the removed cycle, retained real readers and which fallback reasons disappeared. Show the effect of newly recorded preflight requirements separately. The modeled 46 is a hypothesis. Widening the active assignment or dropping a real reader cannot count as improvement.
- Account separately for all 215 unresolved paths, including overlap with additions. Distinguish proven extra coverage, required work and outstanding uncertainty. Preserve the Mosaic and Flyover comparisons. No known reader may disappear. Report production rules removed and added, exceptions, test inventory changes and remaining blocks to cutover. Hand [16](16-suite-assignment.md#refinement-trigger) the verified group requirements and evidence, including conservative coverage for unresolved cases.

## Recovery

Restore broad coverage immediately on a missing reader, stale HTML or uncertain controller. Revert the affected move with its consumers, retain a failing fixture and rerun the pinned comparison. Stop before assignment if a trust boundary, case or real obligation is lost. Do not update snapshots to hide a migration difference.

## User stories and requirements

[US-01–03, US-06 and US-07](README.md#user-stories) use [R-18, R-22, R-24–25 and R-28](README.md#requirements). A new module should need only ordinary source, tests and real dependencies.

## Not required and explicitly avoided

[X-01–08](README.md#not-required-and-explicitly-avoided) apply. No new package manager, language parser, per-module CI list, job, test filter or provider authority. Leave existing Apple, SwiftPM, npm, GIS, host and model boundaries intact. The broader [app policy redesign](README.md#q-13) stays deferred.

## Decisions and revisions

December 23. [Q-28](README.md#q-28) establishes the module and group distinction. The exact module names are proposed. A simpler arrangement is acceptable if it demonstrates the same boundaries and coverage.

## Progress

- [x] Freeze evidence and verify discovery.
- [x] Separate shared interfaces, archive tests and product responsibilities.
- [x] Resolve dynamic loads and verify both migration risks.
- [x] Compare coverage and hand off remaining uncertainty.

## Execution record

December 23. The owner authorized execution from the reviewed revision at `bcf278955`. No feedback was pending on #814.

### Baseline and discovery

At `bcf278955` the [comparison](../../Tools/README.md#comparing-affected-suites) covered 4,617 paths, one more plan page than in 15. The 47 inputs still added 420 checks, 215 had unreconciled readers and six loads widened every comparison. The audit showed 189 gaps, 83 global inputs and zero violations. Discovery listed 1,215 Python and 162 Ruby tests. The nine offline catalogs generated fixture SHA-256 `f9e06371df17e21104b2263b90da75f71a7b8bcb3e5012cb3ca56f4b1aa7fd30`.

The discovery and preflight change passed 142 tests across the runner, classification, native overlap, comparison and privacy suites. The Mac audit and real working diff comparison passed. The fixtures include a missing module beside a runnable sibling and an omitted controller in a mixed edit.

### Matched comparison

On December 23 the Mac [replayed each tracked file](../../Tools/README.md#comparing-affected-suites) on `bcf278955` and [`e63fee0a9`](https://github.com/kyleve/Stuff/commit/e63fee0a9681e99f70f89c9c466b6f3f85d56eca). An additional check is a required language group, site check, bundle or direct check outside the original active assignment for that edit. Count each path and check together once, before fallback. All rows below use the same 4,617 original edits and frozen assignments. An edit counts equally whether it happens daily or once a year.

| Proposed requirements | Paths adding checks | Additional checks | Groups for `signing_preflight.rb` |
| --- | ---: | ---: | ---: |
| Before the moves | 47 | 420 | 11 |
| After, matching each original to one destination | 24 | 33 | 3 |
| After, combining the destinations of split files | 26 | 39 | 3 |

**Use the last row.** It includes 381 fewer path/check pairs (91%) and preserves checks for code that left the original file. Six of the 39 are the deployed and proposed unsigned results for three inputs previously missing that coverage in the comparison. Those inputs are `Fastfile`, the stamp script and the InstallerKit package initializer. The [46 in the design](README.md#why-does-signing-reach-architecture) was an estimate. These are measurements of proposed work. They establish neither safe skips nor time or credit savings.

To reproduce, save the two `compare_affected --json` reports and the two case lists. Start with unchanged paths and `git diff -M25% --name-status bcf278955 e63fee0a9`. Match the remaining moved `test_installer_setup.inputs.txt` by unique basename. Expand the proposed reasons for each destination using [the comparison's child checks](../../Tools/CI/Tests/Support/compare_affected.py) and subtract the original row's `active.coverage`. For the conservative row, first combine the requirements of these 16 splits.

| Original input | Include with the retained or renamed file |
| --- | --- |
| Native graph tests | App ownership, graph tests, shared native manifests and the Distribution archive case |
| Selection tests and Pages build tests | Their extracted command fixture and site registry tests, respectively |
| Update feed and GitHub releases | Catalog parsing and installation rules, respectively |
| Both shared distribution fixtures | Private archive builders |
| TLA checker and its tests | Manifest parser and its tests |
| Agent sync and three CircleCI commands | Their four implementations |
| Region release, agent sync and TLA command tests | Their three fixture lists |

Only the graph test split and JUnit command split add checks to the single-destination count. The former adds Architecture, CI, lint and both InstallerKit languages. The latter adds PublicCommands. The other 33 consist of 20 PublicCommands checks for InstallerKit inputs, both Icons languages for the package initializer, Pages for website preview, four checks for `GroupedTestSuites.swift` (CI, Flyover, PublicCommands and lint), and the six unsigned results.

Against **current** assignments the one-to-one comparison adds 27 checks on 23 original paths. The other 48 paths include the extracted catalog and JUnit implementation, each adding PublicCommands. Across all 4,665 current files, 25 paths add 29 checks. Of these, 23 checks come from PublicCommands. Its [contract](../../Tools/PublicCommands/Tests/public_command_contract_test.rb) launches real commands, including `install` and `flaky`. Keep the tests together. The exact coverage for every module in the group can be broader than the command exercised.

### What changed in the graph?

[Repository discovery](../../Tools/repository.py) recognizes a group and up to one named module above `Sources`, `Tests`, `Resources` or `Fixtures`. Production imports propagate between modules. A test import adds the whole group and stops. A private sibling import fails. Shared support and examples have explicit readers. Discovery, setup and isolation use the same layout. There is no list of five InstallerKit modules in the selector.

- [Signing](../../Tools/InstallerKit/Signing) reaches InstallerKit, Pages and PublicCommands, plus both unsigned checks. [Archives](../../Tools/InstallerKit/Distribution/Sources/circleci_archive.py) use signing profiles. [Pages tests](../../Tools/Pages/Tests/test_publication.py) read Distribution. The [builder](../../Tools/Pages/Sources/build.py) also imports the authenticated feed when asked for a published catalog. Offline assembly imports neither Distribution nor Signing. Architecture still reads [NativeGraph](../../Tools/Testing/NativeGraph), which no longer changes when signing does.
- The [website case](../../Tools/InstallerKit/Website/Tests/test_installer_update_site.py) selects only InstallerKit in both the live preview and the comparison. It keeps both languages and their setup. It leaves the HTML key unchanged and cannot trigger an unrelated archive. A pending app change still triggers its archive. The [shared example](../../Tools/InstallerKit/Website/Fixtures/installer_update_fixtures.py), artwork and renderer still invalidate the HTML.
- [FileTransaction](../../Tools/Shared/FileTransaction/Sources/.ciconfig) retains offline RegionKit regeneration. The CircleCI client no longer inherits it. TLA manifest, Astro launcher and CI policy checks recognize both layouts. A parser change keeps all model concerns. A single concern stays scoped.
- Traversing [the direct links](https://github.com/kyleve/Stuff/blob/c28f39d945b9cc946fc6447c7542769ebe9e4e31/Tools/CI/Sources/ci_affected.py) on the two pinned trees found 23 then 40 distinct product-to-product pairs. The cycle through CI, Testing, Pages and InstallerKit is gone. Including command paths reveals a small compatibility loop. [The old entry point](../../Tools/InstallerKit/signing_workflow.rb) loads Signing's workflow and [preflight](../../Tools/InstallerKit/Signing/Sources/signing_preflight.rb) loads that entry point from the selected controller. Traversal visits each once. Keep this shim while deployed controllers need it.

The implementation through `e63fee0a9` adds 219 net tooling lines, including 70 in CI sources, and 588 net test lines by `./pr-change-counts` and a scoped Git diff. Common layout rules, sibling isolation, controller coverage and old-path compatibility add code. The six dynamic loads are gone on the new tree. The live reader scanner, historical paths and comparison still coexist. No new jobs, test filters or provider permissions.

### Remaining coverage differences

An added check and an unexplained omission can occur on the same edit. The original 215 unresolved paths all still widen. Of these, 26 also added checks before the moves and 13 still do in the conservative comparison. No unresolved row authorized a skip.

| Unreconciled inputs on the new tree | Paths | What to check before narrowing |
| --- | ---: | --- |
| Original Subway Mosaic tests | 29 | Preserve the Pages integration rule until the actual assembly reader is verified. |
| Original chains containing an inferred link | 170 | Separate real imports and launches from examples written to a temporary checkout. |
| Original direct, site and integration differences | 16 | Keep positive evidence including every Flyover manifest reader. |
| Other matched edits | 14 | Reconcile eight InstallerKit inputs, Where's stamp, Fastlane, two Pages sources, the transaction declaration and web lint against the previous readers. |
| Extracted implementations | 6 | Check the catalog, agent sync, manifest parser and three CircleCI helpers against their actual launchers and setup. |
| Total | 235 | All retain broader coverage. |

Of these 235, 19 also need additional checks against current assignments. Another seven Flyover viewer tests intentionally require only their site in the comparison. Viewer production, exporter and shell check changes still require simulated export. Preserve both comparisons through [cutover](17-selection-cutover.md).

For example, the [backup test](../../Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb) calls helpers to check counts, names and asset bytes. The [verification command](../../.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb) actually invokes `./test --only`. A test importing the helpers proves no such launch. Similarly a temporary checkout can contain a path identical to a real test. The [module tests](../../Tools/CI/Requirements/Tests/test_ci_affected.py) compare a lookalike with actual imports. The old scanner treated the new move fixture as a CI reader of a real website test. Giving that example its own name removed the spurious live reader without changing the scanner.

### Verification and review

- The Mac audit reported 197 native ownership gaps, 85 global inputs and zero violations. Three new input lists, three support or fixture files and three command implementations entered the gap list. The installation rules left it. The manifest parser and Mr Review runner became global inputs. The comparison widens 370 of 4,665 rows for at least one reason, down from every row. Neither run reported an active error or a violation. The real change with `--base bcf278955` still widens for all six historical loads. An unknown dynamic loader also widens in isolation.
- Matched all 1,377 original case IDs exactly once using the move inventory and class/method names. 362 IDs changed. Only the archive case moved groups, from Testing to InstallerKit. The final inventory has 1,230 Python and 163 Ruby cases, up 16. The full runs passed 1,227 Python and 163 Ruby cases. Three subsequent Python cases passed in focused runs. Named and group execution, bilingual discovery, missing cases, sibling isolation, staged moves, historical origins, offline fixtures and 89 CircleCI tests passed. So did lint, shell and guidance checks, four InstallerKit TypeScript tests, local installer and combined offline Pages builds, TLA runner and manifest tests and RegionKit regeneration (385 geometry files and 79 nodes).
- Ran `./ide --no-open` and both unsigned checks against the same generated source using the deployed `04ee60039` and proposed controllers. Both validated Where. Review found that running the proposed fixture twice could still satisfy the Mr Review checks. Each process now proves its exact app list. Substituting the same controller twice failed as expected. The workflow tests assert the validator path, result ID and checkout arguments together. All 51 workflow tests and 222 Python and 29 Ruby InstallerKit tests passed. No signing, publication or external mutation was exercised.
- The nine offline catalogs produced identical 19,340,227-byte snapshot inputs. `./test ToolsSnapshotTests --review --record never` passed. The usual simulator reproduced Phase 15's iPad index difference, 0.455% of pixels with maximum channel delta 64. Running `bcf278955` and `697d653cf` on the same separate simulator produced identical difference reports, including nine iPad index pixels at delta one. No reference changed. The cause of the simulator variation remains unknown.
- Independent correctness, architecture, simplicity and test-design reviews covered the moves and their callers. Review caught archive work from a moved private test, a group named `Apple` misclassified as a host path and the two-controller test weakness. The fixes keep native overlap checks, verify different last-release and previous-push histories, use the checkout path to identify the group and remove a one-call Pages adapter. Both comparison counts were unchanged after strengthening the controller tests. Hosted results belong to [#814](https://github.com/kyleve/Stuff/pull/814).

## Resume point

Refine [16](16-suite-assignment.md#refinement-trigger) from the measured groups, direct results and unresolved cases above. Preserve broader assignments while comparing. The owner has authorized execution through 15b only.

## Outcome

[Phase 15b on #814](https://github.com/kyleve/Stuff/pull/814) separates production modules from whole test groups. [Review the implementation](https://github.com/kyleve/Stuff/compare/bcf2789550bc097ebfe52ade3a4d6e01d323bd05...e63fee0a9681e99f70f89c9c466b6f3f85d56eca). The proposed graph no longer widens every input. The existing scheduler remains in charge.
