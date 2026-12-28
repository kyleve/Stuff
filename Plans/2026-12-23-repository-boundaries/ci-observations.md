# What ran during the CI survey?

[The first full run of #820](#how-long-did-the-first-full-run-of-820-take) came after the [07.1 survey](07.1-measure-ci.md#outcome). [The repeat](#did-the-same-tests-finish-last-on-the-repeat) informs 07.2. [A third full run](#what-fits-inside-ten-minutes) helps size 07.3. The 26 earlier events below keep their original cutoff and totals. [Reproduction steps](#how-to-repeat-the-measurement) include the clock and provider records.

## What would have to pass on #820?

At the December 27, 2026 cutoff, [#820 at 92ab5ef56](https://github.com/kyleve/Stuff/tree/92ab5ef566f427cee5bebd6183665348b9fa1de1) targeted [#819 at d28bf7587](https://github.com/kyleve/Stuff/tree/d28bf75878f426a06f33a5b115a351ee664a1f5e). [GitHub Actions](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml) uses read-only contents access. [CircleCI](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L619-L644) runs validation without signing or publishing contexts. Both disable mise hooks. These are the [event rules](01-run-every-test.md#how-it-works) at that revision.

| Event | Code under test | Proof owed |
| --- | --- | --- |
| Upper PR | GitHub’s proposed stack merge | Both lint jobs, including guidance. Skip lint regression tests and all full-only jobs. |
| `NO-CI` PR at either position | No validation | No timing or pass. Skips are expected. |
| Bottom PR | Proposed merge. CircleCI verifies both parents. Host probes use the separate PR head. | All six results below for this event. |
| Promotion to bottom | New proposed merge, even if the head is unchanged | A fresh full run. Previous upper lint cannot count. |
| Push to `main` | Pushed commit, including for the probes | Full validation again. Keep release and Pages work separate. |
| Manual validation | One chosen SHA on both providers | Actions `workflow_dispatch` plus CircleCI `manual_full_gate=true`. Check both tested revisions before pairing. |
| Scheduled and release work | Independently authorized inputs | Audience builds, Flyover and distribution do not satisfy validation. Count only possible competition for machines here. |

GitHub’s [required checks](#how-to-repeat-the-measurement) on `main` matched [01](01-run-every-test.md#how-it-works) at inspection. Five belonged to Actions (app 15368), one to CircleCI (18001). Strict updating was off. The rules endpoint returned no additional rules. [The first full run](#how-long-did-the-first-full-run-of-820-take) followed a new push. Promotion without a push remains unverified.

| Required check | Runner and inputs | What demonstrates success |
| --- | --- | --- |
| Lint & Formatting | `xcode-27`, mise and [prepared Python](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L24-L47) | `./sync-agents --check`, Ruby imports, ShellCheck, SwiftFormat, SF Symbols, string catalogs and attribution pass. |
| Web Checks & Tests | Actions Ubuntu, mise, `npm ci` | `npm run lint` checks Python and web. Full validation adds `npm run test:lint`. |
| Tool Tests | [Repository tools and TLA+ models](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L68-L141) run in parallel | The Ubuntu result job requires both successes, even if a prerequisite failed to report. |
| Bumper Bowling | `xcode-27`, keyed Swift build cache | [Bumper](../../Tools/Architecture/bumper.sh) validates configuration, tests the rules and enforces them. |
| Build & Test (macOS) | `xcode-27`, mise and three [checkouts](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L162-L224) | Host suites and both unsigned installer probes below pass. |
| iOS CI - 5f599fdc | [CircleCI workflow](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L619-L644), Xcode 27.2 | The web job and the verified native run both pass. The Actions web result cannot substitute for either. |

**Tool Tests.** On Mac, prepare Python, npm and the frozen Ruby bundle. Check direct Swift imports, run `Tools.Testing.tool_tests` (including [the three-site offline assembly](../../Tools/Pages/Tests/test_stage.py#L110-L145)), the Fastlane suite and installed catalog tests. Check RegionKit resources and its isolated Python 3.12 GIS suite, CircleCI helpers and `./snapshot-shards check`. Ubuntu runs `./tla-check` separately.

**Host.** The merge supplies CreditKit, Where backup and Periscope macro tests. Mr Review host tests and its unsigned Catalyst build depend on the corresponding sources, absent here. Generate the exact head with `./xcode --no-open`. Check it once with the controller fetched from `main` and once with the proposed Python controller. [Only the deployed check can fall back to Ruby](06a.5-ruby-scope.md#when-can-the-ruby-preflight-go). Neither signs.

**CircleCI web.** The second `Web Checks & Tests` uses an M4 Pro medium. [The worker](../../Tools/CI/web_worker.py#L138-L177) installs dependencies, browser prerequisites, Chromium and WebKit. It checks all three workspaces, runs their units and the Flyover shell suite, then checks fresh Playwright reports. [Flyover](../../Web/Flyover/playwright.config.ts) has six projects. Its [touch case](../../Web/Flyover/tests/browser/quality.spec.ts#L27) runs only in Chromium portrait, accounting for five skips. [Station Type](../../Web/SubwayMosaic/playwright.config.ts) covers desktop, phone and renderings. Require at least one pass per project and reject retries. [06b’s local comparison](06b-web-tooling.md#4-discover-suites-and-check-their-results) recorded 199 Flyover passes and 160 editor passes.

**CircleCI native.** [The large M4 Pro builder](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L451-L473) installs tools and npm dependencies for the installer fixture, generates the workspace, checks Swift inputs and runs `./test --everything --build-artifacts …`. The manifest and products feed two jobs on medium Macs.

- [Build & Test (iOS)](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L474-L500) runs `./test --all` against the build, reports JUnit and compares the compiled snapshot suite list with the inventory.
- [Snapshot Tests (iOS)](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L538-L595) gets four assignments from `./snapshot-shards`. Each nonempty worker hydrates its references and runs `./test --snapshots --only-file …`. Every worker stages a result, even the one reserved for new suites.
- [Verify iOS coverage](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/verify_coverage.py#L85-L125) runs on small Linux after both jobs. It checks revision, workflow, schemes, manifest and job identities, the exact set of reports and passing coverage. An empty assignment still owes a report.

## Which events did we measure?

The 14 days beginning December 13 at 22:13:17 UTC and ending just before December 27 at 22:13:17 UTC contained **891 Actions CI runs**. We took 16 of 791 PR events and the ten newest of 86 main pushes. The other 775 PR events, 76 pushes, eight dispatches and six scheduled runs are outside the sample. Earlier #820 runs predate the delivered 06b changes. The first 06b event doubles as the upper control. We counted it once.

All dates below are December 2026 UTC. The linked head opens Actions. The pipeline number identifies the CircleCI trigger, even when it started no workflow. All 26 Actions runs were attempt 1. No validation rerun, unfinished attempt or actionable test failure was observed. One main run was canceled. **Time to first failure remains unknown.**

### Two upper runs on #820

Time includes the wait for each job to start. The Mac and Linux columns show seconds to start plus job duration. Each Mac and Linux pair overlapped. Both jobs restored their mise cache, passed lint and skipped the full-only work. Neither pipeline ran a CircleCI workflow.

| Event | Head | Pipeline | Tested merge | Mac | Linux | Both green |
| --- | --- | ---: | --- | ---: | ---: | ---: |
| 27 21:47:28 | [92ab5ef56](https://github.com/kyleve/Stuff/actions/runs/52176401303) | 4920 | 8cf3c548b | 7 + 69 | 9 + 65 | 1:16 |
| 27 21:02:46 | [831b8b6b6](https://github.com/kyleve/Stuff/actions/runs/52171059064) | 4916 | 229f4d644 | 11 + 68 | 11 + 79 | 1:30 |

Both merges had `18340d18d` as first parent. That commit combined `main` at `b0ed47b82` and the immediate base #819 at `d28bf7587`. The second parent was the listed head. At `92ab5ef56` npm took 41 seconds on Linux and the Mac still finished last. At `831b8b6b6` npm took 54 seconds and at most 11 of those seconds affected the wait.

### Ten other bottom PR events

All ten newest were [#754](https://github.com/kyleve/Stuff/pull/754) with `NO-CI`. All Actions validation jobs were skipped and CircleCI started no validation workflow. We kept these events in the sample without assigning zero-second waits or reaching further back for greens.

| Event | Head | Pipeline | Event | Head | Pipeline |
| --- | --- | ---: | --- | --- | ---: |
| 27 21:59:55 | [d5a37105e](https://github.com/kyleve/Stuff/actions/runs/52177811748) | 4921 | 27 20:50:38 | [e776b05d1](https://github.com/kyleve/Stuff/actions/runs/52169627211) | 4914 |
| 27 21:33:43 | [241192d8b](https://github.com/kyleve/Stuff/actions/runs/52174804030) | 4919 | 27 20:37:44 | [609bd0d1b](https://github.com/kyleve/Stuff/actions/runs/52168091856) | 4913 |
| 27 21:19:00 | [0f77a9e93](https://github.com/kyleve/Stuff/actions/runs/52173035114) | 4918 | 27 20:28:57 | [c1229ca76](https://github.com/kyleve/Stuff/actions/runs/52167038485) | 4912 |
| 27 21:07:33 | [38dfd7d9d](https://github.com/kyleve/Stuff/actions/runs/52171659119) | 4917 | 27 20:14:33 | [edf7262da](https://github.com/kyleve/Stuff/actions/runs/52165317488) | 4910 |
| 27 20:56:20 | [a4b86cd0c](https://github.com/kyleve/Stuff/actions/runs/52170292876) | 4915 | 27 19:34:55 | [751593d57](https://github.com/kyleve/Stuff/actions/runs/52160589234) | 4908 |

### Four full controls on #819

The [older commands](https://github.com/kyleve/Stuff/tree/d28bf75878f426a06f33a5b115a351ee664a1f5e) used Ruby for both installer probes and a combined Python and Ruby tool step. The websites also predate 06b. The first three events were pushes. The last was the PR opening four seconds after the branch push.

| Event | Head | Pipeline | Main parent and deployed controller | Tested merge | All green | Credits |
| --- | --- | ---: | --- | --- | ---: | ---: |
| 26 15:21:16 | [d28bf7587](https://github.com/kyleve/Stuff/actions/runs/51967407281) | 4830 | 3e223343a | 0695ae538 | [13:55](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c) | 9,351 |
| 26 03:46:53 | [6288e380c](https://github.com/kyleve/Stuff/actions/runs/51892428603) | 4821 | 3e223343a | 988cc4a27 | [15:21](https://app.circleci.com/workflow/7b6fbe82-c750-4d4b-8a0a-ec37bf524b3a) | 10,238 |
| 23 22:07:28 | [6abeb1217](https://github.com/kyleve/Stuff/actions/runs/51449531500) | 4648 | 04ee60039 | c8e6c0dd1 | [14:21](https://app.circleci.com/workflow/0de65ce6-5e03-4732-8a51-d15aad0c9232) | 9,791 |
| 23 21:50:18 | [95005b342](https://github.com/kyleve/Stuff/actions/runs/51446377903) | 4647 | 04ee60039 | cceb1015b | [15:51](https://app.circleci.com/workflow/6bd5f224-5ff0-4362-96fb-bef596f932ed) | 10,235 |

The controller checkout happened to match the merge’s first parent in all four. We checked it separately. The Actions API showed `3e223343a` as the base even for the two earlier runs. The [actual checkout](https://github.com/kyleve/Stuff/actions/runs/51449531500) and merge parents showed `04ee60039`. Never reconstruct a historical checkout from today’s PR base alone.

### Ten pushes under main’s old selection rules

[The old selector](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/.circleci/continue.yml) could report a successful iOS workflow without running iOS tests. Six green pushes ran only the Actions classifier and web job, CircleCI selection and a placeholder. Three ran native and separate web workflows. The pushed head was the test input. In the three runs with host tests, the deployed controller checkout matched that head and [both unsigned probes used Ruby](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/.github/workflows/ci.yml#L376-L401). The other seven had no host probes.

Mac time sums workers across both providers. Credits cover CircleCI only.

| Event | Head | Pipeline | Last result or cancellation | Elapsed | Mac min:sec | Credits |
| --- | --- | ---: | --- | ---: | ---: | ---: |
| 26 19:59:13 | [b0ed47b82](https://github.com/kyleve/Stuff/actions/runs/52000735543) | 4857 | Tool Tests | 15:58 | 67:20 | 9,077 |
| 26 19:58:09 | [a42871a72](https://github.com/kyleve/Stuff/actions/runs/52000620591) | 4856 | Canceled | 1:08 | 0:00 | 3 |
| 26 16:33:40 | [9c3fd2700](https://github.com/kyleve/Stuff/actions/runs/51976041154) | 4842 | Web, light | 1:04 | 0:00 | 3 |
| 26 02:12:52 | [3e223343a](https://github.com/kyleve/Stuff/actions/runs/51882342644) | 4813 | Web, light | 1:20 | 0:00 | 3 |
| 26 00:18:59 | [df863d0dd](https://github.com/kyleve/Stuff/actions/runs/51869862733) | 4804 | Web, light | 1:16 | 0:00 | 3 |
| 25 23:45:24 | [6b5c2a776](https://github.com/kyleve/Stuff/actions/runs/51866180733) | 4799 | Web, light | 1:04 | 0:00 | 3 |
| 23 03:59:11 | [04ee60039](https://github.com/kyleve/Stuff/actions/runs/51242649318) | 4609 | Web, light | 0:56 | 0:00 | 2 |
| 23 03:37:35 | [a593c0da9](https://github.com/kyleve/Stuff/actions/runs/51239387406) | 4601 | iOS CI | 13:51 | 66:32 | 9,557 |
| 23 01:08:27 | [ff789d182](https://github.com/kyleve/Stuff/actions/runs/51215340402) | 4586 | Web, light | 1:12 | 0:00 | 3 |
| 22 22:24:36 | [0303266cd](https://github.com/kyleve/Stuff/actions/runs/51185826067) | 4564 | Tool Tests | 20:18 | 69:57 | 10,169 |

GitHub canceled `a42871a72` at 68 seconds, four seconds after the next push. We counted 53 Actions Linux worker seconds and three credits against the canceled push. The three native runs reported 3,321, 3,315 and 3,315 unit cases respectively and 93 snapshots each. The ten pushes used 28,823 credits. All overlapped Mac distribution planning. The three native runs also overlapped archive jobs. No release costs enter the totals.

## What determined the full wait on #819?

All times in these two tables start at the PR event and end at a result, in minutes and seconds. Jobs overlap. The [chart](07.1-measure-ci.md#outcome) uses the last column of each table. Actions and CircleCI’s required checks use GitHub check completion times. CircleCI child jobs use GitHub commit status times. Delivery can differ by a second, including a child status arriving after the workflow check.

| Head | Mac lint | Web lint | Bumper | Host | Models | Repository tools | Tool Tests |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| d28bf7587 | 1:02 | 1:54 | 3:24 | 2:39 | 3:30 | 11:23 | 11:32 |
| 6288e380c | 1:03 | 1:47 | 3:45 | 3:53 | 3:37 | 12:34 | 12:43 |
| 6abeb1217 | 1:05 | 1:44 | 3:29 | 3:59 | 3:19 | 12:10 | 12:20 |
| 95005b342 | 1:13 | 1:39 | 3:04 | 3:18 | 3:10 | 11:16 | 11:25 |

| Head | Build | Site tests | Units and inventory | Snapshots | Verified workflow |
| --- | ---: | ---: | ---: | ---: | ---: |
| d28bf7587 | 4:27 | 5:34 | 13:33 | 12:52 | 13:55 |
| 6288e380c | 4:37 | 6:12 | 13:24 | 14:56 | 15:21 |
| 6abeb1217 | 4:09 | 5:34 | 13:10 | 13:55 | 14:21 |
| 95005b342 | 4:41 | 5:56 | 14:10 | 15:27 | 15:51 |

### Follow one run from push to green

At `d28bf7587` the [push](https://github.com/kyleve/Stuff/actions/runs/51967407281) was at 15:21:16 UTC. CircleCI’s check started three seconds later. Actions created the first jobs after five seconds. The initial Actions jobs waited another 7–11 seconds for runners. The intervals below use the first and last visible steps for each CircleCI worker. They include gaps. The provider records cannot separate all of scheduling, provisioning and queueing.

1. **Build.** The [large Mac](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c/job/e04c6747-22fe-4d6f-8c4b-bcff44548015) first showed work at 0:41. Its 226 seconds included 7 for checkout, 16 restoring caches, 32 installing site dependencies, 22 generating the workspace, 94 building both schemes and 40 persisting the workspace. About 15 seconds covered other setup, validation and gaps. The build finished at 4:27.
2. **Run in parallel.** The unit worker started about six seconds after the build. Its 540 seconds included 8 for checkout, 15 to attach the workspace, 467 for the test command and 35 to enumerate and check the compiled inventory. Inside the command, simulator setup took 55 seconds and the measured test phase took 398. The remaining time includes runner overhead. The last snapshot result came 41 seconds before the unit result.
3. **Wait for both.** The [verifier](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c/job/5430cf0a-b73e-45c7-95c4-d38d7a0aaa9f) took about 20 seconds including four for checkout, 13.36 to attach the workspace and 0.25 to check coverage. Including the handoff, 22 seconds elapsed between the last native status and the required workflow result. The separate CircleCI web job had finished at 5:34.
4. **Check the other provider.** In parallel, [Repository tools](https://github.com/kyleve/Stuff/actions/runs/51967407281/job/160674247426) took 667 seconds. npm took 71, Ruby setup 43 and the combined test step 504. Models were already green. The result job queued for five seconds and took four. Tool Tests finished at 11:32. Every required check first agreed at **15:35:11 UTC, 13:55 after the push**.

All four builds restored mise and both SwiftPM caches. All four Actions Bumper jobs restored their build cache. All four runs restored mise on the Mac lint, host and repository tool jobs, as did three of the four Linux web jobs. The earliest web restore is unknown. No confirmed miss in that set, so we cannot estimate cold start effects.

### Which test times matter?

Each [native report](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c/job/a1f646c1-0a57-4d16-9667-55f46a1929ab) covered 24 unit groups with 3,313 passes and two skips (backup decoding and archive export on request). The compiled inventory contained 85 snapshot suites. The four workers reported **37, 21, 27 and 0 suites**, covering 39, 25, 29 and 0 passing cases. The last worker had no tests and still took 32–43 seconds.

Each [snapshot job](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c/job/964ac5e3-54a9-4802-82ee-6d2926928cee) recorded 367, 427 and 352 captures on its populated workers. The table compares individual worker spans to the **sum** of case and capture times across the three busy Macs, in seconds. Never add those totals to elapsed time. Settle is part of capture.

| Head | Unit worker / cases | Snapshot workers 0 / 1 / 2 / 3 | Snapshot cases | Captures | Settle |
| --- | ---: | ---: | ---: | ---: | ---: |
| d28bf7587 | 540 / 323 | 487 / 477 / 496 / 34 | 1080 | 978.3 | 396.4 |
| 6288e380c | 525 / 328 | 558 / 605 / 524 / 43 | 1229 | 1116.2 | 438.8 |
| 6abeb1217 | 538 / 338 | 533 / 559 / 475 / 36 | 1133 | 1030.0 | 411.1 |
| 95005b342 | 550 / 349 | 624 / 525 / 531 / 32 | 1262 | 1146.2 | 454.5 |

[Timing summaries](https://github.com/kyleve/Stuff/blob/d28bf75878f426a06f33a5b115a351ee664a1f5e/Tools/Testing/snapshot_reports.py#L15-L78) accounted for **4,584 captures**. Of 4,270.7 summed seconds, about 1,701 went to settling, 857 to measuring intrinsic size, 560 to stitching tiles and 525 to comparison. The logs give phase totals and the eight slowest images per busy worker. Individual timings for the remaining images are unknown. [Previous trials](../../Apple/Shared/SnapshotKitTesting/Guidance/experiments.md) caught incorrect frames when testing earlier readiness.

The historical CircleCI web commands took 308–333 seconds. Their logs showed 199 passes and five skips, then 160 passes. There was no web JUnit list in the tests API. Matching counts alone cannot establish parity with 06b. On Actions the combined tool step took 501–548 seconds, `./tla-check` took 165–186 and host regression tests took 50–83. These commands and case counts can change across revisions.

## Where did the money go?

The 52 CircleCI job IDs in the sample matched their 27 workflow totals exactly, **68,438 credits**, including the main pushes. We counted each parallel job’s total once. No validation workflow had unpriced jobs or retries. Each #819 event’s clean run therefore cost the same as all its observed attempts. At the [December 27 Performance rate](https://circleci.com/pricing/) of $15 per 25,000 additional credits, **each** exceeded $3 on CircleCI alone. This is an estimate for compute. Storage, transfer charges and distribution are outside it.

| #819 job | Total credits | Mean dollars per run | When could it shorten the wait? |
| --- | ---: | ---: | --- |
| Snapshots | 21,745 | $3.26 | Last native job three times. Multiple workers can finish close together. |
| Units and inventory | 7,154 | $1.07 | Last native job once, by 41 seconds. |
| Shared build | 6,210 | $0.93 | Both test jobs waited for it every time. |
| CircleCI web | 4,498 | $0.67 | Finished before native verification every time. |
| Verification | 8 | <$0.01 | Comes last. Most of the step time was transfer. |
| **All** | **39,615** | **$5.94** | Tool Tests finished second to last, 2:01–4:26 earlier. |

**Time on machines.** Sum Actions runner intervals and each CircleCI execution’s first-to-last recorded step. The latter approximates occupied time. Multiplying the snapshot job duration by four would overcount the empty worker for other workers’ tests. Peak counts include overlapping validation Macs for that event only. Across #819 the two providers peaked separately at four and six Macs, and together at seven.

| Head | Actions Mac | Actions Linux | CircleCI Mac | CircleCI Linux | CircleCI dollars |
| --- | ---: | ---: | ---: | ---: | ---: |
| d28bf7587 | 17:28 | 5:04 | 43:06 | 0:20 | $5.61 |
| 6288e380c | 20:09 | 5:00 | 47:24 | 0:22 | $6.14 |
| 6abeb1217 | 20:04 | 4:44 | 45:05 | 0:24 | $5.87 |
| 95005b342 | 18:01 | 4:19 | 47:23 | 0:22 | $6.14 |

Times are worker minutes and seconds. Of the 75:42 on Actions Macs, repository tools used 46:20, host 12:56, Bumper 12:48 and lint 3:38. Across ten main pushes Actions used 69:44 Mac and 24:12 Linux. CircleCI used about 134:05 Mac and 4:07 Linux. The two upper runs used 2:17 Mac and 2:24 Linux on Actions alone. [Standard public Linux compute](https://docs.github.com/en/billing/concepts/product-billing/github-actions) adds $0. The [`xcode-27` rate](../../CI_COST.md#machines-and-rates) is unknown. All combined dollar estimates are incomplete.

The two December 26 controls overlapped another #820 Mac lint job and took 13:55 and 15:21. The two December 23 controls had no observed competing Mac in this repository and took 14:21 and 15:51. No control overlapped a CircleCI archive. This comparison excludes other repositories and cannot attribute delays to load.

## How long did the first full run of #820 take?

**#820 passed in 15:23. Snapshots finished 1:18 later than on main, accounting for the entire difference.** Both pushes included the new Where calendar examples from [#833](https://github.com/kyleve/Stuff/pull/833). The two validation runs overlapped each other and the [Where archive](https://github.com/kyleve/Stuff/actions/runs/52182112866). The revisions, suites, caches and start times differ. This pair cannot isolate the effect of the rewrite.

[Squashing #819](https://github.com/kyleve/Stuff/commit/459335479a9deb7fb17a99e0442c855dc352bbeb) left conflicts on #820. The [resolution](https://github.com/kyleve/Stuff/commit/5d2e38d09ece305836723f30146ff1699b226f13) preserved the tree of the last proposed merge above #819. For validation both providers checked out `069538cc1`, the merge of `5d2e38d09` into `459335479`. This verifies a new push after promotion. We still need a conflict-free promotion to test the [same-head case](07a-ci-migration.md#what-happens-when-a-pr-moves-down-the-stack).

| Push on December 27, 2026 (UTC) | Build iOS | Site tests | Tool Tests | Units and inventory | Snapshots | All six green |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [main at 22:35:41](https://github.com/kyleve/Stuff/actions/runs/52182112631) | 4:45 | 6:19 | 12:01 | 13:40 | 13:42 | [14:05](https://app.circleci.com/workflow/81d89b77-2f02-4af6-9438-bdb508268217) |
| [#820 at 22:39:49](https://github.com/kyleve/Stuff/actions/runs/52182580473) | 4:38 | 5:57 | 10:44 | 13:16 | 15:00 | [15:23](https://app.circleci.com/workflow/6d3ebe70-b142-4aff-9f97-d6837ea80c35) |

Times run from GitHub repository activity through each result, including waits. The [same clock](07.1-measure-ci.md#2-when-did-the-developer-get-an-answer) applies to both rows. Each took one attempt. On #820, Actions created the first jobs after five seconds. They waited another 4–7 seconds for runners. Both runs passed all 13 TLA+ specifications. On #820 the models finished at 3:30, [repository tools](https://github.com/kyleve/Stuff/actions/runs/52182580473/job/161363309823) at 10:31 and [the result job](https://github.com/kyleve/Stuff/actions/runs/52182580473/job/161367184681) 13 seconds later. The three seconds shown for Tool Tests by `gh pr checks` cover only that last job. The CircleCI check started three seconds after the push, which explains its 15:20 display.

**The suites changed.** The general Python run grew from 590 to 879 cases and the Ruby run dropped from 157 to 24. On #820 npm and Bundler took 143 seconds together, direct Swift imports 35, Python tests 326 and the RegionKit resource check 44. The [host job](https://github.com/kyleve/Stuff/actions/runs/52182580473/job/161363309479) finished at 2:21. It checked the exact head with the Ruby controller on main and the proposed Python controller. Bumper missed its cache and finished at 6:01. On main it hit and finished at 3:27.

**What stayed comparable?** We compared the Playwright reports from `./circleci-artifacts` by project, file, title and test ID. All 364 outcomes matched across nine projects. Each run had 359 passes, the five expected Flyover skips and no retries. Node reported 143 unit passes on main and 145 on #820.

Native units had 3,318 cases in common, including the two on-demand skips. Only main ran three old RegionKit artwork cases, for 3,321 total. #820 added five RegionKit cases, two InstallerKit cases and a Where preview case, for 3,326. Both runs covered 24 unit groups. All 93 snapshot cases passed on each revision. The same 85 suites ran on the same workers. Each run reported 1,150 captures.

**Where did the time go?** The first recorded builder step on #820 started at 0:42. It restored both SwiftPM caches and missed the mise cache. Of 236 seconds on the builder, checkout took 10, npm 33, generation 23, compilation 94 and saving the workspace 41. Units started eight seconds after the build result. The 509-second worker span included 11 seconds attaching the workspace, 439 running tests and 34 checking the compiled inventory.

The [last snapshot worker on #820](https://app.circleci.com/workflow/6d3ebe70-b142-4aff-9f97-d6837ea80c35/job/80ed679f-3fa6-445b-bb76-a03f6fe6635d) ran the same 21 suites and 429 captures as [worker 1 on main](https://app.circleci.com/workflow/81d89b77-2f02-4af6-9438-bdb508268217/job/35e62798-4ab1-48fe-8bbf-f75a2289517f). It started work 24 seconds later relative to the push and ran for 54 seconds longer. The verifier needed both native jobs. Handoff and verification added 23 seconds each time, including 13 attaching the workspace.

| Worker 1 | First step | Checkout | Test command | Capture time inside tests | Last step |
| --- | ---: | ---: | ---: | ---: | ---: |
| main | 5:00 | 34s | 453s | 350s | 13:42 |
| #820 | 5:24 | 9s | 531s | 414s | 15:00 |

**On #820, 24 of the 25 cases on worker 1 took longer than on main.** Main Tabs rose from 97 to 116 seconds. Across the worker, settling grew from 143 to 164 seconds, intrinsic measurement from 68 to 89 and tile stitching from 41 to 56. These are parts of capture. The other two populated workers finished at 12:35 and 13:42 on #820.

**How much did those runs cost?** The five job charges in CircleCI Insights added up to each workflow total. [At the report rate](../../CI_COST.md#machines-and-rates), main used 9,619 credits ($5.77) and #820 used 9,604 ($5.76). On #820 snapshots cost 5,180 credits, units 1,687, the builder 1,570, web 1,165 and verification 2. Snapshots alone exceeded the $3 preference.

| Worker time | Actions Mac | Actions Linux | CircleCI Mac | CircleCI Linux | Peak validation Macs |
| --- | ---: | ---: | ---: | ---: | ---: |
| main | 18:48 | 4:50 | 44:13 | 0:20 | 7 |
| #820 | 19:37 | 5:12 | 44:14 | 0:21 | 7 |

Times sum [worker intervals](#where-did-the-money-go) in minutes and seconds. GitHub Mac charges are unknown. Release and deployment costs are separate.

**What could one faster check have saved?** Hold all other timings fixed. Speeding up worker 1 alone could have saved at most about 78 seconds on #820 before the next worker took over, and two seconds on main before units took over. Even finishing every snapshot by the unit result would leave #820 at **13:39**. For the first full PR the median and nearest-rank p90 are the same single observation, 15:23. That missed both the 15-minute target and the 10-minute stretch goal.

## Did the same tests finish last on the repeat?

**No.** On December 27 the first full PR run waited for snapshots. On the repeat, units and the inventory check finished ten seconds after snapshots. [Only four plan files changed](https://github.com/kyleve/Stuff/compare/5d2e38d09ece305836723f30146ff1699b226f13...277d5305d8a8daeb543dcfbb32e5c91a7d1d01aa) between these pushes to #820.

Both targeted `459335479` on main. GitHub lint and CircleCI snapshot worker 1 checked out the same proposed merge on each push, first `069538cc1` and then `86bf8df6a`. Each merge tree matched its PR head. Neither run needed a retry.

| Push on December 27, 2026 (UTC) | Build iOS | Site tests | Tool Tests | Units and inventory | Snapshots | All six green |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [First at 22:39:49](https://github.com/kyleve/Stuff/actions/runs/52182580473) | 4:38 | 5:57 | 10:44 | 13:16 | 15:00 | [15:23](https://app.circleci.com/workflow/6d3ebe70-b142-4aff-9f97-d6837ea80c35) |
| [Repeat at 22:57:30](https://github.com/kyleve/Stuff/actions/runs/52184599281) | 4:43 | 5:32 | 10:18 | 14:07 | 13:57 | [14:38](https://app.circleci.com/workflow/95eac390-43c4-4127-b2f4-baf9574c12cd) |

These are finish times from each push, rounded to seconds. We used the required GitHub result for the final column. On the repeat the last CircleCI job timestamp rounds a second later. [Tool Tests](https://github.com/kyleve/Stuff/actions/runs/52184599281/job/161373653165) finished after all other Actions jobs on both runs. Its own inputs ran in parallel. The models finished at 3:30 and 2:46, repository tools at 10:31 and 10:10.

[The five job charges](#how-to-repeat-the-measurement) reconciled to 9,604 and 9,546 CircleCI credits ($5.76 and $5.73). Snapshots accounted for 5,180 and 5,005 credits. The slower unit job on the repeat cost 1,862 credits, up from 1,687. GitHub Mac charges remain unknown.

**Check the same work.** Match CircleCI JUnit records by file, class, name and result on jobs 8653 and 8659 for units, 8654 and 8660 for snapshots. Both runs had the same 3,326 unit cases including two skips, and all 93 snapshot cases passed across the same 85 suites. Calendar zoom took 59.9 and 64.1 seconds.

The unit workers spent 439 and 485 seconds in the `Run tests` step. The timing reports inside that step logged 26 and 32 seconds preparing the simulator and 413 and 452 in the test phase. The separate [compiled inventory check](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L489-L494) took 34 and 39 seconds. These intervals exclude time waiting for a machine.

### What changed on worker 1?

In the [first snapshot job](https://app.circleci.com/workflow/6d3ebe70-b142-4aff-9f97-d6837ea80c35/job/80ed679f-3fa6-445b-bb76-a03f6fe6635d) and [the repeat](https://app.circleci.com/workflow/95eac390-43c4-4127-b2f4-baf9574c12cd/job/be336a12-dd7b-4feb-b612-f488883be1d9), the three active workers recorded 367, 429 and 354 captures respectively. The fourth had no assigned suites.

| Worker | Cases | Last step from push, first → repeat | Test step duration | Comparison within step |
| --- | ---: | ---: | ---: | ---: |
| 0 | 39 | 13:42 → 13:55 | 449s → 452s | 45s → 45s |
| 1 | 25 | 15:00 → 13:47 | 531s → 438s | 43s → 33s |
| 2 | 29 | 12:35 → 13:57 | 407s → 460s | 39s → 43s |

On worker 1, **22 of 25 cases got faster on the repeat**. Main Tabs fell from 116 to 101 seconds. Across the worker, settling fell from 164 to 142 seconds, sizing from 89 to 67 and tile stitching from 56 to 42. Worker 2 moved the other way, with only two of its 29 cases faster. As with the [first slowdown relative to main](#how-long-did-the-first-full-run-of-820-take), the reports do not explain why so many cases moved together.

### What did comparison time include?

The [timer for a single image](../../Apple/Shared/SnapshotKitTesting/Sources/AssertSnapshots.swift#L188-L203) includes [review diagnostics and the real assertion](../../Apple/Shared/SnapshotKitTesting/Sources/AssertSnapshotReference.swift#L64-L87). Even when [review finds identical bytes](../../Apple/Shared/SnapshotKitTesting/Sources/SnapshotReferenceDiff.swift#L61-L74), [the assertion](../../Apple/Shared/SnapshotKitTesting/Sources/SnapshotImageReference.swift#L173-L195) checks the image. A [multi-panel sheet](../../Apple/Shared/SnapshotKitTesting/Sources/AssertComparisonSnapshots.swift#L23-L39) reports each panel’s capture time [before the sheet assertion](../../Apple/Shared/SnapshotKitTesting/Sources/AssertComparisonSnapshots.swift#L69-L85).

At `277d5305d`, `./snapshot-shards list 2 --total 4` lists worker 1’s 21 suites. Counting tracked PNGs under their `__Snapshots__` directories gives 364 files. Of those, 65 show [both themes](../../Apple/Apps/Where/WhereUI/Sources/Preview/WhereSnapshot.swift#L66-L83), including [three widget sheets](../../Apple/Apps/Where/WhereWidgetUI/Sources/WidgetCompatibilityView.swift#L108-L122). That leaves 299 ordinary references. Counting two panels per sheet gives 429 captures.

In each job’s `Run tests` output for worker 1, match the [snapshot differences](../../Tools/Testing/snapshot_reports.py#L90-L125) to those files. The first report listed 142 distinct paths, including 65 sheets under `themes/`. The repeat listed 136, including 64 sheets. So 77 and 72 ordinary images differed in bytes. A byte difference can still [pass the image assertion](../../Apple/Shared/SnapshotKitTesting/Sources/SnapshotImageReference.swift#L110-L115).

At most **222 and 227** ordinary images could have matched exactly. The [phase totals](../../Tools/Testing/snapshot_reports.py#L31-L48) give no separate cost for these images. [Earlier local results](../2026-11-18-snapshot-performance/README.md#can-snapshot-diagnostics-skip-identical-pixel-rows-and-still-report-the-same-differences) used a different pipeline. [07.2](07.2-test-performance.md#could-we-remove-enough-work-safely) uses them only to assess plausibility.

### Could a queue change the answer?

Yes. The eight GitHub `xcode-27` jobs on these two PR runs started 4–8 seconds after job creation. An [older Tool Tests job](https://github.com/kyleve/Stuff/actions/runs/51185826067/job/158092239116) on December 22 waited 5:55 to start and then ran for 13:53. Keep creation to start separate from execution. Both count toward the contributor’s wait. That older job is an example of a queue delay outside the two-run comparison.

## What fits inside ten minutes?

[07.3](07.3-ci-layouts.md#what-is-open-to-change) uses three pushes to size the experiment. These are three observations of the **current** layout. They do not measure the alternatives.

After the [first two runs](#did-the-same-tests-finish-last-on-the-repeat), [only plan files changed](https://github.com/kyleve/Stuff/compare/277d5305d8a8daeb543dcfbb32e5c91a7d1d01aa...5ee167783b4585e56b8ddd625296e968c03e8a54). The [third push](https://github.com/kyleve/Stuff/actions/runs/52188766759) at 23:33:26 UTC on December 27, 2026 still targeted `459335479`. The iOS build finished at 4:35, site tests at 5:29, Tool Tests at 8:34, units at 13:04 and snapshots at 13:14. All six results were green at [13:47](https://app.circleci.com/workflow/53873ea7-b15e-41e3-8f39-5dec99d2b1b5).

The fastest run also cost the most on CircleCI. The five jobs used 9,994 credits (about $6), including 5,716 for snapshots. The empty intake worker spent 225 seconds on checkout alone. From its first to last step that worker occupied a Mac for about 31, 30 and 250 seconds respectively. GitHub Mac starts took 4–9 seconds from job creation across the three pushes. Include [longer waits](#could-a-queue-change-the-answer) when testing the effect of overlapping PRs.

### Which work could run in parallel?

Each run had the same 3,326 unit cases across 24 logical bundles, including two skips. Sum the JUnit durations by the first component of `file`. One bundle, `WhereUITests`, took 52–53% of the total. A whole-bundle split could put the separate compiled inventory check on the lighter side.

| Seconds | WhereUITests | Other units | Inventory step | All snapshot cases | Ideal fifth |
| --- | ---: | ---: | ---: | ---: | ---: |
| First | 167 | 151 | 34 | 1,144.1 | 228.8 |
| Second | 182 | 162 | 39 | 1,098.0 | 219.6 |
| Third | 158 | 145 | 38 | 1,101.5 | 220.3 |

The same 93 snapshot cases passed in 85 suites on each push. Worker logs counted 367, 429 and 354 captures, 1,150 in total per run. These totals cannot prove individual capture identity. Divide the case seconds by five for the illustration. Real assignments must keep each suite together.

### How much time is left on a snapshot worker?

Take the first push. The shared build used 278 seconds from the push. The gap from the later native job to the required CircleCI result used 23 more. To finish in ten minutes, each worker would have **299 seconds** after the build. A perfect fifth uses about 229, leaving **70 seconds** for everything else.

| Seconds from provider records | To build finish | Final gap | Available after build | Left after ideal fifth | Observed outside cases on active workers |
| --- | ---: | ---: | ---: | ---: | ---: |
| First | 278 | 23 | 299 | 70 | 144–184 |
| Second | 283 | 31 | 286 | 66 | 179–192 |
| Third | 275 | 33 | 292 | 72 | 120–161 |

The [figure](07.3-ci-layouts.md#what-is-open-to-change) holds the build and final gap fixed. For each of today’s three active workers, subtract its assigned JUnit seconds from the elapsed time between build completion and that worker’s last recorded step. The range includes waiting, fetching products, simulator preparation, work outside the case timers and reporting. Timers can overlap. Treat these differences as a sizing estimate. Some of that work is essential.

The first build finished 278.154 seconds after the push. Job 8654’s worker 0 ran from 326.597 to 822.365, including 360.485 seconds of cases. Of the 183.7 seconds outside the cases, 48.4 elapsed before the first step and 135.3 during the worker’s run. Use only the latter to estimate extra time on a Mac when [modeling a new queue](07.3-ci-layouts.md#1-replay-the-three-runs-locally).

To reproduce, extend the [two-run queries](#how-to-repeat-the-measurement) through 23:50 UTC and add unit job 8663 and snapshot job 8665. Match file, class, name, outcome and number of occurrences across all three runs. Use `./snapshot-shards list N --total 4` for N from 1 to 4 at `5ee167783` to join each snapshot file to its worker. Use unrounded durations before rounding each reported result.

## How to repeat the measurement

Use the [authenticated tools](../../Tools/README.md#weekly-ci-cost-audit). Paginate and deduplicate by ID. Expired logs leave the corresponding details unknown.

**For the two full #820 pushes**, use the [linked Actions runs and CircleCI workflows](#did-the-same-tests-finish-last-on-the-repeat) directly. Follow steps 2–4 below. Use December 27, 2026 from 22:33 to 23:16 UTC on `codex/normalize-app-and-test-layout` for all three queries, including `runs/search`, repository activity and Insights. The earlier survey window excludes both pushes.

**For the historical 07.1 survey**, use the original cutoff and branches.

1. Use `gh api --paginate` under `repos/kyleve/Stuff`. Query `actions/workflows/ci.yml/runs` with `created=2026-12-13T22:13:17Z..2026-12-27T22:13:17Z`, excluding the end. Sort by creation time and run ID descending. Check `branches/main/protection/required_status_checks` and `rules/branches/main` separately.
2. Use [repository activity](https://docs.github.com/en/rest/repos/repos#list-repository-activities) for the matching branch and `after` SHA, or PR creation for the opening. Read `actions/runs/{id}/jobs?filter=all`, `actions/jobs/{id}/logs`, `commits/{sha}/check-runs?filter=all` and `commits/{sha}/statuses`. Verify logged merges with `git/commits/{sha}`. Join by app and job or workflow ID. Require [simultaneous success](07.1-measure-ci.md#2-when-did-the-developer-get-an-answer) on the same event.
3. Set the CircleCI project from `gh variable get INSTALLER_CIRCLECI_PROJECT`. Use `circleci api runs/search` with the [project ID, time range and embedded workflows](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L147-L173). December 22 at 20:00 UTC through the cutoff covers every selected event. Match event type, branch, PR where present and head to the pipeline, then the check URL to the workflow. Exclude release, manual and tag triggers sharing a commit. Compare actual overlapping Mac job intervals, including other CI and distribution runs.
4. Under [`api/v2`](https://circleci.com/docs/api/v2/) read `workflow/{id}/job`, `project/{project}/{number}/tests` and `insights/{project}/workflows/{name}`. Append `/jobs/{job}` to the Insights path for job charges. Use all branches for workflows, the matching branch for jobs and the same dates. Match IDs before summing. Use `circleci job get UUID --json` and `circleci job output get UUID --execution INDEX --step-num NUM --strip-ansi` for checkout, cache, assignment, coverage and `Run tests` timing summaries.
5. The [weekly report](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost.py#L301-L306) ended before December 21 at 00:00 UTC. No selected workflow fell in a completed week at cutoff. Replaying its [charge and clock functions](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L176-L235) on those four #819 pipelines matched all four credit totals. Its clock from pipeline creation to workflow success gave 13:52, 15:17, 14:18 and 15:47, three to four seconds shorter than the contributor waits. That replay is separate from the published weekly totals.
