# 03a · Can Flyover reuse yesterday’s Where screenshots?

- Status: ready
- Depends on: [03 · Installer handoff](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Deliverable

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

- [Flyover](../../Web/Flyover/README.md) source, configuration and tests, the [shared v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) and [loader tests](../../Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js) at their original paths.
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

Start each case from a good copy. Record the first check that detects the change and any defect that passes through.

| Change | Expected observation |
| --- | --- |
| Remove a declared thumbnail from a screen outside the initial view | Capture validation fails before serving, even if the first screen looks right. |
| Change the expected capture commit without touching the viewer | The handoff rejects the mismatch. Changing only the viewer revision remains valid. |
| Set `schemaVersion` to `999` | Python rejects the manifest. Independently [intercept the manifest request](../../Web/Flyover/tests/browser/accessibility.spec.ts) with the same bytes and require a visible error with no cards. |
| Remove a declared stylesheet from the **new** viewer | The assembled viewer fails validation. The original capture remains usable. |

## Acceptance and verification

Report [both directions](README.md#requirements) (US-02–03, R-06–07) with commands, revisions, tool versions, actual dependencies, timings, byte comparisons and failures. A reproducible negative result can complete the experiment. Missing prerequisites, interruption or an untested direction require a retry. One pair cannot settle [Q-11](README.md#questions-and-resolutions) on older releases or justify any test skips.

[Phase 03](03-installer-handoff.md#decision-after-the-trial) added 585 net lines of non-test Python. The launcher, installed command and file assembly account for 360. Measure the same categories here, including new files. Show temporary drivers, other tooling and test scaffolding separately. This prototype covers fewer callers, so a lower line count alone cannot justify removal.

For each piece, name the failure it prevents. Recommend what to keep product-specific, what convention to share and what InstallerKit could safely drop, if anything. Account for [commands that start before mise](03-installer-handoff.md#which-callers-must-keep-working) and [stale wheels](experiments.md#will-a-new-environment-pick-up-edited-source).

## Recovery and limits

On interruption, stop servers and discard partial output. Keep the procedure, measurements, failures and conclusion in the plan. Remove trial servers, temporary checkouts, captures and [owned simulator state](../../.agents/references/environments.md#codex-worktree-specific-instructions). Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No production edits, live writes, signing, reference updates or changes to ordinary validation.

## Decisions and revisions

December 23, 2026. The owner chose this comparison after [03](03-installer-handoff.md) and asked to retain the [InstallerKit follow-ups](README.md#what-remains-for-installerkit). The result informs the design of 05. It does not deliver independent releases.

## Progress and resume point

Planned only. After authorization, pin the baseline and start with the clean native build. Record both results, revisit Q-22 and stop for review before any implementation.
