# 02 — Move the three npm workspaces under Web

- Status: complete
- Depends on: [01 · Explain ownership](01-explain-ownership.md)
- Shared context: [Overview](README.md)

## Summary

The three npm workspaces were scattered across a Swift library, a Python tool and the repository root.

1. **Find all three npm workspaces under `Web/` and keep using the same scripts.**
2. **Preserve install links, artifact names and test consumers.** Installer HTML still feeds native snapshots.

## Migration order

Move one site at a time with its callers, tests and documentation. Each commit must work from a clean checkout. Use the first move to verify the migration method before moving the site that feeds native snapshots.

| Order | Source | Destination | Distinct dependency |
| --- | --- | --- | --- |
| 1 | `SubwayMosaic/` | `Web/SubwayMosaic/` | Editor screenshots use Git LFS and the Pages build uses a subpath |
| 2 | `Shared/Flyover/Web/` | `Web/Flyover/` | The Flyover command builds the shell and browser tests use its assets |
| 3 | `Tools/InstallerKit/Site/` | `Web/InstallerKit/` | Production HTML feeds `ToolsSnapshotTests` and the builder cache |

## How it works

The [root npm workspace](../../package.json) already knows which directories are sites. Derive the workspace identity and declared scripts from metadata. Keep the existing public workspace names. Resolve build and fixture inputs through the same registration wherever possible. A common parent cannot justify an iOS skip.

### Why the cache needs a regression test

[The cache key](../../.circleci/installer_snapshot_fixture.py) includes all of `Tools/InstallerKit` today. Moving only the site outside it could return old HTML while ordinary site tests pass. Use a committed fixture repository to compare the same edit before and after the move. A change to a rendered style must alter the key and regenerate the affected fixture. A change to an unrelated editor stylesheet must not alter the installer key. Keep both icon appearances and workspace dependency inputs in the key.

## Context and constraints

