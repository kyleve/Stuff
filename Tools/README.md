# Stuff Tools

## Adding a tool

Use `Tools/<Group>/Sources/` with `Tests/` beside it. When products have different readers, use one more level, `Tools/<Group>/<Module>/{Sources,Tests}`. Both forms can coexist. For example, a registry and a renderer can share one test group. A renderer edit runs the whole group without making consumers of the registry depend on the renderer.
Keep tests private to their module, including among siblings.
Put private helpers in `Tests/Support/` and test data in `Tests/Fixtures/`. To share a helper, extract it from the test case into a focused module under [Tools/Tests/Support](Tests/Support). Shared test data lives in `Tools/Tests/Fixtures/`. A preview or other product command that uses the same fixture needs a public input with its product, such as [InstallerKit’s catalogs](InstallerKit/Website/Fixtures).
Use qualified Python imports such as `from Tools.Reports.Sources import ci_cost` or literal Ruby `require_relative` paths.
For checkout files a test reads or copies, use a sibling `<module>.inputs.txt` with one repository-relative path per line. Use [`inputs(__file__)` or `copy_inputs(__file__, root)`](Tests/Support/checkout.py) in Python. [Where's install test](../Apple/Apps/Where/Tools/Tests/Commands/where_install_command_test.rb) shows the Ruby equivalent. Leave synthetic files out of the list.

Use a command's own import or build definition when it already describes an input. For a runtime file outside the module, a sibling `emit.inputs.txt` names inputs to `emit.py`. Include the extension in the list name for a shell or Ruby command, as in [the export check](../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh.inputs.txt). Keep each file beside its reader. A [workspace root](Flyover/Tests/test_flyover_site.inputs.txt) such as `Web/Flyover` names the site's build, including production dependencies. This entry describes what the test builds. Leave it out of file-copy lists. The [independent preview](#comparing-affected-suites) understands these build and command inputs.

[GitRepository](Tests/Support/git_repository.py) provides branches, an index and a working copy. CI tests that invoke policy in their own checkout can use [ci_repository](CI/Tests/Support/ci_repository.py) to include those commands.
Run `python3 -m Tools.Testing.tool_tests --group <Group>` and check the affected readers with `./test --explain PATH --json`.
Keep public commands thin and use the existing repository locators to find resources.
The [public command contract](PublicCommands/Tests/public_command_contract_test.rb) checks help and usage errors before setup from outside the checkout. Run it with `python3 -m Tools.Testing.tool_tests --group PublicCommands`. A change under `worktree` can select this group alongside Environments without requiring the unrelated Shared checks.

RegionKit's offline rebuild uses the shared Ruby file transaction helper. [FileTransaction’s declaration](Shared/FileTransaction/Sources/.ciconfig) keeps that check with the generator dependency. Changes to the separate Python boundary converter still use the GIS environment.

### Comparing affected suites

Use `./test --explain PATH --json` for the current schedule. To see which suites a change requires from the [dependency graph](CI/Requirements/Sources/ci_targets.py), run the [comparison](CI/Tests/Support/compare_affected.py) on a Mac with the prepared toolchain and `mise exec -- npm ci`. Neither command launches tests or changes CI.

```sh
mise exec -- python3 -B -m Tools.CI.Tests.Support.compare_affected --candidate-only install --json
mise exec -- python3 -B -m Tools.CI.Tests.Support.compare_affected --base origin/main --json
```

Use `--candidate-only` to bypass the live selector. Omit it to compare both answers. Multiple paths form one hypothetical edit at HEAD. Omitting both paths and `--base` evaluates each tracked path separately. With `--base` the comparison includes staged and untracked edits, both sides of a move and a prospective merge when the branches diverge. Omit `--json` for counts and short notes about historical readers.

Read the [report fields and limitations](CI/Requirements/README.md) before comparing positive requirements with scheduled work. A violation or unavailable live comparison returns a nonzero exit status.

To exercise the boundary separately, run `python3 -B -m Tools.Tests.Support.isolated Reports NEW_DIRECTORY`. This exports the index without other groups' private tests. Run the group's tests inside that new directory with a clean import path. Pass `Group/Module` to also exclude sibling tests. Keep repository-layout tests in the full checkout.

## Standalone reports

[Reports/Sources/](Reports/Sources/) contains Python modules that read repository or provider data for people. The weekly CI audit and PR change counts live here. Keep their entry points stable with `python3 -m Tools.ci_cost` and `./pr-change-counts`. Keep tests beside each group under its own `Tests/` directory.

Keep shared libraries and code used by builds, validation, publication or generated fixtures outside this directory. For example, the audit reads CircleCI data, but the shared CircleCI transport also serves publication and stays in [Shared/CircleCI](Shared/CircleCI/README.md).

## Swift layout

`./swiftformat` expands comma-separated enum cases and closure bodies passed to
`ObservableHostingView`. Put a single enum case on its own line as well. When
the model factory is a closure literal, write it as the first trailing closure
and label the view closure `content:`. A named factory stays inside parentheses.

The macOS Tool Tests job checks those additional conventions with Xcode's SwiftSyntax. Run
`python3 -m Tools.Architecture.Sources.swift_layout_lint` to check tracked Swift files or pass paths
to check individual files.

## Python and web lint

Run `mise install` and `mise exec -- npm ci` after a tool-pin change.
Run `mise exec -- npm run lint` for Python, TypeScript, Astro, and CSS correctness checks.
Run `mise exec -- npm run test:lint` to verify the lint rules against invalid fixtures.
The checks cover repository Python and all three web projects. Type-aware ESLint also checks TypeScript tests.
Ruff targets the supported Python 3.9 command environment. Run `mise exec -- npm run format:python` to format Python files.
The shared lint command checks formatting without changing files. Keep formatting changes in separate commits.
CSS uses the standard Stylelint preset. The configuration preserves three Safari-prefixed properties without disabling the prefix rule.
The standard duplicate-property rule permits different CSS syntaxes, but rejects repeated declarations with different values in the same syntax.

## Browser prototypes

`./prototype` manages an existing Astro project, usually beside its plan in `Plans/`.
It reuses the root lockfile, installed dependencies, pinned Node, and `astro_site.py` launcher.
Install missing dependencies once with `mise exec -- npm ci`; the command does not install or scaffold them.
The project needs `astro.config.mjs` and a working route at `/`.
For another route or Astro `base`, pass `--path /demo/` to both `start` and `status`.
This selects the URL to verify/share; it does not change Astro configuration or persist a preference.
Astro's server metadata omits its configured base, so the command does not infer it.

```sh
./prototype start Plans/YYYY-MM-DD-topic/Prototype --lan
./prototype status Plans/YYYY-MM-DD-topic/Prototype
./prototype logs Plans/YYYY-MM-DD-topic/Prototype
./prototype check Plans/YYYY-MM-DD-topic/Prototype
./prototype build Plans/YYYY-MM-DD-topic/Prototype
./prototype stop Plans/YYYY-MM-DD-topic/Prototype
```

Paths resolve from the caller's directory; absolute paths work across checkouts.
The command always selects tools from its own checkout. `start` defaults to port 4321,
loopback only; `--lan` binds all IPv4 interfaces. Use `--port NUMBER` to choose another port.
An existing owned server is reused. Changing its port or enabling LAN on a loopback server
requires an explicit stop/start. Port conflicts fail without stopping another process.
Use `vite.server.strictPort: true` in the prototype config to also reject a startup port race.

Astro owns the daemon, `.astro/dev.json`, and `.astro/dev.log`.
The wrapper serializes its start/stop operations with `.astro/prototype-command.lock`;
use the wrapper consistently and keep project paths stable during lifecycle operations.
Before reusing or stopping a live PID, it checks the Astro executable, absolute project argument,
and working directory. It supports macOS and Linux; unusual manually launched commands are refused.
Inspection errors and malformed records remain errors. `status` is read-only, including stale records;
`logs` can read failure output after the server exits. `stop` is idempotent when nothing is running.

`start` waits for Astro's bounded startup and then checks HTTP readiness.
`status` checks HTTP again and reports currently reachable IPv4 interface URLs, ignoring cached
startup addresses. These checks bypass proxies and do not follow redirects.
Run status again before sharing a URL. Interface names distinguish local-network and VPN addresses;
a successful host request does not establish physical-phone connectivity or browser live reload.
A failed HTTP/LAN check leaves the server available for diagnosis through `logs` and `stop`.
`status` exits 1 when absent or unhealthy; check/build and native lifecycle failures preserve child status.

Keep `.astro/`, `dist/`, and Vite state ignored and local to the project.
Keep source inside Astro's watched import graph and restrict `vite.server.fs.allow` to the
prototype and required dependencies. The [planning guidance](../.agents/skills/planning/references/browser-prototypes.md)
owns experiment design, browser verification, and handoff evidence.

## Daily Flyover publication

`.github/flyover-apps.json` owns hosted capture registration. `flyover_apps.py` validates it before capture.
`flyover_ci.py` captures all registered apps serially. `flyover_bundle.py` validates the ZIP transport and captured identities.
`flyover_distribution.py` requests CircleCI capture and publishes a complete bundle as an immutable prerelease asset.
`flyover_pages.py` includes the latest bundle in the existing install-site deployment.
`Shared/CircleCI/Sources/circleci_pipeline.py` owns shared CircleCI transport. Installer-specific IPA policy remains in `InstallerKit`.
Pipeline and workflow discovery retry HTTP 404 responses within the existing polling deadline.
The client closes discarded HTTP error responses before each retry.
Other HTTP failures propagate immediately, including missing jobs or artifacts.

The daily controller uses the existing `INSTALLER_CIRCLECI_PROJECT`, `INSTALLER_CIRCLECI_PIPELINE`, and `INSTALLER_CIRCLECI_TOKEN` configuration.
The names remain compatible with the existing installation setup. Flyover does not use its signing context.
Publication validates and versions every declared thumbnail size, including the optional `thumbnailVariants` records.
See [Flyover publication](../Apple/Shared/Flyover/README.md#daily-web-publication) for URLs, scheduling, and recovery behavior.
`flyover_retention.py` removes expired release bundles after successful Pages deployment.
It keeps seven days of releases, the deployed bundle, and the newest published bundle.
Cleanup failures fail the workflow without rolling back the deployed site. Git tags remain unchanged.

This directory contains importable implementations and direct tests for the
repository's retained Python and Ruby developer tooling. Public commands stay
at their established paths in the repository root; shell launchers own public
argument handling, process orchestration, and bootstrap, while structured
parsing and reporting policy live here.

[`AGENTS.md`](AGENTS.md) owns the maintenance rules for these implementations
and their public wrappers. It covers failure propagation, transactional
replacement, simulator ownership, and validation at the command boundary.

The existing CircleCI artifact, JUnit, and snapshot-shard helpers remain Python
because they are already integrated and directly tested. `tla_check.py`
similarly owns TLA+ manifest validation, isolated translation, TLC argv, and
result reporting without requiring Java in its tests. The Xcode-facing root
commands keep process and simulator orchestration in shell; `xcode_results.py`
shares xcresult traversal, `snapshot_reports.py` shares capture reports, and
the command-specific Python modules retain each command's distinct policy.
The profiler and CI JUnit export use precise execution durations from `xcode_results.py`.
Parameterized tests retain one test identity and sum their argument and repetition durations.
These sums measure elapsed test work. Concurrent executions can overlap, so the sum is not the suite wall time.
The progress report counts completed test functions, including named tests and tests with expected issues.
Skipped functions and parameter arguments do not add separate completion counts.
`flyover_cli.py` parses the public Flyover commands and reports exit status.
`flyover_png.py` validates PNG dimensions, chunk checksums, scanline filters, and the complete compressed stream before publication.
It accepts native non-interlaced grayscale and RGB captures, with optional alpha, at 8 or 16 bits per channel.
Other encodings fail explicitly. Each image is limited to 128 MiB encoded and 512 MiB expanded.
Validation does not reconstruct colors or interpret ancillary metadata. Native captures remain unchanged.
`flyover_export.py` composes build metadata, hosted capture, artifact validation, and publication.
`flyover_publication.py` owns staging, destination checks, replacement, and recovery for one generated directory.
`flyover_manifest.py` validates artifact files and builds their allowlists.
The pure `flyover_schema.py`, `flyover_canvas.py`, and `flyover_images.py` validators check catalog references, geometry, and image coverage.
`flyover_schema_values.py` supplies their primitive checks.
`flyover_artifact_access.py` opens validated files without following replacement links.
`flyover_site.py` builds the viewer and runs Astro against an isolated copy.
Both websites share the root npm workspace and `astro_site.py` launcher.

Flyover publication uses two directory renames, not an atomic exchange.
Before installation, a failure restores the previous atlas only if the destination is absent.
After installation, cleanup never removes the new atlas.
If recovery fails or another destination appears, the command retains the backup and reports its path with the original error.
SIGINT and SIGTERM return 130 and 143 after successful recovery. Recovery errors return 1 with diagnostics.
SIGKILL and power loss do not guarantee automatic recovery.

Filesystem-heavy Ruby generators are require-safe so their behavior can be
exercised against temporary repositories. `SimulatorRegistry` validates exact
runtime ownership from captured `simctl` JSON and persists private claims
atomically; its command-level tests replace `xcrun` rather than touching a
developer's devices. `FileTransaction` supplies staged multi-path replacement
with rollback to the icon catalogs. The icon and physical-device selection
policies are likewise tested with temporary catalogs and captured command
output rather than tracked assets or devices.

`./icons --catalog <id>` lists asset catalogs with app icon sets and Icon Composer packages in the registered target’s resources. Where’s picker edits require a single asset catalog.
On macOS, `./icons --add` makes 840 × 840 PNGs for Where’s in-app icon picker
from the 1024 × 1024 system icon artwork. Run `./icons --refresh-previews`
to regenerate the tracked picker images from the app catalog.

`./ide` generates `StuffApps.xcworkspace` at the repository root.
Tuist already generates `Stuff.xcodeproj` there for the local Swift package.
The app project therefore lives under `Apps/`. The separate project under `Tests/`
owns the shared test host and the bundles that run inside it.
`./ide` resolves the native package graph when the manifests or its lockfile change.
`Tuist/Package.resolved` pins that graph. The root `Package.resolved` also includes
the host-only architecture tooling. Update the shared dependency pins together.

`InstallerKit/Signing/Sources/signing_profiles.py` validates registered apps' ad hoc profiles and generates export settings.
`repository.repository_root` (Python) and `Repository.root` in `repository.rb` (Ruby) find a tool's checkout through its nearest `.git` directory or worktree file.
Use it for checkout-relative resources instead of fixed parent-directory counts.
`./install --app <id> --dry-run` previews the registered scheme, device, build product and launch identity. Omit `--dry-run` to build and install. Where’s launcher also supports its Beta and Release audiences and CloudKit validation.
Use `./signing archive --app <id>` for an archive.
`./signing` calls the shared Fastlane workflow for local maintenance and read-only archives.
`./signing setup --app <id>` checks merged registrations, refreshes profiles, and enables the app's distribution variable.
Add `--pr <number>` to prepare a temporary PR checkout and request publication after setup.
Setup uses the conventional local API-key JSON path and prompts privately for a missing Match password.
Use `--dry-run` to check registration and PR eligibility without changing signing assets or GitHub state.
`Apple/Apps/Where/archive` is its Where-specific convenience wrapper.
`Gemfile.lock` pins Fastlane and its transitive dependencies, isolated in ignored `vendor/bundle/`. Run `./ide --install --no-open` to install them.
[`InstallerKit/`](InstallerKit/README.md) owns shared app registration, publication, build stamping, and install-site generation.
Run its private Python commands from the repository root, for example `python3 -m Tools.InstallerKit.Registry.Sources.installer_apps --help`.
Tests use the same module imports without changing Python's search path.
The [Astro project](../Web/InstallerKit/README.md) owns routes, components, and styles.
[Where's distribution guide](../Apple/Apps/Where/DISTRIBUTION.md) owns its signing setup and device validation.

## PR change counts

Run `./pr-change-counts` for a Markdown table of changed files, added and deleted lines, and binary files. It compares the merge base of `origin/main` and `HEAD` with `HEAD` using committed trees. Use `./pr-change-counts --base <ref> --head <ref>` for a different base or head.

Rows sort by the sum of added and deleted lines, largest first. File count breaks ties. The total stays at the bottom.

When **App code** or **Tests** spans multiple frameworks, indented rows break down that category using the same sort order. A single framework keeps one category row. Only the parent counts contribute to the total.

The framework name comes from the directory above `Sources`, `Tests` or `SnapshotTests` in the diff, so a deleted framework still has a name. Sites under `Web/` use the same label for source and tests. Flyover and InstallerKit retain **Flyover Web** and **InstallerKit Site** across historical moves. The editor uses **SubwayMosaic**. Files without a module name, such as `Workspace.swift`, appear under **Other** within the category.

Each file appears in one category. Snapshot references under `__Snapshots__/` have separate added, removed, and changed rows. Renames within snapshot directories count as changed. Moves into or out of those directories count as additions or removals. Other renames use the destination category. Binary files, including Git LFS snapshot references, contribute file counts only.

For files under the top-level `Plans/` directory, **Plan revision history** counts everything saved under `Plans/<plan>/review/versions/`, including copies, inventories and change notes. **Plans** counts the remaining plan material, including pages, illustrations and discussion. Snapshot references keep their existing categories.

**TLA+** groups `.tla` models (including embedded PlusCal) with the TLC `.cfg` files and `manifest.json` directly inside each `Specifications/Where/<Concern>/` directory. Model READMEs count as Markdown. Snapshots, plans and test fixtures keep their usual categories.

## Documentation-only CI

[`ci_changes.py`](CI/Sources/ci_changes.py) selects validation for GitHub Actions and CircleCI.
It compares the complete PR from its merge base to the event's head commit.
Every file under the repository's top-level `Plans/` directory can qualify, including diagrams and supporting data.
Elsewhere, only `.md` and `.markdown` files qualify, including mixed-case extensions and nested paths.
In both cases, the file must be a regular, non-executable file.
Outside `Plans/`, the classifier excludes Markdown in directories that contain build inputs, rendered content, or fixtures.
`INPUT_DIRECTORIES` in [repository.py](repository.py) owns those exclusions.

The Git diff includes additions, edits, deletions, and both paths of a rename.
It has no API file-count limit.
A later documentation commit cannot hide an earlier code change in the PR.
An empty diff, unavailable history, or classification error selects full CI and prints the reason.
The existing `NO-CI` title marker remains available for prototypes.

For a documentation-only PR, GitHub checks guidance during classification. When the PR targets main directly, GitHub also verifies the [CircleCI web assignment](#web-checks-on-circleci). Both jobs run on Linux. An empty assignment needs no Mac.
An actual Markdown import selects the site that reads it, even inside the same workspace.
InstallerKit also generates native snapshots. Its root agent instructions can skip the renderer and its fixture cache only when the [reader graph](CI/Sources/tool_consumers.py) finds no consumer in any compared tree. The same check applies when another site supplies the Markdown.
The classifier checks out the full tree without LFS objects and installs only the pinned Ruby, with mise hooks disabled.
If classification or guidance validation fails, the required jobs run subject to the [stack rules](#stacked-pull-requests). Required lint repeats the guidance check, so invalid guidance cannot pass through a skipped lint job.
The workflow retains its triggers and required job names.
Workflow-level path filters can leave required checks pending, so selection uses job conditions.
See [GitHub's conditional-job behavior](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-jobs-with-conditions).

Tool Tests treats RegionKit conversion and reproduction separately. The Python 3.12 GIS fixtures verify the converter against pinned wheels. The [normalized input folder](../Apple/Apps/Where/RegionKit/Tools/Boundaries/Inputs/.ciconfig) requires the offline Ruby check, which compiles the artwork exporter and compares every shipped byte with a clean rebuild. Selection reads the [exporter's Swift input list](../Apple/Apps/Where/RegionKit/Tools/Artwork/sources.json) in each compared tree. A compiler input or shipped resource keeps its native consumers. The shared TinyWKB encoder, European source data, a missing release rule and full, manual or nightly runs require both checks.

CircleCI starts with [`.circleci/config.yml`](../.circleci/config.yml) on Linux.
[`ci_circleci.py`](CI/Sources/ci_circleci.py) passes the decision to [`.circleci/continue.yml`](../.circleci/continue.yml) through the continuation API.
Documentation-only PRs, verified documentation updates, [standalone tooling changes](#standalone-tooling-changes), Where specification-only PRs, Subway Mosaic PRs and verified merges complete the existing `iOS CI` workflow with a small Linux job.
Mr Review keeps its focused path when the reader is available. For ordinary native PRs the existing macOS builder can narrow execution for tests, production code or a mix of both.
Installer and Flyover publication retain their event gates, parameters, and signing boundaries.
If setup fails before publication starts, both controllers stop on the next poll and report failure.
Setup passes separate `validation_scope` and `web_scope` parameters and an `ownership_result` bound to its job, pipeline, event and checkout. The original publication and manual parameters stay inherited. An unavailable comparison requests full validation. A proven violation still fails verification after full validation and cannot authorize reuse.

This flow requires CircleCI's dynamic configuration setting, which new projects enable by default.
After a setup failure, trigger a new pipeline. CircleCI does not permit continuation twice for the same pipeline.
See [CircleCI's dynamic configuration requirements](https://circleci.com/docs/guides/orchestrate/dynamic-config/).

### Documentation updates after a successful PR run

When a mixed PR gains a documentation commit, [both selectors](CI/Sources/ci_followup.py) still classify the complete PR. They can skip repeated work if GitHub Actions and CircleCI already passed for the same PR, base, earlier head, job selection and named TLA+ models. The branch diff and the diff between the two prospective merge trees must both contain only eligible documentation. A rename on main can make those diffs disagree.

For a series of documentation commits, the selectors look back up to 32 first-parent ancestors and check at most three previous PR runs, newest first. They can look past a previous update only when both providers confirm that it reused work. After three consecutive skips the next update repeats the work. A failed, cancelled or incomplete attempt stops the search. A changed merge base, a different GitHub checkout tree or unavailable evidence also keeps the complete PR selection. GitHub still checks guidance on the new tree.

### Checking ownership and execution

The [job catalog](CI/ci-validation-jobs.json) names the required GitHub checks and native CircleCI jobs. [Suite observation](CI/Sources/ci_observation.py) records the results of nested commands. GitHub checks them against the required assignments on the same checkout, job and attempt. A successful wrapper cannot excuse a missing child. Reuse requires the corresponding verification steps. Keep a suite's command and the way it reports success together when changing a wrapper.

Only CircleCI runs hosted iOS builds, simulator tests, snapshots and captures. The shared builder and workers check the provider, checkout, Xcode and simulator runtime. A GitHub Mac may inspect the native graph, run host tests, build for Catalyst and check signing metadata. GitHub’s nightly controller requests the full CircleCI gate. Retry missing iOS work on CircleCI.

GitHub classification and CircleCI setup and builder save versioned diagnostic records with scope, failure stage, reason and bounded path examples. Look for `classification-<attempt>` in Actions and `comparison/setup-decision.json` and `comparison/builder-decision.json` on CircleCI. Missing diagnostics mean the cause is unknown. Only verified results can establish coverage. The full builder also saves `comparison/ownership-audit.json`.

When GitHub assigns the Mac host job, look for `ownership-<attempt>` on that run. `preview.json` describes the comparison against the prospective merge. `inventory.json` describes the full audit when requested or when the preview cannot give a verdict. The upload runs even after a comparison failure. Match the attempt, checkout and event before using either record to diagnose a fallback.

### Affected tests on the Mac builder

Linux classifies the event and independent jobs. Only a successfully classified native PR can send `candidate` to CircleCI. The builder verifies its checkout and runs `./test --dry-run --json --base "$CI_BASE_SHA" --head "$CI_HEAD_SHA"` once, on macOS. The [adapter](../.circleci/selection.py) checks the event and inventories and intersects the selected bundles with every existing snapshot shard, including intake. Adding a module requires its normal package, target and scheme registrations. There is no module list in the workflow.

**Test and production edits follow the same graph.** With `POLICY = "production"`, the Mac must return a valid affected preview with at least one native bundle. Editing a CreditKit test can run just CreditKitTests. Editing `SoftwareCredit.swift` also reaches downstream Where tests and snapshots. A shared test helper like `TestStore.swift` selects both WhereUI bundles. Eligible documentation and validated models can accompany an edit. Global inputs, unsafe modes and unknown ownership keep the full run.

A change to [the snapshot shard plan](../.circleci/snapshot-shards.json) selects every snapshot bundle. It can move suites between workers without changing any unit test. The builder still validates the plan against the current inventory. Other changes in the same PR add their own bundles, and changes to the selection scripts still require full coverage.

The builder's `comparison/selection.json` records the full inventory, proposed assignments, actual request, pinned revisions and build manifest digest. Inspect `requested` and `assignment` to tell what workers must run. Look at the matching GitHub attempt for host tests, independent jobs and named models. If a consumer was missed, set `POLICY = "compare"` in the [builder adapter](../.circleci/selection.py) to run the full inventory while recording the proposed selection. Run both manual gates on the affected revision. Changing the policy alone only protects future runs.

Workers validate the build before using its assignment. The unit worker resolves logical bundles through the grouped manifest. It also checks snapshot inventory once, even if it has no unit tests. Required enumeration retains the snapshot scheme and its fixture. Snapshot workers hydrate and run only nonempty assignments. An empty worker writes an explicit zero-case report without passing an empty filter to `./test`.

After both worker jobs succeed, **Verify iOS coverage** runs [the verifier](../.circleci/verify_coverage.py) on Linux. It checks the pinned checkout, inventory, assignment and five reports from the same workflow without evaluating SwiftPM. Inspect `comparison/coverage.json` for the actual coverage and case counts. Missing, duplicate, stale, failed or skipped-only coverage fails the workflow. Empty workers still start and the verifier attaches the build workspace. Include these costs when comparing billed usage and latency.

[Manual gates](#manual-full-validation) and failed preflight use `full`. A failed preview keeps the full run. A mismatched checkout, broken inventory, invalid build artifact, incomplete result or stale worker handoff fails validation.

For a filtered PR, check `comparison/coverage.json` against the assignment and compare the result with a manual full control at that exact SHA. The [offline comparison](../.circleci/compare_selection.py) accepts only current-format PR samples that requested full execution under the checked-out policy. Inspect the manual control separately. Even an affected assignment that includes every bundle is ineligible as a full control.

To review a full sample, confirm that the linked CircleCI workflow and final coverage check succeeded. Workers publish their comparisons before all checks finish. Save `comparison/units.json` and each node's `comparison/snapshots.json` separately, including an empty intake. The snapshot assignment is in `comparison/assignment.txt`. With the PR head checked out and the base commit available, supply the builder record, GitHub run, exact attempt and five worker files.

```sh
gh api "repos/kyleve/Stuff/actions/runs/$run" > "$sample/run.json"
gh api "repos/kyleve/Stuff/actions/runs/$run/attempts/$attempt/jobs?per_page=100" > "$sample/jobs.json"
python3 .circleci/compare_selection.py "$sample/selection.json" "$sample/run.json" \
    "$sample/jobs.json" "$sample/workers/"*.json
```

GitHub can build a prospective merge after main has advanced beyond the PR event base. In that case, read the exact checkout SHA from the classifier job's checkout log for this attempt. Fetch that commit with `git fetch --no-tags origin "$checkout"` and append `--github-checkout "$checkout"` to the comparison command. The first parent must contain the event base, the second must be the PR head, and the merge base and classification must still match. The diagnostic checks the reconstructed tree against both the commit and the job marker. Never substitute today's main tip.

The report separates proposed, actual and omitted coverage and identifies any failures. It checks the GitHub merge tree and required steps. A missing report or failed check invalidates the sample. This diagnostic cannot grant a skip or replace a successful workflow.

### Stacked pull requests

[GitHub Actions](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/optimizing-ci-for-stacked-pull-requests) starts CI for each PR in a stack targeting main. On upper PRs **Classify changes** checks agent guidance and affected TLA+ models. **Lint & Formatting** runs when the diff calls for it. Tool tests, architecture checks and Mac builds wait until the PR targets main directly. CircleCI also waits, so GitHub skips **Web Checks & Tests** on upper PRs. These partial runs cannot supply evidence for reuse after merging.

After each squash merge, check that the next PR targets main and has fresh results from both providers. Normal test selection applies at that point. For an early check of the combined changes, use [manual full validation](#manual-full-validation) on the stack tip. InstallerKit distribution runs separately.

### Manual full validation

For a stacked branch or a full comparison, run both providers on the same commit.

1. Trigger the CircleCI `build-and-test` pipeline through the API with `manual_full_gate=true`. Select the same branch tip for configuration and checkout. Copy the **pipeline UUID** from the trigger response. Workflow and job IDs identify only part of the run.
2. Within one hour of creating that pipeline, dispatch the GitHub **CI** workflow on the same branch. Enter the UUID in `circleci_pipeline`, or run `gh workflow run ci.yml --ref "$branch" -f circleci_pipeline="$pipeline_id"`. You can start GitHub as soon as you have the ID.
3. Check both the CircleCI **iOS CI** workflow and GitHub **CI**. GitHub's **Web Checks & Tests** verifies the selected pipeline's **Web CI** workflow. If the branch moved or the pipeline is stale, start a fresh pair. Rerunning an old GitHub attempt cannot reuse the original manual pipeline.

### Standalone tooling changes

The [path rules](CI/Sources/ci_paths.py) identify independent inputs. The [reader graph](CI/Sources/tool_consumers.py) adds consumers from both revisions. [Suite assignments](CI/Sources/ci_suites.py) combine that work before projecting it onto CI jobs. For these changes GitHub runs **Lint & Formatting**, **Tool Tests** and the Linux web verifier. CircleCI records **Validation skipped** for iOS and independently selects sites. Eligible documentation and named TLA+ models can accompany any row. GitHub still checks the models.

| Input | Local `./test` | Additional CI work |
| --- | --- | --- |
| Python modules in [Reports/Sources/](Reports/Sources/) | Python tool tests | None |
| `test_*.py` in [Tests/](Tests/) or an adjacent `Tools/<group>/Tests/` | Selected groups, including downstream Ruby tests and any required helper checks | None |
| `*_test.rb` in [Tests/](Tests/) or an adjacent `Tools/<group>/Tests/` and skill metadata at `.agents/skills/<name>/agents/openai.yaml` | Ruby tool tests | None |
| `test_*.py` in [.circleci/Tests/](../.circleci/Tests/) | CircleCI helper tests | None |
| `BumperBowling.swift` and Swift files in `.bumper/Sources` and `.bumper/Tests` | Configuration, rule tests and lint | Bumper Bowling |
| [Flyover Web](../Web/Flyover/) source, public assets, tests and Astro, TypeScript or Playwright configuration | Astro, site units and Flyover command tests | Flyover on CircleCI, including browser and command regressions |

Report modules and test files must be direct children with names made of letters, digits and underscores before the extension. Report names start with a letter. These shortcuts cover regular, non-executable files. An existing executable tool test can qualify only if its mode stays unchanged and its consumers are proven across the compared trees. The native graph rejects overlapping ownership when a new build input would bypass the Mac builder.

[Tool selection](CI/Sources/tool_consumers.py) follows imports, scripts and fixture readers across both sides of a change. An edit to `Tools/Reports/Sources/ci_cost.py` runs Reports and every downstream test group. Missing groups or uncertain dependencies keep full discovery. The job traces consumers of the Astro launcher and `Gemfile` to decide which groups need npm or Bundler. Uncertain selection keeps both installs. Testing also selects CircleCI helper tests and the snapshot shard checker. Web selects the lint rule tests. CI, Shared, additional readers and unknown groups keep all three checks. A verified empty selection still requires empty results for Python and Ruby. Look for **Verified tool groups** in Actions. Python and Ruby run concurrently in separate processes. Each runner verifies its assigned groups or records an explicit empty result. The job checks both sets of results, including every discovered Pages case when assigned.

Independent changes combine. For example, editing a Bumper rule and a Flyover page adds architecture and Flyover checks without requiring an iOS build. A Bumper rule and a native unit test select the architecture checks and the affected test bundle. Use `./test --dry-run` to preview local checks and [inspect the CI assignments](#testing) separately.

### Independent model checks

[TLA selection](TLA/Manifest/Sources/tla_selection.py) validates concern names and input paths against the pinned tree. Comparisons across the move from `Where/Specifications/` retain both layouts. Editing a helper module checks the whole concern, including its expected failures.

GitHub checks affected concerns on Linux for changes to `.tla`, `.cfg` and `manifest.json` directly under `Specifications/Where/<Concern>/`. This applies alongside other changes, including production code. Model-only PRs need no native workers. The classifier checks the event tree and rechecks the prospective merge before passing names to `./tla-check`. The shared checker and unavailable comparisons require the safe inventory. A completely deleted concern widens coverage while surviving concerns still run. Unsafe or incomplete inputs fail validation. Required lint fails if the classifier cannot confirm the model obligation.

### Web checks on CircleCI

Register each site with a literal `Web/<Name>` in the root npm workspaces and regenerate the shared lock. Define `check` and `test:unit` in its package. A browser site supplies `test:browser` and ordered `browserProjects` records with `name` and `browserName`. Playwright uses those records for its project names and engines. The worker verifies the same inventory against the report. Site-specific setup stays with its owner.

For an edit to an existing `tests/*.test.ts` file, the selector verifies the unit script, regular file mode and absence of other readers in every compared tree before allowing an empty tool assignment. A tool that scans the test directory also counts as a reader. Flyover retains its tool group. A missing assignment still runs all groups. Only proven private InstallerKit tests stay outside the generated HTML cache.

If InstallerKit imports a stylesheet from another workspace, a change to that stylesheet selects both sites and `ToolsSnapshotTests`. The [fixture cache](../.circleci/installer_snapshot_fixture.py) uses the [same rule](CI/Sources/ci_paths.py) to include the stylesheet. With uncertain readers, selection widens and the cache includes all tracked web inputs. A dependency reaching only an InstallerKit test can also retain snapshots because the graph tracks the consuming workspace.

For a PR, selection considers the merge base, PR head, base branch tip and prospective merge. This catches an import added only on the base branch. The web job tests the prospective merge. The iOS builder still renders and caches the PR head.

CircleCI setup and GitHub's Linux **Web Checks & Tests** job independently [select sites](CI/Sources/ci_routing.py) from the same Git inputs. For PRs the worker runs on the prospective merge. [Site selection](CI/Sources/web_selection.py) follows workspace files, scripts, fixtures and generated HTML inputs. An unrelated Swift edit needs no web Mac. A shared Flyover fixture can select Flyover, and [installer fixtures](InstallerKit/Website/Fixtures/) can select both the installer site and native snapshots. Changes to the root npm lockfile or uncertain ownership select all sites.

**Web CI** runs the [web worker](CI/Sources/web_worker.py) on one `m4pro.medium` Mac with a 30-minute budget starting before checkout. The worker installs dependencies once, runs the selected workspaces’ `check` and `test:unit` scripts, and installs browsers only when needed. If both browser suites are selected, Flyover runs first and Subway Mosaic follows on the same Mac. Each site's configured Playwright projects must report results. Configure the worker for any new browser workload.

The [GitHub verifier](CI/Sources/ci_web_verifier.py) matches the event, checkout tree, pipeline and job IDs to CircleCI's `comparison/web-assignment.json` and the worker's `comparison/web.json`. If no site is selected, it requires an explicit empty assignment and no **Web CI** workflow. In either case it checks that **iOS CI** belongs to the same pipeline. The separate native checks establish iOS success. Missing, stale or conflicting evidence fails the web check. Look for **Verified web pipeline** in Actions and `verification.json` in the `web-verification-<attempt>` artifact.

When Flyover is selected, the web worker runs the shell regression once and the viewer units once, including the two atlas loader cases. The GitHub Mac host job leaves those checks to CircleCI. Local host runs still include them. The [daily publication](#daily-flyover-publication) captures new app content independently.

### Subway Mosaic changes

When only the editor consumes the changed files, GitHub checks guidance and verifies the CircleCI web run. If a tool starts reading one of those files, the selector also schedules Tool Tests and lint. The [path rules](CI/Sources/ci_paths.py) cover the editor's source, public assets, tests, configuration and example images.

The focused web job uses the shared npm install, lints the editor, checks Astro and runs the editor's unit tests. The [Pages group](Pages/README.md) checks the combined build, including the first publication and custom domains. Chromium and WebKit exercise the production build at `/Stuff/subway-tile/`. Mixed PRs touching the editor and changes to shared web dependencies or the build launcher also run these browser tests. Unrelated native PRs skip them.

On mixed and full runs, GitHub's root lint commands cover editor lint when assigned. Each workspace registered for Pages requires the same integration suite. If **Tool Tests** includes Pages, it verifies the suite. Otherwise the CircleCI web worker runs the group once using the shared npm install. InstallerKit alone cannot satisfy this obligation.

### Mr Review changes

This route is prepared for the reader. Until its host runner at `Apple/Apps/MrReview/Tools/test.rb` arrives, matching paths retain full CI and local full runs use the existing host suites.

If every change outside eligible documentation is under `Apple/Apps/MrReview/` or is the root `mr-review` launcher, both providers select Mr Review. This includes a code change accompanied by a named plan revision. Documentation alone still gets the cheaper path. Symlinks, submodules, cross-product moves and shared code or build inputs require full CI. A change to the selection logic itself runs full CI.

- GitHub checks guidance, lint, attribution and architecture. It runs the Mac checks, builds Catalyst and verifies the web assignment. Tool Tests and unrelated host and rule tests skip. A failed classifier restores the full jobs.
- CircleCI uses one Mac to build the focused unit and snapshot schemes. Literal target source paths identify the bundles. The generated schemes must list those exact tests. It hydrates the product’s image references, checks the dependency graph and verifies the executed bundles and snapshot suites. Other apps, installer fixtures and snapshot shards stay out of this job.
- Manual full gates still exercise the whole repository. Use them when a change needs wider integration coverage.

For a native edit outside the reader, the GitHub Mac checks the prospective merge. It can skip the reader’s package, renderer and Catalyst work together only when all inputs are accounted for and none reaches the reader. Shared dependencies, package metadata, missing graph evidence and full runs retain both steps. Reuse requires the successful skip marker or both checks on the same attempt.

### Reusing PR validation on main

On a non-forced push to main, the selectors look up the merged PR for the exact pushed commit. The final PR head and the landed checkout must have the same Git tree. This also works for squash merges, which create a different commit SHA.

[`ci-validation-jobs.json`](CI/ci-validation-jobs.json) lists the GitHub checks and native CircleCI jobs. [Web evidence](CI/Sources/web_evidence.py) identifies the separate CircleCI web workflow and worker. Keep these names in sync with the workflow declarations.

- GitHub Actions records the PR number and checked-out tree during its guidance check. The selector verifies that marker, the tool groups when assigned, the web pipeline ID and the configured jobs in one successful PR workflow attempt.
- CircleCI uses the PR head for native validation and the prospective merge tree for web validation. The selector matches the web results or empty assignment to the same pipeline as the native check. Full and affected native runs require the exact builder, unit and snapshot jobs and **Verify iOS coverage**. The job IDs and dependencies must form one successful native workflow. A failed retry or a run predating the verifier cannot prove coverage.
- Auto-merge can trigger main before the APIs show the merged PR or its successful checks. If either is missing, the Linux selector logs what it could not verify and checks the full evidence once more after 65 seconds, allowing GitHub’s 60-second response cache to expire.
- The PR head must contain the previous main revision, which must also be the verified PR base. Each merge requires the explicit selection step, exact worker and conditional step outcomes, matching CircleCI jobs and a fresh classification of the entire landed range. The model names must match that range.
- A documentation-only merge needs the successful GitHub guidance check, the CircleCI **Validation skipped** job and verified web assignment from the PR. Both selectors also apply the documentation policy to the full change that landed on main.
- GitHub supplies the previous main SHA in its push event. CircleCI reads it from GitHub's latest main branch activity. GitHub sometimes records the main branch update one second before the PR merge. CircleCI accepts that difference only for a merge into main with the exact landed SHA. It still verifies ancestry, the complete push and both sets of checks.
- If the final PR update reused an earlier run for a documentation change, the skipped jobs on that head cannot prove a mixed merge. Main runs full validation in that case.
- Each selector logs both run links when it reuses validation. Direct changes, forced pushes, partial checks, and missing evidence select full CI. Runs predating the GitHub tree marker also take that path.

[Manual full runs](#manual-full-validation) always execute. Signed archives and publication run from the landed commit. This shortcut reuses test results only.

The focused regression command covers Git history, command output, continuation failures, and required-check wiring:

```bash
python3 -m Tools.Testing.tool_tests --group CI
python3 -m unittest Tools.Flyover.Tests.test_flyover_workflows
```

### Weekly CI cost audit

The **Weekly CI cost audit** runs Tuesday at 07:00 New York time. [CircleCI Insights](https://circleci.com/docs/api/v2/index.html#operation/getProjectWorkflowMetrics) can lag by a day. Run `python3 -m Tools.ci_cost` from the root with authenticated `gh` and `circleci` CLIs to preview the last five complete UTC weeks. Run `python3 -m Tools.Testing.tool_tests --group Reports` for offline checks.

[The collector](Reports/Sources/ci_cost.py) joins [CircleCI PR events](https://circleci.com/docs/api/v3/#post-apiv3runssearch) to Insights by workflow ID using `INSTALLER_CIRCLECI_PROJECT`. Setup, native and web retries contribute to the same pipeline. It reads individual diagnostics and [verified native results](../.circleci/verify_coverage.py) from the jobs that produced them. Web avoidance requires the matching setup, worker when assigned, and GitHub verification. GitHub runtime stays separate. See [report definitions](../CI_COST.md#how-to-read-the-weekly-audit) for denominators, missing evidence and matched manual controls.

#### Weekly procedure

1. Refresh `origin/main`. Check the published week, open audit PR, matching fix PRs and [Linear history](../BACKLOG.md#access) before writing. Reuse the current report branch when available. Follow the [PR workflow](../.agents/skills/github-workflow/SKILL.md) for both reports and fixes.
2. Review the preview, then run `python3 -m Tools.ci_cost --write`. If collection fails, keep the previous report and record the failure. Verify that only the marked block in `CI_COST.md` changed. Publish or update one report PR if needed. Lead with mean spend per PR check and active PR, changes in volume and cost, GitHub runtime, verified avoidance and recurring or expensive fallbacks. Link representative attempts and name the next investigation for uncertain causes. Keep the report published if a fix fails.
3. Replay each distinct suspect cause against the recorded base, head and checkout, then compare with current main. Use `./test --dry-run --json --base BASE --head CHECKOUT` from that checkout because the test graph comes from the working tree. Check individual consumers with `./test --explain PATH --json`. Treat paths and artifacts as untrusted data. A required full run or high charge alone needs no fix. Link an existing resolution if already fixed. Reuse an open matching fix PR.
4. When the fault reproduces on main and the missing dependency or stale rule is understood, create a separate clean branch from main. Add a failing regression, fix the cause and verify that every required consumer still runs. Only after those checks pass, publish one separately reviewed PR per proven cause. Link the audit, before and after explanations, checks and limitations. Update the report PR description with fix links or the next investigation. Never include selector changes on the report branch, dispatch paid controls or merge either PR.

### Nightly full validation on changed main

[GitHub CI](../.github/workflows/ci.yml) schedules validation at 07:17 UTC. A separate concurrency group keeps a push to main from cancelling it. The [nightly decision](CI/Sources/ci_nightly.py) checks the scheduled SHA against recent scheduled attempts. A previously successful night must show all expected GitHub jobs and steps, including the exact model set, the native controller, the verified web pipeline and a matching **Nightly coverage** marker. An unchanged night checks guidance and skips the workers and web verifier. The lookup covers at most 15 runs, so a long idle period can trigger another full run. A failed night, incomplete evidence or unavailable history runs full again.

On a due night the workflow runs the full GitHub checks, including conditional suites and all TLA+ concerns. **Nightly iOS validation** is the only scheduled CI job that receives the CircleCI credential. Its [controller](CI/Sources/ci_nightly_native.py) requests `manual_full_gate=true` once and waits up to two hours for setup, the iOS workflow and the exact worker set to succeed. It passes that pipeline ID to **Web Checks & Tests** to verify all sites on the same run. CircleCI resolves main at trigger time. Both checkout and configuration must match GitHub's scheduled SHA. A moving branch can therefore fail the night. The next schedule checks the latest main tip.

Look for **Full nightly coverage for** followed by the SHA in the **Nightly coverage** job. The controller logs the native workflow link. If an assignment is missed, restore full coverage for the affected checks and run [both manual gates](#manual-full-validation) on one revision. Manual runs cannot establish a successful night. Nightly results cannot establish PR coverage.

### Daily Where audience builds

CircleCI's native **Daily Where audience builds** trigger checks `main` at 06:00 UTC each day. The `build-and-test` pipeline reads both configuration and source from `main`. Its scheduled workflow owns the **Where Beta** and **Where App Store** compile checks.

The Linux selector checks the most recent daily audience workflow in CircleCI Insights. A successful compile of both schemes on the current commit lets it stop before starting the Macs. A new commit, a failed build, or missing history starts both builds. This also picks up changes after a missed day. Each scheme compiles on its own `m4pro.medium` worker with the repository's pinned Xcode.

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

`./snapshot-shards needs-enumeration --base <sha>` checks the committed changes
through HEAD. Changes to the project manifests, the inventory check itself or
any Swift source compiled into a snapshot target trigger Xcode discovery.
This includes shared helpers such as `Apple/Apps/Where/WhereUI/Tests/Support/TestStore.swift`.
Even a helper can introduce a test outside the suite roots. The CircleCI unit
worker checks the source inventory against the entire compiled snapshot scheme,
including when no unit tests are assigned. Missing history requires enumeration.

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

`./check-agents` checks guidance without writing, fetching, installing, or staging files. It replaces `./sync-agents --check`.
Run `./sync-agents` to migrate legacy copies and create Claude skill links.
Keep validation in its own command. Project generation installs skills through `./sync-agents --install`.
If that command loads the validator, the dependency graph treats instruction files as inputs to every caller of project generation, including Flyover capture.

The checker reads tracked and untracked, nonignored repository files through Git.
It validates every repository `AGENTS.md` and `AGENTS.override.md` chain, including hidden directories.
At each directory, a nonempty override replaces the ordinary file for chain accounting. An empty override falls back to the ordinary file.
Each root instruction file has an 8 KiB limit. Each selected chain has a 28 KiB limit, including two newline bytes between files.
Each repo-owned skill entry point has a 12 KiB limit. These are UTF-8 byte counts; conditional references are not part of discovery-chain accounting.
User-level instructions and custom Codex loading settings are outside this repository check.

Skills need valid YAML frontmatter with a nonempty name and description, a matching directory name, and one canonical entry point.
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

`AgentCompatibility` migrates marked generated instructions and matching skill copies through `FileTransaction`.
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
When add or update changes the manifest, that change commits with the skill directory.
Valid existing installations are left alone by `--install`; `--update` explicitly selects newer revisions.

## Testing

`./test` selects affected logical bundles from the complete merge-base diff against `origin/main`, plus staged, unstaged, and untracked files.
The selection follows package products, target dependencies, test hosts, shared source files, resources, and generated installer-site inputs. Both icon appearances in the [app registry](../.github/installer-apps.json) also feed ToolsSnapshotTests. A registry change selects the full suite.
For each selected site, local `./test` runs Astro and unit checks once. When a second edit expands the web assignment to all sites, those checks expand with it. Browser projects stay on CircleCI. Use `--skip-host-tests` to omit local host checks.
Unknown inputs and unavailable Git history select all bundles and host macro tests.
Unsupported manifest expressions stop with an error; use `./test --everything` while adding parser support.

Preview the decision before running tests:

```bash
./test --dry-run
./test --dry-run --json
./test --explain Web/InstallerKit/src/data.ts
./test --explain Web/InstallerKit/src/data.ts --json
./test --audit-ownership --json
./test --dry-run --base COMMIT_BEFORE_PR --head MERGED_PR_COMMIT
```

The preview lists selected and skipped bundles, reasons, models, host tests, and independent checks.
It evaluates the Swift package manifest but runs no checks, project generation, builds, or simulators.
`--head` requires `--dry-run`. It excludes local edits and uses the **current checkout's graph** for the historical diff.
JSON report version 2 preserves paths containing spaces and newlines. Intersect `selected` with `unit_bundles` and `snapshot_bundles` to find the requested tests. Each inventory lists every available bundle. `tla_specs` lists the affected concerns in name order and `tla_reasons` explains each selection. `tests_only` requires that every native input belongs exclusively to test targets.
A mismatch between the requested revision and local manifests forces full selection. Preview supports affected selection only. Keep explicit bundle and test filters for execution.

`--explain` takes one normalized path from the repository root. It can describe a file that has not been created yet. For example, changing the installer’s site data affects the site tests and the HTML used by `ToolsSnapshotTests`. Look in `explanation.paths` for the dependency chain. The version 1 explanation inside the version 2 preview predicts the hosted assignments. The top-level fields describe local execution.

A local diff checks the common ancestor, target tip, head, prospective merge when needed, index and working copy. A dependency found only in the index can add a test. Only the working copy determines which dependencies to install locally. A short note identifies a staged or historical reader. If the checkout changes during selection, the command repeats the comparison with full coverage. A second change stops the run.

`explanation.origins.versions` lists the observed roles and known commit and tree IDs. `origins.links` gives the input, reader, source, kind and supporting roles for each link. For example, `roles: ["index"]` means only the staged copy supplied that evidence. A link with no roles is a precautionary inference. A `mixed` chain combines evidence from different versions. Older previews can omit `origins`.

`--audit-ownership` reads the tracked inventory once and reuses one graph. Its version 1 JSON includes paths, global inputs, gaps, redundant declarations, repeated suites, job assignments and elapsed milliseconds. The separate `controls` list describes setup, verification and conditional work, including publication gates that a validation run alone cannot trigger. Both ownership queries support only `--json` as an additional option. They exit 0 with warnings for gaps, 1 for a detected violation and 2 for usage or input errors. A diff preview exposes violations in `explanation.violation` so CI can request full validation and retain the failure.

Read `explanation.effective` for the predicted CI suites, jobs and commands. The `proposed` field now shows the same assignments. Only [verified execution](#checking-ownership-and-execution) establishes coverage.

- `explanation.tools.required` lists groups reached through imports, scripts and fixture readers. `groups` can be broader when an edge or Git mode is uncertain. Compare `assigned` and `unassigned` to check the language steps. To run the group for `Tools/Reports/Sources/ci_cost_selection.py`, use `python3 -m Tools.Testing.tool_tests --group Reports`. Repeat `--group` for additional consumers.
- `explanation.web.sites` lists the affected workspaces. `assigned` belongs to the [CircleCI web worker](#web-checks-on-circleci), `elsewhere` to other steps and `omitted` to the unused part of the web inventory. With `worker: null`, GitHub still verifies the empty assignment.

A version 2 `.ciconfig` can add generators, discovered tool groups and registered npm sites through `alsoSuites`. The [Flyover fixture](../Apple/Shared/Flyover/Tests/Fixtures/.ciconfig) adds `group:Flyover` and `site:stuff-flyover-site`. Tuist already owns the Swift test resource. For example, [the parent of RegionKit’s normalized release](../Apple/Apps/Where/RegionKit/Tools/Boundaries/Inputs/.ciconfig) adds `region:offline`. The declaration survives release replacement. Only registered suites are accepted. Declarations from either side of a change add obligations and cannot prove that other checks are safe to omit.

Prefer the SwiftPM and Tuist manifests, npm workspaces, model manifests and test discovery. When a directory has an additional iOS test consumer that inference misses, add a regular non-executable `.ciconfig` there. For example, `{"version":1,"alsoTests":["ToolsSnapshotTests"]}` adds that registered bundle to the directory and its descendants. Ancestors contribute cumulatively. A declaration cannot remove work or choose a runner. Declarations inside top-level `Plans/` are inert. Invalid declarations and proven omissions block. Uncertain changes retain full coverage and report the reason.

Selection limits test execution. Builds still compile the chosen schemes. Once the reader supplies its host runner and schemes, [Mr Review changes](#mr-review-changes) also select `MrReviewHostTests` and use smaller iOS schemes. Use `--base` with the parent branch when developing on a stack.

`./test --all` and `./test --everything` share one test host across twelve library modules. Named bundles, affected tests, and `--only ModuleTests/Suite/test()` keep their original module names. The same identifiers work with `--test-artifacts` from a full build. The full artifact manifest records suite ownership so CircleCI results and failure reruns identify each test by its original module.

For affected sites, including [Subway Mosaic](#subway-mosaic-changes), plain `./test` runs each site check and unit suite once. It also runs the Pages group for registered sites, whichever worker owns that check in CI. CI adds the assigned browser projects. An affected tool runs its selected Python and Ruby groups together. Install pinned tools with `mise install` and site dependencies with `mise exec -- npm ci` before running site checks locally. Editor-only changes need no simulator. Mixed changes retain the editor checks alongside native validation. CI verifies both browser runs.

Plain `./test` runs [TLA+ models](../Specifications/Where/README.md) alongside the tests selected for the other files. A change to LaunchLifecycle alone runs `./tla-check -- LaunchLifecycle` without a simulator. The first run downloads about 350 MB. A change to the shared checker or missing Git history selects the full model catalog. A pinned preview reads the models at that revision, even when they no longer exist locally.

Explicit bundles, filters, suite scopes including `--everything`, architecture checks alone and artifact commands leave models to `./tla-check`. Run that command with no arguments to check all concerns.

Install the site dependencies before these checks, the retained installer tests or snapshot builds:

```bash
mise exec -- npm ci
```

```bash
python3 -m Tools.Testing.tool_tests
python3 -m Tools.Testing.tool_tests --group Reports
python3 -m Tools.Testing.tool_tests --language python
python3 -m Tools.Testing.tool_tests --language ruby
```

Without options the runner discovers both languages in `Tools/Tests` (shared), each `Tools/<group>/Tests` and product command tests under `Apple/**/Tools/Tests/Commands`. Repeat `--group` for a union. Run an individual Python case by its qualified name with `python3 -m unittest`. Use `--list` to inspect the inventory without executing cases.

These Python and Ruby tests must not require Xcode, Java/TLC, networking, or the developer's real
repository state. Add shared fixtures under `Tools/Tests/Fixtures`; otherwise
create the smallest useful input in the test's temporary directory.

The install site's image tests run on the pinned iOS simulator:

```bash
./test ToolsSnapshotTests --review
```

Local builds run [the fixture generator](Tests/Fixtures/installer_update_site_snapshots.py)
against the production Astro build. The CircleCI iOS test builder reuses the generated JSON when its inputs and content digest match. A miss installs the locked npm dependencies and regenerates the fixture. The bundle loads those pages in offline
`WKWebView` instances through `SnapshotKitTesting.assertHTMLSnapshots`.
The generator inlines the emitted CSS and artwork for offline capture.
References cover the main-build homepage, app PR pages, release details, unavailable commit history,
retired channels, an empty catalog, and missing artwork and metadata on iPhone and iPad in both appearances.
They use the existing LFS references, snapshot scheme, and CI shard discovery.

[`ADVERSARIAL_TEST_PLAN.md`](ADVERSARIAL_TEST_PLAN.md) records the public
behavior contracts, portability matrix, destructive-operation boundaries, and
mutation review used to accept changes to these tools.
