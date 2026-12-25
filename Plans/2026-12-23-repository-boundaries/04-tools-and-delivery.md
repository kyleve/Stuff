# 04 · Break the InstallerKit distribution cycle

- Status: ready
- Depends on: [03 · Installer handoff](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Deliverable

A maintainer removes `installable` from a PR while CircleCI is signing a build. When the build arrives, the controller checks the PR again and discards the stale result. If the IPA was already uploaded, the catalog writer has its own chance to stop the install from being advertised.

Both commands need the same rule for recognizing an eligible PR. Today they import one another. The writer also combines permission from one PR response with a title from a second, possibly ineligible response. Share the rule, run the commands independently and use one checked response for both permission and title. Keep the commands, release formats and URLs stable. Stop there and review the result before [04a](04a-signing-and-publication.md).

## Review focus

- [Which PR response authorizes a write?](#which-pr-response-authorizes-a-write) Can a stale receipt or an earlier retry supply a title or permission after the PR changes?
- [Where does authority change hands?](#where-does-authority-change-hands) Which callers need a stronger check than status reporting? Requiring the label everywhere would prevent setup from adding it.
- [How can we tell the cycle is gone?](#how-can-we-tell-the-cycle-is-gone) Would restoring a delayed import break a test even if both commands still start?

## Which PR response authorizes a write?

A **receipt** records the published build, its app, source commit and release URLs. It cannot authorize a catalog write. Today [the writer checks the PR](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L305-L335) after loading the catalog. It [reads the PR again for its title](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L364-L378) but ignores the rest of that response.

We replayed Where's `pr-42` receipt against the real writer with fake GitHub responses on Python 3.9.6 at `0e16e721d`. Each row starts with the same receipt and an empty catalog.

| PR responses in order | Catalog writes attempted | Pages requests |
| --- | ---: | ---: |
| Eligible, still eligible | 1 | 1 |
| Eligible, label gone on the title read | **1** | **1** |
| Label already gone on the first read | 0 | 0 |
| Eligible twice, write rejected with 409 or 422, label gone on retry | 1 rejected | 0 |

**Proposed rule.** After each catalog load, read live state. If mergeability is pending, wait and check again. Use the final approved response for the title too. Never trust a receipt title. If the write conflicts, discard the decision and title, reload the catalog and start over. Keep the five-attempt limit. A newly observed missing label, closure or changed head stops publication.

Consider the second row above. In this illustration the same person removes the label and edits the title between approval and the write.

| Moment | Today | Proposed in 04 |
| --- | --- | --- |
| PR is eligible with title A | Approve | Approve and retain title A |
| Label disappears and title becomes B | Read again for the title, ignore the missing label | No further read on this attempt |
| Catalog accepts the write | May publish with title B | May publish with title A |

**The write can still win that race.** This change keeps the facts consistent. It cannot make checking the PR and writing the catalog atomic. A conflict forces a fresh check. Retirement removes install actions and manifests on the next successful InstallerKit deployment. Historical releases remain available.

## Where does authority change hands?

![Existing commands import one another in seven places. The proposal removes both directions and shares decisions, live checks and catalog operations.](illustrations/installer-imports.svg)

Arrows show imports between the two existing commands and their proposed shared code. Counts are import statements, including those inside functions. The drawing omits other callers and the release service. The commands still exchange a receipt through the workflow. The change removes their need to import one another.

| Caller | Rule to preserve |
| --- | --- |
| [Setup](../../Tools/InstallerKit/installer_setup.py) | Can add a missing label. Preserve the checks for an open same-repository PR, its exact head, mergeability and subsequent removal of an observed label. |
| [Planner](../../Tools/InstallerKit/installer_distribution.py), archive, finish and publication | An open same-repository PR needs the full label set to include `installable`, the planned head and confirmed mergeability. For main, verify the planned SHA against main. Recheck before upload and separately before advertising the result. |
| [Feed writer](../../Tools/InstallerKit/installer_update_feed.py) reporting progress | Check eligibility and head for a PR or the head for main. Progress needs no mergeability verdict and grants no install. Clear only matching superseded main progress. |
| Retirement | A same-repository PR event may select retirement even during a merge conflict. Check that the PR is still ineligible on every attempt. Stop on restored eligibility. Cover all apps for that PR, including disabled and removed ones. |

A manual request for an ineligible PR fails. It cannot select retirement. Carry the original `--source-sha` through completion. Preserve per-channel serialization, per-app output, run and attempt ordering and the existing per-app receipt path for in-flight callers.

## How can we tell the cycle is gone?

At the same revision, [distribution](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_distribution.py#L334-L338) imports the feed at lines 335, 445 and 471. [The feed](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L282-L286) imports distribution at 283, 344, 408 and 451. Moving only `eligible` would leave the cycle through live checks, authenticated fetch and catalog operations.

We set the other command's fully qualified name to `None` in `sys.modules` before importing each command in a fresh `/usr/bin/python3 -B -S` process. Both imports succeeded. A skipped plan and an absent receipt each failed with `ModuleNotFoundError`. Keep that inexpensive test, then exercise the paths that actually write through fake providers. A green `--help` alone misses every one of these imports.

## Steps

Move each helper, its callers and the tests that patch it in the same commit. Use the existing command names throughout.

### 1. Pin the existing behavior

From the repository root, compare [the callers](03-installer-handoff.md#which-callers-must-keep-working) on current main and the proposed revision. Record both SHAs. Reproduce the [receipt cases](#which-pr-response-authorizes-a-write) with [the existing fixture and fake transport](../../Tools/InstallerKit/Tests/test_installer_update_feed.py). Keep today's successful paths, stale first read and conflict cases green. Demonstrate the contradictory read before replacing it in step 2.

### 2. Let the writer check a PR without importing distribution

Under [Tools/InstallerKit](../../Tools/InstallerKit/), extract plan values, event selection, eligibility and decisions on observed facts into `distribution_policy.py`. It uses only values and the standard library. Move live reads, source tree lookup and polling into `distribution_checks.py`. Use the caller's fetch function. Keep the authenticated fetch beside [GitHub transport](../../Tools/InstallerKit/github_api.py) and pass it only from trusted commands.

Update both commands, the [CircleCI controller](../../Tools/InstallerKit/circleci_distribution.py), [archive](../../Tools/InstallerKit/circleci_archive.py) and setup together. Keep the archive's public fetch. Check eligibility and SHA after each wait of 2, 4, 8 and 16 seconds. Preserve distinct errors for conflict, malformed state and timeout.

[A yes or no from the live check](https://github.com/kyleve/Stuff/blob/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit/installer_update_feed.py#L264-L280) loses the title. Pass the approved response directly to the release builder for this attempt. Only a PR release needs its title. Never cache it across retries. Make a stale decision stop the attempt before building the edit. Keep an explicit retirement distinct from stopping. Verify the writer with distribution blocked, including retries and the absent receipt.

### 3. Let distribution read and retire channels without importing the writer

Extract `GitHubUpdateFeed` and its catalog operations into `catalog_store.py`. Let callers supply the check to run after each load, including retirement. Keep eligibility, release upload and argument parsing out of storage. Switch both commands and the [Pages reader](../../Tools/InstallerKit/installer_update_site.py) together.

Use [the existing installation adapter](../../Tools/InstallerKit/installer_installation.py) for `build_order` and move `build_id` there. Update both commands and the archive. The archive can keep using distribution's IPA validation until [04a](04a-signing-and-publication.md). Verify distribution with the writer blocked. No shared code imports either command.

### 4. Prove both entry points

Run the acceptance checks below. Patch the actual transport so the real command, policy and catalog operations run together. Preserve the [module-entry retirement test](../../Tools/InstallerKit/Tests/test_installer_distribution.py) so execution as `__main__` cannot introduce an incompatible second plan type. Document ownership and the remaining IPA dependency in the [tool README](../../Tools/InstallerKit/README.md#publication-contract).

## Acceptance and verification

Work from the proposed checkout root with temporary files, dummy tokens and fake transports. In [the retained suite](../../Tools/InstallerKit/Tests/), use `sys.executable` with `-B -S` for the Python probes. This keeps them portable. For the policy alone, add `-I` and expose only a temporary copy of that module.

| Requirement | Check and expected result |
| --- | --- |
| R-06, R-12 | Run the policy decisions above without checkout imports, resource reads, environment lookups, sleeps or network calls. A restored command import must fail. |
| R-07, R-12 | In fresh processes block the other command before startup as above. Exercise `plan`, `finish` and `retire` on one side and receipt, status and clear on the other. Include the skipped plan and missing receipt. Remove a required receipt field and require rejection before a write. |
| R-03, R-09 | Lose the label during signing or after upload. At finish expect no stale upload. At the writer expect no stale catalog write or dispatch. For immediate approval require one PR read and use its validated title. Reject an extra title lookup. Check again after every polling delay. |
| R-03, R-09 | Approve title A, reject the write with 409 or 422, then return a missing label on the first PR read after reload. Expect one rejected write and no dispatch. Repeat with continued eligibility and title B. Keep a concurrent sibling edit and publish B. A missing or invalid title on retry must fail before another write or dispatch, even with a valid earlier title. |
| R-03, R-09 | Exercise manual and event paths, stale SHA, conflict, unknown mergeability, superseded attempts, failed replacement, relabel during retirement and a missed retirement dispatch. Check every eligible main app, prior working releases, exact manifests, preserved history and sibling channels. Recover the dispatch on the same workflow run without uploading another IPA. |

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

Keep each caller working at every commit. If isolation or parity fails, stop at the last passing step, restore the affected imports together and repeat the failing case. Use fresh temporary catalogs for replays. No stored data or workflow migration is needed.

## User stories and requirements

[US-02 and US-03](README.md#user-stories) need stable publication and independently testable tools. [R-03, R-06, R-07, R-09 and R-12](README.md#requirements) cover their authority, launch paths, retained catalog and isolation checks.

## Not required and explicitly avoided

Apply [X-01–03](README.md#not-required-and-explicitly-avoided). Review the diff for changes to signing, secrets, workflows, public schemas, URL paths or test selection. Expect none. No new package, generic dependency scanner, release protocol or provider migration. Verification never signs, publishes or deploys.

## Decisions and revisions

December 25, 2026. [Q-23](README.md#questions-and-resolutions) narrows the original outline to this cycle. Use ordinary modules because both commands run in the trusted checkout before installation. Scripted responses cover the unchanged retry order. Reconsider modeling if coordination changes. [04a](04a-signing-and-publication.md) retains the wider work.

## Progress and execution record

- [ ] Characterize the calls and stale receipt.
- [ ] Separate decisions, live checks and catalog operations.
- [ ] Verify both commands and all retained callers.
- [ ] Review and publish the implementation.

## Resume point

No implementation started. After authorization, begin with step 1. The observations above describe the existing code only.
