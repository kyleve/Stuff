# 13 — Give shared inputs and checks an owner

- Status: complete
- Depends on: [12 · CI configuration](12-ci-configuration.md)
- Shared context: [Selection pipeline](README.md#how-a-change-reaches-a-runner)

## Deliverable

Editing one Flyover example can break Swift, Python and TypeScript tests. Today a source search has to recognize how each test opens the file. A contributor should be able to see those three consumers at the fixture and get a useful failure if a required relationship disappears.

Keep tests, builds and publication separate. Building the installer should still work if the editor's build fails. Publishing an incomplete Pages site must fail. A successful deployment cannot stand in for a test result.

Use [one clear entry point per task](README.md#what-should-a-command-do). For the installer or editor, use its workspace `build` script. Use Pages to assemble those sites. The workflow adds the published Flyover atlases before upload. For a Flyover atlas, use `./flyover export`. Keep implementation helpers internal. Revise existing instructions and examples to teach the chosen path.

Phase 13 stops running regressions inside exports and separates the builds. Keep current test coverage in ordinary validation. A moved check needs a working replacement in the same change. Narrowing the checks a PR requires waits for the [Phase 17 cutover](17-selection-cutover.md).

## What is a module?

Use the unit a contributor can build or test together. SwiftPM and Tuist own targets and bundles. An npm workspace can provide a library or run a site. One tool group can contain both Python and Ruby. A TLA+ concern includes its manifest, models, configurations and helpers. A test suite may read another module without creating a production dependency.

Prefer the owner's existing metadata. For example, Tuist already bundles [the Flyover example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json). Its directory needs only two additional readers, the Flyover tool tests and the viewer unit suite. Changing the example selects all three. Editing the viewer test alone need not reach the Swift bundle.

A declaration can name a consumer, but its absence proves nothing. Before trusting a boundary, remove the declaration while leaving the actual read in a test fixture. Require a check independent of the proposed selection to reject that change or retain broader coverage. For example, run a real consumer with only its permitted inputs staged. A new relative import across sites must likewise fail a boundary check or retain existing reader discovery. If a dynamic path cannot be checked reliably, record the gap and keep the wider run.

### What would prove a declaration works?

The current scanner already finds the Flyover example. A green example alone could hide a broken declaration reader. Add a second fixture with a Markdown input and two declared consumers that the scanner cannot find. Keep the declaration unchanged while editing only the input. Require the named tool group and website suite in local and hosted decisions, with the declaration as the reason. In a second copy without that declaration, its reason must disappear. A conservative run may still include both consumers.

Today [hosted classification](../../Tools/CI/Sources/ci_changes.py) projects additional suites only into generator flags. [Local selection](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py) loads declarations before adding some divergent trees. In step 2 collect additions from all relevant trees before any documentation or reuse shortcut, even outside `Web/`. Pass the union to tool and web setup, local commands and independent coverage checks. Do not send site or tool names through generator flags.

## Should each tool become a package?

A private package could tell us what a tool depends on. A shared checkout might still make an undeclared dependency available. Requiring the package manager to run before classification would also add setup even for a documentation edit.

Use [the existing addition fixture](../../Tools/CI/Tests/test_tool_consumers.py). Its files contain import snippets. Add real test cases and runnable Reader entry points in both languages for the trial. Probe supplies a value. Reader imports it in Python with `from Tools.Probe.Sources.value import value`. Add the equivalent Ruby dependency and a private helper for each group's tests. Remove Reader's declared dependency on Probe while leaving its imports intact. If an unrestricted checkout still lets Reader run, the boundary check must catch the missing declaration before CI skips Reader.

Limit [the trial](README.md#q-22) to one working day, these two groups and two variants in temporary checkouts.

| Variant | What to establish |
| --- | --- |
| Current layout | Use ordinary modules, language tools and additive declarations. Record how Reader is found, where the boundary is checked and what the existing scanner still does. |
| Private packages | Use Python project metadata with a local workspace dependency and a Bundler path gem. Try the same two languages and commands with the dependency declared, then removed while still imported. |

Start clean and repeat with the checkout on the search path. Compare the discovered groups, production and test dependencies, steps before the first command, installations, files maintained and production logic that could actually disappear. Run `mise exec -- ruby Tools/PublicCommands/Tests/public_command_contract_test.rb` before moving the contract. From outside the checkout, invoke both Reader entry points with the documented setup for each variant. Exercise normal Mac development and dependency-free Linux classification with pinned historical data. Never execute a gemspec, setup hook or a package script to inspect a proposed tree. Keep the GIS environment separate.

Record a result per language. Recommend expansion only if the mutation is caught, the tools run with documented setup, a clean checkout can classify changes before setup, and maintained discovery logic shrinks after counting metadata and setup. Record a negative result if a requirement fails. If time or a missing environment prevents a comparison, record the untested case and keep today's layout and conservative checks. Either outcome can finish the trial. Remove prototypes, temporary locks and environments. A rollout needs its own decision before [14](14-repository-inventory.md) relies on package metadata.

## Publishing a fourth site

Before Phase 13, InstallerKit [built Subway Mosaic](https://github.com/kyleve/Stuff/blob/e90c1d854fcd18058e636db3d4b8c95fca25e64d/Tools/InstallerKit/Sources/installer_update_site.py). A fourth site alongside the installer, editor and Flyover would need to change another product's code to join the deployment. Put assembly and the tests for a complete publication in a small Pages tool group. Each site owns its own renderer.

For example, a fourth workspace could opt in to Pages with the public directory `guide/` and its standard npm `build` script. Pages supplies the public base URL and a private output directory. Check the resulting `index.html` and asset links under both `/Stuff/guide/` and `/guide/`. The site gets no publication credentials. A library or preview that has not opted in publishes nothing.

| Contribution | Owner and input |
| --- | --- |
| Install pages, update feed, manifests and assets | InstallerKit renders the current catalog, including the valid empty first release. |
| `subway-tile/` and future ordinary sites | Each workspace builds at its registered path relative to the feed directory. |
| `flyover/` | Flyover supplies its latest complete published atlas when available. A Pages build never starts a new app capture. |

Build the full publication each time. The [nine successful runs](README.md#what-gets-published-together) spent a median three seconds rendering the installer and editor together. The catalog and atlas can change without a commit. Reuse would need identities for those inputs as well as the code. Time each contribution before revisiting that tradeoff. Ordinary PRs still select affected suites.

### Who builds each output?

The [previous installer command](https://github.com/kyleve/Stuff/blob/e90c1d854fcd18058e636db3d4b8c95fca25e64d/Web/InstallerKit/README.md#production-build) also built Subway Mosaic. Preserving that behavior would make every new site's dependencies and failures part of an installer build. [The owner chose](README.md#q-23) to change its output. Use the workspace's `build` script with a local catalog and explicit output directory. It can keep delegating to the existing renderer. Keep help available without setup. There is no compatibility wrapper for the combined build.

| Request with the same local catalog | Output after the change |
| --- | --- |
| Installer workspace `build` script, backed by `installer_update_site` | Installer pages, feed, manifests and assets only. No editor, Flyover or Pages discovery. |
| `python3 -m Tools.Pages.Sources.build` | Installer plus the editor and other registered ordinary sites. Reuse the installer renderer. A site never calls Pages. |

The Pages command accepts the same `--catalog`, `--repository`, `--feed-url` and `--output` arguments. Callers expecting `subway-tile/` switch to Pages. For example, from the repository root with an existing local catalog and two new output paths, compare these builds. Neither launches regression tests.

```sh
mise exec -- npm run build --workspace stuff-installer-site -- \
  --catalog "$CATALOG" --repository kyleve/Stuff \
  --feed-url https://kyleve.github.io/Stuff/updates.json --output "$INSTALLER_OUTPUT"
python3 -m Tools.Pages.Sources.build \
  --catalog "$CATALOG" --repository kyleve/Stuff \
  --feed-url https://kyleve.github.io/Stuff/updates.json --output "$PAGES_OUTPUT"
```

Keep the existing two publication steps. The trusted workflow supplies `--published-catalog` to Pages. It reads the current feed through InstallerKit and stages the combined build. Then run [Flyover composition](../../Tools/Flyover/Sources/flyover_pages.py) against that tree. It requires `apps/index.html`, writes a landing page even before the first release and checks the final 1 GB limit. Test that step with a fake release service. Only a complete result can reach upload. Keep the returned release tag for retention after a successful deploy.

Move [the deployment-only flag](../../Tools/InstallerKit/README.md) `--published-catalog` to Pages. A retry of the old workflow can check out a newer main and invoke the old command. If InstallerKit still accepted that flag, the retry could upload an installer without the editor. Reject it with a message directing the caller to Pages before reading credentials or writing output.

### Why does capture use the test runner?

Flyover needs a running app for screenshots. [The exporter](../../Tools/Flyover/Sources/flyover_export.py) calls `./test --only` with the registered capture identifier. [The wrapper](../../test) starts its default host and architecture checks before the native filter takes effect. For Where this runs a simulated export inside the real export, followed by viewer units. The [command replay](README.md#what-does-a-flyover-capture-actually-run) shows which checks start before the native capture.

Publishing needs the capture, the right app and commit, the complete manifest, valid images and a checked release bundle. Keep those checks in production. Keep the simulated export, browser, unit, attribution and architecture suites in the validation pipeline. The Pages workflow consumes a verified release. It never initiates capture.

For both local export and daily capture, pass `--skip-host-tests --skip-architecture --only <registered identifier>` at the exporter's built-in `./test` call. Restrict this to artifact production. Preserve the existing `--only <identifier>` arguments for custom capture runners. Leave ordinary `./test` behavior intact. The shared snapshot scheme may still build other fixtures. This change isolates test execution.

## How does CI verify a conditional check?

In PR tests, [web verification](../../Tools/CI/Sources/web_evidence.py) expects every selected site to run every suite attached to it. It assigns the publication cases to Subway Mosaic. A fourth site could need the same check with no editor change. A viewer test edit should be able to run the Flyover units without an export. Neither case fits that rule.

Separate each site's own suites from shared integration checks. Preserve the whole required set through assignment. Use these examples as independent expectations for the proposed policy. Keep current coverage active for comparisons until 17.

| Edit | Required integration work after cutover |
| --- | --- |
| Only a viewer unit test | Viewer units including both loader cases. No shell export. |
| Viewer or exporter production code, or the shell check itself | Simulated export plus viewer units. No live app capture. |
| A fourth published site's production code alone | Pages checks alongside that site's checks. No need to select the editor to reach Pages. |
| Pages code alone, or Pages and editor production together | One Pages suite, including all discovered cases. The mixed edit also requires editor checks. |

At setup, use data from the pinned trees to require the suite. Never import test code to classify a PR. In the test environment, compare discovered cases with completed ones. Guard against a deleted suite. Use an independent fixture in the Pages tests to require evidence of the empty first catalog, custom domain and incomplete build behaviors. No CI list of test method names.

## Steps

From the repository root, take one verified commit per change below. Split independent moves further when helpful. Include callers, named tests, selection, observations and affected guidance with each move.

1. **Establish evidence.** Save the ownership audit, expected suites and setup for the edits below. For each command in scope, identify its caller, inputs, outputs and side effects. Flag surprising work and obsolete aliases. Run the bounded trial. Document which modules can be validated without executing candidate code. Keep trial code out of production.
2. **Allow additional consumers.** Extend [declaration validation](../../Tools/CI/Sources/ci_declarations.py) compatibly. Version 1 names native bundles. Version 2 adds generator suites. Add the smallest data-only form for discovered tool groups and website suites. Validate names against each tree's own registrations. Preserve inherited additions, both sides of a move, full checks on policy edits (including the new policy readers) and rejection of invalid or linked declarations. No commands, job names or removals. Connect the Flyover fixture and test the missing-reader case.
3. **Put the nine catalogs with InstallerKit.** Move [the builders](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Fixtures/installer_update_fixtures.py) to `Tools/InstallerKit/Tests/Fixtures/`. Keep one source for the preview, Python tests, TypeScript and [snapshot generator](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py). Update the [native input mapping](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py) and [HTML digest](../../.circleci/installer_snapshot_fixture.py) together. The latter excludes ordinary InstallerKit tests. Add shared paths to the resolved digest input set after the Git exclusion. Another positive path in the same Git query would still be excluded. Use [registered artwork](../../.github/installer-apps.json) for both selection and rendering inputs, preserving optional apps and monograms.
4. **Move viewer tests to the viewer.** Port both [loader cases](../../Web/Flyover/tests/load-atlas.test.ts) to the site's `tests/*.test.ts` discovery. Update [the shell test](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh), local invocation and [observed children](../../Tools/CI/Sources/ci_observation.py) together. Replace the separate loader result with evidence from the unit suite. Running the shell check on its own must still run viewer units. Daily publication retains real capture. Apply the [evidence migration](#changing-what-the-verifier-expects) with this move and again when moving Pages.

   Separately, isolate [both capture paths](#why-does-capture-use-the-test-runner) at their common caller. Update [export tests](../../Tools/Flyover/Tests/test_flyover_export.py), [command fixtures](../../Tools/Testing/Tests/test_xcode_command_contracts.py), the shell runner contract, `./test --help` and [test guidance](../../.agents/skills/running-tests/SKILL.md#architecture-and-host-checks). The exception applies to producing an artifact. Normal test runs still own those checks. This split can land with the new coverage in 13. It does not depend on changing affected selection.

5. **Give Pages one assembly command.** Add `Tools/Pages/Sources/`, adjacent tests and module docs. Introduce the editor's workspace build and [Pages command](#who-builds-each-output) alongside the live path. Keep the existing caller functional until step 6. Discover opted-in sites from validated npm metadata. Use the standard build script and guard against test or publish hooks in the build lifecycle. Keep catalog and atlas access in trusted steps. Pass only needed inputs and environment to all renderers, including InstallerKit. Validate each output before reading bytes. Reject links, unsafe or overlapping paths, collisions, missing output and failed builds before the final rename.
6. **Connect the existing workflow.** Switch [the build job](../../.github/workflows/installer-pages.yml) to Pages without changing its identity, main and dispatch gates, concurrency, one install, upload by attempt, freshness checks or post-deploy retention. In the same commit, remove the editor and deployment flag from the InstallerKit command. Migrate the deployment tests to Pages, including catalog read failures, retired history, the two named publication checks and the incomplete-editor case. Keep installer rendering and feed tests with InstallerKit. Update the tool and workspace instructions. Migrate local, hosted and weekly evidence in that commit. Keep InstallerKit-only previews and snapshots independent of other sites.
7. **Remove repeated ownership rules.** Use [RegionKit's folder rule](../../Apple/Apps/Where/RegionKit/Tools/Boundaries/Inputs/.ciconfig) for offline generation and [the compiler source list](../../Apple/Apps/Where/RegionKit/Tools/Artwork/sources.json) for Swift. Keep conversion, shared `tiny_wkb.rb`, European data and shipped resources covered. Move concern naming and path validation from [CI paths](../../Tools/CI/Sources/ci_paths.py) to TLA. Keep each existing manifest and its expected failures. Separate public command contracts from unrelated Shared checks without losing any cases.
8. **Remove circular imports before following modules.** Trace CI, Testing, InstallerKit and TLA imports again. Let domain owners expose facts such as registered artwork. Factor reusable tree and documentation predicates into [repository facts](../../Tools/repository.py). [Archive planning](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_dependencies.py) must obtain native facts without importing local selection or CI routing. Pass discovered registrations into declaration validation. Keep provider routing and local runner policy downstream of these facts. Record any cycle that remains for conservative treatment in [15](15-affected-modules.md). Avoid a new bucket of unrelated shared helpers.

### Changing what the verifier expects

For steps 4 and 6 update [routing](../../Tools/CI/Sources/ci_routing.py), [suite projection](../../Tools/CI/Sources/ci_suites.py) and [web selection](../../Tools/CI/Sources/web_selection.py) together. Remove the assumption that running InstallerKit covers Pages. Assign the Pages suite to Tool Tests when selected there, otherwise to the existing web worker. Include its npm setup either way.

Version the changed web record. Keep ordinary site suites complete, with separate requirements for shell export and shared publication. Update [checkout validation](../../Tools/CI/Sources/web_worker.py) and the [GitHub verifier](../../Tools/CI/Sources/ci_web_verifier.py) together. Reconstruct requirements from the pinned change and inventory, independently of the assigned rows. Reject a missing or duplicate obligation, a different attempt or a conflicting empty assignment. A full run includes all integration checks. Keep version 1 readable for [historical reports](../../Tools/Reports/Sources/ci_cost_web.py). Old evidence cannot satisfy a new assignment.

## Acceptance and verification

Use temporary Git histories and local catalogs and atlases. Install the pinned tools and run `mise exec -- npm ci` in the verification checkout. Follow [Flyover](../../Web/Flyover/README.md) and [Station Type](../../Web/SubwayMosaic/README.md) for Playwright and Git LFS prerequisites. Use a fresh editor preview and stop it even on failure. The GIS runner prepares its own temporary Python environment. No live publishing. Compare each preview with `./test --explain PATH --json` and the audit with `./test --audit-ownership --json` on a configured Mac. Run the affected group checks at each step, then the combined checks below. Include the new Pages group once discovered.

```sh
python3 -m Tools.Testing.tool_tests --group CI --group Testing --group Shared --group Reports --group InstallerKit --group Flyover --group Web --group RegionKit --group TLA --group Pages
python3 -m unittest discover -s .circleci/Tests
./tla-check --list
./tla-check
mise exec -- npm run check --workspace Web/Flyover
mise exec -- npm run check --workspace Web/InstallerKit
mise exec -- npm run check --workspace Web/SubwayMosaic
bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh
mise exec -- npm run test:unit --workspace Web/Flyover
mise exec -- npm run test:unit --workspace Web/InstallerKit
mise exec -- npm run test:unit --workspace Web/SubwayMosaic
mise exec -- npm run test:browser --workspace stuff-flyover-site
./prototype build Web/SubwayMosaic
./prototype start Web/SubwayMosaic --port 4397
mise exec -- npm run test:browser --workspace stuff-subway-mosaic
./prototype stop Web/SubwayMosaic
mise exec python@3.12 -- python -B Apple/Apps/Where/RegionKit/Tools/Boundaries/Sources/run_tests.py
mise exec -- ruby Apple/Apps/Where/RegionKit/Tools/generate-regions.rb --check
./test ToolsSnapshotTests --review
./test FlyoverTests
./test RegionKitTests
./sync-agents
./check-agents
./shellcheck
mise exec -- npm run lint
```

For the two capture paths use the built-in runner. Leave `FLYOVER_CAPTURE_RUNNER` unset so the fixture exercises `./test`. Extend the fake Xcode command to emit a [valid atlas](../../Tools/Tests/Support/flyover_test_support.py) in staging. Use one clean 40-character commit ID for both Git command forms, the atlas and daily bundle. Test the custom runner's two arguments separately.

| Requirement | Exercise | Required result |
| --- | --- | --- |
| R-22 | Run both Probe variants, delete the dependency, change only a private helper, then edit a production source. | Record which checks detect the missing edge, setup costs and deletable logic. No narrowing on an unproven boundary. |
| R-22 | Repeat the [declaration-only example](#what-would-prove-a-declaration-works) with the rule present only on the base tip, prospective merge or local index. Drop one assigned group. | The applicable comparisons include both consumers. No documentation shortcut or stale reuse loses them. An omitted consumer blocks validation. |
| R-22 | Edit the Flyover example. Rename it across a boundary. Remove a reader declaration and try an invalid name. | All three readers covered. Lost evidence widens or fails. Invalid names block. Loader cases execute under site discovery. Suppressing a required export fails verification. |
| R-22 | Regenerate all nine scenarios. Change a builder, unrelated test, each registered icon and a site style used by the installer. | Preview, website and native references agree. Each real HTML input changes the digest. A private test alone leaves it stable. |
| R-27 | Replay [the capture fixture](README.md#what-does-a-flyover-capture-actually-run) via local export and the daily worker. Compare with ordinary `./test --only` on the same identifier. Simulate a failed capture and corrupt atlas. | Each export requests the capture once with its directory and profiles. Neither runs the shell, viewer units, architecture or attribution. The ordinary test keeps its checks. Invalid output cannot replace a prior release. |
| R-23 | Build a fourth site in a fixture, using both URL bases, an empty and a populated catalog, with and without an atlas. Run every migrated case and add one by discovery. | No shared routing edits. One setup, timed builds, complete feed and asset links, one publication suite and one artifact. No token reaches an ordinary builder. |
| R-23 | Delete one original case before discovery, leaving the rest green. Separately, suppress a result after discovery. | The independent behavior check catches the first loss and the execution check catches the second. |
| R-23, R-27 | Run both [offline commands](#who-builds-each-output) with the same catalog and GitHub unavailable. Repeat with a broken editor build. Exercise the underlying Python module too. | Installer output stays identical with no editor directory. Only Pages attempts the editor and fails on its error. No regression suite runs during either build. |
| R-23 | In workflow fixtures, distinguish an absent catalog branch from a damaged catalog or failed fetch. | Only a verified first publication permits an empty catalog. A valid atlas tag reaches retention. |
| R-27 | Replay the previous workflow's exact `--published-catalog` command against the new checkout with a fake feed. Run the new workflow command against the checkout before Pages existed, simulating rollback. | Both incompatible pairs fail before fetching data or producing uploadable output. A fresh run with matching versions builds the complete site. |
| R-23 | Try duplicate mounts, traversal, links, missing index, partial writes, a fourth site exceeding the combined budget, stale retry and failed deploy. | No incomplete upload or stale deployment. No retention after a failure. |
| R-22, R-23 | Generate records for the [four cases](#how-does-ci-verify-a-conditional-check), full and empty runs. Test each Pages assignment route. Remove a child, duplicate it and substitute an old attempt in turn. | Valid records agree across both providers. Corrupt records fail. The weekly reader can still read earlier runs. |
| R-22 | Replace boundary data, edit the shared decoder, a compiler Swift input, a shipped resource, a concern helper and the model runner separately. | Offline check for the release, both generator checks for shared code, applicable native consumers, one whole concern for its helper and all concerns for runner edits. Compare current and historical concern paths in fixtures. Preserve isolated capture and expected failures. |
| R-22 | Replay the worktree cleanup edit and the command tests. Compare the group graph and deliberately omit one child. | The command contract checks the chosen interface, including help before setup. No lost tests or provider import from shared facts. Missing results fail. Record remaining conservative work. |

Review changed setup against [the tools contract](../../Tools/AGENTS.md). Run `./attribution` for any retained dependency change. Keep active documentation and plan links current through moves.

## Recovery

If a move loses a consumer or a receipt, retain broad execution and revert the move with its caller and evidence changes. Roll back the Pages caller and installer output change together so a deployment can never omit the editor. After a mismatched retry, start a fresh run with the matching workflow and checkout. Discard failed staging and restart from a fresh directory. Keep the last complete deployment intact. A retry must pass existing freshness checks. Stop for [protocol review](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) if deployment authority or retry ordering would change.

## User stories and requirements

[US-02, US-06 and US-07](README.md#user-stories) use [R-22](README.md#requirements) for enforceable module ownership. [US-02 and US-08](README.md#user-stories) use [R-23](README.md#requirements) for complete publication. [US-06 and US-08](README.md#user-stories) use [R-27](README.md#requirements) to separate a build from tests and deployment.

## Not required and explicitly avoided

[All existing exclusions](README.md#not-required-and-explicitly-avoided) apply. No repository-wide packaging migration, new TLA+ package manager, site output cache, public URL or signing change. The production selector stays in place.

## Decisions and revisions

December 22. [Q-16 through Q-21](README.md#q-16) record the owner's choices and the Pages recommendation. [Q-22](README.md#q-22) limits the package work to the comparison above. [Q-23](README.md#q-23) replaces the initial plan to keep the old combined installer output. [Q-24](README.md#q-24) confines both local export and daily capture to artifact production and validation. [Q-25](README.md#q-25) removes the assumption that every previous command spelling is a requirement.

## Progress

- [x] Capture the baseline and packaging evidence.
- [x] Verify shared inputs, the viewer test move, capture isolation and Pages assembly.
- [x] Verify generator, model and tool boundaries.
- [x] Review the completed change and record the implementation PR.

## Execution record

December 22. Starting at `e90c1d854` with 12 complete. At 21:48 EST the open #814 named the reviewed revision. Its conversation, inline and review APIs returned no feedback.

The Mac audit found 4,569 tracked paths, 165 gaps and no violations. A Reports test selected Reports alone. Worktree cleanup reached Environments and Shared. The Flyover example reached its native bundle, tool tests and viewer. The catalog builder reached CI, Flyover, InstallerKit, the installer workspace and native snapshots. These are coverage baselines, not promises that every extra reader is needed.

### Probe and Reader trial

With two groups, two languages and a private helper per test group, all eight helper edits stayed with their groups. Before setup the classifier read pinned Git trees with system Python 3.9.6 and site packages disabled on macOS. No Linux runtime was available. The public command contract passed both cases and 145 assertions. From an unrelated directory both ordinary Reader commands printed 7 using the source tree. One additive declaration named Reader. With it removed, qualified Python and relative Ruby imports still led to both groups and the coverage check rejected a missing Reader. Staging only declared inputs caught both missing dependencies.

| Trial | Files beyond sources and tests | Removing the production dependency |
| --- | --- | --- |
| Python, offline uv workspace with a non-editable Reader install | Root and two project files, 31 lines plus 25 lock lines | Sync succeeded. The isolated command and test failed. Source access masked the error. Qualified imports kept Reader selected. |
| Ruby, local Bundler path gems | Gemfile and two gemspecs, 24 lines plus 22 lock lines | Install succeeded. Isolated use failed. Source access masked the error. Even with a valid dependency, the scanner missed Reader after switching to `require 'value'`. |

All four tests passed with the checkout on the search paths even when the dependency was missing. Neither variant deleted production discovery logic. Keep ordinary tools and conservative coverage. Reading Python project metadata with the standard library would also require a newer interpreter at setup. Do not execute installation hooks or gemspecs to inspect a change. Removed the temporary packages, environments and locks.

### What changed on the same inputs?

| Edit or request | Before at `e90c1d854` | After at `68135e0ed` |
| --- | --- | --- |
| Reports test | Reports alone | Same group, no site or native suite |
| Worktree cleanup | Environments, Shared and three helper checks | Environments and PublicCommands. Both command tests still pass all 145 assertions. |
| Flyover example | A source search found the additional readers | The [fixture declaration](../../Apple/Shared/Flyover/Tests/Fixtures/.ciconfig) names both. The original reader check still finds them. FlyoverTests, Flyover tools and viewer checks run. |
| Viewer loader case | Started by the shell, separate CI result | Discovered with 17 viewer units. Current validation keeps the shell. The comparison omits it for a viewer unit edit alone. |
| Same Where capture | Three architecture operations, simulated export, viewer units and attribution before capture | One capture with the registered identifier through both the local and daily paths. Ordinary filtering retains the checks. |
| Same local catalog with a failing editor | Failed combined build | Identical four-file installer output. Pages rejected the editor and left no output. The successful combined build produced 20 files. |
| New ordinary website | Would need a new installer call | Register the workspace and add its build and mount there. A production edit selected the site and Pages without selecting the editor. |

The nine [InstallerKit scenarios](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Fixtures/installer_update_fixtures.py) still feed all four consumers. The cache digest changes with the builder, registered light and dark assets and imported styles. Private InstallerKit tests leave it stable. The Mac selected ToolsSnapshotTests for the builder and the native fixture passed without replacing references.

### Acceptance and review

The lead reviewed the [implementation](https://github.com/kyleve/Stuff/compare/e90c1d854fcd18058e636db3d4b8c95fca25e64d...68135e0ed69e86a74b6996b571a456fe967bcf8c) with independent correctness, architecture, simplicity and test design reviews. A full preview counted Pages twice while a mixed local edit could miss it. A worker could also mistake a missing result for work assigned elsewhere. The fixes separate aggregate groups from integrations, combine local obligations from both workers and recompute the assignment before installation. Tests remove an original publication behavior, skip a discovered case, suppress results and change attempt identity. Reports can read version 1. New assignments require version 2.

The fourth website built at the project and custom-domain roots. The old workflow against the new installer and the new workflow against the old tree both failed before fetching or exposing output. A matching fake feed built successfully. No live catalog, credentials, deployment or retention changes were used. The HTML check resolves local static assets in the rendered pages. Browser coverage still matters for URLs constructed by scripts.

| Verification | Result |
| --- | --- |
| Eleven tool groups, including Pages and PublicCommands | 1,103 Python and 63 Ruby tests passed across three runs. A temporary Git cleanup race on one earlier run passed on repeat. |
| CircleCI helpers, agent sync and validation, ShellCheck, lint and formatting | 88 helper cases passed. All checks passed after a clean npm install. |
| Three Astro sites | All checks passed. Flyover, InstallerKit and Subway Mosaic passed 17, 4 and 122 unit tests respectively. |
| Browsers | Flyover passed 199 with five expected skips. The editor passed 160 on a fresh preview and 160 on the workspace production build with two workers. |
| Native and capture | ToolsSnapshotTests passed its snapshot case, Flyover passed 69 and RegionKit passed 102. The shell and Xcode command fixture tested capture and failure paths. No daily publish was started. |
| RegionKit and TLA+ | 19 GIS tests passed. Offline generation matched 385 geometries and 79 catalog nodes. All 13 concerns passed 108 cases including 73 expected failures. |

The initial nine-worker editor run timed out in two PNG cases. Concurrent builds also caused the preview to reload because it observed temporary project files. Isolated rendering now uses the checkout's build directory. The two-worker rerun completed during concurrent builds without a project reload. Servers were stopped.

### Boundaries that still widen

The audit reported 169 gaps among 4,582 tracked paths and zero violations. The previous loader gap disappeared. Five paths now keep broader coverage. They are the two Pages sources, the editor build entry point and two Flyover capture helpers. Full previews now have 84 assignments instead of 87. The two named installer cases and the separate loader result moved into discovered suites. No new permission to skip uncertain product checks was added.

The archive planner’s transitive Python dependencies fell from 24 modules to eight. TLA+ now reads repository facts independently. Individual modules no longer form a cycle across owners. At group granularity CI, Testing and InstallerKit still form a cycle through the shared ownership predicates and graph readers. Keep these consumers conservative in [15](15-affected-modules.md). Within groups the CI modules and the existing InstallerKit distribution and feed pair still have cycles.

## Resume point

Delivery is on [#814](https://github.com/kyleve/Stuff/pull/814). Check hosted results before merging. Use [14’s refinement trigger](14-repository-inventory.md#refinement-trigger) for further planning.

## Outcome

On December 22 [#814](https://github.com/kyleve/Stuff/pull/814) implemented Phase 13 of revision `537a8524-a7d5-430c-b0ab-f02857a5234e`. Keep ordinary tool modules and their [conservative checks](#boundaries-that-still-widen). The next inventory can use one workspace parser, the app registry, the native graph, the TLA+ concern manifests and the additive reader declarations. Reuse facts inside each provider’s independent comparison. The production selector remains in place.
