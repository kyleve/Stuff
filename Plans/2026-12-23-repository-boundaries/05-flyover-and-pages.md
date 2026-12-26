# 05 · Record and publish Flyover captures per app

- Status: complete
- Depends on: [03 · Installer handoff](03-installer-handoff.md), [03a · Flyover trial](03a-flyover-trial.md)
- Shared context: [Overview](README.md)

## Summary

Before 05, one failed app could discard every other app’s screenshots. A viewer build error could stop recording before the simulator started.

1. **Record one app at a time on one Mac.** Set up once per main commit. Try each registered test up to three times. A failed test never makes a successful app repeat its work.
2. **Publish one capture per app and commit.** Keep PNG screenshots, thumbnails and the manifest in that app’s ZIP. A failed recording leaves the prior capture available. A damaged published capture stops that site’s build. Fix the moving date in Where’s “Add evidence” example.
3. **Build a complete website for each app.** Keep `./flyover export` browsable locally. Deploy all required sites together. A [first refresh](#what-happens-on-the-first-day) before the first new capture can temporarily remove legacy Flyover links.

## What if only Where succeeds?

Suppose both apps published at A. At B, Where passes and Mr Review fails three times. The next successful Pages build shows Where’s new screens at `/flyover/where/` and Mr Review’s earlier screens at `/flyover/mrreview/`. Reverse the recording order and the result should be the same. Today [only Where is registered](../../.github/flyover-apps.json). Mr Review illustrates a future registration.

![Illustrative run on one Mac. Where publishes B, Mr Review keeps A, and the next Pages deployment includes both.](illustrations/flyover-apps.svg)

A red daily run can still deliver Where’s update. We [tried both app orders](README.md#can-where-publish-if-mr-review-fails) with simulated tests.

| Failure | CircleCI | GitHub daily workflow |
| --- | --- | --- |
| Only Mr Review fails to record | Succeeds with Where’s ZIP | Publishes Where, requests Pages, then reports failure for Mr Review |
| The Mac job fails | Fails | Publishes nothing and reports failure |

A failed **recording** leaves the previous capture available. A failed **website build** blocks the whole deployment. For example, if Mr Review’s newest published ZIP is corrupt or its viewer cannot build, the existing site stays live. Where’s new capture is still published and can be used on the next [full refresh](05.2-offline-assembly.md#who-queues-the-refresh).

## Can the viewer run without capture?

Yes, if we already have a verified ZIP. Suppose we fix keyboard navigation at commit B. Yesterday’s capture at A already contains every screenshot needed to try the fix. A Pages build can put B’s viewer around A’s files immediately. The next daily run can capture B on its normal schedule. A second daily request for B should cost no simulator time. An app that exhausted its attempts waits for a later commit.

![The Linux build combines a verified Where capture from A with a new viewer from B. The simulator runs only on the capture side.](illustrations/flyover-handoff.svg)

[03a](03a-flyover-trial.md#did-both-viewers-reuse-the-capture) proved the second half with two viewers. Its Mac prototype used an edited scheme and bypassed the normal commands. [The execution record](#execution-record) covers the real entry points.

## Review focus

- [What can retry?](#what-can-retry) If Mr Review fails after writing its images, which files survive? Retrying the entire job would repeat Where’s work.
- [How do partial results reach GitHub?](#how-do-partial-results-reach-github) Can a controller publish Where, request Pages and still report the missing app? The current client rejects all artifacts from a failed job.
- [What happens on the first day?](#what-happens-on-the-first-day) Can a new app wait for its first capture without losing an existing site? A failed inventory query must never empty the directory.

## What crosses the boundary?

Keep the [Flyover modules](../../Tools/Flyover) and one [viewer workspace](../../Web/Flyover). Swift owns screen and profile semantics. Python validates the files it transports. The viewer owns navigation, loading and display. App IDs stay stable across test renames.

| Owner | Input | Result |
| --- | --- | --- |
| Hosted test | One registered method, profiles, output directory and build metadata | One app’s manifest, screenshots and thumbnails |
| Mac worker | A successful test and verified files at A | `flyover/<id>/capture.zip` |
| GitHub controller | That ZIP verified against the requested app and clean A | One `capture.zip` on `flyover-capture-<id>-<full SHA of A>` |
| Trusted fetch | Registration and published release inventory | The newest verified capture per registered app, or confirmed absence per app |
| Linux renderer | One app’s local ZIP, expected identity and viewer source at B | One complete site under `flyover/<id>/` and a private build record |
| Local export | A fresh single-app capture, possibly dirty, and the local viewer | A browsable directory for `./flyover preview` |

**What does one builder own?** Each finished site is a [release unit](README.md#what-can-ship-independently). For example, `flyover/where` owns everything under `flyover/where/`. It carries all its viewer files, even if another app uses the same source. The daily ZIP supplies only the capture. [05.2](05.2-offline-assembly.md#what-defines-a-release-unit) will generalize this handoff across sites.

**What makes one recording complete?** Require the existing v1 `manifest.json` at the ZIP root and exactly the PNGs it declares. Check the expected ID, source SHA, clean build and both default phone profiles at A on the worker and again on GitHub. The [trial](README.md#what-does-a-flyover-archive-prove) passed with just one profile. Never derive the expected list from the archive. Local `--profile` remains repeatable.

Require [the exporter’s primary thumbnail](../../Apple/Shared/Flyover/Sources/FlyoverWebExporter.swift) per new image and all declared smaller sizes. The [v1 reader](../../Tools/Flyover/flyover_images.py) permits omitted thumbnails. Keep screen IDs, profiles and deep links. Reject unknown formats, unsafe paths, missing or extra files, invalid PNGs and oversized inputs. Keep the [archive limits](../../Tools/Flyover/flyover_bundle.py) of 100,000 files and 900,000,000 bytes per ZIP, including expanded data. Exclude HTML, scripts, viewer inventories, replacement markers and the old batch receipt.

**Should we change the images?** [The format trial](experiments.md#would-jpeg-shrink-flyover) found that JPEG lost transparency on 256 images. Optimizing PNG cut the ZIP from 425 to 337 MB. Lossless WebP reached 198 MB but needs a fallback for tall images. [Q-39](README.md#questions-and-resolutions) leaves that choice open. The capture contract in 05 stays PNG.

**Which revision do visitors see?** Verify the exact app tag points directly at A. Match its ID and SHA to the manifest. [GitHub ignores `target_commitish` for existing tags](https://docs.github.com/en/rest/releases/releases#create-a-release). Check the asset’s size and digest. Record the app ID, title, capture release and digest, actual viewer checkout B and final file inventory outside the public tree. Preserve A and the real capture time in the served manifest. Where and Mr Review can show different capture commits.

## When can we start CircleCI?

Keep [the daily and manual main workflow](../../.github/workflows/flyover-daily.yml) and its single concurrency group. The [old controller](https://github.com/kyleve/Stuff/blob/7b77d3afaa0dd5d79ba078e8c7a6369673c97206/Tools/Flyover/flyover_distribution.py) started CircleCI before creating a release. If GitHub timed out, a retry could find no release while the first Mac was still working. [A retry trial](README.md#can-a-retry-start-the-same-capture-twice) reproduced two successes.

Reserve the shared job with `flyover-run-<full SHA>`. Only a controller that has verified current main and confirmed [creation of the ref](https://docs.github.com/en/rest/git/refs#create-a-reference) there can submit one start. The reservation never carries a release. Each successful app gets [its own release tag](#what-crosses-the-boundary).

| What the controller knows | Action |
| --- | --- |
| No reservation, app tags, drafts or releases for this SHA | Reserve before dispatch. Stop if another controller wins or the response is uncertain. |
| This controller can prove no worker started | Only the creator, still in the serialized workflow, may [clear its own reservation](#recovery). |
| Worker started, timed out, finished or left partial results | Keep the reservation. Never replay a lost start, force a tag or rerun the Mac job directly. A missing app waits for a later commit. |
| An app release exists, is recoverable or was pruned | Never launch again for this SHA. Recover verified drafts and retry Pages separately. Investigate inconsistent tags. |

This rule covers automatic and manual daily runs. Local exports, test fixtures and smoke checks remain repeatable. The Mac stays unsigned, without shared caches or publication credentials.

## What can retry?

[The worker](../../Tools/Flyover/flyover_ci.py) loops over registered apps. It calls the [same recording function](../../Tools/Flyover/flyover_export.py) as local capture. Only the worker retries a failed hosted command. [The CLI](../../Tools/Flyover/flyover_cli.py) can return the same status for test and validation failures.

```text
for app in registered_apps:
    run ./test --flyover-record app.testIdentifier in fresh staging
    retry a failed test up to twice, each time in new staging
    if the test passed, validate and package that app once
    report any app failure and continue to the next app
```

- **Test failure.** Wait for the process to exit, discard its staging directory and retry only this app. [Logging can fail after rendering](../../test). Accept the occasional repeat render. Discard even valid files from a failed attempt.
- **Test success.** Require valid, fresh output before accepting the recording. No output, invalid data or a packaging error fails that app. Never rerun its test to repair validation, packaging, upload or deployment.
- **Shared failure.** A wrong checkout, unusable registry, cancellation, lost machine or expired job deadline can stop the whole run. Keep one [capture timeout](../../.circleci/config.yml) across all apps. The [controller’s one-hour wait](../../Tools/circleci_pipeline.py) includes queueing and setup. Neither clock restarts. Loss of contact never permits another start.

## How do partial results reach GitHub?

[The CircleCI client](../../Tools/circleci_pipeline.py) accepts artifacts only from a successful job and workflow. The worker succeeds when it completes the loop and hands off at least one verified ZIP. Log any app failures. If none succeeded, fail the job. A failed or interrupted job supplies no results.

1. The worker stages each ZIP privately and moves only completed archives into the artifact directory. It never uploads an attempt directory.
2. The GitHub controller knows every requested ID from its checkout. Match exactly one artifact at each expected path in the successful job’s listing. A missing, duplicate, invalid or conflicting result fails that app. Never publish an unrequested path. Verify and publish the other apps independently.
3. Request the shared Pages build once if any app published. **Then fail the daily workflow visibly** for any failed app or failed request. List the affected IDs without logging credentials or signed URLs. A failure to publish one ZIP must not suppress another app’s release or Pages request.

## What happens on the first day?

Ignore `flyover-atlas-*` releases. No historical migration, deletion or fallback reader. The old public site stays live until the next successful combined deployment.

- **First capture pending.** After a successful inventory read, omit a registered app with no published capture yet. A draft supplies no content. If none qualify, keep the existing “No published atlases yet” index and app-download link. Legacy links can be unavailable until the first new capture.
- **Prior success.** Choose the newest published capture for each ID by publication time, then release ID. Never sort commit hashes. An unsuccessful recording creates no new release, so the previous one remains current. A failed lookup, malformed record or broken newest asset stops the affected build. Never silently use an older version or treat the error as absence.
- **Registration changes.** Keep only registered IDs. Remove a retired app’s link and route together. Compute `/flyover/` from the sites actually included. A new app can join later without changing existing routes.

## How should Pages retry?

Before 05, a deploy-only retry could reuse a previous build if its run number still looked current. In [a simulated retry](experiments.md#can-a-newer-run-number-contain-older-pages), run 9 rebuilt from current inputs after run 10 finished building. Run 10 still passed the check when we retried just its deployment. Replaying the old tree could bring back retired install links.

The [existing workflow queue](../../.github/workflows/installer-pages.yml) now requires a **fresh Pages build in the same attempt**. Compare the build job’s existing `build-attempt` output with `github.run_attempt`. Deploy only when they match, using the attempt-specific artifact name. Cleanup also requires its confirmed deployment and matching capture list. Stop a deploy-only or cleanup-only retry with instructions to start **App Install Site** on `main`. No signing or recording is needed.

**Which requests can replace a waiting refresh?** Only a fresh request on `main`. The [workflow queue](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency) applies before the build job checks the branch. A dispatch on another branch could displace a pending retirement and then skip every job. Give non-main runs a separate group. Keep `installer-pages` on main, with the current queue settings for fresh requests and retries.

**What about runs from before the switch?** Keep the workflow filename. Confirm a new, higher-numbered main run at cutover. A deploy-only retry from before the switch still uses the old check, which [skips when it sees that newer run](experiments.md#can-a-newer-run-number-contain-older-pages). A full rerun with old commands checks out current main and must fail on the obsolete arguments before upload.

## Steps

These steps describe the work from [the reviewed starting point](https://github.com/kyleve/Stuff/tree/7b77d3afaa0dd5d79ba078e8c7a6369673c97206). The daily commands kept their existing archive format through step 3. See [the execution record](#execution-record) for results and limitations.

### 1. Fix the “Add evidence” fixture

Three [captures of the same commit](README.md#does-the-same-commit-show-the-same-screen) showed three different dates. [The screen](../../Apple/Apps/Where/WhereUI/Sources/Evidence/AddEvidenceView.swift) uses [PreviewSupport](../../Apple/Apps/Where/WhereUI/Sources/Preview/PreviewSupport.swift), which lets [the model](../../Apple/Apps/Where/WhereUI/Sources/Model/AddEvidenceModel.swift) default to `Date()`. Pass the existing `referenceNow` clock from that fixture. Keep the app’s injected clock and the real capture timestamp.

Check the fixture’s `capturedAt` against the reference instant. Confirm that both light and dark captures show the date and time for July 15, 2026 at noon Pacific in the pinned environment. Leave the native date picker and its formatting alone. Do not add a second daily capture, an all-screen snapshot suite or a pixel tolerance.

### 2. Capture one app without building a website

The [previous export](https://github.com/kyleve/Stuff/blob/7b77d3afaa0dd5d79ba078e8c7a6369673c97206/Tools/Flyover/flyover_export.py) built Astro before calling [the test wrapper](../../test). The wrapper ran web-enabled host checks, then `--only` filtered **after** Xcode prepared all six snapshot bundles, including the [installer web fixture](../../Tests/Project.swift). [03a](03a-flyover-trial.md#which-build-needed-node) failed before Where ran.

1. Derive a single-bundle export scheme from each existing member of [`snapshotTests`](../../Workspace.swift). Reuse the snapshot scheme helper, test host, simulator, renderer settings and Xcode checks. Keep legitimate native dependencies. Run `./test --flyover-record "<registered testIdentifier>"` using that method’s bundle. Preserve the snapshot settings even for an app with its own focused-test shortcut. Have `./test` combine [Flyover’s registration lookup](../../Tools/Flyover/flyover_apps.py) with [Testing’s generic snapshot inventory](../../Tools/Testing/test_runner.py). Keep Flyover imports out of Testing. Its test helpers already supply Flyover, so a reverse import would recreate a [package cycle](04.2-python-fixtures.md). Refuse unknown or conflicting selections. Never take an arbitrary scheme.
2. Require a unique registered method, known snapshot bundle, output directory and explicit profiles. Run only that method. Bypass the web-enabled host checks for this route. Keep reference snapshot recording off. Forward export variables only here. Strip inherited `FLYOVER_EXPORT_*` and `TEST_RUNNER_FLYOVER_EXPORT_*` from ordinary tests. Preserve ordinary filters, artifact consumers, aggregate schemes, full validation and [the hosted smoke case](../../Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift). Update [the command test](../../Tools/Testing/Tests/test_xcode_command_contracts.py) that currently expects forwarding on `--snapshots`. Supply registration and its resolver in the reduced checkout. Check method filtering, renderer pins, host checks and conflicting options.
3. Add `./flyover capture --app where --output <directory>` beside `export`. Require a fresh explicit destination for `capture` so it cannot overwrite a complete local site. Move the shared profile defaults out of [CLI dispatch](../../Tools/Flyover/flyover_cli.py) so validation never imports a command. Share parsing, Git metadata and the one-app recording function. Run the hosted test once for a local request. Only the daily caller opts into retries. Require a fresh, populated capture for the requested app and profiles. A test can return successfully without writing anything. Keep one unactivated synthetic Where world per export. The [Swift exporter](../../Apple/Shared/Flyover/Sources/FlyoverWebExporter.swift) stays app-agnostic.
4. Split [validation](../../Tools/Flyover/flyover_manifest.py) into capture files and a complete viewer with its assets. Return the exact paths each consumer may copy. `export` adds the local shell to a staged capture. `dev` builds the current viewer over capture files alone, even if the old shell is missing. `preview` requires a complete export. Keep [directory and marker safeguards](../../Tools/Flyover/flyover_publication.py), [no-follow reads](../../Tools/Flyover/flyover_artifact_access.py) and exclusive writes. Drop `captures_only` after matching the file lists. Keep markers local.
5. Change the [export fake](../../Tools/Flyover/Tests/test_flyover_export.py) to write capture data only during the native call. Previously its web build wrote the entire fixture. Update the [shell fake](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) that expects `--only` too. Both success fixtures need primary thumbnails, which they previously omitted. Keep a separate v1 reader case that permits omission. Move the two [loader cases](../../Web/Flyover/tests/load-atlas.test.ts) into [the viewer suite](../../Web/Flyover/tests). Keep the [shell suite](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) responsible for command failures and interruption. Check both local and [web job](../../Tools/CI/web_worker.py) discovery so the loader cases run once in each path.

### 3. Build a Flyover website from a local capture

The [old Pages command](https://github.com/kyleve/Stuff/blob/7b77d3afaa0dd5d79ba078e8c7a6369673c97206/Tools/Flyover/flyover_pages.py) downloaded a complete viewer into a directory containing `apps/index.html`. Separate fetching from rendering and exercise the new operation locally before connecting the workflows.

- In [`flyover_bundle`](../../Tools/Flyover/flyover_bundle.py), pack and unpack one app’s validated data paths without local markers. Exercise the same [v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) in Swift, Python and TypeScript.
- Add `python3 -m Tools.Flyover.flyover_pages render --app where --input "$tmp/input/where" --output "$tmp/site/where"`. Verify the local ZIP against its expected identity before extraction in private scratch. Use an empty destination without tokens, network, Xcode, installer files, other apps or a previous viewer.
- Add [the Astro shell](../../Tools/Flyover/flyover_site.py) to a private copy. Use relative assets. Apply `version_images` only to the copy, update every reference and check the site without local markers. Keep the original archive unchanged. A single build of the shell can supply several independent outputs.
- Generate an escaped directory page from the included IDs and titles. Keep `flyover/index.html` outside every app output. Its writer needs only those IDs and titles. Call it from the combined workflow now and from [site assembly](05.2-offline-assembly.md#who-owns-the-combined-tree) later, without loading the renderer or capture tools.

### 4. Switch daily capture and Pages together

1. On [CircleCI](../../.circleci/config.yml), set `require_site_dependencies: false` for `export-flyover` and exclude Node from mise setup and activation (`MISE_DISABLE_TOOLS=node`). Keep `use_caches: false` and `./ide --no-open`. The existing `prepare_builder` generates the workspace once. In `flyover_ci`, verify the SHA and registration and run `./test --architecture-only` once before [the loop](#what-can-retry). Use `--no-generate --skip-architecture` only for the prepared worker’s test invocations. Preserve normal setup for local exports. Change the worker’s argument to `--artifacts` and store only the verified ZIPs under `flyover/`. Reject the old `--output` invocation.
2. In [the controller](../../Tools/Flyover/flyover_distribution.py), implement [admission](#when-can-we-start-circleci). Select [per-app artifacts](#how-do-partial-results-reach-github) from a single listing using [the existing selection hook](../../Tools/circleci_pipeline.py). Reuse URL validation, bounded polling, download limits and redacted errors. Leave [InstallerKit’s selection](../../Tools/InstallerKit/circleci_distribution.py) alone.
3. Share tag parsing and inventory across publication, fetch and retention. After verifying each ZIP, create its exact app tag at A and draft an immutable prerelease with [`--verify-tag`](https://cli.github.com/manual/gh_release_create) and `--latest=false`. Include app ID, source run, pipeline ID, verified size and digest. Compare the upload with that record. Recheck the tag and current main before making the release public. Request Pages for the successes even if another app failed.
4. In [the Pages workflow](../../.github/workflows/installer-pages.yml), give only the Flyover `fetch --output "$tmp/input"` step read credentials for lookup. Return explicit presence or absence per registered ID. Render each present site separately and add the directory. Keep the installer, editor and total-size checks at the combined boundary until 05.2. Replace the single `flyover-release` output with the deployed IDs and release tags. Remove old package operations and arguments together. Reject stale protocols before upload.
5. Apply [the queue and retry rules](#how-should-pages-retry). Check for [unfinished deployments](#recovery) in the deploy job. Pass the actual checkout commit to cleanup so it uses the same registry even if main advances. After confirmed deployment, [retention](../../Tools/Flyover/flyover_retention.py) protects seven days of releases plus **each app’s deployed and newest releases**, even if the app hasn’t changed in weeks. Validate the complete inventory and deployed set before deletion. Ignore drafts and unrelated or legacy releases. Keep tags. Never prune after a failed, skipped or empty deployment.

Update the retry instructions in [the installer guide](../../Tools/InstallerKit/README.md) and [Where’s distribution guide](../../Apple/Apps/Where/DISTRIBUTION.md). Update command help, [tooling docs](../../Tools/README.md), [Flyover](../../Apple/Shared/Flyover/README.md) and its [publication rules](../../Tools/AGENTS.md#flyover-publication). Replace stale `Tools/Tests` discovery in [the viewer guide](../../Web/Flyover/README.md) with the Flyover group command below.

## Recovery

- **Local failure.** Reap child processes. Preserve the [two-rename recovery rules](../../Tools/README.md). Before installation restore the backup only if the destination is absent. Keep a newly installed output on cleanup failure. Report any retained backup. Preserve protected-root alias checks and reject symlinks in markers, content and replacement reads.
- **Clearing the tag.** Require proof that no worker started on this request. A local failure before submission or a definitive rejection qualifies. A failed worker stays reserved. Recheck the exact reservation ref and absence of any app tags or releases for this SHA, including [drafts](https://docs.github.com/en/rest/releases/releases#list-releases), while holding the daily group. If any proof is unavailable, leave the tag in place.
- **Upload failure.** Reuse the same ZIP. After a lost reply, inspect that app’s draft first. Accept matching bytes, retry a confirmed missing upload and stop on conflict or uncertainty. A lost publish response requires checking the existing release.
- **Lost controller.** Never clear another run’s tag. Finish a complete draft manually through the daily workflow only while A is still main. Verify the original run, exact tag, app and asset against the recorded digest and repeat the capture checks. Leave successful siblings alone. With no trustworthy result, wait for another commit.
- **Superseded capture.** Check current main again before making a draft public. If B replaced A, leave A’s tag and draft alone. Publishing the old draft late could make it appear newer than B and eventually let retention remove B.
- **Build failure.** The previous deployment stays live. Fix the source or input and start a fresh Pages run. A damaged published archive requires investigation or a fresh commit. Do not replace a published asset, delete historical releases for the transition or silently deploy an older viewer.
- **Interrupted deployment.** Pages can accept a submission just before the job times out. The next queued build may upload its artifact. Before submitting it to Pages, the deploy job must confirm that any previous submission has finished. Check [job attempts](https://docs.github.com/en/rest/actions/workflow-jobs#list-jobs-for-a-workflow-run) and [Pages status](https://docs.github.com/en/rest/pages/pages#get-the-status-of-a-github-pages-deployment) for an interrupted submission. A shared commit alone cannot identify an attempt. If the result is still pending or uncertain, stop before deployment and cleanup. Resolve it in Pages before starting a fresh run.

## Acceptance and verification

Use temporary directories, fake providers and clean checkouts. Keep live publication off. Record commands, processes, inventories and limitations. Apply [R-12](README.md#which-checks-should-survive-a-trial) to retire trial-only checks.

| Requirement | Passing case and failure that must remain visible |
| --- | --- |
| R-02, R-06–07 | Use clean sparse checkouts so deleting tracked web files cannot mark A dirty. Deny Node, npm, viewer sources, old generated files and the installer web fixture **from setup**. Run the two Mac commands below in separate fresh workspaces. Require actual capture files, correct profiles and fixed evidence dates. Reintroduce the aggregate scheme or web setup and observe the failure. Check the worker setup in the resolved CircleCI configuration and rehearse it locally. Distinguish that from a hosted run. |
| R-06–07, R-12 | Add an illustrative Mr Review adapter, snapshot bundle and registration in a disposable checkout. Require no app-specific dispatch or viewer branch. Reject an unknown method, no output, missing profile, wrong app, wrong commit, dirty capture and extra shell. Run both Where tests normally with stale export variables. Neither writes to that destination. |
| R-10, R-12 | In one worker, fail Mr Review twice and then succeed. Count one workspace generation, one architecture check and one Where invocation across all attempts. Fail before writing and after all files exist using the same nonzero `./test` exit. Both discard that attempt and retry only Mr Review in fresh staging. After a passing test, fail validation and packaging separately. Neither may retry recording or leave a partial ZIP. Continue to the next app. Check cancellation and the one shared deadline. |
| R-10, R-12 | Start with two good releases at A. At B exhaust Mr Review’s three attempts in either app order. Verify one new Where release, a Pages request, a visible daily failure and the earlier Mr Review capture still served after successful deployment. Repeat with a missing, duplicate or corrupt worker artifact and a failed GitHub asset upload for one app. Each must still allow the other app to publish and trigger Pages. If the CircleCI workflow fails or no app succeeded, require no new release or Pages request. |
| R-10, R-12 | With fake providers repeat a successful daily request, lose the start reply, complete late and retry after retention. Never start again for that SHA. Retry after proven rejection. Drop an upload before storage, then lose its reply after storage. Only the first case may send the same ZIP again. Recover one complete draft on current main without touching a published sibling. A lost publish reply, stale draft, conflicting tag or bad digest cannot cause a second release. |
| R-06, R-10 | Pass the Mac ZIP through `fetch` with a fake release service. On Linux, render that input from two clean, visibly different viewer revisions into fresh roots. Serve each actual tree at `/Stuff/flyover/where/` as in [03a](03a-flyover-trial.md#2-change-only-the-viewer). The [regular browser server](../../Web/Flyover/tests/browser/server.mjs) substitutes synthetic data. Verify identical input hashes, changed viewer behavior, both themes, thumbnails, full images and deep links. Verify all image references after versioning. Render a second app with a different capture commit. Serve each root with its sibling absent. Verify the displayed source and complete viewer assets. Neither output may include the shared directory page or write outside its own route. |
| R-10–12 | Exercise the [workflow guards](../../Tools/CI/Tests/test_pages_deployment.py) and [retention](../../Tools/Flyover/Tests/test_flyover_retention.py) with fake providers. After a newer catalog retires a PR, try to redeploy or prune using an earlier attempt’s outputs. Both must stop even on the same commit. Confirm that a new Pages run rebuilds from current inputs and never calls a recorder or signer. Rehearse old commands against the new checkout and an old deploy-only retry after a newer main run. Neither may publish the previous format. |
| R-11–12 | Queue a retirement behind an active run, then dispatch on a different branch. The retirement must still run. Cancel the active job after Pages accepts its submission and lose the reply. The waiting run cannot submit or prune until that submission finishes, even with the same source SHA. Advance main before cleanup and verify the deployed app list against the original checkout. |
| R-09–10, R-12 | Try only legacy releases, a draft, a newly registered app, retirement, API failure and a corrupt newest capture. Verify the directory and deployed tag set. Leave an app untouched past seven days. Its deployed and latest captures must survive another app’s cleanup. Drop a thumbnail with and without its declaration. Substitute a valid same-size PNG after fixing the expected digest. Test an unsafe ZIP, schema 999, a missing linked script and an oversized site. No damaged output reaches the upload step. |
| R-02, R-06, R-12 | Recheck `export`, `dev` and `preview` with fresh, marked, unmarked and symlinked destinations. Repeat [03a’s copy comparison](03a-flyover-trial.md#what-to-keep) against the actual inventory. Interrupt replacement. Exercise old workflow arguments against new code. Run host and viewer checks separately. Confirm full test discovery, including normal snapshot and artifact routes. |

From the root on the pinned Mac, use a fresh `tmp` outside the checkout for each proof. Rehearse restricted setup separately. For the worker proof include the same `./ide --no-open` as CircleCI, once before invoking the worker. In a web-enabled checkout run the regular smoke test and export.

```sh
./flyover capture --app where --profile phone-light --output "$tmp/raw"
FLYOVER_SOURCE_SHA="$(git rev-parse HEAD)" python3 -B -m Tools.Flyover.flyover_ci --artifacts "$tmp/captures"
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

[US-01–04 and R-01–02, R-06–07, R-09–12](README.md#requirements) and [X-01–03](README.md#not-required-and-explicitly-avoided) apply. Preserve full validation and [separate signing](04a-signing-and-publication.md). No selector, new package manager, legacy archive reader, byte-for-byte reproducibility guarantee or independent Pages deployment.

December 26. [Q-11 and Q-30–35](README.md#questions-and-resolutions) replace the [shared ZIP and whole-batch retries](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Plans/2026-12-23-repository-boundaries/05-flyover-and-pages.md#what-can-retry) with one shared Mac setup and independent app results. The owner accepts rare re-rendering after a failed test and a shared machine failure. Keep the date fix local to Where’s fixture. No global clock changes.

## Refinement trigger and resume point

The [whole-site review](README.md#reviewing-the-whole-site-refresh) updates the [per-app plan](README.md#independent-flyover-sites) for the new deployment decision. The [next planned site work](05.1-installer-and-editor.md) needs separate refinement and approval. The [format question](experiments.md#would-jpeg-shrink-flyover) is independent of it. Revisit if adding a second app needs special dispatch, recording still builds another website, or an app failure erases another’s result. [08](08-affected-checks.md#could-we-record-only-changed-apps) covers evidence for future selective recording. No live cutover during verification.

## Execution record

December 26. The owner requested 05 in [#820](https://github.com/kyleve/Stuff/pull/820) at [the reviewed plan](https://github.com/kyleve/Stuff/tree/7b77d3afaa0dd5d79ba078e8c7a6369673c97206). Checked #819 and #820 at 18:07 UTC. Neither had review feedback. The two required [trials](03a-flyover-trial.md#what-to-keep) are complete.

**1. Fixture.** The new regression failed on the wall clock. After passing `PreviewSupport.referenceNow` to the preview model, `./test --only WhereUITests/AddEvidenceModelTests --only WhereUITests/WhereFlyoverCatalogTests --no-generate` passed all 11 cases on Xcode 27.2 and iOS 27.2. SwiftFormat and SF Symbols lint passed. The full export in step 2 showed Jul 15, 2026 at 12:00 PM in both themes. The manifest still recorded the real capture time.

**2. Local commands.** [The dedicated scheme](../../Workspace.swift) ran only the requested Where method. `./flyover export --app where` recorded 64 screens, 226 states and 452 images in 405 seconds including setup and the viewer. Both `dev` and `preview` served the exported manifest, a thumbnail and its full image byte for byte on loopback. Both stopped on interrupt. The [ordinary invocation above](#acceptance-and-verification) ran both Where methods and left the unexpected path absent.

All 244 Flyover, Testing and CI cases passed. The shell suite passed including interruption with a live child. The [viewer suite](../../Web/Flyover/tests) passed 17 unit cases, including both loader cases. The browser suite passed 199 with five expected skips. Astro, lint, SwiftFormat and ShellCheck passed. The daily workflow kept its old archive until step 4.

**Clean capture at [98846d2b4](https://github.com/kyleve/Stuff/commit/98846d2b49997b754f3bdc48b4f0e547aacd695f).** A sparse checkout omitted Web, npm manifests, the Astro builder and the installer fixture module from setup. We disabled Node in mise and put rejecting stubs for Node, npm, npx and Astro on PATH. The [one-profile command](#acceptance-and-verification) called none of them. It produced 226 states and 1,126 PNGs in 341 seconds, with clean Git status and the correct SHA. Its Add evidence PNG exactly matched step 2. The same method through the ordinary aggregate scheme failed in `ToolsSnapshotTests` preparing the missing installer fixture.

In that disposable checkout an illustrative Mr Review test, bundle, scheme entry and registration produced two screens in both themes via `./flyover capture --app mrreview`. No dispatcher, viewer or tool edits. Where remains the only real registration. When a second real app joins, share [the environment parsing and snapshot capture](../../Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift) in test-only support. The trial reused those parts of Where’s adapter. Each app still owns its catalog, screen identifiers and world.

**3. ZIP to site.** `./test FlyoverTests --no-generate --skip-architecture --skip-host-tests` passed 69 cases. Swift, Python and TypeScript read the shared v1 example. All 248 affected Python tests, three import checks, shell suite, ShellCheck and lint passed. The directory writer imports only schema values from the project. All [dev and preview copies](03a-flyover-trial.md#what-to-keep) matched by SHA-256, 2,253 and 2,257 files respectively.

The [render command](#3-build-a-flyover-website-from-a-local-capture) built two independent nine-file sites from synthetic ZIPs with different commits on Ubuntu arm64, with no host mounts, publication credentials, registry, native code or installer tools. Astro and all 17 viewer units passed there. Producer and receiver rejected an extra shell, dirty source, single profile, missing or undeclared thumbnail, stray file, wrong app or SHA, unknown schema and unsafe path. Substituting an equal-size valid PNG after fixing the expected digest failed before rendering. [Step 4](#execution-record) repeated the exercise with the full Mac ZIP and two browsers.

**4. Worker, release controller and Pages.** [The worker](../../Tools/Flyover/flyover_ci.py) shares setup and isolates attempts. [The controller](../../Tools/Flyover/flyover_distribution.py) reserves the workflow SHA on current main, collects every successful app from one job and requests Pages once. [Pages](../../.github/workflows/installer-pages.yml) pins both deployment and retention to the successful build’s checkout and attempt. The [recovery guide](../../Tools/InstallerKit/README.md#retry-a-pages-deployment) distinguishes a lost response from a confirmed failure before submission.

The 245 grouped tool cases, six shared pipeline tests, 28 CircleCI tests, shell suite, Astro, lint, formatting and guidance checks passed. So did all 97 Flyover tests and three Pages guard cases on system Python 3.9.6. With fake commands and providers, both app orders yielded one Where recording and three failed Mr Review attempts. The controller requested Pages once, reported failure and assembled the earlier Mr Review beside the new Where. A read-only check against [run 51976041107](https://github.com/kyleve/Stuff/actions/runs/51976041107) found its successful predecessor. Actionlint 1.7.12 passed after excluding its diagnostic for the existing [GitHub queue setting](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency).

Review caught relative staging on Python 3.9, one timestamp shared across attempts, hidden Pages assets, incomplete draft receipts and a [client retry](https://github.com/cli/cli/blob/trunk/pkg/cmd/release/shared/upload.go#L124-L146) before inspecting a lost upload. The fixes use absolute staging, a clock per recording and one upload request by verified draft ID. The guard now checks past interrupted setup and skipped attempts to the last known successful submission. The [worker tests](../../Tools/Flyover/Tests/test_flyover_ci.py), [provider tests](../../Tools/Flyover/Tests/test_flyover_distribution.py) and [deployment tests](../../Tools/CI/Tests/test_pages_deployment.py) cover the decisions at their boundaries.

**Mac rehearsal at [f65f0d537](https://github.com/kyleve/Stuff/commit/f65f0d537be82030f8fbb1785e16fd63f6878598).** The CircleCI CLI validated the original config. To expand the API job locally, we supplied the main-branch API event in a temporary config. We ran its pinned tool setup, work directory setup, generation and 3,600-second capture command in a separate sparse checkout. This used local Xcode, preinstalled mise and system Python 3.9.6. There was one `./ide --no-open`, one architecture pass, one dedicated test and no Node, npm, npx or Astro invocation. Generation took 14.5 s, the scheme build 73.2 s and its one test 317.8 s. Relative `--artifacts .build/flyover-ci` produced only `where/capture.zip` (425,031,156 bytes, SHA-256 `05f6ec7b7b512618eda41b6da00394c6d57a420562938af80a6abafe692e89d4`). Both Add evidence screenshots matched the earlier export byte for byte.

**Admission and interruption.** Reran all eight [bounded model cases](README.md#can-a-retry-start-the-same-capture-twice) with `./tla-check CaptureAdmission` outside the checkout. [Admission](../../Tools/Flyover/flyover_distribution.py) maps the tag checks, reservation, single start, observation and confirmed rejection to the controller. One successful worker represents any number of completed app ZIPs. Retention never clears the tag. With a late tag both traces showed a lost observation, a second start, then two successful completions. The early tag passed with two and four runs. The model covers launch safety under the stated assumptions. The provider tests cover app outcomes and lost replies. A real child process interrupted with SIGTERM exited through the worker with status 143, no retry, no surviving child and no staged or published ZIP.

The obsolete worker and Pages `--output` forms and retention `--deployed-release` exited 2 before side effects. The prior deployment script skipped run 10 when a fake main inventory reported run 11. A fresh main run with a higher number remains a cutover check. We ran no hosted capture, tag creation, release or deployment.

**One capture, two viewers.** We passed the Mac ZIP and the sample adapter’s 42,690-byte ZIP through a fake release service and the real [fetch command](../../Tools/Flyover/flyover_pages.py). An Ubuntu arm64 guest with only loopback networking rendered Where twice from those same bytes. Two clean disposable viewer revisions changed the accent and the build label from “Artifact” to “Capture”. The first build took 15.5 s and the second 15.4 s, including validation, hashing and copying. Each wrote 2,257 files. Both served identical manifests and all 2,252 images matched by path and hash. The second viewer also rendered the other app’s 20 images from a different commit in 0.55 s. All inputs stayed unchanged.

Each of the three sites ran alone at `/Stuff/flyover/<id>/`. Chromium and WebKit passed all 12 combinations of site, browser and theme. We checked each source revision, the changed viewer, a deep link, a thumbnail, its full image and the raw PNG link. The build records stayed outside the sites.

**Combined Pages.** On the Mac the [local catalog fixture](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) and Station Type took 1.75 s to build. Including both captures took 7.21 s. All 29 original files were byte-identical afterward. The workflow output and two build records identified the selected releases. The complete tree had 2,312 files totaling 456,036,319 bytes. These timings exclude transfer and deployment. The small illustrative second catalog cannot predict the size of two full apps.

## Outcome

[PR #820](https://github.com/kyleve/Stuff/pull/820) delivers [the four steps](https://github.com/kyleve/Stuff/compare/7b77d3afaa0dd5d79ba078e8c7a6369673c97206...f65f0d537be82030f8fbb1785e16fd63f6878598) under revision `7a7c0cf5-791d-4b6c-bd99-708332c1375f`. [Review](README.md#reviewing-the-flyover-implementation) confirmed the useful handoff is one app’s data. Changing the viewer used no simulator. Adding the sample adapter changed no delivery code. Keep the shared Mac and [one complete deployment](README.md#why-publish-everything-together). When the second real adapter arrives, extract the repeated snapshot setup then. The installer and editor still share an entry point until [05.1](05.1-installer-and-editor.md).

Following [R-12](README.md#which-checks-should-survive-a-trial), keep regression tests for actual capture, validation, recovery and publication decisions. Retire the disposable adapter, tool-denial probes, simulated providers used for the rehearsal, alternate viewer revisions and format experiments. [Q-39](experiments.md#would-jpeg-shrink-flyover) leaves image optimization open. The [first refresh](#what-happens-on-the-first-day) and [live queue transition](#how-should-pages-retry) remain operational checks at rollout.
