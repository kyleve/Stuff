# 06 · Build RegionKit’s catalog and outlines in Python

- Status: complete
- Depends on: [02 · Inventory and trials](02-boundary-trials.md), [04.2 · Python import checks](04.2-python-fixtures.md)
- Shared context: [Overview](README.md)

## Summary

RegionKit maintainers regenerate the checked-in catalog, boundaries and outlines with [Python alone](#outcome). The app build still packages those files without running a generator.

1. **Use one local command.** `./regions` shows help. `generate` and `check` need only Python’s standard library and reviewed files. Reserve geographic data libraries (GIS) for conversion.
2. **Catch missing outlines at export.** Keep `regions.json` as the index. Swift loads each drawing from its own file on demand. It no longer generates fixed outlines or repairs them on the device. Swift still handles zoom on interactive maps.
3. **Keep recovery explicit.** Reject stale candidates. After an interruption, `./regions recover` starts the install over with the new files the interrupted command prepared. It stops there. Request any later changes separately.

## Why change the whole command?

The [tracking verifier](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py#L265-L294) measures error on the bytes the app will read. The [offline builder](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/generate-regions.rb) must be able to encode the same polygons from the checked-in files. Before 06 the verifier called the same Ruby encoder as the offline builder. If only the verifier switched to a Python encoder, the two implementations could disagree about rounding or ring order.

![North American replay used to cross from Ruby to Python and back to Ruby. The command, converter and polygon encoder run in one Python process.](illustrations/region-encoder.svg)

Both paths now use [one Python encoder](../../Apple/Apps/Where/RegionKit/Tools/tiny_wkb.py) for Tiny Well-Known Binary (TWKB), the app’s polygon format. The diagram follows certification. Everyday builds skip conversion and call the encoder directly.

The former builder also [compiled nine Swift files](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_artwork.rb#L11-L17) and [a command](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/ExportArtwork.swift) to calculate fixed outlines. That shared code with the app because [the loader](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionArtwork+Loading.swift#L11-L27) could rebuild missing drawings. The owner considers a missing drawing an export error. Removing this recovery path means **only the builder needs to produce fixed outlines**.

[The Python trial](README.md#can-python-generate-all-the-outlines) started with the **already converted** sources in Git. All 386 files matched byte for byte, including the index, 151 boundaries and 234 drawings. Changing the smallest drawing’s level of detail in both generators changed the same 72 files. All bytes still matched. The [47 missing raw downloads](README.md#can-replay-download-a-file) prevented us from repeating the earlier North American conversion and accuracy checks.

Some geometry math lives in both languages. Swift’s [interactive map](../../Apple/Apps/Where/WhereUI/Sources/Shared/RegionPolygonMap.swift#L83-L115) chooses detail for a moving camera. That calculation can evolve independently of the drawings we ship.

The [former command](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L71-L89) also mixed two operations. With no arguments it could finish an interrupted installation, then fail on a new alias. The new command gives the saved installation its own action.

## What happens when a name changes?

Start with a routine edit. Add a search name for `gb` in [aliases.json](../../Apple/Apps/Where/RegionKit/Tools/aliases.json). From the repository root, enter the module and run the proposed commands.

```sh
cd Apple/Apps/Where/RegionKit
./regions generate
./regions check
```

Review the generated diff. In [the trial](README.md#can-python-generate-all-the-outlines), only `regions.json` changed. All 385 geometry files stayed identical. You need no original downloads or GIS installation. Running `./regions` by itself shows help and leaves the checkout untouched.

Now suppose the same edit happens during a North American update. The **candidate** is a directory you review before installing. It contains the proposed source release and a copy of the generated files. Just before replacing anything, the installer saves a private copy of the verified **new files** in `.region-adoption`. This directory is the **journal**.

![An illustrative alias edit makes a candidate stale before adoption. After interruption, recover installs the approved new release in full. A separate generate applies the edit.](illustrations/region-release.svg)

**Before installation**, `./regions north-america adopt DIR` rebuilds from the candidate’s own boundaries and today’s aliases. It compares the result with the reviewed files in the candidate. The new name is missing there, even though the polygons match. Reject the stale candidate without touching the installed release.

Boundary updates are rare. The owner chose full replay and a new review. From RegionKit, set `candidate` to the stale directory and `venv` to the matching GIS environment. Use a new directory of your own for each run.

```sh
work="$(mktemp -d)" &&
PATH="$venv/bin:$PATH" ./regions north-america replay \
    "$candidate/sources.lock.json" --output "$work/replay"
```

Use `--cache DIR` if the original downloads live elsewhere. If the recorded environment or downloads are unavailable, adoption waits. Review the new candidate before running `./regions north-america adopt "$work/replay"`.

**After interruption**, the checkout might have new polygons beside the old index. Run `./regions recover` to install the approved new polygons, index and source release together. This completes the update. A separate `./regions generate` adds the new alias. If the alias is invalid, the recovered catalog remains installed.

## Review focus

- [Command choices](#which-command-owns-each-write) Can a maintainer tell which commands can download data or replace checked-in files?
- [Artwork](#what-does-the-app-read) What should happen if the wide Portugal watermark is missing? Check the ordinary stamp and offshore tracking as well.
- [Test coverage](#which-tests-need-the-whole-release) If an export leaves out a file and its index entry, which check catches the omission?
- [Replay](#when-can-the-converter-download) Can bad lock data turn a cache read into a download? Check the malformed lock case.
- [Recovery](#what-if-installation-stops-partway-through) If the old sources have moved aside, what can we safely discard? Deleting the whole journal can leave nothing to regenerate from.

## Which command owns each write?

Use one executable at `Apple/Apps/Where/RegionKit/regions`. This replaces [the Ruby entry point](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L49-L90) and [Europe’s separate script](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/europe.py#L220-L239). There is no new repository-root command.

The **bundle** means `regions.json` and the entire `Regions/` tree. The **North American release** consists of [four files](../../Apple/Apps/Where/RegionKit/Tools/source/release), the tracking and display GeoJSON archives, a version 4 lock and a conversion report. Leave `Localizable.xcstrings` alone. Every new bundle uses the current aliases and [separately pinned European data](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md). Only adoption or its recovery can replace the installed North American release.

| From RegionKit, after `./regions` | What the action does |
| --- | --- |
| No arguments or `--help` | Show help. No setup, lock or writes. |
| `check` | Rebuild in temporary storage and compare. Leave installed files untouched. |
| `generate` | Rebuild and install only the bundle from the checked-in release, European data and aliases. |
| `recover` | Install the complete saved update offline. If none is pending, report that and succeed. |
| `north-america refresh` | Fetch dated publisher data and build a new candidate. Require `--us-year`, `--us-display-year` and `--ca-year`. |
| `north-america replay LOCK` | Build a new candidate from verified cached inputs using the given lock and its exact toolchain. |
| `north-america adopt DIR` | Validate the reviewed candidate, then install its copied release and matching regenerated bundle offline. |
| `europe fetch` | Fetch only the reviewed rows pinned in [europe.json](../../Apple/Apps/Where/RegionKit/Tools/europe.json). Build a separate European data directory. |
| `europe replay` | Reproduce that directory from verified cached rows without downloading anything. |

The four conversion actions are the two replays, `refresh` and `fetch`. Each requires `--output DIR` and accepts `--cache DIR`. Default to `~/.cache/regionkit-boundaries` for North America and its `europe/` child for Europe. An override names the exact directory for that action. Interpret relative paths from the caller. Find product files relative to the executable.

For a new North American release, choose the publisher years separately. These are the dates in the [current instructions](../../Apple/Apps/Where/RegionKit/README.md#regenerating). The following example assumes the same GIS setup as replay.

```sh
work="$(mktemp -d)" &&
PATH="$venv/bin:$PATH" ./regions north-america refresh \
    --us-year 2026 --us-display-year 2025 --ca-year 2026 --output "$work/candidate"
```

The same command works from another directory by path. Use the current `python3` on `PATH`. Only conversion requires the GIS environment and only `europe fetch` needs PyArrow. Retire `REGIONKIT_PYTHON`. Reject unknown actions, conflicting or incomplete arguments and invalid years before loading optional packages or touching files. No legacy flags or alternate entry points.

### When can the converter download?

Only `north-america refresh` and `europe fetch` can download. Previously [a missing list of pins](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/convert_boundaries.py#L156-L185) meant “download”. A lock with `inputs` changed to `null` [reached a stand-in for curl](README.md#can-replay-download-a-file) during replay. Only the parsed action chooses a downloader or a cache reader.

- **Before acquisition**, check that the cache and new output are separate and outside RegionKit. Resolve existing ancestors, reject dangling links and refuse existing output. [The old European fetch](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/europe.py#L220-L235) could write the cache before noticing an occupied destination.
- **During acquisition**, record hashes and verify existing bytes before reuse. Publish only complete, verified cache entries. Reject linked or corrupt entries. Both replays must read verified bytes without creating or writing a cache. For North America check the lock version, toolchain, nonempty unique pins, keys, URLs, sizes and digests. Reject extra or missing pins and compare the final lock exactly.
- **At publication**, build privately beside the requested destination. The caller reserves that name for this run. Check again just before the final rename. If the destination has appeared, leave it alone and stop. As in [Pages assembly](05.2-offline-assembly.md#progress-and-execution-record), a check followed by rename assumes exclusive use during that final step. Earlier failures leave no partial output. Warn on any cleanup failure after publication.

Each North American candidate contains the four release files at its root, a `resources/` tree generated from them and a `bundle-report.json` for size review. Preserve warnings about changed publisher bytes and report added, removed and reparented IDs. Installed data informs only those comparisons. Reports never authorize installation. [Europe](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md) retains its independent source pins, notice and review process. Neither European action installs data.

### What if installation stops partway through?

**Start the install again from the saved new files.** We [interrupted adoption](README.md#what-can-recovery-throw-away) just after the installer moved the old release aside. Deleting the journal then would discard both the new release and the backup. We can safely ignore how far the last attempt got.

Wait for running commands to exit before replacing the Ruby launcher. It locks a different file. After the switch, take one exclusive lock on `regions` opened read-only. Check for the journal **under the lock**. Hold it through `check`, `generate`, `north-america adopt` or `recover`. Help and European preparation do not use installed data.

| State | Behavior under the lock |
| --- | --- |
| No journal | Proceed with the requested action. `recover` reports nothing pending and exits successfully. |
| Pending install | `check`, `generate` and `north-america adopt` stop before looking at today’s inputs. Exit unsuccessfully and point to `./regions recover`. Only `recover` may restart that saved install. |
| Damaged, linked or inaccessible journal | Stop without replacing or deleting anything. Identify the failing path and preserve the evidence. Only actual absence counts as clean. |

For North American preparation, capture the installed lock and catalog used for change reports together while clean. Read a supplied replay lock at this point too. Refuse pending work with the same recovery instruction. Release the lock before conversion. No network request should hold the install lock.

Use [the existing journal format](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L454-L531) and one routine to install a verified set.

1. **Prepare once.** For `generate`, build from the installed sources. For adoption, copy the four regular files into private staging, validate and build from those copies and compare both generated outputs against the candidate by path and content. Write `inventory.json` and rename the complete stage to `.region-adoption`. Recovery skips this step.
2. **Install from the beginning.** Require exactly `resources/Regions` and `resources/regions.json` in the inventory, plus `release` for adoption. Verify all saved targets first. Make new working copies and replace every listed target, even one that already matches. A live target can be absent after interruption. A missing saved target is an error. Never infer progress from a previous `apply-*` directory.
3. **Finish.** Verify all installed digests. Rename the journal aside and clean it up, including old attempts. If the process stops before retirement, `recover` repeats step 2. After retirement another `recover` has nothing to do.

Use the existing digest for both comparisons and recovery. Hash regular files with SHA-256. For each directory hash its sorted child names, each followed by a zero byte and the child’s hexadecimal digest. Reject symlinks, unexpected file types and invalid targets. Preserve the same-filesystem staging and replacement checks.

Put replacement of these two or three targets inside the Python installer. [The shared Ruby transaction](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/file_transaction.rb) still serves agents and icons. Calling it from Python would keep Ruby on every installation path. Preserve [its guarantees](../../Tools/AGENTS.md#mutations) here without creating another general-purpose transaction library.

- Keep backups through commit. On a failed write restore the prior targets and leave the verified journal for a retry. If rollback fails, keep the recovery material and report both errors and paths.
- After commit, warn on cleanup failure. Never roll back a committed release.
- The lock protects cooperating commands. Unrelated readers may see individual replacements. This design makes no new power-loss guarantee.

## Where should the code live?

Keep a checkout-local Python package in [RegionKit](../../Apple/Apps/Where/RegionKit). All consumers live here. A separate installation would add setup to an offline command. Keep [the module’s existing rules](../../Apple/Apps/Where/RegionKit/AGENTS.md) for data, accuracy and the app’s Swift dependencies.

Keep `regions` beside `Tools/`. A two-line launcher lets [ShellCheck](../../shellcheck) cover the shell and Python import checks cover the command in a `.py` file. Start with `#!/bin/sh`. As in [`./snapshot-shards`](../../snapshot-shards), use `exec` to preserve the caller’s working directory, arguments, streams, signals and exit status.

```sh
exec python3 -IB "${0%/*}/Tools/command.py" "$@"
```

Use the [direct-script convention](../../Tools/Testing/snapshot_shards.py#L15-L23) to locate the nearest checkout from the script and import through `Apple.Apps.Where.RegionKit.Tools`. Support worktree `.git` files. `-I` keeps ambient Python paths out. `-B` avoids writing bytecode. Set the parser name to `regions` so help and errors use the public name.

| Owner under `Tools/` | Responsibility and allowed local dependencies |
| --- | --- |
| `command.py` | Parse subcommands, acquire the lock, check for pending work and dispatch. Use `bundle` for checks, `candidate` for North American preparation, `gis.europe` for European preparation and `installer` for writes. Import only what the request needs. |
| `candidate.py` | Use the chosen North American converter and `bundle` to prepare and report a candidate. No installer. |
| `installer.py` | Stage and install a bundle or reviewed release. Reuse the same replacement operation for recovery. Load `bundle` only for new work. No conversion. |
| `bundle/__init__.py` and private helpers | Build the catalog, boundaries and drawings in a fresh directory. Validate, inventory and compare. Depend only on `release_format` and `tiny_wkb` locally. No writes to installed paths. |
| `gis/` | Convert North America, verify tracking and prepare Europe. Share data functions and the same `tiny_wkb` and format definitions. Keep European work independent of the North American adapter and Canadian topology. |
| `release_format.py` and `tiny_wkb.py` | Separate leaves. One defines file names, product years, membership and ordering. The other encodes polygons and decodes coordinate lists at seven decimal places. Neither imports another local owner. |

Pass the builder the RegionKit input root, a release directory and an unused output path. Get validated release information back for reporting. The caller owns staging and disposal. Keep [the current checks](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L150-L322) for provenance, source pins, Canadian topology, members, tracking certificates and catalog consistency. Validate actual JSON types and finite values. In Python, `True` can pass an integer check. Reject it for a byte count and reject `1` for a Boolean flag.

Preserve closed rings, coordinate bounds, precision and deltas across rings. Check tracking against the decoded bytes. Keep North America’s 25 m cap, Europe’s zero bound and the [European seam, probe, notice and distribution rules](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md). Validate the explicit European order against the pinned membership. Iterating the lock would put Switzerland third instead of France. A new country needs an intentional position, verified data and app credit.

Move [the Python decoder](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py#L201-L234) into `tiny_wkb.py`. Return plain rings, keeping exterior and hole membership. Only GIS converts them into Shapely objects. The offline drawing code reads the same staged bytes using the same decoder. Leave tracking accuracy calculations in GIS.

Validate staged TWKB against [Swift’s reader](../../Apple/Apps/Where/RegionKit/Sources/TinyWKB.swift#L27-L92). Require the two-byte header, at most five bytes per encoded integer, positive polygon and ring counts that fit the remaining data, at least three vertices per ring, in-range coordinates and no trailing bytes. [A six-byte count](README.md#can-python-generate-all-the-outlines) passed the old Python reader but failed in the app’s decoder.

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
2. [Recompute the scale](../../Apple/Apps/Where/RegionKit/Sources/RegionGeometrySimplifier.swift#L17-L25) from the **surviving exteriors** to simplify each closed ring as two arcs. Preserve polygon membership and source vertex order. A thin island that simplifies to a triangle can change signed area even in that order. Reversing the ring would change shipped bytes. Group sizes with equal original frames in the current order and retain unrounded frame values. [Using the original for both steps](README.md#can-python-generate-all-the-outlines) changed 32 files in the trial.

**Validate what the app needs.** Derive the required names from the region and its supported views before generating any files. Check the staged index and files against those requirements. A loop over the files that happen to exist misses an absent file if its index entry is also gone. Reject missing, duplicate, unsafe or unexpected names, including `full` as a reduced name. Require one valid [projection](../../Apple/Apps/Where/RegionKit/Sources/RegionArtworkProjection.swift#L19-L33) per size and a readable, nonempty polygon file. Verify the exact inventory of the generated tree. Ignore unrelated installed resources such as `Localizable.xcstrings`. Fail before publishing a candidate or installing anything.

### What if a drawing is missing on a device?

A bad wide frame for Portugal once [discarded the entire list of frames](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionCatalog.swift#L32-L48). [Decode valid frames independently](README.md#can-python-generate-all-the-outlines). Preserve the public node’s `Hashable` and `Sendable` conformances. Report failure at lookup. A missing, ambiguous or damaged frame must leave tracking, search and unrelated drawings usable. When a requested frame or file fails, [RegionKit](../../Apple/Apps/Where/RegionKit/Sources/RegionArtwork+Loading.swift) logs the [existing fault](../../Apple/Apps/Where/RegionKit/Sources/RegionGeometryCatalog.swift#L42-L56) with restricted details, asserts in debug and returns no artwork in release. The old rebuild warning is gone. Never open the full boundary to repair a reduced view.

[WhereUI](../../Apple/Apps/Where/WhereUI/Sources/Primary/RegionOutlinePathCache.swift) caches only successful path and projection pairs. Omit a failed watermark and its dots together. Preserve existing generic symbols where the view already uses one for an absent shape. Remove the obsolete simplification diagnostic. Cancellation and `.other` remain ordinary, silent cases.

An explicit `.full` request still reads original display geometry, including the preferred Iberian framing and holes. Keep the original geometry and tracking error policies. Keep [the Swift simplifier](../../Apple/Apps/Where/RegionKit/Sources/RegionGeometrySimplifier.swift) for interactive maps. No app build runs Python.

## Which tests need the whole release?

**One Python check rebuilds it.** Run `mise exec -- ./Apple/Apps/Where/RegionKit/regions check` in [Repository tools](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L79-L104) in place of [the Ruby full-build test](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/Tests/Commands/generate_regions_test.rb#L67-L78). A valid New York polygon under California’s filename [passes structural validation](README.md#can-python-generate-all-the-outlines). Rebuilding catches the wrong bytes. Keep this check explicit in CI so ordinary unit tests can work in small temporary checkouts. It needs no Swift compiler, GIS packages or extra Mac job.

**Swift checks the shipped files as a consumer.** Replace [the regeneration and recovery assertions](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tests/RegionArtworkTests.swift) with coverage of the requests the app actually makes. For every loggable region, exercise the three standard sizes, picker and local and distant watermarks. Compare the distinct requested names to the index. Load each drawing, check its frame against the original unsimplified extent and verify the special choices. Preserve [WhereUI’s independent geography checks](../../Apple/Apps/Where/WhereUI/Tests/RegionOutlinePathCacheTests.swift), including Long Island, Hawaii, consistent placement and offshore points. A change to map zoom should never require changing the exported files.

Keep the missing and damaged file cases at the throwing read boundary. Prove a rejected read cannot yield a reconstructed path. Use [the tracking test](../../Apple/Apps/Where/RegionKit/Tests/RegionCatalogTests.swift#L238-L267) with a damaged wide frame beside a valid frame. Verify the public diagnostic and release behavior during the switch without disabling production assertions in the test suite.

**Keep both Python suites focused.**

- [Ordinary tool tests](../../Tools/Testing/tool_tests.py) discover `Tools/Tests/Commands` under RegionKit. Exercise real geometry on small fixtures. The [hierarchy cases](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/Tests/Commands/generate_regions_test.rb) have too few regions to pass release validation. Expose a pure operation over ordered features and aliases through `bundle` for the builder and these tests. Substitute only external conversion for command tests. Keep real staging, output checks and recovery.
- Move the three converter suites to `Tools/Tests/GIS`. Narrow [CI discovery](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L103-L108) to that directory to prevent duplicate runs. Run the public command with the test interpreter’s `bin` first on `PATH`. Exercise the real North American adapter with a recording replacement for `curl`. With a matching toolchain and null pins, replay must fail before any fetch. Explicit refresh must reach the recorder. Substitute the European publisher at the read boundary and check both European actions too.

Give temporary checkouts a `.git` marker and the executable beside `Tools/`. Copy owned directories, avoiding lists of helpers. Build each candidate at a fresh path. Use [the drift test’s last successful check](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/Tests/Commands/region_release_test.rb#L46-L61) without candidate, installer or GIS code. This catches an eager import without running the whole suite twice.

## Implementation order

Start on the existing stack branch. Use one verified commit per step. Follow the [tools contract](../../Tools/AGENTS.md), [test guidance](../../.agents/references/test-design.md) and [running instructions](../../.agents/skills/running-tests/SKILL.md). Keep the working command and its tests usable between steps.

1. **Make replay cache-only.** Fix the malformed-lock failure at the current Python boundary. Separate acquisition and replay and test both with a recording downloader. Check the European destination before acquisition too. Keep the algorithms and lock format.
2. **Separate the GIS suite.** Put conversion behind Python calls in `gis/`. Extract shared data functions. Keep the old North American and European command parsers at their existing paths until step 4. Adjust paths to the Ruby encoder and `europe.json`. Narrow GIS discovery in CI, the [workflow test](../../Tools/CI/Tests/test_ci_workflows.py) and [maintainer instructions](../../Apple/Apps/Where/RegionKit/README.md) before adding ordinary Python cases.
3. **Reproduce the bundle privately.** Implement the Python leaves and public bundle operations with private artwork helpers. Port the generator cases and check discovery alongside the Ruby suites. Compare every path, frame and byte before removing Swift generation. Leave the Ruby command as the only installed writer and save an interrupted Ruby install for step 4.
4. **Switch the command once.** Add `regions` and `Tools/command.py`. Connect preparation, checking, installation and explicit recovery to the tested Python code. Port the remaining cases. Interrupt real replacements and prove recovery across the switch. Replace the lock, both converter entry points, four Ruby source files, two Ruby suites and `ExportArtwork.swift`. Add `regions check` to CI and update the workflow guard and [test inventory](../../Tools/README.md#testing). Change the [operator instructions](../../Apple/Apps/Where/RegionKit/README.md#regenerating), [local guidance](../../Apple/Apps/Where/RegionKit/AGENTS.md), [Europe notes](../../Apple/Apps/Where/RegionKit/Tools/EUROPE.md), [download page](../../Apple/Apps/Where/RegionKit/Tools/source/europe/README.md) and references to the [old layout](inventory.md#what-is-actually-tangled) together. Check callers, examples and diagnostics.
5. **Make Swift a reader.** Replace [reconstruction](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionArtwork.swift#L105-L137) with the on-demand and explicit full-detail paths above. Remove unused size enumeration, tolerances and filtering helpers. Preserve interactive simplification. Isolate damaged frames. Update logging, the cache, consumer tests, [WhereUI documentation](../../Apple/Apps/Where/WhereUI/README.md#per-region-styling) and RegionKit guidance together.
6. **Enforce the boundaries.** Update the Python checker, rule catalog in [Tools](../../Tools/README.md) and [mutation tests](../../Tools/Architecture/Tests/python_imports.py) together. Include a minimal second root in the test checkout. Keep the existing lint command and job. [06a](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands) owns the repository-wide Ruby cycle check.

## Acceptance and verification

Run from the repository root on a Mac with [pinned tools](../../.mise.toml) and [Xcode](../../.xcode-version). Use [CI’s setup](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) for `mise exec -- npm ci` and `BUNDLE_PATH=vendor/bundle BUNDLE_FROZEN=true mise exec -- bundle install`. Other tool suites still need those installations. Run relevant checks at each step. The final commands assume the new layout.

```sh
(
    set -e
    tools=Apple/Apps/Where/RegionKit/Tools
    work="$(mktemp -d)"
    venv="$work/gis"
    mise exec python@3.12 -- python -m venv "$venv"
    "$venv/bin/python" -m pip install --only-binary=:all: -r "$tools/requirements-boundaries.txt"
    mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests "$tools/Tests/GIS"
)

mise exec -- ./Apple/Apps/Where/RegionKit/regions check
mise exec -- python3 -B -m Tools.Testing.tool_tests
mise exec -- npm run lint
mise exec -- npm run test:lint
mise exec ruby -- ./sync-agents --check
./shellcheck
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
| Invocation | From RegionKit and another directory, verify help, caller-relative paths and failures before GIS setup. A bare call changes nothing. Exercise both regional cache defaults and exact overrides. Reject old flags, conflicting actions and incomplete options. Preserve failure status. |
| Offline output | From elsewhere, check a read-only checkout with spaces and Unicode in its path, without Ruby, Swift or GIS. Build separately without installed resources. Match every shipped path and byte. Detect a changed alias or swapped drawing without repair. Reject malformed rings, changed pins and damaged certificates. |
| Artwork export | Omit both a required drawing and its index entry, including a special variant. Reject a duplicate size, a bad frame, a polygon count encoded in six bytes, a truncated drawing or an extra file. Leave the installed data intact and publish no incomplete candidate. Exercise the real Python check in CI. |
| Acquisition | Exercise both regions through `regions`. Only `north-america refresh` and `europe fetch` may reach a recording publisher. Reject occupied, overlapping or unsafe paths before acquiring anything. Create the destination during staging. The final check must fail and leave that directory untouched. |
| Replay and review | Check verified hits, empty or duplicate pins, missing or damaged bytes, unexpected URLs and unused pins. Failed replay must leave the cache untouched and publish nothing. Compare successful candidates for the same fixture. Reject a stale candidate after an alias edit without changing installed files. |
| Installation | Block checks, writers and North American report reads behind a held lock. Allow help. Show that slow conversion releases the lock. Edit a candidate after the private copy. Exercise failed writes, rollback and cleanup. Leave unrelated files intact. |
| Interruption | Interrupt both generation and adoption with a target missing or replaced. Remove the candidate and break today’s aliases. A check, new write or North American preparation must stop with the recovery instruction and change nothing. Damage the last saved target and confirm no replacement starts. |
| Retry | Restart offline without the original candidate, current build inputs or converter. Interrupt recovery and retry. Compare the result with the saved set. Recovery of generation must leave the four source files alone. Two concurrent recoveries must produce one complete install and one harmless no-op. Only a separate new command can report the new alias error. |
| Dependencies and discovery | Reject a module cycle, a package-only cycle, a missing source, a private import, a new bundle helper importing the installer or GIS and an installer importing conversion. Accept a legitimate helper. With `swiftc` unavailable, both Python suites and the direct check must pass. Inject a failure into each suite and confirm its intended runner catches it. |
| Shipping consumers | Preserve IDs, order, search, credit, both boundary roles and all views. Exercise [runtime](../../Apple/Apps/Where/RegionKit/Tests), [picker](../../Apple/Apps/Where/WhereUI/Tests/PrimaryRegionSelectionModelTests.swift), [packaging](../../Apple/Apps/Where/App/Tests/WherePackagingTests.swift) and [backup upgrades](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb). Leave shipped files and pins unchanged. |
| Device faults | Damage just Portugal’s wide view in a disposable build. Observe a restricted fault and debug assertion on request. In release omit that watermark and its dots. Verify tracking and the ordinary stamp still work and no replacement geometry loads. Check separate full detail, `.other` and cancellation paths. |

Historical replay has stricter prerequisites than the GIS tests. With the exact [locked toolchain](../../Apple/Apps/Where/RegionKit/Tools/source/release/sources.lock.json) including Python 3.12.14 and all 47 raw downloads, run `./regions north-america replay LOCK --output DIR` from RegionKit using that environment on `PATH` and an unused destination. Compare the four release files and generated bundle. If unavailable, record the gap. Never fetch replacements, relax the lock or claim a complete replay. If Europe’s 21 cache entries are available, run `./regions europe replay --output DIR` without Ruby, the North American adapter or Canadian topology and compare all 23 generated files. Introduce a European import of the North American converter and require lint to fail.

Keep command behavior, recovery failures, consumer checks, rule mutations and one full regeneration in CI. Retire the old-to-new comparison, cross-language interruption, injected discovery failures and extra read-only checkout after migration. No second suite with blocked imports or permanent byte comparison between Swift and Python implementations.

## Recovery

Before installation starts, discard the failed operation’s scratch output and retry the request. If the command reports a pending installation, run `./regions recover` from RegionKit. Repeat that same command if interrupted. It needs only the saved files and Python. It completes the interrupted install. Rerun only the command that was blocked by that pending installation. Preserve a damaged journal and restore a known-good matching copy before retrying. Finish outstanding work before switching branches in either direction.

No existing protocol model covers this operation. One exclusive lock serializes cooperating writers and a single saved set determines what to install. Exercise the on-disk transitions with real processes and interrupted renames. No per-target progress or second recovery protocol is needed.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) need identifiable producers and enforceable dependencies. The offline build, conversion, recovery and shipping checks cover [R-06, R-07 and R-17](README.md#requirements). The import and isolation trials cover [R-12 and R-14](README.md#requirements). [02](02-boundary-trials.md) supplies the inventory and package experiments for R-04 and R-05.

## Not required and explicitly avoided

Keep [X-01–03](README.md#not-required-and-explicitly-avoided). No live acquisition or publication, format change, interactive map redesign, new target, distributable Python package or compatibility launcher. No general Ruby migration, CI provider changes or skipped checks.

## Decisions and revisions

December 26, 2026. The [first proposal](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md) retained Ruby. The owner requested Python and moved the Ruby check to 06a. The first Python proposal still compiled Swift. After reviewing [the drawing trial](README.md#can-python-generate-all-the-outlines), the owner chose a complete Python build, indexed outlines and no runtime repair. This removes the need for a separate rendering suite. Keep full replay for stale candidates. See [Q-12, Q-27 and Q-45–48](README.md#questions-and-resolutions).

December 26, 2026. The [first Python plan](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06-region-release.md) kept a bare write and automatic recovery. The owner chose [one local command](#which-command-owns-each-write) and a separate restart. [Interruption trials](README.md#what-can-recovery-throw-away) showed that we can discard progress and install the whole verified set again. Keep the saved files until that succeeds. See [Q-49–50](README.md#questions-and-resolutions).

December 26, 2026. **Keep the file handoff.** A `gb` search alias changes the index alone. The offline builder can check it without a converter, compiler or installed app. A new publisher vintage still needs conversion and credit review. A new fixed view needs both a drawing definition and a Swift request. The independent consumer test compares those requests with the index. Keeping that small overlap catches a missing view even if the builder never declared it. The [review](#what-changed-during-review) found no need for a compatibility launcher or another cleanup phase.

## Progress and execution record

- [x] Make replay cache-only.
- [x] Separate conversion and the GIS suite.
- [x] Reproduce the offline bundle in Python.
- [x] Switch to `./regions`, explicit recovery and the new tests.
- [x] Simplify Swift consumption and isolate drawing failures.
- [x] Enforce imports, verify acceptance, review and publish.

The owner authorized [revision `49379c92-62e4-42f2-8fec-a683269e5ccf`](https://github.com/kyleve/Stuff/blob/8053f2701614ee0ac438be9aabd6f51fd0686bd0/Plans/2026-12-23-repository-boundaries/06-region-release.md) in [#820](https://github.com/kyleve/Stuff/pull/820). On December 27 at 01:45 UTC that head was `8053f2701` on [#819](https://github.com/kyleve/Stuff/pull/819) at `d28bf7587`. Neither PR had outstanding comments, reviews or threads.

**Step 1.** Hashed all 386 generated files (21,416,392 bytes), localization and four release files. `mise exec -- python3 -B -m Tools.Testing.tool_tests --group RegionKit` passed 17 Ruby cases with 639 assertions. The separate GIS runner passed 17 existing tests. With a matching toolchain and null pins, replay reached a recording `curl`. European fetch tried to load PyArrow before rejecting an occupied destination. We isolated acquisition from replay, checked paths first and published verified cache entries by link. The GIS runner passed 20 tests. European replay from 21 cached inputs matched all 23 outputs. None of the 47 original North American downloads were available.

**Step 2.** Moved conversion into `Tools/gis` and kept the current entry points for the transition. `mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests Apple/Apps/Where/RegionKit/Tools/Tests/GIS` passed 20 tests. Ordinary discovery found only the two Ruby suites. The 13 workflow tests passed. European replay without the North American converter or Canadian topology reproduced all 23 files. Removing the shared geometry functions failed before publication.

**Step 3.** The private build from `Tools/source` matched all 386 shipped files byte for byte on Python 3.12.16 and macOS Python 3.9.6. `diff -qr -x Localizable.xcstrings` found no differences. The size report matched Ruby’s for all 385 unique geometry files, including 234 reduced drawings. The reviewed European lock hash now lives in `Tools/europe.sha256` so a new vintage can update data separately from the reader. Ordinary discovery found seven passing Python cases alongside all 17 Ruby cases. Saved an interrupted Ruby adoption outside the checkout for the switch.

**Step 4.** Switched to [`./regions`](../../Apple/Apps/Where/RegionKit/regions) and [operator instructions](../../Apple/Apps/Where/RegionKit/README.md#regenerating). The ordinary RegionKit group passed 23 cases, GIS passed 20 and the workflow suite passed 13. `./shellcheck`, `mise exec ruby -- ./sync-agents --check` and Ruff passed. All 47 publisher URLs matched the installed lock exactly. The new European replay matched all 23 files without North American or Canadian topology code. A read-only checkout with spaces and Unicode passed `check` using system Python alone and left every entry unchanged.

In disposable checkouts we stopped processes after moving the installed index or release aside, interrupted both retries and then verified all saved digests. Five cooperating operations waited on the same lock. Help and a check during paused conversion still ran. Python completed the interrupted Ruby adoption without the old candidate, GIS or the builder. The next recovery did nothing. A bad alias surfaced only on a separate generation. Review led to rejecting conflicting repeated options and unrecognized journal entries, checking directory identity on Macs with Data volume aliases, and pinning the exact European input bytes read before acquisition.

**Step 5.** Swift now reads the indexed file on demand. `./ide --no-open`, architecture checks, SwiftFormat and `sync-agents` passed. On iPhone 17 with iOS 27.2, all 104 RegionKit tests, 44 focused packaging and Where UI tests and four picker, summary and welcome snapshots passed. The host backup suite passed all 37 cases.

A disposable macOS build of the same loader and path cache tracked Lisbon and drew two dots for Lisbon and the Azores. Truncating Portugal’s wide file triggered the debug assertion on request. In release, a missing or truncated file produced one fault with restricted location and error fields. Only the wide path and its dots disappeared. Tracking, the stamp and the ordinary watermark still worked with full detail removed. Restoring the file brought both dots back through the same cache. Explicit full detail, cancellation and `.other` passed independently.

**Step 6.** Added [the RegionKit rules](../../Tools/README.md#python-imports-under-tools-and-apple) to the [existing check](../../Tools/Architecture/python_imports.py). `mise exec -- npm run lint` covered 217 Python sources, including all 31 RegionKit files, and kept all 11 contracts. `mise exec -- npm run test:lint` passed eight lint examples and 24 Python import tests. A missing test package marker hid real files from the graph. A new import in `gis/__init__.py` could load North America before Europe’s own imports. Both now fail [mutation tests](../../Tools/Architecture/Tests/python_imports.py).

The [acceptance commands](#acceptance-and-verification) passed on macOS. The full tool run passed 693 Python tests and 140 Ruby tests with 1,069 assertions. The 24 RegionKit command and bundle tests, 23 separate GIS tests and direct `regions check` ran with neither Swift nor Ruby on `PATH`. In a disposable checkout each runner caught its own injected failure and ignored the other one. After review the native suites and four snapshots passed again, including a tracking point off Lisbon that falls outside the display boundary. No baseline, release input or shipped byte changed.

### What changed during review?

Independent reviewers checked correctness, architecture, simplicity, lifecycle, test design and readability against the [approved revision](https://github.com/kyleve/Stuff/tree/8053f2701614ee0ac438be9aabd6f51fd0686bd0). We traced the [alias edit](#what-happens-when-a-name-changes) and considered a new country, view and publisher vintage.

- A missing country removed its own seam checks. A malformed code could even write outside staging. The [converter](../../Apple/Apps/Where/RegionKit/Tools/gis/europe.py) and offline reader now require the same complete membership. Conversion checks Boolean roles before fetching. The 21 cached rows reproduced all 23 European files again without the North American converter. No publisher was contacted.
- The [builder](../../Apple/Apps/Where/RegionKit/Tools/bundle/) now parses the same bytes it verified. It checks all view names before writing. A duplicate, a path and `full` failed before staging. A misplaced file beside the index also fails. A successful empty download cannot become a cache entry. Replay rejects an extra unused pin or a changed result.
- Release schema mutations now exercise the public builder without the installer. The installer tests compare all recovered targets with the saved set and verify that bad JSON names the damaged inventory. The [app](../../Apple/Apps/Where/RegionKit/Sources/RegionArtwork+Loading.swift) distinguishes a bad index from an unreadable drawing and checks cancellation after decoding.

**Limit.** All 47 North American URLs matched the installed lock. None of the original downloads were available. We verified the catalog and boundaries from the checked-in conversion, exercised replay with fixtures and left historical conversion and its original accuracy run unverified. See [the decision](#decisions-and-revisions).

## Refinement trigger and resume point

06 is complete. [06a · Command ownership](06a-command-ownership.md#refinement-trigger-and-resume-point) remains an outline. Start with the public commands and the unresolved macro scope when selected.

## Outcome

[Phase 06](https://github.com/kyleve/Stuff/compare/8053f2701614ee0ac438be9aabd6f51fd0686bd0...23bbd6b66917b7ec44a72f7f2a2c12c3580d0726) is implemented in [#820](https://github.com/kyleve/Stuff/pull/820). [One command](../../Apple/Apps/Where/RegionKit/README.md#regenerating) replaces the Ruby launcher and separate converter scripts. Python reproduced all 386 shipped files byte for byte. Fixed drawings now cross into Swift only as checked-in resources. [The inventory](inventory.md#what-is-actually-tangled) records the remaining imports and the removal of the last observed Ruby cycle.

[Lint, formatting and web checks](https://github.com/kyleve/Stuff/actions/runs/52045164228) and [distribution planning](https://github.com/kyleve/Stuff/actions/runs/52045162202) passed on [the implementation commit](https://github.com/kyleve/Stuff/commit/23bbd6b66917b7ec44a72f7f2a2c12c3580d0726). Seven checks were skipped under the existing stack and publishing policies. [The tool suites, direct rebuild, interruption tests and iOS checks](#progress-and-execution-record) ran locally. No live acquisition, signing or deployment ran.
