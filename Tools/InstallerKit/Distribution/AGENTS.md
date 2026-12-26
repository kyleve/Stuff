# Distribution

Read the [module guide](README.md), [installer rules](../AGENTS.md) and [repository contract](../../../AGENTS.md).

## Setup

Setup must match the full app registration on `main` before and after profile refresh. Enable distribution only after both checks and refresh succeed.
PR setup must validate the open same-repository head and mergeability before refresh, enablement, and publication. Preserve concurrent label removal.
Carry each successful PR check into the next check so later removal of an observed label stops setup.
Own temporary PR checkouts through failure cleanup. Preserve broad and scoped grants throughout setup. Add only the requested app’s label when uncovered.
Keep setup dry runs free of prompts, checkout/tool installation, signing, and GitHub mutations.
Read missing passwords through a hidden terminal prompt. Refuse echoed input and never persist the password.

## Archives and publication

- Plan archives only from the trusted push checkout. Check both the previous push and the last published commit.
  An unrelated follow-up can still carry pending app edits. Keep the archive on incomplete evidence.
  See [archive dependencies](Tests/test_installer_dependencies.py).
- Derive the product from the signed host. Queue all apps for a PR or main together so retirement can update every app under the same lock.
  Never infer the app from a PR title or IPA filename.
- Run signed archives on the shared CircleCI macOS executor. Keep its config and control checkout on `main`.
  Require the signing context's project and config-source restrictions. Keep the CircleCI API token on the GitHub controller.
  Validate a successful pipeline, job, artifact path, and signed run identity before publication.
  Use the shared CircleCI transport to preserve HTTP errors for discovery retries.
  Guard the default transport through the [command entry point](Tests/test_circleci_distribution.py).
- Keep repository write credentials out of archive jobs. Only same-repository PRs
  requesting that app via `installable:<id>` or every app via `installable` may receive signed branch builds.
  Recheck each grant on retries. Retire only withdrawn channels, even when a sibling is publishing or blocked.
- Use `pull_request_target` so conflicts cannot suppress retirement. Require confirmed
  absence of merge conflicts before signing or publishing. Recheck the live SHA and label
  before publishing or retiring. Serialize mutations per app and channel.
  Manual PR dispatches must retain the label gate and share event-driven PR concurrency groups.
  Pass the planned source SHA through archive and publication. Recheck live PR state for freshness without replacing that SHA.
- Advertise updates only after GitHub publishes the verified IPA. Never overwrite a
  published asset. Accept temporary draft asset URLs only under the expected repository.
  Verify the same asset's identity, size, digest, and canonical URL after publication before returning its install URL.
- Publish preparing status before archiving and failed status after unsuccessful archive/publication jobs. Keep status scoped to the run and attempt. Stale status must not replace newer progress or an equal/newer published release. Status alone never enables installs. Preserve the previous successful build, and clear progress on retirement.
- Read build details from the signed IPA. Record optional PR titles from live GitHub metadata at publication. Preserve historical titles on later writes.

Check [setup](Tests/test_installer_setup.py), [grants](Tests/test_installer_distribution.py), [catalog writes](Tests/test_installer_update_feed.py) and [asset publication](Tests/test_github_releases.py).
