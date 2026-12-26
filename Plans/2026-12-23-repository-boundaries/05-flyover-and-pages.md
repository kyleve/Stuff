# 05 · Separate Flyover capture from the viewer

- Status: ready
- Depends on: [03 · Installer handoff](03-installer-handoff.md), [03a · Flyover trial](03a-flyover-trial.md)
- Shared context: [Overview](README.md)

## Summary

Today a website error can stop Where from taking screenshots, and every daily run captures the same screens again even when main has not moved.

1. **Keep one successful daily capture per main commit.** One CircleCI job can attempt the whole batch up to three times, stopping at the first verified success. Use the commit as the archive key. Fix the date in Where’s “Add evidence” example.
2. **Put only capture data in the daily download.** The unsigned Mac worker should need neither a website build nor an installer fixture. Local `./flyover export` still produces a complete, browsable site.
3. **Build the current viewer with a verified capture on Linux.** Keep the existing URLs. The Flyover index can temporarily be empty while waiting for the first new archive.

## Can the viewer run without capture?

Suppose we fix keyboard navigation at commit B. Yesterday’s capture at A already contains every screenshot needed to try the fix. A Pages build can put B’s viewer around A’s files immediately. The next daily run can capture B on its normal schedule. A second run on B should cost no simulator time.

![The proposed Linux build combines a verified Where capture from A with a new viewer from B. The simulator runs only on the capture side.](illustrations/flyover-handoff.svg)

