# Web tooling

Use [./prototype](../README.md#browser-prototypes) to manage previews and [web lint](../README.md#python-and-web-lint) to check scripts and styles. Sites and preview commands use [Astro](Astro/README.md) for isolated builds with the shared npm lockfile.

[Workspace imports](Imports/README.md) supplies the dependency comparison with literal resource and module references from the pinned parsers.

Run `python3 -m Tools.Testing.tool_tests --group Web` for the Python checks and `mise exec -- npm run test:lint` for the lint rules.
