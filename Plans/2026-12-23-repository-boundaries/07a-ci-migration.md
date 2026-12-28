# 07a · Move Mac validation to CircleCI and verify every result

- Status: outline
- Depends on: [07 · Agreed layout](07-circleci-macos.md), [05.2 · Offline site check](05.2-offline-assembly.md), [06a · Independent commands](06a-command-ownership.md)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

A provider move can turn a missing check into a green PR or make an expensive retry disappear from the weekly report.

1. **Implement the full layout agreed in 07.** Move remaining Mac validation to CircleCI. Keep upper PR checks light and preserve full runs for bottom PRs and main. [07.4](07.4-ci-modes.md#outcome) recommends one schedule.
2. **Prove the new jobs catch the same failures.** Run the replacements alongside the current checks before switching required results.
3. **Verify reporting and recovery.** Count every validation attempt and show how to restore the previous gates before retiring them.

## What happens when a PR moves down the stack?

Suppose A targets `main` and B targets A. B gets guidance and lint. Once B directly targets `main` it needs fresh full results. Verify how the [stack base](https://docs.github.com/en/pull-requests/reference/stacked-pull-requests) and the immediate base reach both providers. Check the proposed merge’s two parents on CircleCI before executing PR code.

An installable build uses B’s exact head. Run the unsigned installation checks on that source with both the controller on `main` and B’s proposed controller. Keep signing credentials out of validation. Use main’s controller for distribution. Never reuse PR tools, caches or validation artifacts in privileged jobs. Keep [Flyover’s published captures](../../.circleci/config.yml) isolated from PR caches even though the recorder is unsigned.

The two [upper merges in 07.3](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) had a different first parent from the base supplied to CircleCI. Verify the relationship on a real upper PR before moving lint. Keep upper and full results distinct and preserve the parent check.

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
| Missing snapshot report or mixed retry attempts | Reject a missing result, even for empty intake. Also substitute a whole job from a prior attempt on the same build. Compare with [the provider’s job IDs](ci-layout-results.md#can-the-split-preserve-coverage). |
| Removed or filtered final verifier | An independent workflow check catches the omission. The required result must stay incomplete. |

Compare actual case identities, skips, artifacts and diagnostics across all groups. Include Bumper rule failures, optional Mr Review host and Catalyst checks, both controller preflights and every browser project. Prove each proposed Linux group works without Apple tools. If parity fails, keep the group together on a CircleCI Mac.

Keep fresh rendering in the [project build step](../../Tests/Project.swift) under the existing [snapshot contract](../../Tools/AGENTS.md#install-site-snapshots). The [handoff trial](ci-layout-results.md#can-the-installer-pages-move-off-the-builder) proved correctness but left the cost of earlier delivery unresolved.

Revisit [the workflow tests](../../Tools/CI/Tests/test_ci_workflows.py) and [native verifier](../../.circleci/verify_coverage.py) together. The verifier expects a single unit report. If the split wins, require both unit reports, keep grouped tests together and check that assignments cover the full inventory exactly once. All workers in each job must agree on its identity. Check each job against the provider record for the current attempt.

The [local verifier trial](ci-layout-results.md#why-did-git-delay-the-result-twice) suggests a smaller checkout. If the migration tries it, compare the independently discovered inventory with full checkout on the same merge, including a new suite in intake. Missing source, attribution to another workflow or missing results must still fail. Retain the full checkout until that holds on hosted jobs.

## Would the weekly report notice a lost job?

The [PR cost collector](../../Tools/Reports/ci_cost_circleci.py) recognizes specific CircleCI workflow names and requires `iOS CI` to record success. In a [synthetic replay](README.md#what-did-the-workflow-rename-hide), changing one workflow name made a failed attempt and its retry disappear from the PR totals.

[07.3 replayed real workflow records](ci-layout-results.md#how-did-we-check-cost) as PR inputs. The collector ignored every trial name. [07.4](ci-schedule-results.md#would-the-report-catch-a-missing-failure) found that renaming just the failed attempt can leave a plausible green row while hiding 11,516 credits. Compare each attempt’s ID, status and price with the original workflow records, including failures and cancellations. Check the expected list before filtering by name. Verify old and new names before switching.

![The same synthetic PR costs 120 credits and takes 50 seconds. An unrecognized workflow name hides both web attempts and yields 100 credits and 30 seconds in the report.](illustrations/ci-retry.svg)

Reconcile attempts, credits and failures against [the weekly audit](../../CI_COST.md#how-to-read-the-weekly-audit). Its clock runs from pipeline creation to simultaneous CircleCI success. Keep [07.1’s contributor wait](07.1-measure-ci.md#2-when-did-the-developer-get-an-answer) separate. It starts with the request and includes both providers. Test old and new names during the reporting window, including any new upper-only workflow. Keep GitHub runtime, main runs and release costs identifiable. Compare full-run timings and usage with [07’s estimate](07-circleci-macos.md#what-would-we-compare) before handing the baseline to [08](08-affected-checks.md#would-a-smaller-run-help).

## How do we switch required checks?

**Prepare the triggers.** Record [the six existing required results](01-run-every-test.md#how-it-works), their owning apps and proposed replacements. If a trigger needs a live setting, coordinate setup separately with the owner under [Q-13](README.md#questions-and-resolutions). Leave protections in place. Preserve [stable names and required CircleCI web coverage](../../Tools/AGENTS.md#ci-validation). If the approved design requires changing that contract, update the rule and its workflow tests together before cutover.

**Verify both sets of jobs with settings unchanged.** Compare bottom and upper PRs, a promotion, the `NO-CI` title opt-out, main pushes and manual runs. Exercise success, failure, cancellation, missing results and retries. A skipped placeholder cannot satisfy a required result. If the event or result cannot be observed, stop before cutover.

**If a second schedule was chosen**, prove both deliver the same results. Exercise the chosen request signal, a missing signal, promotion with the same head, an edit during a retry and an overlapping main run. Check routing, credits, queue time and coverage by mode. A retry must not combine incompatible assignments. Demonstrate returning to a single verified schedule without changing which checks run.

**Owner-authorized switch.** Require replacements only after confirming delivery on the relevant events. Keep the original jobs reporting through a fresh run. Retire old requirements before removing old jobs. On a mismatch keep the original jobs available and restore the last verified requirements with the owner.

## Review focus

- [Failure cases](#what-has-to-fail-on-both-sides) Can a changed job name or a stale report hide a missing check?
- [Reporting](#would-the-weekly-report-notice-a-lost-job) Does a failed first attempt still cost the same after a rename?
- [Cutover](#how-do-we-switch-required-checks) Can every stack position still obtain the required results before an old check disappears?

## Refinement trigger and resume point

After the owner chooses a layout under [Q-44](README.md#questions-and-resolutions), use the [baseline after the tool and web migrations](07-circleci-macos.md#refinement-trigger-and-resume-point) and the actual commands from 05.2, 06a, [06a.5](06a.5-ruby-scope.md) and 06b to map each old result to its replacement. Resolve provider and cost-reporting assumptions. Specify the parallel trial, rollback procedure and owner decisions before cutover. Keep test selection off.

[US-01–05 and R-01, R-03, R-06, R-10, R-12, R-15–16, R-19 and R-21](README.md#requirements) apply. Preserve [X-01–03](README.md#not-required-and-explicitly-avoided) and the [CI grouping rule](README.md#how-should-we-group-ci-checks). No migration has started.
