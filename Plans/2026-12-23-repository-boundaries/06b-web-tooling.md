# 06b · Let each website own its preview and tests

- Status: outline
- Depends on: [06a · Managed previews and independent checks](06a-command-ownership.md#which-command-runs-web-prototypes)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

In a [disposable copy](README.md#what-can-the-three-astro-sites-share), removing the native exporter broke even `npm run dev -w Web/Flyover -- --help`. The viewer alone staged the same synthetic files for a stand-in server. That shortcut bypassed the public path checks. It shows where the dependency can end. The real preview still needs those checks.

1. **Let a web developer run one workspace independently.** Keep Flyover’s viewer usable with an existing capture when native recording is unavailable.
2. **Share the work of serving temporary files.** Keep the inputs and their validation with each product.
3. **Give Station Type ownership of its browser setup.** Let CI request the suite and verify its results without knowing the editor’s route.

## What should the sites share?

All three products use the [same pinned Astro launcher](../../Tools/Web/astro_site.py) and already have `check` and `test:unit`. [06a](06a-command-ownership.md#which-command-runs-web-prototypes) gives Station Type the `dev` entry point the other two already have. Keep `test:browser` where a browser suite exists.

| Existing owner | Input that must stay explicit | What to compare during refinement |
| --- | --- | --- |
| [Flyover](../../Web/Flyover/README.md#commands) | Dev uses current source with a validated capture. Preview serves an existing export. | Let npm and `./flyover` call the same private preview operation. Keep caller-relative `--output`, the default path, automatic port choice, path checks and private copy. |
| [InstallerKit](../../Web/InstallerKit/README.md#local-development) | A fixture supplies the catalog, artwork and install manifests. | Compare [its foreground server](../../Tools/InstallerKit/installer_site_preview.py) with [Flyover’s](../../Tools/Flyover/flyover_site.py). Both need to keep temporary files until the child exits and clean up on interruption. |
| [Station Type](../../Web/SubwayMosaic/README.md#github-pages) | Browser CI uses a fresh production build at `/Stuff/subway-tile/`. | Try a self-contained `test:browser`, following [Flyover’s example](../../Web/Flyover/playwright.config.ts). Keep the ability to target an explicit local preview. |

The [managed previews in 06a](06a-command-ownership.md#which-command-runs-web-prototypes) can outlive the calling terminal because the project stays on disk. A background server reading a discarded temporary catalog would fail. Compare sharing only the wait, interruption and cleanup logic. Each product keeps its temporary files and environment. Preserve [InstallerKit’s restricted build environment](../../Tools/InstallerKit/installer_update_site.py#L23-L33).

## Which editor should the browser suite test?

A developer leaves yesterday’s editor running on port 4397. A test against that process can pass even when today’s editor fails to build. [CI](../../Tools/CI/web_worker.py#L89-L115) must always test a fresh production build from its checkout. For local runs, compare making a fresh build the default with retaining today’s preview default. Preserve explicit `MOSAIC_URL` for testing a chosen preview. [Q-59](README.md#questions-and-resolutions) leaves that local decision to refinement.

The [worker](../../Tools/CI/web_worker.py#L66-L86) and [GitHub-specific test setup](../../Web/SubwayMosaic/tests/browser/renderings.spec.ts#L30-L38) each name the same Git LFS files. Identify one owner for the editor’s rendering references. Keep downloads in CI setup and reject missing files or unresolved pointers. Local comparisons stay offline.

## Refinement trigger and resume point

After 06a, compare current and proposed workspace commands on the same fixtures. Try a real Flyover preview without capture tools, missing and unsafe inputs and a stale editor on the default port. Test interruption, browser failure and a [CI timeout](../../Tools/CI/web_worker.py#L26-L64).

Also try a successful browser command whose child keeps writing. The [06a.5 trial](README.md#can-a-successful-step-leave-a-writer) showed that the outer timeout cannot stop the web worker’s separate group. Check cleanup inside the worker before the next suite starts.

Require unchanged inputs, no surviving test server and the same browser coverage, failures and reports. Give [07](07-circleci-macos.md) the verified commands and results.

The owner selected this work on December 26 in [Q-58](README.md#questions-and-resolutions). The specific interfaces above are proposals. [US-01–03 and R-06–07, R-12, R-15, R-18](README.md#requirements) apply. Keep [the exclusions](README.md#not-required-and-explicitly-avoided), product builders, release formats, managed previews and current CI coverage. No job regrouping, provider change, test selection or new site registry here.
