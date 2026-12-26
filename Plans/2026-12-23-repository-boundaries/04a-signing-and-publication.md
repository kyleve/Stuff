# 04a · Verify and publish one signed build

- Status: complete
- Depends on: [04 · Release catalog](04-tools-and-delivery.md), [04.1 · Python boundary trial](04.1-python-boundaries.md), [04.2 · Python fixture ownership and cycles](04.2-python-fixtures.md)
- Shared context: [Who owns an installer release?](README.md#who-owns-an-installer-release)

## Summary

Before 04a, InstallerKit could check one signed app archive (IPA) and upload another. A tester following the install link could get different code from the commit shown in the catalog. [The offline rehearsal](README.md#rehearsing-the-04a-handoffs) reproduced the mismatch.

1. **The catalog writer learns which IPA reached GitHub.** The publisher checks and uploads the same bytes, even if another IPA replaces `app.ipa` during the PR check. It sends the catalog writer a temporary JSON file called a receipt that identifies the uploaded build. We still trust the transfer from CircleCI.
2. **Each job checks the build it receives.** Staging, download and publication share the rules. Only the Mac handles signing, and only the publisher writes a GitHub release.
3. **A publication retry makes only the remaining release writes.** It verifies any existing release against the original archive. The catalog still decides whether to offer the build.

## Review focus

- [Which bytes reach GitHub?](#which-bytes-reach-github) Why can the digest match the upload while the receipt names the wrong build?
- [Which checks belong together?](#which-checks-belong-together) Can the signer and publisher agree on the build without giving either the other's tools?
- [What can a caller import?](#what-can-a-caller-import) A cycle check lets the download command depend on the uploader. Which dependencies should fail lint?
- [What if GitHub saved the change?](#what-if-github-saved-the-change) Which operation, if any, should repeat after a lost reply?

## Which bytes reach GitHub?

A maintainer requests a Where build for PR 42. CircleCI stages `app.ipa`. A GitHub job downloads it. The publisher reads the commit from the file and asks GitHub whether the PR still qualifies. In [an offline replay](README.md#what-if-the-ipa-changes-during-the-pr-check), we replaced the file during that check. Both figures below compare the original code with the trial. See [the implementation results](#recovery-and-handoff-results) for the final comparison.

![Two equal-size Where IPAs in an offline replay. During the PR check the file changes from A to D. The original publisher uploads D and reports A. The trial uploads and reports A.](illustrations/ipa-publication.svg)

A and D are synthetic source revisions. [The original publisher](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/Tools/InstallerKit/installer_distribution.py#L72-L128) reads A’s metadata. After that PR check, [the release client](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/Tools/InstallerKit/github_releases.py#L69-L88) reopens the path and computes a digest from D. GitHub can confirm it received D. That check says nothing about which file supplied the metadata.

The original release client read the entire file after checking its reported size. [The publisher](../../Tools/InstallerKit/publication.py) now does that read at the start of publication. Open the file once. Reject an empty file or a size at or above 2 GiB on the open file. Read at most the reported length plus one byte and reject a length change.

Inspect those bytes, derive the receipt fields and give the same immutable bytes to the client for hashing and upload. This keeps one IPA in memory through the catalog and PR checks, even for a build that will skip. Avoid a second full copy. Staging and download can still inspect files on disk.

This binds a single publisher's inspection to its upload. Each job independently checks the stamped identity of the file it receives. We still trust the existing artifact transfer between jobs. There is no independent digest from the signer or new verification of the Apple signature on Linux.

## Which checks belong together?

Before 04a, [download](https://github.com/kyleve/Stuff/blob/f97daa20bd26713cc2f089ac7c13dc7db81155d8/Tools/InstallerKit/circleci_distribution.py) imported [the signing command](https://github.com/kyleve/Stuff/blob/f97daa20bd26713cc2f089ac7c13dc7db81155d8/Tools/InstallerKit/circleci_archive.py) for its archive request and public GitHub read. Signing imported [the publisher](https://github.com/kyleve/Stuff/blob/f97daa20bd26713cc2f089ac7c13dc7db81155d8/Tools/InstallerKit/installer_distribution.py) to check an IPA. Loading the publisher loaded the uploader. This chain had no cycle. A broken uploader could still prevent a download from starting.

![Selected imports before 04a and in the trial. Download reaches the uploader through signing and publication. Sharing the request and the IPA reader removes that path.](illustrations/ipa-imports.svg)

Keep two decisions separate. **Which product can we build?** The archive request checks the trusted signing configuration before either a trigger or checkout. **Is this the build we requested?** All three jobs inspect the file. The publisher can verify the expected app and run without reading the signing registry.

Give a standard-library IPA reader the archive, the trusted [app registration](../../Tools/InstallerKit/installer_apps.py), planned source and channel, repository, feed URL, run and archive attempt. It reads the host plist once per inspection. It never reads Git state, calls a service or loads credentials.

- Require a nonempty profile and `_CodeSignature/CodeResources` for the host and each registered extension.
- The reader compares run and attempt as stamped strings. The commands validate the pair with [`build_id`](../../Tools/InstallerKit/installer_installation.py). Only the publisher needs `build_order` to compare against the catalog at this boundary. A retry of publication uses the [original archive attempt](../../.github/workflows/installer-distribute-app.yml).
- Keep app-specific settings in [registration](../../.github/installer-apps.json). In the trial, we required `WhereSwiftCompilationMode = wholemodule` there. [Where already stamps this field](../../Apple/Apps/Where/App/Scripts/stamp-build-info.sh). All three checks rejected missing or wrong values without a Where branch in the reader. That requirement was only an example. A new stamp would also need a producer change.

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

Keep [the current order](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/Tools/InstallerKit/installer_distribution.py#L271-L303) for an IPA within the transport limit. The reader owns two checks on the same open archive and decoded plist.

1. Match the seven run fields before consulting the catalog. Check app ID, source SHA, repository URL, channel, run, attempt and feed URL.
2. Check the product. Match the bundle ID, clean Git status and required settings. Check the signing resources.

Staging and download always require both checks. Only the publisher consults the catalog between them. If the catalog has a strictly newer build for that app and channel, `finish` skips the rest (exit 0, no release write or receipt). Equal builds can need recovery. Every build that proceeds must also pass the version and size checks.

### What can a caller import?

Use [04.1’s checkout package](04.1-python-boundaries.md#what-should-the-reader-expose) under `Tools/InstallerKit/ipa/`. All three jobs can import it directly from the checkout before mise runs. Its `__init__.py` exposes one operation. Here is the call for a build that proceeds.

```python
from Tools.InstallerKit.ipa import open_for_run

with open_for_run(
    source,
    app,
    plan,
    repository=repository,
    run=run,
    attempt=attempt,
    feed_url=feed_url,
) as inspection:
    # Only the publisher can skip here, after consulting the catalog.
    fields = inspection.check_product()
```

`source` is a path at staging and download, or a stream over the retained bytes at publication. Entering the block checks the run. The inspection owns the open archive, expected app and decoded plist. Callers cannot pass a second set of inputs to `check_product`. It returns named version fields that may be missing. Only publication requires them. Reject calls to `check_product` after the block ends.

Keep [04.2’s cycle and source coverage checks](04.2-python-fixtures.md#2-check-what-lint-actually-scans). Add four rules to [Import Linter](../../.importlinter). The first governs direct imports. The other three rules also catch imports through helpers. Names below are relative to `Tools.InstallerKit` unless qualified.

| Who imports? | Which imports should fail? |
| --- | --- |
| All Python callers under `Tools` outside `ipa`, including tests | Protect `ipa.*`. Only the package can import its implementation. |
| `circleci_distribution` (download) | `circleci_archive` and `signing_profiles` |
| `circleci_archive` and `circleci_distribution` | `installer_distribution`, `publication`, `github_releases`, `installer_update_feed`, `catalog_writer`, `github_catalog` and `git_history` |
| `Tools.Tests.test_circleci_pipeline` and `Tools.Flyover.Tests.test_flyover_distribution` | Anything under `Tools.InstallerKit` |

The [coverage scan](../../Tools/Architecture/python_imports.py) counts checkout modules. It cannot tell us whether the reader imports an installed package. Use [Grimp with external imports](04.1-python-boundaries.md#which-checks-failed) separately. For `ipa` and every descendant, allow direct imports only within the package or from the standard library. Compare the top-level name against `sys.stdlib_module_names` in the pinned lint interpreter. Keep that check out of the Python 3.9 commands.

Static checks miss dynamic imports, private attributes accessed through a public name, file reads and differences between Python versions. Keep the command tests. The distribution command still imports the catalog writer for `retire`. Verify at runtime that `finish` never writes the catalog.

## Which callers must keep working?

On December 25 the archive job matched between [deployed main](https://github.com/kyleve/Stuff/blob/3e223343afbcef56e9cabac7b5902b62820598c4/.circleci/continue.yml#L498-L560) and [the proposed stack](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/.circleci/config.yml#L406-L468). The [per-app workflow](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/.github/workflows/installer-distribute-app.yml) also matched. Recheck both at implementation. A queued caller can run against newer code on main.

Preserve `circleci_archive prepare|validate|stage`, `circleci_distribution`, `installer_distribution plan|finish|retire` and `installer_update_feed`. Keep environment names, parameters, flags, summaries, outputs, skip and error exits, and the temporary receipt. [Q-10](README.md#questions-and-resolutions) must reopen before removing a deployed interface.

The [trusted planner](../../.github/workflows/installer-distribution.yml) selects eligible apps. The GitHub controller owns the CircleCI token. The [Mac job](../../.circleci/config.yml) checks out only the approved revision for the build, uses [read-only signing](../../Tools/InstallerKit/signing_workflow.rb) and retains its cleanup. Keep repository write credentials off the Mac. Local [setup](../../Tools/InstallerKit/installer_setup.py) and maintenance remain separate.

## Steps

### 1. Separate archive preparation from file inspection

Move `ArchiveRequest` and its parameters to `Tools/InstallerKit/archive_request.py`. Keep [product lookup](../../Tools/InstallerKit/installer_apps.py) there. Delegate both file checks to the reader for staging and download. Keep the publisher’s existing checks until step 2. Move the public read to [GitHub transport](../../Tools/InstallerKit/github_api.py) and keep it unauthenticated.

Move the [request fixture’s import](../../Tools/InstallerKit/Tests/Support/archive.py) with the type. Intercept `github_api.request_json` in [archive tests](../../Tools/InstallerKit/Tests/test_circleci_archive.py) and retain the [download test](../../Tools/InstallerKit/Tests/test_circleci_distribution.py) that replaces the public read at its caller.

Add the [import rules](#what-can-a-caller-import), [documentation](../../Tools/README.md#python-imports-under-tools) and failure tests together. The [lint test checkout](../../Tools/Architecture/Tests/python_imports.py) needs empty modules for the named endpoints, including the package and a private child. Otherwise even a clean example fails on a missing module. Require a passing control before introducing each bad dependency. Keep the real source scan automatic.

### 2. Publish one checked build

Keep CLI dispatch in [distribution](../../Tools/InstallerKit/installer_distribution.py). Read the file once and remove the duplicate plist reads across `main` and `finish`. Keep the checked app, channel, source, build ID, versions and immutable bytes together. Derive the tag, manifest, digest, size and receipt from that same build. Give [the release client](../../Tools/InstallerKit/github_releases.py) the bytes. It must never reopen the path.

Migrate the [client tests](../../Tools/InstallerKit/Tests/test_github_releases.py), including the invalid ID case. [Removing `validate_ipa` broke test discovery](04.1-python-boundaries.md#1-establish-the-controls). In the same commit migrate both [app](../../Tools/InstallerKit/Tests/test_installer_apps.py) and [distribution](../../Tools/InstallerKit/Tests/test_installer_distribution.py) tests to the public reader with complete expected stamps.

Keep the [order above](#when-does-the-publisher-skip-an-older-build). Recheck the planned source and live permission before publication, including after any wait for mergeability. Keep PR and manual dispatch tied to the selected head. When creating a release, anchor the tag to trusted main. The IPA, source link and receipt identify the actual source.

Only a verified published asset yields a publish receipt. Keep the action, app, channel, SHA, exact manifest and IPA URLs, bundle version, build details, run and attempt. Preserve the separate skip and retirement outcomes. [04’s writer](../../Tools/InstallerKit/catalog_writer.py) rechecks permission, supplies the PR title, computes history and requests Pages. No publisher writes to the catalog.

[04’s command test](https://github.com/kyleve/Stuff/blob/f97daa20bd26713cc2f089ac7c13dc7db81155d8/Tools/InstallerKit/Tests/test_distribution_boundaries.py) stopped at a mocked upload method. It missed the second file read. Keep the command boundary and move the fake down to HTTP in this commit.

- Install the [isolated transport](../../Tools/InstallerKit/Tests/Support/isolated_command.py) before importing the client, which captures its default transport on import. Remove the [release fixture’s](../../Tools/InstallerKit/Tests/Support/github_releases_fixtures.py) import of the production URL builder. Compare the client’s tag, URL and upload body against independent expectations.
- Only the publisher can use the simulated repository and release endpoints. Supply a trusted main SHA distinct from the PR head. Keep PR and catalog requests separate and block real network access.
- Align the command test with the server’s Where example, run 12, archive attempt 1. Replace the old run 2 expectations. Build the IPA with [the file fixture](../../Tools/InstallerKit/Tests/Support/where_distribution_fixtures.py). The request fixture uses attempt 2 and reads signing configuration.

### 3. Exercise recovery and the receipt handoff

Keep the tests where writes fail. Also drop each of the three replies [below](#what-if-github-saved-the-change) after the service saves the change. Carry only the original inputs and simulated remote state into a fresh job. Assert the exact remaining writes and compare each recovered receipt with a clean publication.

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
| R-06–07, R-12, R-14 | A private file rename needs only a re-export change. Accept public imports, imports between private files and standard-library imports. Reject private imports from callers, new tests and unused functions. Reject new dependencies in the package and its children, including both `installer_catalog` and `Tools.InstallerKit.Catalog.src.installer_catalog`. |
| R-06–07, R-12 | Exercise every forbidden destination in the [caller rules](#what-can-a-caller-import), including `catalog_writer` and `github_catalog`. An indirect path to the uploader must identify both hops. |
| R-09, R-12 | With a missing run field, fail before a catalog read. After the inspection ends, reject a product check. Require a new Where setting from registration alone and check correct, wrong and missing values at all three commands. Retain the Throw example. |
| R-03, R-06, R-12 | In fresh `-B -S` interpreters, run prepare, validate, stage and download with all seven publication dependencies blocked. Also block signing and profile tools for download. Run the shared pipeline and Flyover distribution suites with InstallerKit blocked. Reintroduce each removed dependency separately in a disposable copy and verify the failure. |
| R-03, R-07 | Reject an invalid product before a trigger or checkout. Keep exact public checkout, main supersession and PR rejection distinct. A wrong job, ambiguous marker, oversized download or existing destination must leave the destination absent or unchanged. Retain the default transport, redaction and redirect tests. |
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

December 25. [04.1](04.1-python-boundaries.md) supports the checkout package under [Q-29](README.md#questions-and-resolutions). [04.2](04.2-python-fixtures.md) delivered the fixture split and cycle check. The [rehearsal on that layout](README.md#rehearsing-the-04a-handoffs) identified missing lint fixtures and a mocked upload that hid the real handoff. Address both alongside their callers.

December 25. After reviewing the implementation, keep product selection with [the archive request](../../Tools/InstallerKit/archive_request.py), shared file checks in [the checkout package](../../Tools/InstallerKit/ipa/__init__.py), and approval and receipt creation together in [the publisher](../../Tools/InstallerKit/publication.py). A registration change reached all three file checks. A fourth synthetic app reached selection, archive preparation and publication with its own extension and descriptor. Removing the descriptor stopped the archive request. Moving the catalog comparison into the reader would give the signer a dependency on the catalog. Moving it after product validation would turn [obsolete builds into errors](README.md#why-split-the-checks).

A retry still depends on what GitHub can confirm. A missing or malformed listing cannot establish that an earlier write failed. Require an actual list before treating a release or asset as absent. Each release must supply a string tag as specified by [GitHub’s release schema](https://github.com/github/rest-api-description/blob/969698b2f8d0d511d3ed208a3868d0772d4f5df6/descriptions/api.github.com/api.github.com.yaml#L119134-L119236). This tightens response validation within the existing retry protocol. [The recovery tests](#recovery-and-handoff-results) cover both reads.

## Progress and execution record

- [x] Isolate the reader and request. Enforce the import rules.
- [x] Tie the published bytes to the checked build.
- [x] Verify the release client and receipt handoff with simulated HTTP. Review and publish the implementation.

### Archive and download

December 25, 2026. The [deployed callers](#which-callers-must-keep-working) still matched. Both commands now resolve the signing product once and use [the reader](../../Tools/InstallerKit/ipa/__init__.py). Publication kept the original checks in this step.

- On system Python 3.9.6 and pinned 3.12.16 with `-B -S`, all 12 [startup probes](experiments.md#can-the-controller-still-start) and 93 focused tests passed. Both discovered 232 InstallerKit Python tests, up from 222. In a disposable checkout, renaming the private reader and changing the re-export preserved discovery and lint.
- With publication imports blocked, the 15 archive and 21 download cases passed. Download also ran without signing code. All 17 shared pipeline and Flyover cases passed without InstallerKit. Restoring each of the six forbidden imports at each command, both signing imports at download and the shared fixture dependency produced 15 failures per interpreter. Removing them restored the passing controls.
- Independent architecture review found that a caller could mutate required settings between checks. The [registration](../../Tools/InstallerKit/installer_apps.py) now freezes them. [The regression test](../../Tools/InstallerKit/Tests/test_ipa.py) tries to relax a requirement mid-inspection. Simplicity review removed a signing lookup from the IPA fixture and made both commands name their inputs. Correctness review confirmed the callers and isolation tests.
- The [verification commands](#acceptance-and-verification) passed 232 Python and 26 Ruby InstallerKit tests, 11 installed catalog tests, 30 pipeline, Flyover and CI tests and 27 CircleCI tests. Lint covered 165 Python files and kept all five contracts. All 14 import tests and eight web lint tests passed. See [final verification](#final-verification) for both unsigned preflights.

### One checked build

December 25, 2026. [Step 1](https://github.com/kyleve/Stuff/commit/aeea4dedcc3c87358469fe6baad50a0f7cb01cee) passed all three hosted checks. [Hosted lint](https://github.com/kyleve/Stuff/actions/runs/51886014362/job/160416252894) saw 165 Python files and kept all five contracts.

- [The command regression](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) replaced the file during the live PR read. With the real client and simulated HTTP, the old publisher uploaded D and issued a receipt for A. The new publisher kept A for the upload, digest, size, source link and receipt. For a 33,557,305-byte synthetic IPA, `tracemalloc` peaked below 1.01 times the file size on both interpreters. The client used the original bytes object. This measures Python allocations in the offline test.
- [The publisher table](../../Tools/InstallerKit/Tests/test_publication.py) preserved all 39 trial results and added 12 cases across two more settings and two more version fields. In disposable checkouts we added only `WhereSwiftCompilationMode = wholemodule` to registration. On both interpreters staging, download and publication accepted the same bytes with the expected value and produced no output for a missing or incorrect value. Publication ran with the signing registry removed.
- Independent review found that a new caller could bypass the permission check on the checked build. [The only publication operation](../../Tools/InstallerKit/publication.py) now performs that check. Review also reproduced two existing gaps. [A changed main](../../Tools/InstallerKit/Tests/test_installer_distribution.py) at the tag lookup now skips before creating a draft. [The release client](../../Tools/InstallerKit/Tests/test_github_releases.py) rejects a changed release ID, tag, body or prerelease flag when GitHub confirms publication. PR sources can still differ from the tag target.
- The [same commands](#acceptance-and-verification) passed on both Python versions for 12 startup probes and 103 focused tests. Discovery found 242 InstallerKit Python tests. The full InstallerKit group passed all 242 and 26 Ruby tests. Catalog, shared suites and CircleCI passed 11, 30 and 27 tests. Lint covered 167 files, kept five contracts and passed 14 import and eight web tests. Both archive commands now [explicitly exclude the new publisher](../../.importlinter) as well. All 17 restored imports failed as expected on both interpreters.

### Which imports disappeared?

We ran the [same Grimp scan as lint](../../Tools/Architecture/python_imports.py) on [the starting revision](https://github.com/kyleve/Stuff/tree/f97daa20bd26713cc2f089ac7c13dc7db81155d8) and the implementation. For each command we followed direct and indirect imports under `Tools` and counted each other Python file once, including package initializers. This measures static dependencies. It cannot establish test coverage or runtime cost.

| Command | Before 04a | With 04a | Change |
| --- | ---: | ---: | --- |
| `circleci_archive` | 16 | 12 | Removed the path to publication and catalog writes |
| `circleci_distribution` | 18 | 12 | Also removed the signing worker and profile tools |
| `installer_distribution` | 14 | 17 | Added the two IPA package files and the publisher |
| `installer_update_feed` | 13 | 13 | The existing writer still consumes the receipt |

The distribution command still imports the catalog writer for retirement. The [publication operation](../../Tools/InstallerKit/publication.py) only reads the catalog. [The import rules](#what-can-a-caller-import) protect the commands that must work without any publication code.

### Recovery and handoff results

December 25, 2026. [Step 2](https://github.com/kyleve/Stuff/commit/63cd6472587d39208498cda78d692f911f22b0e2) passed all three hosted checks, including [web and dependency lint](https://github.com/kyleve/Stuff/actions/runs/51887598756/job/160421267418). We used the same two 2,751-byte synthetic IPAs with the old and new publishers. Both verified the upload digest, but only the new publisher uploaded the bytes named by the receipt.

- [The command tests](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) lost the reply after draft creation, upload and publication. A fresh job on workflow attempt 2 used the original run 12, archive attempt 1. It needed [two, one and zero writes](#what-if-github-saved-the-change) respectively. Each recovered exactly one asset and the same receipt bytes as a clean run. A revoked label or changed archive prevented further writes and produced no receipt.
- Each recovered receipt reached the writer unchanged. A missing label prevented both writes. Eligibility produced one catalog save and one Pages request. The producer emitted `updates.json` and `manifests/where/pr-42/12-1.plist` for the verified URL and bundle version 427.
- Independent simplicity and test design review found six regressions the tests could miss. We changed the app version to differ from the run and attempt, retried with changed bytes, and required exact tag lookup with missing-tag handling. [The download tests](../../Tools/InstallerKit/Tests/test_circleci_distribution.py) now check literal trigger parameters, a successful but unrelated job, and a valid IPA at the download cap and one byte over. All six mutations failed after the fixes.
- Correctness review reproduced duplicate write attempts when a listing returned `{}`. [Release client tests](../../Tools/InstallerKit/Tests/test_github_releases.py) cover both malformed responses. A draft with a non-string tag could still trigger another create request. A missing tag key raised a key error. All six cases now stop with a listing error before any write. Independent retries with 21 malformed responses stopped without a repeat write. [The design decision](#decisions-and-revisions) records the architecture review and the limits of the change.

### Final verification

- The [verification commands](#acceptance-and-verification) passed 247 Python and 26 Ruby InstallerKit tests, 11 installed catalog tests, 30 shared pipeline, Flyover and CI tests and 27 CircleCI tests. Both interpreters passed the 12 startup probes and 108 focused tests with `-B -S`. Renaming the private reader and updating only the re-export in a disposable copy left discovery, the 108 cases and all five import contracts intact. A reduced copy initially lacked the web workspace and mise configuration. The site test failed before and after the rename and passed in both with its inputs restored.
- `python3 -B -m Tools.Testing.tool_tests` covered all Tools groups. We repeated the Python suite with `--language python` after the last response checks. Totals were 650 Python and 157 Ruby tests. Lint covered 167 Python files, kept all five contracts and passed 14 import tests and eight web tests. `./sync-agents --check` passed. `./attribution` left all 40 credits unchanged and `./attribution --check` passed.
- The [two deployed callers](#which-callers-must-keep-working) still matched main at [`3e223343a`](https://github.com/kyleve/Stuff/tree/3e223343afbcef56e9cabac7b5902b62820598c4). On Xcode 27.2 we ran `./ide --no-open` and [both unsigned preflights](03-installer-handoff.md#acceptance-and-verification) against the generated project. Both controllers found Where, WhereShareExtension and WhereWidgets under Where Development. The optional Throw and MrReview sources were absent. No signing credentials, live archives, release writes or deployment were used.

## Refinement trigger and resume point

Execution began on December 25 from [the reviewed proposal](https://github.com/kyleve/Stuff/blob/f97daa20bd26713cc2f089ac7c13dc7db81155d8/Plans/2026-12-23-repository-boundaries/04a-signing-and-publication.md). No work remains in 04a. Keep the publisher separate from [05’s site builds](05-flyover-and-pages.md#refinement-trigger-and-resume-point). Reopen Q-10 if a deployed caller needs to change.

## Outcome

Completed December 25, 2026 in [#820](https://github.com/kyleve/Stuff/pull/820) under [the reviewed revision](README.md#review-and-delivery) `0371dc0f-c7a5-4aab-9661-a851852cbb8b`. [Archive and download](https://github.com/kyleve/Stuff/commit/aeea4dedcc3c87358469fe6baad50a0f7cb01cee), [publication](https://github.com/kyleve/Stuff/commit/63cd6472587d39208498cda78d692f911f22b0e2) and [recovery](https://github.com/kyleve/Stuff/commit/f5a9a619e29c33395182638221f200c6f8b3ae9c) passed [local verification](#final-verification).

Staging and download now work without the release client. The publisher verifies and uploads the same bytes. The catalog writer still decides whether a verified release becomes an install offer. [Recovery](../../Tools/InstallerKit/README.md#recovering-a-release) uses the original archive and the confirmed release state. The commands, workflow providers, public URLs and receipt format are unchanged.

At [`f5a9a619e`](https://github.com/kyleve/Stuff/tree/f5a9a619e29c33395182638221f200c6f8b3ae9c), [Plan distribution](https://github.com/kyleve/Stuff/actions/runs/51889532067/job/160427457963), [Lint & Formatting](https://github.com/kyleve/Stuff/actions/runs/51889535114/job/160427468056) and [Web Checks & Tests](https://github.com/kyleve/Stuff/actions/runs/51889535114/job/160427468421) passed. Hosted lint checked 167 Python sources and kept all five import contracts. The upper PR runs basic checks. The full tool suites and both unsigned native preflights ran locally.
