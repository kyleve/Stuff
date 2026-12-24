# 04 · Separate signing from distribution

- Status: outline
- Depends on: [03 · Installer handoff](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Intended outcome

A PR loses its `installable` label while CircleCI is signing a build. The late IPA must never restore the install button. Today [distribution](../../Tools/InstallerKit/installer_distribution.py) calls the [feed writer](../../Tools/InstallerKit/installer_update_feed.py), which calls back into distribution for eligibility and retirement. Give those decisions one owner that needs no secrets or network calls.

## Where does authority change hands?

| Responsibility | Handoff | Check at that boundary |
| --- | --- | --- |
| Local setup | Trusted app registration and provisioning profiles | Keep setup, profile maintenance and enablement separate from an archive. Preserve dry runs. |
| Distribution policy | Observed event, registration and current state → publish request, retirement or no action | One pure module owns eligibility, freshness and supersession. The trusted controller supplies observations. |
| Signing | Approved app, channel, source SHA, run and attempt → stamped, signed `app.ipa` | [CircleCI](../../.circleci/config.yml) uses trusted main and read-only signing material. Verify the exact source. Keep repository write access out. |
| Public release | Verified archive and fresh eligibility → verified IPA on Stuff and receipt | Check pipeline, job, app, signed identity, size, digest and canonical URL. Never replace a published asset. |
| Catalog writer | Receipt, progress or retirement plus a fresh decision → committed catalog revision and site request | Preserve other apps and channels on concurrent writes. Recheck before a retry. Validate with [03's contract](03-installer-handoff.md#one-catalog-two-outputs). |

Keep GitHub and CircleCI calls behind adapters. Both the controller and the writer may depend on policy. Policy has no dependency on either one. Only the controller can request signing. Keep the profile registry, Fastlane and credentials behind the trusted signing commands on main. Run [both unsigned preflights](../../.github/workflows/ci.yml) against the exact PR source, first with the controller on main and then with the proposed one. Keep the root commands and the [setup and publication guarantees](../../Tools/InstallerKit/AGENTS.md).

## How should failures look?

- A failed replacement records the current attempt's failure and keeps the previous working build available. Missing artifacts, stale completions, rejected receipts and failed uploads never grant install access.
- Retirement clears progress across the PR's apps, preserves release history and removes installation actions and manifests on the next successful InstallerKit deployment. In the [PR 714 replay](experiments.md#what-survives-retirement), all 165 PR releases remain in the history. Where can offer its main build. Mr Review has no main fallback.
- Progress and retirement can change the site without producing a binary. If dispatch fails after a successful catalog write, retry the request without issuing another IPA. Preserve the current Pages trigger until [05a](05a-pages-deployment.md) replaces it. The writer does not choose companion sites or hold private storage credentials.

## Refinement trigger and resume point

After 03, use its measured setup cost and [caller inventory](03-installer-handoff.md#which-callers-must-keep-working). Recheck [Q-10](README.md#questions-and-resolutions) before retiring any entry point. Exercise a late archive, superseded attempt, concurrent catalog update, stale retry, failed upload and lost dispatch with fake providers. Show that a policy edit has one owner and that breaking an import fails its declared consumers.

For subsequent tool migrations, use the [package trial](experiments.md#will-a-package-catch-a-missing-import-dependency) when a second consumer justifies it. Examples include shared CircleCI transport and a local Ruby gem for the file transactions used by agents, icons and regions. Migrate one command with its tests at a time. Keep private test helpers beside the tests until another suite needs them. Keep transport free of product imports and reporting independent of publication.

[US-02, US-03 and R-03, R-06–07, R-09](README.md#requirements) apply. Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No bulk rewrite, credential rotation or public URL change. No implementation started.
