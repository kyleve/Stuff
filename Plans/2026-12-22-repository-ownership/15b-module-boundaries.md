# 15b — Standardize module boundaries

- Status: executing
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

Moving all of signing to a new directory alone left the [modeled count](README.md#why-does-signing-reach-architecture) unchanged. The archive uses signing profiles. Pages needs to read a catalog, but the current reader also imports the code that publishes one. Give readers smaller interfaces.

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

The [live classifier](../../Tools/CI/Sources/ci_changes.py) can return on a tool shortcut before considering preflight. A moved signing file can look like an ordinary tool edit. The [comparison](../../Tools/CI/Sources/ci_affected.py) also needs independent requirements for the deployed controller and the proposed controller.

1. Exercise a real two-commit move with the old controller on the base. Classify old and new signing inputs, wrappers and dependencies before a tool shortcut. A tools-only decision cannot carry a valid preflight flag and would skip the [macOS job](../../.github/workflows/ci.yml). Verify the live outputs keep a native or full route with `run_native` and `run_installer_preflight` true on a signing-only PR. Check the job condition and both commands, then repeat with a mixed edit.
2. Exercise the [old controller entry point](../../Tools/InstallerKit/signing_workflow.rb) as well as the moved implementation. Keep the current unsigned validator capable of reading the old two-file descriptors and the new registry. Load each signing workflow from its pinned controller against the same generated PR source. Preserve the descriptor checks and never load the PR's Fastfile or Gemfile in a privileged job.
3. Require distinct [installer:deployed and installer:proposed](../../Tools/CI/Sources/ci_suites.py) results. Remove one obligation at a time, including when another path supplies it. The guard must identify the omission on the original path before aggregation or fallback can hide it.

### Website snapshot

The [HTML cache](../../.circleci/installer_snapshot_fixture.py) excludes only the old InstallerKit test root. Check cold rendering and cache reuse against actual renderer inputs. A nested private test must leave the key unchanged. A shared example, registered icon or renderer change must invalidate it and retain the snapshot. Keep conservative inputs until the shared input list proves complete.

A missing input cannot authorize reuse. A stylesheet read only on main can require a check while the HTML still comes from the PR head. Compare output bytes and distinguish existing snapshot differences from new ones.

## Implementation order

Keep each verified move with its callers, tests, documentation and recovery path in one commit. Split independent moves into separate commits.

### 1. Freeze the evidence

Pin the implementation base, merge base and supported deployed controller. Save the current case inventory, ownership audit, direct obligations, active assignments and proposed results for every tracked path. Keep the [Phase 15 cohorts](15-affected-modules.md#matched-comparison) identifiable through renames. Capture command, signing, archive, catalog and HTML examples before moving code.

### 2. Teach the convention once

Start at [repository discovery](../../Tools/repository.py). Use the same path facts for the comparison, language boundary checks, isolation tests, fixture lists, live policy, native overlap guards and setup. Keep supported historical paths readable. Update the Python and Ruby boundary guards, including [isolated exports](../../Tools/CI/Tests/Support/isolated.py) for private siblings and `.inputs.txt` lists beside their readers.

Verify the [policy input list](../../Tools/CI/Sources/ci_declarations.py), runner-specific loader exceptions and group shortcuts on both layouts. Merely discovering a module must never authorize a narrower live route. Exercise a new bilingual family without adding a routing entry. Include duplicate basenames, an illegal sibling import, a legitimate shared helper, a future glob match and a missing module whose siblings still pass.

### 3. Extract the four shared interfaces

Separate Registry, NativeGraph, ToolRunner and the Pages site registry first. ToolRunner includes discovery and execution. Keep Testing selection separate from graph reading and test execution. Move command tests with Selection or extract `SelectionCommandFixture` from its test case file. Split or share `installer_source_fixtures.py` before Registry and Distribution become separate owners.

Migrate commands, explicit imports, sparse checkouts, observations and declared inputs together. Check that editing each policy interface still forces full validation on either layout. Keep root commands thin. Test help, errors and child status from outside the checkout with a minimal environment. Check that package initializers do not import controllers. Remove the broad CI, Testing, Pages and InstallerKit production cycle and show the surviving dependencies.

### 4. Move two archive responsibilities

Keep the [fake CircleCI server](../../Tools/Tests/Fixtures/circleci_distribution_fixtures.py) shared. Put archive requests and IPA builders with Distribution's private tests. Import the shared server in isolation and confirm it loads neither archive helpers nor InstallerKit's package initializer.

Move the archive assertions from the [graph test](../../Tools/Testing/Tests/test_native_graph.py) to Distribution. Today it passes the same commit twice to [archive planning](../../Tools/InstallerKit/Sources/installer_dependencies.py), which deduplicates it. Use distinct last-release and previous-push commits. A pending app edit followed by an unrelated push must still trigger its archive. Assert one trusted package read across apps per head. Leave invalid attribution cases with Testing and record the group change.

### 5. Finish InstallerKit and the smaller splits

Apply the ownership table and both migration checks. Exercise [Where's stamp script](../../Apple/Apps/Where/App/Scripts/stamp-build-info.sh) against the moved `stamp-installer-info.sh`.

Separate Shared's Ruby file transaction from its Python CircleCI client, TLA manifest parsing from model execution, and shared Astro build support from lint and prototype commands. A transaction edit must still require the [RegionKit offline check](15-affected-modules.md#matched-comparison). Verify site consumers and PublicCommands smoke tests separately. Update [checker inputs](../../Tools/TLA/Sources/tla_selection.py) so a parser or runner edit on either layout still selects every concern. A single concern edit keeps its named scope. Keep broad live coverage until narrower rules are proven.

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
- [ ] Separate shared interfaces, archive tests and product responsibilities.
- [ ] Resolve dynamic loads and verify both migration risks.
- [ ] Compare coverage and hand off remaining uncertainty.

## Execution record

December 23. Started from the reviewed revision at `bcf278955`. No feedback was pending on #814.

### Baseline and discovery

At `bcf278955` the [comparison](../../Tools/README.md#comparing-affected-suites) covered 4,617 paths, one more plan page than in 15. The 47 inputs still added 420 checks, 215 had unreconciled readers and six loads widened every comparison. The audit showed 189 gaps, 83 global inputs and zero violations. Discovery listed 1,215 Python and 162 Ruby tests. The nine offline catalogs generated fixture SHA-256 `f9e06371df17e21104b2263b90da75f71a7b8bcb3e5012cb3ca56f4b1aa7fd30`.

The discovery and preflight change passed 142 tests across the runner, classification, native overlap, comparison and privacy suites. The Mac audit and real working diff comparison passed. The fixtures include a missing module beside a runnable sibling and an omitted controller in a mixed edit.

## Resume point

Integrate the four shared interfaces, test transfers and remaining loaders. Compare with the frozen inputs before handing off to 16.

## Outcome

Pending execution.
