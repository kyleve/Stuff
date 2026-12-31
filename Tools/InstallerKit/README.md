# Shared iOS installer

All registered iOS apps use one GitHub Pages site and one `updates.json` catalog.
GitHub Releases stores the signed IPAs. InstallerKit supplies the in-app update engine.
InstallerKitUI supplies the reusable native update page.
Each app selects its signing configuration, audience gate, branding, and Settings navigation.
The shared `./signing` command owns Match maintenance and Fastlane archives.
Local maintenance renews expired certificates and regenerates profiles. Archives only download existing assets.
The [enrollment list](../../.installerkit/apps.json) names product directories under `Apple/Apps`. Each product owns its settings in `.installerkit/`.
The controller reads the [signing settings](../../Apple/Apps/Where/.installerkit/signing.json) from its own checkout and derives bundle identifiers from the selected source’s generated Xcode settings.
Where Dev sets `icloud_environment` to `Development` in that signing registration.
Ad hoc distribution can otherwise select Production even when building the Debug scheme.
The archive command supplies `iCloudContainerEnvironment` to Xcode at export.
Before CircleCI stages the IPA for upload, it checks the host executable’s signed iCloud environment.
A provisioning profile can authorize both databases, so inspecting the profile alone would miss a wrong export.
Apps without this setting keep Xcode’s default export behavior.
See [Where setup](../../Apple/Apps/Where/DISTRIBUTION.md#one-time-setup) for the shared signing repository and Apple account checklist.

The [app library](https://kyleve.github.io/Stuff/apps/) at `/apps/` shows only the latest successful `main` build for each app.
`/apps/<app-id>/` lists that app's PR builds.
`/apps/<app-id>/<channel>/` shows a build's install action and incoming commits.
Apps appear when their first build starts reporting progress or publishes a release.
App cards show their icon, version, download size, and publication date.
Build pages add the minimum iOS version, source commit, workflow run, bundle ID, and release notes.

The same Pages deployment includes [Station Type](../../Web/SubwayMosaic/README.md) under `/subway-tile/` and [Flyover atlases](../../Apple/Shared/Flyover/README.md#daily-web-publication) under `/flyover/`.
All paths are relative to the feed's directory. The update catalog and manifests stay at `updates.json` and `manifests/` so installed builds keep their existing update URLs.
The publishers share `Tools/circleci_pipeline.py` for pipeline polling and artifact selection.
InstallerKit retains its signed-IPA validation and publication policy. Flyover uses a separate unsigned capture workflow.

## CI cleanup failures

The [CircleCI archive job](../../.circleci/continue.yml) uses a fresh Mac for one app. The controller checks that the [setup workflow](../../.circleci/config.yml) and archive both succeeded in the requested pipeline. Its [signing helper](../../.github/installer-signing.sh) prepares the keychain with the controller’s pinned Python. Cleanup runs once after archive validation, including on ordinary failures. It uses system Python even if mise or Bundler is broken. Cancellation or a timeout can prevent this step from running.

[Cleanup](signing_state.py) checks the job’s private record before touching anything. A missing or invalid record in an existing signing directory stops cleanup. If only the profile directory changed, cleanup leaves profiles alone and continues with the other operations. It removes each safe secret file, restores the original search list and deletes the temporary keychain independently.

A cleanup error fails the job. The diagnostic names `$INSTALLER_SIGNING_DIR`. For example, a failed keychain deletion can leave the keychain and record there without the repository key or password files. The keychain can still contain signing credentials. Never upload these files or reuse this Mac for another job.

A retry of `bash .github/installer-signing.sh cleanup` can finish only on the **same** Mac with the original checkout and environment paths. It needs no secret variables. Rerunning a CircleCI job starts on a fresh Mac and cannot clean up its predecessor.

## Add an app

After the shared Apple account and CI setup, each app has five setup phases.
The in-app update page is optional and can be added separately.

1. **Register the app.** Check that the distribution team has an explicit Apple App ID for the host and each extension.
   Match each identifier to its target's bundle identifier in `Apps/Project.swift`.
   Check the capabilities and required App Group or iCloud container associations against the target's entitlements.
   Xcode automatic signing can create these registrations. Reuse matching registrations; do not create duplicates.
   If an identifier or capability is missing, configure it in Xcode or [Apple Developer](https://developer.apple.com/help/account/identifiers/register-an-app-id/).
   A local install alone does not prove that every explicit identifier exists; development signing can use a wildcard App ID.

   This example adds a fictional fourth app called Orchard. Append `"Orchard"` to [`.installerkit/apps.json`](../../.installerkit/apps.json).
   Each name is a single directory under `Apple/Apps` using letters, digits, underscores or hyphens. Match the directory’s capitalization exactly. Names must be unique ignoring case. An unlisted directory has no effect.
   Add two regular files under `Apple/Apps/Orchard/.installerkit/`. Keep the settings and artwork paths free of symlinks.

   - [`app.json`](../../Apple/Apps/MrReview/.installerkit/app.json) holds the stable lowercase installer ID (for example `orchard`), display name and unique bundle identifier. Keep the ID stable through directory renames so installed apps and release URLs continue to work.
     Declare the IPA path, signed extension names and required Info.plist values. The verifier derives each extension path from the app path and always verifies the app signature.
   - [`signing.json`](../../Apple/Apps/MrReview/.installerkit/signing.json) supplies the scheme, configuration, product, targets and profile override keys. The product must match the IPA bundle name. Set `required_settings` to the strings every target must supply or use `{}`.
     If the app needs a specific iCloud database, set `icloud_environment` to `Development` or `Production`.

   Two fields in `app.json` use different path roots.

   | Field | Orchard example | Meaning |
   | --- | --- | --- |
   | `site.icon` | `.installerkit/Artwork/Pear.png` | A PNG inside the product, relative to `Apple/Apps/Orchard`. Supply `site.subtitle` with it and optionally add `site.darkIcon`. Omit the icons for a monogram. [Where](../../Apple/Apps/Where/.installerkit/app.json) reuses its primary app icons. |
   | `sourceDirectory` | `Apple/Apps/Orchard/App` | A directory relative to the repository. Specify this for optional source. Settings create `Apple/Apps/Orchard` even when source is missing. Only an absent component means skip. Links, traversal and files fail the check. |

   Keep optional source separate from settings and declared artwork. An icon under `App/Artwork` would create `App/` even before any source arrived. Put early artwork in `.installerkit/Artwork` or choose a narrower marker such as `"sourceDirectory": "Apple/Apps/Orchard/App/Sources"`.
   Omit `sourceDirectory` for a required app like Where. [Throw](../../Apple/Apps/Throw/.installerkit/app.json) still uses `Throw` at the repository root. The controller skips automatic archives when optional source is absent. PR retirement still covers all retained apps, even after removal from the list.

2. **Integrate the app target.** Add ad hoc profile overrides for each signed target in `Apps/Project.swift`.
   Call `bash "$STUFF_ROOT/Tools/InstallerKit/stamp-installer-info.sh"` in a post-build phase before signing.
   Disable dependency analysis and user-script sandboxing for that phase.
   Configure these build settings:

   | Build setting | Source |
   | --- | --- |
   | `INSTALLER_APP_ID` | Registered app ID |
   | `INSTALLER_REPOSITORY_URL` | `https://github.com/$GITHUB_REPOSITORY` |
   | `INSTALLER_CHANNEL` | Controller output: `main` or `pr-<number>` |
   | `INSTALLER_RUN` | `GITHUB_RUN_ID` |
   | `INSTALLER_ATTEMPT` | Archive job's `GITHUB_RUN_ATTEMPT` |
   | `INSTALLER_FEED_URL` | Shared catalog URL |

   Set Development defaults for app ID, repository URL, and feed URL, with `INSTALLER_CHANNEL = local`.
   The CI archive command overrides those defaults with publication metadata.
   Local builds need no run or attempt. They can browse remote builds without automatic update badges.
   Keep local binaries out of the public catalog. Return to Local through Xcode or the app's Mac installer.
   The stamp reads the commit and clean status from Git. Missing values become `unknown`.
   `InstalledBuild` also reads the actual `CFBundleIdentifier` from the signed bundle.
3. **Merge the configuration.** Merge the enrollment entry, both records and any declared artwork into `main` before setup.
   The app source can remain on its PR branch if the registration declares `sourceDirectory`.
   The source selected for signing must contain the target integration from phase 2.
4. **Prepare signing and enable distribution.** Run `./signing setup --app <id>` as described below.
   This refreshes signing profiles, then sets the app's GitHub enable variable.
5. **Publish and verify.** Add `installable` to a same-repository PR, or run **App Dev Distribution** for `main`.
   Setup with `--pr <number>` also requests PR publication.
   The label publishes every enabled app present on that branch.
   Verify each app's install page, signed identity, and installation on a registered physical device.

No app-specific workflow or CircleCI job is required.
The shared workflow derives the IPA filename from the trusted signing descriptor.
It validates the signed app identity before uploading a transport artifact named `app.ipa`.
Each app has a separate GitHub artifact. All apps for one PR or main share a workflow queue.

### Automated signing setup

All four `./signing` commands and [Where’s archive wrapper](../../Apple/Apps/Where/archive) require the controller’s [pinned Python](../../.mise.toml), including help and dry runs.
Install mise and run `mise install python` in the trusted checkout. Help needs no Fastlane installation.

Use the shared [Apple account and signing setup](../../Apple/Apps/Where/DISTRIBUTION.md#one-time-setup) first.
Complete phase 1 for each new app, even when the team already distributes other apps.
`./signing setup` creates or refreshes certificates and profiles through Match. It does not create Apple App IDs or configure capabilities.
Match fails if a required bundle identifier does not exist on the selected team.
Check that the team has registered each test device before profile creation.
Xcode can [register connected devices automatically](https://developer.apple.com/help/account/devices/register-a-single-device/).
Alternatively, use `./signing register-device --app <id> --name <name> --udid <udid>` after the App IDs exist.
Authenticate `gh` with repository-variable write access. PR setup also needs label and Actions write access.
Prepare the controller checkout with `./setup` and set its team with `./xcode --team-id TEAM --no-open`.
The deployed controller on main and selected source must agree on the launcher. A PR that has switched to `xcode` must wait for main to switch. Afterward update any PR that still has only `ide` before signing. The two unsigned CI checks inspect an existing workspace and cannot detect this mismatch.
`./signing setup` reads the Team API-key JSON from `INSTALLER_API_KEY_PATH`, or defaults to `~/.config/stuff/signing/app-store-connect.json`.
If `MATCH_PASSWORD` is absent, `./signing setup` prompts for the existing signing repository password in a terminal without echo.
For noninteractive use, supply `MATCH_PASSWORD` through your existing credential setup. The signing command does not store the password.
The shared CircleCI context retains the name `where-distribution-signing`.
Keep its project and config-source restrictions. Another app on the same team needs no new context or account credentials.

For a PR build of Mr Review, set `PR_NUMBER` to the open PR that contains the app.
Preview setup before enabling distribution.

```bash
./signing setup --app mrreview --pr "$PR_NUMBER" --dry-run
./signing setup --app mrreview --pr "$PR_NUMBER"
```

After publication, find the build under `/apps/mrreview/` on the install site.
The installer delivers the iOS app. Pairing still requires access to the matching service on the Mac.
Publication and signing preflight require `Apple/Apps/MrReview/App/`. A commit with only the API, portable code or Mac service skips the app archive even when distribution is enabled.

PR setup requires an open, conflict-free PR from the controller's repository.
It checks the registered source directory, prepares a temporary checkout at the exact head, and installs its pinned tools.
This executes the selected PR's tool configuration and build scripts locally.
The command removes the temporary checkout on success or failure. Your existing checkouts remain unchanged.
After signing and enablement succeed, it adds `installable` or requests another build when that label already exists.
It never removes the label. Publication includes every enabled app present on the PR, not only the selected app.
The command requests publication and returns. Check **App Dev Distribution** and **App Install Site** before installing.
The PR dispatch input must exist on `main` before this command can rebuild an already labeled PR.

For an existing source checkout, use:

```bash
./signing setup --app throw --source /path/to/Throw-checkout --dry-run
./signing setup --app throw --source /path/to/Throw-checkout
```

Omit both `--source` and `--pr` to use the current controller checkout.
Without `--pr`, setup prepares profiles and enables distribution; it does not request publication.
Do not combine `--source` and `--pr`.
Before refreshing profiles, setup checks the enrollment list and every `app.json` at one exact `main` commit. It reads only the selected product’s `signing.json`. With three products that is five files.
The selected directory and both complete records must match the controller. Formatting and object key order may differ. A missing registration or duplicate owner stops setup.
It uses the same [launcher](signing_lane.py) as `./signing refresh` and waits for the controller’s locked Fastlane lane.
After refresh it repeats the comparison at a freshly resolved `main` commit before setting `<APP_ID>_DISTRIBUTION_ENABLED=true`.
A change to the selected local entries during tool installation stops refresh. A change during refresh stops enablement.
An unrelated valid app change can proceed. These comparisons cannot lock the checkout or GitHub between operations.

If an observed `installable` label disappears, setup stops. It leaves an already enabled app enabled.
If a write was sent but its response was lost, check the variable, PR and Actions before retrying.
The [command](signing_command.py) resolves `--source` and `--output` from the caller’s directory. The controller owns the bundle and the signing checks.
The variable uses uppercase app IDs with hyphens replaced by underscores.
Mr Review uses `MRREVIEW_DISTRIBUTION_ENABLED`, Throw uses `THROW_DISTRIBUTION_ENABLED` and Where uses `WHERE_DISTRIBUTION_ENABLED`.

A failed refresh or changed registration leaves the enable variable unchanged.
PR setup also checks the head, state, label, and mergeability again before refresh, enablement, and publication.
If these checks fail, setup stops and reports the completed steps.
The dry run checks registration and PR eligibility, then prints the plan.
It does not prompt for credentials, create a checkout, install tools, change signing assets, or modify GitHub state.
It does not validate Apple credentials, build integration, or device installation.
Setup does not merge code, register devices, or install apps.
Use `./signing register-device` to add devices and `./signing refresh` for profile maintenance without changing enablement.
After adding a device, refresh the profiles and publish a new build to include it.
Existing IPAs retain their embedded profiles and device lists.

### Optional in-app updates

Link [InstallerKit](../../Apple/Shared/InstallerKit/README.md) and implement `UpdatePreferencesStoring` with device-local storage.
Construct one `UpdateService` and `UpdateModel` at the composition root.
Gate permitted audiences, tests, demo mode, and foreground requests in the host.
Bind the Settings badge to `needsAttention`.
Link [InstallerKitUI](../../Apple/Shared/InstallerKitUI/README.md) and present `AppUpdatesView(model:branding:)` in the app's navigation stack.
Supply an `AppUpdateBranding` with the localized name, subtitle, and an optional icon from the app's asset bundle.
Custom presentations can render `state` and use the validated `installURL` directly.

**App Dev Distribution** uses the shared `installer-distribution.yml` entry point.
One read-only job on trusted `main` checks eligibility and the available source directories before calling `installer-distribute-app.yml` on `main` for each selected app.
Missing optional source directories skip that app. An invalid source or failed lookup fails planning for that app, while the other verified builds proceed.
An ordinary PR without a channel stops there. When a PR closes or loses its label, one job deactivates all of its active channels and clears pending or failed status, including for disabled apps. It retains the release histories and requests one Pages deployment. Rerun that job to retry a missed dispatch.
Each current push to main requests a fresh archive for every enabled app present at that commit, including after documentation and web changes.
A superseded commit still fails the freshness check before publication.
Manual dispatches and labeled PRs keep their normal behavior. Pages publishes the website independently.

The CircleCI API token stays on the GitHub controller. Signing secrets stay in the restricted CircleCI context.
The installer uses the shared CircleCI transport, which preserves HTTP errors for discovery retries.
Pipeline and workflow discovery retry HTTP 404 responses within the polling deadline.
The selected source supplies project and build code. The [Fastfile](../../fastlane/Fastfile)
on the controller loads `stuff_signing` from its frozen [path dependency](../../Gemfile).
It passes its own checkout root separately from lane arguments.
The [gem](Fastlane/lib/stuff_signing.rb) exposes `refresh`, `register_device` and `archive`.
All three call Python from the controller. Only the source’s project generation and Xcode
queries run in the selected checkout. A new app needs registrations and project settings
without a new lane.

[Where's setup guide](../../Apple/Apps/Where/DISTRIBUTION.md) lists its signing secrets and device checks.
New apps reuse publication and update logic. They do not need another site or a copy of the Swift engine.

## Website development

[The Astro project](../../Web/InstallerKit/README.md) contains the Astro templates and local preview commands.
From the root, run `mise install` and `mise exec -- npm ci`. The site needs the pinned Python, uv and Node. The archive eligibility check starts before mise and imports the shared definitions from the trusted checkout with system Python 3.9 or later.

[The launcher](installer_site_data.py) gives [the installed producer](Catalog/src/installer_catalog/__main__.py) local catalogs, a repository and feed URL, public registration fields and a root for artwork. Install the tools before building. The [local build command](../../Web/InstallerKit/README.md#production-build) takes a catalog file and needs no credentials.

A batch uses one temporary, offline, non-editable installation. Disable the wheel cache even in a fresh environment because a source-only edit can otherwise reuse a stale local build. The producer validates every retained release before writing either output.

- **Installation** contains the public feed and exact manifests for each release of each active channel. Retired builds remain in the feed.
- **Website** contains private `site.json` and only the referenced PNGs under `public/assets/`. Astro gets the latest visible builds and progress links. It never needs an IPA, a signing descriptor or the feed token.

[InstallerKit](installer_files.py) checks the rendered links, manifest inventory and path ownership within the installer. [Pages](../Pages/assembly.py) owns the combined site and its `.nojekyll` marker. Local previews, website tests and WebKit snapshots share [example catalogs](Examples/installer_update_fixtures.py). Previews and snapshots render the production templates. The [offline adapter](Examples/installer_update_site_snapshots.py) needs only rendered pages, CSS and artwork.
WebKit retains every page state at phone baseline. Index, app, and channel layouts
cover both appearances and tablet; selected status pages add dark or tablet checks.

## Shared hosting

Select **GitHub Actions** as the Pages source. Allow `push` and `workflow_dispatch` for
[installer-pages.yml](../../.github/workflows/installer-pages.yml) in the repository's Actions event policy.
The repository must be public for credential-free IPA downloads.

**App Install Site** runs on pushes to `main` and manual dispatches on `main`.
It requires Pages configuration but no signing credentials or app distribution enable variable.
Before the publication branch exists, it deploys `{"schemaVersion":3,"apps":[]}` and the site's existing empty state.
Apps can fetch a valid catalog before any signed build is available.
After Pages configuration, run **App Install Site** manually on `main` to publish the initial catalog.

The default feed is `https://<owner>.github.io/<repository>/updates.json`.
Set the repository variable `INSTALLER_FEED_URL` before archiving when using a custom domain.
Every app workflow and local Development target must use that same URL.
Update the target's default feed setting when selecting a custom domain.
The signed URL fixes an installed build's update location.

[The catalog writer](catalog_writer.py) requests **App Install Site** on `main`.
The first catalog save creates the `installer-update-feed` branch. It can record a preparing build before any IPA is available.

[App Install Site](../../.github/workflows/installer-pages.yml) uses one queue. Each build checks out current `main` after waiting. Only the two fetches and the final catalog read receive `GH_TOKEN` in the build job.

1. [Fetch the catalog](github_catalog.py) with `contents: read`. The [private snapshot](catalog_snapshot.py) keeps the repository, catalog and Git blob revision from the same response. [Fetch captures](../Flyover/flyover_pages.py) for every registered Flyover app.
2. [Build offline](../Pages/stage.py) from those inputs. InstallerKit builds the app library, feed and manifests together. [Station Type](../SubwayMosaic/site.py) uses its own public URL. Each selected viewer uses the checked-out revision and its app’s latest successful capture.
3. [Assemble the site](../Pages/assembly.py) under a private work directory. Check the exact files, routes, local links and combined size. Only the complete `site/` directory goes into the artifact. The accepted catalog source and full capture selection go to later steps as workflow outputs.
4. Immediately before upload, read the catalog again. Require both the accepted source and the decoded public feed to match. Reformatting the feed can change its bytes, so its hash cannot identify the source. After a confirmed deployment, [retention](../Flyover/flyover_retention.py) protects the deployed captures as well as the newest ones and the last week.

For first use both reads must confirm a missing file and branch and successful access to `main`. A missing file on an existing branch, denied access, corrupt input or changed catalog stops the refresh. The previous deployment stays live. A change after the final read needs the next refresh. If dispatch failed or an old workflow tried to run a retired command, [request a fresh run on main](#retry-a-pages-deployment).

## Publication contract

### Verifying an archive

[The archive request](archive_request.py) resolves the trusted signing product before a trigger or checkout.
[Staging](circleci_archive.py) and [download](circleci_distribution.py) pass that product’s registration and the expected run to [the IPA reader](ipa/__init__.py).
Import `open_for_run` from `Tools.InstallerKit.ipa`. Entering its `with` block checks the app, source, repository, channel, run, archive attempt and feed URL.
Inside the block, `check_product()` checks the bundle ID, clean source, registered settings and nonempty signing resources for the host and each declared extension. Both commands require both checks before exposing `app.ipa`.

The presence of a profile and signing resources cannot establish the signed entitlements.
On the Mac, [the signing worker](signing_profiles.py) separately inspects the host executable when the product requires an iCloud environment.
Keep app-specific expectations for existing stamps in [`requiredInfo`](../../Apple/Apps/Where/.installerkit/app.json).

### What can be published?

[The publisher](publication.py) opens the IPA once and retains the bytes until publication finishes. The file must be nonempty and smaller than 2 GiB. It rejects a change in length during the read. It checks the seven run fields before reading the catalog. Only a strictly newer build of that app and channel allows a skip before the product and version checks. An equal build may need recovery.

The checked build rechecks [live permission](distribution_checks.py) before sending those same bytes to [the release client](github_releases.py). A new tag targets trusted main. If main advances between approval and the tag lookup, a main build skips. For a PR, the IPA, release body and receipt identify the selected PR head even though the tag points to main.

The client hashes and uploads the retained bytes. Replacing the file during a network call cannot substitute another build. This costs one IPA in memory during the checks, even when the publisher skips. Each job checks the file it receives. The transfer still relies on CircleCI and the controller. The signer supplies no independent digest.

### Recovering a release

[The per-app workflow](../../.github/workflows/installer-distribute-app.yml) passes the original **archive attempt** to `finish`. Tags have the form `installer-<app-id>-<channel>-<run>-<attempt>`. If only publication retries on workflow attempt 2, a Where archive for PR 42 from run 12, attempt 1 still uses `installer-where-pr-42-12-1` and `manifests/where/pr-42/12-1.plist`. The app’s bundle version comes from the IPA.

If GitHub saved a change but the reply was lost, retry publication with the original IPA. [The client](github_releases.py) checks the tag, release body including its digest, and prerelease flag. A verified asset is a single complete `app.ipa` with the expected size, SHA-256 digest and URL.

| What GitHub already saved | What the retry writes to the release |
| --- | --- |
| Matching draft without an asset | Upload the IPA and publish the draft |
| Matching draft with a verified asset | Publish the draft |
| Matching published release with a verified asset | Nothing. Recheck the asset and return its URL. |

Only a draft can have a temporary `untagged-…` download URL in the same repository. On publication, verify the release identity again, fetch the asset list and require the same asset ID and canonical tag URL. A new job has no earlier asset ID and must verify the published release and file again.

On an ambiguous listing, mismatched build or incomplete upload, stop and inspect the release. Never replace an asset. If the original IPA is unavailable, request a new eligible archive. [The offline handoff tests](Tests/test_distribution_boundaries.py) exercise each retry in a fresh interpreter and pass the unchanged receipt to the writer.

### From a signed build to an install offer

1. After verifying the published release and its asset, [`installer_distribution finish --app … --receipt …`](installer_distribution.py) writes the app, channel, selected source, run, archive attempt, bundle version, build details and URLs to a temporary file.
2. [The feed command](installer_update_feed.py) reads that file with `--receipt`. [The writer](catalog_writer.py) loads the current catalog and [rechecks the source](distribution_checks.py). For a PR the same [approved observation](distribution_policy.py) supplies the title. Losing the label after upload can therefore leave a binary on GitHub without an install offer.
3. [The catalog manager](catalog_manager.py) selects the last accepted release of this app on this channel, even after a failed replacement or retirement. [Git history](git_history.py) compares that release’s source with the new source. A failed 101 leaves 100 as the comparison base for 102. If 101 succeeded, 102 starts from 101.
4. The manager calculates the next catalog in memory. [GitHub storage](github_catalog.py) saves a change against the revision read in step 2. A 409 or 422 on that write restarts from the latest catalog, including fresh approval, title and history. Losing a race to create the branch also restarts the attempt. The writer tries at most five times. The approval and save are separate requests.

Progress, superseded cleanup and retirement use the same writer. `installer_distribution retire` covers every app on the PR, including removed registrations. A retirement receipt from an in-flight per-app workflow affects only the named app. Neither path uploads a binary.

A failed Pages request leaves a successful save intact. A retry can request the site again without rewriting the catalog. For example, reporting failure for an already published run preserves that release and retries the request. An ineligible release stops without either operation.

### Retry a Pages deployment

Run **App Install Site → Run workflow** on `main`. The workflow rebuilds the full site from the current catalog, editor, viewer and published [Flyover captures](../../Apple/Shared/Flyover/README.md#daily-web-publication).
It requires no signing or recording. A deploy-only or cleanup-only retry cannot reuse an earlier attempt’s artifact. That artifact could restore an install link retired by a newer build.

If a deploy job was interrupted, check its Actions log and Pages before dispatching again.
A version can refer to multiple attempts at the same commit. In `resolved_deploy_jobs`, supply the numeric **deploy job ID** from the Actions job URL only after confirming the submission finished.
If you verified that the job failed before sending a request, use `unsent-<job ID>` instead. A missing Pages record alone cannot prove that.
Separate multiple confirmed entries with commas. Leave the field empty for an ordinary build. If the outcome remains unknown or pending, wait and investigate. The [guard](../CI/pages_deployment.py) checks earlier jobs too.

A failed build leaves the previous deployment live. If cleanup failed after deployment, the new site stays live. Start a fresh workflow to retry cleanup with a newly confirmed deployment.

### Signing and eligibility

Signing reads target settings from `Apps/Stuff.xcodeproj` and archives through
`StuffApps.xcworkspace` in the selected source checkout. The root
`Stuff.xcodeproj` contains the Swift package. Merge `main` into branches that
predate the workspace split before requesting an installable build.

Every full macOS CI run generates the installer source project. On PRs this
uses the exact head commit that an installable build would archive. CI checks
the project, workspace, scheme and non-secret signing settings twice, once
with the deployed controller from `main` and once with the proposed controller.
Each checkout runs its own check against the same generated workspace.
Run `/usr/bin/python3 -B -S -m Tools.InstallerKit.signing_project check --source "$SOURCE"`
from the controller with the absolute path to that workspace’s checkout.
The [project check](signing_project.py) prints bundle IDs by app and target.
It requires every registered setting on each target. Keep team, bundle ID,
profile specifier and signing style out of `required_settings`.
Only an absent optional app is skipped. Neither check needs Fastlane or signing credentials.

Explicit signing always requires the selected app. The controller runs `resolve` before
Match or device registration. It clears inherited profile overrides and returns the bundle ID
of each target. If Xcode still reports a profile specifier, remove the fixed setting or
the named profile override in the source checkout’s `.mise.local.toml` and retry. For an archive, the lane passes those same IDs and the matching profile paths
to `prepare` on standard input. The controller decodes profiles in memory, rejects a different
bundle or team before regeneration and checks the resulting manual signing settings.
Gym receives a temporary export plist path so Match cannot replace the checked UUIDs with
profile names. A failed export keeps build diagnostics in the requested output directory.
Choose a new output directory to retry. After interrupted generation, clear any profile overrides
and run `./xcode --no-open` in the source checkout to restore normal signing.
For missing or expired profiles, run `./signing refresh --app APP --source DIR` locally
from the controller. Use a checkout of the failed build’s source revision for `DIR`.

The `installable` label opts a same-repository PR into builds for every enabled app present at its head commit.
It authorizes signing that branch's code, including later commits. Fork PRs are excluded.
The controller runs from `main` through `pull_request_target`, including when a PR has merge conflicts.
CircleCI archives the selected commit, while GitHub publishes the returned IPA.
The handoff verifies the successful pipeline, job, artifact path, and signed build identity.
If `main` advances before checkout, CircleCI emits a superseded marker and stops before signing.
GitHub confirms the new head, skips the IPA upload and publication, and clears preparing status for the same commit, run, and current or earlier attempt.
A retry can redeploy the cleared catalog if the previous attempt saved it but failed to dispatch Pages. A replacement build keeps its own progress.
A missing IPA without that marker, an ineligible PR archive, or a failed build still fails the archive job.
The label trusts branch build code with the signing identity. A temporary keychain does not isolate secrets from that code.
Conflicts fail the installable build before signing. Removing the label or closing the PR still retires its channels.

To rebuild an already labeled PR, run:

```bash
gh workflow run installer-distribution.yml --ref main -f pull_request=295
```

Manual PR requests use the live head and retain the same eligibility checks and per-PR queue as event-driven runs.
Planning selects the source commit once. Publication validates the IPA against that commit.
If the PR advances or loses eligibility, publication skips the build.
Leave `pull_request` empty to publish `main`.

Serialize each app's channel mutations. Recheck the live head, label, state, and mergeability before publication.
A failed build preserves the previous successful build. Retirement removes install manifests but retains history.
Historical GitHub assets remain available. Retirement cannot revoke an installed IPA or cached manifest.

Before archiving, the controller records optional channel `buildStatus` metadata and requests a Pages deployment.
It contains `state` (`preparing` or `failed`), the run/attempt `id`, and the source `sha`.
Status writes recheck the live head and PR eligibility. They cannot grant installability or replace a newer attempt's status.
The previous published release remains installable while a replacement builds or fails.
Successful publication clears matching or older progress. Retirement clears progress and disables installs.
An inactive channel without releases or progress shows **No build yet**, rather than claiming a build was retired.
Status pages link to the exact workflow attempt. Refresh after its Pages deployment to see the new state.
If the status job or Pages deployment cannot finish, the previously deployed page remains visible.
Existing native clients ignore this optional metadata and continue to use `active` and retained releases.

### Retained releases

The catalog uses schema 3: `apps[]` contains `id`, `name`, `bundleIdentifier`, and `channels[]`.
Manifest paths are `manifests/<app-id>/<channel>/<run>-<attempt>.plist`.
App IDs and bundle identifiers must be unique. An existing app ID cannot change its bundle identifier.
Retirement fallback stays within that app. Releases are ordered by run and attempt.
Each channel retains 100 releases. Missing or rewritten ancestry produces explicit incomplete-history states.

New releases include `buildDetails`: marketing `version`, `minimumOSVersion`, and IPA `sizeBytes`.
The publisher reads the versions from the signed Info.plist and measures the exported IPA before upload.
Older releases can omit this block. Display code must keep missing details explicit.
New PR releases also record `pullRequestTitle` from live GitHub metadata when the feed is published.
Title edits appear with the next publication. Historical releases keep their recorded titles; older releases can omit them.
The native Other Builds list uses this text without changing the channel's identity or install destination.

Schema 3 replaces the unreleased Where-only catalog. No schema 2 deployment or installed-client migration is supported.
Enable distribution after the controller registration is on `main` and the selected app source includes signing overrides and the installer stamp.

## Validation

Run `Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --group InstallerKit` for archive planning, publication, transport, project and profile checks, signing state and site checks.
Run `mise exec -- ruby Tools/InstallerKit/Fastlane/imports.rb` for [Ruby scope and import rules](../README.md#ruby-imports). It uses the pinned Ruby and Prism alone.
After [installing the locked bundle](../README.md#testing), run `python3 -B -m Tools.InstallerKit.fastlane_tests` separately. Add `--list` to see each case with its source file. The [runner](fastlane_tests.py) discovers `*_test.rb` under [Fastlane/test](Fastlane/test/) and requires the lane, package, checkout and import suites. Each file needs at least one completed case. [Runner tests](Fastlane/test/runner_test.rb) cover duplicates, skips and early exits. Use `require 'stuff_signing'` in new tests to exercise the public gem.
[Import tests](Fastlane/test/imports_test.rb) exercise the checkout boundary. [Checkout tests](Fastlane/test/checkout_test.rb) verify controller lookup through worktrees and symlinks.
The [lane tests](Fastlane/test/signing_workflow_test.rb) use the real Fastfile and Gym option checks with fake actions and projects.
The [package test](Fastlane/test/package_test.rb) loads the unpacked gem outside the checkout. A path install alone can still load a file missing from the package.
Run `python3 -B -m Tools.InstallerKit.catalog_project test` for the [private Python project](Catalog/pyproject.toml).
After `mise install` it builds an offline, non-editable installation in a fresh temporary environment and runs the package tests from outside the checkout. The root `uv.lock` pins the workspace. Run `mise exec -- uv lock` after changing package requirements.
Run `./test InstallerKitTests InstallerKitUITests` for the Swift engine and native styling.
Run `./test InstallerKitUISnapshotTests ToolsSnapshotTests --review` for native and site images.
The retained suite builds a public feed from [fixed releases](Tests/Support/release_catalogs.py) without app registrations or artwork and compares it with the [reviewed Swift fixture](../../Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json) byte for byte. The Swift tests load that file directly. Review any change with both readers and keep setup and test runs from regenerating it.
The [registration tests](Tests/test_installer_apps.py) check each enrolled app’s declared images even before its first release. Unsigned project checks validate its signing settings even before optional source arrives.
The fictional Lantern Dev and Example Dev share a PR number. Retiring Lantern’s build leaves Example’s link working. Previews and WebKit exercise [Lantern’s light and dark icons](Examples/Artwork), Example’s monogram, main-only browsing, empty states, long names and older builds without display metadata. Node reads the same scenarios without registrations or artwork.
Real signing, installation and update confirmation require a registered device.
