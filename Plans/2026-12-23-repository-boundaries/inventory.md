# What builds and what runs

[Decision summary](README.md) · [Experiments](02-boundary-trials.md) · [Tool comparison](research.md)

The most important split is between **making a thing, checking it, and giving it permission to ship**. Today InstallerKit means a Swift update client, an archive controller, a catalog writer and a website. Only the controller needs an identity capable of asking for signing. The website needs the resulting public data. Testing the appearance of the website needs neither a signed archive nor a real catalog.

Counts below use [main on December 23](https://github.com/kyleve/Stuff/tree/04ee600398a170de52c5b326573f2a8fbb910a63) unless a different revision is named. A file, an importable module, a package, a build target and a test invocation need different counts.

## Languages, entry points and inputs

`git ls-tree -r --name-only 04ee60039` lists **4,537 paths**. Count suffixes on the tracked paths, including references, fixtures and documentation. Inspect shebangs separately. These categories overlap.

| Surface | What is actually here |
| --- | --- |
| Apple | 1,807 Swift files. App and library code, an executable prototype, a macro, tests, architecture rules, SwiftSyntax helpers, package and Tuist manifests and a Swift script. 11 Xcode string catalogs. |
| Web | 214 TypeScript, 30 Astro and 20 CSS files, seven `.mjs` and one `.js`. Astro also emits HTML. Node runs unit tests, Playwright runs browsers. A JavaScript loader test lives under Apple. |
| Developer tools | 207 `.py` and 49 `.rb` files before the reset. Ruby also powers `Gemfile`, `fastlane/Fastfile` and `sync-agents`. There are 34 shell shebangs including hooks and extensionless commands, only eight `.sh` paths. |
| Models | 13 TLA+ modules containing PlusCal, 108 TLC configurations, manifests and model notes in [Specifications/Where](../../Specifications/Where). Java hosts the translator and model checker. No Java application. |
| Resources | 1,090 PNGs including 1,074 snapshot references, 65 JPEGs, 17 SVGs, three compressed GeoJSON sources, 406 TWKB geometries. The 385 installed geometries and 21 European source geometries have different owners. |
| Policies and formats | 59 JSON files, 12 YAML files across both extensions, five TOML files, 357 Markdown files and lockfiles. Also inspect generated plist manifests, catalogs, ZIPs, HTML, SQLite fixtures, Xcode result bundles and JUnit XML at their producer boundaries. |

Of 39 tracked executables, 22 are root commands. Nineteen use shell. `prototype` uses Python, `sync-agents` Ruby and `xcstrings` Swift. Root commands are a useful stable interface even when implementations move.

| Job to do | Commands and less visible owners |
| --- | --- |
| Bootstrap, edit, run | `worktree`, `ide`, `simulator`, `test`, `profile`, `prototype`, `flyover` and `tla-check`. Include local hooks and generated project inputs. |
| Check and investigate | `shellcheck`, `swiftformat`, `sf-symbols`, `xcstrings`, `snapshot-shards`, `circleci-artifacts`, `flaky`, `pr-change-counts`, `loc` and `codex-watchdog`. The weekly cost collector also has a Python module entry point. |
| Produce or maintain state | `icons`, `attribution`, `signing` and `sync-agents`. Also Where's `archive` and `install`, backup conversion, build stamping, dataset generation and the trusted delivery workflows. Some of these write outside the checkout. |
| Repository support | [.bumper](../../.bumper) and [Tools/Architecture](../../Tools/Architecture) enforce rules. [Tools/Linear](../../Tools/Linear) has an independent npm lock. Backlog migration records, plans, agent skills, editor configuration and hook inputs are maintained artifacts too. |

## Who consumes generated files?

Follow a change in the left column through production and verification. These are source traces. The [experiments](experiments.md) record which inputs we actually mutated. A generator's own suite covers only part of the path.

| Changed input | Producer and output | Who must observe the change |
| --- | --- | --- |
| Audience, Swift target or package link | [Project generation](https://github.com/kyleve/Stuff/blob/49994d97a51af36668af7cd09c48fcbad21b74e1/ide) resolves packages and produces projects, workspace and shared schemes. | Per-target builds, host tests and the [aggregate schemes](../../Workspace.swift). The build manifest and Xcode enumeration check the worker handoff. |
| Alternate icon artwork or name | [`./icons`](../../icons) maintains `AppIcon.xcassets`, WhereUI’s preview catalog and `AppIcons.json` together. | Where builds and the icon picker. [Where’s registration](../../Apple/Apps/Where/.installerkit/app.json) also uses the primary light and dark PNGs. They reach the public website and registration check. [08.2](08.2-installer-configuration.md#what-reached-each-consumer) gave the WebKit examples their own images. |
| Product link, `Package.resolved`, external skill or development tool | [`./attribution`](../../attribution) produces Where’s bundled `attribution.json` from pinned inputs and declared sources. | CreditKit and Where. Check drift with `./attribution --check` and the app resource with [`AppAttributionTests`](../../Apple/Apps/Where/App/Tests/AppAttributionTests.swift). |
| Commit, audience, archive channel or attempt | [Where](../../Apple/Apps/Where/App/Scripts/stamp-build-info.sh) and [installer](../../Tools/InstallerKit/stamp-installer-info.sh) post-build scripts stamp the built Info.plist before signing. | Where’s `BuildInfo`, [`InstalledBuild`](../../Apple/Shared/InstallerKit/Sources/InstalledBuild.swift) and the controller’s [IPA validation](../../Tools/InstallerKit/installer_distribution.py) before a receipt can be issued. |
| Public release, status, app registration or template | The [catalog writer](../../Tools/InstallerKit/catalog_writer.py) merges eligible updates. The [site command](../../Tools/InstallerKit/installer_update_site.py) builds pages, assets and OTA manifests. | Installer clients, Pages and browser visitors. The [offline fixture](https://github.com/kyleve/Stuff/blob/04ee600398a170de52c5b326573f2a8fbb910a63/Tools/Tests/Fixtures/installer_update_site_snapshots.py) uses the same renderer with synthetic catalogs. |
| App capture or atlas format | [Flyover](../../Tools/Flyover/flyover_export.py) exports a manifest and images. [Pages](../../.github/workflows/installer-pages.yml) combines the viewer, installer and Mosaic. | Swift capture, Python validation and TypeScript viewer tests share [a v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json). Paths and retention affect old links too. |
| Region alias or boundary | [Offline generation](06-region-release.md) uses normalized inputs to build `regions.json`, TWKB geometry and artwork. | Runtime lookup, packaging and attribution. [Backup conversion](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Apps/Where/Tools/upgrade-backup.rb) also reads the installed catalog to identify loggable regions. |
| Legacy record or migration rule | The same converter writes a v12 backup manifest. | [Ruby upgrade tests](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb) exercise migrations. The operator can load an upgraded backup through WhereCore. |
| PlusCal process, invariant, expectation or model bound | [`./tla-check`](../../tla-check) translates the model and runs TLC with each manifest configuration. | Both passing behaviors and intended counterexamples must match. [Captured reviews](../../Tools/TLA/tla_capture.py) use their pinned revision. |
| External skill pin or guidance file | [`./sync-agents`](../../sync-agents) manages local installations and links. | Agent entry points and `--check`. Keep generated links out of Git. External skills also feed attribution. |

## Products and targets

[Package.swift](../../Package.swift) exports 23 one-target libraries. Its macro and host test bring the root to 25 targets. These are the current responsibilities, independent of which directory eventually contains them.

| Responsibility | Modules or products |
| --- | --- |
| Where and its extensions | `WhereCore`, `WherePresentation`, `WhereUI`, `WhereWidgetUI`, `WhereIntents`, `WhereCrashReporting` and `RegionKit`. [Apps](../../Apps/Project.swift) owns the Where host, Widgets and Share extension. Developer, Beta and App Store builds vary one product. |
| Shared runtime | `BroadwayCore`, `BroadwayUI`, `CreditKit`, `JournalKit`, `LifecycleKit`, `LifecycleKitUI`, `PeriscopeCore`, `PeriscopeUI`, `PeriscopeTools`, `Inspector`, `Flyover`, `InstallerKit` and `InstallerKitUI`. A library used by a developer build can have a different audience from a shipping dependency. |
| Test support and compiler | `SnapshotKit`, `SnapshotKitTesting`, `TestHostSupport`, `PeriscopeMacros` and `PeriscopeMacrosTests`. [Tests](../../Tests/Project.swift) owns `StuffTestHost`. The macro runs on the build machine. |
| Other executables | `RegionViewer` supports iPhone, iPad and Mac Catalyst. `BroadwayCatalog` is a catalog app. Both live in the Apps project. [JournalBenchmark](../../Apple/Shared/Periscope/Prototypes/JournalBenchmark/Package.swift) has its own macOS executable, dependency and resolution. The [Tuist package](../../Tuist/Package.swift) supplies project dependencies. |
| Conditional products | [Installer registrations](../../.installerkit/apps.json) name Where, Throw and Mr Review. Only Where has its host here. Preserve optional source checks, Mr Review's host and Catalyst jobs when present, and historical callers. A registration alone cannot prove a product is built. |
| Sites | [Three npm workspaces](../../package.json). InstallerKit renders the library, app and channel pages. Flyover renders an atlas viewer. SubwayMosaic, published as Station Type, is a separate editor using Three.js. All share one Pages deployment. |

### Test and build products

The reset's evaluated [workspace](../../Workspace.swift) has 62 local targets across three local project paths. There are 25 root package targets, seven in Apps and 30 in Tests. Do not count the combined test target as another suite.

| Boundary | Measured coverage and owner |
| --- | --- |
| Swift tests | 22 units within Tests and two app-hosted units, `WhereTests` and `BroadwayCatalogTests`. [12 members](../../Tuist/ProjectDescriptionHelpers/TestSuites.swift) share a host in the full scheme, which therefore executes 13 physical unit targets. One separate host macro suite. |
| Native snapshots | Six bundles. `WhereUISnapshotTests`, `InstallerKitUISnapshotTests`, `ToolsSnapshotTests`, `FlyoverSnapshotTests`, `PeriscopeToolsSnapshotTests` and `InspectorSnapshotTests`. 85 suites, 93 case records and 1,022 reference PNGs. The 37/21/27/0 partition is a scheduling decision. |
| Web | CircleCI runs all three workspaces. InstallerKit has 4 Node tests, Flyover 15 and Mosaic 122. Also two Flyover loader tests, the CLI shell suite, six Flyover and three Mosaic browser projects. Mosaic owns the other 52 PNG references. Actions runs eight lint rule tests. |
| Tool tests | The [tool command](../../Tools/Testing/tool_tests.py) found 1,035 Python and 156 Ruby cases before the reset. Afterward 589 and 157. Discovery has 15 groups. It excludes independent CircleCI helpers, RegionKit's pinned GIS environment, Swift and renderer cases. |
| Other checks | At the reset, RegionKit had 17 Python GIS cases **in addition to** its 17 ordinary tool cases. [After 06](06-region-release.md#progress-and-execution-record) it has 23 GIS cases, 24 ordinary cases and a separate full bundle check. The reset has 27 CircleCI helper tests. Also run Bumper configuration, mutation tests and lint, Swift layout and direct imports, attribution and backup command regressions, model checks and unsigned installer handoffs. |
| Privileged or opt-in | Real signing, release writes and raw geographic data refresh are separate from offline validation. The standalone benchmark has no CI job. The two operator-only Swift tests for backup import and field fixture extraction report skips in an ordinary local run. |

Reproduce discovery in a prepared checkout with `swift package dump-package`, `swift package describe --type json`, `python3 -B -m Tools.Testing.tool_tests --list`, `./tla-check --list`, `./snapshot-shards check` and [the validation commands](01-run-every-test.md#acceptance-and-verification). Compare identities as well as counts. Of 1,191 original tool IDs, 711 stayed the same. The reset removed or renamed 480 and added 35. Much of that difference is deleted selector, audit and workflow machinery. Test counts alone cannot show equivalent behavior.

## How far does a native edit travel?

![Across six examples, following logical links avoids adding up to 11 other bundles from the combined test target.](illustrations/bundle-impact.svg)

[Open the full-size figure](illustrations/bundle-impact.svg). These are measured **graph reachability counts** and a hypothetical choice of execution unit. They say nothing about runtime savings. For example, Flyover reaches `FlyoverTests`, `WhereIntentsTests`, `WhereTests` and `WhereUITests`. Only the first belongs to the group. Treating the group as indivisible would run 15 logical bundles. Both choices also reach `FlyoverSnapshotTests` and `WhereUISnapshotTests` outside the chart. Preserve the original names through compilation, filtering and reporting.

To reproduce, prepare the reset checkout with `./ide --no-open`. Run `mise exec -- tuist graph --format json --no-open --output-path "$directory"` with an existing temporary directory. In Tuist 4.200.5's `graph.json`, read the alternating key/value arrays `projects` and `dependencies`. Restrict both endpoints to target records in the root, Apps or Tests project. Deduplicate the resulting 240 directed links, taking all platform conditions together. Walk from each scheme test target to its dependencies. For each input in the figure count the targets in `Stuff-iOS-Tests` that reach it. If `GroupedLibraryTests` in `Stuff-iOS-FullTests` also reaches it, union in the 12 ordinary targets absent from the full scheme.

Three limits are visible in the export. `RegionViewer` has no incoming test link, yet the project still needs to build it. RegionKit has a resource **folder** reference. Individual TWKB paths are absent. `ToolsSnapshotTests` has three direct links, to `StuffTestHost`, `SnapshotKitTesting` and `TestHostSupport`. Its post-build script names the Python command, but its input and output file lists and paths are empty. The graph alone cannot connect an Astro edit to that bundle.

## What is actually tangled?

| Revision | Python files · literal links · cyclic components by size | Ruby inputs · literal links · cyclic components by size |
| --- | --- | --- |
| [Main](https://github.com/kyleve/Stuff/tree/04ee600398a170de52c5b326573f2a8fbb910a63) | 207 · 507 · 15 and 2 | 52 · 55 · 2 |
| [Layout proposal](https://github.com/kyleve/Stuff/tree/56df6b148dba07571165c22f2f6c7a5d6eeecb70) | 216 · 515 · 15 and 2 | 54 · 54 · none observed |
| [Reset](https://github.com/kyleve/Stuff/tree/6abeb121711f4a76c75d2a67b59bbd468833e65d) | 150 · 266 · 2 | 52 · 55 · 2 |
| [Before 04](https://github.com/kyleve/Stuff/tree/d8e56953f7b2b3ec195ae0a2a1eab7af7e59c735) | 160 · 297 · 2 | 52 · 55 · 2 |
| [After 04](https://github.com/kyleve/Stuff/tree/b7fa565cf8e9b563823e9d26036cd0013294b6ed) | 172 · 357 · none observed | 52 · 55 · 2 |
| [Before 06](https://github.com/kyleve/Stuff/tree/8053f2701614ee0ac438be9aabd6f51fd0686bd0) | 201 · 461 · none observed | 52 · 55 · 2 |
| [After 06](https://github.com/kyleve/Stuff/tree/23bbd6b66917b7ec44a72f7f2a2c12c3580d0726) | 224 · 540 · none observed | 46 · 43 · none observed |

A cyclic component is a set of files that can each reach the others. These are **static references**, including tests and imports inside functions. A deferred import can work perfectly at runtime and still make package extraction difficult.

- The 15-file Python component reached from `Tools/Testing/test_selection.py` into 14 CI files and back. Removing the selector removed the entire component.
- Before 04, [distribution](https://github.com/kyleve/Stuff/blob/d8e56953f7b2b3ec195ae0a2a1eab7af7e59c735/Tools/InstallerKit/installer_distribution.py) and [feed updates](https://github.com/kyleve/Stuff/blob/d8e56953f7b2b3ec195ae0a2a1eab7af7e59c735/Tools/InstallerKit/installer_update_feed.py) imported each other in seven places. That counted as two directed links. [04](04-tools-and-delivery.md#review-and-verification) removed all seven imports. The number of file pairs rose as the owners and their tests became separate modules. No Python cycle appeared in the new scan.
- The [RegionKit launcher](https://github.com/kyleve/Stuff/blob/8053f2701614ee0ac438be9aabd6f51fd0686bd0/Apple/Apps/Where/RegionKit/Tools/generate-regions.rb) and [release command](https://github.com/kyleve/Stuff/blob/8053f2701614ee0ac438be9aabd6f51fd0686bd0/Apple/Apps/Where/RegionKit/Tools/region_release.rb) required each other conditionally. [#818's release module](https://github.com/kyleve/Stuff/blob/56df6b148dba07571165c22f2f6c7a5d6eeecb70/Apple/Apps/Where/RegionKit/Tools/Release/Sources/region_release.rb) takes the generator as a one-way dependency. [06](06-region-release.md#outcome) removed both sides. The six Ruby files and their 12 literal links are gone.
- The 79 additional Python links are all in [RegionKit](../../Apple/Apps/Where/RegionKit/Tools/). They include test helpers and calls that previously crossed a process boundary. This counts direct references, including imports of a package and its child. [Lint](../../Tools/README.md#python-imports-under-tools-and-apple) now checks all 31 RegionKit files and 186 files under `Tools/`. The repository-wide scan also counts six CircleCI files and [one Where command test](../../Apple/Apps/Where/Tools/Tests/Commands/test_where_archive.py).

For the table, read tracked blobs with `git ls-tree -r` and `git cat-file --batch`. In each `.py` file walk the Python AST, including nested `Import` and `ImportFrom`. Resolve relative levels first. Try the module and each imported child against a tracked dotted path ending in `.py`, then `/__init__.py`, then the sibling `.py` path. In Ruby count `.rb` files, `Gemfile`, `fastlane/Fastfile` and `sync-agents`. Resolve literal line-leading `require_relative` calls from their file, including guarded calls. Deduplicate directed file pairs, then group mutually reachable files and drop singletons. This deliberately misses dynamic loading, file access and subprocesses. It is a diagnostic, unsuitable for deciding what to skip.

## Keep the useful parts of #818

A [352-file change](https://github.com/kyleve/Stuff/pull/818) left the Python cycles intact and fixed one Ruby cycle. A local `git merge-tree --write-tree --name-only` preview against the reset reported 90 conflicted paths, 42 under `Tools/CI`. The branches overlap precisely where code has been deleted. Neither proposal needs the other to land.

Keep `Apple/Apps/<Product>/App` for the shipping host, sibling product modules, `Apple/Shared` for reuse, and each website's existing `src/` and `tests/`. Take the RegionKit separation, private test support and small compatibility launchers as individual changes with real callers. Use each language's package layout in Tools. An extra `Sources/` outside Python `src/` or Ruby `lib/` adds little. If #818 lands first, reapply the behavior to its current paths, keep the public launchers needed by older controllers and verify the resulting product and test inventories. Never restore the deleted selectors just to resolve a rename.
