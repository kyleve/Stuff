# Installer tooling

This directory owns shared app registration, publication, build stamping, and site generation.
See [README.md](README.md) for setup and contracts.
The [tooling rules](../AGENTS.md) and [repository rules](../../AGENTS.md) also apply.

Keep these modules private to the repository.
Use qualified imports under `Tools.InstallerKit.Sources` and run commands with `python3 -m` from the repository root.
Use `Tools.repository.repository_root` for checkout resources.
Shared signing policy lives in `signing_profiles.py`; `signing_workflow.rb` orchestrates Match and Gym.
`.github/installer-apps.json` in the trusted checkout selects schemes and signed targets.
Read the normalized policy from `installer_apps.py`. Derive bundle IDs from generated build settings and verify the host against the registration.
Setup must match the full app registration on `main` before and after profile refresh. Enable distribution only after both checks and refresh succeed.
PR setup must validate the open same-repository head and mergeability before refresh, enablement, and publication. Preserve concurrent label removal.
Carry each successful PR check into the next check so later removal of an observed label stops setup.
Own temporary PR checkouts through failure cleanup. Preserve broad and scoped grants throughout setup. Add only the requested app’s label when uncovered.
Keep setup dry runs free of prompts, checkout/tool installation, signing, and GitHub mutations. Guard: `test_installer_setup.py`.
Read missing passwords through a hidden terminal prompt; refuse echoed input and never persist the password.
Keep maintenance local and archives read-only. Never load a selected PR's Fastfile or Gemfile.
Enable expired-certificate renewal for local maintenance only; disable it explicitly for archives.
CI signing uses an isolated runner with an empty profile directory and a dedicated read-only deploy key.
Never include raw `security` output or arguments in failure messages. Guard: `SigningStateTest.test_security_failure_never_reports_arguments_or_output`.
Keep temporary keychain/profile ownership in `signing_state.rb`, including partial-failure cleanup.
Guards: `signing_workflow_test.rb`, `signing_state_test.rb`, and `test_signing_profiles.py` under `Tools/InstallerKit/Tests`.

## Publication

- Load app identities from the trusted controller's `.github/installer-apps.json`.
  Derive the archive product from the signed host and pass the app ID through every CI handoff.
  Keep artifacts scoped by app. Queue all apps for a PR or main together so retirement can update every app under the same lock. Never infer the app from a PR title or IPA filename.
  Namespace release tags, manifest paths, catalog mutations, and channel pages by app ID.
  An app ID cannot change its bundle identifier. Preserve other apps and channels on writes.
- Run signed archives on the shared CircleCI macOS executor. Keep its config and control checkout on `main`.
  Require the signing context's project and config-source restrictions. Keep the CircleCI API token on the GitHub controller.
  Validate a successful pipeline, job, artifact path, and signed run identity before publication.
  Use the shared CircleCI transport to preserve HTTP errors for discovery retries.
  Guard the default transport through the command entry point in `test_circleci_distribution.py`.
- Keep repository write credentials out of archive jobs. Only same-repository PRs
  requesting that app via `installable:<id>` or every app via `installable` may receive signed branch builds.
  Use a controller from `main`. Recheck each grant on retries. Retire only withdrawn channels, even when a sibling is publishing or blocked.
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
  If the publication branch is absent, serve an empty schema-3 catalog.
  Fail deployment on unreadable or invalid catalogs, including a missing catalog on an existing branch.
  Keep the installer renderer independent of the other sites. [Pages](../Pages/README.md) owns the deployment command.
  Guards: `test_installer_update_feed.py` and [the publication cases](../Pages/Tests/test_publication.py).
- Publish preparing status before archiving and failed status after unsuccessful archive/publication jobs. Keep status scoped to the run and attempt; stale status must not replace newer progress or an equal/newer published release. Status alone never enables installs. Preserve the previous successful build, and clear progress on retirement.
- Show only main installs on the homepage. Put PR builds under their app's page.
  Load site artwork from registered paths in the trusted checkout and publish it with the site.
  Read build details from the signed IPA; keep missing historical details explicit.
  Record optional PR titles from live GitHub metadata at feed publication, never from build receipts. Keep historical titles unchanged.
  Guards: `test_installer_distribution.py`, `test_installer_update_feed.py`,
  `test_installer_update_site.py`, and `test_github_releases.py`.

## Validation

Tests live under `Tools/InstallerKit/Tests` and run through the shared retained-tool suite.
Use fake services and temporary files for publication tests.
