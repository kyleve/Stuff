# 07a · Move validation to CircleCI and verify every result

- Status: complete
- Depends on: [07 · Agreed layout](07-circleci-macos.md#outcome), [05.2 · Offline site check](05.2-offline-assembly.md#outcome), [06a · Independent commands](06a-command-ownership.md#outcome)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

**[Implementation and evidence](#outcome).** The [comparison](#comparison-on-820) identified `PR validation - 5f599fdc` from CircleCI app `18001`. It became the sole requirement before [#820](https://github.com/kyleve/Stuff/pull/820) merged. The [rollout](#after-the-switch) covers main, the first ordinary PR and the first updated stack.

A passing manual run can share a commit with a PR that has never tested its proposed merge.

1. **Give full PR validation its own result.** One CircleCI workflow runs [Fast, the full 11-job schedule](07-circleci-macos.md#where-does-each-required-check-go). Reuse the work for main and manual runs under separate names. Upper PRs get two lint jobs.
2. **Test what happens when work goes missing.** Have the existing workflow tests check the commands and the Linux verifier check the actual jobs. Break each independently.
3. **Switch once with the owner.** [Compare both sets of results](#how-do-we-switch-required-checks) on the same PR. Other open PRs must update before merging. Keep earlier runs in the weekly audit.

### When could #820 merge?

| Stage | What GitHub requires | What a contributor sees |
| --- | --- | --- |
| Compare on #820 | Six current results | Old and proposed checks on the same merge. |
| Push the final layout | Same six results | The new workflow runs alone. Missing old checks block merging. |
| Request a manual run at that head | Same six results | The manual run passes under its own name. The PR result stays unchanged. |
| Owner switches once | One verified CircleCI result | #820 can land. Other PRs update before merging. |
| Next stack | Same full PR result | Lint above the bottom. Full validation after promotion. |

## What happens when a PR moves down the stack?

A contributor sees **Upper lint** while a PR targets the preceding branch. A manual request can separately pass **Manual validation**. After the lower PR lands, only a new **PR validation** on the proposed merge can qualify. If the stack update produces no fresh result, push a new commit and wait for full validation. A green lint or manual run cannot unlock the merge.

[GitHub can take the result from the head](README.md#what-can-a-pr-job-verify-without-a-token). [CircleCI uses the workflow name](https://circleci.com/docs/guides/integration/status-updates/) and a pipeline definition suffix for GitHub checks. The previous [`iOS CI` workflow](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L619-L643) served PRs, main and manual requests. Giving that shared workflow a new name would preserve the ambiguity.

### Which tree should lint use?

![In stack 837, GitHub merged main with PR 835’s head. It used that merge and PR 836’s head to form the next test merge, then repeated the operation for PR 838.](illustrations/ci-stack-parents.svg)

The [observed chain](README.md#what-actually-starts-a-promoted-pr) explains why [the previous parent check](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L63-L93) would reject upper PRs. For #836 the branch underneath ended at `e06fa8dcd`. The first parent was `a874b4617` because GitHub had already combined that branch with main. Replacing the first parent with the branch tip would test a different tree.

**Check the source before executing checkout code.** Keep the direct path unchanged. Require the ordered pair of event base and event head for a bottom PR. A previously stacked PR can still be position 2 when it directly targets main.

For upper lint, read the current public PR and [stack](https://docs.github.com/en/rest/pulls/stacks#get-a-pull-request-stack). Require agreement with the event’s repository, PR, head, immediate base and target. Start at `stack.base.sha` from the PR response and follow the open layers from main through this PR. In the fetched Git history, each test merge must have the preceding merge and this layer’s head as its two parents, in order. The bottom layer starts at that main commit. Match the last merge to GitHub’s current merge ref. Ignore higher layers. No local synthesis.

Use one PR read and one stack read per lint job. Walk the commit parents locally. [Unauthenticated requests share a limit per IP](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api). Reject a missing layer, changed ref, ambiguous stack, rate limit or unknown response before running PR files. Confirm both lint jobs got the same merge. Do not add credentials or relax the direct check.

### What if promotion changes no code?

[Two earlier promotions](README.md#what-actually-starts-a-promoted-pr) changed the head and triggered CircleCI. Neither tells us what happens when only the base changes.

Rehearse [promotion](README.md#q-86) locally with and without a head change. Start with an upper pass and a manual pass. Also try a previous full result for different parents and a late retry. Inspect the interval **before** new jobs start as well as their final state. An old success can still be visible before the new run starts.

**What a green check proves.** Separate names distinguish a PR from lint, main and manual runs. They cannot distinguish two PR events on the same head. [GitHub showed the checks on the head](README.md#what-can-a-pr-job-verify-without-a-token) and `strict` was off. Keep the current branch settings on how far a PR may fall behind main.

**What the person merging must verify.** At the switch and on promotion, match the PR, event time, head, proposed merge and ordered parents to the successful run. Use `gh pr view NUMBER --json number,baseRefOid,headRefOid,potentialMergeCommit` and `gh api repos/kyleve/Stuff/git/commits/MERGE_SHA`. Compare with the checkout record again immediately before merging.

For example, an old success in the history while the new requirement is pending means the PR is still blocked. If no new run starts, push a fresh commit and verify again. If GitHub **counts the old success** as satisfying the new requirement, pause the rollout and report the gap to the owner.

After the switch, observe the [next real stack](README.md#post-merge-cleanup-and-verification). Record the upper lint and manual results, both heads, immediate bases, merge parents and times around the lower merge. Do not add a service to watch for promotions.

## What should we build first?

Work from the repository root. Keep each step separately reviewable. Preserve [the validation contract](../../Tools/AGENTS.md#ci-validation) and [the old event routes](07-circleci-macos.md#what-does-each-event-need) until the comparison passes. Use disposable copies for deliberately broken configurations.

### Share the full run across three events

In [CircleCI config](../../.circleci/config.yml), share one full job list across three exclusive routes. During comparison, keep the [Actions jobs](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) and [required iOS workflow](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L619-L643) as controls. Limit extra runs to [the trial](#how-much-may-the-rehearsal-cost). Give jobs distinct display names during overlap because GitHub also receives job statuses.

| Proposed workflow | Eligible input | Work |
| --- | --- | --- |
| Upper lint | Upper PR in a stack targeting main | Mac lint with guidance, Python and web lint on Linux. No rule tests, simulators or browsers. |
| PR validation | PR directly targeting main | Fast on the verified merge. Only this workflow is a candidate requirement. |
| Main validation | Push to main | Fast on the pushed commit. Keep every push independent. |
| Manual validation | Explicit full request | Fast on the selected revision. Reject mismatched config and source. |

Keep the [current title policy](../../Tools/README.md#continuous-integration) at both PR positions. `NO-CI` suppresses validation without producing a pass. Push after removing it. Exclude unrelated branches, tags, schedules and release requests. Keep hooks disabled. No validation job gets a signing context, release cache, upload authority or API secret. Retain the separate control checkouts and cache boundaries for publication, archives, Flyover and audiences.

Use the [07 command map](07-circleci-macos.md#where-does-each-required-check-go) as the migration checklist. For example, a new basic Mac lint should join the [private command group](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/lint.py#L15-L29) once. Invoke that group locally and from both routes. Keep `./lint`, architecture checks and the full-only lint rule tests distinct. Add a workspace or snapshot suite through its existing owner. Do not create a parallel suite registry.

Keep both Linux jobs independent and the [four npm installs](07-circleci-macos.md#why-does-an-ios-build-install-npm-dependencies). Preserve tool and browser coverage on Mac, one iOS build, grouped bundles, the compiled inventory comparison and four snapshot workers including empty intake. Keep the full verifier checkout and the [12 fresh fixture pages](../../Tools/AGENTS.md#install-site-snapshots). Exclude checkout optimization, reassignment and test selection.

Run the host suites on the merge. Generate the unsigned project from a separate exact head. Run the [deployed and proposed controllers](../../.circleci/config.yml) against that same source. Record both controller revisions. [Both checks now use Python](06a.5-ruby-scope.md#retiring-the-ruby-fallback). Main and manual runs use the pushed or selected commit as source.

### Make an incomplete run fail

A green workflow can omit a filtered prerequisite. [Config validation accepted that mistake](ci-layout-results.md#what-could-incorrectly-turn-a-check-green). Use two checks that already exist.

| Owner | What it can prove | What catches its own omission |
| --- | --- | --- |
| [Repository tool tests](../../Tools/CI/Tests/test_ci_workflows.py) | Required commands and their conditions appear in the actual config. Both unsigned checks and the final verifier are mandatory. | The verifier checks for a successful tools job and fresh evidence that the workflow tests ran. |
| [Linux coverage verifier](../../.circleci/verify_coverage.py) | The expected jobs ran in this workflow. The native reports belong to those jobs and cover this build. | Tool tests reject a removed, filtered or disconnected verifier, including a job with the verification command removed. |

**Check the configuration CircleCI used.** Record [`pipeline.config.sha`](https://circleci.com/docs/reference/variables/#pipeline-values), the checkout revision and the tested merge separately. Inspect the YAML as data from the configuration revision, even if it differs from the merge. Never execute code from that checkout to inspect it. Test a missing command even when the containing job exits zero. Exercise a broken controller on each side so the presence of a command string alone cannot establish behavior.

**Check the actual attempt.** Extend the current Linux job to wait for every preceding branch of the workflow. Compare [the provider’s job list](README.md#what-can-a-pr-job-verify-without-a-token) for `CIRCLE_WORKFLOW_ID` with the expected roles in the agreed map. Get every page under one short deadline. Expect one current verifier with this job’s ID and ten successful predecessors. The verifier cannot require its own completed status. Match the [build manifest](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/verify_coverage.py#L81-L113) to this workflow and tested commit. Check the unit report and all four snapshot reports against that manifest and their actual job IDs. The four share one parallel job ID.

Keep policy separate from the public read. Unknown, duplicate, absent or stale evidence fails with a named reason. Reuse the existing reports. For checks without machine-readable results, pass only the missing completion evidence through the current workspace, tied to the workflow, job and tested revision. A failed command cannot write success first. Do not copy the migration comparison into production.

Remove each guard in turn and require the other to fail. Then point the full workflow at the two lint jobs in a disposable config. Both guards would disappear. The independent comparison against [07’s job map](07-circleci-macos.md#where-does-each-required-check-go) must flag that change before submission. Review changes to the workflow list against that same map. Checks in PR code cannot enforce their own presence after wholesale replacement.

## Would the weekly report notice a lost job?

[The collector](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L176-L210) accepts only known workflow names. In [this replay](README.md#what-did-the-workflow-rename-hide), a failed run and its retry disappeared together. [07.4](ci-schedule-results.md#would-the-report-catch-a-missing-failure) also found that renaming **only the failure** can hide 11,516 credits behind a plausible green row.

![The same synthetic PR costs 120 credits and takes 50 seconds. An unrecognized workflow name hides both web attempts and yields 100 credits and 30 seconds in the report.](illustrations/ci-retry.svg)

[The weekly reader](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L50-L89) also requires `iOS CI` somewhere in the window. [A replay](README.md#what-did-the-workflow-rename-hide) passed during overlap and failed after the last old run aged out.

**Count what ran.** Match the unfiltered attempts from CircleCI run search with [Insights charges](ci-layout-results.md#how-did-we-check-cost) by ID before grouping by workflow name. Include failures, retries and cancellations. Refuse an incomplete response or missing charge. Verify the names of the observed workflows against the agreed routes. Keep historical names readable.

**Keep gaps visible.** [Six of 25 historical events](README.md#can-the-weekly-report-reconstruct-a-prs-position) had no workflow list. They lack the base and title needed to reconstruct the intended work. Use original event data when available. Otherwise show the missing evidence separately. Never infer a prior opt-out from today’s PR or count an unknown event as a success. A known full request with a missing job must fail the comparison.

In [the audit](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost.py#L147-L203), group by PR pipeline. Separate trial charges, upper lint, main, manual and releases from ordinary full PRs. Replay old, mixed, new-only and reverted histories with a failed attempt, a retry, a promotion and an opt-out. A trial pass cannot hide a failed control.

Preserve the [weekly clock](../../CI_COST.md#how-to-read-the-weekly-audit) from pipeline creation to simultaneous required CircleCI success. [Contributor wait](07.1-measure-ci.md#2-when-did-the-developer-get-an-answer) starts at the request and includes GitHub during the comparison.

## What has to fail on both sides?

Compare old and new checks against the same revision and event. Start with local changes to one input at a time. Restore the good input and require a pass. For new safeguards compare the old behavior with the required failure.

| Break one thing | Expected result |
| --- | --- |
| Malformed Apple string catalog | Replay a recorded upper event locally. Lint fails without a simulator. Verify the live trigger, merge and app on the [next ordinary stack](README.md#post-merge-cleanup-and-verification). |
| Broken link from a new site to the app library | The individual builders pass. [05.2](05.2-offline-assembly.md#how-can-ci-check-the-whole-site) fails by itself and in full validation on the tested revision. No Pages upload occurs in validation. |
| Mac host test failure | Download the host log, Xcode result, Tuist session and crash reports. Keep [the full directory copy](ci-layout-results.md#what-could-incorrectly-turn-a-check-green). Include an `xctest` report and a nested file. An unverified checkout must supply nothing. |
| Failing backup upgrade | [The migrated backup check](06a.3-python-tools.md#what-can-move-independently) fails even if the worker never requests macros. |
| Missing gem tests or a broken controller | [The packaged suite and both unsigned probes](06a.1-fastlane-gem.md) need separate evidence. Break each independently. Then omit a controller command and leave its job green. Full validation must stay incomplete. |
| Omitted Bumper rules or lint rule tests | Exercise a real violation and a failing rule test. A green source check cannot replace a missing test. |
| Empty browser report | Fail the affected project. Compare case names, expected skips and a failing trace for [each browser project](07-circleci-macos.md#what-proves-the-web-checks-survived). |
| Missing model result or canceled tool job | Require positive results for both tools and models. Reject model evidence from a previous attempt on the same revision. |
| Missing snapshot report or mixed retry attempts | Require a report from every worker, including the worker for new suites when it has no tests. Also substitute a whole job from a prior attempt on the same build. Compare with [the provider’s job IDs](ci-layout-results.md#can-the-split-preserve-coverage). |
| Removed or filtered final verifier | An independent workflow check catches the omission. The required result must stay incomplete. |

Use [07.3’s examples](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) to compare the actual commands, test identities and failure messages. Keep CreditKit, backups and macros individually visible. Try the Mr Review API and Catalyst conditions separately and together with fixtures while their sources are absent. Claim real builds only when present.

## How much may the rehearsal cost?

**[Up to about $100 extra](README.md#q-87), local checks first.** Plan $80 for comparisons and hold $20 for failures and retries. [Fast cost about $7 in CircleCI compute](ci-layout-results.md#how-did-we-check-cost) before combining Linux. Allow at least $10 per additional full attempt for planning. Reprice using current rates, timeouts, transfers and any additional Actions runs before starting. Include both sides if a push exists only for the trial.

| Order | What to run | Why it earns the cost |
| --- | --- | --- |
| 1 · Local | Run the commands below. Replay the event table, both kinds of promotion and every [failure above](#what-has-to-fail-on-both-sides). | Catch omitted jobs even when the provider accepts the YAML. |
| 2 · Isolated manual | Use [07.3’s disposable branches](07.3-ci-layouts.md#how-do-we-isolate-each-run) for a failing host probe, cancellation and a clean restart. Exercise public reads from inside a job and download the failure evidence. | A laptop cannot prove which files are downloadable or which provider IDs a running job can see. |
| 3 · Real PR | Compare the two layouts once on #820. Run the final layout on its own, then check the separate manual result at that head. | Only a real PR proves which result GitHub receives. |

Limit extra work to the comparison on #820 and explicit manual requests. Include the later manual check on the first stack in this allowance. Leave normal PRs and main out of the trial. Check for an existing attempt after an ambiguous dispatch.

Record links and charges, including failures and cancellations. If the next run and outstanding charges could exceed the remaining allowance, stop. Never count an unknown price as zero.

For an isolated negative case, point both API branch fields at the same disposable revision. Give it a distinct manual-only workflow. Induce the failure in its test input. Never introduce a broken command on the implementation branch. Preserve the affected steps, checkout checks and evidence collection. Run the real full assignment again with valid input. Keep manual evidence separate from PR evidence.

## How do we switch required checks?

The owner chose [#820 as the proof for switching](README.md#q-86). A real promotion follows later.

**Compare once on #820.** Keep all six requirements in place. Record the actual name, reporting app, revision, workflow and checked-out tree for each result. Compare tests, skips and charges. Confirm the new check runs without an API token and includes both Linux jobs alongside the Mac work. Preserve the comparison record before removing the controls.

**Prepare the final layout.** After the comparison passes, remove the trial filters, old `iOS CI` workflow and [Actions validation](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) together. Keep the release workflows.

In the same commit update the [CI contract](../../Tools/AGENTS.md#ci-validation), [workflow tests](../../Tools/CI/Tests/test_ci_workflows.py), [manual command](../../Tools/README.md#manual-full-validation), [root guide](../../README.md), [environments](../../.agents/references/environments.md), [review](../../.agents/skills/code-review/references/repository-checks.md), [merging](../../.agents/skills/github-workflow/references/merging.md) and [audit](../../CI_COST.md). Pin historical references to deleted files to the last revision containing them.

**Verify the final commit.** Ask the owner to hold merges during the handoff. Push to #820. Confirm the new workflow passes on its own while missing old checks still block merging.

**Check the manual route last.** The retired `iOS CI` workflow also handled `manual_full_gate=true`. Using that flag during comparison could replace the control result. Now request it at the same head with matching configuration and source. Confirm only **Manual validation** starts and the PR check stays unchanged.

**The owner switches once.** The [comparison](#comparison-on-820) reported `PR validation - 5f599fdc` from CircleCI app `18001`. Confirm both on the final PR result. [GitHub needs a recent success](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks). Recheck the existing six names, app IDs, strictness and rules immediately before the change. Resolve unexpected differences first.

[Match the tested merge](#what-if-promotion-changes-no-code) before handing off. The owner can then [replace the six requirements](https://docs.github.com/en/rest/branches/branch-protection#update-status-check-protection) with the one app-bound check. Preserve all other settings. Read back the result and verify #820 requires exactly the new workflow. The owner decides when to merge. Other PRs update to the new main and get fresh checks before landing.

**After the owner merges**, follow the [first main run and next stack](README.md#post-merge-cleanup-and-verification). Record which events actually arrived, including whether a push was needed. A failed upper checkout blocks that lint run. A false passing result stops merges and triggers [recovery](#recovery).

### What can 08 use?

The maintainer following the [post-merge checklist](README.md#post-merge-cleanup-and-verification) records the first ordinary bottom PR under the new requirements. The next promoted PR qualifies if its fresh push runs Fast alone. Exclude #820’s wait for the settings change. Start at the push. Record queue, job times, failures, retries and the last required result. Record the first main run separately. Compare with [07’s targets and limitations](07-circleci-macos.md#what-would-we-compare). Neither the comparison run nor a manual run establishes a normal PR wait. Give [08](08-affected-checks.md#would-a-smaller-run-help) the verified assignment and costs, including all four installs. A small sample cannot establish typical latency.

## Acceptance and verification

Use a prepared checkout at the repository root. [Stories](README.md#user-stories), [requirements](README.md#requirements) and [exclusions](README.md#not-required-and-explicitly-avoided) apply throughout.

| What to verify | Procedure | Required evidence |
| --- | --- | --- |
| US-01–04 · R-01, R-06, R-10, R-12, R-15, R-19 | Run the local checks below and [break the inputs](#what-has-to-fail-on-both-sides). Compare with the current [job map](07-circleci-macos.md#where-does-each-required-check-go). | Every required group runs on its intended platform. Broken inputs fail the right check. Restore each input and see it pass. |
| US-01–02 · R-01, R-03, R-16 | Compare [events](#share-the-full-run-across-three-events), both controllers and the provider evidence below. Check the opt-out at both PR positions, including mixed case, and on main. | Only a fresh full PR can qualify. No job gains release access. Main still validates. |
| US-01, US-05 · R-16, R-21 | Compare actual attempts with the [audit](#would-the-weekly-report-notice-a-lost-job). Run `python3 -B -m Tools.ci_cost` for completed weeks. | Reconcile time and cost separately. Compare current-week attempts directly until the report includes them. |
| X-01–03 | Review config, contexts, caches, changed paths and trial records. | No selection, signing, publication, settings edits or merges during verification. |

```sh
Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --group CI --group Reports
python3 -m Tools.Testing.run_unittests .circleci/Tests
./snapshot-shards check
./sync-agents --check
git diff --check
```

After local checks, run `circleci config validate .circleci/config.yml`. A valid config can still omit a job. From an authenticated maintainer checkout, compare the following records before and after the switch.

- Run `gh pr checks 820 --required`, `gh api repos/kyleve/Stuff/branches/main/protection/required_status_checks` and `gh api repos/kyleve/Stuff/rules/branches/main`. Repeat for the next PR. Compare [check runs and statuses on both commits](README.md#what-can-a-pr-job-verify-without-a-token). Reject job and workflow name collisions, skipped checks or an unexpected app.
- Use `circleci api api/v2/workflow/ID/job` and `./circleci-artifacts JOB_UUID` for each relevant attempt. Compare all pages and reports with the recorded workflow, job, config, source and merge. Verify an interrupted run, a late retry and a full restart. A partial rerun cannot supply the missing evidence. A newer PR push may supersede an old push. Keep main and manual runs independent.
- Follow [the rule for trial checks](README.md#which-checks-should-survive-a-trial). Keep coverage and routing invariants with their owners. Remove temporary branches, artificial failures and comparison scripts. Keep only sanitized evidence and links.

## Recovery

If a required input, permission, or price is unknown, stop at the affected step. A false pass, missing trial evidence or exhausted budget leaves the six requirements in place. Cancel only trial work. Restore the last verified config in a focused commit. Use a fresh pipeline, build and workspace for a complete retry.

If the new requirement is active and fails to protect the branch, pause merges. Restore the previous jobs alongside the new workflow, verify the six checks on the recovery PR and have the owner restore the recorded requirements before dropping the failed replacement. Do not disable protection. If a new trigger or persistent coordinator seems necessary, return to [Q-13](README.md#questions-and-resolutions) before adding it.

## Review focus

- [Promotion](#what-if-promotion-changes-no-code) Could an old pass authorize a merge before the new run starts?
- [Incomplete runs](#make-an-incomplete-run-fail) Which surviving check catches an omitted verifier or unsigned probe?
- [Switch](#how-do-we-switch-required-checks) What evidence allows the owner to replace the six requirements?

## Decisions and revisions

December 28, 2026. The owner accepted [one Fast schedule](07-circleci-macos.md#outcome), [a short switch on #820](README.md#q-86) and [local checks first](README.md#q-87). The comparison and the final commit belong in the same PR. The verifier reads one workflow at a time. If implementation introduces shared state or a retry coordinator, reassess [ordering risks](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) first.

## Progress

- [x] Prove routing, coverage and reporting locally.
- [x] Run the bounded comparison and check the actual results on #820.
- [x] Deliver the final layout with [the switch procedure](#how-do-we-switch-required-checks). Require separate proof of each run in [the #820 handoff](https://github.com/kyleve/Stuff/pull/820).
- [x] Reconcile the [comparison](#comparison-on-820) and publish the reviewed change. Keep the [owner switch and live observations](README.md#post-merge-cleanup-and-verification) on the checklist.

## Execution record

December 28. Started at [`bf4089dbf`](https://github.com/kyleve/Stuff/tree/bf4089dbf289829bc2cc33369c0bf60bfdeacd80). Checked #819 and #820, the six app-bound requirements, cleared dependencies and [the reviewed design](README.md#reviewing-the-migration). [Stack observations](README.md#what-actually-starts-a-promoted-pr) and [the stale report example](README.md#what-can-a-pr-job-verify-without-a-token) supply the first checks.

**Groundwork.** The five completed weeks through December 27 included 620 PR pipelines with known workflows and 607 with no workflow evidence. The preview reconciled charges and kept the gaps out of both averages. All 42 reporting tests passed, including failure plus retry, overlap, promotion and rollback. The new checkout check matched [#836](https://github.com/kyleve/Stuff/pull/836) and [#851](https://github.com/kyleve/Stuff/pull/851) in a bare repository with two anonymous reads apiece. It verified 2 and 15 layers respectively. The CI and helper tests rejected stale or reordered parents and mismatched manual revisions. Use the CircleCI project’s organization UUID with `circleci config validate --org` here. Inferred organization lookup returned 403 even though validation with the organization ID succeeded.

**Local verification.** The shared Mac source group checked all 11 catalogs, and the full web worker returned all 364 cases across nine projects with the five expected skips. Each project produced a readable trace for a deliberate HTTP status failure. Empty reports failed. The 13 TLA+ specifications passed, and the shard plan assigned 37, 21, 27 and 0 suites. The full Python suite passed 887 cases before the last review edits. The focused rerun passed 88 CI and reporting tests plus 25 CircleCI helper tests.

In isolated copies, a malformed catalog caused Swift’s JSON error with no filename, a bad cross-product link failed offline assembly, and a bad lint example failed `test:lint`. CreditKit, Where backup upgrades, macros, a packaged gem API change, a missing gem test, a Bumper source violation and a failed Bumper example each stopped the right command. We generated one unsigned project and exercised the old Ruby and proposed Python controllers. Either failure stopped the handoff. Restored inputs passed. Mr Review remains fixture-only here.

**[Review and reassessment](../../.agents/references/architecture.md#reassess-the-result).** Adding a Mac source check now changes one list. Website discovery and native inventory stay with their existing owners. Review caught an unreachable verifier and a conditional build hiding the loss of unsigned generation. Check whole steps and exercise the two conditional paths. Require the YAML CircleCI used to match the verified checkout, even when their commits differ. The updated guards rejected 20 command and configuration changes and removal of each job. A separate comparison caught replacing the whole list with lint. Stale reports, an old job on a current build and cancellation all failed. Local promotion replays with and without a changed head require a fresh PR result and a human check for stale successes. They cannot establish how GitHub treats an old result during promotion.

**Allowance before launch.** Use [the same rates and retention assumptions](ci-layout-results.md#how-did-we-check-cost), rechecked on December 28. Budget $10 per additional full CircleCI run including data, $5 for the host failure and interrupted Linux attempt together, and $5 for the Actions side of comparison. This includes the control and a manual check on the next stack. Use measured attempts below to revise the balance. Timeouts on individual commands and inactivity limits do not cap a whole run’s cost.

### Isolated rehearsal

December 28. Ran `circleci config validate --org` before publishing disposable refs with an API-only workflow. The first Mac paused in Git’s pager because CircleCI allocated a terminal. [Canceled it](https://app.circleci.com/workflow/80c33500-753d-4d15-99c0-e61b6c003808) at 306 credits. Reproduced it locally under a terminal. All three checkout displays now disable paging. The [deliberately interrupted model run](https://app.circleci.com/workflow/76902e81-1f79-4e54-aeab-6b045fd90c83) cost six credits.

[One incorrect macro expectation](https://app.circleci.com/workflow/c4abcddb-86c1-415f-b69b-df71eb995737) failed the host job after attribution and backups passed. `./circleci-artifacts` retrieved all three real logs and four labeled fixtures for an Xcode result, a Tuist session, an `xctest` report and a nested crash report. This checked collection paths. We did not induce a system crash. Cost was 222 credits.

[The clean restart](https://app.circleci.com/workflow/46bb8754-eeb8-4e33-b45f-c9a1355bcb16) ran all 11 jobs on `5103f1ac2`, the assignment at [`b93201653`](https://github.com/kyleve/Stuff/commit/b9320165318c838aec8ffec5e1f0475e2c033dda) with an isolated trigger. The workflow finished in 15:00, including the public job read inside the verifier. We matched the checkout on 14 workers. We downloaded 3,419 iOS results, including two intentional skips, and matched all 364 browser cases with the local run, including five skips. [Insights](ci-layout-results.md#how-did-we-check-cost) reported 12,249 compute credits. The four attempts used 12,783 credits in total ($7.67 before storage or transfer). The first Insights reading showed only 10,206 credits on the full run. It was still missing the slowest snapshot worker and the verifier. We checked the charges again against elapsed time on each worker.

**Why label individual jobs?** GitHub received one status per job in addition to the workflow check. Running a manual request on the same head could hide individual PR failures. [Use the event in the job name](https://github.com/kyleve/Stuff/commit/6ddf0418a28c220aa1cb2561dab1fd970a9c677d). The assignment still appears once. An offline review rejected 99 substitutions of wrong or missing event labels. CircleCI expanded all three full routes to 11 jobs and upper lint to two. Repeated 89 CI and reporting tests and 25 helper tests. Check actual names on #820 before switching.

### Comparison on #820

December 28. [GitHub Actions](https://github.com/kyleve/Stuff/actions/runs/52347586402), [iOS CI](https://app.circleci.com/workflow/1880a338-6397-4642-bdce-32b58e1df300) and [PR validation](https://app.circleci.com/workflow/4d830b48-3311-4bc3-ad9e-4f8ec6f748fe) passed on `11612c48a`. The ordered parents were main `459335479` and [head `41f78d45b`](https://github.com/kyleve/Stuff/commit/41f78d45bc2caea1a15b6f41d945058255276612). CircleCI used the head config. All 22 workers across the two workflows checked out the merge without release contexts. The Mac jobs also checked both unsigned controllers against the exact head.

![Time to each passing GitHub check during the same PR event. The two layouts ran together.](illustrations/ci-07a-comparison.svg)

| GitHub result | App ID | Elapsed |
| --- | ---: | ---: |
| [Lint & Formatting](https://github.com/kyleve/Stuff/actions/runs/52347586402/job/161906600137) | 15368 | 1:07 |
| [Web Checks & Tests](https://github.com/kyleve/Stuff/actions/runs/52347586402/job/161906600192) | 15368 | 2:23 |
| [Bumper Bowling](https://github.com/kyleve/Stuff/actions/runs/52347586402/job/161906600083) | 15368 | 3:25 |
| [Build & Test (macOS)](https://github.com/kyleve/Stuff/actions/runs/52347586402/job/161906600151) | 15368 | 4:15 |
| [Tool Tests](https://github.com/kyleve/Stuff/actions/runs/52347586402/job/161912519792) | 15368 | 9:53 |
| [iOS CI - 5f599fdc](https://github.com/kyleve/Stuff/runs/161906593720) | 18001 | 15:11 |
| [PR validation - 5f599fdc](https://github.com/kyleve/Stuff/runs/161906595233) | 18001 | 15:32 |

Time runs from CircleCI receiving the webhook at 17:27:46 UTC to each check’s completion timestamp. The table puts the six requirements first and the candidate last. Both layouts ran concurrently. [Measure ordinary wait separately](#what-can-08-use).

**What matched.** Downloaded reports agreed by case and outcome for 3,419 native tests (two skips) and 364 browser cases (five skips). The three populated assignment files matched the local plan exactly and the fourth worker reported zero suites. Both web jobs ran 145 unit tests. The old and new logs agreed on 892 Python tool cases, 24 Fastlane cases with 300 assertions, 10 installed catalog tests, 23 GIS checks, 25 CircleCI helper tests, 36 Bumper tests, 30 lint examples and 13 TLA+ specifications. Both Mac host jobs ran one CreditKit check, nine backup tests and 28 macro tests.

The progress display counted 3,322 unit tests in the old worker and 3,323 in the new one. [It parses live log markers](../../Tools/Testing/test_runner.py). Both JUnit exports held the same 3,326 unit cases, including two skips. Use the exported reports for coverage.

**What took longer?** The last snapshot workers finished within a second of each other. The new verifier took 31 seconds to attach the workspace against 15 for the old one. Its check, including the public job lookup, took less than a second. Keep the same full checkout and handoff for now.

**What it cost.** [The audit](../../Tools/Reports/ci_cost_circleci.py) assigns 10,361 credits ($6.22) to the required CircleCI control and 12,331 ($7.40) to comparison. At [the planning rates](ci-layout-results.md#how-did-we-check-cost) 21 Mac and 7 Linux minutes would add $2.18 for Actions. The actual `xcode-27` rate is unknown.

**Why read names from both APIs?** At 17:44 UTC the 90-day Insights summary contained no runs from December 28. It knew only the old name among our six attempts. Run search and the per-workflow Insights endpoints already had all six. Replaying the same PR data failed on the missing candidate charge. Read the pipeline list once and use its names alongside the summary’s. Keep the independent comparison by ID, including unrecognized failures and earlier retries. [The tests](../../Tools/Reports/Tests/test_ci_cost_circleci.py) cover both kinds of omission. The live reader reconciled all 35,475 credits ($21.29) across six attempts, including the failure and cancellations. Allow about $24.40 so far with Actions, storage and transfer.

### Checking the final layout

December 28. Removed the two control workflows and temporary branch filters together. CircleCI validated [the remaining config](../../.circleci/config.yml). Compiling each route separately produced 11 jobs for PRs, main and manual validation and two for upper lint. Mac lint records the merge first. Linux lint rejects a different merge.

- Ran the [local checks](#acceptance-and-verification). The full Python tool suite passed 890 cases, including all seven required workflow checks. The 26 CircleCI helper tests, `npm run lint` and `npm run test:lint` passed. Removing the obsolete Actions cases and adding coverage for the new routes and report reader changed the Python count. The report for the five completed weeks through December 27 matched the output from before the Insights fix byte for byte.
- Each of 52 changes to roles or dependencies failed the workflow tests. These included a filter on each job in turn and a dependency forcing models to wait for lint. A separate replay rejected 25 broken configurations, each missing role and a replacement of the full workflow with lint. Fifteen setup and unsigned build changes failed, including moving the pinned install too late, skipping fixture inputs and returning success before generating a project.
- Compared the jobs, event conditions and parameters for scheduled builds, signing and Flyover with the [previous config](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml). Only checkout and timeout handling changed among their shared commands. Tested checkout and failure propagation locally. Ran no release job, signed no app and deployed no site.

**[Reassessment](README.md#reviewing-the-circleci-implementation).** A manual run and a PR can still share the same head. Two event names now keep their workflow checks and individual job statuses separate. A later PR event can reuse an earlier head, so [checking the ordered parents](#what-if-promotion-changes-no-code) remains essential.

## Outcome

[PR #820](https://github.com/kyleve/Stuff/pull/820) delivers [one full assignment](07-circleci-macos.md#where-does-each-required-check-go) and [two independent checks on coverage](#make-an-incomplete-run-fail). Bottom PRs and main still run all tests. The explicit `NO-CI` opt-out applies only to PRs. [Upper lint and manual validation](../../Tools/README.md#continuous-integration) cannot supply the PR check. The [weekly audit](../../CI_COST.md) preserves old workflows and accounts separately for attempts outside the full PR average.

The [final PR run](https://github.com/kyleve/Stuff/runs/161926354636) tested merge `e5405de9d` with parents `459335479` and `99ed67050`. The separate [manual run](https://github.com/kyleve/Stuff/runs/161935483439) passed on that head without replacing the PR result. [#820](https://github.com/kyleve/Stuff/pull/820) records the switch from six required checks to one, the unchanged `strict: false` setting and the rehearsal costs.

### After the switch

December 28, 2026. The [first main run](https://app.circleci.com/workflow/f7469b1a-ed14-4eda-a12b-0abe61bea04b) passed all 11 jobs on `940f7d1ae`. The push took 15:42 to reach GitHub success, including 15:37 in CircleCI. The 12,383 credits ($7.43) cover validation alone. [Where distribution](https://github.com/kyleve/Stuff/actions/runs/52361638473) passed separately. [Pages failed](https://github.com/kyleve/Stuff/actions/runs/52362825586) until [#855](https://github.com/kyleve/Stuff/pull/855) made mise trust persist across the offline build.

**First ordinary bottom PR.** [#855’s measurement](https://github.com/kyleve/Stuff/pull/855) records queue and run times, job charges and all four npm installs. [Full validation](https://app.circleci.com/workflow/99e56cfe-6f2b-4840-9787-dc6f6165e11d) ran once on `7f292242d`, with parents `940f7d1ae` and `0bae4b7b2`. The [required check](https://github.com/kyleve/Stuff/runs/161962533613) passed 14:40 after the successful push began, 14:07 after the PR opened. The 11 jobs used 14 workers and 52.6 Mac minutes. CircleCI charged 11,289 compute credits ($6.77). The run met the 15-minute target and exceeded the $3 preference. One PR cannot establish typical performance.

iOS units finished 3.3 seconds after the last snapshot worker. Finishing units a minute sooner would have saved about three seconds on this PR. Both suites waited on the same build. The [next main run](https://app.circleci.com/workflow/26918005-7055-4839-a3e8-a2a6dcdbf8b6) took 14:01 and 11,461 credits ($6.88). All three runs reported the same 3,419 native cases and outcomes.

**First updated stack.** On December 28 from 19:20:19 to 19:23:33 UTC, [#836’s Mac and Linux lint jobs](https://app.circleci.com/workflow/3f9926a0-9d03-47f3-a56e-3948e11cce50) both tested `b0789211c`. Its parents were [#835’s proposed merge](https://github.com/kyleve/Stuff/pull/835) `1797361b7` (main `29e3a1a29` plus `bee391d8d`) and [#836’s head](https://github.com/kyleve/Stuff/pull/836) `914e326d0`. GitHub kept #836 blocked after [Upper lint passed](https://github.com/kyleve/Stuff/runs/161974392990).

## Refinement trigger and resume point

[Q-13](README.md#questions-and-resolutions) stays open. Check that a manual pass still leaves an upper PR blocked. On [promotion](#what-if-promotion-changes-no-code), compare the new full result with the current merge and both parents. Record whether a fresh push was needed. [08](08-affected-checks.md) awaits discussion.
