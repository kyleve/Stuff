# 15d — Make module inputs replace discovery code

- Status: complete
- Depends on: [15c · Independent suite requirements](15c-dependency-graph.md#outcome)
- Shared decisions: [Where dependencies belong](README.md#where-should-a-new-dependency-live) · [What a skip must prove](README.md#what-counts-as-a-correct-selection)

**[Rejected at the first checkpoint](#which-test-would-we-have-skipped).** The experiment is complete. No selector or cache change shipped.

## Deliverable

Editing a private Reports test should require Reports alone, even on a Mac without Node. In a [15c comparison with Node deliberately unavailable](README.md#what-did-we-pay-for-discovery), Reports was the only reader we found. The proposal still asked for broader tool, web and native coverage because it could not inspect the websites. The live selector still schedules `./test` and CI.

**Let each command define what it can read.** If the command can only see its declared inputs, we can use those inputs to decide which changes affect it. Otherwise a quick decision to skip a website could miss a real dependency. For example, the native installer snapshots use HTML generated from the website. A missed stylesheet can let the tests pass against stale HTML.

Run a bounded experiment on the [15c proposal](../../Tools/CI/Requirements/Sources/ci_affected.py). Keep the implementation only if we can delete its web source analyzer, reduce total maintenance and preserve the evidence for safe skips. Otherwise keep the findings, discard the prototype and stop before [16](16-suite-assignment.md#refinement-trigger).

## What would disappear?

[15c](15c-dependency-graph.md#decision-for-assignment) made the walk straightforward. We still teach two programs to understand what a website might read. Only one of them needs to disappear in this phase. The [live scanner](../../Tools/CI/Sources/tool_consumers.py) still serves callers through migration. Its eventual deletion earns no credit here.

| Decision | Today in the proposal | Trial |
| --- | --- | --- |
| Can this site read a sibling’s CSS? | Parse site source and resolve paths in [JavaScript](../../Tools/Web/Imports/Sources/workspace_imports.mjs) and [Python](../../Tools/Web/Imports/Sources/workspace_imports.py). | Give the build its own sources and explicitly shared inputs. Follow the same inputs. |
| Can this input change the installer snapshots? | [Targets](../../Tools/CI/Requirements/Sources/ci_targets.py) recognizes particular readers and stitches together the renderer inputs. | The renderer defines its inputs once. Both selection and the proposed HTML key use them. |
| Does Reports need the web toolchain? | [Observation](../../Tools/CI/Requirements/Sources/ci_affected.py) collects every family before it sees the edit. | Establish the changed owners and possible readers first. Ask only for facts that can affect this answer. |

Keep [one inventory](../../Tools/CI/Sources/ci_inventory.py) per invocation, the existing reverse walk and whole suites. Use package manifests for ordinary dependencies, command inputs for resources and [additive declarations](README.md#where-should-a-new-dependency-live) for exceptional readers. A `.ciconfig` can require another check. It cannot grant file access or certify that nobody else reads a file.

## Experiment design

**Stop within three hours of starting the experiment.** Record the start and deadline. Use one disposable checkout. Finish sooner whenever the answer is clear. The clock includes setup, prototyping, local checks, review and the written decision.

- **First hour.** Pin the baseline and try the [stylesheet experiment](#2-can-the-installer-read-a-private-stylesheet). Show that a private read fails, a shared input changes the rendered CSS and the replacement still removes code after counting enforcement. Stop if any of these fails or needs another interpreter or dependency graph.
- **Remaining time.** Check the other readers and cold selection. Reserve time for the [comparison and decision](#acceptance-and-verification). Stop at the deadline even if work remains. An incomplete result cannot authorize a change.

### How will we know it got smaller?

Before coding, name each responsibility to remove, its files, current callers and replacement owner. The two [web analyzer programs](../../Tools/Web/Imports/Sources) alone total 215 lines at `afea01a81`. Compare complete revisions using `git diff --find-renames --numstat <start> <trial>`. While prototyping, use `--cached <start>` in the disposable checkout and account for any untracked files. Record added, removed and net lines in three rows.

| Count | What belongs here |
| --- | --- |
| Maintained implementation | Discovery, setup, enforcement, staging, compatibility, configuration, handwritten inputs and operational comparison tools, wherever they live |
| Verification | Test cases, their fixtures and test-only support. Count any logic relied on for selection or enforcement in implementation. |
| Other | Documentation, generated files, lockfiles and third-party code, identified separately |

**Remove more implementation lines than we add and retire one independent way of discovering web dependencies.** Count the full cost of any moved work. Show the [PR-wide numbers](README.md#what-did-we-pay-for-discovery) separately. No credit for formatting, unrelated deletions, a wider default, a weaker check or work promised in 16–17. Repeat a site and tool addition. Neither may need a new shared CI decision. A smaller diff that makes contributors keep two dependency lists fails.

## Steps

### 1. Freeze the examples before deleting anything

From the repo root, verify a clean checkout and pin the starting head, base and tool versions. Recreate [15c’s comparisons](15c-dependency-graph.md#acceptance-and-verification) before changing code. Save the inputs and both answers outside Git. Hypothetical edits read `HEAD`. Run them on clean, pinned baseline and verified trial commits. Use `--base <start>` for the real changes, including local edits. Use the [independent expectations](README.md#which-readers-must-the-graph-preserve) and [controls below](#acceptance-and-verification) before looking at the new results.

In the disposable checkout, first remove the proposed parser, its branches in `Targets.websites` and the unused [inventory](../../Tools/CI/Sources/ci_inventory.py) cache. Pin links to retired files at the starting revision. Trace its [policy](../../Tools/CI/Sources/ci_declarations.py) and [tests](../../Tools/Web/Imports/Tests/test_workspace_imports.py) through removal. Preserve their safety properties. Verify apparent successes against the real build.

### 2. Can the installer read a private stylesheet?

[Astro staging](../../Tools/Web/Astro/Sources/astro_site.py) currently redirects build output but points back to the original config and linked `node_modules`. A copied source directory can still resolve another workspace. Use a fourth site and a distinctive CSS value in a real offline [installer build](../../Web/InstallerKit/src/layouts/SiteLayout.astro). First demonstrate the value reaching shipped CSS through a raw sibling import.

Give build and test commands only the files permitted for that operation. Try a clean temporary root with local config, source, generated inputs and locked dependencies. Check real paths, workspace links, parent lookups and environment overrides. Exercise the actual command paths used by standalone builds, Pages, site tests and snapshots. Each must enforce the same boundary where it consumes the same input.

The HTML cache key determines when native tests can reuse generated pages. Check the same CSS edit under each arrangement. The first two rows use today's [live selection rules](README.md#when-one-site-changes-another). The last shows how a contributor could share the file.

| Who can read the stylesheet? | Today | Required in the trial |
| --- | --- | --- |
| Fourth site alone | Its checks and Pages integration. Reuse HTML. | Same checks, Pages once. No installer snapshot or changed key. |
| InstallerKit imports the fourth site's private file | Both sites and snapshots. Rebuild HTML. | Reject the private access. Name the consumer even with the full checkout present. |
| Both consume one shared resource | New example for the trial. | Both sites, Pages once and `ToolsSnapshotTests`. Verify changed built CSS and a changed key. |

Start with a fixture-only shared file supplied by both build commands using their existing inputs. Try a package dependency if that would simplify the build. For example, a resource workspace such as `Web/Shared` would need to be distinguishable from a broken site. Missing scripts alone prove nothing. Check [workspace discovery](../../Tools/repository.py), [site validation](../../Tools/CI/Sources/web_selection.py), [lint](../../Tools/Web/Sources/lint.mjs), the [Pages registry](../../Tools/Pages/SiteRegistry/Sources/sites.py) and lockfile resolution.

Require no extra deployment or browser job. Exercise the live comparison and cache with the new representation present. Require both to retain coverage and invalidate stale HTML. Repeat the addition with a second name and no shared edit. Keep the example outside the shipped tree until a real consumer needs it.

Repeat the [existing web controls](../../Tools/CI/Tests/test_web_selection.py). Try importing a package by name without declaring it, following a symlink back to the checkout and reading the site's own `tests/` or `AGENTS.md` from production. Combine a direct read with a computed path that tolerates a missing file. A production build must exclude private tests and guidance even when its own test command can see them.

Change each forbidden input alone. Force the consumer in a separate control to show that no bytes leak. Then introduce the forbidden import through a real edit. Require the ordinary validation path to fail with the consumer named. A forced test failure cannot certify an ordinary skip. Stop if a real reader can still see an omitted input.

### 3. Let the renderer own the generated input

Keep [InstallerKit’s input definitions](../../Tools/InstallerKit/Registry/Sources/installer_inputs.py) with the command. Follow the [catalog producer](../../Tools/InstallerKit/Website/Fixtures/__main__.py), [TypeScript test](../../Web/InstallerKit/tests/site-data.test.ts) and [snapshot builder](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py) through [Tuist](../../Tests/Project.swift). Give the test its generated catalog explicitly. The renderer gets the staged catalog via [the read-only adapter](../../Web/InstallerKit/src/site-input.mjs), site dependencies and registered artwork. Preserve toolchain and resolution inputs. Remove any need for selection to recognize the spelling of a file read in source.

Reuse those inputs for the proposed snapshot requirement and digest. Keep the [live cache](../../.circleci/installer_snapshot_fixture.py) authoritative until cutover. Exercise the [Flyover example](../../Web/Flyover/tests/catalog.test.ts) too. Give the test access to the shared Swift fixture without exposing the rest of the checkout. Preserve its Python and Swift readers.

Remove just the site entry from [Flyover’s declaration](../../Apple/Shared/Flyover/Tests/Fixtures/.ciconfig), then repeat for [InstallerKit](../../Tools/InstallerKit/Website/Fixtures/.ciconfig). Delete the InstallerKit declaration entirely when its sole entry goes. An invalid empty list would test the wrong failure. Leave the actual data and readers intact. If a command input now carries the relationship, prove it still selects the site, remove the redundant entry and repeat the mutation on that input. For a package, also remove its dependency entry while it remains installed. A lost obligation must fail independent verification. A missing required build input must fail the command. Never keep a second list to make the test pass.

### 4. Which tools need discovery?

Compare [ordinary Python and Ruby imports](../../Tools/CI/Sources/ci_test_boundaries.py) with command-owned inputs for one real dependency. Count setup, install time, changed files, validators and dependencies written twice. Keep ordinary imports unless an enforced alternative costs less. [Earlier packaging trials](13-module-boundaries.md#should-each-tool-become-a-package) still exposed undeclared siblings.

Exercise both [existing tool fixtures](../../Tools/CI/Requirements/Tests/test_ci_affected.py).

- Ruby's Viewer test launches a Python exporter that reads Catalog data. First require Catalog, Export and Viewer for the data. Remove each `.inputs.txt` relationship separately, leaving the referenced files accessible. Run the real command and require failure. Independently fail the single-input expectation for a lost suite before fallback, without injecting an unsafe flag.
- Preview can read Ledger's data and still pass when the file disappears. To narrow coverage, give the command that input explicitly and require Preview on edits, or deny the read and prove it no longer affects output. Keep unisolated data broad. A passing process alone proves nothing.

Separate owners, applicable checks and verified absence of test readers. A [Bumper test](../../.bumper/Tests/WhereProjectRulesTests.swift) requires both `architecture` and `architecture rules`. [RegionViewer](../../Apps/Project.swift) has a native target even when no bundle tests it. Preserve build and policy checks without inventing a passed suite. An unknown consumer still widens coverage.

### 5. Decide what to load from the edit

Give `AffectedModules` the changed inputs before collecting language facts. Use ownership in every compared tree. Only omit discovery when the module boundary proves that family cannot affect the answer. An edit to a private Reports test qualifies only if the test’s setup and every possible reader are accounted for. A mixed edit, rename, deleted reader or changed declaration can require more families.

Exercise the [existing comparison](../../Tools/CI/Tests/Support/compare_affected.py) from the root before installing dependencies, then on a prepared Mac.

```sh
python3 -B -m Tools.CI.Tests.Support.compare_affected --candidate-only --json Tools/Reports/Tests/test_ci_cost.py
```

Today even that request includes every group's setup and the HTML key. Let the specific request ask for selected setup only. Label unrequested setup and digests in [versioned JSON](../../Tools/CI/Requirements/README.md). Keep them distinct from unavailable facts and verified empty work. Check existing readers if the format changes. Keep the full inventory and live comparison available on a prepared Mac. They can require SwiftPM.

Replay the same edit against a [native glob overlapping private tests](../../Tools/CI/Tests/test_compare_affected.py), even with no matching file. Try a Ruby reader and a command input list reaching into Reports from another group. Require the missing facts or widen if unavailable. Invalid current access must block before trusting a skip. Verify which ordinary check enforces this. A narrow reply cannot certify the whole tree.

Reuse facts across requests in the invocation. Keep runner labels outside discovery. Preserve [15c’s version rules](15c-dependency-graph.md#4-walk-each-version-independently). Full validation still checks every family, declarations and production cycles.

## Acceptance and verification

Run these checks on the starting tree and trial. Use identical edits, environments and tool versions. Record the exact commands, revisions and limitations. Check each expected suite and exclusion before combining paths or applying fallback.

| Exercise | Evidence required for a positive result |
| --- | --- |
| Private `Tools/Reports/Tests/test_ci_cost.py` | Compare prepared and cold checkouts. Trap attempts to start Node, npm, Ruby, Bundler and SwiftPM for this narrow request. Reports alone, no unrelated setup, no widening, zero trapped calls. Report repeated elapsed times and inventory reads separately from full audit cost. |
| Reports plus a renderer change | Require both sets of readers. With a needed tool or blob unavailable keep independent requirements, explain any uncertainty and deny unverified cache reuse. An invalid current declaration or cycle still blocks. |
| Fourth site and [the three installer edits](15c-dependency-graph.md#deliverable) | Verify the CSS cases, catalog, private test and builder separately. Compare all nine example release catalogs and their rendered outputs to baseline. Change registered artwork and the lockfile independently. Delete an input and require failure. |
| [Shared resource adopted by InstallerKit only on main](README.md#when-one-site-changes-another) | Both sites and snapshots. Verify the prospective merge for web. Hash the union of required paths using head bytes only. Change the CSS value on the head and confirm the key follows it. |
| Tool data and ownership | Exercise both tool fixtures, a private import, Bumper, RegionViewer and an unknown owner. Preserve Where and PublicCommands for `install` without RegionKit. |
| Whole repository | Repeat the [four replay commands and adversarial histories](15c-dependency-graph.md#acceptance-and-verification), including old-only and staged readers. Require [all 48 required pairs and seven exclusions](README.md#what-exactly-should-the-replay-check) plus new controls. Explain changed checks, setup, uncertainty and cache eligibility in both directions. No hidden scanner calls. |

Repeat that CSS edit with a raw sibling import in the common ancestor, removed on both branches. Read historical inputs as data. Retain explicit site and snapshot obligations before fallback. Identify the historical source, or label a mandatory conservative policy for older trees and withhold the key without proof. No date, missing dependency or local opt-out can certify isolation.

Separately let the raw import arrive from main and survive into the prospective merge. The merge must pass current rules, so this case must fail validation. Test the head, index and working tree as strict inputs too. Reject a design that cannot distinguish these cases safely and cheaply.

Check cold selection before installing dependencies. Recheck full validation on a prepared Mac, including a deliberately broken declaration outside Reports.

Run the [15c verification commands](15c-dependency-graph.md#acceptance-and-verification), `mise exec -- npm run lint`, `mise exec -- npm run test:lint`, `mise exec -- npm run check`, `mise exec -- npm run test:unit --workspaces --if-present`, [Pages assembly](../../Tools/Pages/README.md#pages-assembly) and `mise exec -- bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh`.

Check the [browser worker](../../Tools/CI/Sources/web_worker.py) and [child results](../../Tools/CI/Sources/ci_npm_shell.sh). Run `mise exec -- npm run test:browser --workspace stuff-flyover-site` with [its harness](../../Web/Flyover/README.md#browser-regressions) and `mise exec -- npm run test:browser --workspace stuff-subway-mosaic` with `MOSAIC_URL` pointing at [local production output](../../Web/SubwayMosaic/README.md#github-pages). Use offline fixtures, no publishing or snapshot recording.

### Decision

- **Pass.** All controls and the [maintenance test](#how-will-we-know-it-got-smaller) pass. Verify the integrated commits in the disposable checkout within the same budget. Only then bring those exact commits onto the working branch. Record independent review, costs, retained rules and remaining live callers here. Only a verified pass permits refining 16.
- **Reject.** A reproducible failure, excess maintenance or unfinished development at the deadline rules out this design. Record the smallest failing case, measured costs and what would have to change. This completes the experiment with a negative result. No implementation survives. Pause 16–17 for the owner to reconsider the architecture.

## Recovery

If a missing prerequisite or unfinished verification prevents a fair decision, stop and mark the plan blocked. Record the missing evidence and the pinned case. Leave the implementation off the branch. No automatic extension or restart. If integration breaks coverage, restore broad validation first, revert the affected change with its callers and repeat the same case. Remove trial checkouts and temporary artifacts after preserving reproducible findings.

After rejection, revisit the problem from the build commands, required test cases and provider guarantees. Compare coarse module-level checks with enforced package inputs from a blank implementation. Carry forward the examples, historical readers and independent verification rules. Inheriting the current selector’s APIs or proposing another incremental phase requires a fresh decision.

## User stories and requirements

[US-01–04, US-06–07](README.md#user-stories) use [R-01–03, R-17, R-19, R-21–22, R-24–26 and R-28–30](README.md#requirements). The web and generator trials cover ownership. The cold and mixed cases cover selection. The deletion test controls the handoff.

## Not required and explicitly avoided

[X-01–08](README.md#not-required-and-explicitly-avoided) apply. No live switch, new selector, new cache authority, job changes, mandatory package conversion or publishing. Keep iOS and the single web Mac on CircleCI.

## Decisions and revisions

December 23. [Q-31](README.md#q-31) records the owner’s direction. The owner subsequently shortened the trial to a few hours. Three hours total with a first-hour checkpoint replaces the original working-day estimate. All coverage and maintenance criteria still apply. [15c](15c-dependency-graph.md#outcome) remains the reference implementation.

## Progress

December 23. The owner requested execution of [revision `a9ec3783-47d8-4789-9a1a-ddbe4dd735bb`](https://github.com/kyleve/Stuff/blob/a864934252232044acb6eb1928985bc18f21c225/Plans/2026-12-22-repository-ownership/15d-module-inputs.md) on [#814](https://github.com/kyleve/Stuff/pull/814). The [trial](#experiment-design) started at 18:18 UTC. A reproducible failure ended prototyping by 18:43, before the 19:18 web checkpoint. The 21:18 deadline included verification and review.

## Execution record

### Which test would we have skipped?

**A build can refuse a private input only if it runs.** The [worker](../../Tools/CI/Sources/web_worker.py) starts commands for selected sites. By the time the [Astro build](../../Tools/Web/Astro/Sources/astro_site.py) could check permissions, the selector had already skipped the consumer. InstallerKit’s [unit command](../../Web/InstallerKit/package.json) also runs independently of Astro.

In a disposable checkout, change only `--accent` in [Flyover’s tokens.css](../../Web/Flyover/src/styles/tokens.css) from `#3157e8` to `#196283`. In separate temporary histories, add a reader on the target branch and keep it in the prospective merge. Both readers are synthetic.

| Reader on the target branch | 15c requirements beyond Flyover | Trial requirements beyond Flyover | What happened when forced |
| --- | --- | --- | --- |
| None | None | None | Flyover passed 17/17 and InstallerKit 4/4 with both colors. |
| An InstallerKit test asserts the old accent | InstallerKit site | None | Flyover stayed at 17/17. InstallerKit fell from 5/5 to 4/5. |
| The installer layout imports the CSS | InstallerKit site, InstallerKit and Pages groups, `ToolsSnapshotTests` | None | The original build emitted each color. The Mac trial rejected the import and named the layout. |

The trial reported no violation or uncertainty in any row. The [live selector](../../Tools/CI/Sources/tool_consumers.py) retained InstallerKit units and native snapshots for both readers. It skipped both in the control. These are replay results.

To reproduce the test failure, add this as `Web/InstallerKit/tests/boundary.test.ts` on the target branch. Run `mise exec -- npm run test:unit --workspace stuff-installer-site` there and on the prospective merge. Repeat for `stuff-flyover-site`.

```ts
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

void test('theme has the expected value', () => {
  const css = readFileSync(new URL('../../Flyover/src/styles/tokens.css', import.meta.url), 'utf8');
  assert.match(css, /--accent: #3157e8;/);
});
```

For the production case, add `import '../../../Flyover/src/styles/tokens.css'` to [SiteLayout.astro](../../Web/InstallerKit/src/layouts/SiteLayout.astro) instead. Editing the layout on the PR itself selected InstallerKit. With only the color change on the PR, the trial returned the same 56-path HTML key as the private control. It also returned that key when the import existed only in the index or only in the common ancestor. In all three cases 15c included the CSS among 94 input paths.

The merge and index should fail validation. A removed ancestor import needs historical coverage or conservative checks without reuse. Inspecting the CSS separately prevented another changed file from masking the omission.

**To reproduce the selection miss**, start both branches at `a86493425`. Put one reader on the target and just the color change on the PR head. The trial applied only the `Tools/` edits to the original three-site tree. We also reproduced all three rows with a single temporary `return` immediately [before web source analysis](https://github.com/kyleve/Stuff/blob/a864934252232044acb6eb1928985bc18f21c225/Tools/CI/Requirements/Sources/ci_targets.py#L292). Run this [comparison](../../Tools/CI/Tests/Support/compare_affected.py) from the checkout root before and after that edit. Set `target` and `head` to the two commit IDs. A hypothetical head-only replay misses the new reader on the target.

```sh
mise exec -- python3 -B - "$target" "$head" <<'PY'
from pathlib import Path
import sys
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Tests.Support.compare_affected import replay
from Tools.repository import git_changes

target, head = sys.argv[1:]
root = Path.cwd()
changes, info, problem = git_changes(root, target, head)
assert not problem
result = replay(Inventory(root), info, [changes], candidate_only=True)
print(result["comparisons"][0]["proposed"])
PY
```

### What did enforcement buy?

We registered a fourth site (`Web/First`) in the npm workspace and used a local catalog with the [offline installer build](../../Web/InstallerKit/README.md#production-build). Adjacent [input lists](../../Tools/repository.py) named one shared stylesheet for the fourth site and installer.

- A relative import reached shipped CSS. Copying the project and limiting Node reads blocked that form, but `import 'trial-first/src/theme.css'` through the installed workspace link and a direct absolute import still emitted `--phase-proof:pipers-3157`.
- A Mac filesystem rule around the actual Astro process blocked the tested private imports. Changing only the fourth site’s private CSS left all 13 installer files and both the live and proposed HTML keys unchanged. Changing `Web/Shared/Theme/theme.css` changed both sites’ output and both keys. The proposal required both sites, one Pages integration and native snapshots.
- That rule used `/usr/bin/sandbox-exec`. It cannot run in the [Ubuntu Pages job](../../.github/workflows/installer-pages.yml). The fourth site’s Node entry point still read the shared file independently of its list. When the installer list first appeared on the target branch, selection found both sites but withheld the proposed key because the list was missing from the PR head.

### How much code was at stake?

`git diff --cached --find-renames --numstat a86493425` in the disposable checkout included all 19 files. Implementation includes all handwritten examples and registration. The [PR-wide measurement](README.md#what-did-we-pay-for-discovery) remains separate.

| Partial experiment | Added | Removed | Net |
| --- | ---: | ---: | ---: |
| Maintained code, commands, configuration and inputs | 66 | 280 | −214 |
| Verification in the diff | 0 | 94 | −94 |
| Generated npm lockfile | 10 | 1 | +9 |

The provisional reduction removed [both parser programs](../../Tools/Web/Imports/Sources), the web import cache and the resolver in [Targets](../../Tools/CI/Requirements/Sources/ci_targets.py). It omitted the cost of portable enforcement, independent validation before skipping a consumer, historical compatibility and replacement tests. Discarded probes and removed tests earn no savings. The delivered change adds zero implementation lines.

### Verification and review

- Started at `a86493425` against `04ee60039` with Xcode 27.2, Swift 6.4.2, Python 3.9.6, Ruby 3.4.10, Node 24.22.0 and npm 11.19.1. Before npm installation, the [private Reports comparison](#5-decide-what-to-load-from-the-edit) found Reports and widened tools, web and native coverage. All 17 groups became eligible for both setup steps. No fixture key was available.
- After `mise exec -- npm ci --offline --no-audit --no-fund`, the [four baseline comparisons](15c-dependency-graph.md#acceptance-and-verification) agreed on proposed results for 4,707 individual paths and the 750-path PR diff. [48 required pairs and seven exclusions](README.md#what-exactly-should-the-replay-check) passed. 183 paths widened. The prepared Reports request selected Reports alone.
- Compared six real Git diffs in candidate-only mode on both implementations. Checked live coverage separately on the matching three-site checkout. Used pinned trees for the ancestor and index cases with [AffectedModules](../../Tools/CI/Requirements/Sources/ci_affected.py).
- `mise exec -- npm run lint:web` and `mise exec -- npm run check --workspace stuff-installer-site` passed with each private reader. `mise exec -- python3 -B -m unittest Tools.CI.Tests.test_web_selection.WorkspaceDiscoveryTests` passed all 20 tests on the starting tree. Seven trial methods reported 14 failures including private access and imports added on the target branch.
- Independent architecture and simplicity reviews confirmed that restricting the build still misses the skipped unit and the historical import. Correctness review prompted the three-site control and the one-line reproduction above. Both were rerun.
- Stopped before the remaining renderer, tool and cold selection changes, browser tests and native verification. No Linux build or hosted trial ran.

## Resume point

Pause [16](16-suite-assignment.md#refinement-trigger) and [17](17-selection-cutover.md#resume-point) under [Q-31](README.md#q-31). The next design needs a fresh owner decision. Compare running all web checks on a web change with enforcing package boundaries independently of test selection. Use the same color change to show what a selector can verify before it skips a site.

## Outcome

**Reject the command-only replacement.** A declared shared file worked. An undeclared reader could still fail a skipped suite. [#814](https://github.com/kyleve/Stuff/pull/814) retains the 15c comparison, live selection and existing cache authority. No trial implementation survives.
