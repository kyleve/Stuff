# 03 · Give the installer site a prepared input

- Status: outline
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md), [02a](02a-normalize-layout.md)
- Shared context: [Overview](README.md)

## Intended outcome

A contributor can run the installer site's four TypeScript tests with Node and a prepared example file. A designer can change a page and know that Pages and the WebKit snapshots use the same renderer. Neither operation should need to import the code that can publish a release.

On a clean checkout an unprivileged preparation step would run the installed Python producer against synthetic catalogs and write `unit.json`. The Node command would only read that file. Keep it out of Git. A developer needs the preparation command once and after input changes, or the same prepared artifact from the build. The precise bootstrap command remains open. See [the tested flow](experiments.md#can-the-installer-site-consume-an-artifact).

This is the first proposed package after [the host move](02a-normalize-layout.md). Read the artwork paths from the updated app registration. Keep full CI throughout. [The trial](experiments.md#can-the-installer-site-consume-an-artifact) showed that an installed producer and a staged site can reproduce all 12 pages exactly. A production implementation still needs a clean bootstrap, a real caller and compatibility with the trusted deployment.

## Known design and assumptions

1. Start with one private Python project under `Tools/InstallerKit/Presentation/`. Keep registration display fields, catalog validation, OTA URL and manifest construction in importable modules. Take catalog, base URL, repository, registration data and artwork location as arguments. Do not import [the feed writer](../../Tools/InstallerKit/installer_update_feed.py) to validate a catalog. Move the pure code once and have the existing callers import it.
2. Pin Python and uv with mise. Use a `pyproject.toml` workspace, one lock, `src/installer_presentation` and external tests. Keep the root commands and deployed entry points stable. Validate a non-editable install from outside the checkout. The ordinary tests, local preview, native build and Pages should invoke the same producer. Keep the synthetic scenario factory in test support.
3. Give [Node tests](../../Web/InstallerKit/tests/site-data.test.ts) only `unit.json`. Give [the existing Astro renderer](../../Web/InstallerKit/astro.config.mjs) `site.json` and `public/`. Pages and the native adapter consume the rendered directory. The native adapter owns inlining and the existing `InstallerSiteSnapshots.json` structure. The renderer owns HTML and CSS. Keep the [Swift consumer](../../Tools/SnapshotTests/InstallerSiteSnapshotTests.swift) unchanged.

The [tool runner](../../Tools/repository.py) discovers `Tools/<group>/Tests`. It would silently miss `Presentation/tests`. Add an installed-package test command to required CI and keep the existing suites running. Show that deliberately breaking a new test fails the required check. Scope the [private tool rule](../../Tools/AGENTS.md) and [qualified import rule](../../Tools/InstallerKit/AGENTS.md) to allow this one private distribution while keeping the root commands.

Build into new directories. Reject missing, malformed or incompatible inputs before replacing prior output. Make it possible to run the entire operation twice from an empty output directory. A staged directory is a data contract. Production workers must still be separated by authority.

## What would prove it?

- From a fresh setup, run the command at the root and from elsewhere. Verify that removing the installed project fails even with checkout sources nearby. Record bootstrap time and the dependency footprint for each caller.
- Compare nine scenarios, the four Node assertions, 12 named offline pages and the actual `ToolsSnapshotTests` run. Separately check catalog, public assets, manifests and install URLs. Mutate CSS, artwork, URL and a catalog field one at a time. Missing artwork and test JSON must fail independently. Change the producer or a catalog and supply the previous, well-formed `unit.json`. Regenerate it or reject it before the tests run.
- Build a fourth registered app's display data without signing access. Test a retired app whose old catalog still has releases. Keep the current main controller able to validate the proposed source. Never evaluate proposed package code in a privileged installer job.

## Refinement trigger and resume point

The owner chose this slice on December 23 ([Q-07 and Q-09](README.md#questions-and-resolutions)). On the next planning request, map callers of the moved pure functions, choose the compatibility window and identify which old launchers must remain callable [under Q-10](README.md#questions-and-resolutions). If a second consumer justifies it, extract shared catalog code into its own distribution. Stop at one working handoff. Postpone signing, general package conversion and Pages assembly changes.

[US-02, US-03 and R-05–07](README.md#requirements) apply. [X-01–03](README.md#not-required-and-explicitly-avoided) bound the current PR. No implementation started.
