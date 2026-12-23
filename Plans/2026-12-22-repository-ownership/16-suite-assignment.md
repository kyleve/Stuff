# 16 — Assign required suites to runners

- Status: outline
- Depends on: [15 · Affected modules](15-affected-modules.md)
- Shared context: [Selection pipeline](README.md#how-a-change-reaches-a-runner)

## Intended outcome

A reviewer sees one explanation of what must run. Local development, GitHub and CircleCI can differ in where and how they run it. Those differences should be explicit. A passing wrapper cannot substitute for a missing child suite.

## User stories and requirements

A production edit to Subway Mosaic and an edit to the Pages publisher both require the Pages integration suite. Count it once per required environment. If GitHub Tool Tests covers it, the web worker can omit that copy. The verifier must still find the suite's results from Tool Tests for this attempt. Deleting one required child result must fail verification even if the enclosing job passed.

## Known design and assumptions

Today [classification](../../Tools/CI/Sources/ci_changes.py) chooses a mode, [suite assignment](../../Tools/CI/Sources/ci_suites.py) reconstructs some of it, and [local execution](../../Tools/Testing/Sources/test_runner.py) translates checks back into commands. The proposal separates requirements, assignments and observations.

1. Derive the required logical suites and reasons from affected modules and explicit full-run policy. Keep environment requirements with the suite. Independently check direct owners and declared obligations.
2. Assign each suite to a capable runner and derive setup from those assignments. A worker flag is an output. It cannot decide whether a suite was necessary.
3. Match observed children to requirements for the same commit, tree, pipeline, job and attempt. Keep invalid, missing, explicitly empty and completed evidence distinct. Reuse still requires both providers' existing proof.

| Execution surface | Obligations to preserve |
| --- | --- |
| Local | `./test` runs applicable groups, site checks and units, native bundles and models. Preserve explicit selections, host opt-outs and environment-specific omissions. |
| GitHub | Preserve required check names, guidance, applicable lint, tools and model checks. Independently reconstruct web work and verify the correct pipeline, including evidence for an empty assignment. |
| CircleCI | Retain the Mac's SwiftPM decision, build and shard coverage, and one Mac for all selected web suites. Browser results must identify every required project. |

For the [stylesheet imported only on main](README.md#when-one-site-changes-another), verify the web results against the prospective merge and the native snapshot against the PR head. One result cannot satisfy the other's requirement.

A mixed change takes the union before assignment. An explicit check for a required environment survives deduplication. A local command preview and a hosted receipt have different meanings. An unavailable preview cannot silently remove known local checks.

## Questions and learning needed

Use the [job catalog](../../Tools/CI/ci-validation-jobs.json), [observations](../../Tools/CI/Sources/ci_observation.py), current weekly report fixtures and both providers' actual results to identify consumers of the current output keys. Which keys must survive at the serialization boundary? Validate old records without rebuilding legacy decisions inside the selector.

## Refinement trigger

After 15 fixes the set of expected suites, trace one Reports edit, one mixed editor and publisher change and one native edit across all three surfaces. Record the commands, setup and receipts. Substitute an old attempt, delete a child, duplicate an assignment and return a conflicting empty result. Each must fail verification. Verify a genuine empty language or site separately.

Before cutover, rehearse the existing checks for trusted main reuse, a superseding change, manual full validation and the nightly safety net. If retry or authority rules would change, stop and reassess [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification).

## Requirement references

[US-01, US-03 and US-04](README.md#user-stories) use [R-02–04, R-09–10, R-20–21 and R-25](README.md#requirements) for consistent, verifiable execution.

## Not required and explicitly avoided

[X-03–05 and X-07](README.md#not-required-and-explicitly-avoided) apply. No new required job per module, signing authority, audit schedule or second web Mac.

## Decisions and revisions

On December 22 the owner agreed to compute required suites before assigning jobs. The earlier [provider guarantees](12-ci-configuration.md#what-must-remain-independent) still apply.

## Resume point

Refine after 15. Compare independently expected work to the actual local and hosted projections before removing any control path.
