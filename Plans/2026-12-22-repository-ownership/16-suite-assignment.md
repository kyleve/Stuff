# 16 — Assign required suites to runners

- Status: outline
- Depends on: [15d · Positive result on module inputs](15d-module-inputs.md#outcome)
- Shared context: [Selection pipeline](README.md#how-a-change-reaches-a-runner)

## Intended outcome

A reviewer sees one explanation of what must run. Local development, GitHub and CircleCI can differ in where and how they run it. Those differences should be explicit. A green Tool Tests job still needs a result for each required suite.

## User stories and requirements

A PR changes Subway Mosaic production code and the Pages publisher together. Both edits require the same Pages integration suite. In this example GitHub Tool Tests runs it once and the CircleCI web worker runs the editor checks. The verifier must find the Pages test results from Tool Tests for this attempt. A green site build or an earlier attempt cannot replace a missing result.

For example, suppose the editor requires two browser projects. The results below illustrate a failed verification.

| Required suite | Environment | Assigned job | Evidence in this attempt |
| --- | --- | --- | --- |
| Pages integration from both edits | Python with npm | GitHub Tool Tests | Missing despite a green job. Fail. |
| Editor | Chromium | CircleCI web | Passed. |
| Editor | WebKit | CircleCI web | Missing. Chromium cannot cover it. Fail. |

Check the real projects in the site's configuration. When both missing results arrive and pass for this attempt, the one Pages result covers both edits.

## Known design and assumptions

Today [classification](../../Tools/CI/Sources/ci_changes.py) chooses a mode, [suite assignment](../../Tools/CI/Sources/ci_suites.py) reconstructs some of it, and [local execution](../../Tools/Testing/Sources/test_runner.py) translates checks back into commands. The proposal separates requirements, assignments and observations.

1. Consume the independent [15c requirements](15c-dependency-graph.md#5-produce-one-answer-before-comparing), including explicit policy and the broader work required by any uncertainty. Check direct owners and declared obligations independently. Today [assignment](../../Tools/CI/Sources/ci_suites.py) starts part of its required set from effective assignments. Freeze the expected suites first so dropping an assignment cannot also erase the expectation.
2. Assign each suite to a capable runner. Read its setup from the runnable targets on the execution tree. Avoid a second scan for npm or Bundler. A worker flag is an output. It cannot decide whether a suite was necessary.
3. Match observed children to requirements for the same commit, tree, pipeline, job and attempt. Keep invalid, missing, explicitly empty and completed evidence distinct. An ordinary retry must produce fresh results. A non-forced push to main can reuse a merged PR only after both providers prove the required checks for the identical tree under the [existing reuse rules](../../Tools/AGENTS.md#ci-selection).

| Execution surface | Obligations to preserve |
| --- | --- |
| Local | `./test` runs applicable groups, site checks and units, native bundles and models. Preserve explicit selections, host opt-outs and environment-specific omissions. |
| GitHub | Preserve required check names, guidance, applicable lint, tools and model checks. Independently reconstruct web work and verify the correct pipeline, including evidence for an empty assignment. |
| CircleCI | Retain the Mac's SwiftPM decision, build and shard coverage, and one Mac for all selected web suites. Browser results must identify every required project. |

Suppose InstallerKit starts using a shared stylesheet only on main while the PR edits that file. [Keep the snapshot](README.md#when-one-site-changes-another) and verify web against the prospective merge and native snapshots against the PR head. A sibling import removed since the common ancestor still requires historical coverage. One that survives on the merge fails current validation. One result cannot satisfy the other's requirement.

Combine the requirements from each version and each changed input before assignment. Never compose a dependency chain from separate versions. An explicit check for a required environment survives deduplication. A local command preview and a hosted receipt have different meanings. An unavailable preview cannot silently remove known local checks.

Keep [test assignment separate from publication](13-module-boundaries.md#who-builds-each-output). A successful Pages build proves that the sites assembled. It cannot supply a missing Pages integration test result. A passing simulated export cannot substitute for the real atlas. The publisher still validates its release and assembled artifact, independently of the PR's results.

## Questions and learning needed

Use the [job catalog](../../Tools/CI/ci-validation-jobs.json), [observations](../../Tools/CI/Sources/ci_observation.py), current weekly report fixtures and both providers' actual results to identify consumers of the current output keys. Which keys have a real external reader? Prefer one documented interface and migrate internal callers together. Validate old records without rebuilding legacy decisions inside the selector.

## Refinement trigger

Proceed only after a [positive 15d decision](15d-module-inputs.md#decision) and a request to refine this phase. A negative result pauses the series. Verify the accepted inputs before any setup step that depends on them. Repeat the [cold Reports and mixed cases](15d-module-inputs.md#acceptance-and-verification) through actual assignments. No worker may need to install a tool merely to find out it can skip it. Count any adapters against the retained discovery savings.

Start at the [composition boundary and scanner callers](15c-dependency-graph.md#decision-for-assignment). Requirements imports CI policy. Calling it back from the same CI product would create a cycle. Trace both the InstallerKit examples and Where’s archive command through assignment. Exercise [15c’s independent requirements](15c-dependency-graph.md#verification-and-review) and the [reviewed reader cases](README.md#which-readers-must-the-graph-preserve) with the scanner unavailable to the proposed path. Preserve reasons and source versions through assignment. A signing edit requires the whole InstallerKit group once per applicable language and both unsigned results. Recheck the [six dynamic loads resolved in 15b](15b-module-boundaries.md#6-resolve-the-six-dynamic-loads). Older trees loaded code at runtime without a visible import. Keep coverage broad where the older reader is still uncertain.

Apply the [acceptance rule](README.md#what-counts-as-a-correct-selection) before comparing jobs. Remove the Where test assignment for `install`, then separately remove its result. Each omission must fail verification. No RegionKit result is due from a directory name. Check the distinct scope of Mosaic test and production edits, plus a case that genuinely requires broader coverage. Verify that the broader work actually ran.

Apply the [design rule](README.md#where-should-a-new-dependency-live) to one more command. Use the same setup facts locally and on CI. Demonstrate what the selected tools replaced. Verify the cost and coverage of any broad PublicCommands policy independently of its direct readers. In the [Ledger example](15c-dependency-graph.md#4-walk-each-version-independently), assign Invoice for the changed test and for a complete chain on the merge. Do not invent an assignment from two unrelated versions.

Trace one Reports edit, one mixed editor and publisher change and one native edit across all three surfaces. Record the commands, setup and receipts. Substitute an old attempt, delete a child, duplicate an assignment and return a conflicting empty result. Each must fail verification. Verify a genuine empty language or site separately.

Before cutover, rehearse the existing checks for trusted main reuse, a superseding change, manual full validation and the nightly safety net. If retry or authority rules would change, stop and reassess [protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification).

## Requirement references

[US-01, US-03 and US-04](README.md#user-stories) use [R-02–04, R-09–10, R-20–21, R-25–26 and R-28–30](README.md#requirements) for consistent, verifiable execution. [US-06 and US-08](README.md#user-stories) use [R-27](README.md#requirements) to keep publishing outside test assignment.

## Not required and explicitly avoided

[X-03–05 and X-07](README.md#not-required-and-explicitly-avoided) apply. No new required job per module, signing authority, audit schedule or second web Mac.

## Decisions and revisions

On December 22 the owner agreed to compute required suites before assigning jobs. The earlier [provider guarantees](12-ci-configuration.md#what-must-remain-independent) still apply.

## Resume point

After a [positive 15d outcome](15d-module-inputs.md#outcome), use [15c’s replay](15c-dependency-graph.md#what-did-the-graph-find) to refine this outline. Compare independently expected work to the actual local and hosted projections before removing any control path.
