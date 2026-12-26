# 08 — Add a website through npm

- Status: complete
- Depends on: [07c](07c-focused-native.md#outcome), [05 cutover](05-weekly-audit.md#cutover)
- Shared context: [Overview](README.md)

## Deliverable

A contributor adds a fourth site under `Web/`, registers its literal path in the root npm workspaces and updates the lock. Shared lint, selection, execution and verification pick it up. Registration can affect every site. A subsequent edit to its own test should need only that site's checks, applicable lint and any real consumers.

Today a fourth browser site can pass discovery and then fail with “Unconfigured browser workspace”. The runner knows only Flyover and Subway Mosaic. Meanwhile a change to Flyover’s geometry test requests all 15 tool groups.

## How it works

### Who defines the browser projects?

Use the existing [workspace list](../../package.json) and each site's scripts. Keep `check` and `test:unit` as the ordinary contract. Support optional `test:browser` and production `build` separately. Only a browser workspace needs project data.

Put the ordered project IDs and engines in the site's existing package metadata. Have Playwright construct its projects from those records and have [selection](../../Tools/CI/Sources/web_selection.py) read the same data from pinned Git objects without executing TypeScript. A site's config still owns viewports, servers and rendering options. Validate unique names, safe paths, supported engines, matching scripts and complete results. Check the actual project names against the data before removing the source parser.

### When can Tool Tests be empty?

Compare `Web/InstallerKit/tests/site-data.test.ts` with `Web/InstallerKit/src/data.ts`. Both currently select native snapshots. The test reads fixtures, while production data changes the HTML that the snapshot renders. After checking the build inputs, only the latter should require a native render.

Start with an existing regular non-executable file under an unchanged workspace’s `tests/`. Require a known test reader, validate isolation from production, generators and native globs, and check external readers on the merge base, PR head and prospective merge. If a tool consumes the test, include its group. Only a proven absence of required groups permits an empty assignment. Check that supported cross-workspace references resolve, including extensionless imports. Where dynamic access prevents a complete boundary, keep the larger selection.

Distinguish a verified empty set of ordinary tool groups from a missing group list. Keep Flyover’s command, loader and Flyover tool group even for the geometry test. Use the fourth site to prove the empty case. Preserve Mosaic’s two named publication tests exactly once, including when InstallerKit is already running. Other required steps can still need the Tool Tests job.

## Steps

1. **Add a fourth-site fixture first.** Extend [workspace tests](../../Tools/CI/Tests/test_web_selection.py) with a temporary Git repository, a scoped npm name and a real prospective merge. Register a site, then edit it separately. Cover sparse reads, a second reader, removal of an import and a renamed workspace. Keep the fixture out of the real inventory.
2. **Derive lint and execution from one inventory.** Reuse literal workspace roots in [ESLint](../../eslint.config.mjs), root lint scripts and the consumer graph. Retain lint for root configs and tool tests. Replace the two TypeScript parsing paths and [browser allowlist](../../Tools/CI/Sources/web_worker.py) with ordered iteration and safe report filenames independent of package names. Preserve Flyover’s server and Mosaic’s LFS hydration, production base path, browser order and rendering arguments. Keep exceptional setup in reviewed code. Validate the new metadata against the real six Flyover and three Mosaic projects.
3. **Separate tests from production.** Trace generated HTML through [native selection](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py) and the [fixture cache](../../.circleci/installer_snapshot_fixture.py). Give both the same production input definition before excluding private tests. In the [paired cache fixture](02-web-workspaces.md), edit a unit test and check for identical HTML and cache key. Separately change a rendered style and registered artwork. Each must invalidate the key and change the relevant output. Keep CSS, artwork, generator code, shared fixtures, rendered Markdown and build inputs. Extend native overlap checks to future files under every workspace. Check [path classification](../../Tools/CI/Sources/ci_paths.py) against the inventory. Keep lock, manifest and policy edits broad.
4. **Use the result in both providers and locally.** Carry explicit empty proof through [routing](../../Tools/CI/Sources/ci_routing.py), classification, Actions setup and verification. Never pass a blank group argument to the runner. Recompute independently for the pinned diff. Replace named site switches for ordinary checks in [test](../../test) with workspace dispatch. Keep current local scopes and leave hosted browsers on one CircleCI Mac. Update [tooling docs](../../Tools/README.md#web-checks-on-circleci) and the three site guides. Leave the shared job flag cleanup to [12](12-ci-configuration.md).

## Acceptance and verification

Run from the root. Use the [Web guidance](../../Web/Flyover/AGENTS.md), [InstallerKit contract](../../Web/InstallerKit/AGENTS.md), [Mosaic contract](../../Web/SubwayMosaic/AGENTS.md) and [CI guidance](../../Tools/AGENTS.md#ci-selection).

| Requirement | Check | Expected result |
| --- | --- | --- |
| R-17 | In the fixture run `mise exec -- npm ci`, `mise exec -- npm run lint` and `mise exec -- npm run test:lint`. Seed and remove a type-aware lint error and an invalid CSS property. Run the fourth site's check, unit and browser scripts through the worker. | Each error fails its check. Clean runs produce the declared projects. Only workspace contents, npm registration and lock differ from the prepared base. |
| R-03, R-17 | Run `python3 -m Tools.Testing.tool_tests --group CI --group Testing --group Web` and `python3 -m unittest discover -s .circleci/Tests`. Exercise a native glob over future tests, a shared fixture, missing empty proof, missing project, duplicate report and stale attempt. | Overlap blocks the shortcut. Uncertainty widens. Bad results fail. Selected sites share one worker. Verified no-site work starts none. |
| R-05, X-02 | Run `./prototype check Web/SubwayMosaic`, `mise exec -- npm run check`, the three workspace unit scripts, `python3 -m Tools.Testing.tool_tests --group InstallerKit --group Flyover` and `./test ToolsSnapshotTests --review`. Check the hosted browser inventory and publication cases against the baseline. | Same production URLs, projects and snapshots. No new reference images. |
| R-17, X-03 | Run `./test --audit-ownership --json` and `./test --explain PATH --json` on both [website examples](README.md#what-still-causes-unexpected-work), `Web/InstallerKit/src/data.ts` and the fourth site. | Isolated tests avoid unrelated groups and native snapshots after proof. Production data still selects `ToolsSnapshotTests`. Mixed edits include every required consumer. |

## Recovery

Land the inventory and runner together before enabling narrower selection. On a mismatch restore the broader assignment first. Keep the failing fixture. Revert the paired Playwright data and readers together if the inventory differs. Require a fresh matching attempt after any evidence failure.

## User stories and requirements

[US-01, US-06](README.md#user-stories) use [R-17](README.md#requirements) to add a site without editing shared runners. R-03, R-05 and R-10 protect existing coverage and execution.

## Not required and explicitly avoided

[X-01–03, X-05](README.md#not-required-and-explicitly-avoided) apply. Keep daily Flyover publication separate. Ordinary native changes still need a real web reader to select the site. No arbitrary setup commands in ownership data.

## Decisions and revisions

On 2026-12-22 the owner approved the fourth-site test and simpler shared configuration. See the [planning horizon](README.md#planning-horizon) and [shared constraints](README.md#shared-decisions).

The [post-merge selection review](README.md#when-one-site-changes-another) reopened this guarantee. Verify a fourth site both alone and as a source of InstallerKit styles. Check workspace-relative and directory readers, changes on either side of a merge and an unknown test command.

## Progress

- [x] Complete the ordered steps and record the [short comparison](README.md#adding-a-project-after-phase-07).
- [x] Verify the original examples and publish.
- [x] Recheck the additional selection cases after #815, review and publish.

## Execution record

At `b583fb45c` and the [workspace migration](https://github.com/kyleve/Stuff/commit/96925c15f), the temporary scoped fourth site needed only npm registration, a lock update and site files. Its real worker completed check, unit and Chromium results on a prospective merge. Both deliberate lint faults failed, all eight lint guards passed, 141 units passed and Flyover ran 199 browser cases with five expected skips. The nine Playwright projects kept their 364 cases. Mosaic’s 160 cases were listed locally, with full browser execution left to hosted CI.

The initial group run overlapped the Playwright migration. All 31 affected cases passed on rerun with the completed inventory (66 focused CI tests). The 92 selection/workflow and 83 CircleCI tests passed, as did 363 Python and 29 Ruby checks for Web, InstallerKit and Flyover. `./prototype check Web/SubwayMosaic` passed. `./test ToolsSnapshotTests --review --skip-architecture --skip-host-tests` passed one test with 24 references. Seven captures differed within tolerance, maximum delta three. No images changed.

At `7346949f9`, paired Git fixtures changed the same stylesheet with and without an InstallerKit import. A fourth workspace and Subway Mosaic both retained native coverage when only main had the import. The [cache tests](../../.circleci/Tests/test_installer_snapshot_fixture.py) changed the tracked stylesheet in place. Only an import or unresolved reader changed the key. The [reader tests](../../Tools/CI/Tests/test_tool_consumers.py) also covered CSS in Astro, directory scans, aliased reads and an unrecognized unit command. See the [shared decision](README.md#when-one-site-changes-another).

## Resume point

Complete on [#814](https://github.com/kyleve/Stuff/pull/814). See the [overview](README.md#planning-checkpoint).

## Outcome

The [same isolated previews](README.md#what-still-causes-unexpected-work) now give one tool group for Flyover geometry and zero groups or native bundles for the InstallerKit unit entry. Production data still selects the native snapshot. The audit retained 186 gaps and zero violations. Removing the TypeScript parser and worker allowlist saved 33 lines in those two files. Including workspace metadata and command wrappers, the phase added about 140 net production lines. Review later caught two missed readers. The [follow-up](https://github.com/kyleve/Stuff/commit/f7505eeee) covers npm package dependencies and invalidates cached HTML for a test consumed by the renderer, including a Vite raw import.
