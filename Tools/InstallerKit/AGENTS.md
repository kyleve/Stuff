# Installer tooling

This directory owns registration checks, publication, build stamping and site generation.
See [README.md](README.md) for setup and contracts.
The [tooling rules](../AGENTS.md) and [repository rules](../../AGENTS.md) also apply.

Keep these modules private to the repository.
Use qualified imports under `Tools.InstallerKit` and run commands with `python3 -m` from the repository root.
The private [catalog](Catalog/pyproject.toml) uses relative imports internally. Keep its shared definitions
compatible with system Python 3.9 and free of checkout, signing, network and credential access.
The archive controller starts before mise. Its adapters import those definitions through
`Tools.InstallerKit.Catalog.src.installer_catalog`. Run the installed package in a separate
interpreter with `-I`. Never add the checkout to that interpreter's path.
Use `Tools.repository.repository_root` for checkout resources.
[Project validation](signing_project.py) owns the bundle ID requested for each target.
Compare the decoded profile with that request before regenerating. Then recheck the project against the validated IDs and profile UUIDs.
[Profile policy](signing_profiles.py) owns ad hoc eligibility and export options. Pass the plist path to Gym to preserve the UUIDs.
The trusted product’s `.installerkit/signing.json` selects schemes and targets. Derive bundle IDs from generated build settings.
Match the selected product and both records to one `main` SHA before refresh and a fresh SHA afterward. Enable only after both checks and refresh succeed.
PR setup must validate the open same-repository head and mergeability before refresh, enablement, and publication. Preserve concurrent label removal.
Carry each successful PR check into the next check so later removal of an observed label stops setup.
Own temporary PR checkouts through failure cleanup. Never remove an existing `installable` label to request another build.
Keep setup dry runs free of prompts, checkout/tool installation, signing, and GitHub mutations. Guard: `test_installer_setup.py`.
Read missing passwords through a hidden terminal prompt; refuse echoed input and never persist the password.
Keep maintenance local and archives read-only. Never load a selected PR's Fastfile or Gemfile.
Enable expired-certificate renewal for local maintenance only; disable it explicitly for archives.
CI signing uses an isolated runner with an empty profile directory and a dedicated read-only deploy key.
Use the controller’s exact Python pin for signing and preparation. Keep [cleanup](signing_state.py) on system Python without mise or Bundler.
Verify the job’s recovery record before cleanup. Remove each owned secret file even when other operations fail.
Validate the entire claimed profile directory before deleting profiles. Keep the record until recovery succeeds.
Never log raw `security` arguments or output. Keep the [ownership tests](Tests/test_signing_state.py) and
[`test_security_failure_never_reports_arguments_or_output`](Tests/test_installer_signing_command.py) with these checks.
Keep the [Fastlane gem](Fastlane/lib/stuff_signing.rb) independent of checkout helpers.
The [Fastfile](../../fastlane/Fastfile) supplies the controller separately from lane arguments.
Guards live in [Fastlane/test](Fastlane/test/) and [Tests](Tests/) for signing state, project and profiles.

## Publication

- Use the trusted controller’s [enrollment list](../../.installerkit/apps.json) and each listed product’s `.installerkit/app.json`. Settings alone cannot establish source availability.
  Derive the archive product from the matching trusted signing descriptor; pass the app ID through every CI handoff.
  Keep artifacts scoped by app. Queue all apps for a PR or main together so retirement can update every app under the same lock. Never infer the app from a PR title or IPA filename.
  Namespace release tags, manifest paths, catalog mutations, and channel pages by app ID.
  An app ID cannot change its bundle identifier. Preserve other apps and channels on writes.
- Run signed archives on the shared CircleCI macOS executor. Keep its config and control checkout on `main`.
  Require the signing context's project and config-source restrictions. Keep the CircleCI API token on the GitHub controller.
  Validate a successful pipeline, job, artifact path, and signed run identity before publication.
  Use the shared CircleCI transport to preserve HTTP errors for discovery retries.
  Guard the default transport through the command entry point in `test_circleci_distribution.py`.
- Keep repository write credentials out of archive jobs. Only same-repository PRs
  labeled `installable` may receive signed branch builds. Use a controller from `main`.
- Use `pull_request_target` so conflicts cannot suppress retirement. Require confirmed
  absence of merge conflicts before signing or publishing. Recheck the live SHA and label
  before publishing or retiring. Serialize mutations per app and channel.
  Manual PR dispatches must retain the label gate and share event-driven PR concurrency groups.
  Pass the planned source SHA through archive and publication. Recheck live PR state for freshness without replacing that SHA.
- Advertise updates only after GitHub publishes the verified IPA. Never overwrite a
  published asset. Accept temporary draft asset URLs only under the expected repository.
  Verify the same asset's identity, size, digest, and canonical URL after publication before returning its install URL.
  Deploy the catalog and exact-build manifests together.
  Retired channels must not publish install manifests. Retain their commit history.
- Deploy the site independently of archive enablement and signing configuration.
  Only treat a missing catalog and branch as first use after confirming read access to `main`.
  Keep the catalog and Git blob revision from one response together. Only the public feed goes into the site.
  Fail deployment on unreadable or invalid catalogs, including a missing catalog on an existing branch.
  Guards: `test_installer_update_feed.py` and `test_installer_update_site.py`.
- Publish preparing status before archiving and failed status after unsuccessful archive/publication jobs. Keep status scoped to the run and attempt; stale status must not replace newer progress or an equal/newer published release. Status alone never enables installs. Preserve the previous successful build, and clear progress on retirement.
- Validate the full retained history before producing the separate web and installation files.
  Keep authenticated reads in [the catalog client](github_catalog.py). Build offline from its private snapshot or a local catalog.
  Use a fresh locked installation per batch with no wheel cache.
  Never pass the fetch token to tool setup, the producer or Astro. Guard both outputs in
  `test_installer_site_data.py`, `test_installer_update_site.py` and `test_installer_files.py`.
  Check the combined handoff in [the Pages tests](../Pages/Tests/test_stage.py).
- Show only main installs on the homepage. Put PR builds under their app's page.
  Load site artwork from registered paths in the trusted checkout and publish it with the site.
  Read build details from the signed IPA; keep missing historical details explicit.
  Record optional PR titles from live GitHub metadata at feed publication, never from build receipts. Keep historical titles unchanged.
  Guards: `test_installer_distribution.py`, `test_installer_update_feed.py`,
  `test_installer_update_site.py`, and `test_github_releases.py`.

## Validation

Controller tests live under `Tools/InstallerKit/Tests` and run through the retained suite.
Run `python3 -B -m Tools.InstallerKit.fastlane_tests` for the lanes, unpacked gem, imports and checkout. [Import lint](Fastlane/imports.rb) must run without the bundle.
Keep Minitest outside Bundler. Use synthetic credentials, actions and exports.
Run `python3 -B -m Tools.InstallerKit.catalog_project test` for the installed package's `Catalog/tests`.
Use fake services and temporary files for publication tests.
