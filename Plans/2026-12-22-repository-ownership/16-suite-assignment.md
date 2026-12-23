# 16 — Assign required suites to runners

- Status: outline
- Depends on: [15b · Module boundaries](15b-module-boundaries.md#outcome)
- Shared context: [Selection pipeline](README.md#how-a-change-reaches-a-runner)

## Intended outcome

A reviewer sees one explanation of what must run. Local development, GitHub and CircleCI can differ in where and how they run it. Those differences should be explicit. A green Tool Tests job still needs a result for each required suite.

## User stories and requirements

A PR changes Subway Mosaic and the Pages publisher together. Both edits require the same Pages integration suite. In this example GitHub Tool Tests runs it once and the CircleCI web worker runs the editor checks. The verifier must find the Pages test results from Tool Tests for this attempt. A green site build or an earlier attempt cannot replace a missing result.

For example, suppose the editor requires two browser projects. The results below illustrate a failed verification.

| Required suite | Environment | Assigned job | Evidence in this attempt |
| --- | --- | --- | --- |
| Pages integration from both edits | Python with npm | GitHub Tool Tests | Missing despite a green job. Fail. |
| Editor | Chromium | CircleCI web | Passed. |
| Editor | WebKit | CircleCI web | Missing. Chromium cannot cover it. Fail. |

Check the real projects in the site's configuration. When both missing results arrive and pass for this attempt, the one Pages result covers both edits.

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

Keep [test assignment separate from publication](13-module-boundaries.md#who-builds-each-output). A successful Pages build proves that the sites assembled. It cannot supply a missing Pages integration test result. A passing simulated export cannot substitute for the real atlas. The publisher still validates its release and assembled artifact, independently of the PR's results.

## Questions and learning needed

Use the [job catalog](../../Tools/CI/ci-validation-jobs.json), [observations](../../Tools/CI/Sources/ci_observation.py), current weekly report fixtures and both providers' actual results to identify consumers of the current output keys. Which keys have a real external reader? Prefer one documented interface and migrate internal callers together. Validate old records without rebuilding legacy decisions inside the selector.

## Refinement trigger

Start from the [matched comparison](15b-module-boundaries.md#matched-comparison). Keep the [235 unresolved paths](15b-module-boundaries.md#remaining-coverage-differences) covered. Track the seven intentional Flyover differences and the 29 Mosaic cases separately. Recheck the six historical dynamic loads when the compared revisions straddle the move. Several modules can require the same whole group. For a signing edit, assign InstallerKit once per required language and preserve both unsigned controller checks independently. Never infer that every module changed just because its group ran.

Trace one Reports edit, one mixed editor and publisher change and one native edit across all three surfaces. Record the commands, setup and receipts. Substitute an old attempt, delete a child, duplicate an assignment and return a conflicting empty result. Each must fail verification. Verify a genuine empty language or site separately.

Before cutover, rehearse the existing checks for trusted main reuse, a superseding change, manual full validation and the nightly safety net. If retry or authority rules would change, stop and reassess [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification).

## Requirement references

[US-01, US-03 and US-04](README.md#user-stories) use [R-02–04, R-09–10, R-20–21, R-25 and R-28](README.md#requirements) for consistent, verifiable execution. [US-06 and US-08](README.md#user-stories) use [R-27](README.md#requirements) to keep publishing outside test assignment.

## Not required and explicitly avoided

[X-03–05 and X-07](README.md#not-required-and-explicitly-avoided) apply. No new required job per module, signing authority, audit schedule or second web Mac.

## Decisions and revisions

On December 22 the owner agreed to compute required suites before assigning jobs. The earlier [provider guarantees](12-ci-configuration.md#what-must-remain-independent) still apply.

## Resume point

Use [15b’s handoff](15b-module-boundaries.md#resume-point) to refine this outline. Compare independently expected work to the actual local and hosted projections before removing any control path.
