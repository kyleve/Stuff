# 05 · Give Flyover a capture artifact and Pages a single assembler

- Status: outline
- Depends on: [03](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Summary

Flyover’s export command builds the viewer before it captures screenshots, and the installer builds an unrelated site.

1. **Test the viewer with an existing atlas.** Its manifest, screenshots and thumbnails should be enough to exercise navigation.
2. **Export a new app without changing the viewer.** Keep capture credentials out of the website.
3. **Assemble Pages from three separate outputs.** Check links and reject path collisions before uploading the site.

## Known design and assumptions

Today the [app registry](../../.github/flyover-apps.json) names a method in `WhereUISnapshotTests`. [The exporter](../../Tools/Flyover/flyover_export.py) coordinates capture, validation and local assembly. A [shell suite](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) even runs browser-side loader tests. [InstallerKit's site command](../../Tools/InstallerKit/installer_update_site.py) also builds the unrelated Mosaic editor before the [Pages workflow](../../.github/workflows/installer-pages.yml) adds Flyover.

Start by making the existing v1 atlas a standalone input.

- The Swift library owns catalog and capture semantics. Each app owns its adapter. Give export a dedicated hosted entry point. Keep a deterministic capture smoke case in validation. Running snapshots must never request live publication.
- The capture job produces `manifest.json`, original PNGs, thumbnails and source identity. A Python package validates schema, image coverage, paths and limits. The viewer consumes a valid atlas without running the producer. Make [the shared v1 fixture](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) an explicit resource of the Swift tests, [Python schema tests](../../Tools/Flyover/Tests/test_flyover_schema.py) and TypeScript viewer tests. Put the loader cases with the viewer. Keep shell tests for the public CLI, failures and recovery after interrupted replacement.
- Later, make one Pages owner assemble the installer root, Mosaic under `/subway-tile/` and Flyover under `/flyover/`. Each supplies its own output directory. Fail on collisions. Validate deployed paths, asset digests, catalog links and compatibility before upload. Keep unsigned capture separate from write access. Run retention only after a successful deployment, preserving the deployed and newest releases.

## Refinement trigger and resume point

After the first staged website, compare the [#814 experiments](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/13-module-boundaries.md) with current capture and publication. Identify supported older viewer and atlas combinations [under Q-11](README.md#questions-and-resolutions) on how to serve older exports. Test a new app, an old supported manifest and a missing thumbnail independently. Set `schemaVersion` to 999 in the native fixture and verify the viewer rejects it. Check preview, failure recovery and a complete temporary Pages tree without uploading.

[US-02, US-03 and R-04–07](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). Preserve `./flyover` and stable hosted URLs. No implementation started.
