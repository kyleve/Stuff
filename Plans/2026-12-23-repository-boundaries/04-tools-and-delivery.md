# 04 · Give the release catalog one owner

- Status: complete
- Depends on: [03 · Installer handoff](03-installer-handoff.md)
- Shared context: [Who owns an installer release?](README.md#who-owns-an-installer-release)

## Summary

The distribution command and the feed writer called each other to decide which builds the installer could offer.

1. **Give release and retirement decisions one owner.** Tests can check the catalog rules without writing files or contacting GitHub.
2. **Removing `installable` retires the PR’s builds across all apps.** The change reaches users on the next successful installer deployment.
3. **Keep release history on GitHub.** Removing a build from the installer leaves its signed files intact.

## What happens when a PR loses its label?

A maintainer removes `installable` from PR 42. Where and every other app on that PR must stop offering its builds on the next successful installer deployment. A late archive must pass a fresh eligibility check before the catalog can advertise it. A retirement receipt for `finish --app` affects just the named app.

[The manager](../../Tools/InstallerKit/catalog_manager.py) calculates releases, progress, cleanup and retirement in memory. [One writer](../../Tools/InstallerKit/catalog_writer.py) supplies the facts, saves the result and requests a site build. The `installer_distribution` and `installer_update_feed` commands retain their flags. Neither imports the other.

The existing publisher returns a **receipt** identifying the app, channel, source revision, run, attempt and URLs of the verified build. The catalog consumes that file unchanged. [04a](04a-signing-and-publication.md) can now revisit how the signer and publisher produce it.

## Review focus

- [Which release is the comparison based on?](#which-release-is-the-comparison-based-on) If a write conflicts, could the next attempt keep notes for the wrong predecessor?
- [Which PR response authorizes a write?](#which-pr-response-authorizes-a-write) Can a stale receipt or an earlier attempt still supply permission or a title?
- [Recovery](#recovery) Can a failed site request be retried when the catalog already contains the correct release?

## Where does authority change hands?

![A signed build enters the catalog through a receipt. Progress and retirement reach the same writer without a binary. The writer requests Pages after applying the catalog decision.](illustrations/installer-ownership.svg)

Arrows show data and requests. A successful build flows from 04a to 04. The publisher already produces the receipt, so we could build the consumer first. Setup and the other sites are omitted.

Before 04 [the GitHub client](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_update_feed.py#L264-L340) chose the previous release, edited channels, handled conflicts and requested Pages. Moving that class intact would still have required a GitHub client to exercise retirement. These responsibilities now have separate owners.

| Owner | Input and result |
| --- | --- |
| [Distribution policy](../../Tools/InstallerKit/distribution_policy.py) | Observed event, branch and PR facts → select a plan or decide whether the current action may proceed. Callers own fetching, credentials and waits. |
| [Catalog manager](../../Tools/InstallerKit/catalog_manager.py) | Current catalog and app/channel → previous accepted release. Catalog plus an authorized release, status, cleanup or retirement → next catalog and whether an unchanged result still needs a site request. |
| [Git history](../../Tools/InstallerKit/git_history.py) | Repository, optional previous SHA and verified source SHA → base, ancestry result and commit IDs and subjects. No knowledge of apps, channels or GitHub Releases. |
| [Catalog writer](../../Tools/InstallerKit/catalog_writer.py) | Run one attempt against a loaded revision. Supply the checked title, time, registration and Git result when needed. Decide whether to stop, save then request Pages, or request Pages without a write. |
| [GitHub access](../../Tools/InstallerKit/github_catalog.py) | Load a catalog and its revision, conditionally store a replacement or report a conflict. Send the existing Pages request separately. No eligibility or release selection. |

These are ordinary functions and modules behind the two commands. Keep the [03 package](03-installer-handoff.md#one-catalog-two-outputs) responsible for shared validation, public files and website inputs. The writer never renders a site or selects companion products.

## Which release is the comparison based on?

Suppose Where build 100 is available on `pr-42`. When 102 arrives, [the result depends on 101](README.md#what-determines-the-release-notes).

| Outcome of 101 | Notes for 102 on the website and in the native build browser | Update offered to a device running 100 |
| --- | --- | --- |
| Accepted | Changes since 101 | Changes from 100 through 101 and 102 |
| Failed | Changes since 100 | The same complete range from 100 to 102 |

Now suppose the writer compares 102 with 100, but GitHub rejects the save because the catalog changed. After reload, 101 is present. Keeping the first comparison would give 102 the wrong base. Discard those notes, recheck permission and compare 102 with 101. We injected this case to test recovery. Requests for the same channel normally run in sequence.

Use the most recent accepted release of that app and channel, ordered by run and attempt. Ignore progress and sibling channels. Compare actual source revisions. GitHub release tags can point to trusted main even for PR builds. Preserve repository-wide commit subjects and IDs. The [native updater](../../Apple/Shared/InstallerKit/Sources/UpdateCatalog.swift#L224-L256) combines connected ranges. If a base is missing or history was rewritten, preserve the existing incomplete-history signal.

## Which PR response authorizes a write?

A receipt cannot authorize a catalog write. Before 04 [the writer checked the PR](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L305-L335) after loading the catalog. It [read the PR again for its title](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L364-L378) but ignored the rest of that response.

In [the earlier replay](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/04-tools-and-delivery.md#which-pr-response-authorizes-a-write) that second response had lost the label and the writer still sent the update. [The writer](../../Tools/InstallerKit/catalog_writer.py) now validates the title from the final approved response. It never trusts the receipt for that title.

Illustrative example with the same PR and timing in both designs.

| Moment | Before 04 | After 04 |
| --- | --- | --- |
| PR is eligible with title A | Approve | Approve and retain title A |
| Label disappears and title becomes B | Read again for the title, ignore the missing label | No further read on this attempt |
| Catalog accepts the write | May publish with title B | May publish with title A |

**The write can still win that race.** This change keeps the facts consistent. It cannot make checking the PR and writing the catalog atomic. A conflict forces a fresh check. Retirement removes install actions and manifests on the next successful InstallerKit deployment. Historical releases remain available.

### Which checks differ by caller?

| Caller | Rule to preserve |
| --- | --- |
| [Setup](../../Tools/InstallerKit/installer_setup.py) | Can add a missing label. Preserve the checks for an open same-repository PR, its exact head, mergeability and subsequent removal of an observed label. |
| [Planner](../../Tools/InstallerKit/installer_distribution.py), archive, finish and publication | An open same-repository PR needs the full label set to include `installable`, the planned head and confirmed mergeability. For main, verify the planned SHA against main. Recheck before upload and separately before advertising the result. |
| [Catalog writer](../../Tools/InstallerKit/catalog_writer.py) reporting progress | Check eligibility and head for a PR or the head for main. Progress needs no mergeability verdict and grants no install. Clear only matching superseded main progress. |
| Retirement | A same-repository PR event may select retirement even during a merge conflict. Check that the PR is still ineligible on every attempt. Stop on restored eligibility. The `retire` command covers every app on that PR. An existing `finish --app` retirement receipt covers only the named app. |

A manual request for an ineligible PR fails. It cannot select retirement. Carry the original `--source-sha` through completion. Preserve per-channel serialization, per-app output, run and attempt ordering and the per-app receipt path for in-flight callers.

## Steps

Move helpers, callers and affected tests together in each commit. From the repository root first record the current main and proposed SHAs, compare [the callers](03-installer-handoff.md#which-callers-must-keep-working) and reproduce [the baseline](README.md#what-determines-the-release-notes) with fake providers.

### 1. Separate decisions from observations

Extract plan values, event selection, eligibility and freshness from [distribution](../../Tools/InstallerKit/installer_distribution.py) into a standard-library-only policy module under [Tools/InstallerKit](../../Tools/InstallerKit/). Move live checks and source tree lookup alongside it. Keep the authenticated fetch beside [GitHub transport](../../Tools/InstallerKit/github_api.py). Update both commands, [CircleCI controller](../../Tools/InstallerKit/circleci_distribution.py), [archive](../../Tools/InstallerKit/circleci_archive.py) and setup together. Keep the archive's public fetch.

Recheck eligibility and SHA after every mergeability wait of 2, 4, 8 and 16 seconds. Preserve distinct conflict, malformed state and timeout errors. Pass the final approved observation through to the release builder on that attempt. Only a PR release needs a title. Verify the feed command with distribution unavailable.

### 2. Separate the catalog rules from Git and GitHub

Start with [`apply_change` and its helpers](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_update_feed.py#L36-L148). Give the manager both the existing per-app edits and whole-PR retirement. Keep build ordering, status precedence, the 100-release limit per channel, bundle identity and the rules for retrying an unchanged result together. Reuse [the catalog definitions](../../Tools/InstallerKit/Catalog/src/installer_catalog/catalog.py). Pass values directly. A failed eligibility check stops before an edit. An eligible build can be too old to change a channel and still need a [site request](#recovery).

Extract [`changes_since`](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_update_feed.py#L151-L187) as a Git operation using revisions. The writer supplies its result to the manager. No process, clock, registration lookup or network call belongs in the edit. Test both pieces independently.

### 3. Route every change through the same writer

Keep storage to reads and conditional writes. Move the retry loop out of the client. The receipt, status and clear commands and `installer_distribution retire` use the same writer. Preserve branch creation, size checks and the five-attempt limit. After a 409 or 422 reload and check again. Discard the whole earlier decision, including its title, predecessor and notes. Other errors still fail.

Keep read access for the planner's retirement lookup, the `finish` check for a newer build before upload and [Pages](../../Tools/InstallerKit/installer_update_site.py). The writer must check ordering again when applying a release. Move `build_id` beside `build_order` in [the installation adapter](../../Tools/InstallerKit/installer_installation.py) and update both commands and the archive. The archive can still reach distribution's IPA validator until 04a.

### 4. Prove the command boundaries

Run `installer_distribution finish --app where --receipt …` with a synthetic IPA. Pass the receipt file unchanged to `installer_update_feed --receipt …`. The [`finish` command](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_distribution.py#L524-L529) adds the run and attempt. Calling the helper alone would miss this handoff.

Keep [the module-entry retirement test](../../Tools/InstallerKit/Tests/test_installer_distribution.py). Execute as `__main__` to catch plan type identity errors. Patch transports so the commands exercise the actual decisions and edits. Document the real handoffs and remaining IPA dependency in the [tool README](../../Tools/InstallerKit/README.md#publication-contract).

## How can we tell the cycle is gone?

At [`0e16e721d`](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/04-tools-and-delivery.md#how-can-we-tell-the-cycle-is-gone), [distribution](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_distribution.py#L334-L338) imports the feed at lines 335, 445 and 471. [The feed](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L282-L286) imports distribution at 283, 344, 408 and 451. The same seven imports remained at the start of 04. Both commands now use the [shared modules](#where-does-authority-change-hands).

![Before 04, distribution imported the feed command in three places and the feed command imported distribution in four. After 04, neither imports the other.](illustrations/installer-imports.svg)

We set the other command's fully qualified name to `None` in `sys.modules` before importing each command in a fresh `/usr/bin/python3 -B -S` process. Before 04 both imports succeeded, but a skipped plan and an absent receipt each failed with `ModuleNotFoundError`. [The retained tests](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) now run both no-ops and the paths that write. A green `--help` alone missed all seven imports.

## Acceptance and verification

Work from the proposed checkout root with temporary files, dummy tokens and fake transports. In [the retained suite](../../Tools/InstallerKit/Tests/), use `sys.executable` with `-B -S` for the Python probes. This keeps them portable. For the policy alone, add `-I` and expose only a temporary copy of that module.

| Requirement | Check and expected result |
| --- | --- |
| R-06, R-12 | Run the policy decisions above without checkout imports, resource reads, environment lookups, sleeps or network calls. A restored command import must fail. |
| R-07, R-12 | In fresh processes block the other command before startup as above. Exercise `plan`, `finish` and `retire` on one side and receipt, status and clear on the other. Include the skipped plan and missing receipt. Remove a required receipt field and require rejection before a write. |
| R-12, R-13 | Using [the catalog fixtures](../../Tools/InstallerKit/Tests/Support/catalog_fixtures.py), give the manager a catalog and plain values. Block Git, files, clock and network access during the edit. A successful 102 preserves pending 103. Failed 103 preserves 102. The input stays unchanged. |
| R-09, R-13 | Start two apps on PR 42. A Where retirement receipt retires only Where. From the same starting point `retire` must clear both apps’ progress and availability, even if one app was disabled or removed. Keep history and other channels. |
| R-09, R-13 | In a temporary Git repository compare connected revisions, a first release, a missing base and rewritten history. Pair the real Git result with the [100–102 cases](README.md#what-determines-the-release-notes). Add newer releases with different commits to Where’s `main` and another app’s `pr-42`. Require exact bases and commits for Where on `pr-42` before and after a conflict. Keep the reviewed public example unchanged. |
| R-03, R-09 | Lose the label during signing or after upload. At finish expect no stale upload. At the writer expect no stale catalog write or dispatch. For immediate approval require one PR read and use its validated title. Reject an extra title lookup. Check again after every polling delay. |
| R-03, R-09 | Approve title A, reject the write with 409 or 422, then return a missing label on the first PR read after reload. Expect one rejected write and no dispatch. Repeat with continued eligibility and title B. Keep a concurrent sibling edit and publish B. A missing or invalid title on retry must fail before another write or dispatch, even with a valid earlier title. |
| R-03, R-09 | Exercise manual and event paths, stale SHA, conflict, unknown mergeability, superseded attempts, failed replacement, relabel during retirement and a missed retirement dispatch. Check every eligible main app, prior working releases, exact manifests, preserved history and sibling channels. Recover the dispatch on the same workflow run without uploading another IPA. |
| R-03, R-13 | Run the [two commands](#4-prove-the-command-boundaries) with a fake release service and no signing or upload code available to the writer. Check the new release, exact manifest, public feed and dispatch. Exercise each [recovery case](#recovery). Verify writes and site requests separately. |

### Which other callers must work in isolation?

For R-07 and R-12, test the real entry points with fake providers. Exclude modules from the temporary checkout or block them in the interpreter running the command. A block in the parent test process cannot constrain a subprocess.

| Caller and existing fixture | Withhold | Expected result |
| --- | --- | --- |
| [`./signing setup --app throw --pr 295 --dry-run`](../../Tools/InstallerKit/Tests/test_installer_setup.py) | Distribution and feed commands | Check registration and source, then exit without refresh or mutation. |
| [Pages with `--published-catalog`](../../Tools/InstallerKit/Tests/test_installer_update_site.py) | Distribution and feed commands | Read the fake published catalog and stage the expected files. |
| [Archive preparation](../../Tools/InstallerKit/Tests/test_circleci_archive.py) | Feed command | Check out the exact eligible source. Reject a stale PR. |
| [CircleCI handoff](../../Tools/InstallerKit/Tests/test_circleci_distribution.py) | Feed command | Accept the matching artifact. Reject an unexpected supersession marker. |

Run these checks at the root. Verify the new tests appear in the inventory and the [workflow guards](../../Tools/CI/Tests/test_ci_workflows.py) still enforce the matrix, permissions and handoff.

```sh
python3 -B -m Tools.Testing.tool_tests --group InstallerKit --list
python3 -B -m Tools.Testing.tool_tests --group InstallerKit
python3 -B -m Tools.InstallerKit.catalog_project test
python3 -B -m unittest Tools.CI.Tests.test_ci_workflows
mise exec -- npm run lint
```

On macOS repeat the isolation cases on system Python 3.9 alongside [03's startup probes](experiments.md#can-the-controller-still-start). Run both [unsigned preflights](03-installer-handoff.md#acceptance-and-verification) on the exact proposed source. All must pass. In a disposable copy restore one function-local import in each direction separately and confirm the corresponding test fails. Discard that copy.

## Context and constraints

Follow [InstallerKit's contract](../../Tools/InstallerKit/AGENTS.md), [tool rules](../../Tools/AGENTS.md), [test design](../../.agents/references/test-design.md) and [running tests](../../.agents/skills/running-tests/SKILL.md). Preserve [planning and retirement](../../.github/workflows/installer-distribution.yml), [per-app publication](../../.github/workflows/installer-distribute-app.yml) and [CircleCI](../../.circleci/config.yml) flags, outputs, error exits and queue boundaries. Keep system Python 3.9 startup before mise and [03's installed catalog](03-installer-handoff.md#one-catalog-two-outputs) separate. Reopen [Q-10](README.md#questions-and-resolutions) before removing a deployed interface.

## Recovery

If a check fails during the refactor, restore each helper and its callers together to the last passing step. Use new temporary catalogs for replays. No persisted schema or workflow migration is required.

Keep the following outcomes distinct. Use a fake GitHub transport and the [existing failure reporter](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/.github/workflows/installer-distribute-app.yml#L139-L166).

| What happened | Expected recovery |
| --- | --- |
| The head changed or the PR lost its label | Reject that publication. No catalog edit or site request. |
| 102 is active and the same head is eligible | With unchanged registration, replay a 101 receipt, a duplicate 102 and failed reports for 101 and 102 separately. Each leaves 102 intact and requests Pages once without a write. |
| A superseded main run has no more progress to clear | [Retry the site request](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_update_feed.py#L51-L58) only after attempt one, on an existing channel with no status and no equal or newer release. |
| Catalog write failed before saving 102 | The previous release stays available. Record failure only if that attempt is still applicable. Retry publication with fresh checks. |
| 102 was saved but the Pages request failed | Failure reporting cannot demote 102. Repeat the request without rewriting an unchanged catalog or issuing a new binary. |
| Retirement was saved but dispatch was lost | Preserve same-run retry detection. Recheck live eligibility before requesting Pages again. An old empty channel alone does not justify another request. |

The receipt is temporary within a job. A job retry may reverify the release. No new durable receipt store is needed. Check the [PR 714 replay](experiments.md#what-survives-retirement) for retained history and the same-app main fallback.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) need a release catalog they can change without signing a build. [R-03, R-06, R-07, R-09, R-12 and R-13](README.md#requirements) cover authority, launch paths, retained history, isolation and ownership.

## Not required and explicitly avoided

Apply [X-01–03](README.md#not-required-and-explicitly-avoided). Review the diff for changes to signing, secrets, workflows, public schemas, URL paths or test selection. Expect none. No new package, generic dependency scanner, release protocol or provider migration. Verification never signs, publishes or deploys.

## Decisions and revisions

December 25, 2026. [Q-23](README.md#questions-and-resolutions) targeted the circular imports. [Q-24](README.md#why-start-with-the-catalog) moves the stopping point to the catalog and site request. Scripted responses test the existing ordering. No InstallerKit model owns these operations. Reassess protocol modeling if retries or serialization change.

## Progress and execution record

- [x] Separate observed facts from decisions.
- [x] Exercise catalog edits in memory and Git history independently.
- [x] Verify the single writer.
- [x] Prove the command boundaries.
- [x] Review and publish the implementation.

### Starting point

December 25, 2026. The owner requested 04 on [#820](https://github.com/kyleve/Stuff/pull/820) under revision `eae07cfa-0c71-406a-8ca8-e2f4b21b1bc5`. No outstanding feedback on either PR at 21:48 UTC. Compared [main](https://github.com/kyleve/Stuff/tree/04ee600398a170de52c5b326573f2a8fbb910a63) with [the proposed checkout](https://github.com/kyleve/Stuff/tree/d8e56953f7b2b3ec195ae0a2a1eab7af7e59c735). The stack changes the planner's runner and the Pages bootstrap. The deployed command names, arguments and receipt handoff still apply.

Replayed [the receipt and history cases](README.md#what-determines-the-release-notes) on Python 3.9.6 with local Git and fake services. Confirmed both blocked imports, the extra PR read, both conflict codes, both retirement scopes and different outcomes for a failed write and a failed Pages request. The [baseline suites](#which-other-callers-must-work-in-isolation) passed 196 Python, 26 Ruby, 11 installed and 12 workflow cases. All 12 startup probes and 39 system Python cases passed.

### 1. Distribution policy

Shared the [decisions](../../Tools/InstallerKit/distribution_policy.py) and [live checks](../../Tools/InstallerKit/distribution_checks.py). PR titles now come from the approved observation on that attempt. The feed no longer imports the distribution command. Setup can still add the first label. A progress update can still proceed before mergeability resolves.

The [InstallerKit and workflow commands](#which-other-callers-must-work-in-isolation) passed 199 Python, 26 Ruby, 11 installed and 12 workflow tests. System Python passed the 12 probes and 41 compatibility tests. With `-I -B -S` the policy ran alone. With `-B -S` the title and conflict checks passed with distribution blocked. The real setup dry run also passed with both commands absent. Ruff passed.

### 2. Catalog decisions and source history

The [manager](../../Tools/InstallerKit/catalog_manager.py) receives app metadata, the current catalog and a change. Returning a catalog requests a refresh, even if its bytes are unchanged. Returning `None` stops. [Git history](../../Tools/InstallerKit/git_history.py) takes just two revisions. Local Git tests reproduced the 100–102 results with newer sibling releases present. Both 409 and 422 changed the comparison base on retry.

We compared the per-app decisions with `GitHubUpdateFeed.save` at `d8e56953f` using the [fake provider](../../Tools/InstallerKit/Tests/Support/catalog_fixtures.py). In 32 sequences of 100 synthetic changes (seed 42) across two apps and three channels, all catalogs and requested effects matched. There were 996 writes with refresh, 1,965 refreshes without a write and 239 stops. This sample covers edits after permission checks.

The same commands passed 201 Python, 26 Ruby, 11 installed and 12 workflow tests, 12 startup probes and Ruff. Including [the catalog](../../Tools/InstallerKit/Tests/test_catalog_manager.py), [history](../../Tools/InstallerKit/Tests/test_release_history.py) and [policy isolation](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) in the system Python run gave 44 cases.

### 3. One writer

[The writer](../../Tools/InstallerKit/catalog_writer.py) now owns retries for releases, progress, cleanup and both kinds of retirement. [The GitHub client](../../Tools/InstallerKit/github_catalog.py) reports a conflict only for a conditional save. Pages, the planner and the pre-upload check can read the catalog directly.

[Recovery tests](../../Tools/InstallerKit/Tests/test_catalog_writer.py) counted rejected writes and site requests separately. Five conflicts stopped with an error and no dispatch. A 503 during save left 101 available with a failure report for 102. A 409 from Pages after saving 102 propagated immediately. The failure report for that run requested Pages again without rewriting 102.

The same commands passed 210 Python, 26 Ruby, 11 installed and 12 workflow tests, 12 startup probes and Ruff. Including the new writer cases gave 52 system Python tests.

**First publication.** Review found an older failure path. A PR that lost its label before the first progress report could create the branch and leave it without `updates.json`. The next Pages read then failed. We reproduced the unwanted `POST git/refs` and failed read. [The regression test](../../Tools/InstallerKit/Tests/test_catalog_writer.py) now sees only reads and a valid empty catalog. Only a first conditional save can create a branch. The same checks passed with 211 Python and 53 system Python cases.

### 4. Command boundaries

[The handoff test](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) passed the exact file from `finish` to the feed command. A missing run failed before any GitHub request. Removing the label after upload caused no write or dispatch. With approval, the same bytes produced one write, one site request and matching `updates.json` and `manifests/where/pr-42/2-1.plist`. [The retirement test](../../Tools/InstallerKit/Tests/test_installer_distribution.py) checked per-app and whole-PR scope from the same two-app catalog.

[The child process](../../Tools/InstallerKit/Tests/Support/isolated_command.py) blocks the other command before import. The writer also ran without the upload and signing modules. Setup ran without either command on disk. Pages loaded an existing published catalog without either command. The archive and CircleCI handoff ran without the feed command. The archive prepared only the approved source, using unauthenticated reads.

Python's syntax tree showed seven imports between the commands at `d8e56953f` and zero after 04. In a disposable checkout, restoring an import on each no-op path and each half of publication broke the corresponding test. So did importing upload code from the writer or a command from the standalone policy. Restoring the files passed. We discarded the copy.

The [required checks](#which-other-callers-must-work-in-isolation) passed 216 discovered Python, 26 Ruby, 11 installed and 12 workflow tests. System Python 3.9.6 passed 12 startup probes and 140 cases including setup and both CircleCI suites. Lint, eight lint guards, 27 CircleCI tests and guidance sync passed.

### Review and verification

**Manual PR dispatch.** The first extraction still returned a main publication for a manual PR. Both callers replaced it, so their successful results concealed the wrong intermediate decision. [The policy](../../Tools/InstallerKit/distribution_policy.py) now returns the unresolved PR number. Planning checks that PR. Completion requires the planned SHA. Setup checks the registered directory at a revision without constructing a publication. The standalone policy test distinguishes the two SHAs. All 88 system Python policy, setup, isolation and CircleCI cases passed.

**Release input.** Passing a serialized failure report to the first manager could activate a channel. The commands used typed progress already. [The manager](../../Tools/InstallerKit/catalog_manager.py) now accepts only an explicit `Release` for activation and rejects a bare dictionary. The writer asks for history by revision, leaving process execution to Git. The regression and 49 related tests passed on system Python. Repeating the 3,200 valid changes gave exactly the same outcomes.

**First-save ordering.** Deferring creation also deferred reading the branch base. That could read a newer main after approving an older build. A concurrent branch creation could also invalidate approval before the first file existed. Both [injected cases](../../Tools/InstallerKit/Tests/test_catalog_writer.py) first sent a stale write. [Storage](../../Tools/InstallerKit/github_catalog.py) now reads the base before the live check, creates the branch only for an approved save and reports a confirmed creation conflict to the writer for a full retry. All 52 targeted system Python cases passed. Creation and the first file save remain separate. An interruption between them leaves Pages closed to updates until a writer restores the file.

**Numeric limits.** A synthetic run of `2**64` could reach storage before the installed producer rejected it. The writer now uses [the existing native and display limits](../../Tools/InstallerKit/Catalog/src/installer_catalog/installation.py) before saving. [Tests](../../Tools/InstallerKit/Tests/test_catalog_writer.py) rejected oversized run IDs, attempts and displayed sizes without a write. Retirement still removed oversized progress from a legacy catalog. The installed suite accepted the largest native ID in the feed and the largest JavaScript safe integer on the website. All 11 installed and 98 targeted system Python tests passed.

Applying that check during ordering initially blocked a valid main release after an older failed run had an oversized attempt. [The regression](../../Tools/InstallerKit/Tests/test_catalog_manager.py) failed for both new progress and publication. We now compare run and attempt as integers, check new records on entry and validate every retained ID before serving the feed. In the replay each repair saved once, requested Pages once and preserved the previous release.

**Independent review.** Architecture, lifecycle, correctness, test design, simplicity and readability reviews covered the new owners and the callers on the stack above [#819](https://github.com/kyleve/Stuff/pull/819). Early fakes accepted an upload for the wrong revision or channel, a save on the wrong branch and a request for the wrong Pages ref. After we tightened the assertions, [the tests](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) caught all four substitutions and an import hidden in archive preparation. The manual source, first-save and recovery fixes were rechecked with fake services.

### Final checks

December 25. [#820](https://github.com/kyleve/Stuff/pull/820) contains the [implementation](https://github.com/kyleve/Stuff/commit/b7fa565cf8e9b563823e9d26036cd0013294b6ed) above the unchanged #819. This upper PR passed [lint and web checks](https://github.com/kyleve/Stuff/actions/runs/51859275488) and [distribution planning](https://github.com/kyleve/Stuff/actions/runs/51859270849). The [run-all policy](01-run-every-test.md) covers the bottom PR and main.

- `python3 -B -m Tools.Testing.tool_tests` passed 623 Python and 157 Ruby tests. The [scoped checks](#which-other-callers-must-work-in-isolation) passed 222 Python, 26 Ruby, 11 installed catalog and 12 workflow tests. All 12 pre-mise startup probes and 146 system Python cases passed. Lint, eight lint guards, 27 CircleCI cases and guidance sync passed.
- After `./ide --no-open`, the [unsigned checks](03-installer-handoff.md#acceptance-and-verification) used controllers from `04ee60039` and `b7fa565cf` against that same proposed source. Both found Where, WhereShareExtension and WhereWidgets. Optional Throw and Mr Review sources were absent. No live signing, release or deployment took place.
- `./test InstallerKitTests InstallerKitUITests InstallerKitUISnapshotTests ToolsSnapshotTests --no-generate --record never --review` passed 76 unit and six snapshot tests. The 12 embedded pages matched [the original digest](experiments.md#can-the-installer-site-consume-an-artifact). On repeat the iPad index difference fell from 40,771 pixels to nine. All six differing captures passed with a maximum channel difference of three. No references changed.

### What did the split cost?

The commands shrank from 1,044 lines together to 418. Across all of 04, Python outside tests grew by 166 lines relative to `d8e56953f` and tests grew by 1,111 lines. These tests run commands in separate interpreters, simulate failures and check real Git history. Keep these tests close to InstallerKit. The [inventory](inventory.md#what-is-actually-tangled) found more file pairs and no remaining literal Python import cycle. It cannot identify every runtime input or justify a skip.

We can now test a catalog change without a signed binary. Keep the existing receipt for [04a](04a-signing-and-publication.md). Its remaining question is how to verify an IPA without giving the archive code access to the uploader. The live PR check and the GitHub write still happen separately. Retirement withdraws the offer on the next successful deployment. Existing downloads remain accessible.

## Resume point

04 is complete on [#820](https://github.com/kyleve/Stuff/pull/820). At completion, 04a was an outline. See [04a’s current status](04a-signing-and-publication.md#refinement-trigger-and-resume-point) for the next step. Reuse [the receipt test](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) when reviewing the IPA handoff.
