# 04 — Organize Apple products and specifications

- Status: complete
- Depends on: [03 · Developer tools](03-developer-tools.md)
- Shared context: [Overview](README.md)

## Summary

Moving Apple products can silently drop tests, resources or signing checks when a caller still uses an old path.

1. **Move products and libraries under `Apple/` and Where’s protocol models to `Specifications/Where/`.** Target identities and root test commands stay stable.
2. **Use the new Where install and archive paths.** Private launchers get no forwarding commands.

## What changes for private scripts

A developer looking for Where will find the app, extensions, RegionViewer and product-specific libraries under `Apple/Apps/Where`. They will still run `./test WhereCoreTests` from the root. They will need to change two commands in any private scripts. The new paths are `./Apple/Apps/Where/install` and `./Apple/Apps/Where/archive`. Remove the old directory after updating all repository callers.

Move related code, tests, resources and snapshot references together. Keep build identities, generated inputs, distribution, protocol behavior and selection intact. A test can disappear silently if its source glob no longer matches. A signing check can also succeed while overlooking an app whose path changed. Compare actual membership and exercise the negative cases before accepting each move.

### One family after the move

| Existing entry | Destination | What stays together |
| --- | --- | --- |
| `Apps/Project.swift` | Unchanged | App, extension and app-hosted test definitions |
| `./Where/install` | `./Apple/Apps/Where/install` | Family command, no forwarder |
| `./Where/archive` | `./Apple/Apps/Where/archive` | Family command, no forwarder |
| `Where/Where` | `Apple/Apps/Where/Where` | App sources, build scripts, resources and tests |
| `Where/WhereCore`, `Where/RegionViewer` | `Apple/Apps/Where/{WhereCore,RegionViewer}` | Where libraries and their developer apps |
| `Shared/Broadway/BroadwayCatalog` | `Apple/Shared/Broadway/BroadwayCatalog` | The catalog and the libraries it exercises |
| `Where/Specifications/<concern>` | `Specifications/Where/<concern>` | Each manifest, model, config and expected result |

Keep [Package.swift](../../Package.swift), [Apps](../../Apps/Project.swift), [Tests](../../Tests/Project.swift), [Workspace](../../Workspace.swift) and [test schemes](../../Tuist/ProjectDescriptionHelpers/TestSuites.swift) at their current entry points. `Apple/Apps/Where/Where` preserves the distinction between the product family and the app target inside it. Keep the manifests authoritative.

## Steps

### 1. Capture a reference checkout on a Mac

At the accepted 03 revision, read the [target rules](../../.agents/references/targets.md), [build guidance](../../.agents/references/build-system.md), [testing procedure](../../.agents/skills/running-tests/SKILL.md) and each family's local guidance. Refresh the toolchain and simulator pins from the checkout. Keep separate clean baseline and candidate directories and save machine-readable output outside both.

1. Run `./ide --no-open`. Save `swift package dump-package`. From the moved `test_selection` module use `Graph.read(read_package(root), *read_projects(root))`, artwork and `./test --audit-ownership --json` to enumerate roots, patterns, dependencies and bundles. Compare the generated projects' resolved source, resource, script and embedding memberships as well as their manifest patterns. Include schemes, hosts, bundle IDs, entitlements, audience settings, deployment targets and extension relationships.
2. Record `suite_source_paths` from the shard tool, `./snapshot-shards check`, grouped suite memberships, macro tests, `./icons --list`, `git ls-files -s` and `git lfs ls-files --long`. Capture `./tla-check --list` and every manifest's case names and expectations. Reconcile any drift from the [planning snapshot](README.md#what-will-move) before proceeding.
3. Save text and JSON explanations for the cases below. Make a temporary old-to-new path map per slice. Normalize only those prefixes in comparisons. Keep actual Git objects, case names and target identities visible. The map is test evidence, never a second selector.

### Product command tests

Five product-specific files still live in `Tools/Tests` after 03. Extend its discovery to the convention `Apple/**/Tools/Tests/Commands/` before moving the first one. Use the same qualified Python and explicit Ruby loading, including during local development. Keep these cases on the ordinary Tool Tests route. Pulling in every file under a product's `Tools/Tests` would also collect platform-specific suites.

