# Website

[Site preparation](Sources/installer_site_data.py) accepts a catalog, repository and feed URL.
It validates the publication, reads registered artwork and prepares the data, assets and exact-build manifests for [Astro](../../../Web/InstallerKit/README.md).
`render_site` in [the site builder](Sources/installer_update_site.py) returns the complete set of files for local builds, snapshots and Pages.
[Preview scenarios](Fixtures/installer_update_fixtures.py) exercise the same path with offline examples.

Use the [installer workspace commands](../../../Web/InstallerKit/README.md#production-build) for a single site.
[Pages](../../Pages/README.md) combines the rendered files with the other registered sites.
