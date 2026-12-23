# Web tooling

Use [./prototype](../README.md#browser-prototypes) to manage previews and [web lint](../README.md#python-and-web-lint) to check scripts and styles. Sites and preview commands use [Astro](Astro/README.md) for isolated builds with the shared npm lockfile.

[Workspace imports](Imports/Sources/workspace_imports.py) reads a batch of source strings with the locked Astro, TypeScript and PostCSS parsers. It returns literal imports, including embedded script and style imports. The caller resolves these against each version's npm workspaces. A failed parse or unavailable setup leaves the boundary unverified. The parser never imports a component or runs site configuration.

Run `python3 -m Tools.Testing.tool_tests --group Web` for the Python checks and `mise exec -- npm run test:lint` for the lint rules.
