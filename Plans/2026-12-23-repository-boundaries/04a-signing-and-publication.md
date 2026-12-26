# 04a · Verify and publish one signed build

- Status: draft
- Depends on: [04 · Release catalog](04-tools-and-delivery.md), [04.1 · Python boundary trial](04.1-python-boundaries.md), [04.2 · Python fixture ownership and cycles](04.2-python-fixtures.md)
- Shared context: [Who owns an installer release?](README.md#who-owns-an-installer-release)

## Summary

InstallerKit can check one signed app archive (IPA) and upload another, leaving the catalog with a receipt for the wrong build.

1. **The receipt identifies the uploaded IPA.** The publisher checks and uploads the same bytes, even if the file at that path changes. We still trust the transfer from CircleCI.
2. **Each job checks the build it receives.** Staging, download and publication share the rules. Only the Mac handles signing, and only the publisher writes a GitHub release.
3. **A publication retry makes only the remaining release writes.** It verifies any existing release against the original archive. The catalog still decides whether to offer the build.

## Review focus

- [Which bytes reach GitHub?](#which-bytes-reach-github) Why can the digest match the upload while the receipt names the wrong build?
- [Which checks belong together?](#which-checks-belong-together) Can the signer and publisher agree on the build without giving either the other's tools?
- [What can a caller import?](#what-can-a-caller-import) Can a helper bypass validation or quietly introduce a dependency on release ordering?
- [What if GitHub saved the change?](#what-if-github-saved-the-change) Which operation, if any, should repeat after a lost reply?

## Which bytes reach GitHub?

A maintainer requests a Where build for PR 42. CircleCI stages `app.ipa`. A GitHub job downloads it. The publisher reads the commit from the file and asks GitHub whether the PR still qualifies. In [an offline replay](README.md#what-if-the-ipa-changes-during-the-pr-check), we replaced the file during that check.

![Two equal-size Where IPAs in an offline replay. During the PR check the file changes from A to D. The current publisher uploads D and reports A. The trial uploads and reports A.](illustrations/ipa-publication.svg)

A and D are synthetic source revisions. [Today’s publisher](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/installer_distribution.py#L72-L128) reads A’s metadata. After that PR check, [the release client](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/github_releases.py#L69-L88) reopens the path and computes a digest from D. GitHub can confirm it received D. That check says nothing about which file supplied the metadata.

The release client already reads the entire file after checking its reported size. Move that read to the start of publication. Open the file once. Reject an empty file or a size at or above 2 GiB on the open file. Read at most the reported length plus one byte and reject a length change.

Inspect those bytes, derive the receipt fields and give the same immutable bytes to the client for hashing and upload. This keeps one IPA in memory through the catalog and PR checks, even for a build that will skip. Avoid a second full copy. Staging and download can still inspect files on disk.

This binds a single publisher's inspection to its upload. Each job independently checks the stamped identity of the file it receives. We still trust the existing artifact transfer between jobs. There is no independent digest from the signer or new verification of the Apple signature on Linux.

## Which checks belong together?

The current [archive request](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/circleci_archive.py#L30-L84) confirms the registered signing product during construction. Reusing it for publication would require signing configuration just to inspect a download. Moving only [the old validator](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/installer_distribution.py#L50-L69) leaves two lists of expected stamps.

Give a small, standard-library IPA reader the archive, the trusted [app registration](../../Tools/InstallerKit/installer_apps.py), the planned source and channel, repository, feed URL, run and archive attempt. It reads the host plist once per identity check. Return the version fields for publication. The reader needs no checkout, signing registry, credentials or service calls.

- Require a nonempty profile and `_CodeSignature/CodeResources` for the host and each registered extension.
- The reader compares run and attempt as stamped strings. The commands validate the pair with [`build_id`](../../Tools/InstallerKit/installer_installation.py). Only the publisher needs `build_order` to compare against the catalog at this boundary. A retry of publication uses the [original archive attempt](../../.github/workflows/installer-distribute-app.yml).
- Keep app-specific settings in [registration](../../.github/installer-apps.json). For an [already stamped setting](../../Apple/Apps/Where/App/Scripts/stamp-build-info.sh), change the registration and tests. Change the producer only for a new stamp. Neither needs an app branch in the reader.

| Boundary | What else must happen there? |
| --- | --- |
| [Stage on CircleCI](../../Tools/InstallerKit/circleci_archive.py) | Resolve the trusted export product. For Where, inspect the [signed host entitlement](../../Tools/InstallerKit/signing_profiles.py) for Development iCloud. Only then expose `app.ipa` by exclusive link. |
| [Download on the GitHub controller](../../Tools/InstallerKit/circleci_distribution.py) | Check the selected pipeline, workflow, job and artifact path. Stream to a temporary file with the existing 2,000,000,000-byte cap and redirect rules. Check before creating the destination. |
| [Publish on GitHub](../../Tools/InstallerKit/installer_distribution.py) | Validate bundle version, short version and minimum OS. Measure the bytes that will be uploaded. Check the catalog and live permission before any release write. |

Presence of signing resources does not establish which executable was signed. Keep the separate host inspection on the Mac, including its own plist and executable checks. Keep display version validation at publication so [Throw can still stage](../../Tools/InstallerKit/Tests/test_circleci_archive.py) without those fields.

### When does the publisher skip an older build?

Suppose the publisher expects run 12, attempt 1. Moving every check ahead of the catalog read [changed a skip into an error](README.md#why-split-the-checks) in the first trial.

| Latest in the catalog | File for run 12, attempt 1 | Correct result |
| --- | --- | --- |
| Run 13 | Stamped for the wrong run | Fail before consulting the catalog |
| Run 13 | Correct run, missing extension profile | Skip the obsolete build before checking the product |
| Run 12, attempt 1 | Correct run and complete product | Continue verification. An existing upload may be recoverable. |

Keep [the current order](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/installer_distribution.py#L271-L303) for an IPA within the transport limit. The reader owns two checks on the same open archive and decoded plist.

1. Match the seven run fields before consulting the catalog. Check app ID, source SHA, repository URL, channel, run, attempt and feed URL.
2. Check the product. Match the bundle ID, clean Git status and required settings. Check the signing resources.

Staging and download always require both checks. Only the publisher consults the catalog between them. If the catalog has a strictly newer build for that app and channel, `finish` skips the rest (exit 0, no release write or receipt). Equal builds can need recovery. Every build that proceeds must also pass the version and size checks.

### What can a caller import?

Use [04.1’s proposed checkout package](04.1-python-boundaries.md#what-should-the-reader-expose) under `Tools/InstallerKit/ipa/`. Its `__init__.py` exports `open_for_run`. Callers use `from Tools.InstallerKit.ipa import open_for_run`. Keep implementation files private and tests in the existing InstallerKit suite. All three callers run from the checkout. No installation is needed before mise.

Enter the inspection with the source, trusted app and expected run. An invalid run must fail on entry. Keep the open archive and plist inside the inspection. The caller can check the product without supplying the app or archive again. Return named version fields. Publication keeps them with the immutable bytes in one checked result, distinct from a skip or retirement.

Extend [04.2’s lint check](04.2-python-fixtures.md#2-check-what-lint-actually-scans) with the following rules and matching failure tests. Document each rule and its limits with the existing checks.

| Owner | Dependency to prevent |
| --- | --- |
| Commands, tests and other callers | Direct imports below `Tools.InstallerKit.ipa`. Re-export from the package itself. |
| IPA implementation | Any static import outside the package and the standard library. Check direct imports from every file in the package using [04.1’s Grimp comparison](04.1-python-boundaries.md#which-checks-failed). |
| Download | Direct or indirect imports of the signing command and profile tools |
| Staging and download | Direct or indirect imports of distribution, upload, feed, catalog writing or Git history |
| Shared pipeline and Flyover distribution tests | Direct or indirect imports of InstallerKit |

The package rule protects the import path. It cannot stop every use of a private attribute or a file read. Keep the command tests below.

## Which callers must keep working?

On December 25 the archive job matched between [deployed main](https://github.com/kyleve/Stuff/blob/6b5c2a776ccd9a2b0223e3dc998f226a740ba534/.circleci/continue.yml#L498-L560) and [the proposed stack](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/.circleci/config.yml#L406-L468). The [per-app workflow](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/.github/workflows/installer-distribute-app.yml) also matched. Recheck both at implementation. A queued caller can run against newer code on main.

Preserve `circleci_archive prepare|validate|stage`, `circleci_distribution`, `installer_distribution plan|finish|retire` and `installer_update_feed`. Keep environment names, parameters, flags, summaries, outputs, skip and error exits, and the temporary receipt. [Q-10](README.md#questions-and-resolutions) must reopen before removing a deployed interface.

The [trusted planner](../../.github/workflows/installer-distribution.yml) selects eligible apps. The GitHub controller owns the CircleCI token. The [Mac job](../../.circleci/config.yml) checks out only the approved revision for the build, uses [read-only signing](../../Tools/InstallerKit/signing_workflow.rb) and retains its cleanup. Keep repository write credentials off the Mac. Local [setup](../../Tools/InstallerKit/installer_setup.py) and maintenance remain separate.

## Steps

### 1. Separate archive preparation from file inspection

Introduce the reader for staging and download. Keep the existing publisher and its tests working until step 2 removes their duplicate checks. Move the request and its CircleCI parameters to a private module used by both CircleCI commands. Keep the [product check](../../Tools/InstallerKit/installer_apps.py) before triggering a pipeline or checking out source. Share the unauthenticated read through [GitHub transport](../../Tools/InstallerKit/github_api.py) without falling back to the token-bearing fetch.

Use [04.2’s separated fixtures](04.2-python-fixtures.md#1-put-the-helpers-with-their-consumers). Update the installer-only request helper to import the new request owner. Update [archive tests](../../Tools/InstallerKit/Tests/test_circleci_archive.py) to intercept the public read at its new owner. Add the package and caller rules above, including checks against [the indirect import](04.1-python-boundaries.md#2-exercise-the-checkers). Prove isolation at both commands before moving on.

### 2. Publish one checked build

Keep CLI dispatch in [distribution](../../Tools/InstallerKit/installer_distribution.py). Give its publication path the complete set of expected values. Remove the duplicate plist reads across `main` and `finish`. Use the reader and the bounded bytes above. Migrate the [release client](../../Tools/InstallerKit/github_releases.py) and its direct callers together. The [split trial](04.1-python-boundaries.md#1-establish-the-controls) broke test discovery when it removed `validate_ipa`. In the same commit that removes it, migrate both imports and adapt [app](../../Tools/InstallerKit/Tests/test_installer_apps.py) and [distribution tests](../../Tools/InstallerKit/Tests/test_installer_distribution.py) that supply partial stamps or expect a path.

Keep the [order above](#when-does-the-publisher-skip-an-older-build). Recheck the planned source and live permission before publication, including after any wait for mergeability. Keep PR and manual dispatch tied to the selected head. When creating a release, anchor the tag to trusted main. The IPA, source link and receipt identify the actual source.

Only a verified published asset yields a publish receipt. Keep the action, app, channel, SHA, exact manifest and IPA URLs, bundle version, build details, run and attempt. Preserve the separate skip and retirement outcomes. [04’s writer](../../Tools/InstallerKit/catalog_writer.py) rechecks permission, supplies the PR title, computes history and requests Pages. No publisher writes to the catalog.

[04’s command harness](../../Tools/InstallerKit/Tests/Support/isolated_command.py) substitutes the upload method and [asserts a file path](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py). Update both in this step so the commit works with bytes. Keep the command boundary. Replace the upload stub with a simulated HTTP service. Use [the release fixture](https://github.com/kyleve/Stuff/blob/48fb55610cd22a5109b6c9a4b59ce145c7cc6181/Tools/Tests/Fixtures/github_releases_fixtures.py) from its new home in InstallerKit test support with independent expected bytes, tag and URL. It expects Where at run 12, archive attempt 1. [04’s test](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) uses run 2, archive attempt 1. Use run 12 throughout this example. Do not derive the expected identity from the request under test.

### 3. Exercise recovery and the receipt handoff

Drop each of the three replies [below](#what-if-github-saved-the-change). Assert the exact remaining writes and the recovered receipt.

Pass the recovered receipt file unchanged to the feed command in a fresh process. Verify the public feed and exact plist with [03’s producer](03-installer-handoff.md#one-catalog-two-outputs). Update [the publication contract](../../Tools/InstallerKit/README.md#publication-contract) with the actual handoffs and limits. Keep the tests near the boundary they exercise.

## Recovery

### What if GitHub saved the change?

Drop the reply **after** the fake has recorded the change. The failed attempt returns an error and leaves no new receipt. Run `finish` again in a fresh job directory. Recheck permission and read the release state again.

In this example **12.1 means workflow run ID 12, archive attempt 1**. Retrying only publication on workflow attempt 2 reuses that IPA. The [workflow](../../.github/workflows/installer-distribute-app.yml) passes `--run 12 --attempt 1` again, so the tag stays `installer-where-pr-42-12-1` and the manifest stays `12-1.plist`. Only a fresh archive would change the stamped attempt. The app’s version is a separate field.

| Last change stored for Where on PR 42 | Remaining GitHub release writes on retry |
| --- | --- |
| Matching draft created, no asset | Upload once, then publish the draft |
| Matching draft contains the verified asset | Publish the draft once |
| Matching asset already published | None. Verify the asset again and issue the same receipt |

Recover only a matching tag, release body and prerelease flag. [The client](../../Tools/InstallerKit/github_releases.py) accepts a temporary download URL ending in `/untagged-…/app.ipa` for a draft in the same repository. When publishing that draft, fetch its assets again. Require the same asset ID and a single complete `app.ipa` with the expected size, digest and final URL ending in `/installer-where-pr-42-12-1/app.ipa`. A fresh retry has no saved draft ID. It can recover a published asset by independently verifying the release identity, size, digest and final URL.

Stop on any mismatch or incomplete upload. Never delete or replace a published file. If the artifact is unavailable, request a fresh eligible archive. Never reconstruct an IPA from the receipt.

A failed replacement keeps the previous build available. If the catalog writer sees the label missing on its fresh check, it must decline the receipt. [A later removal](04-tools-and-delivery.md#recovery) still needs retirement. For a lost catalog write or site request, follow [04’s recovery cases](04-tools-and-delivery.md#recovery). No release rollback follows from a failed site request. During development revert a failing private interface change together with its callers. No workflow or data migration is planned.

## Acceptance and verification

Use temporary directories, synthetic IPAs and fake providers. Run the commands from the checkout root. Keep the tools compatible with system Python 3.9 before mise. Follow [tool rules](../../Tools/AGENTS.md), [publication invariants](../../Tools/InstallerKit/AGENTS.md#publication), [test design](../../.agents/references/test-design.md) and [running tests](../../.agents/skills/running-tests/SKILL.md).

| Requirement | What must the tests demonstrate? |
| --- | --- |
| R-06–07, R-12, R-14 | Rename a private reader file and update one re-export. No caller changes. Check a public import passes. Reject equivalent private imports from a caller, a new test and an unused function. Reject both catalog import names and a new external dependency. Accept a standard library import. Restore a path to the uploader through a helper and require both hops in the failure. |
| R-09, R-12 | With a missing run field, fail before a catalog read. After the inspection ends, reject a product check. Require a new Where setting from registration alone and check correct, wrong and missing values at all three commands. Retain the Throw example. |
| R-03, R-06, R-12 | In fresh `-B -S` interpreters, run prepare, validate, stage and the download command with the distribution command, feed command, uploader, catalog writer and Git history blocked. Download also runs without the signing command or profile tools. Block InstallerKit for the shared pipeline and Flyover distribution suites. Restore each removed import separately in a disposable copy and see the affected check fail. |
| R-03, R-07 | Reject an invalid product before a trigger or checkout. Keep exact public checkout, main supersession and PR rejection distinct. A wrong job, ambiguous marker, oversized download or existing destination must never leave a new or overwritten IPA. Retain the default transport, redaction and redirect tests. |
| R-03, R-09 | At each file boundary start with a valid Where IPA. Change each expected stamp separately and remove a required extension resource. Fail before exposing an output. Test the signed entitlement separately at staging and invalid versions at publication. Keep a second app independent of Where’s settings. |
| R-09, R-12–13 | Run `finish` with the signing registry, profile tools, CircleCI commands and feed command unavailable. Replace the path during the PR check. The upload, digest, size, source and receipt must agree with the inspected build. Test an empty file, the exact limit, one byte either side and a length change using a small test limit. A missing label or changed PR head on the fresh check yields a skip (exit 0), no release write and no receipt. |
| R-03, R-13 | Exercise all three lost replies above. Check exact release writes and one stored asset. Reject wrong draft or final digest, wrong size, incomplete upload, changed asset ID during publication or noncanonical final URL without a receipt. Cover the [13 inputs and three catalog states](README.md#why-split-the-checks) in one table of publisher tests. At the CLI, with a newer build already accepted, verify a wrong run fails and a missing profile skips. An intact equal build can recover. |
| R-09, R-12–13 | Run the writer without uploader or signing code. Start each case with an empty catalog. An eligible receipt saves once and requests Pages once. A missing label at the writer’s check prevents both. Keep the [duplicate case](../../Tools/InstallerKit/Tests/test_catalog_writer.py) with its injected history. An unchanged, eligible duplicate only repeats the Pages request. For 12.1 check `updates.json` and `manifests/where/pr-42/12-1.plist` against the actual release URL and bundle version. Retain the existing progress, retirement and failure checks. |

```sh
python3 -B -m Tools.Testing.tool_tests --group InstallerKit --list
python3 -B -m Tools.Testing.tool_tests --group InstallerKit
python3 -B -m Tools.InstallerKit.catalog_project test
python3 -B -m unittest Tools.Tests.test_circleci_pipeline Tools.Flyover.Tests.test_flyover_distribution Tools.CI.Tests.test_ci_workflows
python3 -B -m Tools.Testing.run_unittests .circleci/Tests
mise exec -- npm run lint
mise exec -- npm run test:lint
```

Check discovery of each new case. On macOS repeat the command probes under `/usr/bin/python3 -B -S`, including [startup before mise](experiments.md#can-the-controller-still-start). Run `./ide --no-open` and [both unsigned preflights](03-installer-handoff.md#acceptance-and-verification) on the proposed source with the deployed and proposed controllers. Record missing optional sources and validation limits.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) need independent owners and tests for a signed build and its catalog entry. [R-03, R-06–07, R-09 and R-12–14](README.md#requirements) map to the checks above.

## Not required and explicitly avoided

Review the diff against [X-01–03](README.md#not-required-and-explicitly-avoided). No live signing, credentials, release or deployment in verification. Keep the providers, queue, existing approvals, retention, public URLs and schemas. No migration of existing packages, new artifact store, selector, signing setup changes or Pages redesign. The existing installed catalog keeps its separate tests. No new wheel in this proposal.

## Decisions and revisions

December 25, 2026. [Q-24](README.md#why-start-with-the-catalog) fixed the boundary at the publication receipt. [Q-25](README.md#what-if-the-ipa-changes-during-the-pr-check) adds an explicit check that the publisher uploads the inspected bytes. The protocol stays the same. No existing InstallerKit model covers it. Deterministic file replacement and lost replies exercise the orderings at issue. Reassess modeling before changing serialization or retry ownership.

December 25. [04.1](04.1-python-boundaries.md) supports the public checkout package under [Q-29](README.md#questions-and-resolutions). [04.2](04.2-python-fixtures.md) now owns the fixture split and cycle check. Recheck import coverage on its delivered layout.

## Progress and execution record

- [ ] Isolate the reader and request. Enforce the import rules.
- [ ] Tie the published bytes to the checked build.
- [ ] Verify the real release and receipt handoff, review and publish the implementation.

## Refinement trigger and resume point

The [original 04a review](README.md#verifying-one-signed-build) covered the receipt, file checks and retries. [04.2](04.2-python-fixtures.md#what-remains-for-signing) confirmed the remaining download-to-upload path and the isolated shared tests. The [request fixture](../../Tools/InstallerKit/Tests/Support/archive.py) still imports `ArchiveRequest` from `circleci_archive`. Move that import with the request type.

Extend the [existing contract file](../../.importlinter) and [failure tests](../../Tools/Architecture/Tests/python_imports.py). The [coverage scan](../../Tools/Architecture/python_imports.py) counts checkout names only. The reader’s standard-library rule also needs Grimp’s external imports. Both controllers passed startup and discovery in 04.2. Next, review the [caller and package rules](#what-can-a-caller-import) against the proposed IPA layout before marking ready. No 04a implementation requested.

## Outcome

No implementation started.
