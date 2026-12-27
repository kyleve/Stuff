# 06 · Separate RegionKit conversion from adoption

- Status: ready
- Depends on: [02](02-boundary-trials.md)
- Shared context: [Overview](README.md)

## Summary

The `--check` command loads installer code even for a single name edit, and a malformed lock can make `--replay` try to download boundaries.

1. **Keep everyday edits offline.** Regenerate or check the app’s files with Ruby, Swift and checked-in data. Give the app and exporter one set of geometry sources.
2. **Keep review separate from installation.** Only an explicit refresh may fetch data. Reject an outdated candidate. Finish an interrupted install from the verified files saved locally.
3. **Catch dependencies at review time.** Check literal Ruby file cycles throughout the repository. Also reject imports into private RegionKit code and dependencies that give the offline builder installation responsibilities.

## What happens when a name changes?

Add a search name to [aliases.json](../../Apple/Apps/Where/RegionKit/Tools/aliases.json) for `gb`. Run [the existing command](../../Apple/Apps/Where/RegionKit/README.md#regenerating) without arguments, inspect the change and run `--check`. In [the trial](README.md#what-does-a-region-edit-change) only `regions.json` changed. All 385 geometry files stayed identical. This ordinary edit needs no raw data.

Suppose a maintainer prepared a **candidate** for a boundary update **before** you added the alias. That directory holds the proposed inputs and a copy of what the app would ship. To adopt it, the installer builds from the candidate’s own boundaries and today’s aliases. It compares that build to the copy reviewed in the candidate. The current app’s manifest plays no part in this comparison.

The missing name makes the old candidate stale even though its polygons match. Keep the existing refusal to install it. Run `--replay` with the candidate’s lock, original cached downloads and matching conversion environment, then review the new directory. If the originals or toolchain are unavailable, adoption of this update waits. Replay must never try the network.

![Illustrative alias change. Before adoption, stop and review a fresh candidate. After interruption, finish the verified installation first, then apply the new alias.](illustrations/region-release.svg)

The dividing line is the **journal**. Before replacing any installed files, the installer saves a verified copy and its checksums in `.region-adoption`. If interrupted after the first replacement, some files may already belong to the new release. Preserve today’s recovery behavior even if the external candidate is gone.

For example, suppose you entered an unknown region ID in the aliases file while installation was interrupted. Running without arguments finishes the saved release first. The new build then fails on the bad ID. The command reports failure **and the recovered manifest stays installed**.

## Review focus

- [Replay](#when-can-the-converter-download) Can bad lock data turn a cache read into a download?
- [Installation](#what-if-installation-stops-partway-through) If recovery succeeds but the new request fails, which version should the app see?
- [Ruby imports](#what-should-ruby-lint-reject) Could a new helper silently bring the installer into a check, even with no cycle?

## Which command owns each write?

Keep `Apple/Apps/Where/RegionKit/Tools/generate-regions.rb` and its five modes. A release is the **four** North American inputs in [`Tools/source/release`](../../Apple/Apps/Where/RegionKit/Tools/source/release) including the tracking and display GeoJSON archives, version 4 lock and conversion report. The **bundle** here means just the generated `regions.json` and entire `Regions/` tree. Leave the string catalog alone.

| Invocation | Reads | Writes |
| --- | --- | --- |
| `--check` | Installed release and bundle | Temporary comparison only. Report an interrupted install without resuming it. |
| No arguments | Installed release | Finish any saved install, then regenerate only the bundle. |
| `--refresh` with three years, cache and output | Publisher data | Fill the cache and prepare a new candidate. |
| `--replay LOCK` with cache and output | Exact pinned environment and verified cached data | Prepare a new candidate. Keep the cache read-only. |
| `--adopt DIR` | Candidate and current generator inputs | Finish any saved install, then install the copied release and matching regenerated bundle together. |

Every build also consumes the current aliases, [separately pinned European data](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md) and shared Swift geometry. Only adoption, including recovery of an adoption, can replace the four release files.

### When can the converter download?

Today [the converter](../../Apple/Apps/Where/RegionKit/Tools/convert_boundaries.py) passes a missing list of pins to the cache to mean “download”. A valid lock with just `inputs` changed to `null` [reached a stand-in for curl](README.md#can-replay-download-a-file). Let the parsed command alone choose the source. Share the existing conversion math.

- Refresh uses a downloader that records hashes, publishes complete cache entries and checks existing bytes before reuse.
- Replay uses a reader with no download or cache creation path. Validate the lock, toolchain and nonempty list of unique pins. Require the expected key, URL, size and digest for each read. Reject malformed, missing, extra or corrupt inputs with an actionable error. Keep the final lock comparison.

Only these modes invoke Python. Each prepares a private directory beside the requested new output, outside RegionKit and separate from the cache. Build from those four files, add `resources/` and write `bundle-report.json` for size review. Preserve the changed-publisher and catalog warnings. The previous lock and catalog inform diagnostics only. Expose the completed directory in one rename. Failure leaves no candidate at the requested path. The size report never authorizes installation or ships in the app.

### What if installation stops partway through?

Keep [the existing writer protocol](../../Apple/Apps/Where/RegionKit/Tools/region_release.rb) and journal format. Serialize check, regeneration and adoption on the same launcher file opened read-only. Candidate preparation stays outside that lock.

1. Under the lock, `--check` refuses a pending journal and points to the no-argument command. Either writer first completes any saved install as in step 3.
2. For adoption, copy the four regular files into private staging. Validate and generate from **those copies**. Compare both outputs by path and content against the candidate, including missing or extra geometry. Regeneration uses the installed release instead. Only after validation, write `inventory.json` and rename the complete stage into place as the journal.
3. Verify the journal’s target set and every staged digest **before** changing any target. Apply the remaining replacements through [FileTransaction](../../Tools/file_transaction.rb). Recheck every installed digest before retiring the journal. Keep rollback and cleanup diagnostics. Recovery uses no converter, candidate or new rendering.

A failed comparison starts no new installation. A failure after saving the journal can leave work to finish. If the subsequent request fails, the earlier completed install stands. The lock coordinates participating commands. Unrelated readers can observe individual replacements.

## Where should the code live?

Today the [launcher](../../Apple/Apps/Where/RegionKit/Tools/generate-regions.rb) defines the renderer and requires [the release command](../../Apple/Apps/Where/RegionKit/Tools/region_release.rb). The release command conditionally requires the launcher back. The renderer even opens a second installation transaction inside a temporary directory. Keep [the useful direction from #818](inventory.md#keep-the-useful-parts-of-818) and remove the renderer’s need to install anything.

Use these owners under [RegionKit](../../Apple/Apps/Where/RegionKit). The Ruby package lives in the checkout. A caller imports one file and gets named operations. Installing a gem would add setup without enforcing the [dependency that failed in the trial](README.md#what-can-a-ruby-package-enforce).

| Proposed owner | Responsibility and allowed local dependencies |
| --- | --- |
| `Tools/generate-regions.rb` | Parse arguments, take the lock when needed and dispatch. Check through the bundle alone. Load candidate and installation code only for their modes. |
| `Tools/region_candidate.rb` | Run the chosen converter, ask the bundle to build, report changes and hand off the directory. No installer. |
| `Tools/region_release.rb` | Regenerate, adopt and recover. May use the bundle and `Tools/file_transaction.rb` at the repository root. No converter. |
| `Tools/region_bundle.rb` and private `region_bundle/` | Validate inputs, build into a fresh destination, inventory and compare outputs. The only Ruby source dependency outside this package is `tiny_wkb.rb`. |
| `Tools/tiny_wkb.rb` | Encode a polygon as Tiny Well-Known Binary (TWKB). No local dependencies. Both Python releases and the Ruby builder use this same writer. |
| `Sources/Geometry/` and `Tools/ExportArtwork.swift` | Compile shared Foundation geometry with the exporter. Read staged display files and return drawing data for encoding. |

Give the builder one explicit RegionKit input root, a release directory and an unused output path. Read aliases, European pins and compiler sources from that root even in tests. Return validated release information for reporting. Keep validation of provenance, membership, tracking certificates, catalog and inventory together. Reject existing destinations. The caller owns staging and disposal on failure. Do not expose the renderer, artwork helpers, test hooks or the checkout’s default installation paths through the package.

Move [the nine listed sources](../../Apple/Apps/Where/RegionKit/Tools/region_artwork.rb) unchanged into `Sources/Geometry/`. Compile the folder’s Swift files in sorted order with the existing exporter and flags. Keep catalog loading, logging and package resources out. The [existing target](../../Package.swift) still compiles them for the app. A tenth helper then needs no second registration in Ruby or a test fixture.

Keep the GIS adapters in Python. [Europe](../../Apple/Apps/Where/RegionKit/Tools/europe.py) currently imports the North American command just to normalize polygons, count their parts, hash files and write stable JSON. Move those operations and their input checks into a small sibling `boundary_data.py`. Both commands call it. Keep [tracking certification](../../Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py) shared, with the same 25 m bound for North America. Europe requires exact tracking geometry and zero displacement. It retains its own cache, pins, licensing and release procedure.

### What should Ruby lint reject?

A new drawing helper can import `FileTransaction` without creating a cycle. It would give an offline build a dependency on the installer’s machinery. The [trial](README.md#what-can-a-ruby-package-enforce) caught that mistake with a package rule. File cycles alone missed it.

- **Repository.** Use the pinned Ruby’s Prism parser to read literal `require_relative` calls, including guarded calls, explicit `Kernel` receivers and imports with or without `.rb`. Use TSort to find cycles, including self-imports. Report real file and line paths. Fail on broken syntax, missing files and unresolved relative imports. Ignore comments and strings.
- **RegionKit.** Enforce the table on every file in each Ruby owner, including new private helpers. Allow only the public entry into the bundle, even from tests. No file imports the executable. Keep production imports explicit, with reviewed standard library requires and no computed loads. A new dependency should change a visible rule.
- **Limits.** Use relative imports for checkout files. Convert the five fixed test paths written with `File.expand_path`. The test runner, the extensionless `sync-agents` test and the signing controller still load files by computed paths. List these unresolved calls outside RegionKit as limits. Lint makes no completeness claim about dynamic loading, subprocesses, Swift or data reads. Keep uncertain consumers together in [08](08-affected-checks.md).

### Which tests need the whole release?

The [small generator cases](../../Apple/Apps/Where/RegionKit/Tools/Tests/Commands/generate_regions_test.rb) intentionally pass only a few regions. A full release validator would reject them before checking a single alias. Give the package a pure operation that turns ordered features and aliases into validated manifest entries. Both the builder and these tests call it through the package entry. Check IDs, grouping countries, ancestry, boundary roles and aliases there. Keep paths, drawings, disk-full errors and preservation of installed files at the real filesystem boundary.

A static import check can see that the launcher depends on the installer. [It cannot tell **when**](README.md#what-can-a-ruby-package-enforce) the launcher loads it. In [the existing drift test](../../Apple/Apps/Where/RegionKit/Tools/Tests/Commands/region_release_test.rb), make the final successful `--check` run without the candidate, installer, converter or transaction files. Moving an import to startup should fail that same check. No extra render is needed.

## Implementation order

Start on the existing stack branch. Use one verified commit per step and update the affected documentation with each change. Follow the [RegionKit invariants](../../Apple/Apps/Where/RegionKit/AGENTS.md), [tools contract](../../Tools/AGENTS.md), [test guidance](../../.agents/references/test-design.md) and [running instructions](../../.agents/skills/running-tests/SKILL.md).

1. **Separate cache reads from downloads.** Fix the replay failure at the Python command boundary. Keep the algorithms and lock format. Move shared data functions out of the North American command. Add the malformed-lock control to the GIS suite.
2. **Give the shared Swift sources a home.** Move the files, update the artwork compiler, [fixture setup](../../Apple/Apps/Where/RegionKit/Tools/Tests/Commands/region_release_test.rb) and local guidance together. Verify both compilers before changing Ruby ownership.
3. **Extract the bundle.** Route every mode through one build operation. Remove the nested transaction and reverse import from release code to the launcher. Migrate both Ruby suites here. Use the public manifest operation, keep shared format values independent of renderer internals and CLI option parsing, and rebuild test candidates in fresh directories. Replace fixture imports of the executable and private constants.
4. **Separate preparation and installation.** Move candidate work out of `region_release.rb` and dispatch at the launcher. Keep the installer’s transaction seam. Copy owned source directories into fixtures without a parallel filename list. Exercise isolated check dispatch and locking through the launcher. Adapt the mid-adoption edit and interruption tests at the actual copy and replacement points. Update [operator guidance](../../Apple/Apps/Where/RegionKit/README.md#regenerating) and recovery errors together.
5. **Enforce the imports.** Add `Tools/Architecture/ruby_imports.rb` beside [the Python check](../../Tools/Architecture/python_imports.py). Use [Repository.root](../../Tools/repository.rb) and Git’s tracked and unignored new files. Include `.rb` and `.gemspec` files, `Gemfile`, `Fastfile`, `Rakefile` and scripts with Ruby shebangs. Convert the five fixed imports. Land the rule catalog in [Tools](../../Tools/README.md), mutation cases in `Tools/Architecture/Tests`, the [Lint & Formatting step](../../.github/workflows/ci.yml) and [workflow guard](../../Tools/CI/Tests/test_ci_workflows.py) together. No new job or provider.

## Acceptance and verification

Run from the repository root on a Mac with [the pinned tools](../../.mise.toml) and [Xcode](../../.xcode-version). On a fresh checkout, follow [the existing CI setup](../../.github/workflows/ci.yml) for `mise exec -- npm ci` and `BUNDLE_PATH=vendor/bundle BUNDLE_FROZEN=true mise exec -- bundle install`. Other tool suites need these installations. Offline RegionKit builds still require only Ruby and `swiftc`.

Use disposable checkouts for mutations, simulated interruptions and adoption. Run the relevant checks at each step. The following is the final verification set.

```sh
tools=Apple/Apps/Where/RegionKit/Tools
venv="$(mktemp -d)/gis"
mise exec python@3.12 -- python -m venv "$venv"
"$venv/bin/python" -m pip install --only-binary=:all: -r "$tools/requirements-boundaries.txt"
mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests "$tools"
mise exec -- ruby "$tools/generate-regions.rb" --check
mise exec -- ruby Tools/Architecture/ruby_imports.rb
mise exec -- python3 -B -m Tools.Testing.tool_tests --language ruby
mise exec -- python3 -B -m Tools.Testing.tool_tests --group CI --language python
mise exec -- npm run lint
mise exec ruby -- ./sync-agents --check
./swiftformat --lint
./ide --no-open
./test --architecture-only
./test RegionKitTests
./test --only WhereTests/WherePackagingTests --only WhereUITests/PrimaryRegionSelectionModelTests
```

| Acceptance | What must distinguish success from failure |
| --- | --- |
| Offline build and check | In a read-only copy with spaces and Unicode in its path, run `--check` from elsewhere without converter, candidate, installer or transaction code. Generate separately without existing resources. Compare every relative path and byte to the checked-in baseline. A missing polygon, changed alias or changed drawing must be detected without repair. |
| Conversion and review | Test a verified cache hit and damaged bytes. Give the real replay CLI a lock matching the test environment with null pins and a recording download stub. No fetch, cache change or published candidate. Explicit refresh must reach the stub. Exercise successful candidate assembly with the existing fixture converter. A stale candidate must leave the prior installation intact. |
| Recovery | Hold the launcher lock in another process. Check, regeneration and adoption must wait without changing files. Stop after one replacement. Remove the candidate and invalidate current aliases. Check must preserve all files. A writer must complete the saved install before failing on the new input. Also try a damaged journal and an edit after copying. Never install unverified bytes. |
| Import rules | Show a guarded cycle and a self-import fail. Add a new helper importing the transaction and a caller reaching a private file. Reject both even without cycles. Accept a legitimate helper and ignore imports in comments. Verify the real lint entry and ordinary discovery of its Ruby tests. |
| Shipping consumers | Preserve stable IDs, order, search, source credit, both boundary roles and every drawing. Run [the runtime suite](../../Apple/Apps/Where/RegionKit/Tests), [picker](../../Apple/Apps/Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift), [host packaging](../../Apple/Apps/Where/App/Tests/WherePackagingTests.swift) and [backup upgrade tests](../../Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb). No release or app resource diff. |

The GIS suite and historical replay have different prerequisites. With the exact original toolchain and complete cache, run [the documented replay](../../Apple/Apps/Where/RegionKit/README.md#regenerating) against `Tools/source/release/sources.lock.json` into a fresh directory and compare the four files and generated resources. If unavailable, record the gap. Do not fetch replacements, weaken the lock or claim a full replay. Verify [Europe](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md) separately from its cached pins without the North American adapter.

[Retain checks by failure](README.md#which-checks-should-survive-a-trial). Keep behavior, recovery, rule mutations and [the drift test’s final `--check`](#which-tests-need-the-whole-release) with installation code absent. The extra read-only checkout, file removal trials outside that test and comparisons between layouts are one-time proofs. Avoid a duplicate full build, a frozen list of today’s files or a second run of whole suites with imports blocked.

## Recovery

Before a journal exists, discard only the attempt’s scratch output. Afterward use the no-argument command under the same lock. If the saved inventory or bytes are damaged, stop, preserve the journal and recover from a known-good matching copy before proceeding. Never delete a pending journal to clear an error. The protocol and file format stay unchanged. No existing protocol model covers this local operation. Exercise the unchanged ordering with real processes and filesystem failures.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) need identifiable producers and enforceable dependencies. The offline build, conversion, recovery and shipping checks cover [R-06, R-07 and R-17](README.md#requirements). The import and isolation trials cover [R-12 and R-14](README.md#requirements). [02](02-boundary-trials.md) supplies the inventory and package experiments for R-04 and R-05.

## Not required and explicitly avoided

Keep [X-01–03](README.md#not-required-and-explicitly-avoided). No refresh of real boundaries, publication, format change, language rewrite, new Swift target or new RegionKit gem dependency. No CI migration or skipped checks.

## Decisions and revisions

December 26, 2026. The owner requested refinement only and chose full replay for rare stale candidates and repository-wide literal cycle checking with stronger RegionKit rules. See [Q-12, Q-27 and Q-45](README.md#questions-and-resolutions) and [the package comparison](README.md#what-can-a-ruby-package-enforce).

## Progress and execution record

- [ ] Separate conversion inputs and verify replay.
- [ ] Share the Swift sources by directory.
- [ ] Extract the offline bundle and migrate its callers.
- [ ] Split candidate preparation from installation and test recovery.
- [ ] Enforce Ruby imports, verify acceptance, review and publish.

No implementation started. [Planning trials](README.md#what-does-a-region-edit-change) are evidence for the design only.

## Refinement trigger and resume point

Refined after [05.2](05.2-offline-assembly.md#outcome). Await authorization. Start by recording the current bundle and reproducing the malformed replay with a stand-in downloader. Keep [06a](06a-command-ownership.md) separate.

## Outcome

Pending implementation and acceptance.
