# What broke when we took an input away?

[Summary and limits](02-boundary-trials.md) · [Inventory](inventory.md) · [Implications for tools](research.md)

The most useful result was a passing one. We produced the same 12 installer pages with an installed Python distribution, a directory of prepared data and an isolated copy of the Astro site. A missing icon stopped the producer. A missing input stopped the consumer. That gives [the first package change](03-installer-handoff.md) a concrete target.

The original experiments ran on Apple silicon on December 23. The [Pages comparisons](#pages-release-units) followed on December 26. The original boundary trials used copies of [`04ee60039`](https://github.com/kyleve/Stuff/tree/04ee600398a170de52c5b326573f2a8fbb910a63). No publishing, signing, production packaging, reference edits or dependency updates. Trials used Python 3.12.16, uv and uv_build 0.14.0, Ruby 3.4.10, Bundler 2.6.9, Minitest 5.25.4, Node 24.22.0, npm 11.19.1 and Turbo 2.11.17. These are trial versions. The baseline used the root npm lock and hydrated artwork.

## Can the installer site consume an artifact?

**Today.** [TypeScript tests](../../Web/InstallerKit/tests/site-data.test.ts) start a Python interpreter in the repository. A separate [native fixture builder](https://github.com/kyleve/Stuff/blob/04ee600398a170de52c5b326573f2a8fbb910a63/Tools/Tests/Fixtures/installer_update_site_snapshots.py) calls the Pages renderer on synthetic catalogs and inlines the resulting CSS and artwork. That renderer imports the catalog writer. Moving the TypeScript test under another directory leaves all those reads intact.

**Trial.** Prepare the nine existing scenarios outside the site. Supply a JSON array to Node. Supply one directory per scenario to the existing Astro project. Convert its built pages with the existing inliner. This trial used test data only.

```mermaid
flowchart TB
    inputs["Registration display fields<br/>artwork and nine catalogs"] --> producer["Installed presentation package"]
    producer --> json["unit.json"]
    producer --> prepared["site.json and public files<br/>per scenario"]
    json --> node["4 TypeScript tests"]
    prepared --> astro["Astro site<br/>no Tools or Git checkout"]
    astro --> inline["Existing offline inliner"]
    inline --> bundle["12 pages for WebKit"]
```

| Controlled change | Observed result |
| --- | --- |
| Copy only InstallerKit's workspace and run its existing tests | Python could not import `Tools`. Restoring Tools and a Git marker was sufficient. |
| Keep every TypeScript assertion. Replace the child process with a file read | Four passed with Node restricted to the site and child processes disabled. Omitting the JSON failed with `ENOENT`. |
| Remove the registered Where icon before the producer runs | The installed producer failed reading the missing PNG. |
| Point Astro at an absent `site.json` | Build failed with `ENOENT`. |
| Pass the complete handoff through the renderer and existing inliner | 12 of 12 named HTML strings and the 19,340,227-byte JSON file matched exactly. Ten pages included inline PNG artwork. |
| Change only the installer page color from `#f5f5f7` to `#196283` in the original renderer | All 12 pages contained the new CSS. |
| Separately add a temporary Flyover stylesheet import to the original installer layout and change Flyover's accent | All 12 pages changed. The native fixture depends on what the renderer can read. |

The output SHA-256 was `f9e06371df17e21104b2263b90da75f71a7b8bcb3e5012cb3ca56f4b1aa7fd30` in both runs. The `InstallerSiteSnapshots.json` actually embedded in `ToolsSnapshotTests.xctest` by the full native run had the same length, page count and digest. To check this, take the generated file path from the snapshot build log and run `shasum -a 256` on it. The comparison is of the input to WebKit. Actual screen captures use the existing image tolerances.

The intermediate directory had 92 files totalling 10,225,478 bytes. It included repeated per-scenario assets. Keep this temporary on a worker until moving it between machines shows a benefit.

### Reproduce the handoff

1. In a disposable checkout, run `mise exec -- npm ci` and `python3 -B -m Tools.Tests.Fixtures.installer_update_site_snapshots --output "$tmp/original.json"`. For the color cases edit only `--page` in [site.css](../../Web/InstallerKit/src/styles/site.css), or restore it and add `import '../../../Flyover/src/styles/tokens.css'` in [SiteLayout.astro](../../Web/InstallerKit/src/layouts/SiteLayout.astro) before editing `--accent` below.
2. Make one `installer-presentation` distribution using the Python recipe below without the workspace dependency. Under `src/installer_presentation` keep [installation](../../Tools/InstallerKit/installer_installation.py) and [site data](../../Tools/InstallerKit/installer_site_data.py). Copy `release_tag` and `asset_url` from `github_releases`, `BuildStatus` and `read_catalog` from `installer_update_feed`, and `validate_app_id`, `validate_metadata`, `AppPresentation`, `presentation` and `registered_presentations` from `installer_apps`. Use package-relative imports. Pass the registration map and absolute artwork root into `prepare_site` and the latter into `app_artwork`. Remove checkout discovery and implicit loading. Keep the existing path and content checks.
3. Run `uv lock` and `uv sync --locked --no-editable` in that package, then run the installed interpreter with `-I` outside it. Supply a copy of [the scenario factory](https://github.com/kyleve/Stuff/blob/04ee600398a170de52c5b326573f2a8fbb910a63/Tools/Tests/Fixtures/installer_update_fixtures.py) using the new imports. Pass only `id`, `name`, `bundleIdentifier` and `site` from each registration plus the referenced images. Associate the validated presentations with their bundle identifiers. For each scenario write `PreparedSite.data` as `site.json` and `PreparedSite.files` beneath `public/`. Repeat with an empty registration map for the array in `unit.json`, matching the existing unit setup.
4. Stage only the InstallerKit site and locked npm dependencies. The dependency install used the root package and lock and the three workspace manifests without sibling sources. Put `unit.json` beside the Node test, replace its Python invocation with `JSON.parse(readFileSync(new URL('./unit.json', import.meta.url), 'utf8'))` and run `node --permission --allow-fs-read="$PWD" --test-isolation=none --test tests/site-data.test.ts` from the site.
5. Use the [production staging layout](../../Tools/InstallerKit/installer_update_site.py) for each prepared directory. Link the site's package and TypeScript manifests and installed modules. Set `INSTALLER_SITE_DATA`, `INSTALLER_SITE_PUBLIC`, `INSTALLER_SITE_WORKSPACE` and `INSTALLER_SITE_CACHE` to that directory's file, public folder, root and cache. Run the pinned Astro build with the site config and this root. Apply the fixture builder's `pages` case table and `offline_html` to the built files. Serialize with `json.dumps(pages, ensure_ascii=False).encode()` and compare with `cmp`.

This was a controlled extraction, including small import and argument edits. It did not test every registered app, the CLI bootstrap, live Pages, or a build against a hostile source tree. The regular native run used the production producer. Byte equality at the file consumed by WebKit is the comparison here. [Node's permission model](https://nodejs.org/api/permissions.html) limits accidental access. The full Astro build ran with ordinary host permissions.

## InstallerKit follow-up on the normalized layout

These December 23 trials used [#820 at 92ef66395](https://github.com/kyleve/Stuff/tree/92ef663957492496df36352914f3af144f6c0fcd) with temporary staging directories. The earlier extraction passed the feed and installation files through Astro. [03](03-installer-handoff.md) adopts a narrower handoff based on the comparison below. We tested local files, fake provider operations and the existing Swift readers. No signing, simulator session, GitHub App, hosted queue or live deployment was involved in these follow-ups.

### What can a green website miss?

In a copy of the [full scenario](https://github.com/kyleve/Stuff/blob/92ef663957492496df36352914f3af144f6c0fcd/Tools/Tests/Fixtures/installer_update_fixtures.py), select app `example`, the first channel and its oldest release. Append a copy of that release's first commit to its commits. Run [the original `prepare_site`](https://github.com/kyleve/Stuff/blob/92ef663957492496df36352914f3af144f6c0fcd/Tools/InstallerKit/installer_site_data.py) with an empty registration map. **Only `updates.json` changed.** The site data looked identical. Both Swift readers accepted all nine original examples and rejected this synthetic catalog with `invalidCatalog`. This was a validation gap in the pre-migration reader. We did not observe a corrupt production feed. [The implementation](03-installer-handoff.md#shared-public-example) now rejects this case on both paths.

To replay, concatenate the Foundation sources `InstallerPattern`, `InstallerAppID`, `InstalledBuild`, `UpdateCatalog` and `UpdateClient` from [the current module](../../Apple/Shared/InstallerKit/Sources/) and separately from [the older reader](https://github.com/kyleve/Stuff/tree/46c3d6fcc51a4c534c170fc78e093be103207776/Shared/InstallerKit/Sources). Run each set with `swift -swift-version 6 -`, decoding the emitted feed with `JSONDecoder` and `.iso8601`, then calling `validate(feedURL:)` with the fixture URL. This checks two concrete readers. It does not establish compatibility with every installed build.

Next use real registration and artwork. For each scenario run [the same Astro build](../../Tools/InstallerKit/installer_update_site.py) twice in fresh directories. First pass every prepared file. Then give Astro only the same `site.json` and `assets/` under its public directory. Rejoin `.nojekyll`, `updates.json` and `manifests/` after rendering, rejecting any overlap. Compare maps of relative path to bytes. In each run supply the [offline inliner](https://github.com/kyleve/Stuff/blob/92ef663957492496df36352914f3af144f6c0fcd/Tools/Tests/Fixtures/installer_update_site_snapshots.py) the rendered pages.

All 144 files across nine scenarios matched, including 53 HTML files and 50 manifests. All 12 offline pages matched the [original digest](#can-the-installer-site-consume-an-artifact). Injecting a duplicate feed path stopped assembly. A dummy `GH_TOKEN` in the parent survived today's `stage_input`. The comparison builds passed with a restricted environment containing no such token.

### Can the controller still start?

In a disposable copy, move the pure identifiers, presentation values, URL helpers, catalog reader, build status and installation functions into `Tools/InstallerKit/Catalog/src/installer_catalog/`. Keep relative imports within the package. Import the moved definitions in the original modules through `Tools.InstallerKit.Catalog.src.installer_catalog`. Keep the existing command names. Copy the registrations, site workspace, installed npm dependencies and artwork. An initial run without the PNGs failed the feed-to-manifest integration test.

- With macOS Python 3.9.6, run `/usr/bin/python3 -S -B -m Tools.InstallerKit.<module> [subcommand] --help`. All 12 probes passed. Use `circleci_archive` with prepare, validate and stage, `installer_distribution` with plan, finish and retire, then `installer_update_feed`, `circleci_distribution`, `installer_apps`, `installer_setup`, `installer_update_site` and `installer_site_preview` without a subcommand.
- With the same interpreter, `-S -B -m unittest` on `Tools.InstallerKit.Tests.test_installer_installation`, `test_installer_apps` and `test_installer_update_feed` under the same prefix passed 39 tests.
- With Python 3.12.16 and uv 0.14.0, use the [workspace recipe](#python) with only `installer-catalog`, no runtime dependencies and a fresh absolute environment. Run `uv lock --offline` and `uv sync --offline --locked --no-cache --no-editable --package installer-catalog`. Outside the checkout, the installed interpreter with `-I` accepted an empty schema-3 catalog and constructed the expected manifest URL without importing Tools.

We also ran [the repository test runner](../../Tools/Testing/run_unittests.py) with the isolated interpreter outside the checkout against temporary suites. A missing directory, empty suite, skipped-only suite and failing test each exited 1. A passing catalog read exited 0.

This tests two separate processes sharing one source definition. It does not exercise actual CI images or the installation path of a future site command.

### Will a new environment pick up edited source?

**No, with the default local wheel cache.** Repeat the single-member workspace above with one value in `src/installer_catalog/__init__.py`. Change only that file, leaving package metadata untouched. Keep the same `UV_CACHE_DIR` and use a new absolute `UV_PROJECT_ENVIRONMENT` for each row. Start each run with `uv sync --offline --locked --no-editable --package installer-catalog` and add only the flag shown in that row. From outside the checkout, use its installed interpreter with `-I` to print the imported value. The color strings are illustrative inputs to the measured trial.

| Value in source | Extra flag | Installed value |
| --- | --- | --- |
| blue | None | blue |
| pink | None | **blue** |
| pink | `--reinstall-package installer-catalog` | pink |
| gold | None | **pink** |
| gold | `--no-cache` | gold |
| mint | `--no-cache` | mint |

[03](03-installer-handoff.md) uses a fresh environment and `--no-cache` once per batch. Revisit the cost if the package gains dependencies. No new change detector is needed.

### What survives retirement?

Use a read-only copy of [the December 23 feed](https://github.com/kyleve/Stuff/blob/6738e857a0c9aae3e5065cd872cfc8894c3a3e52/updates.json). For Where and Mr Review, apply a newer failed attempt on PR 714 using [`apply_change`](../../Tools/InstallerKit/catalog_manager.py). Then call [`retire_pull_request`](../../Tools/InstallerKit/catalog_writer.py) with a fake closed PR and an in-memory write. Prepare the site and check the Swift browser with the identity of the most recent PR build in each state.

| Across the same three apps | Active | Replacement failed | PR retired |
| --- | ---: | ---: | ---: |
| Installation manifests | 280 | 280 | 115 |
| Retained PR 714 releases | 165 | 165 | 165 |

Retirement removed 82 Where and 83 Mr Review installation paths. Only Where offered a main build. The late completion failed the current-PR check. Restoring the whole earlier website would restore stale manifests. If a template change needs reverting, [refresh from the current catalog](05.2-offline-assembly.md#what-if-a-refresh-fails).

### Can one product change on its own?

Build the `full` installer fixture and Station Type with the production renderer. Run [Flyover composition](../../Tools/Flyover/flyover_pages.py) once with a [synthetic Where atlas](../../Tools/Flyover/Tests/Support/flyover_bundle_support.py) and fake release downloads. Separate the three trees, hash their files, and replace only the installer with the `retired` fixture in a clean destination. Make any second call to the other two builders fail.

The tree went from 44 to 42 files. All 16 editor files and eight Flyover files matched byte-for-byte. The two Where PR 42 manifests disappeared and Example's same-numbered PR remained installable. The temporary assembler rejected a mismatched digest and a second `apps/index.html`. This verifies local replacement with previously built companions. The original Flyover command still required the installer tree on its first run.

## Pages release units

On December 26 we measured what changes together and what costs time at [`18dc51116`](https://github.com/kyleve/Stuff/tree/18dc5111681dfdc7def03eaecdffea0d260f0078). We used an Apple silicon Mac with the repository tools and npm dependencies installed. All writes were local.

### Can each site build on its own?

Yes. The shared lockfile worked with either site absent. [05.1](05.1-installer-and-editor.md#outcome) split the callers without splitting the toolchain.

On December 26, 2026 we copied [`d188a0fdf`](https://github.com/kyleve/Stuff/tree/d188a0fdf130ba11305562b56b48c64091d12f23) into three fresh directories on a Mac. Keep the root [pins](../../.mise.toml), [npm manifest](../../package.json) and lockfile, a Git marker, `Tools/repository.py` and [Astro launcher](../../Tools/Web/astro_site.py). Use both sites for the control. Give each isolated build just its workspace and supporting files before running `mise exec node -- npm ci --offline --no-audit --no-fund`. We used cached dependencies, no previous outputs and no Flyover source.

- **InstallerKit.** Include `Tools/InstallerKit`, `pyproject.toml`, `uv.lock`, [registration](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-apps.json) and the referenced artwork. For each [scenario](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) compare the relative paths and file digests from `build_installer` with [the combined command](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/Tools/InstallerKit/installer_update_site.py#L73-L137) using `--catalog`. Exclude only `subway-tile/`. All **144 files** matched across nine builds. These included 53 HTML files, 50 manifests, 14 PNGs, nine stylesheets, nine feeds and nine `.nojekyll` markers. The 12 [offline pages](../../Tools/InstallerKit/Examples/installer_update_site_snapshots.py) matched the [original digest](#can-the-installer-site-consume-an-artifact) in both copies. We checked the inputs to WebKit. We did not capture native screens.
- **Station Type.** Copy [the original editor render function](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/Tools/InstallerKit/installer_update_site.py) and its environment, Astro and tree helpers into a temporary module. Replace only the feed lookup with an explicit editor URL. No InstallerKit, registration, catalog or Python package installation. At `https://fixture.github.io/Stuff/subway-tile/` all **16 files** matched the combined build. [CI’s prototype command](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/Tools/CI/web_worker.py) with the same URL also produced identical files. Using the production builder in CI removes a second way to build the same files and tests its validation.
- **Navigation.** Serve the rendered directory directly on loopback, first under `/Stuff/subway-tile/` and then with a new build for `/projects/demo/subway-tile/`. Set `MOSAIC_URL` to each served URL. From the root run `mise exec -- npm run test:browser --workspace stuff-subway-mosaic -- --project=desktop --project=phone --workers=2` with the filter below. All 16 cases passed with no skips. Server logs showed the painting worker and lazy scene under each prefix. We checked canonical and preview links and direct assets at both bases and `/subway-tile/`. The root case had no browser run.

```sh
--grep 'the icon and painting worker|copy link works from a selected example|a legacy MTA sign opens|the strip reflected in the white wall tiles'
```

**Static dependencies.** In the [import tests’ miniature checkout](../../Tools/Architecture/Tests/python_imports.py), let a Pages module import both sites and each site use the shared Astro launcher. Add one import at a time inside an unused helper. [The original rules](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/.importlinter) allowed the installer to reach the catalog client or editor, and the editor to reach installer data. Extending [the site rule](../../.importlinter) to prohibit those paths caught each. Removing all three still allowed Pages to call both builders.

### What would reach the upload step?

Remove `Web/SubwayMosaic/public/tile.svg` before running [the original combined command](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/Tools/InstallerKit/installer_update_site.py) with `full`. The index still linked to the icon. The command returned success with 20 installer files and 15 of the usual 16 editor files. With the entire editor workspace absent, the combined command failed before writing output. The underlying installer function still produced all 20 files.

For [the diagram](05.1-installer-and-editor.md#what-would-a-broken-icon-do), use `{"where":null}` as the capture selection. Run [`flyover_pages include`](../../Tools/Flyover/flyover_pages.py) with each result. It accepted the broken site and even accepted the installer alone. The second input simulates a stale caller receiving a narrower result after the split.

In a temporary check we kept [the installer’s own checks](../../Tools/InstallerKit/installer_files.py), resolved the editor’s stylesheet, script, icon and sharing image locally and checked the canonical and sharing URLs. We joined both results only on success and substituted a local flag for upload.

| Input | Installer | Editor | Reached simulated upload |
| --- | --- | --- | --- |
| Complete fixture | Pass | Pass | Yes, identical tree including the empty Flyover index |
| Missing editor or icon | Pass | Fail | No |
| Editor built for another base | Pass | Fail | No |
| Missing `manifests/where/pr-42/1-1.plist` | Fail | Pass | No |

The installer’s anchor check rejected a valid OpenSFHistory photograph. Keep those rules with InstallerKit. This rehearsal never ran Actions or the upload, deployment or cleanup services.

### Can a site refresh retire both apps?

Combine `catalog()` and `catalog("mrreview", "Mr Review", "com.stuff.mrreview")` from [the fixture factory](../../Tools/InstallerKit/Examples/installer_update_fixtures.py). Mark the next PR attempt preparing for Where and failed for Mr Review. Call [`plan` and `retire`](../../Tools/InstallerKit/installer_distribution.py) for a closed PR 42 using [the fake feed](../../Tools/InstallerKit/Tests/Support/catalog_fixtures.py). Lose the first dispatch reply after saving. Report the prior retirement job failed, then run both commands for attempt 2.

The two attempts made **one catalog write and two dispatch requests**. Rendering the saved catalog reduced the installer from 22 to 18 files. The four PR manifests, both apps’ PR actions and both progress states disappeared. The four main manifests were byte-identical. The feed retained all eight releases. The [`retired` fixture](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) alone retires only Where.

Join those 18 files with the editor and add the empty Flyover index using [`include`](../../Tools/Flyover/flyover_pages.py). All 35 files were present. Both PR pages showed “Channel retired” with no install action. No PR manifests remained. The 4,838-byte feed matched the saved catalog. In the separate `full` case the 6,678-byte feed matched [the Swift fixture](../../Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json) before and after joining.

[The previous reader](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/Tools/InstallerKit/github_catalog.py) also accepted a valid catalog paired with an empty or malformed revision in synthetic Contents responses. Passing a null revision made it check for an absent branch. With a fake HTTP opener, [`request_json`](https://github.com/kyleve/Stuff/blob/d188a0fdf130ba11305562b56b48c64091d12f23/Tools/InstallerKit/github_api.py) returned `None` for both a 200 with JSON `null` and an allowed 404. [05.1 distinguishes those outcomes](05.1-installer-and-editor.md#2-keep-the-catalog-and-its-identity-together) before [05.2 compares revisions](05.2-offline-assembly.md#who-queues-the-refresh).

### Which files change with a Where build?

Combine two [catalog fixtures](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) for Where and Mr Review with registered artwork. Use [`prepared_sites`](../../Tools/InstallerKit/installer_site_data.py) with installation enabled, [`render_site`](../../Tools/InstallerKit/installer_update_site.py) and [`assemble`](../../Tools/InstallerKit/installer_files.py). Compare the files from full builds after each edit.

| Edit to the fixture | Files before → after | What changed |
| --- | --- | --- |
| Add Where main run 2 | 21 → 22 | Update `apps/where/index.html`, `apps/where/main/index.html`, `apps/index.html` and `updates.json`. Add `manifests/where/main/2-1.plist`. |
| Mark only Where’s `pr-42` channel inactive | 22 → 20 | Update the Where and channel pages and feed. Remove both PR manifests. |

All nine Mr Review files matched byte for byte. Replacing just `apps/where/` failed the install checks both times. Replacing Where’s pages, artwork and manifests as a set along with the shared library and feed matched both full builds. Leaving retired manifests behind failed. This was a file comparison after rendering both apps. [Real PR retirement](#what-survives-retirement) applies across apps.

One stale combination passed. Change Where’s active PR 42 run 3 status from `preparing` to `failed` with the same successful releases. Joining the new feed and manifests to the old HTML passed every link and install check. Both old pages still displayed “New build preparing” after the failure. A cache based on installation links would miss both.

### How expensive is a full installer build?

Time five calls to [`build_installer`](../../Tools/InstallerKit/installer_update_site.py) with the same [December 23 catalog](https://github.com/kyleve/Stuff/blob/6738e857a0c9aae3e5065cd872cfc8894c3a3e52/updates.json) already in memory, repository `kyleve/Stuff` and the production feed URL. Each call used a fresh catalog environment, registered artwork and Astro workspace. All 1,208 files matched across runs, including 921 HTML pages and 280 manifests for three apps.

**Median 1.05 s** (1.02–1.08 s). This covers local catalog preparation, rendering and validation with the toolchain and npm dependencies installed. It excludes native builds, signing, network, other sites and deployment. [05.1](05.1-installer-and-editor.md#why-rebuild-the-whole-installer) keeps the full build.

### What does Flyover reuse save?

Use the [December 20 Where archive](https://github.com/kyleve/Stuff/releases/tag/flyover-atlas-50607442624-1) from [the capture comparison](README.md#what-does-a-flyover-archive-prove) on the same Mac. Verify the size, GitHub digest and source. In each of three fresh directories [unpack](https://github.com/kyleve/Stuff/blob/18dc5111681dfdc7def03eaecdffea0d260f0078/Tools/Flyover/flyover_bundle.py) the old bundle, [copy just the capture and build a new Astro shell](https://github.com/kyleve/Stuff/blob/18dc5111681dfdc7def03eaecdffea0d260f0078/Tools/Flyover/flyover_site.py), then [version the images](https://github.com/kyleve/Stuff/blob/18dc5111681dfdc7def03eaecdffea0d260f0078/Tools/Flyover/flyover_pages.py). All 2,253 capture files matched their source hashes before versioning.

![Median local times for a Where site. Copying and rendering each took under half a second. Writing a compressed ZIP took 6.47 seconds.](illustrations/flyover-costs.svg)

Copying took 0.35 s and the viewer took 0.40 s. Checking the original site took 2.38 s inside the 3.41 s unpack step. Checking the new site took 2.43 s inside the 2.82 s versioning step. These are separate medians of existing operations, with validation timed inside its callers. The old format requires a local marker. Exclude it from both ZIP comparisons.

- **Same content, different packaging.** Write the same 2,257 public files with Python 3.12.16 `zipfile` three times per mode, alternating order. Storing took 0.52 s for 453.3 MB. Deflating took 6.47 s for 425.5 MB. Each passed a ZIP integrity check. Compression saved 27.9 MB at a cost of 5.95 s before transfer.
- **Same packaging, different content.** Deflating just the capture yielded 425,035,478 bytes. The versioned site with the viewer used 425,456,395 bytes compressed and 452,609,382 bytes expanded. Reusing the site avoids rebuilding it but still moves roughly the same volume of data.

One `gh release download` of the original 425,087,573-byte ZIP took 20.24 s here. It does not predict hosted transfer time. No candidate upload or Pages deployment ran. The next comparison uses completed deployments.

### Would JPEG shrink Flyover?

Yes. **Lossless WebP also cut the ZIP by more than half** and produced fewer bytes for Pages than JPEG at quality 90. [Phase 05](05-flyover-and-pages.md#execution-record) keeps PNG. These are disposable comparisons from one local Where export on December 26, before deciding whether to change formats.

| Encoding | Image files on Pages | Capture ZIP | What changed after decoding? |
| --- | ---: | ---: | --- |
| Current PNG | 451.8 MB | 425.0 MB | Reference |
| PNG with Xcode’s compressor | 361.6 MB | 351.0 MB | All RGBA samples matched |
| PNG with adaptive filters | 345.4 MB | 337.1 MB | RGBA matched. All files lost the explicit sRGB declaration. |
| JPEG 90, 4:4:4 | 223.2 MB | 181.9 MB | Lost transparency. 0.85% of opaque pixels differed by over 8 levels in a channel. |
| JPEG 85, 4:2:0 | 157.8 MB | 133.5 MB | Lost transparency. 2.62% crossed the same threshold. |
| WebP lossless | 198.2 MB | 197.8 MB | All visible colors and alpha matched. Some RGB values changed under fully transparent pixels. |

**Why the two columns?** The browser downloads individual images. GitHub distributes one deflated ZIP with the manifest and original paths. Repacking JPEG saves more than repacking WebP. For example, quality 90 saves another 16 MB on the archive compared with WebP but adds 25 MB to the expanded site. Neither figure measures deployment time.

**What about the [raw PNG link](../../Web/Flyover/src/scripts/inspector.ts)?** Replacing every image with WebP would break it. Keeping full PNGs and switching just thumbnails to WebP yielded 397.8 MB of images and a 373.1 MB ZIP. Recompressing the full PNGs with Xcode as well reduced those figures to 323.6 and 314.2 MB. The [viewer](../../Web/Flyover/src/scripts/thumbnail-selection.ts) already follows the paths in the manifest. WebP thumbnails would need new archive validation and browser checks.

**How to repeat it.** Use the same 452 screenshots and 1,800 thumbnails from one `./flyover export --app where`. The sample came from the [fixture fix](https://github.com/kyleve/Stuff/commit/156d299c0354931397b5f6aba62cc3ecc35b169f) with local capture changes. Every PNG declared sRGB. Sum the image bytes and write a ZIP with Python’s `ZIP_DEFLATED`, updating image suffixes in paths and the manifest. Check all 2,253 entries. The JPEG and WebP ZIPs measure size only. They cannot pass the current PNG contract.

- Decode through sharp 0.35.5 on Node 24.22.0 to 8-bit sRGB RGBA. For PNG, use adaptive filtering at level 6. For WebP use libwebp 1.6.0, lossless, effort 4. Omit the alpha channel for wholly opaque files. Compare the decoded bytes. WebP changed RGB under 3,129,321 transparent pixels.
- Use optimized JPEG coding with the settings above. Composite on white for light and black for dark. **256 images used transparency**, including 104 full screenshots. A widget gained a white rectangle against a tinted background. The largest opaque channel changes were 66 and 170 levels respectively. The 8-level count describes the changed pixels, without establishing a perceptual threshold.
- Separately run Xcode 27.2’s `pngcrush -q -m 7 -f 5 -l 6 -z 0 -force` on each original. Keep a smaller candidate only when its sRGB declaration, dimensions and decoded samples match. [PNG validation](../../Tools/Flyover/flyover_png.py) passed. Two workers took 55.6 seconds including comparison and kept 2,212 smaller images. Adding `-reduce` broke one early full image. Both libpng and our validator rejected it.

**What would justify a switch?** Keep the recorder independent of web tools. Compare the extra time and dependencies at the archive writer with savings on repeated downloads and Pages uploads. Exercise a transparent widget, fine text, both browsers and a tall capture. The tallest sample measured 16,140 pixels, close to [WebP’s 16,383-pixel limit](https://developers.google.com/speed/webp/faq). [Thumbnails](../../Apple/Shared/Flyover/Sources/FlyoverWebThumbnail.swift) stop at 1,024 pixels, so converting only those avoids the size limit and preserves the raw PNG link. An optimization during Pages rendering alone leaves the daily ZIP and its transfer unchanged.

### What did the Pages workflow spend time on?

We inspected five successful [App Install Site runs](https://github.com/kyleve/Stuff/blob/9c3fd2700aecdfa4462c12795ef0c5d8a9446487/.github/workflows/installer-pages.yml#L34-L60) on main from December 25–26. These are selected **step durations in seconds**, calculated from GitHub’s start and finish times. Each run produced a single Pages artifact of about 429 MB.

| Run | Install dependencies | Installer and editor | Prepare Flyover | Package and upload | Deploy |
| --- | ---: | ---: | ---: | ---: | ---: |
| [51976041107](https://github.com/kyleve/Stuff/actions/runs/51976041107) | 55 | 4 | 33 | 14 | 23 |
| [51929757377](https://github.com/kyleve/Stuff/actions/runs/51929757377) | 65 | 4 | 32 | 15 | 6 |
| [51882342560](https://github.com/kyleve/Stuff/actions/runs/51882342560) | 67 | 4 | 28 | 16 | 22 |
| [51869862741](https://github.com/kyleve/Stuff/actions/runs/51869862741) | 45 | 3 | 27 | 13 | 27 |
| [51866180742](https://github.com/kyleve/Stuff/actions/runs/51866180742) | 47 | 2 | 25 | 13 | 22 |
| **Median** | **55** | **4** | **28** | **14** | **22** |

[Flyover on main](https://github.com/kyleve/Stuff/blob/9c3fd2700aecdfa4462c12795ef0c5d8a9446487/Tools/Flyover/flyover_pages.py#L63-L125) downloaded an archive **with** its viewer, verified it, copied files and versioned images. The 28 seconds include all those operations. The [0.40-second viewer build](#what-does-flyover-reuse-save) was a separate local measurement. These runs give a baseline for [sharing setup](05.2-offline-assembly.md#who-queues-the-refresh). They do not time the proposed workflow or isolate network costs.

### Can a newer run number contain older Pages?

Yes. At [`91d132a91`](https://github.com/kyleve/Stuff/blob/91d132a9121574e59c9676a00b44fd33b6235f49/.github/workflows/installer-pages.yml#L77-L101), use [the retention test’s fake GitHub CLI](https://github.com/kyleve/Stuff/blob/91d132a9121574e59c9676a00b44fd33b6235f49/Tools/Flyover/Tests/test_flyover_retention.py) to run the actual Bash freshness check shared by deployment and cleanup.

1. Run 10 built a site. In the simulation run 9 then reran in full with newer data, such as [a retirement](#what-survives-retirement). Its build and deploy attempts matched, so the guard accepted it.
2. Retry just the deployment of run 10. The fake API’s highest run number was still 10. The guard returned `current=true` for its **older** artifact. With run 11 pending instead, it skipped run 10.

The probe exercised the guard with synthetic responses. It never deployed or deleted anything. [05](05-flyover-and-pages.md#how-should-pages-retry) will require a fresh build for both deployment and cleanup.

No existing model covers Pages. With one queue and one complete artifact, [focused checks](05-flyover-and-pages.md#acceptance-and-verification) can exercise a stale retry, a displaced request and an interrupted submission directly. Revisit modeling if we introduce concurrent publishers or store independent live versions.

## Can a workspace tool see a real cross-language dependency?

[The #814 reader](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped) was synthetic. The last row below uses a **real, unmodified consumer**. [Flyover's catalog test](../../Web/Flyover/tests/catalog.test.ts) reads [a native manifest](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) outside all three npm workspaces.

Each cell reports which *site unit commands* appeared in Turbo's dry run. F is Flyover. I is InstallerKit. A dash means neither. The synthetic data-only package has no runnable unit script. Mosaic was absent throughout.

| One-file edit | Force the commands | Default packages | Task inputs | Plus dependency order | Explicit file inputs |
| --- | --- | --- | --- | --- | --- |
| Private Flyover CSS, no reader | F 15/15, I 4/4 | F | F | F | F + I |
| Same CSS, reader only on target and merge | F 15/15, I 4/5 | F | F | F | F + I |
| Shared CSS exported by a package declared by both | F 15/16, I 4/5 | F + I | — | F + I | F + I |
| Real fixture version changed to 999 | F 14/15, I 4/4 | — | — | — | F |

The last column hardcodes the reads **including in the control**. It fixes both missing consumers and runs an unnecessary site on the private change. The lesson is to make these declarations part of what actually supplies the files. A second list kept just for CI can drift again.

### Reproduce the affected runs

Use a temporary Git history with the same source, a root `packageManager` of `npm@11.19.1` and `turbo.json` containing `{"tasks":{"test:unit":{"cache":false}}}`. Install Turbo outside the repository. Ignore `node_modules`, `.turbo` and Python caches. Commit configuration before branching. Keep identical configuration across the two compared commits.

- Create a topic changing only `--accent: #3157e8;` to `--accent: #196283;` in [tokens.css](../../Web/Flyover/src/styles/tokens.css). First compare with the unchanged parent. Then add the linked #814 test on a separate target branch and merge the topic there. The added fifth installer test passes on the target. Compare **target to merge**, where only the CSS differs. The two separate loader tests passed with both colors. Copying the reader alone to a site directory without Flyover gave `ENOENT`. Restricting Node to the site in the full tree gave `ERR_ACCESS_DENIED` naming the sibling stylesheet.
- On a separate base append `Web/Theme` to the root `package.json` workspace list. Create the package as `stuff-theme@1.0.0` with `exports: {"./tokens.css":"./tokens.css"}`, both consumers depending on version `1.0.0` and equivalent assertions using `new URL(import.meta.resolve('stuff-theme/tokens.css'))`. Install and commit the workspace lock before changing the shared copy's accent. The new assertions pass at the base. The trial tests read the new package directly, without migrating the sites' production styles.
- Separately change only `schemaVersion` of the shared native fixture. Force both sites at each revision. Use the workspace's `test:unit` script, plus `node --test Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js` for the two separate Flyover loader cases on the style trials.

```sh
TURBO_SCM_BASE="$base" TURBO_SCM_HEAD=HEAD turbo run test:unit --affected --dry=json
npm run test:unit --workspace stuff-flyover-site
npm run test:unit --workspace stuff-installer-site
```

Read `tasks[].taskId`, then compare with the forced results. Repeat the histories with `futureFlags.affectedUsingTaskInputs` enabled. Then add `dependsOn: ["^test:unit"]` to the generic task. Finally give each site its own `<package>#test:unit` definition with `cache: false` and `inputs` containing `$TURBO_DEFAULT$`, `$TURBO_ROOT$/Web/Theme/tokens.css` and one extra path. Use `$TURBO_ROOT$/Web/Flyover/src/styles/tokens.css` for InstallerKit and `$TURBO_ROOT$/Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json` for Flyover. In this last variant those site-specific definitions replace the generic task settings.

## Will a package catch a missing import dependency?

| Consumer using real source and tests | Declared dependency | Remove declaration, fresh install | Still undeclared, widen search |
| --- | --- | --- | --- |
| Flyover schema and image validation | 3 tests passed | `ModuleNotFoundError: flyover_values` | All workspace members installed, 3 passed |
| Agent skill installation | 6 tests, 38 assertions passed | `LoadError: file_transaction` | Add the producer's `lib` to the load path, 6 passed |

Both installers succeeded without the declaration. **Executing the installed consumer** exposed the error. Both properly installed consumers could read a supplied absolute path outside the package. Neither experiment restricted ordinary filesystem reads or subprocesses.

### Python

Make a root `pyproject.toml` with `[tool.uv.workspace]` and `members = ["members/*"]`. Use `src/flyover_values/__init__.py` for [the value validators](../../Tools/Flyover/flyover_schema_values.py). In the second project copy `flyover_schema.py`, `flyover_images.py` and `flyover_canvas.py` to `src/flyover_schema/{__init__,images,canvas}.py`, respectively. Rewrite their imports to these packages. Copy [the image tests](../../Tools/Flyover/Tests/test_flyover_images.py) and `flyover_test_support.py` into a separate checks directory. Adjust imports, leaving assertions unchanged.

```toml
[project]
name = "flyover-schema"
version = "0.1.0"
requires-python = ">=3.12"
dependencies = ["flyover-values"]

[tool.uv.sources]
flyover-values = { workspace = true }

[build-system]
requires = ["uv_build==0.14.0"]
build-backend = "uv_build"
```

Use the same metadata for `flyover-values` without dependencies or sources. Set `UV_PYTHON` to the pinned interpreter. For each case give `UV_PROJECT_ENVIRONMENT` a new absolute path, run `uv lock` and `uv sync --locked --no-editable --package flyover-schema`. From outside the tree run `"$UV_PROJECT_ENVIRONMENT/bin/python" -I -m unittest discover -s "$checks"`. Delete both dependency and sources declarations for the negative control. Then replace `--package flyover-schema` with `--all-packages`.

### Ruby

Under `gems/files/lib` put [file_transaction.rb](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/file_transaction.rb). Under `gems/installer/lib` put `agent_skill.rb` and [agent_skill_installer.rb](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/Agents/agent_skill_installer.rb). Use `require "file_transaction"` across gems. Copy [the existing installer test](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/Agents/Tests/agent_skill_installer_test.rb) outside the gems and use `require "agent_skill_installer"`. Give each directory a gemspec at version `0.1.0` with `Dir["lib/*.rb"]` as its files. Name them `stuff-transaction` and `stuff-skills`. Only the latter declares `s.add_dependency "stuff-transaction", "= 0.1.0"`.

```ruby
source "https://rubygems.org"
gem "minitest", "5.25.4"
path "gems" do
  gem "stuff-skills"
end
```

With Minitest in `vendor/cache`, build both gems using `gem build` and install the local path bundle with `bundle install --local`. Use a fresh directory and lock for each variant, `BUNDLE_DISABLE_SHARED_GEMS=true`, `BUNDLE_IGNORE_CONFIG=1` and absolute `BUNDLE_PATH` and `BUNDLE_GEMFILE`. From elsewhere run `BUNDLE_FROZEN=true bundle exec ruby "$test"`. Remove the sole runtime dependency and repeat, then add `-I "$files/lib"` to Ruby. Bundler used the gem directories. The trial did not install published gems.
