# Targets and distribution

## Targets

- Declare libraries in [`Package.swift`](../../Package.swift). A new module also ships a `README.md` and `AGENTS.md` as described in [Per-module docs](repository-docs.md#per-module-docs).
- Keep each iOS test bundle with its host. [`Apps/Project.swift`](../../Apps/Project.swift) declares apps, extensions, and tests that run inside a product app, such as `WhereTests`. [`Tests/Project.swift`](../../Tests/Project.swift) declares `StuffTestHost` and the library and snapshot bundles that use it through `unitTests`.
- Pass repository paths through Tuist’s `Path` API, for example `sources: .paths(["//Apple/Apps/Where/WhereCore/Tests/**"])` and `resources: [.glob(pattern: "//Apple/Apps/Where/App/Resources/**")]`. The typed arguments resolve `//` from the checkout root. Bare glob strings bypass that lookup. The direct-import check and snapshot discovery read these literal paths.
- [`Workspace.swift`](../../Workspace.swift) combines the projects and defines the aggregate test schemes. [`TestSuites.swift`](../../Tuist/ProjectDescriptionHelpers/TestSuites.swift) shares test settings and group membership across manifests.
- **Ordinary iOS tests** run through two shared schemes. Register each new ordinary bundle in `ordinaryTests` in `TestSuites.swift` with the project that owns it. This also creates its individual scheme. In the default workspace, `Stuff-iOS-Tests` keeps individual bundles for focused runs. `Stuff-iOS-FullTests` covers the ordinary suite and compiles selected libraries' tests into one serial bundle. Focused CI also uses that grouped scheme when it needs any member. Read the request and results to determine coverage. Group a library only after verifying shared-state cleanup, resource lookup and module-level reporting. [CircleCI’s `test-macos` job](../../Tools/README.md#continuous-integration) runs the Apple host checks separately, including `python3 -B -m Tools.Apple.macros`.
- Bundle runtime test fixtures through `unitTests(resources:)` in `Tests/Project.swift`. Resolve them from the test bundle so CI workers need no source checkout.
- The [CircleCI builder](../../Tools/README.md#native-handoff-on-circleci) builds both aggregate test schemes for every full run. Preserve the logical bundle names in grouped reports. New snapshot suites run on the intake worker until rebalanced. The unit worker or serial builder lists every requested test scheme for verification. The [input reader](../../Tools/Apple/ios_inputs.py) needs a fresh review when a new script, build setting or generated resource can read extra files. Reconcile the reader before merge. Full iOS can cover uncertainty about a diff, but cannot clear an ownership failure.
- Run [`./lint ownership`](../../Tools/README.md#native-ownership) on a prepared Mac after changing inputs. Stage `CardTests.swift` beside `__Snapshots__/CardTests/` or move its references with it. The hook checks the staged paths. Mac lint also requires the declared image target to compile the suite. [Tests](../../Tools/Apple/Tests/test_ios_inputs.py) cover excluded sources and copied data.
- **Image snapshots are the exception: one bundle per module, one shared scheme.** Each module owning image references has its own `*SnapshotTests` target over its `SnapshotTests/` folder. The default **StuffSnapshotTests** scheme lists all of them. CI runs the requested image bundles in the `snapshot` job or on the serial builder. Snapshots are slow and LFS-backed. They run separately from ordinary iOS tests. References under any `__Snapshots__/` directory are Git LFS (`.gitattributes`. The CI job hydrates them explicitly). Framework halves: `Apple/Shared/SnapshotKit` (shippable matrix + previews) and `Apple/Shared/SnapshotKitTesting` (test-only pipeline, whose own regression bundle **SnapshotKitTestingTests** pixel-probes without LFS and runs in the ordinary iOS schemes).
- **Adding image coverage for a module** requires a `*SnapshotTests` target in `Tests/Project.swift`. Declare `SnapshotKitTesting` and the other modules the tests import. Add the target to `snapshotTests` in `Workspace.swift` so the shared `StuffSnapshotTests` scheme and CI job build and run it. References follow the sources automatically via `#filePath`.
- **Flyover recording runs one registered method.** [The recorder](../../Tools/Flyover/record.py) uses the dedicated `Flyover-<bundle>` scheme with the normal renderer settings. Keep that bundle in `StuffSnapshotTests` for ordinary validation. The aggregate scheme also prepares the installer website, which an unsigned recording should never need.
- **Generated websites use the same snapshot scheme.** `ToolsSnapshotTests` renders the install site's production Astro HTML in hosted WebKit through `SnapshotKitTesting`. Local and CircleCI builds generate fresh fixtures from the same site dependencies. [Fixture contract](../../Tools/AGENTS.md#install-site-snapshots)
- **Separate snapshot bundles are safe because each `.xctest` gets its own `StuffTestHost` process.** [PR #146](https://github.com/kyleve/Stuff/pull/146) records the Xcode 27 process IDs. Each bundle statically embeds its own copy of `SnapshotKitTesting`'s capture state. If a future toolchain shares a host process across bundles, check that the copies coordinate UIKit method exchanges before adding another image bundle.
- **Snapshots containing scrolling content use full-content sizing.** Use SnapshotKit's full-content device presets for ordinary `ScrollView`, `List`, `Form`, or equivalent UIKit-backed content. Those presets keep the normal device width and minimum viewport height while growing vertically. Use an explicit two-axis preset for a spatial canvas that intentionally scrolls in both dimensions. Its bounded capture grows from the normal viewport along both axes. Fixed device frames are for subjects without scrolling content. The explicit `Frame.viewport` API also covers bounded adaptive shells. Pair each shell with full-content captures of its scrolling panes; viewport coverage proves composition and chrome only. Preserve production navigation, tab, sheet, search, and toolbar chrome when measurement converges. Snapshot an intentionally bounded or greedy container's shared scrolling child directly. Never add snapshot-only production layout (see `SnapshotConfiguration.Frame.fullContent` and `.fullContent2D`).

### Direct dependencies and type identity

Declare each package module a target imports, even when another dependency
also uses it. For example, `WhereUITests` imports both `WhereUI` and
`BroadwayUI`. Tuist can link both into the test bundle with one copy of Broadway.

After generation, `mise exec -- tuist inspect dependencies --only implicit`
checks the project graph. Tuist accepts transitive imports through external
packages, including this repository's package. Run
`./lint architecture` on macOS to check direct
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
The package also supports macOS for host-side tools and tests. To get the app onto a connected iPhone without the Xcode UI, use
[`./Apple/Apps/Where/install`](../../Apple/Apps/Where/install). That macOS command needs the pinned Tuist and a signing team
configured once via `./xcode --team-id` (see
[Where installation guidance](../../Apple/Apps/Where/Guidance/installation.md#installing-to-a-device)). Its `--dry-run`
reads the Where settings and resolves the exact physical device without generating, building, installing or launching.
For remote installs, [`./Apple/Apps/Where/archive`](../../Apple/Apps/Where/archive) exports a signed Where
Development IPA. The opt-in [GitHub distribution workflow](../../.github/workflows/installer-distribution.yml)
publishes enabled registered apps on `main` and PRs labeled `installable` through a controller from `main`.
The app registry selects identities; the signing registry selects schemes, products, and targets.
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
