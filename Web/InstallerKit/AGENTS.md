# Install-site presentation

This Astro project renders the shared installer website. Read [README.md](README.md),
the [installer rules](../../Tools/InstallerKit/AGENTS.md), the [tooling rules](../../Tools/AGENTS.md),
and the [repository rules](../../AGENTS.md).

- Keep components presentational. [The catalog package](../../Tools/InstallerKit/Catalog/src/installer_catalog)
  validates the entire history, resolves trusted artwork and produces the installation URLs and manifests.
  Astro consumes only the web output. Keep signing and publication decisions out of both.
- Consume the prepared data through `src/data.ts`. Do not fetch the live catalog during rendering.
  Do not duplicate the public catalog validator in TypeScript.
- Validate the private presentation shape with `src/site-data.ts` before rendering. Keep URL and publication policy in Python.
- Preserve the homepage, app, and channel routes. Use the prepared base path for local links and assets.
  Keep installation links tied to the validated HTTPS manifest URL.
- Distinguish preparing, failed, unpublished, and retired channels. Progress links must use Python's validated workflow URL; only active published releases can render install actions.
- Render app names and commit subjects as escaped text. Never pass catalog text to `set:html`.
- Build the complete installer from one local catalog through [the installer builder](../../Tools/InstallerKit/installer_update_site.py).
  Keep the editor and the combined upload in [Pages staging](../../Tools/Pages/stage.py) and [its workflow](../../.github/workflows/installer-pages.yml).
  Keep generated files isolated so previews and snapshot builds can run concurrently.
- Use [the scenario factory](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) for previews and tests.
  Prepare a fresh file for every workspace unit run. TypeScript reads `INSTALLER_UNIT_DATA` without launching Python.
  Snapshots must consume the production build, including its emitted CSS and artwork.
- Pin dependencies in the root npm workspace and commit its lockfile. Run the type check,
  retained installer tests, and `./test ToolsSnapshotTests --review` after presentation changes.
