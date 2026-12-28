# 06b · Let each website own its preview and tests

- Status: complete
- Depends on: [06a · Managed previews and independent checks](06a-command-ownership.md#which-command-runs-web-prototypes), [06a.5 · Supervised commands](06a.5-ruby-scope.md#commit-2--stop-the-timed-command-and-its-writers)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Local tests could pass against yesterday’s editor, while CI had its own way to build and serve today’s copy.

1. **Run each browser suite from its own workspace.** [Station Type builds fresh by default](#which-editor-should-the-browser-suite-test). Only local runs can target a preview with `MOSAIC_URL`.
2. **Open an existing Flyover capture without the recorder.** Keep both `./flyover` and npm, the same path checks and a private copy for each server.
3. **Stop serving when the owner exits.** A browser test, a terminal preview and a managed background preview have different lifetimes.
4. **Give CI the same evidence for each workspace.** Keep one installation, all checks and the reports and traces people use to debug failures.

## Outcome

[PR #820](https://github.com/kyleve/Stuff/pull/820) gives Flyover and Station Type their own browser setups. Station Type tests the current checkout by default. Flyover can open an existing capture without its recorder. Foreground previews share shutdown handling. Managed previews still run until explicitly stopped.

[All nine browser projects matched their previous results](#3-run-each-workspace-on-its-own). The [worker replay](#4-discover-suites-and-check-their-results) exercised the CircleCI command on a local Mac. CI placement and test selection did not change.

## Which editor should the browser suite test?

Leave a working editor on port 4397, then break the current build. [The previous local test](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/SubwayMosaic/playwright.config.ts) still passes against the old editor. [The trial](README.md#which-editor-did-the-test-open) caught the break by building a private copy first.

**Build once per test run from the current checkout.** A failed build stops the run, even if a previous editor is still serving on port 4397. For quick local reruns, set `MOSAIC_URL` to the full URL of a running preview. CI always builds fresh. Local tests never download rendering references.

In [six runs per option](README.md#which-editor-did-the-test-open), one focused test on a Mac took a median of 1.75 seconds fresh and 1.09 seconds against a running preview. Building fresh added 0.66 seconds to this test.

| From the repository root | Behavior after 06b |
| --- | --- |
| `mise exec -- npm run test:browser -w Web/SubwayMosaic` | Build once from this checkout, serve at `/Stuff/subway-tile/` on a free loopback port and stop after the suite. |
| `MOSAIC_URL=http://localhost:4397/ mise exec -- npm run test:browser -w Web/SubwayMosaic -- --project=phone` | Skip the build and use the chosen preview. The caller owns its lifetime. A connection failure fails the run. |
| Same tests with `CI=true` | Build fresh even if the environment contains `MOSAIC_URL`. A broken build fails before the first test. |
| `mise exec -- npm run dev -w Web/SubwayMosaic` | Keep [managed start, status, logs, stop and LAN access](../../Web/SubwayMosaic/README.md#run-locally). Closing a test never stops this server. |

## What should the sites share?

A test runner can host a small finished site. An Astro dev server also has to watch source files and rebuild them. A background editor must remain available after its launcher exits. Give the three lifetimes separate owners.

| Owner | What it keeps alive | When it stops |
| --- | --- | --- |
| [Astro project manager](../../Tools/Web/astro_project.py) | Station Type or one explicitly named `./web-prototype` directory | Explicit stop after checking process ownership. Unchanged. |
| [Foreground Python commands](#commit-2--keep-temporary-inputs-alive-for-astro) | Astro and one private workspace containing a copy of a capture or fixture inputs | Child exit or terminal interruption. Stop the process group before discarding inputs. |
| Each workspace’s Playwright setup | One loopback listener in the runner and the small set of files for that suite | Suite teardown or runner exit. A real Flyover archive never enters this helper. |

[The timeout trial](README.md#can-the-web-worker-stop-the-test-server) explains the last row. Simply copying [Flyover’s previous Playwright setup](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/Flyover/playwright.config.ts) into the editor would let a separate server survive a cancelled test.

![After the same timeout a separate Flyover server still accepted connections. A listener inside the Playwright process closed when the runner stopped.](illustrations/web-server.svg)

## Commit 1 · Open a capture without loading the recorder

Before 06b, [npm](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/Flyover/package.json) called [the root launcher](../../flyover), which [imported the exporter and app registry](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/Flyover/flyover_cli.py#L8-L16) even for help. Calling [the site module](../../Tools/Flyover/flyover_site.py) directly took a positional directory and bypassed [public path checks](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/Flyover/flyover_publication.py#L37-L51).

Give `Tools.Flyover.flyover_preview` one set of `dev` and `preview` arguments and one operation both callers use. The [public CLI](../../Tools/Flyover/flyover_cli.py) still owns top-level help and routing. Reuse the preview parser and its subcommands there. Load recording code only for `capture` and `export`. Both callers keep the same help for `dev` and `preview` and report usage errors on stderr with `flyover:` and exit 1.

The two npm scripts enter the checkout root and invoke the preview module directly. Keep the small [path resolver](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/Flyover/flyover_publication.py#L37-L51) with [artifact access](../../Tools/Flyover/flyover_artifact_access.py), shared by readers and writers.

- Resolve `--output` or the default `.build/flyover/where` from the caller’s directory for `./flyover` and the checkout root for npm. Keep port 0 for automatic selection, explicit ports, loopback and the `--lan` warning.
- Dev serves current viewer source with [validated capture data](../../Tools/Flyover/flyover_manifest.py). Preview serves the validated viewer that shipped with the local export. Keep [the pinned directory and allowlisted copy](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/Flyover/flyover_site.py#L64-L100). Neither command records an app.
- Call the operation in process. Retire the private positional server modes, interpreter override and [shell checks of the second Python invocation](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L259-L307). Keep `flyover_site build DIRECTORY`, `build_shell`, the real HTTP check and a public check of defaults from another directory.

Move the [CLI](../../Tools/Flyover/Tests/test_flyover_cli.py), [site](../../Tools/Flyover/Tests/test_flyover_site.py) and [publication](../../Tools/Flyover/Tests/test_flyover_publication.py) tests to the new entry points in this commit. Exercise the real launcher with the recorder absent after the last export in [the shell suite’s checkout](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L464-L512). Include the preview’s web and file helpers. Ask it to serve the checkout root and require the path diagnostic. An eager import in the launcher would fail before reaching this point.

Add one [import contract](../../.importlinter) for the preview and site modules. Forbid reaching the aggregate CLI, recorder, app registration, exporter, publication and Apple tools, including through a helper. Include the new endpoints and one indirect mutation in [the rule tests](../../Tools/Architecture/Tests/python_imports.py). Update [the rule catalog](../../Tools/README.md#python-imports-under-tools-and-apple), [Flyover ownership](../../Apple/Shared/Flyover/AGENTS.md) and [commands](../../Web/Flyover/README.md#commands) together.

## Commit 2 · Keep temporary inputs alive for Astro

[Flyover](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/Flyover/flyover_site.py#L82-L150) managed signals itself. [InstallerKit](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/InstallerKit/installer_site_preview.py) waited for one process. Both automatically deleted temporary files on exit. Astro’s child processes could lose files they were still serving.

Give `Tools.Web.astro_preview` the foreground lifetime. Allocate one private directory per invocation. Launch [the pinned Astro command](../../Tools/Web/astro_site.py) through [`Tools.process_group`](../../Tools/process_group.py) and preserve exit or signal status. Use `exec` in the npm shell so cancellation reaches Python. Clean up after a setup failure or confirmed shutdown. If [`UnconfirmedStop`](../../Tools/process_group.py#L22-L23) escapes, fail and print the retained path. An unconditional temporary directory cleanup would defeat this safeguard.

Each caller supplies its files, environment and Astro arguments. InstallerKit reads its catalog and public files from [another temporary tree](../../Tools/InstallerKit/installer_site_data.py#L49-L65). Stage everything Astro needs under the preview directory before releasing that tree.

Keep [the restricted environment](../../Tools/InstallerKit/installer_update_site.py#L23-L33), artwork, exact manifests, port range 1–65535 and default 4321. Leave the [production builders](05.1-installer-and-editor.md#outcome), generated caches, snapshot adapter and [managed previews](06a-command-ownership.md#which-command-runs-web-prototypes) independent.

## Commit 3 · Run both browser suites without a CI server

Keep `test:browser` as `playwright test`. Use the workspace’s [global setup](https://playwright.dev/docs/test-global-setup-teardown) to prepare its own files. Remove the worker’s [editor-specific server](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L89-L115) in the same commit. Keeping that server would build the editor twice.

1. **Station Type** calls [the production builder](../../Tools/SubwayMosaic/site.py) with `https://kyleve.github.io/Stuff/subway-tile/` and a fresh output path. Derive the test mount from this URL. [Pages](../../Tools/Pages/stage.py) still chooses the deployed mount and [checks it independently](../../Tools/Pages/Tests/test_stage.py#L175-L177). Skip the build and listener only for [an explicit local preview](#which-editor-should-the-browser-suite-test).
2. **Flyover** keeps [its viewer build, synthetic manifest and generated image responses](../../Web/Flyover/tests/browser/server.mjs) under `/atlas/`. Replace its fixed browser port and detached process. A full app capture, live network access and the app registry are unnecessary.
3. **Shared test support** under `Tools/Web/Tests/` reads only a fresh build’s regular files into memory and removes its temporary output, including on a failed build. Bind an HTTP server in the Playwright process to `127.0.0.1` on port 0. Serve only the workspace’s mount, with correct media types. Close the listener on teardown. No server should start for `--list`.

Pass the selected URL to the workers through an environment variable, replacing any inherited value. For a fresh build, wait until the server is listening first. The workers use this address as `baseURL`. Include the shared `.mjs` helper in [web lint](../../package.json) alongside the site scripts.

### Who prepares the rendering references?

[The worker](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L66-L86) and [the rendering suite](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/SubwayMosaic/tests/browser/renderings.spec.ts#L30-L38) each named the same Git LFS files. Move that list, pull and verification to `Tools.SubwayMosaic.references`, exposed by the editor’s `setup:browser`. Have CI run `mise exec -- npm run setup:browser --workspaces --if-present` after `npm ci`. Override [the checkout’s skip setting](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L50-L52) with `GIT_LFS_SKIP_SMUDGE=0` for the targeted pull. Remove the GitHub hook in the tests.

Fail setup on fetch failure, no tracked references, missing or linked files, pointers or bad PNG signatures. Local comparisons stay offline. Keep explicit [reference updates](../../Web/SubwayMosaic/README.md#rendering-snapshots) possible. Document setup, targeting and updates in the editor guide.

## Commit 4 · Make CI responsible for execution and results

The [previous worker](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L153-L201) already ran every workspace’s checks and units after one install. Keep those calls and [the separate Flyover command test](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh). Two more gaps surfaced in the trials.

**A suite can disappear.** Removing a `test:browser` script [silently removed a workspace](README.md#what-stayed-the-same-in-both-browser-runs). Use `npm query .workspace` after installation to read each workspace’s location, name and scripts. Run every declared browser command. If `tests/browser/` or `playwright.config.ts` is present, require a nonblank command. InstallerKit has neither. Reject an empty browser inventory. A [fourth workspace](README.md#what-stayed-the-same-in-both-browser-runs) or a project using an installed browser needs no worker edit. A new browser engine also needs installation.

**A green command can leave a writer.** [06a.5](README.md#can-a-successful-step-leave-a-writer) fixed this for the outer timeout. The web worker starts a separate process group for each command. Supervise those through [`process_group.child`](../../Tools/process_group.py), including npm discovery. Drain captured output with `communicate`. Require confirmed shutdown before reading results or starting the next suite.

Keep the [30-minute budget including checkout](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L349-L362). Reject future or expired start times. Convert the remaining time once to a monotonic deadline. Check it before launch and after cleanup, and use the remaining seconds for each wait. This replaces the signal alarm that can interrupt startup or cleanup. Keep the outer CircleCI timeout and exit on failure, expiry, uncertain cleanup or cancellation.

Preserve two workers, line and JSON reporters, distinct files and trace directories under the web artifact and [report verification](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L118-L150). Reject colliding output names before running suites. Require a successful command, a readable fresh report and at least one pass in every configured project. Reject errors, duplicate cases, retries and failed results. An intact report cannot compensate for a failed command.

## Review focus

- [Editor target](#which-editor-should-the-browser-suite-test) With yesterday’s editor still running, can the test reach it unless a developer explicitly selects it locally?
- [Server ownership](#what-should-the-sites-share) Could the next test still reach a previous run’s listener after a timeout?
- [Flyover commands](#commit-1--open-a-capture-without-loading-the-recorder) Can a second app use the same viewer without adding its registration to web tooling?
- [CI evidence](#commit-4--make-ci-responsible-for-execution-and-results) If an editor test command disappears, what still tells the worker to fail?

## Acceptance and verification

Start from a prepared Mac checkout. Use [the tool contract](../../Tools/AGENTS.md), [test guidance](../../.agents/skills/running-tests/SKILL.md) and the [Flyover](../../Web/Flyover/AGENTS.md), [InstallerKit](../../Web/InstallerKit/AGENTS.md) and [Station Type](../../Web/SubwayMosaic/AGENTS.md) rules. Run from the repository root. Use disposable copies for faults, removals, LFS changes and the full worker, which replaces `node_modules`.

| Step | Stories | Requirements | What to demonstrate |
| --- | --- | --- | --- |
| 1 | US-01–03 | R-06–07, R-12, R-15, R-18 | Each caller serves only the right files with no recording dependency. |
| 2 | US-01–03 | R-06, R-12, R-15, R-18 | Each foreground session owns its inputs until shutdown. |
| 3 | US-01–03 | R-06–07, R-12, R-15, R-18 | Local and CI browser targets are deliberate, independently runnable and isolated. |
| 4 | US-01–03 | R-01, R-07, R-12, R-15, R-18 | A missing suite, bad report or late writer cannot hide behind a green result. |

### Preview commands

1. Use [`write_capture`](../../Tools/Flyover/Tests/Support/flyover_test_support.py) with an unregistered app ID in `Data É`. Write `MARKER_CONTENT` to `.flyover-generated`. Copy the whole `Data É` directory to `.build/flyover/where` and run `python3 -B -m Tools.Flyover.flyover_site build .build/flyover/where` to [add the viewer](README.md#what-does-a-preview-need-to-import). Set `root="$PWD"` before changing directories.
2. Remove recording modules and the root launcher. Run `mise exec -- npm run dev -w Web/Flyover -- --output "Data É"` and `mise exec -- npm run preview -w Web/Flyover`. Verify the loaded image and manifest, then replace the source and verify the private bytes stay unchanged.
3. Restore the source data and launcher. Leave recording modules absent. Copy the export under an unrelated directory’s `.build/flyover/where`. From that directory repeat with `"$root/flyover" dev --output .build/flyover/where` and `"$root/flyover" preview`.
4. Return with `cd "$root"`. Compare both callers’ help, usage errors (including `--port -1`), automatic port choice, unsafe path failures and LAN warning. Help must work without recording tools. Reject missing inputs, links and a capture without a viewer in preview mode. Restore the complete checkout. Run `bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh` and the import mutation through `mise exec -- npm run test:lint`.
5. Run `mise exec -- npm run dev -w Web/InstallerKit -- --fixture retired` and repeat with `preview`. Compare the feed, active manifests and missing retired install. Retain the [credential, build failure and exit 17 checks](../../Tools/InstallerKit/Tests/test_installer_site_preview.py).
6. Send INT and TERM to live commands. Check status 130 or 143, closed ports and discarded inputs. Run a managed editor preview alongside and check it still responds. Inject an unconfirmed stop into both products. Require a nonzero exit, a diagnostic and a retained directory with all serving inputs intact.

### Browser commands and the worker

1. Prepare Chromium and WebKit with `mise exec -- npx playwright install --only-shell chromium webkit`. Run `mise exec -- npm run setup:browser --workspaces --if-present`. Start with LFS pointers as on CircleCI. Verify restoration of a tracked PNG and rejection of a failed download. Verify local tests never pull, even with `GITHUB_ACTIONS=true`. Keep [rendering references](../../Web/SubwayMosaic/README.md#rendering-snapshots) unchanged.
2. Run `mise exec -- npm run test:browser -w Web/Flyover` and the equivalent for `Web/SubwayMosaic`. Capture full reports with [the worker arguments](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L186-L201). Compare [case identities, passes and skips](README.md#what-stayed-the-same-in-both-browser-runs) with the same revision before the change. Check `--list` with no Python.
3. Run [the stale editor test](README.md#which-editor-did-the-test-open) locally with `MOSAIC_URL` unset. Repeat with `CI=true` and `MOSAIC_URL` pointing to the old editor. Both runs must use a fresh build at `/Stuff/subway-tile/` and fail if the build breaks. Neither may contact the old editor.
4. Set `MOSAIC_URL` locally. Verify the test uses that preview even with a broken checkout and leaves it running. Restore a working checkout, stop the preview and rerun. Require a connection failure so a fallback cannot mask an unavailable preview.
5. Run `python3 -B -m Tools.CI.web_worker` on a clean disposable checkout with mise and Git LFS. Require the full command sequence and all reports. Exercise a fourth workspace, colliding report paths, a missing script, invalid reports, an assertion failure with a trace and [the timeout cases](README.md#can-the-web-worker-stop-the-test-server). Verify live listeners by requesting a page before interrupting. Confirm the port closes, late writes fail and an expired run starts no more commands.
6. Run `Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --group CI --group Web --group Flyover --group InstallerKit --group SubwayMosaic --group Pages`, `./lint` and `git diff --check`. After instruction changes run `./sync-agents` before lint, which checks the links and shell scripts.

[Keep the smallest permanent checks](README.md#which-checks-should-survive-a-trial). Check the editor’s rendering inputs in its own tests. Exercise URL choice in workspace tests with HTTP, without requiring browsers in [GitHub’s tools job](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L82-L99). Keep the worker tests for discovery, deadlines and reports, and the existing shared process tests. The large removal trial, full side-by-side replay and timings are implementation evidence only.

## Recovery and exclusions

On failure keep diagnostics and traces. Shut down only owned servers. A matching port alone does not identify the owner. If termination is uncertain, fail and discard the CI worker. Locally identify the owner and confirm it and its children have stopped before deleting the retained directory. Rerun with a fresh output directory. Leave source captures, managed previews and published sites alone.

Keep [US-01–03](README.md#user-stories), [requirements](README.md#requirements) and [X-01–03](README.md#not-required-and-explicitly-avoided) in force. No new site registry, server daemon, product builder, release format, snapshot refresh, job regrouping, provider change or test selection. Keep the existing [CI event policy](01-run-every-test.md#how-it-works). Upper-stack checks alone cannot verify the full worker.

## Decisions and revisions

The owner selected this work in [Q-56–58](README.md#questions-and-resolutions) on December 26, 2026. On December 27 the owner chose [a fresh local build](#which-editor-should-the-browser-suite-test) in [Q-59](README.md#q-59). Catching broken builds was worth the small measured delay.

[The trials](README.md#which-editor-did-the-test-open) support sharing process management for temporary previews and hosting browser fixtures in Playwright. The worker uses 06a.5’s cleanup guarantee. [Delivery review](README.md#reviewing-the-web-tooling-delivery) explains the extra time needed for nested commands and why the worker uses Playwright project IDs. Leave [07](07-circleci-macos.md) to measure the final commands and [08](08-affected-checks.md) to consider selection.

## Progress

- [x] Separate the Flyover preview and check its imports.
- [x] Share foreground supervision and verify the inputs.
- [x] Give the browser setup and rendering references to their workspaces.
- [x] Verify discovery, deadlines, reports and full coverage. Update [CI documentation](../../Tools/README.md#web-checks-on-circleci) and hand [07](07-circleci-macos.md#refinement-trigger-and-resume-point) the actual setup and results.

## Execution record

December 27, 2026. The owner requested all four steps under [the reviewed revision](README.md#review-and-delivery). [The earlier trials](README.md#which-editor-did-the-test-open) informed the design. We compared browser results against the same checkout at `74b264c36` before the first change.

### 1. Open a saved capture

[npm](../../Web/Flyover/package.json) and [the launcher](../../Tools/Flyover/flyover_cli.py) now share [the preview command](../../Tools/Flyover/flyover_preview.py). In a disposable copy, both opened an unregistered app in Chromium with the recorder, registration and publication files removed. npm also worked without the launcher. From another directory the launcher found its own default export. All four runs loaded real images, excluded an extra file and kept serving the original bytes after the manifest and image changed.

Help, invalid ports, missing inputs, links and protected paths agreed. Unknown options produced the same diagnostic and exit 1. Each top-level usage line lists its own commands. Flyover’s 92 Python tests, 17 web units, Astro checks, shell suite, ShellCheck and lint tests passed. An indirect import of the exporter broke the [new rule](../../.importlinter) as expected.

### 2. Keep previews alive only for their owners

The [foreground runner](../../Tools/Web/astro_preview.py) now owns setup, the Astro process group and cleanup. [InstallerKit](../../Tools/InstallerKit/installer_site_preview.py) finishes copying its local inputs before releasing the producer’s directory. Dev and preview served identical feeds and six active manifests for `retired`. Neither served the retired Where manifest. Build failures, exit 17 and restricted credentials remain covered.

Interrupting four Flyover and two installer launches returned 130 or 143, closed their ports and removed their temporary files. The managed editor still responded. Simulating an uncertain stop in both modes of both products retained the serving inputs and printed their paths.

Review exposed two windows beyond the original checks. Termination during staging could leave files behind. A terminal hangup could kill the owner without reaching the separate session. Setup and cleanup now defer cancellation, and [the process supervisor](../../Tools/process_group.py) also forwards hangups. A real termination during preparation removed the staged files. Hanging up a live viewer returned 129 and closed the port. [Setup](../../Tools/Web/Tests/test_astro_site.py) and [hangup](../../Tools/CI/Tests/test_timeout.py) have regression checks.

### 3. Run each workspace on its own

[Flyover](../../Web/Flyover/tests/browser/server.mjs) and [Station Type](../../Web/SubwayMosaic/tests/browser/server.mjs) now build once per suite. [Shared test support](../../Tools/Web/Tests/browser-site.mjs) discards the build directory before listening and sets Playwright’s `PLAYWRIGHT_TEST_BASE_URL` for the workers. Pausing a real Chromium case on each site and forcing a timeout closed both ports. Both suites listed all cases with Python disabled.

Against an older editor on port 4397, a fresh local run and broken local and CI builds made no requests to it. Both broken builds failed. An explicit local URL worked with the checkout broken and left the server running. A different checkout was also listening on 4397, so we repeated on a private random port. With that preview stopped the test reported a refused connection and saved a trace.

With LFS smudging disabled in a disposable checkout, [editor setup](../../Tools/SubwayMosaic/references.py) restored a PNG byte for byte from its pointer, failed on an unavailable object and passed after restoration. A local BART rendering with `GITHUB_ACTIONS=true` needed no LFS command. All 52 reference files stayed unchanged. All three workspace checks and 145 unit tests passed. [The editor tests](../../Web/SubwayMosaic/tests/browser-site.test.mjs) also reject a preview path missing its final slash, which would otherwise open the parent directory.

With two workers and inherited stale addresses, the nine Playwright projects matched [the baseline](https://github.com/kyleve/Stuff/tree/74b264c36f1136f51e6a771837e507e0b531f9f1) on every case ID, title, project, expected and actual outcome and retry count. Flyover had 199 passes and the same five skips. Station Type passed all 76 desktop, 76 phone and eight rendering cases.

### 4. Discover suites and check their results

The [web worker](../../Tools/CI/web_worker.py) discovered both browser commands from npm. On a disposable Mac checkout, `python3 -B -m Tools.CI.web_worker` ran a clean npm install, reference setup, Chromium and WebKit installation, all three checks, 145 unit tests, the Flyover shell suite and all 364 browser cases. The reports matched [step 3](#3-run-each-workspace-on-its-own) with no retries. We started from an LFS pointer and supplied stale preview addresses. The final local run took 192 seconds with cached dependencies, browsers and LFS objects. This excludes hosted queue and checkout time.

In a separate trial we added a scoped fourth workspace. Discovery found it and rejected a missing or blank editor command. Its two projects passed, including variants with identical or empty names. Breaking both yielded two readable trace archives and a failed JSON report. A focused test failed under `--forbid-only`. We also injected absent, stale, linked, malformed and retried reports, a project without a pass and an unconfirmed stop. Each stopped the worker.

A successful launcher left no delayed writer. An expired job launched nothing. The [worker tests](../../Tools/CI/Tests/test_web_worker.py) also cover nested cancellation, a deadline crossed during cleanup and colliding artifact paths. [Review](README.md#reviewing-the-web-tooling-delivery) explains why each new check matters.

The [six focused tool groups](#browser-commands-and-the-worker) passed 467 tests. The full `Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests` run passed 879. `mise exec -- npm run test:lint` passed 38 checks. `./sync-agents --check`, `./lint` and `git diff --check` passed. No iOS test, app recording, Pages deployment or hosted web job ran for this upper-stack change.

## Refinement trigger and resume point

All four steps are complete. [07 · CI layout comparison](07-circleci-macos.md#refinement-trigger-and-resume-point) is the next outline to refine. Measure hosted jobs before proposing a move.
