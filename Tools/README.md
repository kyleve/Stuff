# Stuff Tools

## Standalone reports

[Reports/](Reports/) contains Python modules that read repository or provider data for people. The weekly CI audit and PR change counts live here. Keep their entry points stable with `python3 -m Tools.ci_cost` and `./pr-change-counts`. Keep tests beside each group under its own `Tests/` directory.

Keep shared libraries and code used by builds, validation, publication or generated fixtures outside this directory. For example, the audit reads CircleCI data, but the shared CircleCI transport also serves publication and stays in `Tools/`.

## Lint

Run `./setup` once on Mac. Then use `./lint` to check guidance, shell and Swift formatting, SF Symbols, string catalogs, attribution, Ruby imports, [native ownership](#native-ownership), Swift layout, Python and web lint, Astro types and architecture. It stops at the first failure. It never generates the Xcode workspace or fixes files.

`./lint architecture` needs Xcode alone. It runs [Bumper](Architecture/bumper.sh) configuration, rule tests and lint, then checks [direct Swift imports](Architecture/direct_imports.py). CI runs these operations separately in Bumper Bowling and Repository tools. CircleCI also uses Tuist to check the generated graph.

### Native ownership

Run `./lint ownership` on a prepared Mac. It evaluates the current working tree, including uncommitted sources. It needs the packages installed by `./setup`. Use `./xcode --no-open` to refresh them after a dependency change.

- A Swift file under `Apple/` or `Tools/SnapshotTests/` must compile in a target. A copied resource alone does not count. Standalone packages and Mac tests can own sources. Sample projects in a module’s `Tools/Tests/Fixtures/` are test data, including their manifests, catalogs and app settings. Any real target that reads them still counts.
- Native references belong under `__Snapshots__/<suite>/` beside `<suite>.swift`. The declared image target must compile the suite and participate in the snapshot scheme. Browser references stay with their site.
- Resource names must match Git spelling, including folder case. A copied folder must expand to actual files. Declare string catalogs, asset catalogs and data in native `Resources/` or `Tests/Fixtures/` directories as resources. Tool fixtures and ordinary documentation have their own roles. A registration cannot hide another reader of the same input.

After formatting and agent sync, [pre-commit](../.githooks/pre-commit) checks the final index offline with Git and Python. Stage the neighboring suite, move the reference with it or repair the declared root in `Tests/Project.swift`. For example, `SnapshotTests/__Snapshots__/CardTests/title.png` needs a staged `SnapshotTests/CardTests.swift`. A suite in the working tree or added with `git add -N` does not count. The hook cannot see target exclusions. Run complete lint on a prepared Mac.

`SKIP_OWNERSHIP_CHECK=1 git commit …` skips only that local check and prints a notice. CI still enforces ownership. To carry a defect that already exists on the target, show the same path and rule failing at the pinned base in the PR. Only then add a reviewed entry to the optional `Tools/Architecture/ownership-exceptions.json`. For example, a hypothetical old fixture might need this entry.

```json
{
  "exceptions": [
    {
      "path": "Apple/Example/Tools/Example.swift",
      "rule": "unowned-source",
      "reason": "Move this sample to the tool test fixtures",
      "issue": "https://linear.app/kve/issue/STU-123"
    }
  ]
}
```

Only `unowned-source` and `missing-snapshot-suite` accept exceptions. Supply one literal file and a Linear cleanup link. Remove the entry in the change that fixes, moves or removes the file. An edit to the exception file or a listed path requires full iOS validation.

[Input tests](Apple/Tests/test_ios_inputs.py) cover membership and folder expansion. [Ownership tests](Architecture/Tests/test_ownership.py) distinguish roles and enforce exception scope. [Index tests](Architecture/Tests/test_staged_ownership.py) check staged declarations and repairs. [Planning tests](CI/Tests/test_ios.py) enforce the full run.

## Ruby imports

Ruby belongs to [Fastlane](InstallerKit/Fastlane/). Keep the root `Gemfile`, `fastlane/Fastfile` and `stuff_signing.gemspec` as integration points. Put gem sources in `lib/` and tests in `test/`. Only `checkout.rb`, `imports.rb` and `run_tests.rb` live beside the gemspec. Use Python for other repository tools.

Keep imports acyclic. Use a literal `require_relative` for a fixed file dependency. [The check](InstallerKit/Fastlane/imports.rb) parses tracked and unignored Ruby files with Prism, including scripts identified by their shebang. It follows calls inside conditions and methods, including `Kernel.require_relative`. A computed relative path, missing or linked source, parse error, self-import or cycle fails lint. Follow the reported file and line numbers to move shared logic out of the importing commands.

Run `mise exec -- ruby Tools/InstallerKit/Fastlane/imports.rb` alone or use `./lint`. [The mutations](InstallerKit/Fastlane/test/imports_test.rb) exercise this rule without loading the sources. The checker never evaluates a gemspec or installs Fastlane.

For [InstallerKit’s private gem](InstallerKit/Fastlane/stuff_signing.gemspec), use `require 'stuff_signing'` from outside the library. Only its own files may import helpers under `lib/`. The library cannot load its tests or checkout helpers. The checker resolves literal imports against all of `lib/` in the same graph as `require_relative`. It recognizes case variants that can load the same file on macOS.

Keep imports literal in the library and [Fastfile](../fastlane/Fastfile). Use `require` for the gem and external libraries, `require_relative` for local files. Alternate loaders such as `load`, `autoload` and Fastlane’s `import` are rejected there. The rules cover direct calls. They do not evaluate reflection, infer arbitrary Ruby load paths or inspect interpreter calls embedded in other languages.

## Swift layout

`./swiftformat` expands comma-separated enum cases and closure bodies passed to
`ObservableHostingView`. Put a single enum case on its own line as well. When
the model factory is a closure literal, write it as the first trailing closure
and label the view closure `content:`. A named factory stays inside parentheses.

CircleCI checks those additional conventions with Xcode's SwiftSyntax. Run
`python3 -m Tools.Architecture.swift_layout_lint` to check tracked Swift files or pass paths
to check individual files.

## Python and web lint

Rerun `./setup` after a tool-pin change.
Run `mise exec -- npm run lint` for Python, TypeScript, Astro, and CSS correctness checks.
Run `mise exec -- npm run test:lint` to verify the lint rules against invalid fixtures.
The checks cover repository Python and all three web projects. Type-aware ESLint also checks TypeScript tests.
Ruff targets the supported Python 3.9 command environment. Run `mise exec -- npm run format:python` to format Python files.
The shared lint command checks formatting without changing files. Keep formatting changes in separate commits.
CSS uses the standard Stylelint preset. The configuration preserves three Safari-prefixed properties without disabling the prefix rule.
The standard duplicate-property rule permits different CSS syntaxes, but rejects repeated declarations with different values in the same syntax.

### Python imports under Tools and Apple

`mise exec -- npm run lint:python` runs Ruff and the [import check](Architecture/python_imports.py).
The check covers Python sources and tests under `Tools/` and `Apple/`. It uses [the test runner’s Git inventory](repository.py), including nonignored local additions.
Stage intended removals and moves before running it. A tracked file missing from disk still belongs to the check.

- **Files.** Grimp must find every source under its own module name. Use directories for package names. A file like `Owner.Tests.py` can masquerade as `Owner/Tests/`. A new `__init__.py` can also hide directories without their own marker. Keep the enclosing checkout directories as namespace packages. Inside a regular package such as RegionKit’s `Tools`, give each Python subdirectory its own marker. A package can re-export a function from a private file, but that file must not import the package back.
- **Packages.** [Import Linter](../.importlinter) checks sibling dependencies at every depth. Two packages can depend on each other through entirely different files. For example, the shared launchers import InstallerKit examples. InstallerKit tests must use the examples directly. Resolve a cycle by moving the misplaced responsibility to its owner.
- **Apple products.** Shared `Tools` code cannot import `Apple`, including through a helper. Run a product command through its public interface when testing a shared caller. Within `Apple`, use the public [CreditKit attribution](../Apple/Shared/CreditKit/Tools/attribution/__init__.py) and [Where backup](../Apple/Apps/Where/Tools/backup/__init__.py) packages even in tests. Only each package may import its implementation. Call `./attribution`, `./Apple/Apps/Where/upgrade-backup`, `./Apple/Apps/Where/install` and `./icons` through their scripts. Their entry modules cannot be imported. Read [Where audiences](../Apple/Apps/Where/Tools/audiences.py) directly when another Where command needs those settings.
- **RegionKit.** [The command](../Apple/Apps/Where/RegionKit/Tools/command.py) dispatches to the bundle, installer, North American candidate builder and European converter. Only RegionKit tests may import the command. The installer uses the public [bundle](../Apple/Apps/Where/RegionKit/Tools/bundle/__init__.py). Only the candidate builder needs both that bundle and the North American converter. Use the public bundle even in tests.
- **RegionKit inputs.** The bundle and [GIS converters](../Apple/Apps/Where/RegionKit/Tools/gis/) can each use their own helpers, the release format and the polygon codec. The last two are independent. Only GIS and its tests may use conversion libraries. Only Europe’s optional fetch uses PyArrow. European conversion must work without the North American adapter or Canadian topology. Keep the GIS package initializer free of imports because Python runs it for both regions. Add new helpers to their owner and keep imports literal. The [direct import rules](Architecture/python_imports.py) reject unassigned modules and bare sibling names.
- **IPA reader.** Import `open_for_run` from [`Tools.InstallerKit.ipa`](InstallerKit/ipa/__init__.py). Only code in that package can import its implementation. It may import its own modules and the standard library. The checker includes external names in this pass so it rejects both `installer_catalog` and its checkout name.
- **Signing and download.** [Import rules](../.importlinter) keep setup, publication, catalog writes and their clients out of the archive worker, [project checker](InstallerKit/signing_project.py), [lane launcher](InstallerKit/signing_lane.py), [temporary signing state](InstallerKit/signing_state.py) and download command, including through helpers. The public signing command may invoke setup. The gem calls the project checker, so the checker cannot import the signing command, launcher or state owner. Download can read the trusted registration but cannot reach any signing tools.
- **Static sites.** [InstallerKit](InstallerKit/installer_update_site.py), [Flyover](Flyover/flyover_render.py) and [Station Type](SubwayMosaic/site.py) cannot import one another, including through helpers. [Pages staging](Pages/stage.py) and the three builders work from local inputs. The import rules exclude GitHub clients and publication commands, including the [Flyover fetch command](Flyover/flyover_pages.py).
- **Flyover previews.** The [preview command](Flyover/flyover_preview.py) and [viewer](Flyover/flyover_site.py) can open a capture without knowing which apps this checkout records. Keep the aggregate CLI, app registry, recording, export, publication and Apple tools out of their imports, including through helpers.
- **Offline assembly.** [The assembler](Pages/assembly.py) can import the [file helpers](Web/site_files.py). It cannot reach InstallerKit, Station Type, Flyover or the Astro launcher. Run `python3 -B -m unittest Tools.Pages.Tests.test_assembly` to check the combined tree without product sources. The [Pages group](Pages/Tests/test_stage.py) also builds all three products using the workflow’s command arguments and local fixtures.
- **Shared tests.** The pipeline and Flyover distribution suites must work without InstallerKit, including through test helpers.

These rules cover static imports under both roots, including imports inside functions. An attribute accessed through a package, a dynamic import or a file read can bypass them. Test system Python startup separately from the pinned interpreter’s standard-library check. Keep [fresh processes](InstallerKit/Tests/test_distribution_boundaries.py) for release recovery and the receipt handoff, and test the installed catalog separately.
The checker runs in a separate uv script environment. After changing its pins, run `mise exec -- uv lock --script Tools/Architecture/python_imports.py`, update the [development tool manifest](../.agents/development-tools.json) and regenerate credits with `./attribution`.
The [failure tests](Architecture/Tests/python_imports.py) run through `npm run test:lint` so the ordinary tool suite can still run offline.

## Astro development previews

Use [Station Type](../Web/SubwayMosaic/README.md#run-locally), [Flyover](../Web/Flyover/README.md#commands) or [InstallerKit](../Web/InstallerKit/README.md) commands for those sites. Use [the prototype command](#browser-prototypes) for experiments.
Keep the preview running while iterating. Share its current links in chat. Keep private addresses out of commits and PRs.

The [shared launcher](Web/astro_site.py) serves localhost and, when available, the machine's Tailscale IPv4 address on the same port.
It checks for an active connection using the macOS app or `tailscale` on PATH and matches the address to a local interface.
Both listeners belong to the same Astro process, so live reload works through either address and stopping the server closes both.
If Tailscale is absent or disconnected, keep working locally. Restart the preview after connecting or changing addresses.

Some in-app browsers require HTTPS. If [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) already has a dedicated private HTTPS port forwarding `/` to `http://127.0.0.1:<astro-port>`, the launcher allows this machine’s exact hostname.
Vite checks hostnames across ports, so the launcher skips this permission when the machine has an active public Funnel.
It prefers that link after checking the certificate, requested path and Astro process ID. Otherwise it checks the direct Tailscale IPv4 link.
Use a fixed Astro port. Stop Astro before changing Serve or Funnel and restart it afterward so Vite picks up the new settings.
The launcher only reads the Serve configuration. Stopping Astro leaves any existing forwarding in place, so reusing the local port for another service can expose that service to the tailnet.
Use the link printed by the launcher. A check from this computer cannot verify access from a second device.

Anyone allowed to reach the port can view the preview. The server adds no authentication.
Where supported, `--lan` also exposes it on **all IPv4 interfaces**. Use that flag only on a trusted network.
Automated browser suites keep their own loopback servers.

## Browser prototypes

`./web-prototype` manages one existing Astro project, usually beside its plan in `Plans/`.
Pass one explicit directory to each operation. Use `.` for the current project.
The [preview manager](Web/astro_project.py) shares server state with [Station Type’s workspace commands](../Web/SubwayMosaic/README.md#run-locally).
It reuses the root lockfile, installed dependencies, pinned Node, and `astro_site.py` launcher.
Install missing dependencies once with `mise exec -- npm ci`; the command does not install or scaffold them.
The project needs `astro.config.mjs` and a working route at `/`.
For another route or Astro `base`, pass `--path /demo/` to both `start` and `status`.
This selects the URL to verify/share; it does not change Astro configuration or persist a preference.
Astro's server metadata omits its configured base, so the command does not infer it.

```sh
./web-prototype start Plans/YYYY-MM-DD-topic/Prototype
./web-prototype status Plans/YYYY-MM-DD-topic/Prototype
./web-prototype logs Plans/YYYY-MM-DD-topic/Prototype
./web-prototype check Plans/YYYY-MM-DD-topic/Prototype
./web-prototype build Plans/YYYY-MM-DD-topic/Prototype
./web-prototype stop Plans/YYYY-MM-DD-topic/Prototype
```

Paths resolve from the caller's directory; absolute paths work across checkouts.
The command selects tools from its own checkout and uses the [shared preview defaults](#astro-development-previews).
New servers use port 4321 unless you pass `--port NUMBER`. An existing owned server is reused.
Stop and restart to change the port or switch LAN access on or off. Port conflicts fail without stopping another process.
Use `vite.server.strictPort: true` in the prototype config to also reject a startup port race.

Astro owns the daemon, `.astro/dev.json`, and `.astro/dev.log`.
The preview manager serializes starts and stops from both callers with `.astro/prototype-command.lock`.
Keep project paths stable while the server is running.
Before reusing or stopping a live PID, it checks the Astro executable, absolute project argument,
and working directory. It supports macOS and Linux; unusual manually launched commands are refused.
Inspection errors and malformed records remain errors. `status` is read-only, including stale records;
`logs` can read failure output after the server exits. `stop` is idempotent when nothing is running.

`start` waits for Astro's bounded startup and then checks HTTP readiness.
`status` checks HTTP again and reports currently reachable IPv4 interface URLs, ignoring cached
startup addresses. These checks bypass proxies and do not follow redirects.
Run status again before sharing a URL. Network probes check that the current Astro PID answered.
Restart previews launched before this check was added to enable network reporting.
A failed HTTP/LAN check leaves the server available for diagnosis through `logs` and `stop`.
`status` exits 1 when absent or unhealthy; check/build and native lifecycle failures preserve child status.

Keep `.astro/`, `dist/`, and Vite state ignored and local to the project.
Keep source inside Astro's watched import graph and restrict `vite.server.fs.allow` to the
prototype and required dependencies. The [planning guidance](../.agents/skills/planning/references/browser-prototypes.md)
owns experiment design, browser verification, and handoff evidence.

## Daily Flyover publication

The [export registry](../.github/flyover-apps.json) gives each app a stable ID, title and hosted test.
[Daily Flyover Atlases](../.github/workflows/flyover-daily.yml) uses the existing `INSTALLER_CIRCLECI_PROJECT`, `INSTALLER_CIRCLECI_PIPELINE` and `INSTALLER_CIRCLECI_TOKEN` settings. The worker runs unsigned.

| Stage | Responsibility |
| --- | --- |
| [Controller](Flyover/flyover_distribution.py) | Reserve the workflow’s main commit before requesting one Mac. Publish each valid result, request Pages once for any successes, then report missing or failed apps. |
| [Worker](Flyover/flyover_ci.py) | Prepare the workspace once. Record apps serially in fresh directories. Retry only a failed hosted command, up to three attempts per app. Hand off a ZIP only after validation. |
| [Transport](Flyover/flyover_bundle.py) | Check the app, clean commit, both default phone profiles and exactly the declared PNGs. Bound archive size and expansion. |
| [Releases](Flyover/flyover_releases.py) | Verify tags, upload receipts and GitHub asset digests. Order published captures by publication time, then release ID. |
| [Inputs](Flyover/flyover_pages.py) | Fetch the latest capture per registered app. Write [the selection](Flyover/flyover_selection.py) only after all downloads succeed. A null entry means the app has no published capture. |
| [Viewer](Flyover/flyover_render.py) | Build [one site offline](../Web/Flyover/README.md#build-one-published-viewer-offline) from a verified capture. Return the app, capture, viewer revision and checked file list. |
| [Pages](Pages/stage.py) | Build each selected viewer, the installer and Station Type separately. [Assemble](Pages/assembly.py) their checked files with the directory page and marker. Check local navigation and the combined 1 GB limit before [catalog verification and upload](InstallerKit/README.md#shared-hosting). |
| [Retention](Flyover/flyover_retention.py) | After successful deployment, protect the last week and each app’s deployed and newest captures. Leave all tags, drafts and unrelated releases alone. |

[CircleCI transport](circleci_pipeline.py) retries pipeline and workflow discovery on HTTP 404 within one polling deadline.
It closes discarded responses and reports other errors immediately, including missing jobs or artifacts.
The [capture instructions](../Apple/Shared/Flyover/README.md#daily-web-publication) cover scheduling, URLs and recovery.
[Pages recovery](InstallerKit/README.md#retry-a-pages-deployment) applies even when the installer hasn’t changed.

## Root commands and tools

This directory contains importable implementations and direct tests for the
repository's developer tooling. Keep the public command at
the repository root. A shell launcher like [`./lint`](../lint) selects the
checkout and forwards arguments to its [entry module](lint.py). The module
owns help, public arguments, defaults and orchestration. Put each check
with the tool that implements it so CI can run that check independently.

[`AGENTS.md`](AGENTS.md) owns the maintenance rules for these implementations
and their public wrappers. It covers failure propagation, transactional
replacement, simulator ownership, and validation at the command boundary.

The existing CircleCI artifact, JUnit, and snapshot-shard helpers remain Python
because they are already integrated and directly tested. `tla_check.py`
similarly owns TLA+ manifest validation, isolated translation, TLC argv, and
result reporting without requiring Java in its tests. [The test entry module](run_tests.py) chooses model, host and iOS checks.
[Apple tools](Apple/) own the schemes and builds. [Environments](Environments/) owns simulator and physical device selection. [Shared readers](Testing/)
interpret results and snapshot reports. Only the raw test output pipeline needs
a shell to preserve the status of every stage.
Use dedicated directories for `TEST_WORKDIR` and `PROFILE_WORKDIR` overrides. The commands make their diagnostics private to the current user.

[Profiling](Apple/profile.py) stops on a failed build or test. [Flakiness analysis](Apple/flaky.py) uses observed passes and failures, including individual repetitions for an isolated test. Each checkout has its own warm build directory under Xcode’s DerivedData. Only the current run contributes evidence. Missing observations produce a warning and a partial report. With no observations the command fails and leaves `FLAKY_TESTS.md` unchanged, even with `--no-update`.

[Where’s backup verifier](../Apple/Apps/Where/Tools/backup_decoder.py) sets
`TEST_CONFIRM_SHUTDOWN=1` for its single native test in a fresh private `TEST_WORKDIR`.
The runner writes `.test-writers-stopped` only after it confirms that its child processes
have stopped. Even a failed test can leave a workspace safe to remove. Without confirmation,
keep the private files for inspection. Check the actual test result separately.

The profiler and CI JUnit export use precise execution durations from `xcode_results.py`.
Parameterized tests retain one test identity and sum their argument and repetition durations.
These sums measure elapsed test work. Concurrent executions can overlap, so the sum is not the suite wall time.
The progress report counts completed test functions, including named tests and tests with expected issues.
Skipped functions and parameter arguments do not add separate completion counts.
`./flyover capture --app where --output <new-directory>` records the manifest and images without a web toolchain.
`./flyover export` adds a browsable viewer to a fresh recording. [Local commands](../Apple/Shared/Flyover/README.md#static-web-export) share the same registry and profile options.
[Flyover](Flyover/flyover_export.py) selects one registered method. Its [recording process](Flyover/record.py) calls the [Apple runner](Apple/xcode.py) directly, building just that snapshot bundle with normal renderer settings and reference recording disabled.
Neither local nor daily recording runs lint.
If the worker cannot confirm a recording process group has stopped, it keeps the staging directory, reports its path and stops before starting another app.
Normal tests ignore inherited export variables. The aggregate scheme still runs every snapshot bundle, including the hosted smoke case.
[Flyover](Flyover/flyover_png.py) accepts non-interlaced grayscale and RGB captures with optional alpha at 8 or 16 bits per channel.
The [shared PNG reader](png.py) checks dimensions, chunk checksums, scanline filters and the complete compressed stream.
Each image is limited to 128 MiB encoded and 512 MiB expanded.
Validation does not reconstruct colors or interpret ancillary metadata. Native captures remain unchanged.
`flyover_export.py` composes build metadata, hosted capture, artifact validation, and publication.
`flyover_publication.py` owns staging, destination checks, replacement, and recovery for one generated directory.
`flyover_manifest.py` validates artifact files and builds their allowlists.
The pure `flyover_schema.py`, `flyover_canvas.py`, and `flyover_images.py` validators check catalog references, geometry, and image coverage.
`flyover_schema_values.py` supplies their primitive checks.
`flyover_artifact_access.py` pins the validated root. [The shared reader](file_access.py) opens individual files beneath it without following replacement links. Where uses the same reader for unpacked backups.
`flyover_site.py` builds the viewer and runs Astro against an isolated copy.
Flyover, [Station Type](SubwayMosaic/site.py) and InstallerKit share the root npm workspace and [Astro launcher](Web/astro_site.py).

Flyover publication uses two directory renames, not an atomic exchange.
Before installation, a failure restores the previous atlas only if the destination is absent.
After installation, cleanup never removes the new atlas.
If recovery fails or another destination appears, the command retains the backup and reports its path with the original error.
SIGINT and SIGTERM return 130 and 143 after successful recovery. Recovery errors return 1 with diagnostics.
SIGKILL and power loss do not guarantee automatic recovery.

[`./simulator`](../simulator) prints one UDID and sends boot progress to stderr. The
[command](Environments/simulator.py) runs on system Python. It resolves one device per physical
checkout, model and iOS version. `--shared` only looks up an available device by exact name
on that runtime, which lets isolated workers skip ownership and creation. Add `--no-boot`
for lookup without booting.

Use `./simulator --list` to inspect [ownership](Environments/simulator_registry.py) before
`--delete`, `--recreate` or `--prune`. Preview orphan removal with `--prune --dry-run`.
Claims live under `~/Library/Application Support/Stuff/simulators`. A claim for a missing
device prevents a different device with the same name and runtime from being adopted.
If creating a device succeeds but saving the claim fails, inspect both IDs before retrying.
A single matching device can be recovered automatically only if no previous claim exists.

Commands using the same `TMPDIR` serialize ownership changes with one persistent file per
checkout. The lock covers changes through the last mutating child. It ends before boot
and gives no protection during a test run. Avoid cleanup while the checkout is in use.
[Process tests](Environments/Tests/test_simulator_command.py) use competing callers and a fake `xcrun`.

[Where installation](../Apple/Apps/Where/Guidance/installation.md) uses a fresh
[physical device list](Environments/device_selection.py) after building. Simulator claims
play no role in device selection.

### Where icons

[`./icons`](../icons) manages the app catalog, picker previews and manifest.
The [Where command](../Apple/Apps/Where/Tools/icons.py) supplies paths and, for removal only,
the names protected by [the same Tuist reader as install](../Apple/Apps/Where/Tools/audiences.py).
The [catalog](Icons/catalog.py) works independently of the app project. Run from the
checkout or use absolute image paths.

```sh
./icons --list
./icons --add art/ocean.png --name Ocean --dark art/ocean-dark.png --dry-run
./icons --refresh-previews --dry-run
./icons --remove ocean --dry-run
```

Each dry run validates the staged change. Omit `--dry-run` to install, then run `./xcode --no-open`.
Add and refresh use macOS `sips` to make 840 × 840 picker previews from 1024 × 1024 PNGs.
Refresh reads the light and dark appearances declared in each app set’s `Contents.json`.
If a declared image is missing, the previous previews stay in place. `--tinted` is for the app only.
Removal needs the pinned Tuist even for a preview. Select one ID, display name or app
asset name ignoring case. A match spanning two entries is ambiguous. Classic and every
configured primary are protected.

### File replacement and recovery

[`Tools.file_transaction.apply`](file_transaction.py) validates all replacements and removals
before moving the first destination. It keeps originals beside the targets until the last
change succeeds. Keep paths stable and run one writer at a time. A series of renames
does not give concurrent readers an atomic snapshot or recover from power loss.

| Command outcome | Next action |
| --- | --- |
| Validation failed or originals restored | Fix the cause and retry. |
| A restore failed | Inspect each reported destination and saved original. Restore before retrying. |
| Changes installed but cleanup failed | Keep the new set. Remove the reported leftovers without repeating the change. |
| An interrupt was deferred until installation finished | Keep the new set and regenerate the project after asset changes. |

### Workspace generation

[`./setup`](../setup) prepares a clone on Mac or Linux. [The setup script](Environments/setup.sh) owns machine tools, Git LFS, dependencies, agent installation and Git hooks. It stops on failure. Rerun it after correcting the issue. Mac setup finishes with `./xcode --no-open`.

[`./xcode`](../xcode) generates `StuffApps.xcworkspace` at the repository root.
Tuist already generates `Stuff.xcodeproj` there for the local Swift package.
The app project therefore lives under `Apps/`. The separate project under `Tests/`
owns the shared test host and the bundles that run inside it.
[Workspace generation](Apple/workspace.sh) needs full Xcode, trusted mise configuration and pinned Tuist. Each generation runs `tuist install` first because a missing checkout can leave the lockfile unchanged. This command does not install agent skills or write Git configuration.
`Tuist/Package.resolved` pins that graph. The root `Package.resolved` also includes
the host-only architecture tooling. Update the shared dependency pins together.

[InstallerKit](InstallerKit/README.md#signing-and-eligibility) checks the generated project and compares each profile with the requested target before export.
Use [`repository_root`](repository.py) in Python and [`Repository.root`](InstallerKit/Fastlane/checkout.rb) in Fastlane. Both locate the nearest `.git` directory or worktree file from the source file.
[`./signing`](../signing) uses the controller’s pinned Python even for help. Run `mise install python` in the trusted checkout first. The [Python command](InstallerKit/signing_command.py) parses the request once. Its [private launcher](InstallerKit/signing_lane.py) uses the controller’s frozen Fastlane bundle for local maintenance and read-only archives.
`./signing setup --app <id>` checks merged registrations, refreshes profiles, and enables the app's distribution variable.
Add `--pr <number>` to prepare a temporary PR checkout and request publication after setup.
Setup uses the conventional local API-key JSON path and prompts privately for a missing Match password.
Use `--dry-run` to check registration and PR eligibility without changing signing assets or GitHub state.
`Apple/Apps/Where/archive` is its Where-specific convenience wrapper.
CircleCI uses [the same Python pin](InstallerKit/signing-python.sh) for preparation. [Cleanup](InstallerKit/README.md#ci-cleanup-failures) must work with system Python alone.
The [local gemspec](InstallerKit/Fastlane/stuff_signing.gemspec) pins Fastlane. `Gemfile.lock` records the resolved bundle, isolated in ignored `vendor/bundle/`. Run `./setup` to install them.
[`InstallerKit/`](InstallerKit/README.md) owns shared app registration, publication, build stamping, and install-site generation.
Its private Python modules use qualified imports under `Tools.InstallerKit`.
Run their commands from the repository root with `python3 -m Tools.InstallerKit.<module>`.
The [private catalog package](InstallerKit/README.md#website-development) uses relative imports and runs in an isolated interpreter.
Run `python3 -B -m Tools.InstallerKit.catalog_project test` alongside the regular tool suite to exercise its installed form.
The [Astro project](../Web/InstallerKit/README.md) owns routes, components, and styles.
[Where's distribution guide](../Apple/Apps/Where/DISTRIBUTION.md) owns its signing setup and device validation.

## PR change counts

Run `./pr-change-counts` for a Markdown table of changed files, added and deleted lines, net lines (added minus deleted), and binary files. It compares the merge base of `origin/main` and `HEAD` with `HEAD` using committed trees. Use `./pr-change-counts --base <ref> --head <ref>` for a different base or head.

Rows sort by the sum of added and deleted lines, largest first. File count breaks ties. The total stays at the bottom.

**App code**, **Tests** and **Tooling** show indented rows when the category spans multiple groups and has more than 50 lines added and deleted combined. For example, 26 additions and 25 deletions qualify even though the net change is +1. Child rows use the same sort order. Only the parent counts contribute to the total.

App code and tests use the module name from the directory above `Sources`, `test`, `Tests` or `SnapshotTests` in the diff, so a deleted module still has a name. For a shipping host under `Apple/Apps/<Product>/App`, the product supplies the name. Where's host and its tests keep the **Where** label across the move. Siblings such as **WhereUI** keep their own names.

Sites under `Web/` use the same label for source and tests. Flyover and InstallerKit retain **Flyover Web** and **InstallerKit Site** across historical moves. The editor uses **SubwayMosaic**. Files without a module name, such as `Workspace.swift`, appear under **Other** within the category.

Tooling uses the group under `Tools/` (such as **CI** or **Reports**), the owning module for module-local tools, or the prototype name under `Prototypes/`. Standalone commands and scripts directly under `Tools/` use their names without file extensions. Dedicated directories such as `.circleci/` use the directory name.

Each file appears in one category. Snapshot references under `__Snapshots__/` have separate added, removed, and changed rows. Renames within snapshot directories count as changed. Moves into or out of those directories count as additions or removals. Other renames use the destination category. Binary files, including Git LFS snapshot references, contribute file counts only.

For files under the top-level `Plans/` directory, **Plan revision history** counts everything saved under `Plans/<plan>/review/versions/`, including copies, inventories and change notes. **Plans** counts the remaining plan material, including pages, illustrations and discussion. Snapshot references keep their existing categories.

**TLA+** groups `.tla` models (including embedded PlusCal) with the TLC `.cfg` files and `manifest.json` directly inside each `Specifications/Where/<Concern>/` directory. Model READMEs count as Markdown. Snapshots, plans and test fixtures keep their usual categories.

## Continuous integration

[CircleCI setup](../.circleci/config.yml) pins the revision before starting the [continued workflows](../.circleci/continue.yml). **Plan iOS** runs on a Mac for bottom PRs and main pushes. Both run all seven non-iOS checks and verify the original request. Only the iOS products and tests can narrow.

| Trigger | Validation |
| --- | --- |
| PR targeting `main` | **PR validation** tests the proposed merge. Only this result qualifies the PR for merge. |
| Push to `main` | **Selected main validation** tests the selected work. A full request runs as **Full main validation**. |
| [Daily schedule](#daily-where-audience-builds) | **Full main validation** runs unless that commit already has verified full coverage. |
| [Manual request](#manual-full-validation) | **Manual validation** runs everything at the requested commit. |
| [Upper PR](#stacked-pull-requests) | **Upper lint** runs guidance and lint. |

The case-insensitive `NO-CI` title marker suppresses both types of PR validation. It gives no passing result. Push a commit after removing it. Editing the title alone is insufficient. It has no effect on main, manual requests or the separate `installable` label.

| CircleCI job | What must pass |
| --- | --- |
| `lint-mac` | [Guidance links, Ruby imports, ShellCheck, SwiftFormat, SF Symbols, string catalogs and attribution](lint.py), plus [native ownership](#native-ownership) after installing Tuist packages. [The runner](CI/mac_lint.py) checks the verified revision and tracked files before installation and again before reporting success. |
| `lint-web` | Python, TypeScript and CSS lint on Linux. Only Upper lint skips the lint-rule tests. |
| `models` | Every TLA+ concern on Linux |
| `architecture` | Bumper configuration, rule tests and architecture lint |
| `test-tools` | Direct Swift imports, [Python tool groups](#testing), the [Fastlane suite](InstallerKit/README.md#validation), installed catalog tests, [RegionKit regeneration and GIS](../Apple/Apps/Where/RegionKit/README.md#testing), CircleCI helper tests and the snapshot plan |
| `test-macos` | CreditKit attribution, Where backup upgrades, Periscope macros, conditional Mr Review host tests and Catalyst build, and both unsigned installer preflights |
| `test-web` | [All workspaces and browser projects](#web-checks-on-circleci) |
| `build-ios-tests`, `test-ios` and `snapshot` | [The requested products and tests](#native-handoff-on-circleci). Swift layout and implicit dependency checks move to the planner if it omits the builder. |
| `verify-validation` | The [Linux verifier](CI/ios_handoff.py) compares the original setup request with the public job list, completed checks and native results for this exact attempt. |

Check the first checkout step for the configuration, source, tested commit and ordered parents. The unsigned preflights generate a separate project at the exact source revision (the PR head for PRs) and run both the deployed and proposed controllers against it. Validation receives no signing context. The [workflow tests](CI/Tests/test_ci_workflows.py) read the actual configuration as data and require the full check list, including the verifier.

If a job fails, inspect its output and artifacts. For a complete retry, start a **fresh pipeline** on the current inputs. A partial rerun can inherit work from a different attempt and fail verification.

[Timed CircleCI steps](CI/timeout.py) run under system Python. An expired step sends TERM to its process group and gives writers up to ten seconds to stop before killing survivors. A confirmed timeout returns 124. Even a successful command must leave its group empty. A worker that starts a separate session owns that session’s cleanup.

### Explain an iOS decision

Read `ios/explanation.txt` in **Plan iOS** for the decision and changed paths. When both graphs are available, the report traces each edit to its consumers and separates the products CI builds from the bundles it runs. A policy or missing proof can require full iOS before CI evaluates either project. The report then names that reason. The job uploads `ios/request.json` before it chooses workers.

To replay an analysis on a prepared Mac, use the `base` and `merge` SHAs in `ios/request.json`. For a PR these are the proposed merge’s first parent and the merge itself. The first parent must match the freshly cloned `origin/main`. GitHub’s PR base SHA can still name an earlier commit.

For a push, `base` is the **previous main tip** and `merge` is the **pushed commit**. A push can contain several commits. Comparing only the last one could miss an earlier edit to a test. The [range check](CI/main_validation.py) matches CircleCI’s push to one ordinary update in the latest 100 GitHub activities on main. The update must precede pipeline receipt by at most 60 seconds. A newer push can already be present. A missing, forced, ambiguous or disconnected range runs full iOS. If `base` is missing there is no range to replay.

```sh
mise exec -- python3 -B -m Tools.CI.ios plan --base "$base" --merge "$merge" --out /tmp/ios-request.json
```

This local prediction reads committed trees in temporary checkouts. It leaves `./test` defaults intact. CI checks the configuration and range, including the ordered parents and current refs on a PR. Selection can start while earlier tests are pending. An existing failure outside the selected work may go unnoticed until the next full run. A root command change or an unaccounted input requires full iOS. A stale checkout or missing results fail the attempt.

The [reader](Apple/ios_inputs.py) follows each revision’s Tuist and SwiftPM consumers separately. Editing a shared test helper can require every library compiled into `GroupedLibraryTests`. An isolated change to an expectation can run just that library’s suites from the same binary. A product without tests still needs to compile. Some plan and Station Type edits can leave all native inputs unchanged.

Declare runtime fixtures as [bundle resources](../.agents/references/targets.md). A test that navigates from `#filePath` can read a file owned by another app. The planner widens to full iOS for unreviewed source paths, even when the reader predates the edit. For snapshots, the audit follows the file path from the assertion through [the reader](../Apple/Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift) and [the resolver](../Apple/Shared/SnapshotKitTesting/Sources/SnapshotReferenceURL.swift) to the suite’s `__Snapshots__` directory. When changing a reviewed reader, check what it can reach on both trees before updating its digest in `ios_inputs.py`.

To suspend reductions, set `FULL_OVERRIDE = True` in [setup.py](../.circleci/setup.py) and validate the recovery PR in full. Update affected branches and start fresh pipelines before merging them. This policy assumes main blocks force pushes and deletion. Suspend reductions before changing those protections.

### Native handoff on CircleCI

The [scheduler](CI/ios_schedule.py) records the layout in `ios/schedule.json`. A focused build without images uses one Mac. For a focused request with images, it can use the three latest compatible full main reports from distinct revisions on the base’s first-parent history to [compare one Mac with six](../Plans/2026-12-23-repository-boundaries/08.6-ios-selection.md#which-workers-should-run). The planner checks up to six successful full pushes or daily runs from CircleCI Insights. Missing timing data cannot change test selection. Keep the cheaper run if it can finish within 15 minutes and two minutes of the fastest. With too few reports, multiple apps or work outside the measured range, keep six. Every layout runs the same requested tests.

Count six more Mac allocations on a bottom PR or a main push. The planner runs first. Five Macs run lint, architecture, tool, host and web checks. Even a proven empty iOS request still needs those checks. Daily and manual validation use Linux setup instead of the planning Mac.

For a Mac-only target in an app project, declare `destinations: [.mac]` directly after its name. The verifier can read that declaration on Linux. An app that also runs on iPhone or iPad, including one with Mac Catalyst, needs its usual iOS build action.

One builder generates the projects, checks Swift and builds the requested products once. It installs the locked npm dependencies when a build target needs the site fixtures and on every full build. This install skips lifecycle scripts so another workspace cannot stage undeclared data. A small run can finish on that Mac. A full run sends the products to one unit worker and four [snapshot workers](#snapshot-shard-policy). The [manifest](Apple/artifacts.py) identifies the checkout, workflow, Xcode, SDK, architecture, paths and schemes. The workers check the transferred files before listing or running tests.

Before handing off to other Macs, the builder checks that main, the PR head and the proposed merge still match the request. The final job checks again on every bottom PR, even when there was no iOS build. If any revision moved, start a fresh pipeline.

The [verifier](CI/ios_coverage.py) reconciles compiled cases, requested logical bundles, worker assignments and JUnit results. An empty image worker reports zero cases. Missing, duplicated, unexpected or entirely skipped groups fail validation. Inspect the worker’s test results and diagnostics, then the verifier log. The verifier publishes `ios-timings.json` separately for future scheduling.

### Web checks on CircleCI

The [web worker](CI/web_worker.py) installs Node, Python and uv through mise and runs `npm ci` once. Workspaces own optional `setup:browser` steps such as [Station Type’s rendering references](../Web/SubwayMosaic/README.md#rendering-snapshots). The worker checks and unit-tests all workspaces, runs the Flyover shell command tests and runs every declared browser suite.

To add a suite, give the npm workspace a `test:browser` script that runs `playwright test`. The worker discovers scripts with `npm query .workspace`. A workspace with `tests/browser/` or `playwright.config.ts` must supply that command. Chromium and WebKit are installed. Add any new engine to the installation step.

CI forbids focused tests and runs two workers per suite. Each project needs a pass in a fresh report. Failed cases, retries and missing results fail the job. Inspect the workspace’s JSON report and traces under the `web` artifact. The 30-minute budget includes checkout. Each command must finish and its process group must stop before the worker trusts its output.

On macOS with mise and Git LFS installed, run `python3 -m Tools.CI.web_worker` at the root to reproduce the job. It replaces `node_modules` with a clean install and prints the results directory. For a smaller check, run [Station Type](../Web/SubwayMosaic/README.md#check-the-editor) or [Flyover](../Web/Flyover/README.md#commands) directly. Each browser suite builds its own site and serves it on a free loopback port inside Playwright.

### Stacked pull requests

**Upper lint** runs the two basic lint jobs. [The stack checker](../.circleci/verify_stack.py) reads the open stack from GitHub and verifies each merge from main through this layer before checkout. Linux compares its checkout with the Mac’s record. A moved stack or an unavailable public response requires a fresh run.

Merge bottom-up. After promotion, require a fresh **PR validation**. Immediately before merging, check `gh pr view NUMBER --json baseRefName,headRefOid,potentialMergeCommit`, `gh api repos/kyleve/Stuff/git/ref/heads/main --jq .object.sha` and `gh api repos/kyleve/Stuff/git/commits/MERGE_SHA`. Confirm the PR now targets main. Match the PR number, event time, merge and ordered parents to the new pipeline and checkout log. An older success can still be visible on an unchanged head. If no fresh result arrives, push a new commit and wait for **PR validation**. Stop if an obsolete result satisfies the requirement.

### Manual full validation

Use an authenticated CircleCI CLI, `gh` and `jq`. The example selects the current branch on GitHub for both configuration and checkout. Check the remote tip before spending credits.

```sh
branch=$(git branch --show-current)
git ls-remote origin "refs/heads/$branch"
project=$(gh variable get INSTALLER_CIRCLECI_PROJECT)
definition=$(gh variable get INSTALLER_CIRCLECI_PIPELINE)
request=$(jq -n --arg branch "$branch" --arg id "$definition" '
  {definition_id: $id, config: {branch: $branch}, checkout: {branch: $branch},
   parameters: {manual_full_gate: "true"}}')
circleci api "api/v2/project/$project/pipeline/run" --data "$request"
```

Check the pipeline ID and the commit logged by **Manual validation**. If the request times out, look for the pipeline before trying again. A manual run cannot satisfy the PR requirement.

### Weekly CI cost audit

The **Weekly CI cost audit** runs Tuesday at 07:00 New York time. [CircleCI Insights](https://circleci.com/docs/api/v2/index.html#operation/getProjectWorkflowMetrics) can lag by a day. Run `python3 -m Tools.ci_cost` from the root with authenticated `gh` and `circleci` CLIs to preview the last five complete UTC weeks. Run `python3 -m Tools.Testing.tool_tests --group Reports` for offline checks.

[The collector](Reports/ci_cost.py) joins [CircleCI runs across triggers](https://circleci.com/docs/api/v3/#post-apiv3runssearch) to Insights by workflow ID using `INSTALLER_CIRCLECI_PROJECT`. One bottom PR check includes the planner, validation, retries and any historical setup or web workflows. Upper lint, extra comparison runs and PR events without workflow evidence stay separate. GitHub runtime stays separate. See [report definitions](../CI_COST.md#how-to-read-the-weekly-audit) for denominators and time to success.

#### Weekly procedure

1. Refresh `origin/main`. Check the published week, open audit PR, matching fix PRs and [Linear history](../BACKLOG.md#access) before writing. Reuse the current report branch when available. Follow the [PR workflow](../.agents/skills/github-workflow/SKILL.md) for both reports and fixes.
2. Review the preview, then run `python3 -m Tools.ci_cost --write`. If collection fails, keep the previous report and record the failure. Verify that only the marked block in `CI_COST.md` changed. Publish or update one report PR if needed. Lead with mean spend per PR check and active PR, volume, time to success, retries and GitHub runtime.
3. Link representative attempts for unexpected changes. Investigate reproducible faults on a separate branch with a failing regression and independent review. Link any fix from the report. A high charge alone needs no fix. Do not dispatch paid runs or merge either PR.

### Daily Where audience builds

CircleCI's native **Daily Where audience builds** trigger checks `main` at 06:00 UTC each day. The `build-and-test` pipeline pins both configuration and source to that commit. **Prepare workflow** runs on Linux.

- If the latest **Full main validation** check for that exact commit passed, [verify its CircleCI workflow and jobs](CI/ios_provider.py) before skipping validation. Setup prepares a full request first. Look in **Continue once with the pinned configuration** for the prior workflow ID that justified a skip. A full push and a prior daily run both count.
- Otherwise start **Full main validation**. A green selected run can use all six iOS workers and still omit tests. PRs, manual runs and audience builds never qualify. A newer failed or pending full run, missing evidence or a lookup timeout requires another full run. A failure can therefore retry the next day on unchanged main.
- This daily check covers the scheduled tip. It cannot certify intervening commits or detect a temporary failure that has already disappeared.

**Daily Where Audiences** runs independently in the same pipeline. Its result never determines test coverage.

Both schemes compile every scheduled day, even on an unchanged main. Each uses its own `m4pro.medium` worker with the pinned Xcode. Neither worker signs or publishes.

To inspect or change the schedule, open **Project Settings → Project Setup** for the CircleCI pipeline. CircleCI can offset the start by up to ten minutes. [CircleCI schedule triggers](https://circleci.com/docs/guides/orchestrate/schedule-triggers/)

## Worktree cleanup

`./worktree --cleanup` removes the current checkout's DerivedData and registered simulator.
It attempts both operations. If either operation fails, the command reports failure.
Add `--dry-run` to preview cache removal and the simulator command without changes.

`./worktree --prune-derived-data` removes caches for absent Codex worktrees of this repository.
It recognizes `$CODEX_HOME/worktrees`, `~/.codex/worktrees`, and the older `~/.codex-workspaces/worktrees` location.
It requires an available worktree root and preserves existing checkouts, even when their generated workspace is absent.
Add `--dry-run` to preview removal. Both modes accept `--derived-data-root PATH` for a custom cache location.
The default location is `~/Library/Developer/Xcode/DerivedData`.

`worktree_cleanup.py` reads each cache's `info.plist` and matches its absolute `WorkspacePath` to the checkout.
Root-level projects, workspaces, and workspaces embedded in root-level projects are supported.
Ownership paths with `..` components are rejected before normalization.
Cache names alone never establish ownership. Shared caches and caches without usable metadata remain untouched.
Before removal, the command checks the directory identity, metadata, and resolved checkout ownership again.
The orphan sweep also checks that the checkout is still absent.
It reports parse errors, skipped repository caches, and removal failures on stderr.

Before cleanup, stop builds for the affected checkouts.
Keep checkout and cache paths stable until cleanup finishes.
Validation and deletion are separate operations.
The command does not coordinate concurrent builds, checkout restoration, or path changes.

## Snapshot shard policy

Suite discovery reads each snapshot target's literal `.paths([...])` source array in `Tests/Project.swift`.
Tuist resolves the `//` prefix from the repository root when the array contains typed paths.
Arrays can span lines and include shared support files. Only `SnapshotTests/**`
paths define suite roots. Unsupported declarations fail before shard selection.

When a request includes images, the unit worker or serial builder lists the compiled cases in every selected snapshot bundle, even for an image-only run. The verifier compares this list with the source assignments and the actual results. A shared support file can introduce a suite outside the usual snapshot directories. Add new suites under the target’s `SnapshotTests/**` root so the source scan and compiled suite list agree.

`./snapshot-shards hydrate --assignment assignment.txt` fetches the tracked PNGs in
each assigned suite's `__Snapshots__` directory, including theme and trait
subdirectories. Probes without references need no download. Each selected
file must exist and contain hydrated content before the worker starts testing.
If a suite directory contains Git LFS pattern characters, the command reports
the fallback and pulls all snapshot references. Filenames inside the directory
can contain punctuation without affecting the filter.

`snapshot_shards.py` keeps weekly assignments stable. Its bounded greedy search
places intake first, then stops existing-suite moves at a 5% reduction in the
slowest worker. If single-suite moves cannot reach that target, it discards them.
It does not search swaps or claim a globally minimal number of moves.
Explicit shard-count changes retain full longest-processing-time balancing.
The balance command emits a JSON report on stdout and diagnostics on stderr;
only version and assignments are persisted. Legacy plans containing timing
metadata remain readable. No-op writes preserve their original bytes.
The [rebalance skill](../.agents/skills/rebalance-snapshot-shards/SKILL.md)
owns sample selection and publication.

## Agent guidance tools

Run `./setup` after cloning and after a Python pin change. Help, plain sync and `--git-add` only need Git and standard-library Python.
Checking, adding, installing and updating skills use [the checkout's locked PyYAML](Python/pyproject.toml).
Setup and the two CI jobs that need it run `mise exec -- python -EsB -m Tools.Python.prepare`.
This installs into `Tools/Python/.venv`, verifies the import and retries once if a damaged package needs reinstalling.
It leaves active environments and [InstallerKit's environment](InstallerKit/catalog_project.py) alone. CI skips external skills.

`./sync-agents --check` reads the prepared environment directly without writing, fetching, installing or staging files.
It rejects combinations with mutating options. Run ordinary `./sync-agents` to migrate legacy copies and create Claude skill links.

The checker reads tracked and untracked, nonignored repository files through Git.
It validates every repository `AGENTS.md` and `AGENTS.override.md` chain, including hidden directories.
At each directory, a nonempty override replaces the ordinary file for chain accounting. An empty override falls back to the ordinary file.
Each root instruction file has an 8 KiB limit. Each selected chain has a 28 KiB limit, including two newline bytes between files.
Each repo-owned skill entry point has a 12 KiB limit. These are UTF-8 byte counts; conditional references are not part of discovery-chain accounting.
User-level instructions and custom Codex loading settings are outside this repository check.

Skills need UTF-8 YAML frontmatter with a nonempty string name and description, a matching directory name and one canonical entry point.
Quote dates and avoid aliases, merge references and custom tags. Multiline descriptions work.
Names must be unique across owned skills and the external manifest. Installed external skills receive layout checks; absent installations are reported and allowed.
External skill contents have no repository entry-point budget and are not rewritten by the checker.

Local Markdown links and anchors are checked in instruction files, module `Guidance/` documents, and owned `.agents/` documentation.
Inline links, reference links, angle-wrapped destinations, titles, ATX/setext headings, and HTML anchors are supported.
Fenced examples, inline code, and HTML comments do not produce links. Network destinations are not fetched.
Markdown under skill `assets/` is template input and is excluded from link parsing; links to those assets must still resolve.
Markdown links are checked from both canonical and Claude skill paths, even when the local symlinks are absent.
This is a targeted Markdown check, not a renderer or a model activation evaluation.

Legacy generated instructions, skill copies, and incorrect skill links fail validation. Missing skill links are reported and allowed on clean checkouts.
The checker counts canonical instructions and skill names once. Preserved local Claude instructions produce a warning about native discovery.
User settings, the Claude version, and instructions outside the checkout are not inspected.

[Claude migration](Agents/compatibility.py) moves marked generated instructions and matching skill copies through [the shared transaction](file_transaction.py).
Its preflight runs before external installation changes canonical content. Unknown entries, differing copies, and linked parents stop migration without deletion.
Approved copy migrations commit before installation, so later fetch failures remain retryable. Successful migrations remain applied after such failures.
The new `.claude/skills/` directory contains relative symlinks to `.agents/skills/<name>/`, with no copied skill contents.
Recognized links for removed skills are removed on the next sync. Hand-written instruction files and instruction symlinks are preserved.
Use stable checkout paths during sync. The command does not coordinate concurrent edits.
The [maintenance procedure](../.agents/references/agent-maintenance.md) owns Claude version and discovery requirements.

`./sync-agents --install` fetches missing or invalid external skills at their manifest revisions.
An optional `exclude` array removes relative packaging paths from the staged copy.
It cannot remove the root `SKILL.md` or traverse outside the selected skill directory.
The installed package must contain exactly one root entry point with the manifest name.
Excluded paths are never traversed or copied. Symlinks elsewhere in the package are rejected.

Add, install, and update use the same validation and transactional replacement.
A failed fetch, copy, validation, or replacement preserves the previous skill.
The skill, its pin and any necessary ignore change commit together. A manifest cannot claim tracked skill files.
An add cannot replace an existing repo-owned skill.
A second failed fetch leaves the first installation usable. Retry `--install` for missing or damaged pins, or `--update` for a refresh.
Both repair invalid layouts even at the same revision. Inspect any reported backups before retrying. Discovery and migration skip recovery files.

Use `--git-add` on the same invocation to stage its manifest and ignore changes. If Git fails, stage the reported paths yourself.
A later pre-commit sync leaves earlier edits unstaged.

## Testing

Plain `./test` runs every [model](../Specifications/Where/README.md), all host checks, iOS units and snapshots. The first model run downloads about 350 MB. For one model without a simulator, run `./tla-check -- LaunchLifecycle`. Run [lint](#lint) separately.

| Request | Coverage |
| --- | --- |
| `./test --everything` | All host checks, units and images |
| `./test --all` | All host checks and units |
| `./test --snapshots` | Images and required build inputs |
| `./test PeriscopeMacrosTests WhereCoreTests` | The Mac macro suite and one iOS bundle |
| `./test --only WhereCoreTests/BackupServiceTests` | Just the requested suite |

A broad scope replaces earlier names. A subsequent name starts a focused selection. Identifiers from `--only` and one nonempty `--only-file` always run alongside the retained names. With a file, all iOS tests must fit one scheme. Naming a bundle includes every test in it. Explicit scopes and artifact commands leave models to `./tla-check`.

Run the host checks independently from the checkout root with the pinned tools.

```bash
bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh
mise exec -- npm run test:unit --workspace stuff-flyover-site
python3 -B -m Tools.Testing.run_unittests Apple/Shared/CreditKit/Tools/Tests/Host
python3 -B -m Tools.Testing.run_unittests Apple/Apps/Where/Tools/Tests/Host
python3 -B -m Tools.Apple.macros
```

[Mr Review’s host command](Apple/mr_review.py) checks for `Apple/Apps/MrReview/API/Package.swift` on both broad local runs and the [Mac job](../.circleci/continue.yml). When the package exists, both run `Apple/Apps/MrReview/Tools/host_tests.py`. A missing runner or a failing test fails the check. An explicit `./test MrReviewHostTests` also fails when the package is absent. CI builds Mac Catalyst independently once the app has Swift sources.

The [web worker](CI/web_worker.py) runs the viewer units with all workspaces. The Mac job requests attribution, backups and macros separately. Use `--skip-host-tests` when another invocation owns these checks.

Full units share a host across grouped library modules. Named bundles and `--only ModuleTests/Suite/test()` keep their logical names. The same identifiers work with `--test-artifacts` from a full build. Suite ownership in the build manifest lets the JUnit exporter and failure reports recover the original module.

Start with `./setup`. For just the general suite on a CI checkout, provide Git LFS and the pinned Python, uv and Node tools. Run `mise exec -- python -EsB -m Tools.Python.prepare` and `mise exec -- npm ci`. The suite works with `MISE_DISABLE_TOOLS=ruby`. If mise is inactive, prefix the commands with `mise exec --`.

```bash
Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests
Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --group CI --group Flyover
```

The [general runner](Testing/tool_tests.py) discovers `test_*.py` in `Tools/Tests` (Shared), each `Tools/<group>/Tests` and product commands under `Apple/**/Tools/Tests/Commands`. Repeat `--group` to combine groups. Use `--list` to see the cases and their files. Run one case by qualified name with `-m unittest`. Agents and workflow tests need the prepared YAML dependency. A focused run like `python3 -B -m Tools.Testing.tool_tests --group Reports` needs only system Python. [Command help](Tests/test_public_commands.py) runs `./xcstrings` through Swift on Mac and reports that case as skipped on Linux.

The [catalog project and Fastlane](InstallerKit/README.md#validation) have separate commands. The Fastlane suite runs [Minitest](InstallerKit/Fastlane/run_tests.rb) outside Bundler. Only lane subprocesses use the locked bundle. On Mac `./setup` installs it. In CI run `BUNDLE_PATH=vendor/bundle BUNDLE_FROZEN=true mise exec -- bundle install` first.

```bash
python3 -B -m Tools.InstallerKit.catalog_project test
python3 -B -m Tools.InstallerKit.fastlane_tests
```

Run [RegionKit’s ordinary command tests](../Apple/Apps/Where/RegionKit/Tools/Tests/Commands/) with `--group RegionKit`. The [full offline comparison and isolated GIS suite](../Apple/Apps/Where/RegionKit/README.md#testing) run separately in the same CI job.

Keep portable tests independent of Xcode and Java/TLC. The runner prints the name and reason for each Mac-only skip on Linux, including SwiftSyntax, PlistBuddy and Swift command help. A whole group of skips fails.
Keep tests offline and independent of the developer’s personal state. Create the smallest useful input in the test’s temporary directory.
Keep helpers shared by suites in one group under `Tools/<group>/Tests/Support/`.
For example, the model inventory and capture tests share the [model fixture builder](TLA/Tests/Support/model_fixture.py).
The [discovery rules](repository.py) also apply inside `Support/`, so reserve `test_*.py` for tests.
Keep cross-group test services independent of the products that use them. For example, the [CircleCI fake](Testing/circleci_distribution_fixtures.py) accepts a workflow, job and artifact from each suite. [Installer archive helpers](InstallerKit/Tests/Support/archive.py) stay with the installer tests.

The [two fixture launchers](Tests/Fixtures/) preserve the commands used by [npm](../Web/InstallerKit/package.json) and [the native build](../Tests/Project.swift). From Python, import [InstallerKit’s examples](InstallerKit/Examples/) directly. Importing a launcher back into InstallerKit would make the two packages depend on each other.

The install site's image tests run on the pinned iOS simulator:

```bash
./test ToolsSnapshotTests --review
```

Local and CircleCI builds run [the fixture generator](InstallerKit/Examples/installer_update_site_snapshots.py) against the production Astro build every time. The bundle loads those pages in offline
`WKWebView` instances through `SnapshotKitTesting.assertHTMLSnapshots`.
The generator inlines the emitted CSS and artwork for offline capture.
References cover the main-build homepage, app PR pages, release details, unavailable commit history,
retired channels, an empty catalog, and missing artwork and metadata on iPhone and iPad in both appearances.
They use the existing LFS references, snapshot scheme, and CI shard discovery.

[`ADVERSARIAL_TEST_PLAN.md`](ADVERSARIAL_TEST_PLAN.md) records the public
behavior contracts, portability matrix, destructive-operation boundaries, and
mutation review used to accept changes to these tools.
