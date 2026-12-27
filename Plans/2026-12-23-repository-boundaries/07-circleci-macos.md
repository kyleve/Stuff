# 07 · Decide which CI checks should run together

- Status: outline
- Depends on: [01 · Full validation](01-run-every-test.md), [02 · Inventory and trials](02-boundary-trials.md), [06b · Web workspace checks](06b-web-tooling.md), [06a.5 · Final tool requirements](06a.5-ruby-scope.md)
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Four jobs install web dependencies during a full run, but sharing an installation could make the slowest job wait longer.

1. **Start with the results each event needs.** Trace each check to the source it tests, the tools and permissions it needs and the result that proves it ran.
2. **Compare two ways to move GitHub’s Mac checks to CircleCI.** Keep today’s jobs intact in one trial. In the other, regroup checks that can share setup. Keep full coverage in both.
3. **Recommend one full layout for review.** [07a](07a-ci-migration.md) implements the agreed design. [08](08-affected-checks.md) evaluates any further savings from test selection.

## Why does an iOS build install npm dependencies?

The iOS builder runs Astro to generate pages for InstallerKit’s WebKit snapshots. Meanwhile the web worker is already setting up the same npm workspaces. Moving page generation there could shorten the Mac build, or leave it waiting behind browser setup.

These are the [four installations](README.md#what-do-the-four-web-installs-buy) in full validation on this stack. Two jobs even have the same name. [05.2](05.2-offline-assembly.md#outcome) added Flyover to the earlier two-site integration test without adding an npm install.

| Job | What the installation supports |
| --- | --- |
| GitHub Linux · Web Checks & Tests | Python and web lint run together. ESLint, Stylelint and the lint rule tests use the npm install. |
| GitHub Mac · Repository tools | [05.2’s integration test](../../Tools/Pages/Tests/test_stage.py#L110-L145) builds InstallerKit, Station Type and Flyover using a synthetic Where capture. |
| CircleCI Mac · Web Checks & Tests | Workspace checks and unit tests, the Flyover command and browser projects. |
| CircleCI Mac · Build iOS Tests | The test project generates 12 offline pages for WebKit from synthetic catalogs. |

The [current contract](../../Tools/AGENTS.md#install-site-snapshots) requires fresh rendering locally and on the iOS builder. In an isolated comparison, have another worker in the same run generate the fixture from the same revision. Run the actual snapshot bundle with the iOS builder’s npm workspace install unavailable. Otherwise both jobs might silently generate the pages. Require identical HTML, inlined CSS, artwork and snapshot coverage. Break the handoff and reject a missing or stale fixture.

Count setup, transfer, time spent waiting and the cost of a retry. Keep rendering on the builder if sharing costs more or needs a second inventory of inputs. Release jobs must build from their own trusted inputs.

## What does each event need?

Use the [event contract](01-run-every-test.md#how-it-works) as the baseline. For each row identify the revision, checks, allowed credentials, failure reports and retry behavior before choosing machines.

| Event | Validation | Separate work |
| --- | --- | --- |
| Bottom PR targeting `main` | Full checks on the proposed merge. Also verify the exact PR head with the deployed and proposed installer controllers, unsigned. | Trusted distribution planning for eligible PR events. Signing needs its own authorization. |
| Upper PR | Guidance and lint only. Keep the quick path independent of simulator and browser setup. | Distribution policy still applies independently. |
| Push to `main` | Full checks on the pushed commit. Count time to green separately from release time. | Eligible app archives and a complete Pages refresh. |
| Manual or scheduled | Run both providers on the same chosen revision for manual validation. | Keep daily audience builds and Flyover recording separate from PR validation. |

A PR title containing `NO-CI` opts out of validation at either position. When an upper PR becomes the bottom PR, require fresh full results. Never use an earlier green PR to avoid validating a main push. Include superseded runs and retries in the cost comparison.

## What would we compare?

Apply [the grouping principle](README.md#how-should-we-group-ci-checks). Use the current split as a baseline. Compare two layouts on the same revisions with the same required work and equivalent toolchains.

1. **Direct move.** Move the GitHub Mac checks to CircleCI in their current groups. Keep Linux checks and CircleCI web and native work in place. Change only the reporting needed to preserve each required result. This gives us the cost of changing providers before regrouping.
2. **Regrouped checks.** Try one bounded alternative. Start with the web handoff above. Look for work that can use Linux without Xcode and for Mac checks that could share setup. Preserve independent results when sharing a machine. Compare rerunning a failure with rerunning the entire group.

Do the same accounting for the shared native build, parallel snapshots, model checks, architecture rules, tools and unsigned preflights. Measure time to the first useful failure and time until every required result is green. Include queueing, cold and warm setup, transfers and retries. Report Mac minutes and provider charges separately. Use actual worker usage. In [a previous comparison](../../CI_COST.md#snapshot-worker-reduction-on-november-20-2026) snapshots took 66 seconds longer but used 23.2% fewer credits. Unit tests finished last both times.

### Which checks actually require a Mac?

Test portable groups on Linux without Apple tools. Look at the GIS converter, CircleCI helpers, ordinary Python tests, Ruby import check and packaged Fastlane suite separately. Measure the frozen bundle only where required. Include explicit YAML setup even with postinstall hooks disabled. One suite that shells out to Xcode need not dictate the environment for all the others. Keep Xcode-sensitive lint, Swift host tests and simulator work on Mac. Revisit [WebKit’s earlier Linux stall](../../CI_COST.md#measured-complete-validation-after-consolidation) before moving browser coverage. Require the same tests and assertions.

### How do we know the host checks came across?

[06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip) identifies three checks inside one macro invocation. For every layout map each result through the job to its required status. Use [the migrated Python commands](06a.3-python-tools.md) for the two former Ruby suites. Break CreditKit attribution, Where backup upgrades and Periscope macros one at a time. Keep the separate Mr Review checks when present. Break the [gem suite](06a.1-fastlane-gem.md#which-imports-can-cross-the-boundary) and each controller preflight independently.

Today [`Tool Tests`](../../.github/workflows/ci.yml) reads the outcomes of two jobs in the same Actions workflow. Once repository tools move to CircleCI, the existing `needs.test-tools.result` cannot supply that result. Compare requiring both statuses directly with a single result that verifies both succeeded for the same revision. A passing tool suite cannot compensate for a missing model result or vice versa.

## Review focus

- [Web setup](#why-does-an-ios-build-install-npm-dependencies) Would sharing a build move browser setup onto the path to every iOS result?
- [Stack events](#what-does-each-event-need) Can an upper PR get fast feedback and still require full checks when its base changes?
- [Comparison](#what-would-we-compare) If one job runs faster but a retry costs more, what happens to total spend and time to green?

## Refinement trigger and resume point

Use [06b’s web results](06b-web-tooling.md#4-discover-suites-and-check-their-results) as a coverage baseline. Measure checkout, one clean npm install, targeted LFS setup, browser installation, workspace checks, units, the Flyover shell suite and both browser commands. Each Playwright suite builds and serves its site once per run. Compare case identities and outcomes across all nine projects, including the five intentional Flyover skips. Include reports and failure traces in the comparison. The local replay used warm caches. Measure cold and warm runs on the providers.

Both [06a.5](06a.5-ruby-scope.md#outcome) and [06b](06b-web-tooling.md#outcome) are complete. [Q-61](README.md#questions-and-resolutions) puts the comparison after the tool migrations so their setup changes do not count as CI savings. Use [01’s hosted run](01-run-every-test.md#hosted-verification) and [the inventory](inventory.md) as historical references. Compare both layouts on the same revision, including [05.2’s assembly check](05.2-offline-assembly.md#how-can-ci-check-the-whole-site), [06a’s private commands](06a-command-ownership.md) and the same workspace-owned browser suites. Keep trials isolated from required jobs and release credentials.

Bring a check-to-job comparison, timed examples, forced failures and one recommended layout to the owner under [Q-44](README.md#questions-and-resolutions). Prefer the simpler direct move if regrouping brings no measured advantage. If coverage differs or the evidence is incomplete, identify the gap and leave the affected jobs intact. No provider, trigger, protection or selection change here.

[US-01–04 and R-01, R-03, R-06, R-10, R-12, R-15–16, R-19](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). [Q-13, Q-14 and Q-43–44 and Q-61](README.md#questions-and-resolutions) track the follow-up decisions.
