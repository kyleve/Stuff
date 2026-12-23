# 14 — Read each repository tree once

- Status: outline
- Depends on: [13 · Module boundaries](13-module-boundaries.md)
- Shared context: [Overview](README.md#how-a-change-reaches-a-runner)

## Intended outcome

A contributor previews one Reports test edit. Selection, setup and the explanation agree because they use the same validated package and test information. Before Phase 13, [that preview](README.md#which-dependencies-does-the-scanner-find) scanned sources twice and parsed one workspace list six times. The goal is at most one scan and one parse of each necessary input per distinct tree in an invocation.

## User stories and requirements

A reviewer should be able to tell why an import added only on main affected a PR. A local developer can stage its removal and still have different unstaged edits. Neither user should have to guess which version supplied an answer.

Take the [shared stylesheet](README.md#when-one-site-changes-another). A PR edits it. Only main adds the installer import. Main's copy adds the snapshot requirement. The web worker tests the prospective merge. The native builder uses the PR head, including its own HTML cache inputs. Combining the file lists into one imaginary checkout would give the native builder the wrong cache key.

## Known design and assumptions

Phase 13 gave [reader discovery](../../Tools/CI/Sources/tool_consumers.py) and [web planning](../../Tools/CI/Sources/web_selection.py) the same workspace parser. Both reject duplicate package names. Suite projection reuses the workspace data when it checks the assignment. Declaration loading, reader discovery and environment setup still collect overlapping inputs.

The proposed input is a snapshot of one revision's facts. It includes path modes and identities, modules, resource ownership, dependencies, runnable suites and any validation problems. A single parser should serve both a sparse Git checkout and local files. Validate duplicate identities and unsupported data before consumers can choose narrower work. Keep jobs and runner choices out of the inventory.

- Share immutable facts inside an invocation. Read pinned history by object identity. Identical Git trees can share facts while keeping their event roles.
- Keep index and working copy distinct, including deletions, untracked readers and mode changes. Do not cache a working copy by HEAD. Discard an inconsistent read and widen.
- Preserve the union of historical readers separately from the execution tree's list of tests. A deleted reader still matters. A deleted suite cannot issue a passing receipt.
- Keep package loading on the Mac for SwiftPM. Linux reports incomplete native knowledge explicitly. GitHub and CircleCI each reconstruct the facts from their own checkout.

## Questions and learning needed

The [Phase 13 trial](13-module-boundaries.md#probe-and-reader-trial) kept ordinary Python and Ruby groups. Use the existing Swift, npm and TLA+ manifests, the test group convention and validated additions. Preserve the archive planner’s independence from the local test runner. Identify which consumers need distinct views of the same inventory.

## Refinement trigger

Recheck the counts after Phase 13. Profile the same Reports edit and an Environments edit through `./test --explain PATH --json`. Record call counts separately for source reads, workspace parsing and graph construction. Repeat for a diverged PR and local index. Turn the cases into assertions about reads per identity, never a wall-clock threshold.

Before switching callers, compare groups, setup, reasons and cache inputs with the same checkout before the refactor. Exercise duplicate manifests, missing blobs, a linked path, changed modes and a reader present only in a sparse earlier tree. Unknown input must keep coverage. The independent verifier must still catch a deliberately omitted assignment.

## Requirement references

[US-01 and US-03](README.md#user-stories) use [R-01, R-03 and R-24](README.md#requirements) for one authoritative view per tree and independent verification.

## Not required and explicitly avoided

[X-01, X-03 and X-07](README.md#not-required-and-explicitly-avoided) apply. No persistent cache, shared assertion of provider success or new skip permission.

## Decisions and revisions

On December 22 the owner asked to eliminate repeated reads. The [same-tree measurements](README.md#which-dependencies-does-the-scanner-find) exclude independent provider verification.

## Resume point

Use 13's evidence to specify the smallest inventory interface that can replace the duplicate reads. Record actual caller counts and verify the pinned and local paths separately before seeking execution approval.
