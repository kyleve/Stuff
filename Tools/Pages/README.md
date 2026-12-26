# Pages assembly

Run the following from the repository root after installing the [pinned web dependencies](../README.md#testing). Supply a local schema-3 catalog and a new directory under an existing parent. This build works offline.

```sh
python3 -m Tools.Pages.Sources.build \
  --catalog /path/to/updates.json --repository kyleve/Stuff \
  --feed-url https://kyleve.github.io/Stuff/updates.json \
  --output /path/to/new-site
```

[InstallerKit](../../Web/InstallerKit/README.md) prepares the app library, catalog, exact-build manifests and artwork. Pages builds [Station Type](../../Web/SubwayMosaic/README.md#github-pages) and every other registered site beside the library. The command prints a time for each contribution. A missing page, conflicting path, linked file or failed build discards the staging directory. The target appears only after all contributions have passed validation.

In the trusted deployment, `--published-catalog` replaces `--catalog PATH`. Only that option loads the [authenticated reader](../InstallerKit/Distribution/Sources/installer_update_feed.py), which uses `GH_TOKEN` to read the latest catalog. The builder passes catalog data to the renderer in both modes. Only a confirmed absent publication branch permits an empty first catalog. [Flyover composition](../Flyover/Sources/flyover_pages.py) runs separately against the resulting directory. It adds the latest complete released atlases or an empty landing page, checks the 1 GB limit for the entire tree and returns the deployed release tag for retention. Local assembly stops before this step.

## Add a site

The [site registry](SiteRegistry/README.md) validates the same package metadata for CI and deployment. Register the workspace and its usual checks as described in [Web checks](../README.md#web-checks-on-circleci). For a guide at `guide/`, add the following fields to its package manifest, preserving the other scripts.

```json
{
  "pages": "guide/",
  "scripts": { "build": "node build.mjs" }
}
```

The directory is a single lower-case name with a trailing slash. Use letters, digits, hyphens and underscores, starting with a letter or digit. The installer and Flyover own their existing paths. Workspaces without `pages` contribute nothing through this mechanism.

The workspace's `build` script must run `node build.mjs` or use the [editor's Python convention](../../Web/SubwayMosaic/package.json) with its own module path. Keep prebuild, postbuild, tests and deployment out of the build. Pages supplies the public base URL, including the trailing slash, and a private destination.

```sh
mise exec -- npm run build --workspace my-guide -- \
  --base-url https://kyleve.github.io/Stuff/guide/ --output /path/to/new-guide
```

Write a nonempty `index.html` and regular assets under the requested destination. Resolve links against the supplied URL. Pages checks local script, stylesheet and image references in the emitted HTML. It leaves navigation links and external assets alone. A custom domain can put the same guide under `/guide/`. Test both forms. A build uses installed dependencies and receives no publication token or catalog.

Run `python3 -m Tools.Testing.tool_tests --group Pages` for assembly and publication tests. These use temporary sites, local catalogs and simulated GitHub releases.