Read the [tooling](../../Tools/AGENTS.md), [installer](../../Tools/InstallerKit/AGENTS.md), [site](../../Web/InstallerKit/AGENTS.md), [Flyover](../../Apple/Shared/Flyover/AGENTS.md), [shell](../../Web/Flyover/AGENTS.md) and [editor](../../Web/SubwayMosaic/AGENTS.md) contracts before moving them. Preserve applicable inherited rules with the new site guides. Follow [guidance maintenance](../../.agents/references/agent-maintenance.md) and [running tests](../../.agents/skills/running-tests/SKILL.md). Reconfirm actual baseline routes and the [warning and blocking rules](README.md#q-02) before editing.

## Steps

### 1. Establish matching before and after cases

At the accepted phase 01 revision, record the workspace names, lockfile dependency versions, scripts, test counts and production output for fixed local fixtures. Use the same data and URL bases on both sides. Save the explanation JSON for a source, browser test, manifest, rendered Markdown and docs-only edit in each applicable site. Include a mixed native edit. Verify the current publication and cache tests, then add the cache mutation guard at the existing owner.

### 2. Move the editor and its callers

Use Git moves. In each slice update the workspace path and lockfile using npm bundled with the pinned Node version, ESLint and Stylelint scope, readmes, selectors, cost and change-count fixtures, CI working paths and artifact uploads. Review the lockfile for unintended dependency changes. Preserve the public scripts, launchers and command flags. Update repository-relative path arguments such as `./prototype check Web/SubwayMosaic` everywhere they are documented or called.

Update `MOSAIC_ROOT` in [the installer publisher](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_update_site.py) **with the editor move**. Pages builds the editor through this code even while the installer website lives in its original location.

Move [the LFS rule](../../.gitattributes) with the editor screenshots. Check attributes and object IDs before and after. Preserve focused checks, both browser engines, empty-catalog and custom-domain publication cases. A mixed PR must still cover editor and native consumers. A move itself uses broad coverage.

### 3. Move Flyover and InstallerKit

Update [the shell builder](../../Tools/Flyover/Sources/flyover_site.py), the Flyover shell command fixture, production staging, relative npm launch scripts, Playwright configuration and failure artifact paths. Keep the Swift exporter and capture tools separate. Verify the command regression runs exactly once in both a website-only and a normal host run.

For the installer, update [site generation](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_update_site.py), preview, fixture cache, native input mapping and artifact staging together. Keep trust and URL validation in Python. Retain web and native obligations through the phase 01 resolver. Add a local declaration only if an existing authoritative source cannot supply an edge.

### 4. Assign web checks explicitly

Keep the path moves and job cleanup in separate commits. Use the [phase 01 inventory](01-explain-ownership.md#map-suites-to-workers) to give type checks, each workspace’s units, publication cases, shell regressions and each site’s browser runs independently selectable steps. Preserve required job names and the existing coverage floor. Update the evidence catalog and proof readers together with step changes.

The [Flyover command regression](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) also invokes the workspace unit suite. A broad web job can already run those units. Phase 01 records both calls. In 02, preserve the shell build and loader regressions and run the units once per required environment. Keep local unit coverage. Confirm that failure in either suite still fails CI. Check focused, mixed and nightly routes for the same overlap in Subway Mosaic and its publication tests. Compare identities, environments and results before removing any duplicate.

The [first web attempt on #807](https://github.com/kyleve/Stuff/actions/runs/51087976300/job/157750950059) hit its 20-minute limit. [The retry](https://github.com/kyleve/Stuff/actions/runs/51087976300/job/157771263594) finished in 19m47s. Use the current workers in 02. Measure queue time, setup, each browser workload, runner minutes, elapsed time and timeout headroom. Estimate the effect of a split from those timings, labeling assumptions about queueing and repeated setup. The original proposal left any hosted comparison to 05. [Q-06](README.md#q-06) records the later decision to keep one web Mac. Leave the installer’s native snapshots on CircleCI throughout.

### 5. Check each boundary before proceeding

From the root, compare tracked path references with `git grep` for all former roots, including path components joined in code. Classify remaining matches as historical evidence, an old-path test or a missed caller. Update relative links and instructions. Rebuild on a case-sensitive checkout in CI. Confirm workspace routes and generated assets with synthetic data. Keep live credentials and deployment out of the exercise.

## Acceptance and verification

Run applicable rows after each move and all rows on the final tree. Use the same repository pins and compare with step 1.

| Requirement | Command or procedure from the root | Pass condition |
| --- | --- | --- |
| R-05 | `mise exec -- npm ci`, `mise exec -- npm run lint`, `mise exec -- npm run test:lint`, `mise exec -- npm run check --workspaces --if-present` and `mise exec -- npm run test:unit --workspaces --if-present` | Three workspaces resolve, checks cover moved sources and no dependencies drift. |
| R-01, R-03 | `./test --audit-ownership --json`, `./test --explain Web/InstallerKit/src/data.ts --json` and `python3 -m unittest discover -s Tools/Tests -p 'test_ci_*.py'` | Normalized pre/post decisions agree. Both rename sides are covered. Manifest edits stay broad. Installer HTML still reaches native tests. |
| R-05, X-02 | `./prototype check Web/SubwayMosaic` and `bash Shared/Flyover/Tools/Tests/flyover_test.sh`. Run both production browser steps in [CI](../../.github/workflows/ci.yml). | Command fixtures, downloads, relative assets, screenshots, custom domain and Pages subpaths match. No live publish. |
| R-05, X-03 | `python3 -m unittest discover -s Tools/Tests -p 'test_installer*.py'`, `python3 -m unittest discover -s .circleci/Tests -p 'test_installer_snapshot_fixture.py'` and `./test ToolsSnapshotTests --review` | Both cache mutations behave as specified. Production fixtures and reviewed snapshots match without rerecording. |
| R-01, R-05 | After `mise exec -- npm ci`, run `python3 -m unittest discover -s Tools/Tests -p 'test_*.py'` and `./shellcheck` on the final tree | Retained Flyover, prototype, test selection, change-count and publication cases pass, with no lost tests or broken launcher references. |
| R-09, R-10, X-05 | Run `python3 -m unittest Tools.Tests.test_ci_workflows Tools.Tests.test_ci_actions_evidence Tools.Tests.test_ci_nightly` and compare the hosted step reports for matching inputs. Omit one viewport from a result fixture while retaining both engines. | One invocation per required suite and environment. All configured Playwright projects must be present. The reduced fixture fails. Local Flyover commands retain unit coverage and the installer requests CircleCI snapshot proof. |
| R-03, R-05 | `mise exec -- ./sync-agents --check` and `git diff --check`. Compare the before/after path fixture outputs and inspect the hosted artifact layout. | Links, applicable guidance, checks and published path contracts survive. |

## Recovery

Revert failed job changes with their evidence checks and restore the last complete assignment. Revert a failed move and its caller updates together. Keep earlier passing moves. Invalidate the affected fixture cache if its inputs were incomplete, regenerate offline and repeat the key mutation and snapshot checks. Preserve the last published site. Restore broad selection until both sides agree.

## User stories and requirements

[US-01, US-02 and US-03](README.md#user-stories) map to [R-01, R-03, R-05, R-09 and R-10](README.md#requirements). The site migration is the first consumer of phase 01.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No visual redesign, new workspaces, second lockfile or new deployment.

## Decisions and revisions

2026-12-22 — The owner chose Web first after inference. The proposed order leaves the native fixture producer until the migration method has been exercised twice.

## Progress

- [x] Capture baseline and cache mutation evidence.
- [x] Move each workspace with its consumers and verify it.
- [x] Verify the web suite assignments and estimate the effect of splitting browser work.
- [x] Review and publish the migration with acceptance evidence.

## Execution record

[PR #808](https://github.com/kyleve/Stuff/pull/808) adopts `6772d972-97c3-4486-8e26-ade02537ca3f`. Baseline [a7e303a74](https://github.com/kyleve/Stuff/commit/a7e303a749d13a4346e283a82d4f35ce5c75d914) passed 4 InstallerKit, 15 Flyover and 122 editor unit tests, the Flyover shell regression and two loader tests, 22 publication tests and four cache tests. Saved production HTML from the offline installer fixture generator and the editor Pages build, workspace metadata, 64 LFS screenshot identities and 16 JSON previews across all three sites and a mixed diff.

The editor move retained all 64 documentation and 52 Playwright LFS identities. At the Pages URL the built index was byte-identical. The lockfile matched after normalizing workspace roots and links. All 16 selections matched. `./prototype check`, all workspace type and unit checks, eight lint guards, 239 CI, selection and publisher tests, eight change-count tests, five cache tests, guidance, ShellCheck and lint passed. A committed fixture now demonstrates that only installer styles regenerate the HTML.

Flyover retained its separate exporter and capture tools. The command, loader, 15 workspace tests, 99 Python tests and 37 ownership, archive and change-count checks passed. Workspace checks and all 16 normalized previews matched the editor commit. The root-relative browser server and shared native manifest now use the new depth.

InstallerKit shares its renderer root with the cache and selector. The workspace lock changed only at the three roots and their links. The offline installer fixtures before and after shared digest `f9e06371df17`. The moved editor passed 160 browser tests. Flyover passed 199 with five expected skips. Both JSON reports contained all nine configured projects. The installer passed 142 Python tests, five cache tests and `./test ToolsSnapshotTests --review --record never` on iPhone 17 with iOS 27.2. Seven captures differed within the existing budgets. No references changed.

The move review checked paths, fixture mutations, LFS and launchers. Guidance checks exposed two old site links, both repaired. The three moves preserved all 16 preview comparisons, including separate web and iOS consumers and broad hosted coverage for workspace manifests. Cross-site moves keep both sides. Additional verification passed 97 selection, inventory and counting tests, 82 CircleCI helper tests and the 85-suite shard inventory.

Replayed the pre-move installer fixture on the same simulator through the prebuilt input, restored normal generation and reran the moved site. All three runs passed. The first moved run differed from the stored iPad index by 40,771 pixels (0.455%). Both the original and repeated moved builds differed by nine pixels there. The largest channel delta on the repeat was 3. The fixture bytes matched between roots.

The final nightly inventory has 86 unique assignments and no repeats. The five duplicated calls now run once apiece. The separate editor ESLint and Stylelint commands also disappear from broad runs, where the root lint commands cover the same paths. The focused editor job keeps its lint and two named publication tests. Replaying the actual step commands with the local browser results passed verification for the Flyover, editor and nightly web routes. The focused workflow, reuse and nightly suites passed 67 tests. CI discovery passed 265 tests, CircleCI discovery 82 and the 85-suite shard check passed. No deployment or new runner.

### Browser cost on #807

The [timeout](https://github.com/kyleve/Stuff/actions/runs/51087976300/job/157750950059) and [retry](https://github.com/kyleve/Stuff/actions/runs/51087976300/job/157771263594) ran the same revision. Queue starts at job creation after classification. Setup includes browser installation. Durations are minutes and seconds.

| Web job | Queue | Setup | Checks and units | Flyover | Editor including build | Cleanup | Runner | Elapsed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Interrupted | 0:04 | 2:01 | 1:00 | 3:49 | 13:24 | 0:14 | 20:28 | 20:32 |
| Retry | 0:03 | 1:27 | 0:30 | 3:23 | 14:13 | 0:14 | 19:47 | 19:50 |

The retry had 13 seconds of headroom. Both attempts used 40m15s of runner time combined. The [separate host command](https://github.com/kyleve/Stuff/actions/runs/51087976300/job/157750950234) took about 12 seconds including repeated Flyover units.

An illustrative split holds retry workloads fixed and assumes each Mac queues three seconds and repeats setup and cleanup. Checks plus Flyover take 5m34s and the editor takes 15m54s. Web elapsed drops by 3m53s to 15m57s while runner time rises by 1m41s to 21m28s. Minimum timeout headroom rises to 4m06s. An extra 3m53s in the editor queue cancels the elapsed gain. No workers changed. The [subsequent provider trial](README.md#why-move-the-selected-web-work) measured one worker per provider configuration.

### Combined web timeout on #808

On 2026-12-22 the [combined web job at 29170c11c](https://github.com/kyleve/Stuff/actions/runs/51113209978/job/157841459052) exceeded 20 minutes during Subway Mosaic. Flyover's browser step had passed. The editor reported connection errors after the time limit and the final suite verification never ran. The owner requested 30 minutes for this job while retaining its tests and placement. A parsed workflow comparison against `5660a6b88` confirmed the timeout was the only workflow change across eight jobs and all 19 web steps. Workflow, Actions evidence and nightly tests passed (67). The [next full web run](https://github.com/kyleve/Stuff/actions/runs/51119186488/job/157863058042) passed in 12m 02s at `5dca58946`. On December 22 the owner canceled the split comparison. [Phase 05](05-weekly-audit.md#3-run-selected-web-suites-on-one-circleci-mac) keeps the 30-minute limit for one web Mac.

## Resume point

The longer timeout is verified above. The phase 01 post-merge comparisons remain open. Phase 03 has an executable plan.

## Outcome

[Implementation PR #808](https://github.com/kyleve/Stuff/pull/808) contains separate commits for the [editor](https://github.com/kyleve/Stuff/commit/0da48e9ac76df07b7b02eb6e0f20d9ef178e3e03), [Flyover](https://github.com/kyleve/Stuff/commit/596ba4f45bbef2615d603f46533c3120207cf953), [InstallerKit](https://github.com/kyleve/Stuff/commit/e235fd78b77d7dd1b87869655e89da0f7f6337f7), [web checks](https://github.com/kyleve/Stuff/commit/0a51b006cb6077a22480f613e1ecddd901865047) and [preview corrections](https://github.com/kyleve/Stuff/commit/5be32829313520c526e5edd4fd15aaa475ca4b32).

All 882 retained Python tests passed before the final [review corrections](01-explain-ownership.md#outcome), which have separate focused results. Compared the moved files against the old paths. Remaining old roots occur in historical evidence, the migration table and historical change-count fixtures. Independent review found no outstanding coverage issue. A clean local case-sensitive APFS checkout of `e235fd78b` passed all 141 workspace units and type checks, built all three sites, generated 12 installer scenarios and passed seven Flyover site tests. The hosted Mac filesystem format is unknown. The public URLs and artifact names stay unchanged. Hosted jobs still need to finish on the final revision.
