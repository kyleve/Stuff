# 05 — Retire duplicated rules and investigate weekly fallbacks

When average PR cost rises, a reviewer should be able to tell whether more checks ran, individual checks got slower or a missing owner forced full coverage. They should be able to open a representative run and review a proven fix independently of the cost report.

- Status: outline
- Depends on: [04 · Apple and specifications](04-apple-and-specifications.md) and the [01 evidence contract](01-explain-ownership.md)
- Shared context: [Overview](README.md)

## Retire one rule at a time

Start with the executable candidates from [03](03-developer-tools.md) and the remaining duplicated rules. After migration, compare old and inferred decisions on the same revision pairs and normalized paths. Include ordinary PRs, renames, generated inputs, mixed changes, unsafe modes, documentation follow-ups, failed classification, landed trees, manual runs and changed-main nightlies. Check actual jobs, steps, scopes and every consumer. Investigate any difference. A smaller result needs positive evidence for every omission, including passing coverage at the same revision where behavior is changing. If evidence is missing, keep the broader rule.

Compare suites across each event before adopting an assignment. Prove that a combined independent edit runs the union, that a mixed native edit retains CircleCI coverage and that a retry cannot hide omissions. Reject unaccounted duplicates within an environment and ambiguous shard ownership. Preserve provider and attempt identities in [validation evidence](../../Tools/ci-validation-jobs.json). Do not turn a reported skip into authority to skip more work.

Choose job boundaries using matched coverage, critical path, queue time, repeated setup and runner minutes. Before adopting a split, compare actual hosted runs of both groupings at the same revision with the same cases and environments, including Playwright projects. If only estimates are available or splitting adds cost without improving feedback, keep the current grouping. Record which web or tool changes qualified, which stayed grouped and why. Never trade iOS provider eligibility for speed. Roll back routing together with its proof requirements if coverage changes unexpectedly.

Remove proven duplicates in small commits. Preserve central execution policy, named checks, verified reuse and safety gates. Keep a way to force full coverage. Make the phase 01 audit routine on the existing workers and record its cost. Warn on unknown ownership, run full for uncertain changes and block invalid declarations or unsafe skips per [Q-02](README.md#q-02).

## What counts as avoided work

Extend the existing [weekly report](../../CI_COST.md) and [collector](../../Tools/ci_cost.py) at their post-move paths. Keep five complete Monday–Sunday UTC weeks, the headline CircleCI means per check and active PR, week-over-week changes, volume, largest contributors and separate GitHub runtime. Keep controls out of ordinary PR counts and preserve historical sections.

| Signal | Denominator and evidence |
| --- | --- |
| Full, affected, skipped, focused and unknown mix | Count each PR pipeline once. Include each billed setup and retry workflow once. Keep ambiguous outcomes visible. |
| Fallback rate and drivers | PR checks with a recorded fallback divided by all PR checks. Show unknown reason counts separately. Rank stage, cause, recurring path and example runs by frequency and associated credits. Separate intentional full coverage. |
| Native avoidance | On verified unambiguous executions, sum full inventory minus actual coverage and divide by summed full inventory. Report unit bundles and snapshot suites separately, with sample sizes and mean executed counts. |
| Monetary savings | Compare only matched successful same-revision controls under the existing audit rules. Retain negative results and missing sample counts. |

**Illustrative retry.** A pipeline spends 20 credits on setup, 100 on a failed fallback and 80 on a successful retry. Count one PR check, 200 total credits, 100 failed credits and one check with a fallback. A second fallback in that pipeline would still count once for the rate. Preserve both attempts for diagnosis. Without consistent proof across attempts, mark avoidance unknown for the pipeline. A new pipeline for the same PR counts as another check and the same active PR.

A preview proposing six bundles followed by a full run saved zero bundles. A Linux skip has no verified native inventory, so count it as a skip separately. Do not treat per-worker preview omissions as actual avoidance. A failed run may explain a fallback and still lack coverage. Its cost stays visible. Label associated charges as spend, never the entirety of avoidable waste.

Match evidence to the provider, repository, PR, revision, pipeline, workflow or attempt and jobs before using it. Keep conflicting retries, missing old artifacts and stale reports out of verified avoidance. Link failures without double-counting provider costs. Escape bounded examples. Preserve the prior report on transport failure or incomplete billing data. Backward-compatible missing diagnostics should reduce evidence coverage, not erase otherwise valid spend.

## When to prepare a fix

[Q-01](README.md#q-01) authorizes a separate PR for a clear cause once this workflow is implemented. Update the existing **Weekly CI cost audit** automation and [runbook](../../Tools/README.md#weekly-ci-cost-audit) together after verifying the collector on main. Preserve the Tuesday schedule, one report PR, no threshold and existing permissions. Do not introduce a second scheduler.

1. Investigate recurring or expensive fallback reasons against the recorded tree and current main. Check for an existing issue, fix or open PR before writing.
2. Require a reproducible classification error, an identifiable missing edge or stale rule, a failing regression case and evidence of preserved consumers. A high charge alone is insufficient. An uncertain cause gets the evidence and next investigation in the report, without weakening coverage.
3. For a clear cause, use a separate clean branch from main and a separate reviewed fix PR with the regression, before/after explanation, checks and links back to the audit. Reuse an existing matching fix PR. Never change the report branch to repair selection. Do not merge or dispatch extra paid controls. Normal checks on the fix PR still run.
4. A failed fix attempt must not suppress a valid report. On retry, reconcile both PRs before publishing. Keep the previous report if required data is incomplete. If a regression escapes, restore full coverage for that class and revert the individual rule change.

## Evidence and refinement trigger

After 04, collect retained phase 01 fixtures plus current representative runs. Confirm artifact availability for setup failures and cancellations, inventory units, attempt matching, weekly job access and the post-move reader paths. Expand the acceptance suite with a comparison-only full run, verified empty worker, duplicate retry, missing report, malformed record, intentional full and failed collection. Reconcile credits to the provider totals. Exercise the clear-cause, ambiguous and already-fixed branches in isolated fixtures. Inspect a weekly draft before enabling the updated automation. Record the first live audit and compare actual classifications with its sources.

## Requirement references

[US-03 and US-04](README.md#user-stories) require [R-08](README.md#requirements). R-09, R-10 and X-05 govern final job assignment. R-01, R-03 and R-04 constrain rule removal, audit behavior and identity checks.

## Not required and explicitly avoided

[All exclusions](README.md#not-required-and-explicitly-avoided) apply. No guessed GitHub dollar rate, threshold or unattended merge. Reporting artifacts can never authorize validation reuse.

## Decisions and revisions

2026-12-22 — The owner selected trend reporting and separate fixes for clear causes. Exact artifact transport and presentation remain provisional until the phase 01 records are available.

## Resume point

After 04, inspect retained records and the current automation before refining this file. No policy has been retired or automation changed.
