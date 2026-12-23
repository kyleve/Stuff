# 15 — Select affected modules

- Status: complete
- Depends on: [14 · Repository inventory](14-repository-inventory.md#outcome)
- Shared context: [How a change reaches a runner](README.md#how-a-change-reaches-a-runner)

## Deliverable

A developer edits a Reports test. Before running any tests, today's selector scans other test files for possible dependencies. In [three experiments](README.md#can-we-tell-which-file-a-test-reads) the edited path was identical. Only the reader changed.

| What the other test does | Today's preview | Proposed rule |
| --- | --- | --- |
| Testing writes a file with the same name in a temporary repository | Five groups, plus npm and Bundler for tool tests | Run Reports alone. The temporary file is unrelated. |
| Environments reads the real Reports test directly | Environments and Reports | Reject the private read, even though selection found it. |
| Environments reads that same file in a loop | Reports alone, silently missing Environments | Reject the same private read. The loop shouldn't change the rule. |

Give contributors a rule they can rely on. **A test case belongs to one group. Share the helper, never the case.** Changing a private test should require its whole group. A helper used by three groups should require all three. Changing a product must also reach other products that use it.

This phase moves shared code and enforces test boundaries. It computes the proposed suite list **for comparison only**. The existing selector still schedules work. [16](16-suite-assignment.md) will assign suites and setup. [17](17-selection-cutover.md) will switch selection and remove the old guesses once the comparisons justify it. The boundary checks can reject an invalid change in 15. The proposed list cannot skip a live check.

## What can another group use?

| A contributor wants to… | Where the input belongs | What a change requires |
| --- | --- | --- |
| Add an assertion to a Reports test | `Tools/Reports/Tests` | Reports, including every case. A path string in someone else's example adds nothing. |
| Reuse the fake Xcode checkout in CI, Flyover and Testing | One focused module under `Tools/Tests/Support` | All three groups. Editing a Testing assertion stays in Testing. |
| Use a sample from another product | Its owner's published fixture, such as [Flyover's manifest example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) | The Swift bundle, Python group and viewer suite that consume this example. No permission to import neighbouring tests. |
| Call a library from a product | The library's production interface | Both products’ tests and all downstream consumers. A test importing that library adds only a test obligation. |

Consider a fourth group that needs the fake checkout. A normal import of the shared module adds the fourth consumer. A direct import from `Tools.Testing.Tests.test_xcode_command_contracts` fails with the reader, private target and the shared location to use. An extra test declaration cannot grant access. Production code cannot depend on test support. The test runner may still discover and launch cases across groups. That permission belongs to the runner and gives no group access to another's test code.

## When does a dependency lead to more work?

Follow a production change from the provider to its consumers. Stop at a test. For example, a Subway Mosaic change can require the Pages integration test because that test builds the site. Running that test does not change the Pages publisher or every product that imports it. Selecting a test must never turn its owner into a changed product.

The [production cycle](README.md#which-products-use-each-other) is real. A change to the Pages library can travel through CI, Testing and InstallerKit and back to Pages. Include each once and continue to downstream consumers such as Reports. Accept extra whole groups here. If that proves expensive, separate the actual production interfaces in a later change. Guessing which functions a caller uses would recreate the scanner.

## Steps

Make each step a verified commit. Use the [tools contract](../../Tools/AGENTS.md#ci-selection) and keep the [Phase 14 read limits](14-repository-inventory.md#measured-results) throughout.

### 1. Establish the expected suites

At the starting revision reproduce the [four Reports cases](README.md#can-we-tell-which-file-a-test-reads). Add a legal shared helper and a fourth consumer. In temporary repositories, break the real input and run the consumer directly to prove the dependency. Record the expected suites and prohibited reads independently of either selector. Keep examples inside those repositories so the examples themselves cannot add dependencies here.

Save the current group and test identities, observed setup, [matched previews](14-repository-inventory.md#measured-results), audit gaps and forced full cases. Record which broader decisions come from policy. For example, the [job catalog](../../Tools/CI/ci-validation-jobs.json) forces full validation. Separately require the positive reason that [Reports reads it](../../Tools/Reports/Sources/ci_cost_selection.py). Full coverage can hide a missing relationship.

### 2. Give shared code one home

Move definitions and callers together. Keep test classes and named tests with their owners. Use small importable modules without discoverable test names. Separate unrelated helpers so a Git fixture edit need not select every consumer of Xcode support.

- Extract `manifests` from [Testing's selection tests](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_test_selection.py) and `XcodeCommandFixture` from [the command tests](../../Tools/Testing/Tests/test_xcode_command_contracts.py). Move the shared [Git repository helper](../../Tools/Tests/Support/git_repository.py) and the setup reused by [CircleCI evidence tests](../../.circleci/Tests/test_compare_selection.py) to `Tools/Tests/Support`. Extract only reused setup and data from test classes. Leave single-group helpers local.
- Move the [bundle builder used by Pages](../../Tools/Tests/Support/flyover_bundle_support.py) with its [artifact helpers](../../Tools/Tests/Support/flyover_test_support.py) and [simulated capture](../../Tools/Tests/Support/flyover_capture.py). Update the [shell regression](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh), [temporary capture checkout](../../Tools/Flyover/Tests/test_flyover_capture.py) and all imports and copied paths. Change a shared artifact helper and prove that Pages, Flyover tools and the shell regression all see the change.
- Move the [model helper](../../Tools/Tests/Support/model_fixture.py) used by TLA, Testing and CI to shared support. Keep common test data in `Tools/Tests/Fixtures`. The test cases in `Tools/Tests` still belong to the Shared group. A group's own `Tests/Fixtures` stays private unless a specific fixture has public readers. Keep [Flyover's named example](README.md#q-16) with Flyover. Move the [nine InstallerKit builders](README.md#q-17) to `Tools/InstallerKit/Fixtures/` because the preview also uses them. Update the preview, Pages, web and snapshot readers, [input list](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_inputs.py), cache digest, sparse checkouts and documentation together. Changing a private installer assertion must leave the digest alone.
- For fixtures that copy production files into scratch repositories, expose the actual file lists as data read by both the fixture and the inventory. Check the files copied against the lists. Use a normal import or package relationship first. Use one additive declaration close to the owner for a relationship that is otherwise hard to express. Keep [the declaration format](../../Tools/CI/Sources/ci_declarations.py) limited to what it can prove. Naming an extra suite cannot prove a production dependency or a private boundary.

Compare discovery before and after. Check named execution, all-group discovery and the minimal CircleCI checkout. Record any changes in live selection caused by moving files. Retain coverage for old and new paths through the transition.

### 3. Reject private dependencies

Validate ordinary imports from the language's parsed syntax and package boundaries. Resolve relative imports and re-exports. Share the Python parse with the inventory. Check Ruby loading with the Ruby toolchain in the prepared test environment. During classification, read dependency metadata without installing packages, importing inspected modules or running the programs and tests being inspected. Include root commands, Apple tool tests, `Tools/Tests` and `.circleci/Tests` as readers. Check shared support itself so it cannot import a private test on another group's behalf. Run the portable import check with [classification verification](../../.github/workflows/ci.yml), before a narrow result can pass. Verify violations even when the offending group would be omitted. Use existing jobs and test the diagnostic and failure status.

An import rule alone misses file reads. During migration, exercise each migrated group in a clean temporary checkout containing production inputs, that group's own tests, shared support and published fixtures. Omit other groups’ private tests, including cached or installed copies. Use a clean import path and verify the actual file origins. Run both real readers from step 1 there, even when selection missed the group. Both must fail when they reach for a private file. Both must pass after moving the input to shared support. Make the two negative examples repeatable boundary tests. Run the full isolation exercise during migration with the required tools installed, then repeat it before cutover. Keep routine PR execution scoped to its assigned groups and setup. Retain the ordinary full-checkout run for tests that validate repository layout.

Report a demonstrated violation as an error. A green isolated run covers only the paths it exercised. A reader might even tolerate a missing file. Include an optional read as a negative control. It must stay unresolved unless independent evidence proves the boundary. For a dynamic load, unresolved copy, unverified language or older tree without a reliable boundary, widen the affected scope, explain why and block any cutover that depends on that boundary. Never infer safety from the absence of an import or add a string evaluator to guess at it.

### 4. Compute the required suites

Add one pure operation beside [the inventory](../../Tools/CI/Sources/ci_inventory.py). Its inputs are the validated versions, changed paths including both ends of moves, and the execution version. Its result contains whole suites, the reasons for each, any gaps that require broader work and blocking errors. Give [16](16-suite-assignment.md#refinement-trigger) this result including unresolved scopes and independently expected suites from step 1. Keep commands, setup, job names, credentials and provider flags out of the result.

1. Use [existing group discovery](../../Tools/repository.py), package and workspace manifests, registered inputs, model manifests and local declarations. Classify each input as production, private test, shared input or policy. Discovery recognizes case filenames. Use the containing module to own private helpers even when they have no discoverable tests. Preserve multiple roles. A shared helper can import another helper. Follow that chain to its consuming groups without connecting unrelated files in the shared directory.
2. For every relevant version, record which products consume which production inputs and which suites consume each input directly. Union the relationships across versions before traversing them. Keep the source path, rule and observed versions on each link. Expand production consumers until no new module remains. Collect terminal suites separately. Visit a module once per role, retain independent causes and show a short deterministic path per cause, even in a cycle.
3. Resolve whole suites in the execution version. Include all languages in a selected group, complete site checks, named models, integrations and native bundles. Use [site integration requirements](../../Tools/CI/Sources/web_selection.py), the [native graph](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/native_graph.py) and [model inputs](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/TLA/Sources/tla_selection.py). Include the [direct tool checks](../../Tools/CI/Sources/ci_paths.py) for CircleCI helpers, shard verification and lint rules as well as host checks outside group discovery. Preserve sharding for assignment. On Linux report required Mac discovery whenever native impact is unresolved. Only the Mac resolves SwiftPM, from its verified execution checkout. Never execute historical or alternate manifests for comparison. If native manifests differ across versions or cannot be verified, widen native coverage and explain the missing evidence. A historical reader can add work without changing the execution checkout's cache inputs.
4. Keep positive reasons even on full runs. A missing owner or vanished suite widens to the safe containing scope, or full coverage if unknown. An empty diff, unavailable history or failed classification requires full CI. Invalid current policy and proven omissions block. Distinguish a proven empty result from uncertainty. Adding a change cannot remove an obligation. Preserve the [origin notes](14-repository-inventory.md#what-will-the-preview-say) and per-link versions in machine-readable comparisons, including paths assembled from different versions.

### 5. Compare without changing dispatch

Build a test-only comparison command under `Tools/CI/Tests/Support`. Document its invocation and versioned JSON alongside the tests. Feed both decisions the same pinned inventory. Build indexes once per distinct tree and query each tracked path, then mixed changes and temporary histories. Keep this tool off the normal selection path. Delete it with the old selector in 17.

Derive today's positive requirements from reader chains, direct checks and declarations, before fallback. Separately compare actual selected coverage. Expand aggregate [assignments](../../Tools/CI/Sources/ci_suites.py) such as all Python tools against the same runnable inventory. The ownership audit forces full coverage. Neither its totals nor a green job prove that a specific reader was found. Mark absent proof as unknown.

Compare positive requirements, explanations and fallback separately, before setup or provider assignment. Group differences by cause and show a reproducible example, counts and any added Mac work. Classify each as intentional broader coverage, a disproved dependency or a defect. Investigate omissions even when the old decision is smaller. Record remaining setup needs for 16 using actual consumers such as [signing](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Tests/signing_workflow_test.rb) and [Pages](../../Tools/Pages/Tests/test_publication.py). A synthetic Gemfile alone proves nothing about Bundler.

## Acceptance and verification

| Exercise | Required result |
| --- | --- |
| Reports cases, shared helpers, a fourth tool group and a production import of test support | The private edit proposes Reports alone. Both illegal reads and the illegal import fail boundary validation. The legal shared edit retains every reader. A new conventional group needs no central rule. Reject a production import of test support. |
| Remove a real reader declaration, hide a load, introduce a cycle, edit the job catalog and add a test-only consumer | Detect the missing consumer or widen. Keep the cycle and downstream groups. Show the Reports reason even during full coverage. Test-only links stop at their suites. |
| Replay a staged deletion, renamed module, untracked file, changed mode, main-only stylesheet, mixed-version chain, mismatched Swift manifests, missing blob and mid-read edit | Preserve both sides, all reasons, safe fallback and [14's stability guarantees](14-repository-inventory.md#acceptance-and-verification). Permuting or duplicating edits leaves the result unchanged. |
| Change the Flyover fixture, viewer units, viewer production, Subway Mosaic, a fourth site whose stylesheet the installer imports, RegionKit boundary data, one model and guidance alone | Retain all three fixture readers. Require shell export for viewer production and exporter changes and for the check itself. For [a viewer unit edit](README.md#q-19), retain today's live export while omitting it from the proposed list. A test fixture reader stops at its suite. Keep Pages integration separate. Reproduce [the cross-site case](README.md#when-one-site-changes-another), the artwork compiler's source list, the map folder rule and complete model selection. Guidance alone adds no product work without a reader. |
| Compare every tracked path, then remove a required group and a direct helper check in separate mutations | Detect the injected loss independently. Explain every difference. No unaccounted loss, no unexplained Mac expansion and no change to live routing, setup or proof policy. |

From the root run `python3 -m Tools.Testing.tool_tests` for all groups and `python3 -m unittest discover -s .circleci/Tests`. Use `./test --explain Tools/Reports/Tests/test_ci_cost.py --json`, `./test --audit-ownership --json` on a Mac, the comparison command, `mise exec -- npm run lint` and affected site and native fixture checks via the [testing skill](../../.agents/skills/running-tests/SKILL.md). Reconcile gaps against the baseline. Confirm Linux classification still needs no installs. Inspect hosted checks on the published revision.

## Recovery

If moving a helper breaks discovery or misses a consumer, restore the helper and callers together. Keep the affected scope broad until the boundary is proven. If the proposed resolver fails, retain its failing example, remove it from comparison and keep the current selector running. Fix any demonstrated unsafe live skip before proceeding. No rollout flag, persistent cache or result migration is needed.

## User stories and requirements

[US-01, US-03 and US-07](README.md#user-stories) need explainable and safe changes. Steps 1–3 enforce [R-01 and R-22](README.md#requirements). Steps 4–5 verify R-02, R-03, R-17, R-19, R-24 and the selection part of R-25. Assignment stays with 16.

## Not required and explicitly avoided

[X-01, X-03 and X-07](README.md#not-required-and-explicitly-avoided) apply. No package publishing, per-case filtering, second permanent graph or new jobs. Preserve manual and nightly full runs, CircleCI for iOS, one CircleCI Mac for selected sites and all existing publication gates.

## Decisions and revisions

On December 22 the owner chose module-level selection and [shared test support with private tests enforced](README.md#q-27). Keep the [Phase 13 packaging decision](13-module-boundaries.md#probe-and-reader-trial). [Review and delivery](README.md#review-and-delivery) identifies this revision.

### Refinement trigger

[Phase 14's matched previews](14-repository-inventory.md#measured-results) and the [reader experiments](README.md#can-we-tell-which-file-a-test-reads) establish the baseline. Use actual suite differences and unresolved boundaries to refine 16.

## Progress

- [x] Record expected suites and reproduce the controls.
- [x] Move shared code and prove discovery.
- [x] Reject private dependencies and record unresolved boundaries.
- [x] Compute suite requirements with reasons.
- [x] Compare all paths and histories, review differences and hand off to 16.

## Execution record

### Baseline at `cf4461b0e`

The open PR matched the approved revision, with no review feedback outstanding. In a disposable Mac clone, `python3 -m Tools.Testing.tool_tests --list` found 1,180 Python and 162 Ruby cases. `./test --audit-ownership --json` covered 4,586 tracked paths with 169 gaps, 78 global inputs and no violations. The worktree cleanup preview selected Environments and PublicCommands.

All [four Reports probes](README.md#can-we-tell-which-file-a-test-reads) reproduced on this revision. Emptying the real file failed both readers. The temporary example passed. The [repeatable controls](../../Tools/CI/Tests/test_affected_modules.py) use fictional groups to avoid affecting selection. Require the private owner alone, reject both private reads and retain every consumer of a legal shared input regardless of spelling.

### Shared fixtures

The two checkout builders copy the same 32 and 44 production files through sorted input lists. The Xcode fixture selects CI, Flyover and Testing. The Git fixture selects CI, InstallerKit, TLA and Testing. Architecture now consumes only the small manifest builder. Discovery retained every original test identifier. The [Flyover artifact](../../Tools/Tests/Support/flyover_test_support.py) was deliberately broken in a disposable checkout. Flyover tools, Pages and the shell regression each failed with the injected marker.

The clean shell run passed 17 viewer units. InstallerKit’s Astro check and four units, 345 Python and 29 Ruby tests across Flyover, InstallerKit and Pages, nine cache tests and the focused web, native ownership and sparse fixture checks passed. The active selector broadens a moved Flyover bundle helper to all sites because its old privacy rule no longer matches. Keep that fallback until the comparison justifies a switch.

### Test boundaries

The [GitHub verifier](../../Tools/CI/Sources/ci_changes.py) now checks Python and Ruby imports and loaded files plus fixture copy lists before accepting the assignment. Ten [boundary tests](../../Tools/CI/Tests/test_ci_test_boundaries.py) cover private names, legal imports, wildcard and dynamic loads, missing parser output and an omitted reader. All 88 CircleCI helpers passed. The live selector and verifier share the source parse. The staged checkout [isolation control](../../Tools/Tests/Support/isolated.py) rejected both spellings of a private read and retained the shared form.

Separate checkouts passed Architecture, Testing, TLA, Flyover, Pages, InstallerKit, CircleCI helpers and the shell export. CI had nine full-layout cases that require the other groups to be present. They passed on the complete checkout. One loaded named tests from Architecture directly. It now asks the public runner for the discovered IDs. Preserve the full-layout checks. Six dynamic loads remain unproven, so a green import check alone cannot authorize skipping groups.

`./test ToolsSnapshotTests --review` passed on the Mac. Five captures differed from references, with the largest difference on the iPad index page (0.455% of pixels, maximum channel delta 64). The pre-move and post-move builds produced identical bytes across all 144 site files and the 12 native pages, including the 19,340,227-byte resource used in the actual run. The cause of the pixel drift remains unknown. No reference changed.

### Required suites

The [module index](https://github.com/kyleve/Stuff/blob/c28f39d945b9cc946fc6447c7542769ebe9e4e31/Tools/CI/Sources/ci_affected.py) combines observations from every relevant version before following production dependencies. It stops at private suites. For a given path and suite it keeps a short chain and additional direct causes, with a source, rule and observed versions for each link. A declaration can add a native requirement to an unknown path. The missing owner still requires full coverage.

[Seventeen resolver tests](../../Tools/CI/Requirements/Tests/test_ci_affected.py) exercise real Git histories, the staged rename, optional access, distinct helper consumers, product cycles and a missing blob. Review found three positive reasons that a broad fallback could hide. The shell regression calls the Flyover launcher, the attribution test reads its fixtures and Reports reads the job catalog. All three now have regression checks. For now retain positive file evidence for command, resource and web references until there is an independent way to verify each boundary. An absent reference authorizes no skip.

### Matched comparison

On December 23 the Mac [replayed each tracked file](../../Tools/README.md#comparing-affected-suites) at [282bf8840](https://github.com/kyleve/Stuff/commit/282bf8840441a44503218154e092c58f35d738af). Each hypothetical change edits just that file. Count a group once per input, even if it runs both Python and Ruby. The live rules named 1,947 groups and the proposed rules named 1,639, down 308 (15.8%) **before fallback**. Each file has equal weight here. This measures neither actual PR frequency nor runtime.

| Positive requirements for the same input | Paths |
| --- | ---: |
| Identical | 4,358 |
| Only the live rules name additional suites | 163 |
| Only the proposed rules name additional suites | 36 |
| Each names something the other misses | 59 |
| Total | 4,616 |

**What gets smaller?** The public Reports entry point retains Reports through a normal import. The shared Xcode helper keeps its three groups. The Flyover artifact helper goes from seven groups to Flyover and Pages, with the viewer and shell regression still required. These are positive reasons, not permission to drop other jobs.

- Seven Flyover viewer tests intentionally stop at their site. The current rules also select the Python group and export. The 29 Mosaic test paths still need reconciliation with the existing Pages integration rule. Keep them covered.
- On 170 other paths a live group chain includes an inferred link. For example, a temporary checkout can mention the same name as a real command. The remaining 16 differences on this side concern direct checks, sites or integrations, including the Flyover manifest example. These 215 cases require broad coverage until independently resolved. None was dismissed just because a test passed.

**What gets bigger?** Of the 95 inputs with additional proposed obligations, 47 would add work beyond the live assignments. All additions are tool groups or their associated checks. InstallerKit accounts for 28. For example, a signing change reaches Architecture because Testing reads InstallerKit and an Architecture test imports Testing. This is an intentional cost of selecting whole products in a dependency cycle. Consider narrowing production interfaces before refining the granularity of tests. The other 48 paths already receive the coverage. The seven Flyover and two Mosaic site additions all have their current Mac checks. No additional native bundle or browser project was missing from the assigned rows.

**A verified live gap.** A real two-commit change to [FileTransaction](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Shared/Sources/file_transaction.rb) omitted offline regeneration. [The generator](../../Apple/Apps/Where/RegionKit/Tools/Sources/region_generator.rb) uses it to install the region files. The [additive declaration](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Shared/Sources/.ciconfig) now covers both Shared sources. That deliberately includes the Python pipeline helper. A pinned classifier test and the Mac preview require the offline check. Regeneration matched all 385 geometry files and 79 catalog nodes. The separate GIS environment stays independent.

### Verification and review

- The live audit of 4,616 paths reported 189 gaps, 83 global inputs and zero violations. The 24 newly unowned paths are 15 fixture lists and nine shared support modules. Four old helper paths disappeared. These gaps keep broad coverage. The Reports preview still selects Reports alone.
- All original IDs survived. Final discovery found 1,215 Python cases and 162 Ruby cases. The full runs passed 1,212 Python cases and all 162 Ruby cases. Subsequent targeted runs covered the added comparisons and region checks and the revised Reports test. The Ruby run had 1,773 assertions. All 88 CircleCI helpers, repository lint, shell checks, guidance checks and the [product checks above](#shared-fixtures) passed. Two temporary Git repositories initially failed during cleanup. Disabling background maintenance in those disposable repositories allowed both full Python reruns to finish cleanly.
- The actual diff against the approved plan and a mixed Reports, shared transaction and editor edit passed the comparison. Removing a group or a helper independently from one input failed the per-path guard even with another input retaining the same suite. The final replay found no proven omissions. It also caught a command test that passed a computed module name. The live scanner classified every input as uncertain. Keeping the literal command and asserting the public import separately restored the narrow preview.
- Independent review caught Ruby resolution against the wrong tree, missing direct readers, misleading host chains, aggregation masking a missing check and manifest verification occurring after SwiftPM. The fixes use the pinned inventory, separate direct requirements from inferred ones, and reject a mismatched execution manifest before evaluation. A stylesheet read only on the target branch still reaches both sites and the native snapshots. [Hosted checks](https://github.com/kyleve/Stuff/pull/814/checks) are separate from the local evidence.

## Resume point

Refine [16](16-suite-assignment.md#refinement-trigger) from the comparison JSON and actual receipts. Derive setup from real consumers. [Installer signing](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Tests/signing_workflow_test.rb) invokes Bundler. [Pages](../../Tools/Pages/Tests/test_publication.py) invokes npm. A private Reports edit needs neither for its tool tests.

**Cutover remains blocked.** All 4,616 comparisons widen tools because three CircleCI helpers dynamically import Python, InstallerKit loads a Python script and dynamically requires Ruby, and the agent sync test loads Ruby dynamically. Give these readers stable interfaces or explicit, verifiable inputs. Resolve the 215 unmatched cases, repeat isolation and replay, and retain positive launcher, resource and web evidence until those boundaries are proven. Keep the existing selector through 16. Retire the comparison driver and old scanner together in [17](17-selection-cutover.md).

## Outcome

[PR #814](https://github.com/kyleve/Stuff/pull/814) implements shared test support, enforceable private imports, the offline region correction and a comparison-only module selector. No provider changed jobs or gained new skip authority. [The implementation diff](https://github.com/kyleve/Stuff/compare/cf4461b0e0c222dc1da58aad5f95f2dce8b72182...282bf8840441a44503218154e092c58f35d738af) includes both policies during migration.
