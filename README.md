# Stuff

Random apps and stuff.

[Mr Review](Apple/Apps/MrReview/README.md) opens this checkout’s plans in a native iOS and Mac Catalyst reader.

## Requirements

- Xcode 27.2 (major.minor version pinned in `.xcode-version`; a full Xcode.app, not the Command Line Tools)
- iOS 27.2 Simulator runtime for development and tests
- iOS 27.1+

## Getting started

Install and select full Xcode first. Then run bootstrap.

```bash
./ide --bootstrap
```

Bootstrap installs Homebrew and mise if they are missing.
Homebrew installs missing Git LFS, GitHub CLI, CircleCI CLI, `cloc`, and Linear CLI (`schpet/tap/linear`).
Mise installs the tools pinned in [`.mise.toml`](.mise.toml).
Bootstrap also installs locked Ruby and site dependencies, fetches Git LFS files, syncs agent skills, and generates the Xcode workspace.

If the Homebrew installer prompts you, follow its instructions to finish installation and configure your shell.
GitHub, CircleCI, and Linear CLI authentication is separate.
Add `--install` to fetch Tuist package dependencies.
For on-device signing, pass `--team-id` with your Apple Developer Team ID.

When bootstrap installs `mise`, it also adds `mise activate` to your shell rc (zsh/bash).
Then `mise` and the pinned tools are on `PATH` in new terminals.
Restart your shell (or `source ~/.zshrc`) afterwards.
On other shells, add activation manually per the [mise docs](https://mise.jdx.dev/getting-started.html).

When `mise` is already installed, regenerate:

```bash
# Generate the Xcode workspace (also sets Git hooks and runs sync-agents --install)
./ide

# Or install Tuist package dependencies first, then generate
./ide -i
```

If `mise` is not found, `./ide` without `--bootstrap` fails fast and points you at `./ide --bootstrap`.
If you manage `mise` yourself, run `brew install mise` (or the [official installer](https://mise.jdx.dev)).
Then run `mise install`.

Run tests with `./test` (or open the generated workspace in Xcode).
With no arguments, `./test` runs only the bundles your changes affect.
It uses the simulator this checkout owns.
`./simulator` creates that device on its first run and boots it on every run.
It streams progress while tests run:

```bash
./test                  # just what your change affects
./test WhereCoreTests   # one bundle
./test PeriscopeMacrosTests # the host-side macro suite, without a simulator
./test MrReviewHostTests # the standalone packages, renderer and service
./test --all            # the whole unit suite
./test --snapshots      # the image-snapshot suite
./test --everything     # unit, snapshot, and host suites
```

See `./test --help` for the rest, including `--timings` and `--review` for reading a snapshot run.

GitHub Actions runs the affected tool groups and the macOS host checks.
CircleCI runs iOS tests and assigns the affected websites to one Mac when needed.
GitHub's required **Web Checks & Tests** job [verifies the CircleCI results](Tools/README.md#web-checks-on-circleci), including an empty assignment.
Local runs keep their default host checks.
[Mr Review-only changes](Tools/README.md#mr-review-changes) use focused iOS schemes and one CircleCI Mac. Preview local coverage with `./test --dry-run`.

For [full validation of a stacked branch](Tools/README.md#manual-full-validation), start CircleCI with `manual_full_gate=true` first.
Within an hour, dispatch GitHub's **CI** workflow on the same commit and supply the CircleCI pipeline ID.

CircleCI also compiles the `Where Beta` and `Where App Store` schemes on two
build-only shards. These shards do not run tests or start a simulator.

Each checkout gets a device of its own (a second clone, a worktree, and so on).
Two runs on one machine never fight over booting, installing to, or erasing the same simulator.
`./simulator --list` shows devices with their owning checkouts.
`./simulator --prune` (`--dry-run` to preview) cleans up after a checkout you deleted.
See `./simulator --help`.

Codex-managed worktrees use the checked-in local environment at `.codex/environments/environment.toml`.
Setup fetches `origin/main` and warns without changing the checkout when its `HEAD` does not contain the latest main.
The **Update to latest main** toolbar action safely fast-forwards a checkout directly behind main.
It refuses divergent feature history.
On macOS the environment also runs `./ide --bootstrap --no-open`.
That hydrates the checkout's Git LFS snapshot references before generating the project.
It offers affected tests and format lint actions.
On cleanup, `./worktree --cleanup` removes that checkout's DerivedData and registered simulator.
Xcode's `info.plist` identifies cache ownership. Shared caches and directories without ownership metadata remain untouched.
For caches from deleted worktrees, first run `./worktree --prune-derived-data --dry-run`.
Run `./worktree --prune-derived-data` to remove the identified caches.
Both cleanup modes accept `--derived-data-root PATH` for a custom Xcode cache location.
`.worktreeinclude` copies the gitignored `.mise.local.toml` signing override from the source checkout into each new managed worktree.

Where's production architecture is checked with Bumper Bowling through the root Swift package:

```bash
./test --architecture-only
```

Normal `./test` invocations also run these architecture checks before other tests.
The executable configuration is in [`BumperBowling.swift`](BumperBowling.swift).
The enforced invariants and repair guidance are cataloged in [`.bumper/RULES.md`](.bumper/RULES.md).

To see where build and test time goes, run `./profile`.
It prints setup/build/test walls, the slowest build phases and tests, slow type-check sites, and per-phase snapshot capture costs.
The default reuses unit-build products for the snapshot build.
`--ci-shape` instead gives each scheme cold DerivedData like its independent CI job.
It only reports.
It never fails on slow numbers.
See `./profile --help` for the remaining scope, destination, and threshold flags.

Full CI assigns snapshot suites to isolated workers.
Each worker runs its assigned suites serially on one simulator.
Multiple snapshot simulators on one Mac contend for the same render server.
Do not run snapshots concurrently locally.

To hunt down flaky tests, run `./flaky`.
It runs the whole suite several times.
Then it tight-loops (in isolation) any test that ever failed.
It records the tests that both pass and fail (with flake counts) in [`FLAKY_TESTS.md`](FLAKY_TESTS.md).
Like `./profile`, it is report-only.
See `./flaky --help` for flags (`--suite-runs`, `--iterations`, `--device`/`--os`, `--no-update`, `--top`).

To download every artifact from a CircleCI job, pass its UUID or details URL to `./circleci-artifacts`.
It uses the authenticated CircleCI CLI and stores downloads under `.build/circleci-artifacts/` by default.
See `./circleci-artifacts --help` to choose another destination or open it in Finder after downloading.

Use `./snapshot-shards check` to validate the deterministic snapshot assignment.
Use `./snapshot-shards balance --junit PATH` to propose a new assignment from downloaded timing artifacts.
Pass several `--junit PATH` arguments to use median durations from several pipelines.
Balancing preserves existing assignments, places intake on the lightest shards,
and stops moving suites once the slowest-worker estimate improves by 5%.
If strictly improving single-suite moves cannot reach that target, only intake placements remain.
Stdout is a JSON report with measured before/after totals, moved suites, and a full-rebalance comparison.
Save it outside version control and include the evidence in the PR.
`--write` writes only assignments and leaves the plan untouched when no rebalance qualifies.
Use `./snapshot-shards balance --shards COUNT --junit PATH --write` to change the shard count.
Set the snapshot job `parallelism` to the planned count plus one intake worker.
The intake worker stops after checkout when it has no new suites.
New suites run on the intake worker until rebalancing adds them to the plan.
CI rejects a worker-count mismatch.
CI also rejects a snapshot worker that does not execute exactly its assigned suites.

Use the [`rebalance-snapshot-shards`](.agents/skills/rebalance-snapshot-shards/SKILL.md) skill for periodic maintenance.
It selects successful CI samples, compares estimated shard loads, validates coverage, and opens a PR when a rebalance is warranted.

The `./ide` script sets `core.hooksPath` to `.githooks`.
The pre-commit hook formats staged Swift with SwiftFormat and runs `./sync-agents --git-add`.
Generated Claude files stay in sync with `AGENTS.md`.

## Signing for on-device builds

The checked-in project has **no** development team.
Building to a simulator works for everyone.
Nothing machine-specific lands in Git.
To build to a physical device, supply your Apple Developer Team ID.

When `TUIST_DEVELOPMENT_TEAM` is set, [ProjectSettings.swift](Tuist/ProjectDescriptionHelpers/ProjectSettings.swift)
applies it as `DEVELOPMENT_TEAM` to the app and test projects.
The value lives in `.mise.local.toml`, a local, **gitignored** mise config.
`mise exec -- tuist generate` (i.e. `./ide`) picks it up automatically.
Your team survives every regeneration.
When no team is set (CI, fresh clones), no `DEVELOPMENT_TEAM` is written.
Xcode behaves as before.

Set it once:

```bash
# Writes TUIST_DEVELOPMENT_TEAM to .mise.local.toml, then regenerates
./ide --team-id ABCDE12345
```

Find your Team ID in Xcode › Settings › Accounts (the "Team ID" column) or at [developer.apple.com/account](https://developer.apple.com/account) under Membership details.
You can also edit `.mise.local.toml` by hand:

```toml
[env]
TUIST_DEVELOPMENT_TEAM = "ABCDE12345"
```

## Remote installs through GitHub

The [Where Dev distribution workflow](Apple/Apps/Where/DISTRIBUTION.md) maintains hosted install pages for `main` and PRs labeled `installable`.
It archives optimized Where Development with ad hoc signing. GitHub Releases hosts the IPAs; Pages hosts installation and update metadata.
Register the phones, configure signing secrets and GitHub Pages, then enable the workflow as described in the guide.
For a local archive, use `./Apple/Apps/Where/archive --help`.

## Project structure

```
Package.swift       Local Swift package (LifecycleKit, WhereCore, WhereUI, TestHostSupport, …)
BumperBowling.swift Executable Where architecture policy
.bumper/            Repo-owned Bumper shapes, rules, tests, and catalog
Workspace.swift     Root Xcode workspace and aggregate test schemes
Apps/Project.swift  Apps, extensions, and tests hosted by those apps
Tests/Project.swift StuffTestHost and the library and snapshot tests it hosts
Tuist/Package.swift Native integration and framework settings for package targets
Tuist.swift         Tuist configuration
.mise.toml          Pins the Tuist, SwiftFormat, and Ruby versions
.mise.local.toml    Local mise overrides, gitignored (e.g. TUIST_DEVELOPMENT_TEAM)
.swiftformat        SwiftFormat rules
.codex/             Codex managed-worktree setup, cleanup, and actions
.worktreeinclude    Ignored local files copied into Codex-managed worktrees
ide                 Dev script – bootstrap (mise + tools), hooks, sync-agents, tuist generate
swiftformat         Run SwiftFormat via mise (default: format `.`)
sync-agents         Link Claude skills to .agents/skills/; remove legacy instruction copies
simulator           Resolve/create this checkout's simulator, boot it, print its UDID
worktree            Check or update against origin/main; remove owned worktree caches
profile             Report build/test hot spots (see `./profile --help`)
prototype           Run, inspect, check, and build plan-local Astro prototypes
flyover             Export, preview, and develop Where's native Flyover QA atlas with Astro
flaky               Detect flaky tests, update FLAKY_TESTS.md (see `./flaky --help`)
circleci-artifacts   Download every artifact for a CircleCI job
snapshot-shards      Validate and rebalance snapshot suite assignments
FLAKY_TESTS.md      Flaky tests and their flake counts (generated by `./flaky`)
BACKLOG.md          Linear STU backlog contract, intake, evidence, and agent access
MODULE_AUDIT.md     Dated module inventory and themes — derived, carries no TODOs
.githooks/          Git hooks (pre-commit)
Tools/setup-linux.sh Linux cloud bootstrap, called by the Codex environment
.agents/            Agent skills — repo-owned plus the external manifest
AGENTS.md           Repository shape for AI agents
Apple/Shared/       Shared Apple libraries, their tests and developer apps
Apple/Apps/Where/   Where, its extensions, product libraries, tests and commands
Specifications/Where/  TLA+ models and expected outcomes by concern
Web/                Flyover, InstallerKit and Subway Mosaic workspaces
Tools/              Command implementations and tests grouped by responsibility
```

## Work with agents

See [agent guidance](.agents/README.md) for ownership, maintenance, and official references.

## Acknowledgements

The Where module bundles offline region polygons under [`Apple/Apps/Where/RegionKit/Sources/Resources/Regions/`](Apple/Apps/Where/RegionKit/Sources/Resources/Regions).
Where tracks US regions with public-domain Census TIGER/Line boundaries and draws them with Census cartographic boundaries. For Canada it uses Statistics Canada’s 2026 digital and cartographic province and territory boundaries. Contains information licensed under the Open Government Licence – Canada. European boundaries are © OpenStreetMap contributors via Overture Maps Foundation. The [adapted European database and downloads](Apple/Apps/Where/RegionKit/Tools/source/europe/README.md) are licensed under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). [Census TIGER/Line](https://www2.census.gov/geo/tiger/TIGER2026/STATE/), [Census cartographic boundaries](https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_state_500k.zip), [Statistics Canada digital](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Digital_boundary_files/MapServer/0), [Statistics Canada cartographic](https://geo.statcan.gc.ca/geo_wa/rest/services/2026/Cartographic_boundary_files/MapServer/0), [Canadian licence](https://open.canada.ca/en/open-government-licence-canada), [RegionKit sources and updater](Apple/Apps/Where/RegionKit/README.md#regenerating)

## License

Apache 2.0 – see [LICENSE](LICENSE).
