# 03 · Give InstallerKit one catalog and two outputs

- Status: complete
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md), [02a](02a-normalize-layout.md)
- Shared context: [Overview](README.md)

## Summary

A working installer page could hide a catalog error that made the embedded updater reject every build.

1. **Check both outputs from one catalog.** The website lists apps, and each embedded updater reads the public feed for its own builds. Both need valid installation links.
2. **Run the four site tests with Node and a prepared example.** The ordinary npm command uses the installed Python package to regenerate it.
3. **Check the real pages in WebKit without signing an app.** All 12 offline pages matched the original renderer byte for byte.

## What can a page check miss?

Before this change, [site preparation](https://github.com/kyleve/Stuff/blob/effb34f1eaaaebeb8376b087f0f5de57bf42112a/Tools/InstallerKit/installer_site_data.py) mixed display data with files required by installed apps. A duplicate commit in an older release left the displayed data unchanged but caused two versions of [the Swift reader](../../Apple/Shared/InstallerKit/Sources/UpdateCatalog.swift) to reject the entire catalog in [a controlled trial](experiments.md#what-can-a-green-website-miss). Checking the visible pages alone would have missed the failure.

## One catalog, two outputs

The embedded updater browses builds of the current app. Astro renders the cross-app library. The website may show just the latest release of a channel while an installed app needs a manifest for an earlier build. Both must describe the same catalog revision.

```mermaid
flowchart TB
    C["Validated schema 3 catalog"] --> I["updates.json and exact<br/>install manifests"]
    C --> D["site.json and artwork"]
    D --> A["Astro pages and assets"]
    A --> W["Offline pages for WebKit"]
    A --> B["One checked installer tree"]
    I --> B
```

This flow omits the trusted catalog fetch and final Pages deployment. Each branch accepts explicit inputs. The installer joins both branches before publication. Only the web branch is needed to capture the site. Keep the Swift client, native UI and their tests in their existing modules.

## Which callers must keep working?

The [archive job](../../.circleci/config.yml) runs `circleci_archive prepare` **before** installing mise. It imports feed and installation helpers. The [planner](../../.github/workflows/installer-distribution.yml) and [per-app controller](../../.github/workflows/installer-distribute-app.yml) also run system Python from trusted main. Requiring a preinstalled wheel on these paths could break signing as soon as the shared functions move.

| Caller | Compatibility rule for this phase |
| --- | --- |
| Trusted controller, setup and archive | Keep current module paths and arguments for plan, retire, status, receipt, finish, CircleCI preparation, validation, transfer and staging. All must start without uv. Keep selected app source separate from controller code. Only trusted main supplies tools in privileged jobs. |
| [Pages](../../.github/workflows/installer-pages.yml) | Preserve `--published-catalog`, `--catalog`, repository, feed URL and output arguments. The previous workflow installed only Node through mise. Make the wrapper able to bootstrap the pinned site tools there too. |
| [Workspace scripts](../../Web/InstallerKit/package.json), [web worker](../../Tools/CI/web_worker.py) and [native build phase](../../Tests/Project.swift) | Keep dev, preview, build, unit and fixture commands. Generate fresh input for every ordinary check. Keep the existing output shape of `InstallerSiteSnapshots.json`. |

For [Q-10](README.md#questions-and-resolutions), preserve the interfaces in [deployed main](https://github.com/kyleve/Stuff/tree/04ee600398a170de52c5b326573f2a8fbb910a63) and [the stack tip](https://github.com/kyleve/Stuff/tree/92ef663957492496df36352914f3af144f6c0fcd) throughout 03, including queued and rerun workflows that check out newer main. Refresh the comparison at implementation. This phase removes no deployed entry point. [04](04-tools-and-delivery.md) must reassess callers before any removal.

## Steps

### 1. Install one private Python project

Pin Python 3.12.16 and uv 0.14.0 in [mise](../../.mise.toml). Use a root uv workspace and `uv.lock`, with one member `Tools/InstallerKit/Catalog/`, its `pyproject.toml`, `src/installer_catalog/` and `tests/`. Use the [tested build backend](experiments.md#python). Scope the exceptions in [Tools](../../Tools/AGENTS.md) and [InstallerKit](../../Tools/InstallerKit/AGENTS.md) to this private project. Register applicable new tool revisions in [the development tool manifest](../../.agents/development-tools.json). Run `./attribution` and check in the report with the pins.

Move the pure parts of [registration](../../Tools/InstallerKit/installer_apps.py), [release URL construction](../../Tools/InstallerKit/github_releases.py), [installation](../../Tools/InstallerKit/installer_installation.py) and [catalog reading](../../Tools/InstallerKit/installer_update_feed.py) once. Use package-relative imports internally. Two processes use that same source in different ways.

- **System Python.** Pre-install commands such as `circleci_archive prepare` keep importing `installer_installation`. That module imports the shared definitions via `Tools.InstallerKit.Catalog.src.installer_catalog` in the trusted checkout, as in [the compatibility trial](experiments.md#can-the-controller-still-start). Keep this subset compatible with Python 3.9. Keep checkout lookup, network clients, secret reads and test fixtures outside the package.
- **Installed Python.** The site launcher runs the producer in a separate process with an absolute, per-invocation `UV_PROJECT_ENVIRONMENT`. Exchange files between the two processes. Never put the source directory on the installed interpreter's search path. A failed sync must fail the build.

Create the lock with `mise exec -- uv lock`. For each batch, point `UV_PYTHON` at the Python executable resolved by mise and use a fresh environment. From the root, run `mise exec -- uv sync --locked --offline --no-cache --no-editable --package installer-catalog`, then `"$UV_PROJECT_ENVIRONMENT/bin/python" -I -m installer_catalog` with the inputs below. Sync once for the whole batch. In [a source-edit trial](experiments.md#will-a-new-environment-pick-up-edited-source), a shared wheel cache silently supplied old code even in a fresh environment. The package has no runtime dependencies and the pinned uv includes its build backend.

### 2. Separate installation files from presentation

Give the installed producer a local catalog, public Stuff repository and feed URL, registration display fields including app and bundle identities, and an explicit artwork root. The launcher resolves checkout resources and fetches a published feed when requested. Isolate the authenticated read. Use [mise resolution](../../Tools/Web/astro_site.py) and `mise install python uv` if the old Pages invocation lacks the pins. Validate arguments before requiring tools. Keep fixture generation offline with preinstalled tools. An absent branch allows an empty catalog. A missing file on an existing branch, failed read or invalid document stops the build. Pass only the required tool and input environment to preparation and rendering. Keep the fetch credential out of both.

Validate the complete retained history before emitting either output. Check identities, active state, release order, unique commits per release, dates, details, progress, canonical URLs and [the client byte limit](../../Apple/Shared/InstallerKit/Sources/UpdateClient.swift). Retain the existing writer's envelope checks and mutation semantics. Keep decisions about eligibility outside the reader.

- Emit the public `updates.json` and a plist for each retained release on an active channel. Keep history after retirement. Never emit a retired manifest. Preserve `.nojekyll` at assembly.
- Prepare private `site.json` and only referenced PNGs under `public/assets/`. Preserve trusted path and content checks, display fallback for unregistered history, progress links and exact install actions. The [TypeScript reader](../../Web/InstallerKit/src/site-data.ts) checks this private shape.
- Join the rendered files and install files in a fresh tree. Reject unsafe paths and overlapping outputs. Verify links, exclude private inputs and keep today's Station Type and Flyover integration until [05](05-flyover-and-pages.md).

### 3. Give tests the files their owners consume

**Node.** Add an output option to the [test scenario factory](https://github.com/kyleve/Stuff/blob/effb34f1eaaaebeb8376b087f0f5de57bf42112a/Tools/Tests/Fixtures/installer_update_fixtures.py). The proposed commands for a developer who wants to inspect and reuse an example are below. Start at the checkout root with an absolute temporary directory in `tmp`.

```sh
python3 -B -m Tools.Tests.Fixtures.installer_update_fixtures --output "$tmp/unit.json"
(cd Web/InstallerKit && INSTALLER_UNIT_DATA="$tmp/unit.json" node --test tests/*.test.ts)
```

The workspace's ordinary `test:unit` command runs both stages with a fresh directory, the installed producer and the existing empty registration map. Stop before Node on preparation failure. Keep the array out of Git. The [TypeScript test](../../Web/InstallerKit/tests/site-data.test.ts) reads only the supplied file.

**Installed apps.** Share one small, reviewed public wire example between two required checks. Generate a feed from the [factory's synthetic `full` scenario](https://github.com/kyleve/Stuff/blob/effb34f1eaaaebeb8376b087f0f5de57bf42112a/Tools/Tests/Fixtures/installer_update_fixtures.py). Compare its bytes with `Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json` in the retained tool suite. Have [UpdateCatalogTests](../../Apple/Shared/InstallerKit/Tests/UpdateCatalogTests.swift) decode those same bytes with `.iso8601`, validate them against `https://fixture.github.io/Stuff/updates.json` and check the exact install URL. The [Swift test helper](../../Apple/Shared/InstallerKit/Tests/UpdateTestSupport.swift) uses a different host.

Independently duplicate an older commit in each test. The producer must refuse to write either output, and Swift must reject the malformed bytes.

Declare the example as a resource of `InstallerKitTests` in [Tests/Project.swift](../../Tests/Project.swift), following [Flyover](../../Apple/Shared/Flyover/Tests/FlyoverWebManifestTests.swift). This also supplies the grouped target. Never add a Python script to grouped unit tests. The wire example pins compatibility independently of the package. Changes require review, never automatic regeneration during checks.

**WebKit.** Use [the production renderer](../../Tools/InstallerKit/installer_update_site.py) in [preview](../../Tools/InstallerKit/installer_site_preview.py), Pages and [fixture generation](https://github.com/kyleve/Stuff/blob/effb34f1eaaaebeb8376b087f0f5de57bf42112a/Tools/Tests/Fixtures/installer_update_site_snapshots.py). Keep orchestration separate from the inliner, which takes built pages, CSS and artwork only. Keep [the Swift snapshot consumer](../../Tools/SnapshotTests/InstallerSiteSnapshotTests.swift) unchanged.

Local servers also serve synthetic installation URLs. In `preview`, join the install files to the rendered tree before serving. In `dev`, which has no static build step, add the same batch's install files to the temporary public directory for the development server only. Keep templates on `site.json`. Document the commands and handoffs in the tool and site READMEs and update [the site's rules](../../Web/InstallerKit/AGENTS.md).

### 4. Prove CI actually exercises both paths

Install the site pins on the web worker, native fixture builder and Pages path. Extend both the web worker’s Node-only tool filter and its install command. Preserve minimal-PATH lookup for Xcode using [the existing mise resolver](../../Tools/Web/astro_site.py). Keep the [Repository tools → Tool Tests](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) dependency. Add explicit installed-package discovery there. [Existing discovery](../../Tools/repository.py) only sees `Tools/<group>/Tests` and would silently miss the new suite. Require at least one passing case through [the repository runner](../../Tools/Testing/run_unittests.py). Keep the existing suites, controller checks, providers and full validation policy.

## Acceptance and verification

Run from the checkout root unless specified. Use temporary destinations and fake services. Record the revision, tools, clean setup time and installed dependencies per caller.

| Requirement | Check and expected result |
| --- | --- |
| R-07 | Set `root` to the absolute checkout path and `tmp` to a fresh temporary directory. From a clean setup run `mise install`, `mise exec -- npm ci`, export `UV_PROJECT_ENVIRONMENT="$tmp/env"` and run the locked sync above. Outside the checkout, run `"$UV_PROJECT_ENVIRONMENT/bin/python" -I "$root/Tools/Testing/run_unittests.py" "$root/Tools/InstallerKit/Catalog/tests"`. With sources still present, remove the installed package and require failure. Verify that an absent, empty, all-skipped or failing package suite fails the required Tool Tests command. |
| R-03, R-07 | Repeat the [system Python probes](experiments.md#can-the-controller-still-start) and `python3 -B -m Tools.Testing.tool_tests --group InstallerKit`. Use fake providers for progress, retirement, receipt and retry paths. Generate the project with `./ide --no-open` in the exact proposed checkout. Run `mise exec -- ruby Tools/InstallerKit/signing_preflight.rb "$controller" "$root"` twice against that source, setting `controller` first to the trusted main checkout and then to `$root`. |
| R-07, X-02 | Replay the old Pages invocation from a fresh Linux environment with only Node installed through mise, `MISE_NO_HOOKS=1`, locked npm dependencies and a fake published feed. Verify the launcher installs the pinned Python and uv without passing the dummy fetch token to mise, uv, Python preparation or Astro. Repeat offline with pins present. |
| R-06, R-09 | Run `mise exec -- npm run test:unit --workspace stuff-installer-site` and repeat the [restricted Node trial](experiments.md#reproduce-the-handoff). Run the migrated test unchanged with `INSTALLER_UNIT_DATA` pointing to the prepared file inside the allowed directory. Preserve all four cases. Reject missing input and malformed fields. Edit producer source without touching metadata, keep the old cache and supply stale valid data. Require the changed result on the next ordinary run. |
| R-07, R-09 | Extend [the preview tests](../../Tools/InstallerKit/Tests/test_installer_site_preview.py) to distinguish mise setup from serving with a minimal PATH. Compare feed and manifest bytes under `dev` and `preview` for active and retired cases. Preserve help without installation, build failure, exit code and interrupt cleanup. |
| R-09 | Reproduce [the catalog and file comparisons](experiments.md#what-can-a-green-website-miss) against a clean pre-change copy. Run all nine valid feeds and the intentionally malformed bytes through both Swift readers at migration. Use the pinned old reader only for this replay, outside shallow CI. Compare files, install URLs and 12 offline pages byte-for-byte on unchanged inputs. Change CSS, artwork and registration separately and check the affected pages. Remove referenced artwork or break an old manifest URL and require failure. Add a fourth display-only app without signing access. |
| R-06, R-09 | Run `python3 -B -m Tools.Tests.Fixtures.installer_update_site_snapshots --output "$tmp/site.json"` twice in fresh directories. Run `./test InstallerKitTests InstallerKitUITests InstallerKitUISnapshotTests ToolsSnapshotTests --record never --review`. Compare the embedded file, actual captures and test counts. Run `./test --all --record never --review` to check the grouped resource too. Use the [running guidance](../../.agents/skills/running-tests/SKILL.md). |
| X-01–03 | Run `python3 -B -m Tools.Testing.tool_tests` including the web-worker guards, `./swiftformat --lint`, `mise exec -- npm run lint`, `./sync-agents` followed by `./sync-agents --check`, and `./attribution --check`. Prove a dummy fetch token never reaches the producer or Astro. No live writes, secret use, scheduling changes or image reference updates. |

## Recovery

Use a separate working directory for every build. Validate before publishing a new output directory or atomically replacing the fixture. Inject a render failure and a failed replacement. The command must fail, preserve prior good files and never consume them as this run's success. Clean only owned staging areas. A failed compatibility probe stops the migration at the last working step. Restore the caller together with its package wiring before retrying.

## Decisions and revisions

December 23. [Q-07, Q-09, Q-10 and Q-16](README.md#questions-and-resolutions) guide [US-02–03, R-06–07 and R-09](README.md#requirements). The earlier `Presentation` proposal put the public feed in Astro's input. A neutral catalog project allows both outputs to share validation. Keep one installed project until a second package would eliminate a real import. [X-01–03](README.md#not-required-and-explicitly-avoided) apply. Signing changes, deployment infrastructure and test selection are outside this phase.

## Progress and execution record

December 23. Execution started on [#820 at effb34f1e](https://github.com/kyleve/Stuff/tree/effb34f1eaaaebeb8376b087f0f5de57bf42112a). Deployed main is still `04ee60039`. The archive, site and feed entry points are unchanged since the review. Captured 144 assembled files across nine synthetic catalogs. The 12 offline pages match the [original digest](experiments.md#can-the-installer-site-consume-an-artifact). All four Node cases passed.

- [x] Install the private project and verify existing launchers.
- [x] Split outputs and migrate the site, Node and WebKit callers.
- [x] Exercise required checks, review and publish the implementation.

### First package

The baseline scoped `./test` command above with `--timings` passed 74 unit and six snapshot tests on iOS 27.2. Seven of 127 captures differed within tolerance by at most three levels. No references changed.

The default mise backend failed uv's release verification twice. The GitHub backend verified the release and matched the published digests on Mac and Linux. Kept the same pins and registered both tools for attribution. The installed package has no runtime dependencies. Its two initial tests passed via `python3 -B -m Tools.InstallerKit.catalog_project test`. A disposable checkout failed with a missing installation, absent suite, empty suite, all-skipped suite and deliberately failing case. The required Repository tools job runs this command separately.

All 12 [startup probes](experiments.md#can-the-controller-still-start) and 39 cases passed on system Python 3.9.6. The isolated setup fixture initially omitted the nested package and broke 22 cases. Copying the production tool tree preserved a real pre-install test. The InstallerKit group then passed 188 Python and 26 Ruby cases. The two CI modules passed 17 cases. Four Node tests, Ruff, agent guidance and attribution checks passed.

### Split outputs and consumers

The [first commit](https://github.com/kyleve/Stuff/commit/34d718268d3ea2bffa945e23ca7f59c1dee0a492) preserved the pre-mise imports. The [new launcher](https://github.com/kyleve/Stuff/commit/6ff4dff5bf9b4ce0c4f4d01c7f51ab039b26f2f8) resolves both executables with `mise which` and runs uv directly with the same locked flags as step 1. This also works from Xcode's minimal path. Each batch has a private temporary directory and no shared wheel cache. A late invalid input stops the batch before writing either output.

- A clean Mac copy used the installed mise pins, a new `npm ci` (577 packages, 2 seconds), and one offline local package with no runtime dependencies. The installed runner passed eight cases. Removing the installation or replacing the suite with missing, empty, all-skipped or failing cases stopped the run. The system Python probes and 39 cases passed again. The retained InstallerKit group passed 194 Python and 26 Ruby tests. The workflow and worker suites passed 17 cases.
- In fresh Ubuntu 24.04 arm64 with mise 2026.10.25 and hooks off, installing Node took 4.1 seconds and `npm ci` took 7.6 seconds. System Python 3.12.3 ran the old Pages command with a fake GitHub transport. The launcher installed the pinned Python and uv and built 36 files including Station Type in 4.8 seconds. A second run in a network namespace with no external connectivity took 1.0 second. The dummy token stayed out of all eight and six child process environments respectively.
- The ordinary workspace command and the restricted Node trial each passed all four cases. Missing and malformed files failed. With a cached wheel and an explicitly supplied good file, changing only the producer's active state caused the next ordinary run to fail. A stale lock stopped it before Node. Restoration passed without changing the supplied file.
- The nine synthetic inputs produced the same 144 files as `effb34f1e`. [The older Swift reader](https://github.com/kyleve/Stuff/tree/46c3d6fcc51a4c534c170fc78e093be103207776/Shared/InstallerKit/Sources) and the current one accepted all nine and [the 461,907-byte published feed](https://github.com/kyleve/Stuff/blob/6738e857a0c9aae3e5065cd872cfc8894c3a3e52/updates.json). Both rejected a duplicate commit in the example app's older main release. The real feed built 1,224 files locally. No publication or signing took place.
- Local HTTP checks on `dev` and `preview` matched the baseline feed, manifests and PNG for full and retired fixtures. Neither exposed private data or retired manifests. Interrupt cleanup passed. The stylesheet edit changed all 12 offline pages. The Where icon and subtitle edits each changed the ten pages containing Where. Installation bytes stayed fixed. Missing artwork and an incorrect old manifest URL failed. A fourth synthetic app rendered from display-only input in the disposable checkout without a signing registry. The production controller still requires complete archive and signing registrations.

### Shared public example

[The shared test change](https://github.com/kyleve/Stuff/commit/d41929df22aed0fb354e6c2b69d62c662cbbbf28) bundles the [reviewed 6,678-byte feed](../../Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json) captured from the pre-migration `full` scenario. The retained suite compared its exact bytes with the installed producer. A bad second catalog in a batch prevented both web-only and combined output. Swift independently duplicated an older commit in the same app and rejected the feed.

After `./ide --no-open`, both preflight commands above identified Where, WhereShareExtension and WhereWidgets. The optional Throw and Mr Review sources are absent here. All 76 scoped unit tests and six snapshot tests passed. On the first pass six of 127 captures varied within tolerance. The final repeat reproduced the same seven differences as the baseline, each with the same pixel count and maximum change of at most three levels. No references changed. The embedded 12-page file matched the original digest. Both the standalone and grouped unit bundles contained the exact public example, without an added script.

### Implementation review

Independent architecture, simplicity, correctness, lifecycle, test design and readability reviews traced the new package and unchanged consumers. The [decision below](#decision-after-the-trial) reflects the assembled result.

- A global set of valid installation links missed a different app's action on a retired page. The new guard checks each [route](../../Tools/InstallerKit/installer_files.py) against its own app and channel, plus the full manifest inventory. Five mutations escaped the first check. All five now fail. No template changes were needed.
- Python accepted a non-ASCII year on an older release. An empty query or fragment delimiter also produced the wrong manifest root. The active and retired history tests and the unsafe URL cases now reject those inputs. The web-only path must validate the same history even when it discards the feed.
- A missing output parent could start a fetch or install. The command now checks the destination first. A fake mise failed with status 41 on a real file descriptor. Only the published invocation attempted installation, without the token. An interrupted lookup stops immediately. The first test used an in-memory stream that failed before the installer started.
- Moved eleven validation combinations from repeated process setup into the installed suite. They now exercise the policy directly, with distinct identity, ordering and malformed progress checks. The retained tests still run a real producer and require failure before either output exists.

### Decision after the trial

Keep the two outputs and one private package. A stylesheet edit can be verified against real pages without producing an install manifest. A change to a retained release reaches the native contract checks even if the website looks identical. A fourth synthetic app needed display fields and data, with no changes to shared workflows, templates or signing tools.

This is a real increase in code. Relative to `effb34f1e`, the net change in Python outside test directories is 585 lines. The tool launcher, installed command and checked file assembly account for 360 lines. The remaining cost includes validating previously unchecked history and separating the website projection. The separate process is justified by pre-mise controllers and the stale-wheel failure. Keep the checkout adapters while the deployed commands need them. This trial does not justify copying the whole setup into a second product.

### Final checks

The reviewers rechecked the corrections. A final Python-only pass included the new interrupted-lookup case. The complete check set used the commands in [acceptance](#acceptance-and-verification) and the following additional checks.

| Check | Result |
| --- | --- |
| `./test --all --record never --review` | 3,313 grouped iOS cases passed, including both new cases in GroupedLibraryTests. The eight missing-reference diagnostics came from SnapshotKit's deliberate probes. Host checks passed. |
| `python3 -B -m Tools.Testing.tool_tests`, then `--language python` after the last test edit | 597 Python and 157 Ruby cases passed in the resulting suites. All 12 system Python startup probes and 39 compatibility tests passed. |
| `python3 -B -m Tools.InstallerKit.catalog_project test` and `python3 -B -m Tools.Testing.run_unittests .circleci/Tests` | 11 installed tests and 27 CircleCI tests passed. Missing, empty, skipped and failing installed tests failed the guard. |
| `/usr/bin/python3 -B -m Tools.CI.web_worker` | In a disposable Mac clone, the local mise shim required trust before entering the command. System Python started the worker, which trusted the configuration and set up its three tools. All three workspace checks and 141 unit cases passed. Flyover passed 199 browser cases with five skips. Station Type passed 160. |
| `mise exec -- npm run test:lint` and the acceptance lint commands | Eight guard cases passed. Ruff, ESLint, Stylelint, SwiftFormat, agent links, attribution and `git diff --check` passed. |
| Repeat file and setup checks | All 144 files and 12 embedded pages matched again. With clean tool state on the same Ubuntu guest, the old Pages invocation still bootstrapped the pins, succeeded offline on the next run and kept the dummy token out of both builds. |

## Refinement trigger and resume point

December 23. [PR #820](https://github.com/kyleve/Stuff/pull/820) contains the [reviewed implementation](https://github.com/kyleve/Stuff/tree/be397441a2638875ad6f6d8280a0e6a7e6234022) for revision `91b25f5f-ec67-43e4-8e02-01dbd131d36d`. The [lint and web checks](https://github.com/kyleve/Stuff/actions/runs/51503779060) and [distribution plan](https://github.com/kyleve/Stuff/actions/runs/51503776020) passed on that commit. This is an upper PR above #819. The broader checks above ran locally.

Stop here for review of the [cost and outcome](#decision-after-the-trial). Recheck the trusted callers before refining [04](04-tools-and-delivery.md) if the owner chooses to continue.
