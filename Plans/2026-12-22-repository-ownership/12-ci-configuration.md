# 12 — Remove duplicated CI configuration

- Status: complete
- Depends on: [11](11-suite-selection.md)
- Shared context: [Overview](README.md)

## Deliverable

Adding a fourth website or a sixteenth tool group should leave both workflow files and shared execution code untouched. Reviewers should be able to follow a suite from its definition to the command and to the result that proves it ran.

## What must remain independent?

One definition can describe a command to both the preview and runner. For a PR, the verifier must reconstruct the required projects from the pinned diff and prospective merge. It compares that list to per-project results collected during this attempt. A worker that drops a browser project must fail even if it prints a smaller expected list and reports success.

| Responsibility | Owner after cleanup | Remove where duplicated |
| --- | --- | --- |
| Input readers and required suites | Existing selection and suite modules from 11 | Product categories that now only imply a set of suites |
| Stable job identities and eligibility | Existing job catalog and provider adapters | Repeated step-name maps, flags derivable from assignments |
| Commands and setup | Reviewed runners with structured arguments | Shell switches per site and command strings maintained solely for previews |
| Runner, permissions, checkout, secrets, caching, concurrency and artifact upload | Provider workflows | Choices based on individual product paths where suite membership suffices |
| Evidence | Independent verifier and actual job or child results | Separate copies of `proposed` and `effective` once older explanation readers are accounted for |

## Steps

