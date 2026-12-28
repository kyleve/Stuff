# 07 · Decide which CI checks should run together

- Status: outline
- Depends on: [07.4 · Scheduling recommendation](07.4-ci-modes.md) for the final decision
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Speeding up one expensive job may save money while leaving developers waiting just as long.

1. **Find what delays a full PR.** [07.1](07.1-measure-ci.md) measures the whole wait and [07.2](07.2-test-performance.md) looks for a small, safe improvement in the tests themselves.
2. **Reconsider every job boundary.** [07.3](07.3-ci-layouts.md) compares complete layouts. [07.4](07.4-ci-modes.md) asks whether using fewer machines to run the same checks could save money when several agents work at once.
3. **Bring one recommendation to the owner.** Preserve the same coverage in every schedule. [07a](07a-ci-migration.md) handles rollout. [08](08-affected-checks.md) evaluates any further savings from test selection.

## What does a good result look like?

For someone waiting on a bottom PR, aim for **under 15 minutes and usually under 10**. Prefer a simple design over extra machinery to hit the softer goal of $3 or less per run. A contributor waiting to merge one PR might want the fastest result. Several agents working in parallel might accept a longer wait for lower cost. Main and other nonblocking work can take longer. Measure whether they delay a contributor’s next PR.

CircleCI is the destination for the remaining Mac checks on GitHub. How to group them and when it is safe to move are open. The [four investigations](README.md#execution-order-and-planning-horizon) build the evidence for this decision. [07.1](07.1-measure-ci.md#outcome) and [07.2](07.2-test-performance.md#outcome) measured the wait and kept the tests unchanged. [07.3](07.3-ci-layouts.md#what-is-open-to-change) compares layouts next.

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

Start with today’s jobs. Move Mac lint, repository tools, Bumper and Mac host tests to CircleCI. Keep the five test Macs that run after the iOS build. Then try [eight test Macs](07.3-ci-layouts.md#what-is-open-to-change), still with one build per run. Evaluate sharing installer pages and moving Linux validation separately so we can tell which change helped.

## Why does an iOS build install npm dependencies?

The iOS builder runs Astro to generate pages for InstallerKit’s WebKit snapshots. Meanwhile the web worker is already setting up the same npm workspaces. Moving page generation there could shorten the Mac build, or leave it waiting behind browser setup.

These are the [four installations](README.md#what-do-the-four-web-installs-buy) in full validation on this stack. Two jobs even have the same name. [05.2](05.2-offline-assembly.md#outcome) added Flyover to the earlier two-site integration test without adding an npm install.

| Job | What the installation supports |
| --- | --- |
| GitHub Linux · Web Checks & Tests | Python and web lint run together. ESLint, Stylelint and the lint rule tests use the npm install. |
| GitHub Mac · Repository tools | [05.2’s integration test](../../Tools/Pages/Tests/test_stage.py#L110-L145) builds InstallerKit, Station Type and Flyover using a synthetic Where capture. |
| CircleCI Mac · Web Checks & Tests | Workspace checks and unit tests, the Flyover command and browser projects. |
| CircleCI Mac · Build iOS Tests | The test project generates 12 offline pages for WebKit from synthetic catalogs. |

The [current contract](../../Tools/AGENTS.md#install-site-snapshots) requires fresh rendering locally and on the iOS builder. Keep those installs constant in the three timed layouts. In [a separate probe](07.3-ci-layouts.md#1-replay-the-three-runs-locally), have another worker in the same run generate the fixture from the same revision. Run the actual snapshot bundle with the iOS builder’s npm workspace install unavailable. Otherwise both jobs might silently generate the pages. Require identical HTML, inlined CSS, artwork and snapshot coverage. Break the handoff and reject a missing or stale fixture.

Count setup, transfer, time spent waiting and the cost of a retry. Keep rendering on the builder if sharing costs more or needs a second inventory of inputs. Release jobs must build from their own trusted inputs.

## What would we compare?

Use the [same inputs](07.3-ci-layouts.md#what-is-open-to-change) to distinguish the effect of moving Mac providers from the effect of changing the work split. Measure changes in setup, handoffs, retry scope, first useful failure and time to green. In [a previous comparison](../../CI_COST.md#snapshot-worker-reduction-on-november-20-2026) snapshots took 66 seconds longer but used 23.2% fewer credits. Unit tests finished last both times.

Compare one schedule against [Fast and Eco](07.4-ci-modes.md) with the same verified work. Extra capacity helps only if the checks that people are waiting for finish sooner.

### Which checks actually require a Mac?

Test portable groups on Linux without Apple tools. Look at the GIS converter, CircleCI helpers, ordinary Python tests, Ruby import check and packaged Fastlane suite separately. Measure the frozen bundle only where required. Include explicit YAML setup even with postinstall hooks disabled. One suite that shells out to Xcode need not dictate the environment for all the others. Keep Xcode-sensitive lint, Swift host tests and simulator work on Mac. Revisit [WebKit’s earlier Linux stall](../../CI_COST.md#measured-complete-validation-after-consolidation) before moving browser coverage. Require the same tests and assertions.

### How do we know the host checks came across?

Before [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip) three checks hid inside one macro invocation. They [now run independently](../../.github/workflows/ci.yml#L171-L178). For every layout map each result through the job to its required status. Use [the migrated Python commands](06a.3-python-tools.md) for the two former Ruby suites. Break CreditKit attribution, Where backup upgrades and Periscope macros one at a time. Keep the separate Mr Review checks when present. Break the [gem suite](06a.1-fastlane-gem.md#which-imports-can-cross-the-boundary) and each controller preflight independently.

Today [`Tool Tests`](../../.github/workflows/ci.yml) reads the outcomes of two jobs in the same Actions workflow. Once repository tools move to CircleCI, the existing `needs.test-tools.result` cannot supply that result. Compare one positive result per provider with [one full CircleCI workflow](07.3-ci-layouts.md#could-one-provider-simplify-the-checks) that also runs both Linux checks. Keep upper lint distinct so it cannot stand in for a full run. A passing tool suite cannot compensate for a missing model result or vice versa.

### What proves the web checks survived?

Use [06b’s web results](06b-web-tooling.md#4-discover-suites-and-check-their-results) as a coverage baseline. Measure checkout, one clean npm install, targeted LFS setup, browser installation, workspace checks, units, the Flyover shell suite and both browser commands. Each Playwright suite builds and serves its site once per run. Compare case identities and outcomes across all nine projects, including the five intentional Flyover skips. Include reports and failure traces in the comparison. The local replay used warm caches. Measure cold and warm runs on the providers.

## Review focus

- [Web setup](#why-does-an-ios-build-install-npm-dependencies) Would sharing a build move browser setup onto the path to every iOS result?
- [Stack events](#what-does-each-event-need) Can an upper PR get fast feedback and still require full checks when its base changes?
- [Comparison](#what-would-we-compare) Does a second schedule offer enough savings to justify maintaining it alongside the fast one?

## Refinement trigger and resume point

[06a.5](06a.5-ruby-scope.md#outcome) and [06b](06b-web-tooling.md#outcome) complete the prerequisites for [07.1](07.1-measure-ci.md). The [01 run](01-run-every-test.md#hosted-verification) and [02 inventory](inventory.md) are historical references. Preserve the [grouping rule](README.md#how-should-we-group-ci-checks) through all four investigations.

After 07.4, summarize the results for the owner under [Q-44](README.md#questions-and-resolutions). This is the decision at the end of 07, with no further trial. Include a check-to-job map, timings, costs, failures and uncovered events. Recommend the simplest layout supported by comparable runs. Prefer the direct move when regrouping adds no measured benefit. Keep one schedule unless a second is worthwhile. If evidence is incomplete or coverage differs, leave affected jobs in place and identify the gap. No provider, trigger, protection or selection change here.

[US-01–05 and R-01, R-03, R-06, R-10, R-12, R-15–16, R-19 and R-21](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). [Q-13–14, Q-43–44, Q-61 and Q-78–79](README.md#questions-and-resolutions) track the follow-up decisions.
