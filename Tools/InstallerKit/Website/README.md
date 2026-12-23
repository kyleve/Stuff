# Website

[Site preparation](Sources/installer_site_data.py) accepts a catalog, repository and feed URL.
It validates the publication, reads registered artwork and prepares the data, assets and exact-build manifests for [Astro](../../../Web/InstallerKit/README.md).
`render_site` in [the site builder](Sources/installer_update_site.py) returns the complete set of files for local builds, snapshots and Pages.
[Preview scenarios](Fixtures/installer_update_fixtures.py) exercise the same path with offline examples.

Run `python3 -m Tools.InstallerKit.Website.Fixtures` from the repository root to get the nine catalogs as prepared JSON on stdout.
The [site data test](../../../Web/InstallerKit/tests/site-data.test.ts) parses this output without reading artwork.
The [snapshot builder](../../Tests/Fixtures/installer_update_site_snapshots.py) renders the same catalogs with real artwork and CSS.
[ToolsSnapshotTests](../../../Tests/Project.swift) consumes the resulting `InstallerSiteSnapshots.json`.

Use the [installer workspace commands](../../../Web/InstallerKit/README.md#production-build) for a single site.
[Pages](../../Pages/README.md) combines the rendered files with the other registered sites.
