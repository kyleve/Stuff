# 04a · Verify and publish one signed build

- Status: outline
- Depends on: [04 · Release catalog](04-tools-and-delivery.md)
- Shared context: [Overview](README.md#who-owns-an-installer-release)

## Intended outcome

A maintainer requests a build of Where for PR 42. The signer produces one IPA for the approved source. A trusted publisher verifies that exact file and returns a receipt for the published GitHub asset. [04](04-tools-and-delivery.md) can still reject the receipt if the label has disappeared. Uploading the IPA alone never adds an install button.

This phase changes the producer of the receipt. Start it after the consumer works with today's publisher. Keep the current workflow, credentials, CLI and receipt format.

## Why share the file checks?

Today [staging](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/circleci_archive.py#L73-L100) and [download](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/circleci_distribution.py#L32-L59) validate an IPA through `ArchiveRequest`. The archive imports [distribution's validator](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_distribution.py#L158-L178), which brings in the uploader. [Publication](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_distribution.py#L468-L522) checks many of the same stamps again. Adding a new field can leave one path behind.

Run the same IPA validator at staging, download and publication. Check the expected app, bundle, source, channel, repository, feed URL, run and attempt. Return verified build details to the caller. Reusing the entire [archive request](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/circleci_archive.py#L33-L55) would make publication read the signing registry just to check a file. Pass the expected values directly.

## Where does authority change hands?

| Owner | Responsibility and test |
| --- | --- |
| [Local setup](../../Tools/InstallerKit/installer_setup.py) | Keep registration, provisioning and local maintenance separate from building. Dry runs need no prompt, checkout, tool installation, signing or mutation. |
| Trusted controller on main | Request signing only after approval. Verify the pipeline, job and app-scoped artifact. Reject a late or mismatched result. Keep the CircleCI token here. |
| [CircleCI signer](../../.circleci/config.yml) | Use trusted configuration and read-only signing material. Preserve the product and provisioning checks at staging. Return `app.ipa` without loading either distribution command or the GitHub release client. Keep repository write access out. |
| Binary publisher | With signing tools absent, recheck freshness and the catalog's newer-build guard. Verify the IPA and publish it through [GitHub Releases](../../Tools/InstallerKit/github_releases.py). Check asset identity, size, digest and canonical URL. Reuse only a matching asset. Never overwrite it. |
| [04’s catalog writer](04-tools-and-delivery.md#where-does-authority-change-hands) | Consume the receipt independently. Recheck the source and channel, determine release notes, then decide whether to advertise the build. |

The release tag points at trusted main. The signed stamp and receipt carry the actual source SHA. Preserve that distinction for PRs. The release summary links to the source. Commit history belongs to the catalog, which knows the last accepted build.

## How should failures look?

- A bad stamp, missing signing resource, wrong job or changed asset must stop publication before a usable receipt is returned. A failed replacement keeps the last successful build available.
- The [receipt exists within the publish job](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/.github/workflows/installer-distribute-app.yml#L99-L136). On a publication retry with the original artifact available, verify it again and reuse a matching release. Preserve the original archive attempt. Never assume a temporary file survived another job.
- A failed catalog write and a missed site request have [different recovery paths](04-tools-and-delivery.md#recovery). Progress, cleanup and retirement need no new binary. Keep the current trigger until [05a](05a-pages-deployment.md) changes it.

## Refinement trigger and resume point

After 04, recheck [the deployed callers](03-installer-handoff.md#which-callers-must-keep-working) and trace a receipt from a synthetic IPA to a checked catalog and exact manifest. Run staging and download checks without the uploader. Test publication without signing tools or a signing registry. Change the stamped identity separately at each boundary, corrupt the uploaded digest and replay a lost response. A wrong result must never grant install access. Keep [both unsigned preflights](../../.github/workflows/ci.yml) and the [publication guarantees](../../Tools/InstallerKit/AGENTS.md#publication).

[Q-10](README.md#questions-and-resolutions) must reopen before removing a deployed interface. [Q-24](README.md#why-start-with-the-catalog) keeps the scope at the verified binary and receipt. Other tool migrations follow the [shared guidance](README.md#which-responsibilities-belong-together) independently.

[US-02, US-03 and R-03, R-06–07, R-09, R-12–13](README.md#requirements) apply. Follow [X-01–03](README.md#not-required-and-explicitly-avoided). No bulk rewrite, credential rotation or changes to retention, signing setup, public URLs or schemas. Verification uses fake services and synthetic files. No implementation started.
