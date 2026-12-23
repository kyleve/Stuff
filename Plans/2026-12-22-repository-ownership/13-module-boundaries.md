# 13 — Give shared inputs and checks an owner

- Status: ready
- Depends on: [12 · CI configuration](12-ci-configuration.md)
- Shared context: [Selection pipeline](README.md#how-a-change-reaches-a-runner)

## Deliverable

Editing one Flyover example can break Swift, Python and TypeScript tests. Today a source search has to recognize how each test opens the file. A contributor should be able to see those three consumers at the fixture and get a useful failure if a required relationship disappears.

Establish those boundaries before replacing selection. Keep current coverage through the [cutover](17-selection-cutover.md). A moved check needs a working replacement in the same change. A newly proven skip can wait.

## What is a module?

Use the unit a contributor can build or test together. SwiftPM and Tuist own targets and bundles. An npm workspace can provide a library or run a site. One tool group can contain both Python and Ruby. A TLA+ concern includes its manifest, models, configurations and helpers. A test suite may read another module without creating a production dependency.

Prefer the owner's existing metadata. For example, Tuist already bundles [the Flyover example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json). Its directory needs only two additional readers, the Flyover tool tests and the viewer unit suite. Changing the example selects all three. Editing the viewer test alone need not reach the Swift bundle.

A declaration can name a consumer, but its absence proves nothing. Before trusting a boundary, remove the declaration while leaving the actual read in a test fixture. Require a check independent of the proposed selection to reject that change or retain broader coverage. For example, run a real consumer with only its permitted inputs staged. A new relative import across sites must likewise fail a boundary check or retain existing reader discovery. If a dynamic path cannot be checked reliably, record the gap and keep the wider run.

### What would prove a declaration works?

The current scanner already finds the Flyover example. A green example alone could hide a broken declaration reader. Add a second fixture with a Markdown input and two declared consumers that the scanner cannot find. Keep the declaration unchanged while editing only the input. Require the named tool group and website suite in local and hosted decisions, with the declaration as the reason. In a second copy without that declaration, its reason must disappear. A conservative run may still include both consumers.

Today [hosted classification](../../Tools/CI/Sources/ci_changes.py) projects additional suites only into generator flags. [Local selection](../../Tools/Testing/Sources/test_selection.py) loads declarations before adding some divergent trees. In step 2 collect additions from all relevant trees before any documentation or reuse shortcut, even outside `Web/`. Pass the union to tool and web setup, local commands and independent coverage checks. Do not send site or tool names through generator flags.

## Should each tool become a package?

A private package could tell us what a tool depends on. A shared checkout might still make an undeclared dependency available. Requiring the package manager to run before classification would also add setup even for a documentation edit.

Use [the existing addition fixture](../../Tools/CI/Tests/test_tool_consumers.py). Its files contain import snippets. Add real test cases and runnable Reader entry points in both languages for the trial. Probe supplies a value. Reader imports it in Python with `from Tools.Probe.Sources.value import value`. Add the equivalent Ruby dependency and a private helper for each group's tests. Remove Reader's declared dependency on Probe while leaving its imports intact. If an unrestricted checkout still lets Reader run, the boundary check must catch the missing declaration before CI skips Reader.

Limit [the trial](README.md#q-22) to one working day, these two groups and two variants in temporary checkouts.

| Variant | What to establish |
| --- | --- |
| Current layout | Use ordinary modules, language tools and additive declarations. Record how Reader is found, where the boundary is checked and what the existing scanner still does. |
| Private packages | Use Python project metadata with a local workspace dependency and a Bundler path gem. Try the same two languages and commands with the dependency declared, then removed while still imported. |

Start clean and repeat with the checkout on the search path. Compare the discovered groups, production and test dependencies, steps before the first command, installations, files maintained and production logic that could actually disappear. Run `mise exec -- ruby Tools/Tests/public_command_contract_test.rb` before moving the contract. From outside the checkout, invoke both Reader entry points with the documented setup for each variant. Exercise normal Mac development and dependency-free Linux classification with pinned historical data. Never execute a gemspec, setup hook or a package script to inspect a proposed tree. Keep the GIS environment separate.

Record a result per language. Recommend expansion only if the mutation is caught, existing entry points and early classification still work, and maintained discovery logic shrinks after counting metadata and setup. Record a negative result if a requirement fails. If time or a missing environment prevents a comparison, record the untested case and keep today's layout and conservative checks. Either outcome can finish the trial. Remove prototypes, temporary locks and environments. A rollout needs its own decision before [14](14-repository-inventory.md) relies on package metadata.

## Publishing a fourth site

Today InstallerKit [builds Subway Mosaic](../../Tools/InstallerKit/Sources/installer_update_site.py). A fourth site alongside the installer, editor and Flyover would need to change another product's code to join the deployment. Put assembly and the tests for a complete publication in a small Pages tool group. Each site owns its own renderer.

For example, a fourth workspace could opt in to Pages with the public directory `guide/` and its standard npm `build` script. Pages supplies the public base URL and a private output directory. Check the resulting `index.html` and asset links under both `/Stuff/guide/` and `/guide/`. The site gets no publication credentials. A library or preview that has not opted in publishes nothing.

| Contribution | Owner and input |
| --- | --- |
| Install pages, update feed, manifests and assets | InstallerKit renders the current catalog, including the valid empty first release. |
| `subway-tile/` and future ordinary sites | Each workspace builds at its registered path relative to the feed directory. |
| `flyover/` | Flyover supplies its latest complete published atlas when available. A Pages build never starts a new app capture. |

Build the full publication each time. The [nine successful runs](README.md#what-gets-published-together) spent a median three seconds rendering the installer and editor together. The catalog and atlas can change without a commit. Reuse would need identities for those inputs as well as the code. Time each contribution before revisiting that tradeoff. Ordinary PRs still select affected suites.

### How does a local build stay offline?

The [installer command](../../Web/InstallerKit/README.md#production-build) currently promises a complete installer and editor from a local catalog. Retain its arguments, npm entry point, dependency-free help and output behavior. Delegate assembly to the proposed `python3 -m Tools.Pages.Sources.build` with the same catalog, repository, feed URL and output arguments. Keep the installer renderer independent of that command. Pages calls the renderer directly to avoid recursion.

Keep the existing two publication steps. First build the installer and ordinary workspaces into private staging. The local `--catalog` path ends here, without calling GitHub. The trusted workflow then runs [Flyover composition](../../Tools/Flyover/Sources/flyover_pages.py) against that tree. It requires `apps/index.html`, writes a landing page even before the first release and checks the final 1 GB limit. Test that step with a fake release service. Only a complete result can reach upload. Keep the returned release tag for retention after a successful deploy.

## How does CI verify a conditional check?

Today [web verification](../../Tools/CI/Sources/web_evidence.py) expects every selected site to run every suite attached to it. It assigns the publication cases to Subway Mosaic. A fourth site could need the same check with no editor change. A viewer test edit should be able to run the Flyover units without an export. Neither case fits that rule.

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

1. **Establish evidence.** Save the ownership audit, expected suites and setup for the edits below. Run the bounded trial. Document which modules can be validated without executing candidate code. Keep trial code out of production.
2. **Allow additional consumers.** Extend [declaration validation](../../Tools/CI/Sources/ci_declarations.py) compatibly. Version 1 names native bundles. Version 2 adds generator suites. Add the smallest data-only form for discovered tool groups and website suites. Validate names against each tree's own registrations. Preserve inherited additions, both sides of a move, full checks on policy edits (including the new policy readers) and rejection of invalid or linked declarations. No commands, job names or removals. Connect the Flyover fixture and test the missing-reader case.
3. **Put the nine catalogs with InstallerKit.** Move [the builders](../../Tools/Tests/Fixtures/installer_update_fixtures.py) to `Tools/InstallerKit/Tests/Fixtures/`. Keep one source for the preview, Python tests, TypeScript and [snapshot generator](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py). Update the [native input mapping](../../Tools/Testing/Sources/test_selection.py) and [HTML digest](../../.circleci/installer_snapshot_fixture.py) together. The latter excludes ordinary InstallerKit tests. Add shared paths to the resolved digest input set after the Git exclusion. Another positive path in the same Git query would still be excluded. Use [registered artwork](../../.github/installer-apps.json) for both selection and rendering inputs, preserving optional apps and monograms.
4. **Move viewer tests to the viewer.** Port both [loader cases](../../Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js) to the site's `tests/*.test.ts` discovery. Update [the shell test](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh), local invocation and [observed children](../../Tools/CI/Sources/ci_observation.py) together. Replace the separate loader result with evidence from the unit suite. Running the shell check on its own must still run viewer units. Daily publication retains real capture. Apply the [evidence migration](#changing-what-the-verifier-expects) with this move and again when moving Pages.
5. **Give Pages one assembly command.** Add `Tools/Pages/Sources/`, adjacent tests and module docs. Move the editor build into its workspace with the [offline handoff](#how-does-a-local-build-stay-offline) in the same commit. Discover opted-in sites from validated npm metadata. Use a fixed build interface, with no arbitrary command in the registration. Keep catalog and atlas access in trusted steps. Pass only needed inputs and environment to all renderers, including InstallerKit. Validate each output before reading bytes. Reject links, unsafe or overlapping paths, collisions, missing output and failed builds before the final rename.
6. **Connect the existing workflow.** Update [the build job](../../.github/workflows/installer-pages.yml) without changing its identity, main and dispatch gates, concurrency, one install, upload by attempt, freshness checks or post-deploy retention. Move both named publication tests and the omitted incomplete-editor case into the Pages suite. Migrate local, hosted and weekly evidence in that commit. Keep InstallerKit-only previews and snapshots independent of other sites.
7. **Remove repeated ownership rules.** Use [RegionKit's folder rule](../../Apple/Apps/Where/RegionKit/Tools/Boundaries/Inputs/.ciconfig) for offline generation and [the compiler source list](../../Apple/Apps/Where/RegionKit/Tools/Artwork/sources.json) for Swift. Keep conversion, shared `tiny_wkb.rb`, European data and shipped resources covered. Move concern naming and path validation from [CI paths](../../Tools/CI/Sources/ci_paths.py) to TLA. Keep each existing manifest and its expected failures. Separate public command contracts from unrelated Shared checks without losing any cases.
8. **Remove circular imports before following modules.** Trace CI, Testing, InstallerKit and TLA imports again. Let domain owners expose facts such as registered artwork. Factor reusable tree and documentation predicates into [repository facts](../../Tools/repository.py). [Archive planning](../../Tools/InstallerKit/Sources/installer_dependencies.py) must obtain native facts without importing local selection or CI routing. Pass discovered registrations into declaration validation. Keep provider routing and local runner policy downstream of these facts. Record any cycle that remains for conservative treatment in [15](15-affected-modules.md). Avoid a new bucket of unrelated shared helpers.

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
./check-agents
./shellcheck
mise exec -- npm run lint
```

| Requirement | Exercise | Required result |
| --- | --- | --- |
| R-22 | Run both Probe variants, delete the dependency, change only a private helper, then edit a production source. | Record which checks detect the missing edge, setup costs and deletable logic. No narrowing on an unproven boundary. |
| R-22 | Repeat the [declaration-only example](#what-would-prove-a-declaration-works) with the rule present only on the base tip, prospective merge or local index. Drop one assigned group. | The applicable comparisons include both consumers. No documentation shortcut or stale reuse loses them. An omitted consumer blocks validation. |
| R-22 | Edit the Flyover example. Rename it across a boundary. Remove a reader declaration and try an invalid name. | All three readers covered. Lost evidence widens or fails. Invalid names block. Loader cases execute under site discovery. Suppressing a required export fails verification. |
| R-22 | Regenerate all nine scenarios. Change a builder, unrelated test, each registered icon and a site style used by the installer. | Preview, website and native references agree. Each real HTML input changes the digest. A private test alone leaves it stable. |
| R-23 | Build a fourth site in a fixture, using both URL bases, an empty and a populated catalog, with and without an atlas. Run all three migrated cases and add a fourth by discovery. | No shared routing edits. One setup, timed builds, complete feed and asset links, one publication suite and one artifact. No token reaches an ordinary builder. |
| R-23 | Delete one original case before discovery, leaving the rest green. Separately, suppress a result after discovery. | The independent behavior check catches the first loss and the execution check catches the second. |
| R-23 | Run the documented offline build outside the checkout with GitHub unavailable. In workflow fixtures, distinguish an absent catalog branch from a damaged catalog or failed fetch. | Offline output contains installer and editor. Only a verified first publication permits an empty catalog. A valid atlas tag reaches retention. |
| R-23 | Try duplicate mounts, traversal, links, missing index, partial writes, a fourth site exceeding the combined budget, stale retry and failed deploy. | No incomplete upload or stale deployment. No retention after a failure. |
| R-22, R-23 | Generate records for the [four cases](#how-does-ci-verify-a-conditional-check), full and empty runs. Test each Pages assignment route. Remove a child, duplicate it and substitute an old attempt in turn. | Valid records agree across both providers. Corrupt records fail. The weekly reader can still read earlier runs. |
| R-22 | Replace boundary data, edit the shared decoder, a compiler Swift input, a shipped resource, a concern helper and the model runner separately. | Offline check for the release, both generator checks for shared code, applicable native consumers, one whole concern for its helper and all concerns for runner edits. Compare current and historical concern paths in fixtures. Preserve isolated capture and expected failures. |
| R-22 | Replay the worktree cleanup edit and the command tests. Compare the group graph and deliberately omit one child. | The contract still executes. No lost tests or provider import from shared facts. Missing results fail. Record remaining conservative work. |

Review changed setup against [the tools contract](../../Tools/AGENTS.md). Run `./attribution` for any retained dependency change. Keep active documentation and plan links current through moves.

## Recovery

If a move loses a consumer or a receipt, retain broad execution and revert the move with its caller and evidence changes. Discard failed staging and restart from a fresh directory. Keep the last complete deployment intact. A retry must pass existing freshness checks. Stop for [protocol review](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) if deployment authority or retry ordering would change.

## User stories and requirements

[US-02, US-06 and US-07](README.md#user-stories) use [R-22](README.md#requirements) for enforceable module ownership. [US-02 and US-08](README.md#user-stories) use [R-23](README.md#requirements) for complete publication.

## Not required and explicitly avoided

[All existing exclusions](README.md#not-required-and-explicitly-avoided) apply. No repository-wide packaging migration, new TLA+ package manager, site output cache, public URL or signing change. The production selector stays in place.

## Decisions and revisions

December 22. [Q-16 through Q-21](README.md#q-16) record the owner's choices and the Pages recommendation. [Q-22](README.md#q-22) limits the package work to the comparison above.

## Progress

- [ ] Capture the baseline and packaging evidence.
- [ ] Verify shared inputs, the viewer test move and Pages assembly.
- [ ] Verify generator, model and tool boundaries.
- [ ] Review the completed change and record the implementation PR.

## Execution record

No implementation or package experiment has run.

## Resume point

Await an execution request. Start with the baseline and bounded trial in step 1.

## Outcome

Pending. Record the trial results, boundaries still requiring broad validation and inputs available to [14](14-repository-inventory.md).
