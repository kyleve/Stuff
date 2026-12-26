# Workspace imports

[workspace_imports](Sources/workspace_imports.py) takes checkout-relative paths and source strings. It returns known specifiers by file and the paths whose inputs are incomplete. Always inspect both results. A dynamic import can sit next to a forbidden import of another site's tests.

The [parser](Sources/workspace_imports.mjs) reads the supplied bytes using the locked Astro, typescript-eslint and PostCSS dependencies. It never imports a component or executes site configuration. `local_import` resolves a path to the workspace boundary. Module-relative URLs resolve beside the file. A bare string passed to Node's filesystem API resolves from the workspace's working directory.

Use imports for checkout inputs. [InstallerKit](../../../Web/InstallerKit/src/site-input.mjs) reads a generated catalog from the environment supplied by [its producer](../../InstallerKit/Website/Sources/installer_update_site.py). Keep [the catalog adapter](../../../Web/InstallerKit/src/site-input.mjs) read-only. A different reader, assignments in the adapter or a local definition of `process` make the input uncertain. Playwright downloads expose streams, and [Flyover](../../../Web/Flyover/tests/browser/server.mjs) serves its completed build with Vite. Neither needs a guess about a temporary path.

Run `mise exec -- npm ci` at the repository root, then `mise exec -- python3 -B -m unittest Tools.Web.Imports.Tests.test_workspace_imports`.