[03a](03a-flyover-trial.md#did-both-viewers-reuse-the-capture) proved the second half with two viewers. Its Mac prototype used an edited scheme and bypassed the normal commands. This phase must prove both halves through the real entry points.

## Review focus

- [What can retry?](#what-can-retry) Can an upload failure ever start the simulator again? The worker may already have produced a complete archive.
- [What happens on the first day?](#what-happens-on-the-first-day) Can we distinguish the initial absence of a capture from a broken release? A failed lookup must never replace a working site with an empty index.
- [What crosses the boundary?](#what-crosses-the-boundary) Can another app supply only its own capture adapter? If the viewer needs to know how Where constructs a screen, we have kept the wrong dependency.

## What crosses the boundary?

Keep the existing [Flyover modules](../../Tools/Flyover) and [viewer workspace](../../Web/Flyover). Swift owns screen and profile semantics. Python validates the files it transports. The viewer owns navigation, loading and display.

| Boundary | Input | Result |
| --- | --- | --- |
| Native capture | One [registered app](../../.github/flyover-apps.json), requested profiles and build metadata | An app manifest, screenshots and thumbnails |
| Daily release | Every app and both default phone profiles at A | One `captures.zip` on `flyover-capture-<full SHA of A>` |
| Trusted Pages fetch | Latest published capture and its release metadata | A local ZIP and expected identity, or a confirmed empty result |
| Linux renderer | That local result, registration and viewer source at B | The complete `flyover/` subtree and a separate record of the inputs |
| Local export | A fresh single-app capture, possibly dirty, and the local viewer | A complete generated directory for `./flyover preview` |

**What makes a batch complete?** [The current validator](../../Tools/Flyover/flyover_bundle.py) compares files with the apps listed in the download. Omitting both an app and its entry can pass. The [trial](README.md#what-does-a-flyover-archive-prove) also accepted just one default profile. Compare against registration and the shared default profiles at A on the worker and again on the GitHub controller before publishing. Local `--profile` remains repeatable.

Use a versioned batch receipt with the source commit and unique app IDs and titles. Each app directory has the existing v1 `manifest.json` and exactly the PNGs it declares. Require [the exporter’s primary thumbnail](../../Apple/Shared/Flyover/Sources/FlyoverWebExporter.swift) per new capture image and all declared smaller sizes. The general [v1 reader](../../Tools/Flyover/flyover_images.py) permits omitted thumbnails. Keep native screen IDs, profiles and deep links. Reject wrong or dirty daily identities, unknown formats, unsafe paths, missing or extra files, invalid PNGs and oversized inputs. Keep the [archive limits](../../Tools/Flyover/flyover_bundle.py) of 100,000 files and 900,000,000 bytes, including expanded data. Exclude HTML, scripts, viewer inventories and local replacement markers.

The **commit identifies the capture**. The asset’s size and SHA-256 verify the bytes we received. Read the exact Git tag ref and require it to point directly to A. Compare the tag name, receipt and each manifest with that SHA. [GitHub ignores `target_commitish` for an existing tag](https://docs.github.com/en/rest/releases/releases#create-a-release). Record B from the actual viewer checkout. Keep the website build record with both revisions and the archive digest outside the served files. Visitors still see A’s SHA and actual capture time in the app manifest.

## When can we start CircleCI?

Keep [the daily and manual main workflow](../../.github/workflows/flyover-daily.yml) and its single concurrency group. Today [the controller](../../Tools/Flyover/flyover_distribution.py) starts CircleCI before it creates a release. If GitHub times out, the next run can see no release while the first Mac is still working. [A retry trial](README.md#can-a-retry-start-the-same-capture-twice) reproduced two successes.

Use the commit’s **one Git tag** to reserve the work and publish the result. Verify that A is still main. Only a confirmed [creation of the tag](https://docs.github.com/en/rest/git/refs#create-a-reference) at A permits that controller to submit one start request. Never force the tag, replay a start after a lost reply or rerun the Mac job directly.

The tag reserves the **job**. A complete verified batch counts as the **capture**. [CircleCI](../../.circleci/config.yml) can still fail later while storing the ZIP or collecting diagnostics. A failed job alone tells GitHub too little to repeat capture.

| What the controller knows | Action |
| --- | --- |
| Neither tag nor matching draft or release | Reserve before dispatch. If creation loses a race or the response is uncertain, stop. |
| Verified release already exists at A | Skip capture. A failed Pages request can be retried independently. |
| This controller can prove no worker started | Only the creating controller, still in the serialized workflow, may clear its own unpublished reservation. A later run can try again. |
| Worker started, result unknown or draft left behind | Keep the tag. A timeout, missing artifact or generic workflow failure never authorizes a second start. |
| A tag exists without a release | Stop. A confirmed [retention](../../Tools/Flyover/flyover_retention.py) deletion means success and permanently rules out another capture. An interrupted reservation needs [inspection](#recovery). |

This rule covers the automatic and manual daily controller. Local exports, test fixtures and smoke checks must remain repeatable. Keep CircleCI unsigned, without shared caches or publication credentials. Preserve bounded polling, redacted errors, immutable releases and the previous successful capture on failure.

## What can retry?

Suppose the simulator crashes twice, then the third attempt succeeds. An upload timeout now calls for checking which bytes arrived. The simulator’s work is finished.

[`./test`](../../test) can fail while reporting a successful render. [Cleanup](../../Tools/Flyover/flyover_publication.py) can then remove the files. Have the shared native runner report a confirmed early failure **before cleanup** and carry that result through the command boundary. Neither a nonzero exit nor a missing destination proves capture stopped early. If the command writes all images and then fails, stop without publishing or trying again.

| Failure | Who retries and what they reuse |
| --- | --- |
| Confirmed native failure before producing the requested output | [`flyover_ci`](../../Tools/Flyover/flyover_ci.py) can try the batch again inside the same job. Reap the previous process, discard partial files and start in fresh staging. **Three attempts total**, including the first. |
| Wrong checkout, invalid input or output, worker cancellation or uncertain completion | Stop. Keep the reservation. A timeout never permits a second worker. |
| Transfer failed after capture | Retry only the transfer of the same ZIP while it is available. For a lost GitHub upload reply, inspect the same draft first. Accept matching bytes, retry a confirmed missing upload and stop on conflict or uncertainty. |

Keep one [capture timeout](../../.circleci/config.yml) across the attempts. The controller’s existing [one-hour wait](../../Tools/circleci_pipeline.py) starts earlier and includes queueing and setup. Neither clock restarts. GitHub can stop waiting while the Mac is still working. Keep the tag in that case. After three failed attempts, fail visibly and wait for a later commit. A failed capture leaves the last good archive and site available.

## What happens on the first day?

Start with a new tag family. Ignore all `flyover-atlas-*` releases. There is no migration, fallback reader or cleanup of historical assets in this change. The old public site stays in place until the next successful combined deployment.

- **No published new release** after a successful inventory read gives the existing “No published atlases yet” page at `/flyover/` with its app-download link. Old app links can be unavailable until the first successful capture and Pages build. A draft alone supplies no content.
- **A published new release** must pass verification. Choose the newest by publication time, with release ID as a deterministic tie-breaker. Never order commit hashes. A failed query, malformed record or missing, invalid or corrupt newest asset stops the build. Never turn these into an empty index or silently fall back.
- **Registration changes between A and B** keep today’s intersection by app ID. A removed app disappears. A new app waits for a complete capture that includes it. An empty intersection gives the same empty index but retains A’s identity. Never splice together captures from different commits.

Keep the existing shared Pages deployment. The workflow still waits for InstallerKit and Station Type. [05.1](05.1-installer-and-editor.md) separates those builders, [05.2](05.2-offline-assembly.md) checks all three products and [05a](05a-pages-deployment.md) releases them independently.

**Example of a delayed first capture.** The new workflow deploys an empty index on Monday. On Tuesday the controller reserves A and loses the start reply. On Wednesday main still points at A. The tag prevents a second launch. There is no draft to recover. Visitors keep seeing the empty index until a later commit supplies a successful capture. Once a good capture exists, later worker failures leave that release available.

## Steps

Work from the repository root. Land one verified commit per step. The live commands keep their current wire format through step 3.

### 1. Fix the “Add evidence” fixture

Three [captures of the same commit](README.md#does-the-same-commit-show-the-same-screen) showed three different dates. [The screen](../../Apple/Apps/Where/WhereUI/Sources/Evidence/AddEvidenceView.swift) uses [PreviewSupport](../../Apple/Apps/Where/WhereUI/Sources/Preview/PreviewSupport.swift), which lets [the model](../../Apple/Apps/Where/WhereUI/Sources/Model/AddEvidenceModel.swift) default to `Date()`. Pass the existing `referenceNow` clock from that fixture. Keep the app’s injected clock and the real capture timestamp.

Check the fixture’s `capturedAt` against the reference instant. Confirm that both light and dark captures show the date and time for July 15, 2026 at noon Pacific in the pinned environment. Leave the native date picker and its formatting alone. Do not add a second daily capture, an all-screen snapshot suite or a pixel tolerance.

### 2. Capture one app without building a website

Today [the export](../../Tools/Flyover/flyover_export.py) builds Astro before calling [the test wrapper](../../test). The wrapper runs web-enabled host checks, then `--only` filters **after** Xcode prepares all six snapshot bundles, including the [installer web fixture](../../Tests/Project.swift). [03a](03a-flyover-trial.md#which-build-needed-node) failed before Where ran.

1. Derive a single-bundle export scheme from each existing member of [`snapshotTests`](../../Workspace.swift). Reuse the snapshot scheme helper, test host, simulator, renderer settings and Xcode checks. Keep legitimate native dependencies. Add an explicit `./test --flyover-export <app-id>` route. Have `./test` combine [Flyover’s registration lookup](../../Tools/Flyover/flyover_apps.py) with [Testing’s generic snapshot inventory](../../Tools/Testing/test_runner.py). Keep Flyover imports out of Testing. Its test helpers already supply Flyover, so a reverse import would recreate a [package cycle](04.2-python-fixtures.md). Refuse unknown or conflicting selections. Never take an arbitrary scheme.
2. Require exactly one registered method in a known snapshot bundle with an output directory and explicit profiles. Run only that method on this route. Forward export variables only here. Strip inherited `FLYOVER_EXPORT_*` and `TEST_RUNNER_FLYOVER_EXPORT_*` from ordinary tests. Preserve ordinary filters, artifact consumers, aggregate schemes, full validation and [the hosted smoke case](../../Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift). Update [the command test](../../Tools/Testing/Tests/test_xcode_command_contracts.py) that currently expects forwarding on `--snapshots`. Supply registration and its resolver in the reduced checkout. Check method filtering, renderer pins, host checks and conflicting options.
3. Add `./flyover capture --app where --output <directory>` beside `export`. Require a fresh explicit destination for `capture` so it cannot overwrite a complete local site. Move the shared profile defaults out of [CLI dispatch](../../Tools/Flyover/flyover_cli.py) so validation never imports a command. Share parsing, Git metadata and the native runner. Require a fresh, populated capture for the requested app and profiles. A test can return successfully without writing anything. Keep one unactivated synthetic Where world per export. The [Swift exporter](../../Apple/Shared/Flyover/Sources/FlyoverWebExporter.swift) stays app-agnostic.
4. Split [validation](../../Tools/Flyover/flyover_manifest.py) into capture files and a complete viewer with its assets. Return the exact paths each consumer may copy. `export` adds the local shell to a staged capture. `dev` builds the current viewer over capture files alone, even if the old shell is missing. `preview` requires a complete export. Keep [directory and marker safeguards](../../Tools/Flyover/flyover_publication.py), [no-follow reads](../../Tools/Flyover/flyover_artifact_access.py) and exclusive writes. Drop `captures_only` after matching the file lists. Keep markers local.
5. Change the [export fake](../../Tools/Flyover/Tests/test_flyover_export.py) to write capture data only during the native call. Today its web build writes the entire fixture. Update the shell fake that expects `--only` too. Move the two [loader cases](../../Apple/Shared/Flyover/Tools/Tests/load_atlas_test.js) into [the viewer suite](../../Web/Flyover/tests). Keep the [shell suite](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) responsible for command failures and interruption. Check both local and [web job](../../Tools/CI/web_worker.py) discovery so the loader cases run once in each path.

### 3. Build a Flyover website from a local capture

Today [`flyover_pages`](../../Tools/Flyover/flyover_pages.py) downloads a complete old viewer into a directory containing `apps/index.html`. Separate fetching from rendering and exercise the new operation locally before connecting the workflows.

- Add separate capture pack and unpack operations in [`flyover_bundle`](../../Tools/Flyover/flyover_bundle.py) for offline use. Pack only the batch receipt and validated data paths, excluding local markers. Check clean A, membership and profiles. Exercise the same [v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) in Swift, Python and TypeScript.
- Add a separate `python3 -m Tools.Flyover.flyover_pages render --input "$tmp/input" --output "$tmp/flyover"` operation. Give it a local inventory result and the ZIP when present. Verify the bytes before extraction in private scratch. Use an empty destination without tokens, network, Xcode, installer files or previous viewer.
- Build [the Astro shell](../../Tools/Flyover/flyover_site.py) once for all included apps. Copy each capture into its own new `<app>/` directory and add the shell. Apply `version_images` only to these copies. Update every reference, verify the final files without local markers and generate the index. Keep the raw archive unchanged. Record source and output identities alongside the tree. [05.2](05.2-offline-assembly.md) settles the common packaging.

### 4. Switch daily capture and Pages together

1. In [CircleCI](../../.circleci/config.yml), set `require_site_dependencies: false` on `export-flyover` and exclude Node from the job’s mise installation and activation from the start (`MISE_DISABLE_TOOLS=node`). Keep `use_caches: false` and `./ide --no-open`. Check the requested SHA before [the retry loop](#what-can-retry). Run `capture` serially for each app. Retry the whole batch only on the runner’s explicit early failure. Validation, packaging and publication errors cannot trigger a retry of capture. Change the stored and requested artifact path to `flyover/captures.zip` together.
2. Share one definition of capture tags and published inventory across the controller, fetch and retention. Implement [admission](#when-can-we-start-circleci) in the controller. Verify the exact worker output before creating the draft prerelease with [`--verify-tag`](https://cli.github.com/manual/gh_release_create) and `--latest=false`. Include the source run, pipeline ID, verified size and digest in the draft record. Compare the actual upload with that record. Recheck the ref and main before publication. Request Pages only after success. Reject a wrong checkout or stale worker protocol.
3. In [the Pages workflow](../../.github/workflows/installer-pages.yml), give only the Flyover `fetch --output "$tmp/input"` step read credentials for capture lookup. Pass the result to the unprivileged renderer. Preserve the release output used by retention. Check installer presence, required editor output and total size at the combined workflow boundary until 05.2. Remove the old package operations and combined CLI in this commit. Obsolete workflow arguments must fail before upload.
4. Preserve deployment retry checks. After confirmed deployment, protect the deployed and newest captures and seven days of releases. Ignore drafts and unrelated or legacy tags. Never prune on failed, skipped or empty first deployment. Update command help, [tooling docs](../../Tools/README.md), [Flyover](../../Apple/Shared/Flyover/README.md) and its [publication rules](../../Tools/AGENTS.md#flyover-publication). Replace stale `Tools/Tests` discovery in [the viewer guide](../../Web/Flyover/README.md) with the Flyover group command below.

## Recovery

- **Local failure.** Reap child processes. Preserve the [two-rename recovery rules](../../Tools/README.md). Before installation restore the backup only if the destination is absent. Keep a newly installed output on cleanup failure. Report any retained backup. Preserve protected-root alias checks and reject symlinks in markers, content and replacement reads.
- **Clearing the tag.** Require proof that no worker started on this request. A local failure before submission or a definitive rejection qualifies. A failed worker stays reserved. Recheck the exact ref and absence of any release, including [drafts](https://docs.github.com/en/rest/releases/releases#list-releases), while holding the daily group. If any proof is unavailable, leave the tag in place.
- **Lost controller.** Never clear another run’s tag. Allow a manual retry in the daily workflow to finish a complete draft only while A is still main. Verify the original run, exact tag and asset against the recorded worker digest, then repeat the batch checks. With no trustworthy result, leave the tag and wait for another commit. No Mac rerun or separate recovery service.
- **Superseded capture.** Check current main again before making a draft public. If B replaced A, leave A’s tag and draft alone. Publishing the old draft late could make it appear newer than B and eventually let retention remove B.
- **Pages failure.** Keep the previous deployment. Retry Pages against verified inputs. A damaged published archive requires investigation or a fresh commit. Do not replace a published asset, delete historical releases for the transition or silently deploy an older viewer.

## Acceptance and verification

Use temporary directories, fake providers and clean checkouts. Keep live publication off. Record commands, processes, inventories and limitations. Apply [R-12](README.md#which-checks-should-survive-a-trial) to retire trial-only checks.

| Requirement | Passing case and failure that must remain visible |
| --- | --- |
| R-02, R-06–07 | Use clean sparse checkouts so deleting tracked web files cannot mark A dirty. Deny Node, npm, viewer sources, old generated files and the installer web fixture **from setup**. Run the two Mac commands below in separate fresh workspaces. Require actual capture files, correct profiles and fixed evidence dates. Reintroduce the aggregate scheme or web setup and observe the failure. Check the worker setup in the resolved CircleCI configuration and rehearse it locally. Distinguish that from a hosted run. |
| R-06–07, R-12 | Try a second app in a disposable registration with its own test adapter. Add no app-specific dispatch or viewer branch. Reject an unknown method, no output, missing app or profile, wrong commit, dirty batch and extra shell. Confirm both hosted methods run ordinarily, with no external output even with stale export variables. The smoke case alone never reads these settings. |
| R-10, R-12 | Stage two failed captures and a third success in one worker. Expect one verified ZIP with no leftovers. Check first-try success, cancellation and the shared timeout. Exercise the real command boundary with the same nonzero `./test` status for a confirmed early failure and a reporting failure after all images exist. Only the former may retry. Neither may publish the failed attempt. |
| R-10, R-12 | Start with a good release and site on fake providers. Exhaust three attempts. Require no fourth attempt, no Pages request and no change to either output. Drop an upload before storage, then in a separate run lose its reply after storage. Only the first case may send the same ZIP again. Neither may restart capture. |
| R-10, R-12 | With fake GitHub and CircleCI, repeat a successful daily request, lose the start reply, complete late, lose the publish reply and retry after retention. Observe at most one successful capture per SHA. Retry after a local failure before submission and after proven rejection. A failed worker or storage failure after success must leave the tag reserved. After a lost upload reply, retry a complete, verified draft on current main and publish once without starting a worker. Publish B and attempt to finish an older A. B stays newest. A conflicting tag, bad digest or incomplete draft cannot deploy. |
| R-06, R-10 | Pass the Mac ZIP through `fetch` with a fake release service. On Linux, render that input from two clean, visibly different viewer revisions into fresh roots. Serve each actual tree at `/Stuff/flyover/where/` as in [03a](03a-flyover-trial.md#2-change-only-the-viewer). The [regular browser server](../../Web/Flyover/tests/browser/server.mjs) substitutes synthetic data. Verify identical input hashes, changed viewer behavior, both themes, thumbnails, full images and deep links. Verify all image references after versioning. Add and retire a registration at B. |
| R-09–10, R-12 | Try only legacy releases, a draft, two nonempty disjoint registrations, API failure and a corrupt newest capture. Check the first-day and failure paths separately. Drop a thumbnail with and without its declaration. Substitute a valid same-size PNG after fixing the expected digest. Test an unsafe ZIP, schema 999, a missing linked script and an oversized site. No damaged output reaches the upload step. |
| R-02, R-06, R-12 | Recheck `export`, `dev` and `preview` with fresh, marked, unmarked and symlinked destinations. Repeat [03a’s copy comparison](03a-flyover-trial.md#what-to-keep) against the actual inventory. Interrupt replacement. Exercise old workflow arguments against new code. Run host and viewer checks separately. Confirm full test discovery, including normal snapshot and artifact routes. |

From the root on the pinned Mac, with a fresh `tmp` outside the checkout for each proof, run the following proposed commands after restricted setup. In a web-enabled checkout run the regular smoke test and export.

```sh
./flyover capture --app where --profile phone-light --output "$tmp/raw"
FLYOVER_SOURCE_SHA="$(git rev-parse HEAD)" python3 -B -m Tools.Flyover.flyover_ci --output "$tmp/captures.zip"
```

```sh
FLYOVER_EXPORT_DIRECTORY="$tmp/unexpected" FLYOVER_EXPORT_PROFILES=invalid \
TEST_RUNNER_FLYOVER_EXPORT_DIRECTORY="$tmp/unexpected" TEST_RUNNER_FLYOVER_EXPORT_PROFILES=invalid \
  ./test --only WhereUISnapshotTests/WhereFlyoverWebExportTests --record never
test ! -e "$tmp/unexpected"
./flyover export --app where --output "$tmp/complete"
./flyover dev --output "$tmp/complete"
./flyover preview --output "$tmp/complete"
```

Stop each server after checking its page. Run the affected suites with locked dependencies, plus the normal Swift, shell and Python/web checks for edited files.

```sh
python3 -B -m Tools.Testing.tool_tests --group Flyover --group Testing --group CI
python3 -B -m unittest Tools.Tests.test_circleci_pipeline
python3 -B -m Tools.Testing.run_unittests .circleci/Tests
bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh
mise exec -- npm run check --workspace stuff-flyover-site
mise exec -- npm run test:browser --workspace stuff-flyover-site
```

## Decisions and revisions

[US-01–04 and R-01–02, R-06–07, R-09–10, R-12](README.md#requirements) and [X-01–03](README.md#not-required-and-explicitly-avoided) apply. Preserve full validation and [separate signing](04a-signing-and-publication.md). No selector, new package manager, legacy archive reader, byte-for-byte reproducibility guarantee or independent deployment in 05.

December 26. [Q-11 and Q-30–34](README.md#questions-and-resolutions) record the owner’s scope and transition. After discussion, the owner approved bounded attempts inside one worker. The single launch rule stays in force. The date fix is limited to Where’s fixture. Other small pixel variations are measured separately. No global clock changes.

## Refinement trigger and resume point

Discussion and [retry review](README.md#retrying-a-failed-capture) are complete. When the owner requests implementation, begin with the fixture and clean Mac capture. Stop to revisit the design if a second app needs product-specific viewer code, a capture still builds another website, or a retry could duplicate a successful worker. No implementation or live cutover has started.
