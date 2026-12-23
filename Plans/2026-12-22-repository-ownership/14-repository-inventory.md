# 14 — Read each repository tree once

- Status: complete
- Depends on: [13 · Module boundaries](13-module-boundaries.md#outcome)
- Shared context: [How a change reaches a runner](README.md#how-a-change-reaches-a-runner)

## Deliverable

A PR changes a stylesheet in one site. The target branch has started importing it into InstallerKit since the author branched. The reviewer should see why the installer’s web checks and native snapshots are required, even though searching the PR head for that import turns up nothing.

At the start of 14, the preview found the consumer but lost which version supplied the import. Even a single [Reports preview](README.md#what-gets-read-twice) scanned 606 sources twice and parsed the workspaces four times. Give each selection command one validated inventory per distinct tree it needs. Use those facts to explain the existing decisions. [Phase 15](15-affected-modules.md) changes how we select modules.

## Which version answers which question?

A **tree** is one version of the files, paths and modes in the repository. Several commits can have identical trees. Their roles still matter. The common ancestor starts the PR diff. The PR head is the author’s commit. The target tip is the revision the PR would merge into. The prospective merge combines those changes.

After #816, [GitHub](../../.github/workflows/ci.yml) retains basic checks for PRs that target another feature branch in a stack. Full PR test selection on GitHub and [CircleCI](../../.circleci/config.yml) targets `main`. Locally, `./test --dry-run` defaults to `origin/main`. Use `./test --dry-run --base <ref>` to compare with another branch. The same rules apply to the selected base.

A reader is a file or command that uses the changed input. InstallerKit renders HTML for a native snapshot test. Its cache key tracks the files used to generate that HTML in the checkout being tested.

In the [stylesheet fixture](../../Tools/CI/Tests/test_web_selection.py), only the target tip and merge contain the import. All four versions can establish a reason to run a check. CircleCI's web worker tests the proposed merge. Its native builder tests the PR head. Each must use its own checkout to discover the tests, setup and build inputs that actually exist there.

```mermaid
flowchart TD
    A["All four versions"] --> B["Follow readers"]
    B --> C["Installer checks required"]
    C --> W["Web checks"]
    C --> N["Native snapshot"]
    M["Merge with import"] --> W
    H["Head without import"] --> N
    W --> X["Use new style"]
    N --> Y["Keep head cache inputs"]
```

This illustrates one PR. Each provider verifies its own checkout and results. The arrows omit the other site’s checks. The native snapshot can be required even when the changed stylesheet is absent from its HTML cache key. A stale import can add work. It cannot supply a runnable test that has since been deleted.

A local dry run also considers staged files (the Git index) and the working copy, including untracked inputs. The working copy supplies the runnable tests. With `--head`, omit local edits and retain the current manifest checks. A hypothetical `./test --explain PATH` looks only at the working copy.

The `--head` argument names the end of a comparison. [GitHub’s ownership check](../../Tools/CI/Sources/ci_actions_ownership.py) passes the checked-out merge, while [CircleCI’s native builder](../../.circleci/selection.py) passes the PR head. Label the actual roles each caller verified. A preview of the merge alone cannot say what was absent from the author’s branch.

## What will the preview say?

For a PR preview, an illustrative note under the existing dependency chain is “InstallerKit imports theme.css on the target branch and in the proposed merge. The PR head has no such import.” For a local edit, “Only the staged copy of test_worktree_cleanup.py imports test_ci_cost.” Use the real target name when known. Keep ordinary same-version chains quiet. Combine repeated notes for the same cause.

Add `explanation.origins` to the existing version 2 preview with version 1 explanation. Emit it for both diff and single-path previews. Readers must still accept older previews without it. For every dependency in the reported chains, identify the input, reader, evidence path, kind and roles that support that link. Include the relevant manifest, registration or declaration when that supplies the relationship. Use `origins.links` for these records and `origins.versions` for the role names with pinned commit and tree IDs when known. Name the index and working copy separately. No invented commit for either. For example, one link could look like this.

```json
{
  "input": "Web/First/src/theme.css",
  "reader": "Web/InstallerKit/src/site.astro",
  "source": "Web/InstallerKit/src/site.astro",
  "kind": "import",
  "roles": ["target", "merge"]
}
```

Record evidence when readers are discovered. An identical import on two branches has both roles. Only claim an import is absent where the input was checked successfully. For a chain assembled across versions, show each link’s sources. For example, “Only the staged theme.css imports palette.css. Only the working copy of site.astro imports theme.css. No single version contains both imports. Keeping the check as a precaution.”

If a relationship is only a possibility from the existing scanner, label the inference and preserve uncertainty. A missing origin cannot establish that a consumer is absent. Keep existing paths, reasons and errors readable. CI must never accept preview annotations as execution proof.

## What should own the facts?

[Phase 13](13-module-boundaries.md#probe-and-reader-trial) kept ordinary Python and Ruby tools. Both package trials could hide missing dependencies when tests had access to the checkout. Neither eliminated discovery code. Keep adjacent test groups, npm workspaces, native manifests, TLA+ concerns and additive declarations. Do not add package metadata just to make discovery easier.

[Reader discovery](../../Tools/CI/Sources/tool_consumers.py) and [declarations](../../Tools/CI/Sources/ci_declarations.py) previously listed paths, read Git objects and parsed the same workspace data independently. [Web planning](../../Tools/CI/Sources/web_selection.py) could load an entire source tree just to read the packages. Caching these functions separately would keep three ways to interpret the files. Passing the combined graph to setup would let old imports determine today’s installations.

Instead, share facts at the point where the callers first need the same information.

| Owner | What it supplies |
| --- | --- |
| [Repository helpers](../../Tools/repository.py) | Safe access to paths, modes, object identities and requested bytes. Keep the existing workspace parser here. No imports from selection, publishing or job policy. |
| A small inventory in `Tools/CI/Sources/ci_inventory.py` | Capture each requested version once within a command. Relate event roles to those versions. Return immutable observations or specific problems. Reuse parsed facts on demand. |
| Current domain readers | Interpret their inputs and validate references against the correct version. Keep dependencies pointing toward the repository helpers. Pass values into readers so they do not have to import the inventory. |
| Existing selectors and verifiers | Combine facts into requirements, decide setup, choose runners and verify coverage. Retain all policy and execution authority here. |

One command can ask two questions of the same facts. **Who might be affected?** Resolve readers across the versions in the comparison, including removed readers. **What can run here?** Use the designated execution version for test discovery, scripts and setup. Share a resolved answer only when its inputs and meaning match. No permanent combined graph or object passed through every layer.

## Steps

Work from the repository root. Follow the [tool boundaries](../../Tools/AGENTS.md#ci-selection), [CI contract](../../.agents/references/environments.md), [test design](../../.agents/references/test-design.md) and [test commands](../../.agents/skills/running-tests/SKILL.md). Keep each step independently checked and committed. Make the first step a baseline for the following changes.

### 1. Replay the same inputs

Capture the existing [four comparisons](README.md#what-gets-read-twice) before changing readers. Use the same temporary Git history for both implementations. Save structured decisions and pin expected behavior in tests. Compare selected and omitted groups, native bundles, model names, sites, integrations, setup, reasons, mode evidence, warnings, blocking errors and cache inputs. Ignore timing and temporary paths. Compare the new source annotations separately.

| Case | Procedure and expected result |
| --- | --- |
| Reports | On a Mac run `./test --explain Tools/Reports/Tests/test_ci_cost.py --json`. Only Reports among tool groups. Neither npm nor Bundler in Tool Tests. |
| Environments | Run `./test --explain Tools/Environments/Sources/worktree_cleanup.py --json`. Environments and PublicCommands with npm in Tool Tests. Neither preview selects a website or native bundle. |
| Staged reader | In a disposable checkout, append `from Tools.Reports.Tests import test_ci_cost` to `Tools/Environments/Tests/test_worktree_cleanup.py` and stage it. Replace the import with a comment on disk. Append a comment to the Reports test. Run `./test --dry-run --base HEAD --json` and the same command without `--json`. The import explains a link from Reports to Environments only in the index. Remove the staged import and show that the link disappears while both groups stay selected. |
| Diverged PR | Extend `WorkspaceDiscoveryTests.test_shared_style_retains_native_snapshots_and_both_sites` in [the web tests](../../Tools/CI/Tests/test_web_selection.py). Compare head alone with the same edit after the target adds the import. Exercise [CircleCI setup](../../Tools/CI/Sources/ci_circleci.py) with a local merge commit whose parents are target then head. Supply the fetch and transport in test support. Only the second case adds InstallerKit and native validation. Check the native bundle and cache separately as described below. |

Check setup separately. In a fresh disposable checkout, append `import Tools.Web.Sources.astro_site` to the Reports test and stage the file. Replace that line on disk with a comment. Preview against HEAD, then restore the import on disk and preview again. Both must select Reports alone. Only the second includes “Install site dependencies” in Tool Tests. Using the combined graph for setup would incorrectly show “Install site dependencies” in the first preview too.

The web fixture proves the native job is required. To check the selected bundle, extend [the mixed PR test](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_test_selection.py) named `test_installer_import_on_main_adds_snapshots_to_a_mixed_pr`. Keep both UI bundles and add `ToolsSnapshotTests` only with the target import. Verify origins in the pinned preview. In [the cache test](../../.circleci/Tests/test_installer_snapshot_fixture.py) named `test_imported_and_uncertain_web_inputs_invalidate_the_fixture`, change only the tracked stylesheet in each checkout. The head’s key must stay stable and the merge’s must change. Preserve the uncertain-import case.

Count actual source loads, workspace parses and graph builds separately in test support. Use a counting reader for the new boundary and a command-level check to catch bypasses. Replace the fixed four-process assertion in [the sparse declaration test](../../Tools/CI/Tests/test_ci_declarations.py) with checks for batched reads and the requested identities. Keep an independent expected result for each case. A faster preview that missed an import would also do less work.

### 2. Read each version safely

Start with the two Git readers in `ci_declarations` and `tool_consumers`. Replace their duplicate enumeration and batch decoding with one reader. Keep explicit role bindings even when several roles refer to the same commit. Preserve [ordered mode evidence](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_selection_ownership.py) for each required slot. A local comparison against HEAD can report four modes while reading only three versions. Resolve a verified commit or synthetic tree to its root tree ID within this repository. Share a listing by that ID and bytes by blob ID. Keep paths and modes separate from bytes. Preserve directory entries needed to reject a directory named `.ciconfig`, sparse checkout support and batch response checks.

For local work, start the stability check **before** [`git_changes`](../../Tools/repository.py) computes the diff. A developer can stage an import between that diff and the first source read. Pin the comparison refs once. Record index entries, candidate paths and file identities before that diff. Include mode, size and modification/change timestamps. Check again before narrowing. A new untracked reader, replacement, deletion or changed index invalidates the comparison. Exercise changes both before and during the source read.

Include changed paths outside the usual source set, web assets, declarations and setup inputs such as `Gemfile` and the Astro launcher. The audit reports tracked paths and reads tracked declarations. Its reader graph must still notice untracked local callers. Reject unmerged stages, links through parents and unsafe modes as evidence for a skip. A metadata stability check may repeat. Never use a HEAD match to skip checking the working copy.

If inputs change during discovery, discard the partial comparison and widen with a reason. If even full execution cannot establish its runnable tests, stop with an actionable error. This catches observed changes during selection. It cannot lock the checkout against edits after selection. Exercise a change during capture with a deterministic test hook in the reader fixture. Keep cleanup local to the command.

### 3. Validate once and preserve why

Use [`web_workspaces`](../../Tools/repository.py) once per needed version for declaration checks, site discovery, browser projects and setup. Keep missing, invalid and valid empty results distinct. Validate group and site references against their own tree. Keep the existing native bundle checks, including literal registrations on Linux and the Mac graph where available. Preserve the exact file and cause for duplicate names, malformed manifests and invalid declarations.

Track the role responsible for errors explicitly. A damaged old declaration being repaired can force full validation. An invalid current declaration blocks, including when the base is missing. Exercise these cases with diverged history and a staged declaration. Preserve stricter existing blocks. Do not let a failed execution-tree read promote the preceding historical tree to the list of runnable suites.

In [`tool_consumers`](../../Tools/CI/Sources/tool_consumers.py), retain the origin of each reference before removing duplicates. Parse a given path and content once where independent of its surroundings. Directory expansion, ambiguous filenames, package references and stylesheets can resolve differently as paths change. Resolve these with the appropriate path sets. Preserve the current conservative search across trees even when a link cannot be proved in one version. Keep setup restricted to its own version. Reuse the same resolved graph for a single-version preview.

### 4. Switch the callers and remove redundant reads

- Start with [local selection](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/test_selection.py). Pass the validated packages, groups and dependency facts to [projection](../../Tools/CI/Sources/ci_suites.py) and [setup](../../Tools/CI/Sources/ci_controls.py). Reuse the loaded job catalog within projection. Leave job metadata out of repository discovery. Preserve the independent omission check. Implement [preview origins](#what-will-the-preview-say) in the existing text and JSON formatters. Update [Tools documentation](../../Tools/README.md) and the public help if needed.
- Reuse [native project facts](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Sources/native_graph.py) for focused bundles and [registry inputs](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_inputs.py) for artwork and audit. Run SwiftPM only on a Mac using the intended checkout. Keep Linux’s incomplete knowledge explicit. Preserve [archive checkout validation](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_dependencies.py), signing authority and its independence from the test runner. Keep [TLA+](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/TLA/Sources/tla_selection.py) checks for both root layouts, ignored siblings and Git replacement objects. Share only observations that satisfy the same checks.
- In each hosted entry point share the reads behind [classification](../../Tools/CI/Sources/ci_changes.py) and [routing](../../Tools/CI/Sources/ci_routing.py). Cover CircleCI setup and [worker preflight](../../Tools/CI/Sources/web_worker.py), GitHub classification, reuse checks and [verification](../../Tools/CI/Sources/ci_web_verifier.py). Match the actual merge parents and tree before sharing previously computed facts. Retain the full fallback and explicit empty assignment. A documentation shortcut that needs only declarations must not start a source scan.
- Each new job, verification invocation and retry starts fresh. This includes [standalone tool setup](../../Tools/CI/Sources/ci_observation.py) and the separate HTML key and preparation commands. Keep the tracked paths and bytes that the renderer consumes in the digest. Remove superseded reads as each caller switches. Check the [copied CI files](../../Tools/Tests/Support/git_repository.py), [command checkout](../../Tools/Testing/Tests/test_xcode_command_contracts.py), sparse workers and [snapshot fixture](../../.circleci/Tests/test_installer_snapshot_fixture.py) with newly required imports present. Confirm an inventory code edit itself selects full coverage.

## Acceptance and verification

The limits below apply to stable inputs in one invocation. A source scan loads one version’s candidates. Parsing workspaces reads its package list and manifests. A reader graph resolves possible dependencies against a specific set of paths. Count equivalent work if names or data structures change. A second fetch of the same source bytes under another helper still counts. Exclude separate processes, independent verification and stability checks of metadata. Do not require a particular number of Git subprocesses or a wall-clock improvement.

| Same case as [the baseline](README.md#what-gets-read-twice) | Maximum source scans | Maximum workspace parses | Maximum reader graphs |
| --- | ---: | ---: | ---: |
| Reports or Environments, each | 1 | 1 | 1 |
| Staged reader | 3 | 3 | 2, history and working copy |
| Target branch import in one setup | 4 | 4 | 1 for the same comparison |

Require at most one load and parse per needed identity, even when a total is below the limit. A case needing no reader graph must not start one. A different version cannot borrow facts by matching the branch name. Prove those constraints with counters keyed by identity and by injecting an attempted duplicate read.

| Requirement | Run from the root during implementation | What must hold |
| --- | --- | --- |
| R-01, R-02, R-24 | Repeat [the four cases](#1-replay-the-same-inputs) and `./test --audit-ownership --json` on the Mac. Exercise a fourth site, a declared fixture, a deleted reader and a chain spanning versions. | Meet the limits. Preserve existing decisions including all three Flyover readers. Show the correct origins, with no extra note for ordinary readers. Verify old preview samples still parse. Check the two providers’ distinct `--head` arguments and reject attribution to an unobserved version. Reconcile gaps against [13](13-module-boundaries.md#boundaries-that-still-widen). |
| R-03, R-24 | Run `python3 -m Tools.Testing.tool_tests --group CI --group Testing --group TLA --group InstallerKit --group Reports --group Shared`. Include real temporary Git histories for a sparse former reader, duplicate identities, unavailable blob, staged mode change, moved reader, symbolic link, untracked input, invalid policy and changing checkout. | No lost consumer, stale reuse, silent narrowing or fabricated empty result. A valid repair can run full. A current violation still blocks. A different invocation observes an edit. |
| R-03, X-03 | Run `python3 -m unittest discover -s .circleci/Tests` and the [web verifier](../../Tools/CI/Tests/test_ci_web_verifier.py) through the CI group. Remove a required assignment, substitute another merge with the same root but wrong parents and replay a previous attempt. | Each falsification fails independently. A valid empty assignment and a valid current run pass. Verify the two cache behaviors from step 1. |
| R-24, X-01, X-07 | Run `mise exec -- npm run lint`. Review imports, fresh-process setup and the hosted Linux classification, GitHub verification and CircleCI Mac results for this revision. | No package install needed to classify, no SwiftPM on Linux, no new archive dependency on selection, no job changes. Existing manual, nightly and publication gates remain intact. Report unavailable evidence. |

## Recovery

If selection, setup or the cache inputs differ on an unchanged fixture, stop the migration at the failing caller. Save the roles, observed facts and first diverging result. Restore the previous caller in a focused revert if necessary and replay the same case before continuing. Never compensate with a new skip. A failed or interrupted comparison leaves no reusable inventory. A fresh command reconstructs it. No persistent data migration is involved.

## User stories and requirements

[US-01 and US-03](README.md#user-stories) need [R-01, R-02, R-03 and R-24](README.md#requirements). Inference and explanations must agree with the evidence a reviewer can inspect. Independent validation must still catch an omitted test.

## Not required and explicitly avoided

[X-01, X-03, X-06 and X-07](README.md#not-required-and-explicitly-avoided) apply. No persistent cache, cross-provider trust, packaging conversion, new scanner, narrower selections or change in which revision a worker executes. Keep group cycles conservative for [15](15-affected-modules.md#refinement-trigger). Keep suite assignment and policy retirement in [16](16-suite-assignment.md) and [17](17-selection-cutover.md).

## Decisions and revisions

- December 22. The owner requested one read per tree. The [post-13 measurements](README.md#what-gets-read-twice) satisfy the [refinement trigger](#refinement-trigger). Separate dependency resolution for history and execution can be necessary even after removing duplicate reads.
- December 22. The owner selected [brief text and complete structured origins](README.md#q-26). This adds diagnostic detail to the original behavior-preserving refactor.
- Existing [coordination guarantees](README.md#how-a-change-reaches-a-runner) remain unchanged. Deterministic reader failures and real Git fixtures cover this in-process lifetime. Revisit protocol verification before adding cross-run reuse or changing a provider handoff.

### Refinement trigger

[13](13-module-boundaries.md#outcome) is complete. The [four comparisons](README.md#what-gets-read-twice) replace the provisional pre-13 counts. Record matching measurements and limits after implementation before refining 15.

## Progress

- [x] Capture the comparison fixtures and expected decisions.
- [x] Replace duplicate reads and validate domain facts.
- [x] Switch callers, expose origins and retire superseded paths.
- [x] Verify, review and publish the implementation.

## Execution record

December 22. The owner approved [the reviewed plan](https://github.com/kyleve/Stuff/blob/cea72ca58886e0b1d1dde5aeab7b46577cf170d5/Plans/2026-12-22-repository-ownership/14-repository-inventory.md). At that revision [#814](https://github.com/kyleve/Stuff/pull/814) named `9dc0cfb5-9cd6-4285-8dee-4cbaf08ec14b`. Its review and comment APIs returned no feedback. In a disposable checkout the three local previews and the divergent setup fixture reproduced [all four measurements](README.md#what-gets-read-twice). Retain those decisions for comparison. The incoming web job exited before loading the worker and GitHub reported a conflict with #816.

At 23:15 EST the PR still pointed to `cea72ca58` with no feedback. [The setup fixture](https://github.com/kyleve/Stuff/commit/647a82db3f343c673cb614064175c71ecb84b364) preceded the merge of #816 in `8080d57df`. The merge preserved the stack gates and passed 51 workflow tests. [The implementation](https://github.com/kyleve/Stuff/compare/8080d57dff426cacb831c605a4708d643f6dcf1e...fb0ab67e170a2f1c101d1873db1478dd9f983206) adds the shared reader in `268ab8b39`, resolves consumers in `59aeae47a` and switches local, hosted and verification callers together in `fb0ab67e1`.

### Measured results

Repeated [the same four cases](#1-replay-the-same-inputs) at `cea72ca58` and `fb0ab67e1` on the Mac. Each cell shows calls before → after. The repository grew from 606 to 610 candidate sources per version. Counts measure work within one invocation, without promising a runner time or cost reduction.

| Comparison | Source scans | Workspace parses | Reader graphs |
| --- | ---: | ---: | ---: |
| Explain Reports | 2 → 1 | 4 → 1 | 2 → 1 |
| Explain Environments | 2 → 1 | 4 → 1 | 2 → 1 |
| Staged reader | 5 → 3 | 9 → 3 | 2 → 2 |
| Diverged PR setup | 9 → 4 | 9 → 4 | 2 → 1 |

The three local JSON results matched after setting aside the different commits and new origins. Reports ran alone. Environments included PublicCommands and npm. Neither selected a site or a native bundle. Removing the staged import removed its note and JSON link while retaining both affected groups. Only the on-disk Astro import requested npm. The [command tests](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_test_selection.py) count scans by version and reject a second byte read of the same working file.

The target-only stylesheet import retained both sites and `ToolsSnapshotTests` alongside both UI bundles. The head cache key was stable and the merged key changed. [CircleCI setup](../../Tools/CI/Tests/test_ci_circleci.py) also verified the merge parents, read four distinct trees without repeating a blob and omitted the unrelated third site. Independent verification still rejects missing work, a different merge and reused attempts.

### Review and design decision

Keep a single [inventory](../../Tools/CI/Sources/ci_inventory.py) per command and distinct queries for reader history and runnable setup. In the staged case, removing the second graph would allow a staged import to select npm for a working copy that does not need it. The two graphs share parsed inputs. Separate processes and provider retries start fresh.

Independent architecture, correctness, state, test design and simplicity reviews found issues in error handling and attribution. The [stability tests](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_selection_stability.py) now cover a stage change during discovery, a second edit during fallback, invalid current policy at an identical head or conflicting merge and malformed workspace evidence. The fresh full comparison must run every tool group and helper even when the original diff contained only Swift. The selector and assignment now agree on the pinned Mr Review runner. Historical edges keep deleted inputs, namespace changes and moved workspace names. Incomplete reads cannot rule out a chain.

A counter test initially used a real Reports filename as a fixture. The scanner inferred a reader and expanded one group to five. A dedicated example restored the matched result. Keep this case for [15](15-affected-modules.md#refinement-trigger). Group boundaries and declared shared inputs can address this class of false dependency. Phase 14 retains the conservative scanner.

### Verification

- The six groups in [acceptance](#acceptance-and-verification) ran on the Mac. All 962 Python tests and 43 Ruby tests passed.
- All 88 CircleCI helper tests passed, including the renderer cache fixtures. The small checkout needed both TLA+ modules after inventory validation moved under the model reader. `mise exec -- npm run lint` and `./test --architecture-only` passed. SwiftPM emitted existing ZIPFoundation and unhandled guidance-file warnings.
- `./test --audit-ownership --json` covered 4,586 tracked paths. The 169 gaps match [Phase 13](13-module-boundaries.md#boundaries-that-still-widen), with zero violations. The Flyover example retained the native, Python and web suites. The inventory source and the full PR diff selected full coverage without violations.
- Hosted Linux classification, GitHub verification and CircleCI Mac execution remain separate evidence on [#814](https://github.com/kyleve/Stuff/pull/814/checks). The local comparisons used real Git histories and simulated provider transport. No job, provider, deployment or skip policy changed.

### Hosted follow-up

The first hosted run reported a checkout change during selection. A cold Python cache inside a checkout reproduced this failure before any tests ran. [The separate fix](https://github.com/kyleve/Stuff/commit/e73e3e7b994f1610074c07ba0df1571c3e6e3454) suppresses bytecode writes in the three selection entry points. The regression failed on all three before the fix. Fifteen focused tests, shell syntax, ShellCheck and Ruff passed afterward. The cold audit covered 4,586 paths with 169 gaps and zero violations.

The [web worker](https://app.circleci.com/workflow/c96c4325-6a35-422c-8eba-448802f38c31/job/6573350a-107a-42cb-939e-c00d2b5e7474) correctly rejected a merge based on `04ee60039` after setup pinned `a593c0da9`. After merging #817 into the branch at `b87f84c44`, the [web checkout](https://app.circleci.com/workflow/2f0d5ae5-f6e5-4a9d-a9b1-a95d4883a764/job/66da2139-e5d9-416d-be79-0f726f730125) verified both parents and the [iOS audit](https://app.circleci.com/workflow/fe428ac1-a195-40c0-8f2a-bcb207dbc257/job/e51d91f7-685e-499e-b787-fbaab28e08e5) passed. Keep the parent check.

## Resume point

Review [#814](https://github.com/kyleve/Stuff/pull/814/checks) for the published revision. [Phase 15](15-affected-modules.md) uses the matched cases and the Reports fixture. Its implementation awaits separate approval.

## Outcome

[Phase 14 on #814](https://github.com/kyleve/Stuff/compare/8080d57dff426cacb831c605a4708d643f6dcf1e...fb0ab67e170a2f1c101d1873db1478dd9f983206) meets all four read budgets. A reviewer can trace each dependency to the observed versions in [preview JSON](../../Tools/README.md#testing) and see a short note when a reader exists only outside the execution version.
