# 05 · Build three websites independently

- Status: outline
- Depends on: [03 · Installer handoff](03-installer-handoff.md), [03a · Flyover trial](03a-flyover-trial.md)
- Shared context: [Overview](README.md)

## Summary

Today a broken Station Type build can block an installer update, and a Flyover export builds the viewer before capturing screenshots.

1. **Build each website on its own.** InstallerKit, Station Type and Flyover should each produce a verified archive without the other two projects.
2. **Test a new Flyover viewer with an existing capture.** Keep the simulator off. [Q-11](README.md#questions-and-resolutions) will determine which older captures must work.
3. **Check the combined site offline.** Verify all three archives together without changing the live site. [05a](05a-pages-deployment.md) owns publication.

## Which output does each product own?

Today [the installer command](../../Tools/InstallerKit/installer_update_site.py) also builds Station Type. [Flyover's Pages command](../../Tools/Flyover/flyover_pages.py) then expects an installer directory, downloads a release and checks the size of the whole site. An unrelated failure can prevent a catalog change from reaching devices. Move product-specific validation into the respective builders and site-wide checks into one assembler.

| Owner | Inputs | Complete deployable output |
| --- | --- | --- |
| [InstallerKit](03-installer-handoff.md) | One validated catalog revision, registration, artwork and templates | Library under `/apps/`, artwork, shared update feed and exact installation manifests |
| [Station Type](../../Web/SubwayMosaic/README.md) | Its own workspace and production base path | Editor and assets under `/subway-tile/` |
| [Flyover](../../Apple/Shared/Flyover/README.md) | Verified captures and a compatible viewer | Atlas index, viewers, manifests and versioned images under `/flyover/` |

Paths are relative to the existing Stuff base URL. Keep the shared root without an index page. Record source, build identity, format, paths and file digests with each output. Keep that evidence outside the served files. Hand the publisher verified, self-contained archives. A raw capture is an input to the Flyover product.

### How can we show the builds are independent?

Start each supported command in a clean workspace with shared toolchains and locked dependencies. Keep the other products' sources and outputs unavailable from setup onward. A successful build in a full checkout can hide a read of yesterday's files.

- **InstallerKit.** Build without Station Type or Flyover. Pass the isolated workspace directly to Astro. Remove `INSTALLER_SITE_WORKSPACE` and its forwarding wrapper. Repeat [the nine scenarios](03a-flyover-trial.md#what-to-keep) with registered artwork, compare the 144 files, interrupt preview and check cache isolation and cleanup. A missing active manifest must still break assembly.
- **Station Type.** Build and test the editor without an installer catalog or Flyover release. Check its deployed base path. Remove a linked asset and require a broken-link failure.
- **Flyover.** Capture without the viewer. Build a new viewer on Linux from that verified capture with no simulator, previous viewer assets or installer directory. A missing declared image must still fail.

## Can the viewer run without capture?

[App registration](../../.github/flyover-apps.json) currently names a test method. Swift owns capture semantics and each app owns its adapter. Use a dedicated export test hosted by [StuffTestHost](../../Tests/Project.swift) on the CircleCI simulator. Run it unsigned and without permission to publish. When viewer B reuses a capture from commit A, check the [capture receipt](../../Tools/Flyover/flyover_bundle.py) against A. Record B separately. Keep a deterministic capture smoke case in validation. Running snapshots must never request publication.

[03a](03a-flyover-trial.md#which-build-needed-node) showed why `--only` is insufficient. Xcode tried to prepare InstallerKit’s web fixture and stopped before Where could run. Use an export scheme that builds only the requested app’s snapshot bundle and its dependencies. Keep the shared scheme for ordinary validation.

The scheme solves only the build step. [CircleCI](../../Tools/Flyover/flyover_ci.py) invokes [the full export](../../Tools/Flyover/flyover_export.py), which builds the Astro viewer first. [The test wrapper](../../test) also runs [a host check](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) that builds the viewer. Give CI a capture-only path through the root command and verify it with Node blocked from setup through export. Run [both host checks](03a-flyover-trial.md#1-produce-a-real-capture-without-a-web-build) separately and retain the full local export. Prove the public command and CI entry point with the installer fixture absent. Record what each actually invokes, including setup. The trial's temporary driver bypassed those callers.

Today [`dev`](../../Tools/Flyover/flyover_site.py) copies only the manifest and images, yet validation requires the old viewer to be intact. [03a](03a-flyover-trial.md#what-to-keep) built two viewers from those files using the existing Python modules. Start there without installing a Flyover package. Check capture schema, image coverage, paths, hashes and limits before handing the viewer a manifest, screenshots and thumbnails. Validate the assembled HTML and web assets afterward. Preserve the CLI, local preview safeguards and full release checks. The viewer needs no publication token.

Give `dev` the validated capture file list and preview the full list. Remove the second filename filter only after repeating [03a's 1,127-file comparison](03a-flyover-trial.md#what-to-keep). Preserve directory identity, no-follow reads, exclusive writes and generated-marker checks for existing atlases.

Make [the shared v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) an explicit dependency of Swift, the [Python schema tests](../../Tools/Flyover/Tests/test_flyover_schema.py) and the TypeScript viewer tests. Move browser loader cases out of the [shell suite](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) into the viewer. Keep command failures and interrupted replacement coverage in the shell suite.

## Check the three outputs together

Give a neutral owner under `Tools/Pages` three local directories and their declared identities. Build into an empty destination. Validate digests, routes, cross-links and the [combined size limit](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits). Reject unsafe paths, collisions and incompatible versions before exposing output. Run it with builders and network access unavailable. A bad digest or overlapping route must still prevent assembly. Run it on the full validation path with synthetic data. The current deployment can use this same operation with freshly built inputs until cutover.

## Refinement trigger and resume point

Start from [03a’s limits](03a-flyover-trial.md#limits-and-next-action) and the public commands. Keep [signing and publication](04a-signing-and-publication.md) independent of these builds.

Replay retained releases to resolve [Q-11](README.md#questions-and-resolutions) on supported viewer and atlas combinations. Compare the [#814 trials](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/13-module-boundaries.md) with today's exporter and the [existing editor build](../../Tools/CI/web_worker.py). Add an app and render a supported older capture with a newer viewer. Remove a thumbnail declared by the capture and require rejection before serving, even if the first screen works. Q-11 will decide support for older exports that never declared thumbnails. Set `schemaVersion` to 999 in a copy of the shared example and require the viewer to reject it. Repeat [the replacement trial](experiments.md#can-one-product-change-on-its-own) with each product, including corrupt input, a route collision and interrupted staging. Verify `./flyover`, preview and unchanged public URLs.

[US-02–04 and R-04–07, R-09–10, R-12](README.md#requirements) apply. [X-01–03](README.md#not-required-and-explicitly-avoided) apply. Storage, the release queue and live rollout move to 05a. No implementation started.
