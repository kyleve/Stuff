# How much time can three more test Macs save?

**Three extra test Macs saved 67 seconds in the first round and 96 seconds in the repeat.** They added [$1.66 and $1.32 in CircleCI compute](#how-did-we-check-cost). When several changes arrive together, [waiting for those Macs](#what-changes-with-the-measured-worker-times) can outweigh the saving. Use the direct move as the baseline for [07.4](07.4-ci-modes.md). Keep the split as a candidate when speed matters.

[07.3](07.3-ci-layouts.md) ran each layout twice on the same proposed merge. **A** kept today’s jobs. **B** moved Mac lint, Bumper, repository tools and host tests to CircleCI. **C** made the same move and split units across two Macs and snapshots across five. All three kept one iOS build and an extra worker for new snapshot suites.

## What changed the wait?

Both proposed layouts finished inside 15 minutes twice. CircleCI compute cost $6.91–$6.99 for B and $8.32–$8.57 for C. [The Linux trials](#can-one-result-cover-validation) tested consolidation separately. None of the runs finished in ten. The native tests and their verifier finished last each time. These are manual runs and [actual PR delivery still needs checking](#what-could-incorrectly-turn-a-check-green).

![Current jobs finished in 20:12 and 18:45, the direct move in 14:18 and 14:40, and the extra workers in 13:10 and 13:04. All six bars use the same scale.](illustrations/ci-layout-results.svg)

**How to read the times.** The table shows minutes and seconds from the first manual dispatch. We calculated differences before rounding. Jobs overlap. Green requires the last expected result on both providers. ‘Start’ includes dispatch and waiting up to the builder’s checkout. Orange shows just two Git steps, on the builder and the final verifier. The verification step comes after both groups of iOS tests. Manual runs omit the push, webhook and PR merge steps. Keep [the real PR waits](ci-observations.md#what-fits-inside-ten-minutes) separate.

| Run | Build | Units | Snapshots | Verified | Web | Tools | Green |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 9:28 | 18:56 | 19:45 | 20:12 | 7:04 | 13:08 | **20:12** |
| B1 | 5:02 | 13:51 | 13:34 | 14:18 | 7:14 | 5:12 | **14:18** |
| C1 | 5:09 | 10:56 | 12:45 | 13:10 | 6:55 | 5:58 | **13:10** |
| C2 | 4:34 | 11:30 | 12:37 | 13:04 | 5:54 | 5:03 | **13:04** |
| B2 | 4:37 | 13:55 | 14:07 | 14:40 | 5:42 | 4:26 | **14:40** |
| A2 | 4:32 | 14:08 | 13:56 | 18:45 | 5:44 | 11:07 | **18:45** |

In A, ‘Tools’ includes the Actions summary. ‘Web’ is the full site job. ‘Verified’ includes the check after both native jobs. All six matched [3,419 iOS cases and 1,150 captures](#can-the-split-preserve-coverage), [364 browser results](#did-website-coverage-change) and the [remaining checks](#can-one-result-cover-validation).

### Did the Mac move help?

**The tool results came back much sooner.** In A the required Tool Tests result arrived at 13:08 and 11:07. In B the corresponding Mac tools and Linux checks were both done by 5:12 and 4:26. The Python step alone fell from 423 to 131 seconds and from 370 to 128. GitHub started the four Mac jobs within 6–20 seconds. We saw little queuing there.

**The full wait still depended on iOS.** The four moved groups finished earlier than native verification in A, B and C. In both rounds A had a [slow checkout in a job that stayed on CircleCI](#why-did-git-delay-the-result-twice). B’s faster overall finish cannot establish how much a change of provider would save.

**What would happen with the same checkout times?** Substitute B’s builder and verifier checkout durations for A’s in each round. Keep all other elapsed times, including launch and setup. A would finish in 15:33 and 14:37. This illustration shows the effect of the two transfers. It cannot control for different case speeds. All measured results include the actual waits.

<details>
<summary>Four moved jobs and their setup</summary>

Start is the range in seconds to the first step on each Mac, including dispatch and queue. Finish times run from dispatch. Minutes and cost here cover just these four jobs. The first and second rounds use separate pipelines and fresh machines.

| Run | Start (s) | Lint | Bumper | Host | Tools | Mac min | CircleCI |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 6–7 | 1:35 | 4:57 | 3:16 | 12:57 | 22.3 | Actions |
| B1 | 49–65 | 2:06 | 3:20 | 3:05 | 5:12 | 9.8 | $1.16 |
| C1 | 46–47 | 1:38 | 3:22 | 4:06 | 5:58 | 12.0 | $1.43 |
| C2 | 5–17 | 0:59 | 2:08 | 2:01 | 5:03 | 9.3 | $1.11 |
| B2 | 7–59 | 2:21 | 2:49 | 2:44 | 4:26 | 9.3 | $1.11 |
| A2 | 6–20 | 1:15 | 2:19 | 4:19 | 10:58 | 17.8 | Actions |

The Python row measures the full step, including discovery. Each run passed 879 cases with no skips. npm and Bundler install site and Fastlane dependencies.

| Repository tools | A1 | B1 | C1 | C2 | B2 | A2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| npm ci (s) | 93 | 32 | 41 | 37 | 37 | 61 |
| Bundle install (s) | 60 | 18 | 25 | 18 | 20 | 46 |
| Python suite (s) | 423 | 131 | 145 | 146 | 128 | 370 |
| Whole job | 12:50 | 4:23 | 5:11 | 4:47 | 4:19 | 10:38 |

</details>

### Why did Git delay the result twice?

The [current checkout](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L73-L98) first clones without file contents. Checking out the merge then downloads its files. All three trial configurations used that same strategy with a frozen merge. In A1 the builder took 4:51 for checkout. Git reported 243 KiB/s for a 67.97 MiB transfer. The website Mac fetched the same size at 14.86 MiB/s and finished checkout in nine seconds.

In A2, units and snapshots both passed by 14:08. The [coverage job](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L596-L604) then spent 4:12 on checkout. In the other five runs it took four to five seconds. The verifier itself took 0.44 seconds in A2. Both slow transfers happened on CircleCI. There is no evidence tying them to the four Mac jobs on GitHub.

**Does verification need a full checkout?** The verifier independently discovers tests from [project declarations and snapshot sources](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/verify_coverage.py#L22-L40). RegionKit’s compressed GeoJSON and TWKB files account for 53.3 MiB of 83.1 MiB of unique file content in Git on this merge. The verifier does not read them.

In a local experiment we gave the verifier two clones. One used a full checkout. In the other we ran `git sparse-checkout set --no-cone '*.swift' '*.py' '/.circleci/'` before checkout. We kept the exact merge and both parent checks. We packed the unique file objects present in each tree with `git pack-objects --no-reuse-object --no-reuse-delta --stdout`. The packs were 66.6 MiB and 2.8 MiB. This excludes history and LFS downloads.

The unchanged `python3 .circleci/verify_coverage.py verify` found the same 24 unit bundles and 85 snapshot suites. It matched the A1, A2, B1 and B2 reports, rejected a wrong workflow and required the empty worker’s result. This establishes a smaller input on this revision. It gives no hosted time saving yet. Recheck discovery when adding a suite before relying on a reduced checkout. A missing source file must never narrow the inventory silently.

### How much did three more Macs buy?

In round one C’s builder finished seven seconds later. From build completion to verified tests C saved 74 seconds. In the repeat, the builds finished within four seconds and C saved 92 seconds after the build. B waited on units once and snapshots once. C waited on snapshots both times. The extra workers used 14.1 and 11.1 more Mac minutes across the whole run.

| Native work | A1 | B1 | C1 | C2 | B2 | A2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| All unit case seconds | 324 | 335 | 342 | 405 | 335 | 353 |
| All snapshot case seconds | 1251 | 1067 | 1296 | 1289 | 1175 | 1092 |
| Build to units | 9:29 | 8:49 | 5:47 | 6:56 | 9:17 | 9:35 |
| Build to snapshots | 10:17 | 8:32 | 7:36 | 8:03 | 9:30 | 9:24 |
| Build to verification | 10:45 | 9:16 | 8:02 | 8:31 | 10:03 | 14:12 |
| Unit credits | 1812 | 1752 | 2178 | 2544 | 1836 | 1898 |
| Snapshot credits | 5854 | 4858 | 6831 | 6818 | 5304 | 5000 |

**Why split both jobs?** Keep B’s build and final verification time. Replace only the elapsed unit or snapshot job time after the build with C’s time in the same round. Both jobs have to finish. This is a replay. We did not pay for another layout.

| Estimated saving relative to B | First round | Repeat |
| --- | ---: | ---: |
| Split only units | 17 s | 0 s |
| Split only snapshots | 0 s | 13 s |
| Split both | 73 s | 87 s |

**Could rebalancing get us under ten?** Hold the builder, verification and total work on the active test Macs fixed. Split unit work perfectly in two and snapshot work perfectly in five. Let all workers start immediately and assume intake adds no delay. We would still finish in **12:18 and 11:44**. In C2 the average active snapshot Mac needed 403 seconds. The ten-minute budget left 299. Getting below ten needs less work or faster execution somewhere else.

<details>
<summary>Why the first prediction was optimistic</summary>

**Where did the estimate miss?** Before running C1, reassigning B1’s case times with the [same replay method](#can-we-reproduce-the-original-runs) predicted 6:30 after the build. We measured 8:02. The combined unit job finished within about three seconds of its estimate. Snapshot worker 0 took 7:36. Compared with the estimate, its cases added about 58 seconds, other work on the Mac 32 and launch four. Across all five workers, 72 of 93 cases ran slower in C1. They used 229 more case seconds in total.

Since C ran first in the second round, applying the same calculation to B2 is a check after the fact. It gives 7:53 after the build against 8:31 measured. The 93 snapshot cases used 114 more seconds in C2 than B2. The same cases can take different amounts of time. We cannot assign that difference to the split alone.

</details>

<details>
<summary>Build steps and worker launch times</summary>

The selected build steps are seconds. To checkout includes dispatch, queuing and initial setup. Built includes all steps, even those omitted here, in minutes and seconds.

| Run | To checkout | Checkout | npm | Generate | Compile | Save | Built |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 42 | 291 | 33 | 35 | 92 | 42 | 9:28 |
| B1 | 42 | 11 | 32 | 45 | 92 | 41 | 5:02 |
| C1 | 58 | 8 | 33 | 36 | 93 | 41 | 5:09 |
| C2 | 43 | 12 | 32 | 22 | 96 | 38 | 4:34 |
| B2 | 45 | 10 | 32 | 22 | 96 | 41 | 4:37 |
| A2 | 42 | 10 | 33 | 23 | 94 | 41 | 4:32 |

Launch runs from build completion to a worker’s first step. Fetch attaches the workspace. Launch, Checkout and Fetch show the range in seconds across all test Macs, including empty intake. Verify measures seconds from both test jobs finishing to native verification. The final columns give total time from build to verification and the compute cost of the test workers alone.

| Run | Launch | Checkout | Fetch | Verify | After build | Test cost |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 24–31 | 8–13 | 11–16 | 28 | 10:45 | $4.60 |
| B1 | 2–9 | 7–12 | 10–11 | 27 | 9:16 | $3.97 |
| C1 | 3–13 | 6–13 | 10–16 | 25 | 8:02 | $5.41 |
| C2 | 2–61 | 8–10 | 10–13 | 27 | 8:31 | $5.62 |
| B2 | 5–63 | 7–10 | 10–12 | 33 | 10:03 | $4.28 |
| A2 | 5–63 | 9–10 | 10–12 | 277 | 14:12 | $4.14 |

Each test worker fetched about 570 MiB, even with empty intake. The workers fetched 2.78 GiB in A and B, 4.45 GiB in C. A worker can fetch the build while its peers do the same. Adding the transfer times together would overstate the wait.

</details>

### Did website coverage change?

Every run matched the original nine browser projects, including the five intentional Flyover skips. The website always finished before iOS verification.

<details>
<summary>Website timings and coverage</summary>

Seconds per step. The observer timed the commands launched by the [existing worker](../../Tools/CI/web_worker.py#L138-L178) and preserved their exit status. Total time on the Mac includes all setup, browser runs, and storing results. InstallerKit, Flyover and Station Type passed workspace checks and 4, 17 and 124 unit tests respectively. The shell tests passed.

| Website job (s) | A1 | B1 | C1 | C2 | B2 | A2 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| To first step | 30 | 64 | 46 | 21 | 7 | 5 |
| Checkout | 9 | 9 | 15 | 18 | 12 | 9 |
| Install mise | 29 | 5 | 5 | 4 | 5 | 5 |
| Install tools | 4 | 4 | 4 | 4 | 3 | 4 |
| npm ci | 43 | 39 | 41 | 35 | 33 | 33 |
| Fetch artwork | 2 | 2 | 2 | 2 | 2 | 2 |
| Install browsers | 10 | 10 | 14 | 9 | 9 | 9 |
| Workspace checks | 11 | 12 | 12 | 11 | 11 | 11 |
| Unit tests | 7 | 8 | 7 | 6 | 5 | 5 |
| Flyover shell | 6 | 8 | 8 | 5 | 5 | 7 |
| Flyover browsers | 78 | 75 | 75 | 63 | 62 | 65 |
| Editor browsers | 188 | 193 | 180 | 170 | 183 | 185 |
| Total on Mac | 393 | 370 | 369 | 333 | 335 | 338 |

The [Flyover suite](../../Web/Flyover/playwright.config.ts) passed 199 cases with five intentional skips across six projects. [Station Type](../../Web/SubwayMosaic/playwright.config.ts) passed 160 cases on three. Every report had one attempt per result. We compared every workspace, project, file, spec ID and outcome with A1. The sorted JSON digest starts with `f21353cc787b42e3`. The [failure probe](#what-could-incorrectly-turn-a-check-green) checks the traces.

</details>

## When would more workers help?

**Before the timed trials** we required C to beat B in every matched pair and remain quicker across realistic workloads. If capacity or start order can reverse the result, leave the choice open. Separate a change of provider (A to B) from a change of test assignments (B to C).

### Can we reproduce the original runs?

The [three pushes](ci-observations.md#what-fits-inside-ten-minutes) give us three different sets of case times and delays. In A the calculation matches every recorded push to green. B and C below are estimates with enough machines and the four moved checks taking their GitHub durations. The hosted runs test that assumption.

| Push | A observed and replayed | B modeled | C modeled | C saves | B → C Mac minutes | B → C CircleCI compute |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| First | 15:23 | 15:23 | 12:05 | 3:18 | 63.8 → 70.8 | $8.13 → $8.97 |
| Second | 14:38 | 14:38 | 12:11 | 2:27 | 60.7 → 67.8 | $7.76 → $8.62 |
| Third | 13:47 | 13:47 | 11:35 | 2:12 | 61.5 → 68.4 | $7.84 → $8.68 |

For A, take each execution’s first and last step from `circleci job get --json`. Add the delay after its prerequisites and the job’s tail after its last worker. Start verification after both native jobs, and require web and GitHub too. The CircleCI result on GitHub precedes the final API timestamp by less than one second on all three. Keep that difference. Pricing only occupied steps comes within three cents of the [Insights totals](ci-observations.md#what-fits-inside-ten-minutes).

For C, keep one build. Subtract case seconds and the inventory check from each worker’s occupied time. Add back the newly assigned cases and one inventory check on the second unit worker. Reuse the original three snapshot workers’ delays and other work in order, cycling back for workers four and five. Keep the intake worker. The first push’s heaviest actual assignment would take 240 case seconds, even though the training estimate was 217.

### What happens when several PRs run together?

From December 21 at 00:00 to December 28 at 01:04 UTC, 78 of 144 iOS workflows lasting at least 90 seconds overlapped another qualifying workflow. Of 71 overlapping pairs, 29 both passed. These counts include cancellations. Use exact Insights start and stop timestamps. One pair was eight milliseconds apart despite overlapping rounded durations.

On December 21 [three](https://app.circleci.com/workflow/21cf0c08-cdb8-433e-96e0-606a283455dc) [different](https://app.circleci.com/workflow/8cef1c1e-339e-456a-8366-35f871c45ed5) [workflows](https://app.circleci.com/workflow/d380786e-a8c4-4a42-9fb4-e6627fd6debc) occupied three large Macs together for 105 seconds, then 15 medium Macs for 64 seconds from 21:39:01 UTC. That establishes observed overlap. CircleCI describes [soft limits per class](https://circleci.com/docs/guides/optimize/concurrency/). Neither the ceiling nor the number available at the next push is known.

These are **modeled seconds saved by C on the arriving PR**. A negative value means it took longer. For simultaneous PRs we followed one PR and varied who got a machine first. Each run includes all work. Other PRs and releases consume capacity without adding to that PR’s cost.

| Demand | 15 medium Macs | 18 medium Macs |
| --- | ---: | ---: |
| One PR | +132 to +211 | +132 to +211 |
| Two simultaneous PRs | −208 to +211 | +98 to +211 |
| PR 246 seconds after main, with an archive | +38 to +177 | +132 to +211 |
| Three simultaneous PRs | −181 to +195 | −187 to +211 |

Use one large Mac per build. Schedule each ready job on the first free machine. Vary whether launch holds a slot, which PR starts first and whether intake, units or snapshots go first on a tie. Use the measured combinations, then low, median and high values together. Active snapshot launches took 7–59 seconds, with 113–135 other seconds on a machine. Units took 3–8 and 157–178 seconds respectively, plus 34–39 seconds for inventory. Empty intake occupied a Mac for 30–250 seconds. Model moved jobs starting with the web worker, with up to 59 seconds in the slow case. Charge launch time only once.

The main example uses the [observed start gap](ci-observations.md#how-long-did-the-first-full-run-of-820-take) and a 266-second archive starting 47 seconds after the main workflow began. Hold one medium slot for that interval. With one large Mac, some PRs queue behind main and the two test groups overlap less. In a separate stress test with two large Macs, a PR arriving after two minutes and a medium slot held for twelve minutes, the 15-slot range was −95 to +43 seconds.

**Retry example.** A late snapshot failure on the first push followed by a repeat of the entire parallel job would take B to 25:45 (+$3.12) and C to 19:08 (+$3.64). Repeating only C’s failed worker 1 would instead bring C to 17:39 (+$0.67). The unit job would add $1.02 to B or $1.33 to C. These are estimates with immediate retries. The trials start fresh workflows because inherited workspaces could mix attempts.

### What changes with the measured worker times?

We replaced the estimated jobs with the two measured B–C pairs. Replaying each run on its own reproduced the elapsed time and Mac minutes. Then we gave both splits the same builder, website, tools and other independent checks, trying each side’s times. Each split kept its observed launches, worker durations and verification. The ranges below are **seconds saved by C**. They isolate the work after the build. The first table repeats the scenarios above.

| Demand | 15 medium Macs | 18 medium Macs |
| --- | ---: | ---: |
| One PR | +74 to +92 | +74 to +92 |
| Two simultaneous PRs | +35 to +92 | +74 to +92 |
| PR 246 seconds after main | +74 to +92 | +74 to +92 |
| Three simultaneous PRs | −257 to +92 | −249 to +92 |

**What about a week of actual start times?** We also replayed the 144 start times above with each run doing this same #820 workload. We freed the 47 canceled runs’ Macs at their recorded stops. We added the 32 app archives at the times of their first Mac steps and charged one medium slot each for their actual step spans. We kept three large Macs for builders. Other workloads and provider-wide delays are unknown.

These ranges cover all 78 successful non-main starts and 19 main starts. Each value is a modeled difference on the same arrival. The week supplies the spacing between runs. It cannot tell us how often C would win.

| Medium Macs available | Non-main starts | Main starts |
| ---: | ---: | ---: |
| 14 | −80 to +117 | −134 to +95 |
| 15 | +2 to +108 | −134 to +92 |
| 16 | +32 to +103 | −134 to +92 |
| 18 | +74 to +92 | −114 to +92 |
| 21 | +74 to +92 | +35 to +92 |

With 15 medium slots C finished earlier for every modeled non-main start, by as little as two seconds. The only loss at that capacity was on main. In the [December 21 burst](https://app.circleci.com/workflow/21cf0c08-cdb8-433e-96e0-606a283455dc) workflows started 0, 27 and 104 seconds apart. The middle one was canceled 604 seconds into the burst. Replaying just those three starts with each pair of measurements, C saved 46–92 seconds on the first run. Main finished 70–134 seconds later. At 14 medium slots even a non-main run could lose 80 seconds that week.

**What would resolve the choice?** Measure the available capacity and the time to green for real PRs arriving close together while main is busy. Compare the same coverage, include retries and record which PR waits. One more isolated run cannot settle that question.

**Could changing worker order help?** On all 19 successful four-worker main snapshot jobs sampled that week, index 3 started first. Index 0 started last 18 times. The median gap was five seconds. Swapping just the start delays of worker 0 and empty intake would have saved zero seconds in both A runs, zero and 13 seconds in B, and 10 and 39 seconds in C. C2 had a 57-second gap. Swapping saved only 39 seconds because another worker would have finished last. The [worker index](https://circleci.com/docs/reference/variables/) identifies an assignment. We have no guarantee of launch order.

## Can the split preserve coverage?

The three latest compatible main timing samples were [8647](https://app.circleci.com/workflow/81d89b77-2f02-4af6-9438-bdb508268217/job/35e62798-4ab1-48fe-8bbf-f75a2289517f), [8632](https://app.circleci.com/workflow/d3ee604d-d5b3-4a62-a882-641050721e00/job/b8e55711-1084-4057-ad55-45a542859e1e) and [8332](https://app.circleci.com/workflow/9125a0ab-ef11-4744-b721-673a73386887/job/a77268db-531b-4982-9dfc-5a70ab54e696). All nine JUnit files together supplied three matching sets of 85 suites and 93 passing cases on Xcode 27.2 and medium M4 Pro. [Balancing a copy](07.3-ci-layouts.md#how-should-c-divide-the-work) moved 72 suites and lowered the heaviest estimated assignment from 379 to 217 seconds. The trial file’s SHA-256 is `943981b3a4fc2dbcabe56d60be7c3077a7e2a084db0037c5f6f0731818da29f6`.

<details>
<summary>Reproduce C’s five assignments after trial branches and timing reports expire</summary>

A and B use the [original assignments](https://github.com/kyleve/Stuff/blob/e71e778806de6617828fe4fdee0849335d051534/.circleci/snapshot-shards.json). Sort all 85 full suite names together in byte order, numbering them 1 to 85. For C, put those names at the following zero-based worker indices. Index 5 takes new suites.

| Worker | Suites | Positions in the sorted list |
| ---: | ---: | --- |
| 0 | 16 | 3, 8, 11, 13, 19, 26, 27, 38, 45, 46, 60, 69, 79, 80, 82, 83 |
| 1 | 16 | 1, 4, 9, 10, 14, 17, 21, 30, 31, 37, 42, 43, 51, 61, 65, 84 |
| 2 | 17 | 2, 7, 18, 23, 32, 36, 48, 49, 50, 57, 58, 64, 66, 71, 72, 74, 78 |
| 3 | 18 | 5, 6, 15, 16, 20, 25, 28, 29, 33, 41, 44, 52, 59, 67, 68, 76, 77, 85 |
| 4 | 18 | 12, 22, 24, 34, 35, 39, 40, 47, 53, 54, 55, 56, 62, 63, 70, 73, 75, 81 |

</details>

The [current verifier](../../.circleci/verify_coverage.py) expects one unit report. For C we adapted a copy to require two unit reports and six snapshot reports. It checked each assignment against the project, kept grouped tests together and rejected gaps, overlaps and duplicate cases.

On the same local build, `WhereUITests` ran 834 cases. The other 23 bundles ran 2,492 and checked all 85 compiled snapshot suites. Every case identifier and outcome matched A, including five expected failures and two opt-in skips. The latter are the backup upgrade and flight fixture export helpers.

On that same build, all five active workers passed. The sixth reported an empty intake. Together they matched A’s 93 snapshot cases, 1,150 capture occurrences and 1,026 reference PNGs. The two layouts also matched the compiled list. We checked the same 3,419 results against a fresh replay of the verification step for each layout.

| What matched | Sorted values compared, including repetitions | SHA-256 prefix |
| --- | --- | --- |
| All cases | JUnit file, ID, class, name and outcome | `41463ac2e505a702` |
| Captures | Suite, test, capture ID and mode, checked against the timing log | `cf76d5e4d016593c` |
| References | Suite, path and SHA-256 of the hydrated file | `224d49d6a7972e13` |
| Inventory | Compiled snapshot suite names | `04cda42c56e3ea2f` |

Each hosted run matched the local reference on all four comparisons. Each active snapshot log had zero retry messages. The ten retry lines in the unit logs per run came from [deliberate failures](../../Apple/Shared/SnapshotKitTesting/Tests/AssertSnapshotsTests.swift) and [configured retries](../../Apple/Shared/SnapshotKitTesting/Tests/CaptureConfiguredSnapshotTests.swift).

These are checksums of sorted compact JSON arrays with ASCII escaping. We compared the complete arrays offline. Each hosted verifier checked the manifest, schemes, assignments and workflow for its own build. Workers in each job had to agree on the job ID.

**Which checks happened offline?** We also looked up the expected job IDs in CircleCI. In local replays of A, B and C, changing the job ID on every snapshot report together passed the hosted verifier’s checks. Comparing with the provider record caught the substitution. All six real runs matched.

On both local layouts the combined checks rejected 17 defects. Examples include losing one passing case, changing an expected failure to a pass, duplicating a case, omitting empty intake, reusing a whole job from a different attempt and losing a capture or reference. Detecting a missing case, capture or reference relied on the independent local lists.

**New tests.** After freezing the split, we added `TrialAdditionTests` to the test project and ordinary tests and added `TrialFailureCardSnapshotTests` with seven reference images. We regenerated and rebuilt. The second unit worker ran the new case once, the compiled list grew to 86 and intake ran the new suite once. No assignment changed.

**Real failure.** Substituting the dark reference for the light one in the newly added suite changed 610,236 pixels. `./test` returned 65. JUnit export returned 1 and still wrote one failing case. We inspected both images from the log paths and kept the log, result bundle, seven timings and one `diffs.jsonl` record for the comparison. No `failures.json` was produced. We repeated only this negative test to collect both images before restoring the fixture. Recording stayed off.

## Can the installer pages move off the builder?

A second checkout rendered all 12 pages twice in 4.97 and 4.24 seconds. All 19,340,227 bytes matched the test bundle, including CSS and 20 image references to two distinct artworks. Fast gzip took 0.35 seconds and still left 14.88 MB. After `./xcode --no-open`, a separate builder with no `node_modules` used the matching file. Its real `./test ToolsSnapshotTests` run matched all 24 captures and references without installing npm packages. Missing pages, a stale revision, a different run and a changed file each stopped the real build and left no valid manifest.

The builder spent 33 seconds on `npm ci` on each push. The separate web worker already paid 38, 34 and 35 seconds for npm. Waiting for that whole job would delay a builder that finished in 4:35–4:43 until 5:29–5:57, before counting the remaining build work. Sharing would need earlier delivery, transfer, checks and a retry path. Keep generation on the builder until the complete handoff proves faster.

## Can one result cover validation?

**Try one full CircleCI result in the rollout rehearsal. Keep the six required checks until it proves what ran.** For a bottom PR, B and C replace the six current checks with two candidate results. One is `Linux checks` from Actions (app 15368). The other is `full - 5f599fdc` from CircleCI (app 18001). Each name has its own `Study 073` layout prefix in the trials.

| [Required today](ci-observations.md#what-would-have-to-pass-on-820) | Job inside the proposed CircleCI result | Job inside the proposed Actions result |
| --- | --- | --- |
| Lint & Formatting | Mac lint | |
| Web Checks & Tests | | Web Checks & Tests, both lint commands |
| Tool Tests | Tools, including offline assembly | TLA+ models |
| Bumper Bowling | Bumper | |
| Build & Test (macOS) | Mac host, including both controller checks | |
| iOS CI - 5f599fdc | Build iOS, Units, Snapshots, Coverage and Website | |

On Actions, the final job requires both successful jobs **and** positive outputs for lint, its regression tests and the models. On CircleCI, we verified individual commands and compared the expected jobs to the provider record outside the workflow. Moving both Linux jobs would put all eleven jobs in this layout under one workflow. A contributor could inspect and retry them in one place. Keep separate jobs so a model failure need not repeat npm setup. One provider also removes the need to match two providers’ results across retries. Each required check still needs evidence for the same source and attempt. For example, the host job could still report success if someone removed one controller command. We checked the two controllers separately offline.

The [CircleCI Linux trial](https://app.circleci.com/workflow/efeb7ab4-cc5f-4b3b-89e4-5c9dd0c43309) finished in 3:36 including its final check. Cold lint installed npm in 71 seconds, ran lint in 22 and its rule tests in 54. Models took 198 seconds. Removing the models receipt failed the check. Restoring it passed. The hosted check required the right source and workflow and a nonempty job ID. We compared both IDs with CircleCI’s records offline. Both matched.

### Which tool checks need a Mac?

Use the [same commands](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L84-L121). On CircleCI’s medium `cimg/python:3.12` container we checked that Swift, `swiftc` and Xcode were absent, verified mise, disabled install hooks and prepared the locked tools explicitly. We ran the groups independently so an early failure could not hide later results.

- **Passed on Linux.** Ruby import audit, installed catalog (10 tests), RegionKit resource verification, GIS (23 tests), CircleCI helpers (21 tests) and shard plan. These could move together if it saves a Mac or shortens the wait. Splitting them into jobs now would repeat setup.
- **Python.** The [final run](https://app.circleci.com/workflow/b45da306-8ddd-4897-a3e2-9c90fd3e34e4) took 4:21 for the suite. All 879 cases were discovered. Of those, 874 passed and five skipped. Direct imports, Swift layout and grouped inventory require SwiftSyntax. Stamping requires PlistBuddy. `xcstrings --help` needs Swift. All five run in the Mac suite, so keep it together on Mac.
- **Fastlane.** Four Fastlane cases failed. [The test double](../../Tools/InstallerKit/Fastlane/test/support/fastlane_actions.rb#L53-L58) passes options to the real `BuildAppAction`, which checks for Xcode. The frozen bundle installed on Linux. Direct Swift checks, host tests and the WebKit run stayed on Mac.

**The runner can change a test’s behavior.** These failures reproduced with the existing fixtures.

1. A Bash child reread CircleCI’s `BASH_ENV`. That put real tools back on a path the preview and signing fixtures had restricted. The concurrent Flyover build passed alone in 2.52 seconds. [The preview fixture](../../Tools/Flyover/Tests/test_flyover_site.py#L118-L176) stalled. We reproduced that lookup with a local stand-in. Let the step load its tools, then unset `BASH_ENV` for its children.
2. The Linux job had a terminal. [A fixture that expects noninteractive input](../../Tools/InstallerKit/Tests/test_installer_setup.py#L627-L634) waited for a password. A bounded control timed out at 12 seconds. It passed in 0.59 seconds with `</dev/null`. All signing tests use fixtures. No signing credentials were supplied.
3. Two installer CLI tests clear the path deliberately. They failed when mise lived only in a trial directory. Putting the same verified binary at `~/.local/bin/mise` matched [the supported lookup](../../Tools/Web/astro_site.py#L14-L31) and both passed.

**What did those probes cost?** All six Linux workflows together used 579 credits, about $0.35. The lint and model trial used 64, including one credit for checking both results. The [first portability run](https://app.circleci.com/workflow/ebda613b-fcfa-422d-b8bb-03295a03e540) timed out in Python and cost 156. We [stopped the repeat](https://app.circleci.com/workflow/300c0cc4-73d9-4123-9aac-3f658604085d) at 59 after isolating the preview. [Shell isolation](https://app.circleci.com/workflow/cba905ac-b9f6-4e2b-96b8-a4604a33fd73) and [closed input](https://app.circleci.com/workflow/6125af94-6371-4f3b-85a6-6db6616ba913) exposed the remaining failures at 137 and 87. The final Python control cost 76.

### What could incorrectly turn a check green?

**Real commands.** In disposable checkouts we changed one expectation at a time. The CreditKit stale-report check, Where asset count, Periscope syntax classification, exported gem API, Flyover catalog path, offline Pages digest and a Bumper rule each failed in the intended test. Ruff rejected an unused import. The compatibility model rejected an invalid admission. Both the Ruby controller from main and the proposed Python controller accepted the exact head and independently rejected a changed `WHERE_AUDIENCE` in its generated project. These were unsigned checks. Mr Review was absent.

**How long before a failure was useful?** In the first Linux portability run the Python step timed out 14:10 after dispatch. The repeat ran the independent Fastlane check earlier and exposed the missing Xcode requirement at 2:48. Those are step completions on different attempts. They do not predict the time to a red PR.

**What did the trials miss on host failure?** We ran each configuration’s failure command locally with eight diagnostic files in a temporary home. All three collected the host log, Xcode result, Tuist session and three matching crash files. Their filename filter lost `xctest-001.ips` and a nested crash report. Reusing [the existing directory copy](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L220-L235) in each scratch command recovered all eight with matching contents. B and C still refused to collect without proof of a successful merge checkout. All timed jobs passed, so none ran that command. The comparison supports timing. It cannot establish equivalent failure uploads.

**Would a browser failure leave evidence?** In the disposable copy, one new desktop test per site expected HTTP 418 from the local server. Each received 200. Playwright returned 1 with a failing JSON record and a readable trace ZIP after 2.5 seconds on Flyover and 2.1 seconds on Station Type. The [real verifier](../../Tools/CI/web_worker.py#L89-L135) rejected both reports. This checks local diagnostics. A green hosted run has no failure traces to recover.

**Replayed results.** The job keys `test-web` on GitHub and CircleCI refer to different work. We dropped them independently. Across A, B, C and consolidation the offline comparison rejected 47 faults each. Those include removing any of 11 jobs, dropping an individual required check, skipping or neutralizing models, cancellation, an old success, the wrong app or merge and substituting an upper result at promotion. We also executed the GitHub summary scripts with missing or skipped inputs. Neither accepted them. This checks the comparison logic. It does **not** show that a provider would withhold success if its configuration omitted a job.

**What did the provider accept?** We ran `circleci config validate` on two more copies. One omitted Bumper from B. One filtered out models on every branch but left the Linux result depending on both jobs. Both configurations were valid. Deriving the expected runs from those copies and replaying their results against the full inventory exposed both gaps. We did not launch the defective workflows.

**What would make one result safe?** Require evidence for every expected check on the right source and attempt, even when a prerequisite is [filtered out](https://circleci.com/docs/reference/configuration-reference/#requires). Test removing a single command inside a green job, removing the final verifier and retrying a job before switching. A status from the wrong workflow or an old upper run must leave validation incomplete. The Linux trial proved the missing-file case for two jobs. A live full workflow and its behavior on promotion still need [07a](07a-ci-migration.md).

**Which event ran?** We evaluated the checked-in conditions for both providers. Upper PRs get both lints including guidance, without lint regression tests. Promotion with the same head and a bottom PR require full validation, as do main and manual runs. `NO-CI` opts out at either PR position. A schedule does not request the PR workflow.

**Why keep [Q-13](README.md#questions-and-resolutions) open?** On [upper pipelines 4916 and 4920](ci-observations.md#two-upper-runs-on-820), CircleCI supplied `d28bf7587` as the base. GitHub’s merge had `18340d18d` first because it combined main and that base. Both would fail today’s [parent check](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L78-L99). Keep that check. Before moving upper lint, prove the correct parent chain, distinct result names and a new full result on same-head promotion. Manual runs cannot establish any of those events.

## Which source actually ran?

All timed runs used the same [#820 tree](https://github.com/kyleve/Stuff/tree/e71e778806de6617828fe4fdee0849335d051534). The merge was `243779456252fbc60e3f9194357e7f3c6497c167`. Its first parent was [main](https://github.com/kyleve/Stuff/commit/459335479a9deb7fb17a99e0442c855dc352bbeb) and its second was the PR head. Each source job checked that ordered triple before executing repo commands. The two extra installer checkouts used the exact head and main separately.

**Why do the provider links show other commits?** Manual-only configurations held the trial verifier, assignment and observer. They fetched the frozen merge separately. We checked the configuration and checkout identities on both providers, including the actual SHA lines in worker logs. We matched attempts by workflow ID, job ID and worker index. The first two API requests with different configuration and checkout branches were rejected. A control with matching branches ran no workflows.

| Layout | Trial name prefix | Configuration and verifier revision |
| --- | --- | --- |
| A | `Study 073 A` | `c2c7803f543c5b5e86f88cd0d4f5a90af2135a59` |
| B | `Study 073 B2` | `0c2a528cf22b0c662c64da68c6aecdc508560546` |
| C | `Study 073 C2` | `fa74c1362d92550849d2da2fdc0ab5a216318356` |

The layout letter and run number identify the sample. The provider name prefix identifies the configuration. B2 and C2 included the [shell and input fixes](#which-tool-checks-need-a-mac) discovered in the Linux probes. Their predecessors ran no jobs. Use the run links to distinguish attempts. The temporary configurations and source refs were removed after verification. The provider links and logs are subject to retention.

### What could change between runs?

We ran one trial at a time. Every run got a fresh pipeline, workflow and build. Each layout had its own cache keys. We repeated in reverse because A1 had a slow checkout and identical tests varied across the first round. Cache hits only describe the named caches. Package registries, network throughput and runner load could also vary.

Other CI could still run. From 02:03:14 to 02:19:16 UTC, a [separate iOS workflow in this repo](https://app.circleci.com/workflow/dcf313bc-f94c-4305-9c31-f27bfa9f2542) overlapped B1 and C1. Its medium Macs worked alongside ours for 231 seconds of B1 and 586 of C1. Four were busy when C1’s builder finished. The two runs together reached 14 medium Macs for 24 seconds. C1’s test Macs still started within 13 seconds. We cannot tell whether sharing affected case speeds. The repo’s pipeline records showed no other CircleCI workflows during the reverse round.

We started both requests together and used the time just before dispatch. At the end, we took the latest of the expected checks, the CircleCI workflow and the Actions run. Check results have second precision on GitHub. Times and differences round separately. Mac minutes sum first to last step per CircleCI worker and job start to completion on Actions. Peak counts simultaneous active Macs on both providers. Start delay includes dispatch and provisioning. It cannot isolate the provider queue.

All six used arm64 Debug builds with Xcode 27.2 (`27B52`), SDK `24B8118` and the iOS 27.2 simulator check. The manifests and job steps agree. The large M4 Pro built the schemes. Each native, website or moved Mac job used medium M4 Pro. [Tool pins](../../.mise.toml) and the lockfiles stayed fixed. GitHub ran A’s four groups on `xcode-27`.

All starts were on December 28, 2026 UTC. The pipeline links open the measured workflow. CC time runs from CircleCI pipeline creation to workflow completion. GH time runs from dispatch to the final Actions run update. The last column counts named cache hits out of attempts on each provider.

| Run | UTC | Pipeline | CC time | Actions run | GH time | Hits CC · GH |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 01:32:43 | [4947](https://app.circleci.com/workflow/cad2dd1c-f938-40ef-96f6-06a8ecc52399) | 20:12 | [52202975462](https://github.com/kyleve/Stuff/actions/runs/52202975462) | 13:08 | 0/3 · 0/6 |
| B1 | 01:53:22 | [4951](https://app.circleci.com/workflow/242e985c-654e-4ef3-88bd-af2123093b88) | 14:17 | [52205410641](https://github.com/kyleve/Stuff/actions/runs/52205410641) | 3:18 | 0/7 · 0/2 |
| C1 | 02:08:13 | [4954](https://app.circleci.com/workflow/09c19af8-877e-46e9-92a9-035d614df3de) | 13:09 | [52207208197](https://github.com/kyleve/Stuff/actions/runs/52207208197) | 3:08 | 0/7 · 0/2 |
| C2 | 02:21:55 | [4956](https://app.circleci.com/workflow/d0b816e1-9b79-4480-8a62-a6d51805f712) | 13:03 | [52208926711](https://github.com/kyleve/Stuff/actions/runs/52208926711) | 3:35 | 7/7 · 1/2 |
| B2 | 02:35:32 | [4957](https://app.circleci.com/workflow/d5abd9c3-bdf8-44af-9d2c-5b60f1e19f98) | 14:39 | [52210613166](https://github.com/kyleve/Stuff/actions/runs/52210613166) | 2:56 | 7/7 · 1/2 |
| A2 | 02:50:38 | [4960](https://app.circleci.com/workflow/685ba0d3-be0b-4197-bad4-e9d690f1dea1) | 18:44 | [52212438967](https://github.com/kyleve/Stuff/actions/runs/52212438967) | 11:08 | 3/3 · 5/6 |

## How did we check cost?

**$57.16 against the [$100 trial budget](README.md#q-82)** using conservative allowances. CircleCI reported 73,962 credits ($44.38 at list price). The six timed runs used 73,383 credits. [The Linux trials](#which-tool-checks-need-a-mac) used 579, including failures and cancellation.

For the budget we rounded each timed run’s provider amounts up to cents. That gives $44.06 for CircleCI plus $0.35 for the Linux trials and $4.75 for Actions at the assumed rates. We reserved $8 for data, allowing $1 per timed run and $2 for local and preliminary transfers. The table shows the individual estimates before those reserves. The invoice and account allowances are unknown.

| Run | Peak Macs | Mac min | Credits | CircleCI | Actions estimate | Data estimate |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A1 | 6 | 76.0 | 12,479 | $7.49 | $2.49 | $0.47 |
| B1 | 7 | 53.4 | 11,518 | $6.91 | $0.04 | $0.53 |
| C1 | 10 | 67.5 | 14,291 | $8.57 | $0.04 | $0.54 |
| C2 | 9 | 65.7 | 13,859 | $8.32 | $0.05 | $0.33 |
| B2 | 6 | 54.6 | 11,653 | $6.99 | $0.04 | $0.32 |
| A2 | 7 | 61.8 | 9,583 | $5.75 | $2.09 | $0.41 |

Peak counts running Macs across both providers. Mac minutes sum their occupied time. Credits and CircleCI cover compute on CircleCI alone. Actions and data use the allowances below. Comparing the credits for the timed runs to the rates applied to each worker’s occupied time gave a largest difference of $0.04 per run, rounded up.

**What would it take to get to $3?** The cheapest pair of unit and snapshot jobs already cost $3.97. Running those same minutes one after another would still buy the same amount of compute.

- **CircleCI compute.** Match every workflow and job by ID on its trial branch in Insights. Sum jobs once each, including failed and canceled attempts. Sum first through last step time on each worker separately to check the bill. Use [400 credits per minute for a large M4 Pro, 200 for medium and 5 or 10 for Linux](https://circleci.com/pricing/price-list/). Convert at [$15 per 25,000 credits](https://circleci.com/pricing/).
- **GitHub runners.** We can see job durations. We cannot establish the actual rate or allowance for `xcode-27`. For planning, apply the highest [listed Mac rate](https://docs.github.com/en/billing/reference/actions-runner-pricing) of $0.102 per minute, $0.006 for Ubuntu and round each job up after allowing one more second for timestamp precision.
- **Storage and transfer.** Use uploaded sizes with rounding, [14 credits per GB-day](https://circleci.com/pricing/price-list/) and [15 days for caches and workspaces, 30 for artifacts](https://circleci.com/docs/guides/optimize/persist-data/). Allow a month of [Actions caches](https://docs.github.com/en/billing/concepts/product-billing/github-actions) at $0.07/GB and two full 1.16 GB [LFS transfers](https://blog.github.com/changelog/2024-06-03-new-enterprise-accounts-have-metered-billing-for-git-lfs/) at $0.0875/GiB per run. Actual charges depend on included usage and retention.

**Why reconcile manually?** The [weekly PR report](07a-ci-migration.md#would-the-weekly-report-notice-a-lost-job) looks for known workflow names and `iOS CI` success. These branch-only trials have neither a PR event nor that name. Its equivalent clock starts at pipeline creation and stops at simultaneous CircleCI success. That misses the initial dispatch and any later GitHub finish. A renamed workflow still needs a reporting change before adoption.

**Did the numbers agree?** We matched 54 CircleCI job IDs to 12 workflow totals and checked all 26 Actions jobs across six runs. We fed the provider records into the [weekly report code](../../Tools/Reports/ci_cost_circleci.py) with synthetic PR associations. It counted zero trial workflows. Mapping only the names to `iOS CI` recovered all six CircleCI clocks and 73,383 credits. Omitting or duplicating a price failed. The [Actions reader](../../Tools/Reports/ci_cost_actions.py) recovered all six durations.