| Move with | Files from `Tools/Tests` | Destination relative to the family |
| --- | --- | --- |
| CreditKit | `generate_attribution_test.rb` | `Tools/Tests/Commands/attribution_graph_test.rb` |
| Where | `generate_regions_test.rb` and `region_release_test.rb` | `RegionKit/Tools/Tests/Commands/` |
| Where | `where_install_command_test.rb` and `test_where_archive.py` | `Tools/Tests/Commands/` |

CreditKit already has a `Tools/Tests/generate_attribution_test.rb` with the same class name and different methods. Keep it in the host suite and load it separately. Compare both method sets, the ordinary tool run without host or GIS work, and full discovery. Preserve RegionKit's conditional converter checks, the backup host check and the shared public-command contracts. Update caller fixtures, inventory, explanations and expected results with each move.

### 2. Move shared families first

Use one verified commit for each independently buildable family. Work from `Shared/<family>` to `Apple/Shared/<family>`. Start with JournalKit to check path translation. Follow with LifecycleKit and LifecycleKitUI, Inspector, SnapshotKit and SnapshotKitTesting, StuffTestHost and TestHostSupport, Broadway including its catalog, InstallerKit and InstallerKitUI, Periscope, CreditKit and Flyover. Keep related modules together where one move depends on the other. Check the graph and run the affected bundles before starting the next family.

Update SwiftPM paths and literal Tuist `//` paths, dependency scanners, source patterns, schemes, grouped helpers, scripts, compiler inputs and narrow checkouts. Update Bumper's rule, catalog and mutation tests together. In `SnapshotReferenceURLTests.swift` replace the fixed four-parent walk from `#filePath`. Test that it still reads the actual WhereUI source file before and after step 4.

Keep Periscope's isolated macro package and benchmark builds working. Repair CreditKit's generator requires and attribution inputs. Update Flyover's exporter, shell test, capture and site links while leaving `Web/Flyover` in place. Verify CI cache invalidation, LFS pattern coverage and affected guidance after each family. Update `profile_results` so locations printed by `./profile` retain the new `Apple/Shared` and `Apple/Apps` prefixes. Compare fixture logs from old and new paths. Remove the empty original `Shared/` root.

### 3. Move specifications in a separate commit

Move `Where/Specifications` to `Specifications/Where`. Update `TLA_ROOT` in the shared CI paths module, `tla_selection`, `./tla-check`, the capture tools, [review matching](../../.mrreview/review.toml), protocol skill, Where testing guidance, live source references and tests. Keep the concern names and automatic local behavior. Update `Tools/Reports/pr_change_counts.py` so `.cfg` and `manifest.json` remain TLA+ inputs at the new depth. Compare category fixtures from both layouts and preserve historical Git URLs.

A pinned comparison may span both layouts. Resolve the root in the requested Git tree, including sparse checkouts. Validate parent directories and file modes before traversing either layout. Read old commits with the old root. Never substitute the working tree. For a move, deletion or ambiguous layout require complete discovery and compare both sides. Fail clearly on missing required inventory or an unsafe tree. Reject empty success.

Compare the complete case catalog and run it. Test one concern change with plain `./test` in an isolated diff, then a checker edit, deletion, symlink and a mixed Swift edit. Set `capture_home="$(mktemp -d)"` and exercise `HOME="$capture_home" ./tla-check --review-at COMMIT SPEC_OR_FOLDER` against old and new commits with the pinned tools available. Even an incomplete capture can write under the user's home directory. Inspect only the temporary receipts and the review matcher, then discard the isolated outputs. If protocol logic or coordination changes, stop the mechanical slice and reassess with the [protocol skill](../../.agents/skills/tla-verify-protocol/SKILL.md).

### 4. Move the rest of Where together

Move the remaining `Where/` tree to `Apple/Apps/Where/` in one coherent commit. Include both extensions, app-specific modules, RegionViewer, RegionKit tooling, backup scripts, commands, distribution docs and guidance. Correct the WhereUI fixture reference in SnapshotKitTesting. Update the repository root resolution in both moved commands, process fixtures, help, workflows, installer registry artwork, Bumper predicates, model links, generated regions, strings, app metadata, audiences, signing, caches, archive paths and selection. Use the owning generators for any regenerated files.

Search tracked scripts, skills, docs and workflow inputs for old roots and inspect strings constructed from path components. Include `Tools` test fixtures, [the registry](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-apps.json), CI controllers on main and scheduled callers. Update active plan links. Pin historical evidence to its original revision. Verify executability and behavior with fake child tools from another directory. Announce both new paths in the PR. Leave no `Where/` forwarding scripts or links.

### Which other apps are in scope?

