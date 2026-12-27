# 06 · Build RegionKit’s catalog and outlines in Python

- Status: ready
- Depends on: [02 · Inventory and trials](02-boundary-trials.md), [04.2 · Python import checks](04.2-python-fixtures.md)
- Shared context: [Overview](README.md)

## Summary

RegionKit maintainers will regenerate the checked-in catalog, boundaries and outlines with Python alone. The app build still packages those files without running a generator.

1. **Build offline.** Use Python’s standard library and the reviewed sources for everyday edits. Only conversion needs the geographic data libraries (GIS).
2. **Catch missing outlines at export.** Keep `regions.json` as the index. Swift will still load each drawing from its own file on demand. Remove the Swift exporter and automatic reconstruction in the app. Keep zoom-dependent map detail in Swift.
3. **Protect reviewed data.** Reject stale candidates. Finish an interrupted installation even if Ruby and the original candidate are gone.

## Why change the whole command?

The [tracking verifier](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py#L265-L294) measures error on the bytes the app will read. The [offline builder](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/generate-regions.rb) must be able to encode the same polygons from the checked-in files. Today the verifier calls the same Ruby encoder as the offline builder. If only the verifier switched to a Python encoder, the two implementations could disagree about rounding or ring order.

![North American replay today crosses from Ruby to Python and back to Ruby. The proposed command, converter and polygon encoder run in one Python process.](illustrations/region-encoder.svg)

Use one Python encoder for Tiny Well-Known Binary (TWKB), the app’s polygon format. The diagram follows certification. Everyday builds skip conversion and call the encoder directly.

The builder also [compiles nine Swift files](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_artwork.rb#L11-L17) and [a command](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/ExportArtwork.swift) to calculate fixed outlines. That shares code with the app because [the loader](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionArtwork+Loading.swift#L11-L27) can rebuild missing drawings. The owner considers a missing drawing an export error. Removing this recovery path means **only the builder needs to produce fixed outlines**.

[The Python trial](README.md#can-python-generate-all-the-outlines) started with the **already converted** sources in Git. All 386 files matched byte for byte, including the index, 151 boundaries and 234 drawings. Changing the smallest drawing’s level of detail in both generators changed the same 72 files. All bytes still matched. The [47 missing raw downloads](README.md#can-replay-download-a-file) prevented us from repeating the earlier North American conversion and accuracy checks.

Some geometry math will live in both languages. Swift’s [interactive map](../../Apple/Apps/Where/WhereUI/Sources/Shared/RegionPolygonMap.swift#L83-L115) chooses detail for a moving camera. That calculation can evolve independently of the drawings we ship.

The bigger migration risk is the installer. [Python recovered a real interrupted Ruby install](README.md#can-python-finish-a-ruby-installation) in a temporary fixture. We have yet to run the full replacement command.

## What happens when a name changes?

Add a search name to [aliases.json](../../Apple/Apps/Where/RegionKit/Tools/aliases.json) for `gb`. From the root, the proposed replacement for `ruby …/generate-regions.rb` is

```sh
tool=Apple/Apps/Where/RegionKit/Tools/generate_regions.py
mise exec -- python3 -B "$tool"
mise exec -- python3 -B "$tool" --check
```

Review the generated diff. In [the trial](README.md#what-does-a-region-edit-change), only `regions.json` changed. All 385 geometry files stayed identical. You need no original downloads or GIS installation.

Suppose someone prepared a **candidate** for a boundary update **before** you added the alias. That directory contains the proposed inputs and a copy of what the app would ship. At adoption, rebuild from the candidate’s own boundaries and today’s aliases. Compare that result with the reviewed copy in the candidate. The currently installed manifest plays no part in the comparison.

The missing name makes the candidate stale even though its polygons match. Refuse installation. The owner chose full replay because boundary updates are rare. The old candidate’s `sources.lock.json` identifies the exact downloads and conversion environment. If either is unavailable, adoption waits.

With `candidate` pointing to the stale directory, `venv` to the matching GIS environment, `cache` to the original downloads and `fresh` to a new path, prepare another candidate and review it before adoption.

```sh
"$venv/bin/python" -B "$tool" --replay "$candidate/sources.lock.json" \
    --cache "$cache" --output "$fresh"
```

![An illustrative alias change before adoption requires a new review. After interruption, finish the verified installation first and then apply the new alias.](illustrations/region-release.svg)

The dividing line is the **journal**. Before changing any installed files, the installer saves a verified copy and checksums in `.region-adoption`. After an interruption, some targets may already belong to the new release. Finish that installation first. If you have since entered an unknown ID in the aliases file, regeneration will then fail. **The recovered manifest stays installed.** A check alone never resumes an installation.

## Review focus

- [Everyday commands](#which-command-owns-each-write) Can a maintainer still change an alias without installing the conversion toolchain? A shared import could make an ordinary edit require GIS.
- [Artwork](#what-does-the-app-read) What should happen if the wide Portugal watermark is missing? A single bad frame can currently erase the other frames for that region.
- [Test coverage](#which-tests-need-the-whole-release) If an export leaves out a file and its index entry, which check catches the omission?
- [Replay](#when-can-the-converter-download) Can bad lock data turn a cache read into a download? It can today.
- [Recovery](#what-if-installation-stops-partway-through) What if Ruby began the installation and the next request is invalid? Some of the original files may already have been replaced.

## Which command owns each write?

Keep the five modes of [the existing command](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L49-L90). The **release** contains [four North American files](../../Apple/Apps/Where/RegionKit/Tools/source/release). These are the tracking and display GeoJSON archives, a version 4 lock and a conversion report. The **bundle** here means the generated `regions.json` and entire `Regions/` tree. Leave the string catalog alone.

| Mode | Inputs | Result |
| --- | --- | --- |
| `--check` | Installed release and bundle | Build in temporary storage and compare. Report a pending journal without changing anything installed. |
| No arguments | Installed release | Finish any saved installation, then regenerate only the bundle. |
| `--refresh` | `--us-year`, `--us-display-year`, `--ca-year`, `--cache`, `--output` | Fetch publisher data, fill the cache and prepare a fresh candidate. |
| `--replay LOCK` | `--cache`, `--output` and the exact recorded environment | Prepare a fresh candidate using verified, read-only cache entries. |
| `--adopt DIR` | Reviewed candidate and current build inputs | Finish any saved install, then install the copied release and its matching regenerated bundle. |

Every build reads the current aliases and [separately pinned European data](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md). Only adoption or its recovery can replace the installed release. Parse help and usage before loading optional dependencies. Reject conflicting modes, missing or extra options and invalid years before any new work.

For refresh and replay invoke the same file with `"$venv/bin/python" -B "$tool" …`. The interpreter selects the environment. Retire `REGIONKIT_PYTHON` and the Ruby launcher together. Preserve execution from another directory by absolute path. Use the [existing direct-script convention](../../Tools/Testing/snapshot_shards.py#L15-L23) to locate the checkout and use qualified imports. Resolve product data from the source location, never the caller’s working directory.

### When can the converter download?

Today [the converter](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/convert_boundaries.py) passes a missing list of pins to the cache to mean “download”. A valid lock with just `inputs` changed to `null` [reached a stand-in for curl](README.md#can-replay-download-a-file). Have the parsed mode alone choose a downloader or a cache reader. Both feed the existing conversion math.

- Refresh records hashes, publishes complete cache entries and checks existing bytes before reuse.
- Replay has no downloader or cache creation path. Validate lock version, toolchain and a nonempty list of unique pins. Require the expected key, URL, size and digest for every read. Reject malformed, missing, extra or corrupt inputs with an actionable error. Compare the final lock exactly.

For either mode, require separate cache and new output locations outside RegionKit. Reject dangling links and resolve existing ancestors before checking containment. Give each attempt its own destination. Build privately beside that path. Put the four release files at the top level, build `resources/` from them and write `bundle-report.json` for size review. Keep publisher change warnings and report added, removed and reparented IDs. Installed data informs these comparisons only.

Refuse existing output at the start and recheck immediately before publishing with one rename. The caller must reserve the new path for this command. Before that rename, failure leaves no partial candidate there. Afterward a cleanup failure warrants a warning. The complete candidate stands. The size report carries no authority to install files.

[Europe](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md) keeps its separate lock, cache and explicit `--fetch`. Its ordinary replay also stays offline. Run `"$venv/bin/python" -B -m Apple.Apps.Where.RegionKit.Tools.gis.europe` from the root with the existing cache and output flags. Only European acquisition needs PyArrow. Neither European operation installs the North American release.

### What if installation stops partway through?

Keep [the installer’s ordering and journal format](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L454-L531). Wait for running commands to finish before changing launchers. The old and new filenames lock different files. Replace the launcher in one step, with no parallel entry points. On the new branch, check, regeneration and adoption all take the same exclusive lock on `generate_regions.py` opened read-only. Candidate preparation stays outside this lock.

1. **Handle the previous request.** Under the lock, `--check` refuses a pending journal and points to the no-argument command. Both the no-argument command and `--adopt` finish a pending install using step 3. Do this before inspecting new aliases or checking the new candidate path.
2. **Stage the new request.** For adoption, copy the four regular files into private staging. Validate and build from **those copies**. Compare both generated outputs by path and content against the candidate, including missing or extra geometry. Regeneration uses the installed release instead. After validation write `inventory.json` and rename the complete stage to `.region-adoption`.
3. **Finish from saved bytes.** Require exactly `resources/Regions` and `resources/regions.json` in the inventory, plus `release` for adoption. Verify every saved digest before touching any target. Ignore previous `apply-*` attempts as inputs. Replace only mismatches using fresh copies. Verify all installed digests before renaming the journal out of the way and cleaning up. Recovery needs no candidate, rendering, downloads or Ruby.

Use the existing digest for both comparisons and recovery. Hash regular files with SHA-256. For each directory hash its sorted child names, each followed by a zero byte and the child’s hexadecimal digest. Reject symlinks, unexpected file types and invalid targets. Preserve the same-filesystem staging and replacement checks.

Put replacement of these two or three targets inside the Python installer. [The shared Ruby transaction](../../Tools/file_transaction.rb) still serves agents and icons. Calling it from Python would keep Ruby on every installation path. Preserve [its guarantees](../../Tools/AGENTS.md#mutations) here without creating another general-purpose transaction library.

- Keep backups through commit. On a failed write restore the prior targets and leave the verified journal for a retry. If rollback fails, keep the recovery material and report both errors and paths.
- After commit, warn on cleanup failure. Never roll back a committed release. On an interruption, the next writer uses step 3 again.
- The lock protects cooperating commands. Unrelated readers may see individual replacements. This design makes no new power-loss guarantee.

## Where should the code live?

Keep a checkout-local Python package in [RegionKit](../../Apple/Apps/Where/RegionKit). All consumers live here. A separate installation would add setup to an offline command. Keep [the module’s existing rules](../../Apple/Apps/Where/RegionKit/AGENTS.md) for data, accuracy and the app’s Swift dependencies.

| Proposed owner under `Tools/` | Responsibility and allowed local dependencies |
| --- | --- |
| `generate_regions.py` | Parse, lock and dispatch. Check through `bundle` alone. Load `candidate` or `installer` only for the selected request. |
| `candidate.py` | Use the chosen North American converter and `bundle` to prepare and report a candidate. No installer. |
| `installer.py` | Own staging, regeneration, adoption, replacement and recovery. May use `bundle`. No conversion. |
| `bundle/__init__.py` and private helpers | Build the catalog, boundaries and drawings in a fresh directory. Validate, inventory and compare. Depend only on `release_format` and `tiny_wkb` locally. No writes to installed paths. |
| `gis/` | Convert North America, verify tracking and prepare Europe. Share data functions and the same `tiny_wkb` and format definitions. Keep European work independent of the North American adapter and Canadian topology. |
| `release_format.py` and `tiny_wkb.py` | Separate leaves. One defines file names, product years, membership and ordering. The other encodes polygons and decodes coordinate lists at seven decimal places. Neither imports another local owner. |

Pass the builder the RegionKit input root, a release directory and an unused output path. Get validated release information back for reporting. The caller owns staging and disposal. Keep [the current checks](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L150-L322) for provenance, source pins, Canadian topology, members, tracking certificates and catalog consistency. Validate actual JSON types and finite values. In Python, `True` can pass an integer check. Reject it for a byte count and reject `1` for a Boolean flag.

Preserve closed rings, coordinate bounds, precision and deltas across rings. Check tracking against the decoded bytes. Keep North America’s 25 m cap, Europe’s zero bound and the [European seam, probe, notice and distribution rules](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md). Validate the explicit European order against the pinned membership. Iterating the lock would put Switzerland third instead of France. A new country needs an intentional position, verified data and app credit.

Move [the Python decoder](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py#L201-L234) into `tiny_wkb.py`. Return plain rings, keeping exterior and hole membership. Only GIS converts them into Shapely objects. The offline drawing code reads the same staged bytes using the same decoder. Leave tracking accuracy calculations in GIS.

Validate staged TWKB against [Swift’s reader](../../Apple/Apps/Where/RegionKit/Sources/TinyWKB.swift#L27-L92). Require the two-byte header, at most five bytes per encoded integer, positive polygon and ring counts that fit the remaining data, at least three vertices per ring, in-range coordinates and no trailing bytes. [A six-byte count](README.md#can-python-generate-all-the-outlines) passed today’s Python reader but failed in the app’s decoder.

### What should Python lint reject?

Extend [the existing Python check](../../Tools/Architecture/python_imports.py) and [Import Linter contracts](../../.importlinter) to `Apple.Apps.Where.RegionKit.Tools` alongside `Tools`. Include both roots when comparing Git’s tracked and unignored Python files to Grimp and checking module and sibling-package cycles. Use relative imports within packages and qualified imports from scripts and tests. Keep package initializers free of startup work.

Enforce the table, including new helpers. Require callers, including tests, to use the public bundle entry. Permit the format definitions where needed across owners. Keep the command and offline paths standard-library only outside the allowed local imports. Only GIS may import the conversion libraries in production. Allow PyArrow only for Europe’s optional fetch. Reject unassigned modules, imports of the executable from production code, bare sibling imports and dependencies on tests. Keep checkout imports literal. [The trial](README.md#can-the-existing-checks-cover-a-product-package) also exposed limits. Static analysis cannot prove an import runs at the right time, that every symbol exists or which files Swift will read.

## What does the app read?

Take the stamp on a New York card. Python reads the staged `us-NY/display/full.twkb` and generates the three outlines below. It records the sizes and their **frame** in [`regions.json`](../../Apple/Apps/Where/RegionKit/Sources/Resources/regions.json). The frame describes which part of the world the drawing covers. Compute it before simplifying, so dropping a small island never recenters the remaining land or moves a visit dot.

![New York at the same scale. The watermark retains 290 points, the stamp 124 and the border 33.](illustrations/region-outlines.svg)

The stamp asks for `small`. Swift reads its frame from the index and opens only `Regions/us-NY/display/small.twkb`. The [index is 56,670 bytes](README.md#can-python-generate-all-the-outlines). Keeping the 436,969 bytes of reduced drawings separate lets a search by name load no coordinates.

### What must the exporter guarantee?

Make the required views explicit in the Python builder. Each of the 77 loggable regions needs `medium` for watermarks, `small` for stamps and ordinary picker icons, and `micro` for borders. Three extra files bring today’s total to 234.

| When | Which land to show |
| --- | --- |
| Hawaii picker | `small-main-islands` keeps whole polygons reaching 161° W or farther east. The stamp still shows the complete chain. |
| Portugal and Spain | Standard views keep whole polygons reaching 11° W or farther east. If any supplied visit lies west of that line, Swift requests `medium-wide` with all the islands. |
| Other standard views | Use all display components. Grouping countries and `.other` have no drawings. |

Keep the [current framing and detail](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionArtwork.swift#L9-L44). Account for the antimeridian. Use 1/600, 1/240 and 1/60 for medium, small and micro. The two scales serve different purposes.

1. Use the longest projected side of the **original frame** to exclude tiny exterior parts. Keep this frame for the index and use it again to filter tiny holes after simplification.
2. [Recompute the scale](../../Apple/Apps/Where/RegionKit/Sources/RegionGeometrySimplifier.swift#L17-L25) from the **surviving exteriors** to simplify each closed ring as two arcs. Keep winding, polygon membership and point order. Group sizes with equal original frames in the current order and retain unrounded frame values. [Using the original for both steps](README.md#can-python-generate-all-the-outlines) changed 32 files in the trial.

**Validate what the app needs.** Derive the required names from the region and its supported views before generating any files. Check the staged index and files against those requirements. A loop over the files that happen to exist misses an absent file if its index entry is also gone. Reject missing, duplicate, unsafe or unexpected names, including `full` as a reduced name. Require one valid [projection](../../Apple/Apps/Where/RegionKit/Sources/RegionArtworkProjection.swift#L19-L33) per size and a readable, nonempty polygon file. Verify the exact inventory of the generated tree. Ignore unrelated installed resources such as `Localizable.xcstrings`. Fail before publishing a candidate or installing anything.

### What if a drawing is missing on a device?

A bad wide frame for Portugal currently [discards the entire list of frames](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionCatalog.swift#L32-L48). [Decode valid frames independently](README.md#can-python-generate-all-the-outlines). Preserve the public node’s `Hashable` and `Sendable` conformances. Report failure at lookup. A missing, ambiguous or damaged frame must leave tracking, search and unrelated drawings usable. When a requested frame or file fails, [RegionKit](../../Apple/Apps/Where/RegionKit/Sources/RegionArtwork+Loading.swift) logs the [existing fault](../../Apple/Apps/Where/RegionKit/Sources/RegionGeometryCatalog.swift#L42-L56) with restricted details, asserts in debug and returns no artwork in release. Remove the [warning about rebuilding](../../Apple/Apps/Where/RegionKit/Sources/Logging/RegionGeometryCatalogLog.swift). Never open the full boundary to repair a reduced view.

[WhereUI](../../Apple/Apps/Where/WhereUI/Sources/Primary/RegionOutlinePathCache.swift) caches only successful path and projection pairs. Omit a failed watermark and its dots together. Preserve existing generic symbols where the view already uses one for an absent shape. Remove the obsolete simplification diagnostic. Cancellation and `.other` remain ordinary, silent cases.

An explicit `.full` request still reads original display geometry, including the preferred Iberian framing and holes. Keep the original geometry and tracking error policies. Keep [the Swift simplifier](../../Apple/Apps/Where/RegionKit/Sources/RegionGeometrySimplifier.swift) for interactive maps. No app build runs Python.

## Which tests need the whole release?

**One Python check rebuilds it.** Run `mise exec -- python3 -B Apple/Apps/Where/RegionKit/Tools/generate_regions.py --check` in [Repository tools](../../.github/workflows/ci.yml#L79-L104) in place of [the Ruby full-build test](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/Tests/Commands/generate_regions_test.rb#L67-L78). A valid New York polygon under California’s filename [passes structural validation](README.md#can-python-generate-all-the-outlines). Rebuilding catches the wrong bytes. Keep this check explicit in CI so ordinary unit tests can work in small temporary checkouts. It needs no Swift compiler, GIS packages or extra Mac job.

**Swift checks the shipped files as a consumer.** Replace [the regeneration and recovery assertions](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tests/RegionArtworkTests.swift) with coverage of the requests the app actually makes. For every loggable region, exercise the three standard sizes, picker and local and distant watermarks. Compare the distinct requested names to the index. Load each drawing, check its frame against the original unsimplified extent and verify the special choices. Preserve [WhereUI’s independent geography checks](../../Apple/Apps/Where/WhereUI/Tests/RegionOutlinePathCacheTests.swift), including Long Island, Hawaii, consistent placement and offshore points. A change to map zoom should never require changing the exported files.

Keep the missing and damaged file cases at the throwing read boundary. Prove a rejected read cannot yield a reconstructed path. Use [the tracking test](../../Apple/Apps/Where/RegionKit/Tests/RegionCatalogTests.swift#L215-L234) with a damaged wide frame beside a valid frame. Verify the public diagnostic and release behavior during the switch without disabling production assertions in the test suite.

**Keep both Python suites focused.**

- [Ordinary tool tests](../../Tools/Testing/tool_tests.py) discover `Tools/Tests/Commands` under RegionKit. Exercise real geometry on small fixtures. The [hierarchy cases](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/Tests/Commands/generate_regions_test.rb) have too few regions to pass release validation. Expose a pure operation over ordered features and aliases through `bundle` for the builder and these tests. Substitute only external conversion for command tests. Keep real staging, output checks and recovery.
- Move the three converter suites to `Tools/Tests/GIS`. Narrow [CI discovery](../../.github/workflows/ci.yml#L95-L100) to that directory to prevent duplicate runs. Test the public launcher through the real North American adapter with a recording replacement for `curl`. With a matching toolchain and null pins, replay must fail before any fetch. Explicit refresh must reach the recorder.

Give temporary checkouts a `.git` marker so the absolute launcher can resolve imports. Copy owned directories, avoiding lists of helpers. Build each candidate at a fresh path. Use [the drift test’s last successful check](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/Tests/Commands/region_release_test.rb#L46-L61) without candidate, installer or GIS code. This catches an eager import without running the whole suite twice.

## Implementation order

Start on the existing stack branch. Use one verified commit per step. Follow the [tools contract](../../Tools/AGENTS.md), [test guidance](../../.agents/references/test-design.md) and [running instructions](../../.agents/skills/running-tests/SKILL.md). Keep the working command and its tests usable between steps.

1. **Make replay cache-only.** Fix the malformed-lock failure at the current Python boundary. Separate acquisition and replay and test both with a recording downloader. Keep the algorithms and lock format.
2. **Separate the GIS suite.** Put conversion behind Python calls in `gis/`. Extract shared data functions. Keep the current converter entry for Ruby until step 4. Adjust both adapters’ paths to the Ruby encoder and `europe.json`. Update [Europe’s command](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md) and [download page](../../Apple/Apps/Where/RegionKit/Tools/source/europe/README.md). Narrow GIS discovery in CI, the [workflow test](../../Tools/CI/Tests/test_ci_workflows.py) and [maintainer instructions](../../Apple/Apps/Where/RegionKit/README.md) before adding ordinary Python cases.
3. **Reproduce the bundle privately.** Implement the Python leaves and public bundle operations with private artwork helpers. Port the generator cases and check discovery alongside the Ruby suites. Compare every path, frame and byte before removing Swift generation. Leave the Ruby command as the only installed writer and save an interrupted Ruby install for step 4.
4. **Switch the command once.** Connect conversion, candidate preparation and installation to the tested Python code. Port the remaining cases, interrupt the real replacement path and prove recovery across the switch. Replace the launcher, lock and [operator instructions](../../Apple/Apps/Where/RegionKit/README.md#regenerating) together. Replace the Ruby full-build comparison with the explicit `--check` and update its workflow guard and [test inventory](../../Tools/README.md#testing). Remove the old converter entry, four Ruby source files, two Ruby suites and `ExportArtwork.swift`. Update [local guidance](../../Apple/Apps/Where/RegionKit/AGENTS.md), Europe notes and links to the [old layout](inventory.md#what-is-actually-tangled). Check callers, examples and diagnostics.
5. **Make Swift a reader.** Replace [reconstruction](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionArtwork.swift#L105-L137) with the on-demand and explicit full-detail paths above. Remove unused size enumeration, tolerances and filtering helpers. Preserve interactive simplification. Isolate damaged frames. Update logging, the cache, consumer tests, [WhereUI documentation](../../Apple/Apps/Where/WhereUI/README.md#per-region-styling) and RegionKit guidance together.
6. **Enforce the boundaries.** Update the Python checker, rule catalog in [Tools](../../Tools/README.md) and [mutation tests](../../Tools/Architecture/Tests/python_imports.py) together. Include a minimal second root in the test checkout. Keep the existing lint command and job. [06a](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands) owns the repository-wide Ruby cycle check.

## Acceptance and verification

Run from the repository root on a Mac with [pinned tools](../../.mise.toml) and [Xcode](../../.xcode-version). Use [CI’s setup](../../.github/workflows/ci.yml) for `mise exec -- npm ci` and `BUNDLE_PATH=vendor/bundle BUNDLE_FROZEN=true mise exec -- bundle install`. Other tool suites still need those installations. Run relevant checks at each step. The final commands assume the new layout.

```sh
tools=Apple/Apps/Where/RegionKit/Tools
venv="$(mktemp -d)/gis"
mise exec python@3.12 -- python -m venv "$venv"
"$venv/bin/python" -m pip install --only-binary=:all: -r "$tools/requirements-boundaries.txt"
mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests "$tools/Tests/GIS"
mise exec -- python3 -B "$tools/generate_regions.py" --check
mise exec -- python3 -B -m Tools.Testing.tool_tests
mise exec -- npm run lint
mise exec -- npm run test:lint
mise exec ruby -- ./sync-agents --check
./swiftformat --lint
./ide --no-open
./test --architecture-only
./test RegionKitTests
./test --only WhereTests/WherePackagingTests --only WhereUITests/PrimaryRegionSelectionModelTests \
    --only WhereUITests/RegionOutlinePathCacheTests --only WhereUITests/RegionArtworkProjectionTests \
    --only WhereUITests/RegionArtworkModelTests --only WhereUITests/RegionArtworkTaskTests
```

Use disposable checkouts for edits, adoption and interruption. Compare behavior against the 17 existing command cases and 17 GIS cases. [Retain tests by the failures they catch](README.md#which-checks-should-survive-a-trial).

| Acceptance | What distinguishes success from failure |
| --- | --- |
| Offline output | From elsewhere, check a read-only checkout with spaces and Unicode in its path, without Ruby, Swift or GIS. Build separately without installed resources. Match every shipped path and byte. Detect a changed alias or swapped drawing without repair. Reject malformed rings, changed pins and damaged certificates. |
| Artwork export | Omit both a required drawing and its index entry, including a special variant. Reject a duplicate size, a bad frame, a polygon count encoded in six bytes, a truncated drawing or an extra file. Leave the installed data intact and publish no incomplete candidate. Exercise the real Python check in CI. |
| Replay and review | Exercise `--refresh` and `--replay` through the North American adapter with the recording `curl`. Check verified hits, empty or duplicate pins, missing or damaged bytes, unexpected URLs and unused pins. Failed replay must leave the cache untouched and publish nothing. Reject a dangling link or a destination created while conversion runs. Compare successful candidates for the same fixture. An old candidate after an alias edit must fail without changing installed files. |
| Installation | Block all three participating modes behind a held lock. Edit a candidate after the private copy. Interrupt both old and new installers after one replacement and remove the candidate. Check must leave everything untouched. Regeneration and adoption must finish the saved install before reporting invalid aliases or a missing new candidate. Damage the last staged target and confirm no replacement starts. Exercise failed writes, rollback and cleanup. |
| Dependencies and discovery | Reject a module cycle, a package-only cycle, a missing source, a private import, a new bundle helper importing the installer or GIS and an installer importing conversion. Accept a legitimate helper. With `swiftc` unavailable, both Python suites and the direct check must pass. Inject a failure into each suite and confirm its intended runner catches it. |
| Shipping consumers | Preserve IDs, order, search, credit, both boundary roles and all views. Exercise [runtime](../../Apple/Apps/Where/RegionKit/Tests), [picker](../../Apple/Apps/Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift), [packaging](../../Apple/Apps/Where/App/Tests/WherePackagingTests.swift) and [backup upgrades](../../Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb). Leave shipped files and pins unchanged. |
| Device faults | Damage just Portugal’s wide view in a disposable build. Observe a restricted fault and debug assertion on request. In release omit that watermark and its dots. Verify tracking and the ordinary stamp still work and no replacement geometry loads. Check separate full detail, `.other` and cancellation paths. |

Historical replay has stricter prerequisites than the GIS tests. With the exact [locked toolchain](../../Apple/Apps/Where/RegionKit/Tools/source/release/sources.lock.json) including Python 3.12.14 and all 47 raw downloads, run `--replay` into a fresh directory. Compare the four release files and generated bundle. If unavailable, record the gap. Never fetch replacements, relax the lock or claim a complete replay. If Europe’s 21 cache entries are available, replay without Ruby, the North American adapter or Canadian topology and compare all 23 generated files. Introduce a European import of the North American converter and require lint to fail.

Keep command behavior, recovery failures, consumer checks, rule mutations and one full regeneration in CI. Retire the old-to-new comparison, cross-language interruption, injected discovery failures and extra read-only checkout after migration. No second suite with blocked imports or permanent byte comparison between Swift and Python implementations.

## Recovery

Before a journal exists, discard only the failed attempt’s scratch output. Afterward use the no-argument command under the same lock. Preserve a damaged journal and recover from a known-good matching copy. Never delete it to clear an error. Finish outstanding work before switching branches in either direction. The ordering stays the same. No existing protocol model covers this operation. Test the on-disk protocol with real processes and injected failures.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) need identifiable producers and enforceable dependencies. The offline build, conversion, recovery and shipping checks cover [R-06, R-07 and R-17](README.md#requirements). The import and isolation trials cover [R-12 and R-14](README.md#requirements). [02](02-boundary-trials.md) supplies the inventory and package experiments for R-04 and R-05.

## Not required and explicitly avoided

Keep [X-01–03](README.md#not-required-and-explicitly-avoided). No live acquisition or publication, format change, interactive map redesign, new target, distributable Python package or compatibility launcher. No general Ruby migration, CI provider changes or skipped checks.

## Decisions and revisions

December 26, 2026. The [first proposal](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md) retained Ruby. The owner requested Python and moved the Ruby check to 06a. The first Python proposal still compiled Swift. After reviewing [the drawing trial](README.md#can-python-generate-all-the-outlines), the owner chose a complete Python build, indexed outlines and no runtime repair. This removes the need for a separate rendering suite. Keep full replay for stale candidates. See [Q-12, Q-27 and Q-45–48](README.md#questions-and-resolutions).

## Progress and execution record

- [ ] Make replay cache-only.
- [ ] Separate conversion and the GIS suite.
- [ ] Reproduce the offline bundle in Python.
- [ ] Switch both converters, command, installer and tests.
- [ ] Simplify Swift consumption and isolate drawing failures.
- [ ] Enforce imports, verify acceptance, review and publish.

No implementation started. [Temporary trials](README.md#can-one-python-writer-serve-both-builds) are planning evidence only.

## Refinement trigger and resume point

Refined after [05.2](05.2-offline-assembly.md#outcome). Await authorization. Begin by recording the shipped files and reproducing the malformed replay with a stand-in downloader.

## Outcome

Pending implementation and acceptance.