1. **Trace one job end to end.** Start with Tool Tests. Compare [Actions](../../.github/workflows/ci.yml), [catalog](../../Tools/CI/ci-validation-jobs.json), [controls](../../Tools/CI/Sources/ci_controls.py), [suite commands](../../Tools/CI/Sources/ci_suites.py), [observation](../../Tools/CI/Sources/ci_observation.py) and Actions evidence. Identify who defines each command, who needs its name and what proves execution. Do the same for [CircleCI setup](../../.circleci/config.yml) and [continuation](../../.circleci/continue.yml). Keep provider-only gates visible.
2. **Remove duplicate policy in small commits.** Use the verified suite assignment to populate the few outputs needed to allocate workers. Handle optional steps inside the owning runner when that removes a duplicate branch and retains child evidence. Retire redundant site-specific modes such as `mosaic`, ordered category precedence, local switches and control tables as their last callers migrate. Keep scoped lint, publication tests and real preparation hooks. Preserve provider failure defaults, including required checks when classification fails. Never execute a command from an assignment or parse a display string as shell input.
3. **Retire obsolete representations safely.** Inventory every reader of `proposed`, `effective`, job flags and step names, including merge reuse, cost reports, sparse checkouts and saved attempts. The explanation currently shows identical assignments in two fields. Compute once, support existing versioned readers at the boundary and reject conflicting evidence. Migrate readers before producers. Keep a small compatibility field if an external reader still needs it. Historical records must remain readable without becoming proof for a new attempt.
4. **Verify real provider boundaries.** Exercise the existing merge, nightly, retry, sparse setup and evidence fixtures. Compare the actual PR checks to predictions for the same tree. Retain independent web verification on GitHub, a verified empty web result without allocating a Mac, selected web suites on one CircleCI Mac and iOS on CircleCI. Preserve manual full validation, nightly gating on a new main revision, distribution authority and daily publishing. Refresh [the CI guide](../../Tools/README.md#documentation-only-ci) and [workflow guidance](../../Tools/AGENTS.md#ci-selection).
5. **Repeat the addition tests.** Apply the temporary site and group from 08 and 09 to the final code. Verify local selection, both provider adapters and negative evidence tests. Record the removed branches and any retained exceptions. Show one mixed diff in the PR so the simplification is reviewable.

## Acceptance and verification

Run from the repository root with the [CI workflow guidance](../../.agents/skills/github-workflow/references/ci.md).

| Requirement | Check | Expected result |
| --- | --- | --- |
| R-21, R-09 | Run `python3 -m Tools.Testing.tool_tests --group CI --group Testing --group Reports --group InstallerKit` and `python3 -m unittest discover -s .circleci/Tests`. Compare against 11. | Same required names, suites, setup, environment and publication gates for each fixture. Preview, tool runner and observed commands agree. |
| R-03, R-10 | Remove a child result, substitute a stale retry, cancel setup, alter the merge tree, lose a flag and replay a verified empty assignment. Run `circleci config validate .circleci/config.yml` and `circleci config validate .circleci/continue.yml` with the repository's authenticated CLI and inspect `gh pr checks`. | Invalid or missing proof never passes. Uncertain planning requests full work. A verified empty web selection starts no worker. Validate the actual hosted path separately from simulations. |
| R-02, R-21 | Replay current and archived JSON through explanation, merge and weekly report fixtures, including contradictory fields and missing setup. | Old reports remain readable. Missing or contradictory evidence cannot authorize reuse or count as savings. |
| R-17, R-18, X-06 | Run both addition fixtures and `./test --audit-ownership --json`. Review the production diff and required edits to shared files. | Ordinary additions still require zero shared CI edits. Identify deleted duplication and remaining necessary exceptions. No quota or new reporting job. |

## Recovery

Revert one provider conversion with its matching adapter. Keep compatible readers for already-started runs. If identities or evidence differ, refuse reuse and request fresh full validation. Never borrow a previous attempt’s successful results to make the transition pass.

## User stories and requirements

[US-03, US-04 and US-06](README.md#user-stories) use [R-21](README.md#requirements) to remove repeated policy while preserving R-02, R-03, R-09 and R-10. Recheck the addition guarantees from R-17 and R-18.

## Not required and explicitly avoided

[X-01–06](README.md#not-required-and-explicitly-avoided) apply. Keep the independent verifier, existing required names and provider security boundaries. The app-specific simplification question remains [deferred](README.md#q-13).

## Decisions and revisions

On 2026-12-22 the owner approved simplifying shared configuration and checking the result with a short comparison. See the [planning horizon](README.md#planning-horizon) and [shared constraints](README.md#shared-decisions).

The [post-merge selection review](README.md#when-one-site-changes-another) reopened this guarantee. Compare the actual fixture digest before and after changing the same stylesheet with and without a renderer import. Check independent provider projections, missing evidence and private tests again.

## Progress

- [x] Complete the ordered steps and record the [short comparison](README.md#adding-a-project-after-phase-07).
- [x] Verify the original examples and publish.
- [x] Recheck the additional selection cases after #815, review and publish.

## Execution record

[04e9a9497](https://github.com/kyleve/Stuff/commit/04e9a9497055142068ece7a7541183cd4d1b90c4) completed the runner changes. The local preview, Actions decision and CircleCI projection agreed in a pinned four-site, sixteen-group checkout.

| Fixture change | Tool Tests | CircleCI web | iOS |
| --- | --- | --- | --- |
| Private Probe helper | Probe Python and Ruby | Empty | Skipped |
| Reports source | Reports Python and empty Ruby | Empty | Skipped |
| Reports and fourth-site unit test | Same Reports results | Fourth site only, including its phone project | Skipped |
| Same edits plus the selector | All 16 groups | All four sites, 20 suites | All fixture bundles |

The local mixed run executed the Reports case once and captured one site check and unit command with test doubles. Browser and device work in this fixture was projected. Phase 08 ran a real fourth-site worker. The current PR changes policy, so `./test --dry-run --base origin/main --head HEAD --json` selected all 30 iOS bundles, all 15 real groups, three sites, 13 models and both generator checks. All 87 assignments were unique. The audit retained 164 gaps with no violations.

The complete Python run passed 1,093 cases. The added Markdown reader regression passed in the final 43-case rerun. Ruby passed 161 cases and CircleCI passed 86. The 213 provider and 101 selection cases covered merge, nightly, retry and missing or conflicting evidence. Guidance, attribution, SF Symbols, shard plan, shell, Swift and web/Python lint passed. The local YAML check preserved all job and workflow identities. CircleCI returned HTTP 403 to both validation and processing commands, including validation with the project organization UUID. Check [hosted results](https://github.com/kyleve/Stuff/pull/814/checks) for this revision separately.

After merging #815, replaying its 24 Markdown files from `4f92d78ce` to `b30d39f9b` selected documentation with no web worker or iOS build. Guidance validation and plain local `./test --base HEAD` passed on the merge contents before commit. In isolated Git trees, adding those 24 files to a Reports test edit kept only Reports. Adding them to a Subway Mosaic browser test edit kept the same nine web checks.

For the [shared input correction](README.md#when-one-site-changes-another) through `b40f639f6`, `python3 -m Tools.Testing.tool_tests --group CI --group Testing --group Web --group Shared` passed 634 Python and 12 Ruby tests. `python3 -m unittest discover -s .circleci/Tests` passed 88 cases. Guidance and `mise exec -- npm run lint` passed. The SwiftPM ownership audit reported 165 gaps and no violations. The full PR preview retained 87 assignments. These checks verify selection and cache behavior locally. See the [current provider results](https://github.com/kyleve/Stuff/pull/814/checks) for hosted execution.

## Resume point

Complete on [#814](https://github.com/kyleve/Stuff/pull/814). See the [overview](README.md#planning-checkpoint).

## Outcome

Reports retains the Phase 11 assignment. Neither addition fixture required shared CI edits. Removed the product-specific selection mode and local switch, duplicate setup definitions, command parsing from preview text and the second internal assignment list. Version 1 still carries both keys at serialization. Verification rejects conflicting lists. Historical cost records remain readable. Real scoped lint, production serving and Flyover setup remain explicit. The phase added roughly 16 net production lines after review caught an external tool reading a site and a Markdown test fixture classified as documentation.