Check main again at execution. At planning time Throw and MrReview have registry entries but no source trees. Leave absent apps alone. Include a newly landed app under `Apple/Apps/<family>` only after checking its host, Catalyst, iOS and distribution routes.

The registry currently accepts a single top-level `sourceDirectory`. Suppose `Apple/Apps/MrReview` exists with an invalid bundle ID. A deployed checker looking for `MrReview` could treat the app as absent and pass. Require both controllers to fail that fixture before the move. Using `Apple` instead would match unrelated apps. First support exact safe nested paths in the registry reader, Git tree checks, deployed and proposed signing preflight, selection, sparse checkouts and release consumers. Reject traversal and links. Verify an unrelated Apple edit, an absent optional app and an invalid signing input for a present one. If main must learn the format first, land that compatibility change before moving the affected app. Keep that slice pending until both controllers can see it. Continue independent work.

### Verify the hosted iOS boundary

Reconcile [each required environment](01-explain-ownership.md#the-ios-provider-is-mandatory) with the new paths. Keep all hosted iOS builds, tests, simulator work and captures on CircleCI, including full, focused, manual, audience and nightly routes. Keep Mac Catalyst and host tests distinct. Exercise a wrong revision and missing runtime in handoff fixtures. Neither a passing GitHub controller nor another attempt can establish CircleCI coverage.

## Acceptance and verification

Run from the repository root. Check each applicable row at the first affected commit and repeat the complete comparison at the final revision.

| Requirement | Procedure | Expected result |
| --- | --- | --- |
| R-07, R-09 | Repeat step 1 and compare translated inventories. Run `./test --architecture-only`, `./snapshot-shards check` and `./test --everything --review --record never`. Inspect differences using the same simulator and pinned OS. | Same products, members, dependency edges, test identities, resources, shard assignments and LFS object IDs. No re-recorded images. |
| R-01–04 | Replay both sides of moves and `./test --explain <path> --json` for CreditKit's `SoftwareCredit.swift`, `FlyoverView.swift`, WhereUI's `Tests/Support/TestStore.swift`, both app icons and installer fixtures. | Same chains after translation. TestStore reaches unit and snapshot tests. App artwork reaches Where and tool snapshots. Uncertain moves retain full coverage. |
| R-07, X-02 | Run `./tla-check --list` and `./tla-check`. Replay step 3 and the TLA tool tests. | Same concerns, passing cases and expected counterexamples. A model edit runs its concern automatically. |
| R-07, X-02 | Run `./icons --refresh-previews --dry-run`, `./attribution --check`, `./sf-symbols --lint`, `./xcstrings --lint`, `./swiftformat --lint`, `./shellcheck` and `mise exec -- ./sync-agents --check`. Repeat affected 03 tool suites, the old and new profile and change-count fixtures and the Flyover workspace checks. | Same generated inputs, links and command contracts except the two announced paths. No former root needed by a live caller. |
| R-07, R-10, X-05 | In a disposable candidate checkout put clean `installer-controller` (deployed main) and `installer-source` (candidate) checkouts at the root. Run `./ide --no-open` inside `installer-source`. From the outer checkout run `mise exec -- ruby Tools/InstallerKit/signing_preflight.rb installer-controller installer-source`. Repeat with `installer-source installer-source`. Inspect hosted proof and negative handoffs. | Both preflights check Where, WhereWidgets and WhereShareExtension. Invalid fixtures fail. Correct jobs attest to the intended revision. No release or deployment. |

## Recovery

On any unexplained mismatch stop the family, restore it and its consumers together and regenerate with `./ide --no-open`. Recompare against the untouched baseline. Restore the whole concern tree and reader together on model drift. Keep compatible readers on main while a deployed consumer still needs them. Keep selection broad and block known omissions. Never reset a baseline to accept missing coverage.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) require [R-07](README.md#requirements). R-01 through R-04 protect ownership and pinned evidence. R-09, R-10 and X-05 constrain job placement.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No app redesign, new project layout for manifests, new signing policy, shard rebalance or protocol change. No dependency on an unmerged app.

## Decisions and revisions

2026-12-22 — The owner put Apple after Tools. [Q-05](README.md#q-05) removes the original Where commands and directory. [Q-08](README.md#q-08) keeps developer apps with their families. [Q-02](README.md#q-02) applies to unsafe omissions.

## Progress

- [x] Capture the full reference, move and verify shared families.
- [x] Move and replay specifications, then migrate the Where product and commands.
- [x] Verify app presence, distribution, hosted routes and full test parity.
- [x] Review and publish with migration instructions and evidence.

## Execution record

Execution on [#808](https://github.com/kyleve/Stuff/pull/808) follows revision `af856041-013f-45b4-9067-2c58c75fd623`. Main at `f1138923d` still has no MrReview or Throw sources. At the grouped tools boundary, `./ide --no-open` generated the workspace. The reference contains 84 nodes, 30 test bundles, 153 grouped suite entries, 85 snapshot suites and 1,138 LFS objects by path. The comparison uses SwiftPM, both Tuist manifests, the shard reader and the generated Xcode project phases, settings and dependencies.

The ten shared-family commits from `2eb6b6521` to `b531c4b85` each passed generation, graph and Xcode project membership comparison, shard inventory and affected iOS bundles. The paths printed by the profile command retain the Apple prefixes. Rehearsal found a relative import in the atlas loader and a potential collision between the two CreditKit suites. Both CreditKit suites ran separately. Flyover passed 99 tool tests and its real shell and loader checks.

In `5dbb43240` all 134 model inputs retained their bytes. `./tla-check --list` retained 13 concerns. All 108 bounded cases ran, including the 73 expected failures. No protocol behavior changed. The two isolated `./tla-check --review-at` receipts for LaunchLifecycle at `e5ee6b57a` and `5dbb43240` contained nine cases and the same generated-model digest. A real model-only edit under `./test --base HEAD` ran that concern alone without a simulator. The TLA group and 140 classification, history, runner and graph tests passed.

Where moved in `6fb3972c6`. The translated graph, generated project, icon and shard comparisons matched. The staged tree contained the original 1,138 LFS paths and object IDs. All 1,038 original tool cases survived. Rehearsal caught five product command tests widening to native validation. Restoring their ordinary tool route also required guarding ancestor globs against native overlap. Native host and GIS checks remain separate. From the clean candidate, deployed main and the candidate signing controller both found Where, WhereShareExtension and WhereWidgets in the Where Development scheme. No release was made.

The architecture command passed 36 rule tests and lint. The tool rehearsal passed 34 Python and 35 Ruby checks for CreditKit, Where, RegionKit and TLA. The 17 GIS tests, 82 CircleCI helpers, attribution, icon dry run, symbols, 11 string catalogs, SwiftFormat, ShellCheck, npm lint and guidance checks passed. A formatting check caught a wrapped Flyover fixture path, corrected separately in `b7cb839e0`.

The full `./test --everything --review --record never` at the migrated app revision passed 3,310 tests in 5m 06s and 93 snapshot tests in 13m 52s on iPhone 17 with iOS 27.2. The review recorded 320 byte differences within the existing comparison budgets and eight deliberately missing references from fixture probes. We repeated the five suites covering the largest deltas on the same simulator. They passed again. Of the 30 comparison records, 29 matched exactly. One accessibility capture differed by 40 pixels in the count. All 1,074 tracked snapshot entries match the grouped-tools tree after translating their paths. No recording or tolerance changes.

Review of the final graph and generated Xcode projects at `8cc5ae32d` matched the original inventories. All 18 [selection replays](05-weekly-audit.md#what-the-comparison-predicts) preserved native, host and model selections. The review corrected profiling paths and links to historical commits in the module audit, European geometry credits and [LaunchLifecycle](../../Specifications/Where/LaunchLifecycle/README.md). The latter two links have to use their original layout. At `d891e06e7`, all 1,117 Swift files under the moved `Sources` directories matched their original contents. We resolved 34 pinned targets against Git, verified 102 cases with `./test RegionKitTests --skip-host-tests --record never` and repeated `./tla-check -- LaunchLifecycle` and `./attribution --check`. We removed the isolated model receipts and rehearsal checkouts.

## Resume point

Follow the updated [#808 checks](https://github.com/kyleve/Stuff/pull/808/checks) for the post-move revision. The earlier green hosted run covers the [grouped tool layout](03-developer-tools.md#execution-record). Keep the post-merge comparisons in 05 separate.

## Outcome

The product family, developer apps, shared libraries and specifications are in their new locations on [#808](https://github.com/kyleve/Stuff/pull/808). Update private launchers to `./Apple/Apps/Where/install` and `./Apple/Apps/Where/archive`. There are no forwarding commands. Hosted iOS validation stays on CircleCI.
