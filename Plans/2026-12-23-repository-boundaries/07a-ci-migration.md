# 07a · Move validation to CircleCI and verify every result

- Status: outline
- Depends on: [07 · Agreed layout](07-circleci-macos.md), [05.2 · Offline site check](05.2-offline-assembly.md), [06a · Independent commands](06a-command-ownership.md)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

A provider move can turn a missing check into a green PR or make an expensive retry disappear from the weekly report.

1. **Rehearse [Fast on CircleCI](07-circleci-macos.md#where-does-each-required-check-go).** Move the remaining four Mac jobs and two Linux jobs. Reuse lint for upper PRs. Keep the same full assignment for bottom PRs, main and manual runs.
2. **Prove the new jobs catch the same failures.** Run the replacements alongside the current checks before switching required results.
3. **Verify reporting and recovery.** Count every validation attempt and show how to restore the previous gates before retiring them.

## What happens when a PR moves down the stack?

Suppose A targets `main` and B targets A. While B still targets A, confirm B can pass guidance and lint while its full result stays outstanding. Observe [A’s merge](07-circleci-macos.md#why-does-promotion-need-a-rehearsal) when the owner lands it in the ordinary course of work. [X-02](README.md#not-required-and-explicitly-avoided) excludes merging for verification. Once B directly targets `main` it needs fresh full results. Verify how the [stack base](https://docs.github.com/en/pull-requests/reference/stacked-pull-requests) and the immediate base reach both providers. Check the proposed merge’s two parents on CircleCI before executing PR code.

An installable build uses B’s exact head. Run the unsigned installation checks on that source with both the controller on `main` and B’s proposed controller. Keep signing credentials out of validation. Use main’s controller for distribution. Never reuse PR tools, caches or validation artifacts in privileged jobs. Keep [Flyover’s published captures](../../.circleci/config.yml) isolated from PR caches even though the recorder is unsigned.

The two [upper merges in 07.3](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) had a different first parent from the base supplied to CircleCI. Verify the relationship on a real upper PR before moving lint. Keep upper and full results distinct and preserve the parent check. Prove the upper run uses the stack merge. Observe a promotion with no change to the head, even if that means waiting to switch requirements. A previous upper pass, a previous full pass on different parents or a manual success on that same head must leave the new PR result outstanding. Test the actual context, app and checked-out tree. If the trigger or source cannot be verified, leave the existing jobs in place.

## What has to fail on both sides?

Compare old and new runs on the same revision and [event](07-circleci-macos.md#what-does-each-event-need).

| Break one thing | Evidence required before replacement |
| --- | --- |
| Malformed Apple string catalog on an upper PR | Lint fails without starting a simulator. Check the actual trigger, immediate base and provider identity. |
| Broken link from a new site to the app library | The individual builders pass. [05.2](05.2-offline-assembly.md#how-can-ci-check-the-whole-site) fails by itself and in full validation on the tested revision. No Pages upload occurs in validation. |
| Mac host test failure | Download the host log, Xcode result, Tuist session and crash reports. Keep [the full directory copy](ci-layout-results.md#what-could-incorrectly-turn-a-check-green). Include an `xctest` report and a nested file. An unverified checkout must supply nothing. |
| Failing backup upgrade | [The migrated backup check](06a.3-python-tools.md#what-can-move-independently) fails even if the worker never requests macros. |
| Missing gem tests or a broken controller | [The packaged suite and both unsigned probes](06a.1-fastlane-gem.md) need separate evidence. Break each independently. Then omit a controller command and leave its job green. Full validation must stay incomplete. |
| Missing model result or canceled tool job | Require positive results for both tools and models. Reject model evidence from a previous attempt on the same revision. |
| Missing snapshot report or mixed retry attempts | Require a report from every worker, including the worker for new suites when it has no tests. Also substitute a whole job from a prior attempt on the same build. Compare with [the provider’s job IDs](ci-layout-results.md#can-the-split-preserve-coverage). |
| Removed or filtered final verifier | An independent workflow check catches the omission. The required result must stay incomplete. |

Compare actual case identities, skips, artifacts and diagnostics across all groups. Include Bumper rule failures, optional Mr Review host and Catalyst checks, both controller preflights and every browser project. Rehearse Linux lint and models as separate jobs without Apple tools, alongside the complete Mac workload. Keep the tool suite and browsers on Macs. If coverage differs, leave the affected jobs in place.

Keep fresh rendering in the [project build step](../../Tests/Project.swift) under the existing [snapshot contract](../../Tools/AGENTS.md#install-site-snapshots). The [handoff trial](ci-layout-results.md#can-the-installer-pages-move-off-the-builder) proved correctness but left the cost of earlier delivery unresolved.

Revisit [the workflow tests](../../Tools/CI/Tests/test_ci_workflows.py) and [native verifier](../../.circleci/verify_coverage.py) together. Fast keeps one unit report and four snapshot reports, including empty intake. Keep grouped tests together and check the full inventory exactly once. All workers in each job must agree on its identity. Check each job against the provider record for the current attempt.

The [local verifier trial](ci-layout-results.md#why-did-git-delay-the-result-twice) suggests a smaller checkout. If the migration tries it, compare the independently discovered inventory with full checkout on the same merge, including a new suite in intake. Missing source, attribution to another workflow or missing results must still fail. Retain the full checkout until that holds on hosted jobs.

## Would the weekly report notice a lost job?

The [PR cost collector](../../Tools/Reports/ci_cost_circleci.py#L176-L210) recognizes specific CircleCI workflow names and requires `iOS CI` to record success. In a [synthetic replay](README.md#what-did-the-workflow-rename-hide), changing one workflow name made a failed attempt and its retry disappear from the PR totals.

[07.3 replayed real workflow records](ci-layout-results.md#how-did-we-check-cost) as PR inputs. The collector ignored every trial name. [07.4](ci-schedule-results.md#would-the-report-catch-a-missing-failure) found that renaming just the failed attempt can leave a plausible green row while hiding 11,516 credits. Compare each attempt’s ID, status and price with the original workflow records, including failures and cancellations. Check the expected list before filtering by name.

![The same synthetic PR costs 120 credits and takes 50 seconds. An unrecognized workflow name hides both web attempts and yields 100 credits and 30 seconds in the report.](illustrations/ci-retry.svg)

The [weekly reader](../../Tools/Reports/ci_cost_circleci.py#L50-L89) also requires an `iOS CI` run somewhere in the date range. [The replay](README.md#what-did-the-workflow-rename-hide) worked during overlap and failed after the last old run left the window. Test a window before the move, one spanning both names and one with only the new name. Still reject missing history.

Reconcile attempts, credits and failures against [the weekly audit](../../CI_COST.md#how-to-read-the-weekly-audit). Its clock runs from pipeline creation to simultaneous CircleCI success. Keep [07.1’s contributor wait](07.1-measure-ci.md#2-when-did-the-developer-get-an-answer) separate. It starts with the request and includes all required results, across both providers during overlap. Track upper lint separately from full PRs.

Keep GitHub runtime, main runs and release costs identifiable. Compare full-run timings and usage with [the separate Mac and Linux measurements](07-circleci-macos.md#what-would-we-compare) before handing the baseline to [08](08-affected-checks.md#would-a-smaller-run-help).

## How do we switch required checks?

**Prepare the triggers.** Recheck [the mapping from six requirements to one candidate](07-circleci-macos.md#where-does-each-required-check-go). Use a distinct candidate name during overlap. Keep the old jobs reporting for their existing events. A skipped job under an old name cannot stand in for them. If a trigger needs a live setting, coordinate setup separately with the owner under [Q-13](README.md#questions-and-resolutions). Leave protections in place. Preserve [stable names and required CircleCI web coverage](../../Tools/AGENTS.md#ci-validation). If the approved design requires changing that contract, update the rule and its workflow tests together before cutover.

**Verify both sets of jobs with settings unchanged.** Compare bottom and upper PRs, a promotion, the `NO-CI` title opt-out, main pushes and manual runs. Exercise success, failure, cancellation, missing results and retries. A skipped placeholder cannot satisfy a required result. If the event or result cannot be observed, stop before cutover.

**Retry and overlap.** Exercise overlapping main and PR runs on [one fixed assignment](07.4-ci-modes.md#outcome). Count the failed attempt and the retry. Include both Linux jobs on a full restart. [07.4’s estimate](ci-schedule-results.md#what-happens-to-the-bill-when-a-run-stops) reused their GitHub results. Verify the new job identities against independent provider records. Reject inherited reports, missing commands and evidence from the wrong event. A diagnostic rerun alone cannot repair a missing full result.

**Owner-authorized switch.** Require replacements only after confirming delivery on the relevant events. Keep the original jobs reporting through a fresh run. Retire old requirements before removing old jobs. On a mismatch keep the original jobs available and restore the last verified requirements with the owner.

## Review focus

- [Failure cases](#what-has-to-fail-on-both-sides) Can a changed job name or a stale report hide a missing check?
- [Reporting](#would-the-weekly-report-notice-a-lost-job) Does a failed first attempt still cost the same after a rename?
- [Cutover](#how-do-we-switch-required-checks) Does upper lint leave the full result outstanding until a fresh run after promotion?

## Refinement trigger and resume point

Use [07’s decision](07-circleci-macos.md#refinement-trigger-and-resume-point) to refine the rehearsal against the [check map](07-circleci-macos.md#where-does-each-required-check-go) and the actual commands from 05.2, 06a, [06a.5](06a.5-ruby-scope.md) and 06b. Identify the independent source of expected checks and actual attempts. Specify the trial budget, proof on real stack events, reporting, rollback and owner decisions before cutover. Keep test selection off.

[US-01–05 and R-01, R-03, R-06, R-10, R-12, R-15–16, R-19 and R-21](README.md#requirements) apply. Preserve [X-01–03](README.md#not-required-and-explicitly-avoided) and the [CI grouping rule](README.md#how-should-we-group-ci-checks). No migration has started.
