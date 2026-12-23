# Targets and distribution

## Targets

- Declare libraries in [`Package.swift`](../../Package.swift). A new module also ships a `README.md` and `AGENTS.md` as described in [Per-module docs](repository-docs.md#per-module-docs).
- Keep each iOS test bundle with its host. [`Apps/Project.swift`](../../Apps/Project.swift) declares apps, extensions, and tests that run inside a product app, such as `WhereTests`. [`Tests/Project.swift`](../../Tests/Project.swift) declares `StuffTestHost` and the library and snapshot bundles that use it through `unitTests`.
- Pass repository paths through Tuist’s `Path` API, for example `sources: .paths(["//Apple/Apps/Where/WhereCore/Tests/**"])` and `resources: [.glob(pattern: "//Apple/Apps/Where/App/Resources/**")]`. The typed arguments resolve `//` from the checkout root. Bare glob strings bypass that lookup. Test selection reads the same literal paths to match Git changes to bundles.
- [`Workspace.swift`](../../Workspace.swift) combines the projects and defines the aggregate test schemes. [`TestSuites.swift`](../../Tuist/ProjectDescriptionHelpers/TestSuites.swift) shares test settings and group membership across manifests.
- **Ordinary iOS tests** run through two shared schemes. Register each new ordinary bundle in `ordinaryTests` in `TestSuites.swift` with the project that owns it. This also creates its individual scheme. `Stuff-iOS-Tests` keeps individual bundles for focused runs. `Stuff-iOS-FullTests` runs the complete suite and compiles selected libraries' tests into a single serial bundle. Group a library only after verifying shared-state cleanup, resource lookup and module-level reporting. GitHub runs host-side tests through `./test --skip-architecture PeriscopeMacrosTests`.
- **Documentation-only PRs**: Both CI providers use [`Tools/CI/Sources/ci_changes.py`](../../Tools/CI/Sources/ci_changes.py) to classify the complete PR diff. Eligible changes to Markdown and files under the top-level `Plans/` directory skip expensive jobs while preserving required check names. A non-forced merge can reuse verified PR results when the base, landed tree and reclassified inputs match. A mixed head that skipped work for a documentation update cannot prove the merge. Manual full runs execute all checks. See [the CI selection contract](../../Tools/AGENTS.md#ci-selection) and [tooling overview](../../Tools/README.md#documentation-only-ci).
- Bundle runtime test fixtures through `unitTests(resources:)` in `Tests/Project.swift`. Resolve them from the test bundle so CI workers need no source checkout.
- **CircleCI build handoff**: One `m4pro.large` builder builds the schemes needed by the [native assignment](../../Tools/README.md#affected-tests-on-the-mac-builder). Full runs build both sequentially. Inventory enumeration always retains the snapshot scheme. The unit worker and parallel snapshot workers attach its products and run without compilation. Each worker validates the build manifest before it starts a simulator. The [daily CircleCI schedule](../../Tools/README.md#daily-where-audience-builds) owns the **Where Beta** and **Where App Store** compile checks. `./snapshot-shards` assigns suites to the planned shards and reserves the last worker for intake. A new suite runs on the intake shard until rebalancing adds it to the plan. Each active snapshot worker must execute exactly its assigned suites. Empty workers report zero cases. The Linux verifier checks the complete set of reports. For [manual full validation](../../Tools/README.md#manual-full-validation) on a stacked branch, start CircleCI with `manual_full_gate=true` first. Within an hour, pass the pipeline UUID to GitHub's **CI** workflow on the same tip. Ordinary pushes and pull requests do not set `manual_full_gate`.
- **Image snapshots are the exception: one bundle per module, one shared scheme.** Each module owning image references has its own `*SnapshotTests` target over its `SnapshotTests/` folder. All are listed in the single shared **StuffSnapshotTests** scheme and its dedicated CI `snapshot` job. Snapshots are slow and LFS-backed. They run separately from ordinary iOS tests. References under any `__Snapshots__/` directory are Git LFS (`.gitattributes`. The CI job hydrates them explicitly). Framework halves: `Apple/Shared/SnapshotKit` (shippable matrix + previews) and `Apple/Shared/SnapshotKitTesting` (test-only pipeline, whose own regression bundle **SnapshotKitTestingTests** pixel-probes without LFS and runs in the ordinary iOS schemes).
- **Adding image coverage for a module** requires a `*SnapshotTests` target in `Tests/Project.swift`. Declare `SnapshotKitTesting` and the other modules the tests import. Add the target to `snapshotTests` in `Workspace.swift` so the shared `StuffSnapshotTests` scheme and CI job build and run it. References follow the sources automatically via `#filePath`.
- **Generated websites use the same snapshot scheme.** `ToolsSnapshotTests` renders the install site's production Astro HTML in hosted WebKit through `SnapshotKitTesting`. Local builds run the fixture generator with installed site dependencies. The iOS test builder copies a verified fixture into the same test bundle. [Fixture contract](../../Tools/AGENTS.md#install-site-snapshots)
- **Separate snapshot bundles are safe because each `.xctest` gets its own `StuffTestHost` process.** [PR #146](https://github.com/kyleve/Stuff/pull/146) records the Xcode 27 process IDs. Each bundle statically embeds its own copy of `SnapshotKitTesting`'s capture state. If a future toolchain shares a host process across bundles, check that the copies coordinate UIKit method exchanges before adding another image bundle.
- **Snapshots containing scrolling content use full-content sizing.** Use SnapshotKit's full-content device presets for ordinary `ScrollView`, `List`, `Form`, or equivalent UIKit-backed content. Those presets keep the normal device width and minimum viewport height while growing vertically. Use an explicit two-axis preset for a spatial canvas that intentionally scrolls in both dimensions. Its bounded capture grows from the normal viewport along both axes. Fixed device frames are for subjects without scrolling content. The explicit `Frame.viewport` API also covers bounded adaptive shells. Pair each shell with full-content captures of its scrolling panes; viewport coverage proves composition and chrome only. Preserve production navigation, tab, sheet, search, and toolbar chrome when measurement converges. Snapshot an intentionally bounded or greedy container's shared scrolling child directly. Never add snapshot-only production layout (see `SnapshotConfiguration.Frame.fullContent` and `.fullContent2D`).

### Direct dependencies and type identity

Declare each package module a target imports, even when another dependency
also uses it. For example, `WhereUITests` imports both `WhereUI` and
`BroadwayUI`. Tuist can link both into the test bundle with one copy of Broadway.

After generation, `mise exec -- tuist inspect dependencies --only implicit`
checks the project graph. Tuist accepts transitive imports through external
packages, including this repository's package. Run
`python3 -m unittest Tools.Architecture.Tests.test_direct_imports` on macOS to check direct
imports against both project manifests and the package. CI runs both checks.

When changing linkage, check whether separate binaries in the same process
embed copies of a static dependency. Those copies can disagree on the identity
of a Swift type. In [#73](https://github.com/kyleve/Stuff/pull/73), WhereUI
set a stylesheet under one environment key and Broadway read the default
through another copy of the key.

Run `./test --all` when changing how these modules link. Running `WhereUITests`
alone missed the original regression. [`WhereStylesheetEnvironmentTests.updatesResolvedStylesWithEnvironmentChanges`](../../Apple/Apps/Where/WhereUI/Tests/WhereStylesheetTests.swift)
checks that the stylesheet follows the root's traits across the module boundary.

## Deployment

[`ProjectSettings.swift`](../../Tuist/ProjectDescriptionHelpers/ProjectSettings.swift) sets the default destinations, minimum iOS version, and signing team for both projects.
[`Apps/Project.swift`](../../Apps/Project.swift) declares app-specific destinations such as Mac Catalyst for RegionViewer.
The package also supports macOS for host-side tools and tests. Put a shipping host in `Apple/Apps/<Product>/App` with literal paths in `Apps/Project.swift`. Register its identity and signed targets in [the app registry](../../.github/installer-apps.json). Only a trusted registration on main can authorize publication.
Use [`./install --app <id>`](../../install) for development installs. Where also has
[`./Apple/Apps/Where/install`](../../Apple/Apps/Where/install). That command is macOS-only. It needs a signing team
configured once via `./ide --team-id` (see
[Where installation guidance](../../Apple/Apps/Where/Guidance/installation.md#installing-to-a-device)). Its `--dry-run`
resolves the exact physical device without generating, building, installing,
or launching.
For remote installs, [`./Apple/Apps/Where/archive`](../../Apple/Apps/Where/archive) exports a signed Where
Development IPA. The opt-in [GitHub distribution workflow](../../.github/workflows/installer-distribution.yml)
publishes enabled registered apps on `main` and PRs labeled `installable:<id>` or `installable` through a controller from `main`.
The same trusted registration supplies the identity, scheme, product and explicit list of signed targets.
[`InstallerKit`](../../Apple/Shared/InstallerKit/README.md) owns the reusable update engine.
[`InstallerKitUI`](../../Apple/Shared/InstallerKitUI/README.md) owns its native update page.
Apps inject their model, branding, and optional section modifiers for host search.
Configured local Development builds can browse remote builds. Reinstall through Xcode or the app's local installer to return to Local.
All registered iOS apps share one catalog and install site. Main builds appear on
the homepage, and each app has its own PR pages. The site deploys from `main` independently of signed builds.
Read [the installer guide](../../Tools/InstallerKit/README.md)
when adding an app. `./signing setup --app <id>` prepares signing and enables a registered app after its configuration merges.
Add `--pr <number>` to prepare its PR source and request publication. Use `--dry-run` to preview setup.
`InstallerKitTests` and `InstallerKitUITests` run in `Stuff-iOS-Tests`.
`InstallerKitUISnapshotTests` runs in `StuffSnapshotTests`. Read
[`Apple/Apps/Where/DISTRIBUTION.md`](../../Apple/Apps/Where/DISTRIBUTION.md) for signing and account setup;
[Where installation guidance](../../Apple/Apps/Where/Guidance/installation.md#installing-to-a-device) owns its invariants.
