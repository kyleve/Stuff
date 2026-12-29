# Installer website

Astro renders the shared app library, app pages, and build details.
Python prepares validated data, trusted artwork, install manifests, and the update catalog.
`src/site-data.ts` validates the private presentation data before Astro renders it. Invalid fields stop the build with a field path.
Python remains responsible for catalog identities, installation URLs, and publication policy.
The Pages workflow deploys all files together. GitHub Releases stores the signed IPAs.

## Local development

From the repository root, install the pinned tools and site dependencies and run the presentation tests.

```bash
mise install
mise exec -- npm ci
mise exec -- npm run test:unit --workspace stuff-installer-site
```

Each unit run installs the [catalog package](../../Tools/InstallerKit/README.md#website-development) into a fresh environment and prepares one JSON array from [the preview scenarios](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) without registered artwork. The TypeScript tests consume only that file. A failed preparation stops the run. To inspect the input or rerun the same cases with just Node, use the pinned Node on your path and run these commands from the repository root.

```bash
tmp="$(mktemp -d)"
python3 -B -m Tools.Tests.Fixtures.installer_update_fixtures --output "$tmp/unit.json"
(cd Web/InstallerKit && INSTALLER_UNIT_DATA="$tmp/unit.json" node --test tests/*.test.ts)
```

Start the development server with the following command.

```bash
mise exec -- npm run dev --prefix Web/InstallerKit
```

Use the printed local URL (normally `http://localhost:4321/Stuff/apps/`) or the [Tailscale link](../../Tools/README.md#astro-development-previews) when available. Astro refreshes the page after a template or stylesheet change.
The default catalog contains two apps, main builds, and PR builds.
Install links refer to synthetic fixture releases.

Select another fixture or port:

```bash
mise exec -- npm run dev --prefix Web/InstallerKit -- --fixture retired --port 4322
```

Available fixtures are `full`, `retired`, `empty`, `unavailable-history`, `missing-details`, `preparing`, `failed`, `rebuilding`, and `unpublished`.
These catalogs also supply the WebKit snapshots. Lantern Dev has light and dark [icons](../../Tools/InstallerKit/Examples/Artwork). Example Dev exercises the monogram fallback. Both are fictional, so changing a real app’s registration leaves these pages alone.

Build and serve the production output locally:

```bash
mise exec -- npm run preview --prefix Web/InstallerKit -- --fixture full
```

Dev and preview keep the catalog, artwork and install files in a [private directory](../../Tools/Web/astro_preview.py) until the server stops.
If shutdown cannot be confirmed, the command fails and prints the retained path. Confirm the server and its children have stopped before removing that directory.
Each invocation has separate generated files, including Astro and Vite caches. A preview can run alongside tests.
Dependency installation needs network access. Rendering and fixture previews work offline.

## Production build

From the repository root, give [the installer builder](../../Tools/InstallerKit/installer_update_site.py) one local catalog. The command needs no credentials or editor sources.

```bash
python3 -m Tools.InstallerKit.installer_update_site build \
  --catalog /path/to/updates.json \
  --repository kyleve/Stuff \
  --feed-url https://kyleve.github.io/Stuff/updates.json \
  --output /path/to/new-site
```

The output directory must not exist. Its parent directory must exist.
Input validation and the Astro build complete before the command exposes the output directory.
The build includes `updates.json`, exact-build manifests, artwork, CSS and HTML.
[Pages](../../Tools/Pages/assembly.py) adds the shared `.nojekyll` marker when assembling the deployment.
The feed URL supplies the deployment base path. Custom domains can use `/`.
The library lives at `apps/` relative to that base. The build leaves the site root without an index page.
You can also pass the same flags after `mise exec -- npm run build --workspace stuff-installer-site --`.
Build the [Station Type editor](../SubwayMosaic/README.md#github-pages) separately using its own public URL.

## Structure and contracts

`src/pages/` owns routes. `src/components/` owns reusable presentation.
`src/layouts/SiteLayout.astro` supplies the shared document and stylesheet.
`src/data.ts` describes the private presentation input from Python.
The public update schema remains in the Python publication tools and InstallerKit.
PR build information includes an explicit **Pull request** link to GitHub, including for older releases without title metadata.

PR pages and the app's PR list show preparing or failed builds with a link to their workflow attempt.
A preparing first build has no install action. During a rebuild, the previous successful release remains installable.
Inactive channels with no published history or progress show **No build yet**. Previously published retired channels keep their retirement page.
Pages are static: refresh after deployment to see changed status or a newly published build.

[The site launcher](../../Tools/InstallerKit/installer_site_data.py) supplies the catalog, public registration fields and artwork root to the installed producer. Astro reads only `site.json` and the referenced PNGs. The separate installation output contains `updates.json` and manifests for every retained release on an active channel.
The development server overlays the fixture's installation files in a temporary public directory. Preview serves the checked InstallerKit files and exact manifests. Station Type and Flyover join during publication. WebKit captures use only the web output.
[Pages staging](../../Tools/Pages/stage.py) builds the installer, editor and selected viewers offline. [The workflow](../../Tools/InstallerKit/README.md#shared-hosting) rechecks the catalog immediately before uploading the complete site.
`../../Tools/InstallerKit/installer_site_preview.py` supplies fixture data to the same templates.
The root `.mise.toml` pins Python, uv and Node. The root `uv.lock` and `package-lock.json` lock the producer and site dependencies.
Flyover shares this toolchain through `Tools/Web/astro_site.py`. The sites retain separate configurations, data, and outputs.
The launcher first finds mise through `PATH`, then checks its data directory, the standalone installer location, and Homebrew locations.
Data directory discovery honors `MISE_DATA_DIR`, then `XDG_DATA_HOME`, with `~/.local/share/mise` as the default.
This also supports Xcode and snapshot commands with a minimal `PATH`.

## Validation

From the repository root:

```bash
mise exec -- npm run check --workspaces --if-present
mise exec -- npm run test:unit --workspace stuff-installer-site
python3 -B -m Tools.InstallerKit.catalog_project test
python3 -B -m Tools.Testing.tool_tests --group InstallerKit
./test ToolsSnapshotTests --review
```

The retained tests exercise validation, escaped text, routes, manifests, build failures, and concurrent builds.
The WebKit tests compare production output on iPhone and iPad in light and dark appearances.
Their adapter inlines the emitted CSS and images for offline capture.
