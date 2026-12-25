# 04a · Separate signing from publication

- Status: outline
- Depends on: [04 · Installer distribution](04-tools-and-delivery.md)
- Shared context: [Overview](README.md)

## Intended outcome

A signed IPA arrives from CircleCI. A maintainer can verify which source and app it contains, publish that exact file and recover a failed catalog update without signing again. A retirement or progress update needs no binary at all.

For example, if a catalog write fails after upload, recheck the receipt and live PR before retrying that write. If the write succeeded and the request to rebuild the site failed, only the site request needs recovery. Neither path should upload the IPA again.

[04](04-tools-and-delivery.md) separates the commands' imports and decisions. A different dependency can remain. Today [the archive worker](../../Tools/InstallerKit/circleci_archive.py) imports IPA validation from [the distribution command](../../Tools/InstallerKit/installer_distribution.py), which also loads the public release client. The signer needs to check the file. It has no reason to load code for uploading it.

## Where does authority change hands?

Keep the [existing guarantees](../../Tools/InstallerKit/AGENTS.md#publication). Separate the following roles behind today's commands. Keep them in ordinary modules where that suffices.

| Responsibility | Required handoff | What to verify independently |
| --- | --- | --- |
| [Local setup](../../Tools/InstallerKit/installer_setup.py) | Trusted app registration and provisioning profiles | Dry runs need no prompt, checkout, tool installation, signing or mutations. Keep local maintenance separate from archives. |
| Trusted controller on main | Eligible app, channel, source SHA, run and attempt | Only the controller requests signing. Verify the pipeline, job and app-scoped artifact. Refuse a late or mismatched result. |
| [CircleCI signer](../../.circleci/config.yml) | Stamped, signed `app.ipa` for that request | Use trusted configuration and read-only signing material. Test the shared IPA checks with the uploader unavailable. Keep repository write credentials out. |
| [Public release](../../Tools/InstallerKit/github_releases.py) | Verified IPA on Stuff and a receipt | With signing tools absent, check signed identity, eligibility, size, digest and canonical URL. Never replace a published asset. |
| Catalog writer | Receipt, progress or retirement, a fresh decision, then a committed catalog revision and site request | Write without the signer or release client. Preserve sibling apps and channels on retries. Validate with [03's contract](03-installer-handoff.md#one-catalog-two-outputs). |

## How should failures look?

- A failed replacement records the current attempt's failure and keeps the previous working build available. Missing artifacts, stale completions, rejected receipts and failed uploads never grant install access.
- Retirement clears progress across the PR's apps and removes installation actions and manifests on the next successful InstallerKit deployment. In the [PR 714 replay](experiments.md#what-survives-retirement), all 165 PR releases remain in the history. Where can offer its main build. Mr Review has no main fallback.
- Preserve the Pages trigger until [05a](05a-pages-deployment.md) changes it. The writer never selects companion sites or holds private storage credentials.

## Refinement trigger and resume point

After 04, trace the remaining imports and [deployed callers](03-installer-handoff.md#which-callers-must-keep-working) again. Start with the actual archive and publication commands using fake services and synthetic IPAs. Remove the unnecessary import, corrupt a stamped identity or uploaded digest and require rejection. Exercise the late archive, superseded attempt, concurrent catalog edit, stale retry, failed upload and lost dispatch. Preserve [both unsigned preflights](../../.github/workflows/ci.yml) against the exact PR source. Reopen [Q-10](README.md#questions-and-resolutions) before removing an interface.

For subsequent tool migrations, use the [package trial](experiments.md#will-a-package-catch-a-missing-import-dependency) when a second consumer needs isolation. Candidates include shared CircleCI transport and a local Ruby gem for the file transactions used by agents, icons and regions. Migrate one command with its tests at a time. Keep transport independent of products, reporting independent of publication and private test helpers beside their tests. No other migration is a prerequisite for this delivery.

[US-02, US-03 and R-03, R-06–07, R-09, R-12](README.md#requirements) apply. Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No bulk rewrite, credential rotation or public URL change. No implementation started.
