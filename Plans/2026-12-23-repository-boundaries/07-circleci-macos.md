# 07 · Decide which CI checks should run together

- Status: outline
- Depends on: [07.4 · Scheduling recommendation](07.4-ci-modes.md) for the final decision
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Speeding up one expensive job may save money while leaving developers waiting just as long.

1. **Find what delays a full PR.** [07.1](07.1-measure-ci.md) measures the whole wait and [07.2](07.2-test-performance.md) looks for a small, safe improvement in the tests themselves.
2. **Reconsider every job boundary.** [07.3](07.3-ci-layouts.md#outcome) compared complete layouts. [07.4](07.4-ci-modes.md) asks whether a cheaper schedule could work for everyone or just for background runs.
3. **Bring one recommendation to the owner.** Preserve the same coverage in every schedule. [07a](07a-ci-migration.md) handles rollout. [08](08-affected-checks.md) evaluates any further savings from test selection.

## What does a good result look like?

For someone waiting on a bottom PR (one targeting `main`), aim for **under 15 minutes and usually under 10**. Prefer a simple design over extra machinery to hit the softer goal of $3 or less per run. A contributor waiting to merge one PR might want the fastest result. Several agents working in parallel might accept a longer wait for lower cost. Main and other nonblocking work can take longer. Measure whether they delay a contributor’s next PR.

CircleCI is the destination for the remaining Mac checks on GitHub. How to group them and when it is safe to move are open. The [four investigations](README.md#execution-order-and-planning-horizon) build the evidence for this decision. [07.1](07.1-measure-ci.md#outcome) and [07.2](07.2-test-performance.md#outcome) measured the wait and kept the tests unchanged. [07.3](ci-layout-results.md) compared the same work on three layouts. [07.4](07.4-ci-modes.md) compares schedules using those measurements.

## What does each event need?

Use the [event contract](01-run-every-test.md#how-it-works) as the baseline. For each row identify the revision, checks, allowed credentials, failure reports and retry behavior before choosing machines. Preserve [stable required check names and website coverage in the required CircleCI workflow](../../Tools/AGENTS.md#ci-validation) during trials.

| Event | Validation | Separate work |
| --- | --- | --- |
| Bottom PR targeting `main` | Full checks on the proposed merge. Also verify the exact PR head with the deployed and proposed installer controllers, unsigned. | Trusted distribution planning for eligible PR events. Signing needs its own authorization. |
| Upper PR | Guidance and lint only. Keep the quick path independent of simulator and browser setup. | Distribution policy still applies independently. |
| Push to `main` | Full checks on the pushed commit. Count time to green separately from release time. | Eligible app archives and a complete Pages refresh. |
| Manual or scheduled | Run both providers on the same chosen revision for manual validation. | Keep daily audience builds and Flyover recording separate from PR validation. |

A PR title containing `NO-CI` opts out of validation at either position. When an upper PR becomes the bottom PR, require fresh full results even at the same head. Never use an earlier green PR to avoid validating a main push. A [possible Eco request](07.4-ci-modes.md) can change the schedule only. The event still determines which checks must run.

## Which layouts will we time?

[07.3](ci-layout-results.md) compared today’s jobs with moving Mac lint, repository tools, Bumper and Mac host tests to CircleCI. The direct move kept five test Macs after the build. This is the Fast baseline for 07.4. A separate [eight-Mac split](07.3-ci-layouts.md#what-is-open-to-change) finished 67 and 96 seconds sooner in two manual comparisons for $1.66 and $1.32 more. Both counts include intake for new snapshot suites. Each run used one build. We tested installer setup and Linux placement separately.

## Why does an iOS build install npm dependencies?

The iOS builder runs Astro to generate pages for InstallerKit’s WebKit snapshots. Meanwhile the web worker is already setting up the same npm workspaces. Moving page generation there could shorten the Mac build, or leave it waiting behind browser setup.

These are the [four installations](README.md#what-do-the-four-web-installs-buy) in full validation on this stack. Two jobs even have the same name. [05.2](05.2-offline-assembly.md#outcome) added Flyover to the earlier two-site integration test without adding an npm install.

| Job | What the installation supports |
| --- | --- |
| GitHub Linux · Web Checks & Tests | Python and web lint run together. ESLint, Stylelint and the lint rule tests use the npm install. |
| GitHub Mac · Repository tools | [05.2’s integration test](../../Tools/Pages/Tests/test_stage.py#L110-L145) builds InstallerKit, Station Type and Flyover using a synthetic Where capture. |
| CircleCI Mac · Web Checks & Tests | Workspace checks and unit tests, the Flyover command and browser projects. |
| CircleCI Mac · Build iOS Tests | The test project generates 12 offline pages for WebKit from synthetic catalogs. |

[07.3’s separate trial](ci-layout-results.md#can-the-installer-pages-move-off-the-builder) supplied identical pages from another checkout. The actual snapshot bundle passed on a builder with no npm install. Waiting for a whole web job would give up the time saved. Keep [fresh generation on the builder](../../Tools/AGENTS.md#install-site-snapshots). All four installations ran in each layout.

Revisit sharing if earlier delivery can save time after transfer, validation and retry costs. Release jobs must build from their own trusted inputs.

## What would we compare?

Use the [same inputs](07.3-ci-layouts.md#what-is-open-to-change) to distinguish the effect of moving Mac providers from the effect of changing the work split. Measure changes in setup, handoffs, retry scope, first useful failure and time to green. In [a previous comparison](../../CI_COST.md#snapshot-worker-reduction-on-november-20-2026) snapshots took 66 seconds longer but used 23.2% fewer credits. Unit tests finished last both times.

[Two slow Git transfers](ci-layout-results.md#why-did-git-delay-the-result-twice) delayed the current layout on different jobs. Keep checkout time visible when comparing schedules. Both checkout steps run on CircleCI in every layout.

For [Fast and Eco](07.4-ci-modes.md), compare the [whole bill](ci-schedule-inputs.md#what-did-the-two-rounds-cost) and each blocking PR’s wait against giving everyone the direct move. If Eco preserves the same results and wait for less money, consider using it alone. Under [Q-85](README.md#q-85), a second schedule needs at least $1 saved per successful background run within 20 minutes, without slowing a waiting PR. [Paying extra for speed](README.md#q-84) cannot justify two schedules.

### Which checks actually require a Mac?

The [Linux probes](ci-layout-results.md#which-tool-checks-need-a-mac) identified portable checks alongside the Python skips and Fastlane’s Xcode requirement. Keep full Python and Fastlane coverage on Mac. Keep Xcode-sensitive lint, host tests and simulator work there too. Revisit [WebKit’s earlier Linux stall](../../CI_COST.md#measured-complete-validation-after-consolidation) before moving browser coverage. Require the same tests and assertions.

### How do we know the host checks came across?

Before [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip) three checks hid inside one macro invocation. They [now run independently](../../.github/workflows/ci.yml#L171-L178). For every layout map each result through the job to its required status. Use [the migrated Python commands](06a.3-python-tools.md) for the two former Ruby suites. Break CreditKit attribution, Where backup upgrades and Periscope macros one at a time. Keep the separate Mr Review checks when present. Break the [gem suite](06a.1-fastlane-gem.md#which-imports-can-cross-the-boundary) and each controller preflight independently.

Today [`Tool Tests`](../../.github/workflows/ci.yml) reads the outcomes of two jobs in the same Actions workflow. Once repository tools move to CircleCI, the existing `needs.test-tools.result` cannot supply that result. The [result map and Linux trial](ci-layout-results.md#can-one-result-cover-validation) show what each provider can enforce. One CircleCI result still needs evidence for every required check on the same source and attempt. A green host job could hide a missing controller command. Keep upper lint distinct so it cannot stand in for a full run. A passing tool suite cannot compensate for a missing model result or vice versa.

### What proves the web checks survived?

[07.3](ci-layout-results.md#did-website-coverage-change) timed the website steps and compared the same cases across all nine browser projects, including five intentional Flyover skips. Keep the [06b coverage](06b-web-tooling.md#4-discover-suites-and-check-their-results) and the [failure diagnostics](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) for any schedule.

## Review focus

- [Web setup](#why-does-an-ios-build-install-npm-dependencies) Would sharing a build move browser setup onto the path to every iOS result?
- [Stack events](#what-does-each-event-need) Can an upper PR get fast feedback and still require full checks when its base changes?
- [Comparison](#what-would-we-compare) Does slower work save enough without delaying the next PR?

## Refinement trigger and resume point

[06a.5](06a.5-ruby-scope.md#outcome) and [06b](06b-web-tooling.md#outcome) complete the prerequisites for [07.1](07.1-measure-ci.md). The [01 run](01-run-every-test.md#hosted-verification) and [02 inventory](inventory.md) are historical references. Preserve the [grouping rule](README.md#how-should-we-group-ci-checks) through all four investigations.

After 07.4, summarize the results for the owner under [Q-44](README.md#questions-and-resolutions). This is the decision at the end of 07, with no further trial. Include a check-to-job map, timings, costs, failures and uncovered events. Recommend the simplest layout supported by comparable runs. Compare both single schedules before recommending a split. Prefer the direct move when regrouping adds no measured benefit. If evidence is incomplete or coverage differs, leave affected jobs in place and identify the gap. No provider, trigger, protection or selection change here.

[US-01–05 and R-01, R-03, R-06, R-10, R-12, R-15–16, R-19 and R-21](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). [Q-13–14, Q-43–44, Q-61, Q-78–79 and Q-84–85](README.md#questions-and-resolutions) track the follow-up decisions.
