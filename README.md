# Stuff

Random apps and stuff.

## Requirements

- Xcode 27.2 (major.minor version pinned in `.xcode-version`; a full Xcode.app, not the Command Line Tools)
- iOS 27.2 Simulator runtime for development and tests
- iOS 27.1+

## Getting started

Run `./setup` once in each clone or worktree, including before starting an agent session.
On Mac, install and select full Xcode first.

```bash
./setup
```

Setup installs mise, the [pinned tools](.mise.toml), Git LFS, site dependencies, the [Python tools](Tools/README.md#agent-guidance-tools) and agent skills. It enables the Git hooks after installation.
Mac setup also installs missing Homebrew tools (Git LFS, GitHub CLI, CircleCI CLI, `cloc` and Linear CLI),
hydrates LFS files, installs the locked Fastlane bundle and generates the workspace without opening Xcode.
See [Linux support](.agents/references/environments.md#linux-cloud-instructions) for the smaller Linux environment.

Follow any Homebrew prompts. Authenticate GitHub, CircleCI and Linear separately.
When Mac setup installs mise it adds activation to your zsh or bash configuration. Start a new terminal to pick it up.
For other shells see the [mise guide](https://mise.jdx.dev/getting-started.html).

If a step fails, correct the reported problem and rerun `./setup`. Rerun it after tool or dependency changes too.
For workspace changes alone use the Mac command.

```bash
./xcode             # Check Tuist packages, generate and open the workspace
./xcode --no-open   # Generate without opening Xcode
```

Migrating from `./ide`? Replace `--bootstrap`, `--setup`, `--install` and `-i` with `./setup`.
Use `./xcode` for generation and [team selection](#signing-for-on-device-builds).

Run `./test` for all models, host checks, iOS units and image tests. The first iOS run creates a simulator for this checkout. Named bundles and `--only` requests run just the tests you name. Snapshots still need their build inputs, including the installer’s HTML fixtures.

```bash
./lint                     # all checkout checks, including architecture
./test WhereCoreTests      # one bundle
./test PeriscopeMacrosTests # host macros without a simulator
./test --all               # host checks and iOS units
./test --snapshots         # image tests
./test --everything        # host checks, iOS units and images
```

See `./test --help` for the rest, including `--timings` and `--review` for reading a snapshot run.

[CircleCI](Tools/README.md#continuous-integration) selects iOS work on PRs targeting `main` and on pushes to `main`.
[Plan iOS](Tools/README.md#explain-an-ios-decision) compares the proposed merge with its target or the pushed commit with the previous main tip. Uncertain changes run full iOS. All other checks still run.
Upper stacked PRs get guidance and lint. Use [manual validation](Tools/README.md#manual-full-validation) to test a stack tip early.
Merge bottom-up and confirm a fresh **PR validation** on the proposed merge after each promotion.

The [daily check](Tools/README.md#daily-where-audience-builds) runs the full suite unless that exact main commit already passed full validation on a push or a previous daily run.
Two additional workers compile `Where Beta` and `Where App Store` every day without starting a simulator.

Each checkout gets a device of its own (a second clone, a worktree, and so on).
Two runs on one machine never fight over booting, installing to, or erasing the same simulator.
`./simulator --list` shows devices with their owning checkouts.
`./simulator --prune` (`--dry-run` to preview) cleans up after a checkout you deleted.
See `./simulator --help`.

Codex-managed worktrees use the checked-in local environment at `.codex/environments/environment.toml`.
Setup fetches `origin/main` and warns without changing the checkout when its `HEAD` does not contain the latest main.
The **Update to latest main** toolbar action safely fast-forwards a checkout directly behind main.
It refuses divergent feature history.
Both platforms run `./setup`. On Mac this hydrates Git LFS snapshot references before generation.
It offers a full native and model test run and a formatting check.
On cleanup, `./worktree --cleanup` removes that checkout's DerivedData and registered simulator.
Xcode's `info.plist` identifies cache ownership. Shared caches and directories without ownership metadata remain untouched.
For caches from deleted worktrees, first run `./worktree --prune-derived-data --dry-run`.
Run `./worktree --prune-derived-data` to remove the identified caches.
Both cleanup modes accept `--derived-data-root PATH` for a custom Xcode cache location.
`.worktreeinclude` copies the gitignored `.mise.local.toml` signing override from the source checkout into each new managed worktree.

Run `./lint architecture` for Bumper Bowling and direct Swift imports. Tests and Flyover recording leave these checks to lint.
The executable configuration is in [`BumperBowling.swift`](BumperBowling.swift).
The enforced invariants and repair guidance are cataloged in [`.bumper/RULES.md`](.bumper/RULES.md).

To see where build and test time goes, run `./profile`.
It prints setup/build/test walls, the slowest build phases and tests, slow type-check sites, and per-phase snapshot capture costs.
The default reuses unit-build products for the snapshot build.
`--ci-shape` gives the two schemes separate DerivedData for comparing cold builds. Full CI builds both schemes together.
A slow test appears in the report. A failed build or test stops the command and identifies the failing leg.
See `./profile --help` for the remaining scope, destination, and threshold flags.

CI can run selected snapshots on the builder or divide them between isolated workers.
Each worker runs its assigned suites serially on one simulator.
Multiple snapshot simulators on one Mac contend for the same render server.
Do not run snapshots concurrently locally.

To hunt down flaky tests, run `./flaky`.
It runs the whole suite several times.
Then it tight-loops (in isolation) any test that ever failed.
It records the tests that both pass and fail (with flake counts) in [`FLAKY_TESTS.md`](FLAKY_TESTS.md).
A failing test is useful evidence. Missing observations result in a warning and a partial report.
If the build fails or no passes or failures can be read, the command fails and keeps the last report.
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
Set the snapshot worker count in [the continued workflow](.circleci/continue.yml) to the planned count plus one intake worker.
An empty worker verifies the restored build and reports its empty assignment without launching tests.
New suites run on the intake worker until rebalancing adds them to the plan.
CI rejects a worker-count mismatch.
CI also rejects a snapshot worker that does not execute exactly its assigned suites.

Use the [`rebalance-snapshot-shards`](.agents/skills/rebalance-snapshot-shards/SKILL.md) skill for periodic maintenance.
It selects successful CI samples, compares estimated shard loads, validates coverage, and opens a PR when a rebalance is warranted.

The `./setup` script sets `core.hooksPath` to `.githooks`.
The pre-commit hook formats staged Swift with SwiftFormat and runs `./sync-agents --git-add`.
Claude skill links point at the canonical installed skills. The hook only stages metadata changed by its own sync.

## Signing for on-device builds

The checked-in project has **no** development team.
Building to a simulator works for everyone.
Nothing machine-specific lands in Git.
To build to a physical device, supply your Apple Developer Team ID.

When `TUIST_DEVELOPMENT_TEAM` is set, [ProjectSettings.swift](Tuist/ProjectDescriptionHelpers/ProjectSettings.swift)
applies it as `DEVELOPMENT_TEAM` to the app and test projects.
The value lives in `.mise.local.toml`, a local, **gitignored** mise config.
`./xcode` picks it up automatically.
Your team survives every regeneration.
When no team is set (CI, fresh clones), no `DEVELOPMENT_TEAM` is written.
Xcode behaves as before.

Set it once:

```bash
# Writes TUIST_DEVELOPMENT_TEAM to .mise.local.toml, then regenerates
./xcode --team-id ABCDE12345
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
setup               Prepare a checkout on Mac or Linux
xcode               Resolve Tuist packages and generate the workspace
swiftformat         Run SwiftFormat via mise (default: format `.`)
sync-agents         Link Claude skills to .agents/skills/; remove legacy instruction copies
simulator           Resolve/create this checkout's simulator, boot it, print its UDID
worktree            Check or update against origin/main; remove owned worktree caches
lint                Check the repository or run just the Swift architecture checks
test                Run all models and native tests, or a focused request
profile             Report build/test hot spots (see `./profile --help`)
web-prototype       Run, inspect, check and build an explicit Astro project
flyover             Export, preview, and develop Where's native Flyover QA atlas with Astro
flaky               Detect flaky tests, update FLAKY_TESTS.md (see `./flaky --help`)
circleci-artifacts   Download every artifact for a CircleCI job
snapshot-shards      Validate and rebalance snapshot suite assignments
FLAKY_TESTS.md      Flaky tests and their flake counts (generated by `./flaky`)
BACKLOG.md          Linear STU backlog contract, intake, evidence, and agent access
MODULE_AUDIT.md     Dated module inventory and themes — derived, carries no TODOs
.githooks/          Git hooks (pre-commit)
.agents/            Agent skills — repo-owned plus the external manifest
AGENTS.md           Repository shape for AI agents
Apple/Shared/       Shared Apple libraries, their tests and developer apps
Apple/Apps/Where/   Product libraries, extensions and commands alongside the app
Apple/Apps/Where/App/  Shipping host, resources, build scripts and app-hosted tests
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
