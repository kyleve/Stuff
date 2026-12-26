# 03a · Can Flyover reuse yesterday’s Where screenshots?

- Status: complete
- Depends on: [03 · Installer handoff](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Summary

Flyover builds its viewer during export, so it was unclear whether a web edit really needed another simulator capture.

1. **One Where capture worked in [two Linux viewers](#did-both-viewers-reuse-the-capture).** The screenshots stayed identical when the accent color changed.
2. **The Mac captured screenshots without Node or Astro in a [narrower scheme](#which-build-needed-node).** The trial bypassed the public export command and left it unchanged.
3. **Use Flyover’s existing Python validators in [05](05-flyover-and-pages.md#can-the-viewer-run-without-capture).** The trial found no need for another installed package. [Keep InstallerKit’s installed command](#what-to-keep) and pass its Astro workspace directly.

## What did the prototype test?

Can a web developer change Flyover’s accent color and test it with yesterday’s Where screenshots without Xcode? Can the simulator produce those screenshots without Node or Astro?

Try both in a disposable prototype. Does Flyover need an installed Python package to separate capture and presentation? Could we simplify [InstallerKit](03-installer-handoff.md#decision-after-the-trial) without breaking older commands or testing stale code? Keep the evidence and discard the prototype.

## What crosses the boundary?

[InstallerKit](03-installer-handoff.md#one-catalog-two-outputs) needs to catch invalid releases even when the website looks right. Checking the full catalog catches those errors. A fresh install with the wheel cache disabled makes sure the check runs the [edited Python source](experiments.md#will-a-new-environment-pick-up-edited-source).

[Flyover’s Swift exporter](../../Apple/Shared/Flyover/README.md#static-web-export) writes a manifest, full screenshots and thumbnails. A missing thumbnail can escape notice until someone zooms out. Try checking the complete image inventory with Flyover’s existing modules before introducing any packaging.

| Part of the trial | Inputs | Evidence to keep |
| --- | --- | --- |
| Capture A | One Where export on the simulator, `phone-light` only | Actual source revision, local changes, profile, manifest and PNG counts and hashes |
| Viewer A | Original viewer source plus a copy of capture A | A real thumbnail loads and the inspector opens its full screenshot |
| Viewer B | Same capture A, one light-theme color edit | The new color appears. The manifest and every PNG still match A. |

Today [dev mode](../../Tools/Flyover/flyover_site.py) copies only captures, yet [validation](../../Tools/Flyover/flyover_manifest.py) first requires the old viewer to be intact. Give neither build the old HTML, CSS, scripts or `web-assets.json`. Still check the new viewer.

## Experiment design

For [Q-22](README.md#questions-and-resolutions), use one revision and the cases above. Allow one narrower native retry and one fallback. Use existing modules and the npm workspace. No new package, shared framework, publisher or CI change. Time setup and builds separately.

### 1. Produce a real capture without a web build

Start with a fresh Mac checkout, [pinned tools](../../.mise.toml), [Xcode](../../.xcode-version), simulator and LFS resources. After bootstrap, omit `node_modules`, disable automatic installs and exclude Node from mise and the search path. Log and fail calls to Node, npm and Astro during generation, build and capture. Prove the restrictions with a deliberate call first.

[Export](../../Tools/Flyover/flyover_export.py) builds the viewer first. Instead run the [registered Where test](../../.github/flyover-apps.json) from the checkout root. A temporary driver sets `id` to its `testIdentifier`, passes through `build_environment` and sets `FLYOVER_EXPORT_PROFILES=phone-light` and `FLYOVER_EXPORT_DIRECTORY` to a fresh empty directory outside the checkout. Independently record `git rev-parse HEAD` and `git status --porcelain` before capture.

```sh
./ide --no-open
./test --only "$id" --record never --skip-host-tests --no-generate
```

Run [the wrapper’s](../../test) two host checks separately in a web-enabled checkout at the same revision, outside the measurement. Use `bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh` and `mise exec -- ruby Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb`.

`--only` filters execution after the [shared scheme](../../Workspace.swift) builds [InstallerKit’s Astro fixture](../../Tests/Project.swift). If that blocks capture, narrow the snapshot scheme to `WhereUISnapshotTests` in the disposable copy, regenerate and repeat. Report both cold builds separately. Never use `--no-build` as proof.

The [Where adapter](../../Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift) can pass without writing anything. Require a fresh Where manifest for the requested profile with populated screens, full images and thumbnails. Separate the [schema, path and PNG checks](../../Tools/Flyover/flyover_manifest.py) from the viewer checks in the prototype. Keep the hashes and source record outside the served files, including any local changes.

**Fallback for the web trial only.** If capture still fails, run `./flyover export --app where --profile phone-light --output "$tmp/full"` in the unmodified, web-enabled checkout with a fresh temporary `$tmp`. Keep the same evidence. This cannot establish native independence.

### 2. Change only the viewer

Use a separate Linux environment with no native checkout mounted. Exclude InstallerKit code, capture commands, publication tools and credentials. Stage only these inputs in a fresh Git root and check for links back to excluded files.

- [Flyover](../../Web/Flyover/README.md) source, configuration and tests, the [shared v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) and [loader tests](https://github.com/kyleve/Stuff/blob/7b77d3afaa0dd5d79ba078e8c7a6369673c97206/Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js) at their original paths.
- Root `package.json`, `package-lock.json`, all workspace package manifests and `.mise.toml`. Follow [the web worker](../../Tools/CI/web_worker.py) with `MISE_NO_HOOKS=1` and `MISE_ENABLE_TOOLS=node,python`. Run `mise trust .mise.toml` and `mise install node python` to avoid depending on the agent setup hook.
- [Repository lookup](../../Tools/repository.py), [Astro launcher](../../Tools/Web/astro_site.py), [site builder](../../Tools/Flyover/flyover_site.py), [file access](../../Tools/Flyover/flyover_artifact_access.py), the manifest, schema, value, canvas, image and PNG validators, and the verified capture with its separate inventory.

From the staged Git root on Linux, run `mise exec -- npm ci` and [prepare Chromium and WebKit](../../Web/Flyover/README.md#commands). Build A, then change only the light `--accent` in [tokens.css](../../Web/Flyover/src/styles/tokens.css) from `#3157e8` to `#196283` for B. Repeat these steps for each build.

1. Revalidate the capture on Linux to get a local file allowlist and directory identity. Verify its hashes against the inventory. Compare `build.commit` and `build.dirty` with the Mac record. The [schema](../../Tools/Flyover/flyover_schema.py) checks field types. A different commit can still pass it.
2. Run `mise exec -- python3 -B -m Tools.Flyover.flyover_site build "$out"` with a fresh empty output directory.
3. Copy only the validated manifest and images using [the existing copy operation](../../Tools/Flyover/flyover_site.py). Validate the combined directory with `validate_artifact(..., require_marker=False)` before serving it.

Check both at the same nested HTTP path on loopback, with fresh browser contexts at desktop and phone widths in light mode. Check the computed accent, open the same card and compare the served thumbnail and inspector PNG against A’s inventory. Hash all capture files again. Keep the capture identity separate from the viewer edit. Compare before [Pages rewrites image paths](../../Tools/Flyover/flyover_pages.py).

Run these checks on B. Record passes, failures and skips. [Playwright’s server](../../Web/Flyover/tests/browser/server.mjs) rebuilds with synthetic data. Exclude it from the paired measurements and use a separate static server for the real files.

```sh
mise exec -- npm run check --workspace stuff-flyover-site
mise exec -- npm run test:unit --workspace stuff-flyover-site
mise exec -- node --test Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js
mise exec -- npm run test:browser --workspace stuff-flyover-site
```

### 3. Try to fool each check

Each case started from a good copy. The original capture still passed afterward.

| Change | First check to fail |
| --- | --- |
| Remove `EvidenceListView`’s smallest thumbnail, outside all eight initial views | Capture validation found the missing file before serving. |
| Use a different expected commit or invert the dirty flag | The comparison with the independent source record caught both. |
| Set `schemaVersion` to 999 | Python rejected the manifest. [Intercepting the request](../../Web/Flyover/tests/browser/accessibility.spec.ts) with those exact bytes showed an alert and zero cards at both widths in both engines. |
| Remove B’s new stylesheet | Capture validation passed. The assembled asset check rejected the missing CSS. |
| Replace the second launch screenshot with the first, both 1206 × 2622 | Schema, PNG and dimension checks passed. The file hash caught the substitution. |

## Acceptance and verification

Report [both directions](README.md#requirements) (US-02–03, R-06–07) with commands, revisions, tool versions, actual dependencies, timings, byte comparisons and failures. A reproducible negative result can complete the experiment. Missing prerequisites, interruption or an untested direction require a retry. One pair cannot settle [Q-11](README.md#questions-and-resolutions) on older releases or justify any test skips.

[Phase 03](03-installer-handoff.md#decision-after-the-trial) added 585 net lines of non-test Python. The launcher, installed command and file assembly account for 360. Measure the same categories here, including new files. Show temporary drivers, other tooling and test scaffolding separately. This prototype covers fewer callers, so a lower line count alone cannot justify removal.

For each piece, name the failure it prevents. Recommend what to keep product-specific, what convention to share and what InstallerKit could safely drop, if anything. Account for [commands that start before mise](03-installer-handoff.md#which-callers-must-keep-working) and [stale wheels](experiments.md#will-a-new-environment-pick-up-edited-source).

## Recovery and limits

On interruption, stop servers and discard partial output. Keep the procedure, measurements, failures and conclusion in the plan. Remove trial servers, temporary checkouts, captures and [owned simulator state](../../.agents/references/environments.md#codex-worktree-specific-instructions). Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No production edits, live writes, signing, reference updates or changes to ordinary validation.

## Decisions and revisions

December 23, 2026. The owner chose this comparison after [03](03-installer-handoff.md) and asked to retain the [InstallerKit follow-ups](README.md#what-remains-for-installerkit). The result informs the design of 05. It does not deliver independent releases. [The trial results](#what-to-keep) answer Q-22 under [the reviewed revision](README.md#review-and-delivery).

## Progress and resume point

### Which build needed Node?

Both detached Mac copies started at [`2d19971e9`](https://github.com/kyleve/Stuff/tree/2d19971e902b8eae0b5442a60576caa1b6d4ef35) with 1,138 LFS files, fresh build products and a new iPhone 17 simulator on iOS 27.2. Xcode 27.2 (27B52), Tuist 4.200.5, Ruby 3.4.10 and Python 3.12.16 used the existing tool and dependency caches. The [commands above](#1-produce-a-real-capture-without-a-web-build) ran once per copy.

| Snapshot bundles in the scheme | Generation | Build for testing | Whole `./test` | Result |
| --- | ---: | ---: | ---: | --- |
| All six, clean checkout | 13.89 s | 44.29 s | 132.39 s | Exit 65 before capture |
| Where alone | 14.35 s | 72.08 s | 326.21 s | One export, 161.84 s test phase |

`--only` still scheduled [ToolsSnapshotTests](../../Tests/Project.swift). Its “Prepare install-site snapshot fixtures” step stopped at “Install the web dependencies”. Removing the five other entries in [`snapshotTests`](../../Workspace.swift) was the sole edit. Where still linked native InstallerKit and InstallerKitUI. Only one build reached the test, so the times measure different work.

Each time, guards at the front of `PATH` and around mise rejected all nine control calls. Neither generation nor testing hit a guard or created `node_modules`. The guards covered command lookup. An absolute path could bypass them. The two host commands passed separately, including 2 loader, 15 viewer and 2 Ruby cases.

The independent Git record matched the manifest (`dirty=true` for the scheme edit). `where` / `phone-light` yielded 64 screens, 226 full PNGs and 900 thumbnails. The Mac checked and hashed all 1,127 files in 1.47 s (238,253,995 bytes). The inventory maps relative paths to SHA-256 hex in sorted, compact JSON without a trailing newline.

```text
Manifest   b163a4b7d5ad1e7bbbf42d3ea9ed8d9d0fce6033676c3e310c3555abbd72d665
Inventory  392e2b891cd275a4e16fa80cbe1ef47684273b88be93f28a5130d294bb72307c
```

### Did both viewers reuse the capture?

Yes. The [Linux inputs](#2-change-only-the-viewer) matched the checkout by SHA-256 before the trial edits. The 71 files included ten Python modules. A fresh Ubuntu 24.04.5 arm64 guest had no host mounts, Xcode, capture command, installer code or publishing credentials. With mise 2026.10.25, installing Node 24.22.0 and Python 3.12.16 took 8.92 s. npm 11.19.1 installed 576 packages in 8.84 s (`npm ci --no-audit --no-fund`). Playwright 1.64.1 installed both browsers and dependencies in 89.46 s.

| Viewer at `/atlas/` | Check input and hashes | Astro build | Copy, validate and hash | Identical capture files |
| --- | ---: | ---: | ---: | ---: |
| A · original `#3157e8` | 3.49 s | 0.52 s | 3.56 s | 1,127 / 1,127 |
| B · only `--accent` changed to `#196283` | 3.52 s | 0.50 s | 3.62 s | 1,127 / 1,127 |

The CSS, HTML and asset list changed. The JavaScript was byte-identical. Neither build received an old viewer. The unmodified validator rejected the raw directory for missing `index.html` and accepted both assembled directories, 1,131 files apiece.

All eight real-data checks passed in Chromium 156.0.8078.4 and WebKit 27.2. Both showed the expected accent on the visible inspect button for `WhereUI.LaunchSplashView`. Each browser received the same manifest and image bytes as the Mac. The thumbnail measured 118 × 256 at 1280 × 900 and 59 × 128 at 390 × 844. Both opened the same 1206 × 2622 screenshot.

The [four Linux checks](#2-change-only-the-viewer) on B reported zero Astro diagnostics, 15 unit and 2 loader passes, and 199 synthetic browser passes with [five expected skips](../../Web/Flyover/tests/browser/quality.spec.ts) because only Chromium portrait runs the touch injection case. No failures. On the Mac, `python3 -B -m unittest Tools.Flyover.Tests.test_flyover_{manifest,artifact_access,bundle,images,canvas,png,schema,schema_values}` passed 33 cases before and after the validator split.

### What to keep

**Share the practice of passing verified files.** Each producer owns its data. Consumers accept named inputs and check the assembled output. Keep the formats and checks specific to their products. Flyover needed no shared runner or installed Python package.

| Non-test Python, net lines | [InstallerKit 03](03-installer-handoff.md#decision-after-the-trial) | Disposable Flyover trial |
| --- | ---: | ---: |
| Environment launcher | 128 | 0 |
| Installed command | 77 | 0 |
| File handoff and assembly | 155 | 47 |
| Other changes | 225 | 9 |
| Total | 585 | 56 |

The 47 new lines checked the source record and file hashes around the existing copy operation. Splitting the validator added 26 lines and removed 17. Flyover reused an existing CLI, PNG checks and descriptor-based copy. It exercised one app, one profile and no publishing callers. Those totals cover different work.

Separately, three disposable Python drivers took 77 lines (37 capture, 18 measurement, 22 build). Counting them gives 133 lines. The test scaffolding added 91 Python lines for faults and the copy comparison, 110 JavaScript lines for browser checks and 40 shell lines for isolation. The scheme edit removed five Swift lines. Counts include new files, blank lines and comments. They exclude setup commands and reporting.

**Flyover.** In [05](05-flyover-and-pages.md#can-the-viewer-run-without-capture), pair a dedicated scheme with a capture-only command that leaves Astro and the host checks to separate steps. Keep the shared scheme for ordinary tests. A second copy of the validated capture with `captures_only=False` produced the same 1,127 files. Once [dev](../../Tools/Flyover/flyover_site.py) gets the capture list and preview gets the complete list, drop the second filename filter. Keep the directory identity, no-follow reads, exclusive writes and marker check for existing local atlases.

**InstallerKit.** Keep the [installed command](../../Tools/InstallerKit/Catalog/src/installer_catalog/__main__.py). Running it in isolation exercises the packaged code. It checks the whole batch before writing. [Pre-mise callers](03-installer-handoff.md#which-callers-must-keep-working) need importable source. The [launcher](../../Tools/InstallerKit/catalog_project.py) pins the tools and bypasses [stale wheels](experiments.md#will-a-new-environment-pick-up-edited-source) when installing. [Assembly](../../Tools/InstallerKit/installer_files.py) checks each page’s actions against the feed and exact manifests regardless of how Python loads.

The [current workflow](../../.github/workflows/installer-pages.yml) installs Python and uv. Revisit the download fallback when [older Node-only jobs](https://github.com/kyleve/Stuff/blob/effb34f1eaaaebeb8376b087f0f5de57bf42112a/.github/workflows/installer-pages.yml#L34-L42) can no longer retry against main and all callers supply those tools.

**One simplification for 05.** [The renderer](../../Tools/InstallerKit/installer_update_site.py) passes the workspace through `INSTALLER_SITE_WORKSPACE` so `build_astro` can read it back. On the Mac we compared `render_site` with a direct call to `run_build`. We staged the same input with `stage_input`, removed that key and passed the workspace path as an argument. We joined both outputs with the same installation files.

Across the [nine scenarios from 03](experiments.md#what-can-a-green-website-miss), all 144 files matched byte for byte with registered artwork. With registration data omitted (`registry=None`), all 130 matched. Each variant of the separate probe used 43 Python lines. Astro kept its cache in the workspace. Interrupting a simulated dev server launch returned exit code 130 and removed the directory identified by [`--root`](../../Tools/Web/astro_site.py). Drop the key and wrapper when updating the [cache](../../Tools/InstallerKit/Tests/test_installer_update_site.py) and [interruption](../../Tools/InstallerKit/Tests/test_installer_site_preview.py) tests. Keep the isolated workspace.

### Limits and next action

The trial used the lower-level build command and a temporary driver. Ordinary `./flyover export` still builds the viewer before capture. [The public CLI](../../Tools/Flyover/flyover_cli.py) still imports export and publication. The modified checkout and missing generated marker would each prevent [release validation](../../Tools/Flyover/flyover_bundle.py). Only this trial required a single profile and a thumbnail for every image. Replay retained v1 inputs, including older thumbnail behavior, for [Q-11](README.md#questions-and-resolutions) before adopting a design. No production, signing, publishing, test selection or CI changes.

December 23. [#820](https://github.com/kyleve/Stuff/pull/820) published the [reviewed evidence](https://github.com/kyleve/Stuff/commit/a579023da3e66eec7a8d894ed86b1cd266ce8b73). The browser servers stopped. After a dry run, `./worktree --cleanup` removed both simulators and their Xcode caches. The Linux guest, temporary checkouts, captures and drivers were discarded. [Review](README.md#flyover-trial-results) closed Q-22. Stop here. [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point) remains an outline.
