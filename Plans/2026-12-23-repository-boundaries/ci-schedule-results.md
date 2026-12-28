# Can fewer snapshot Macs pay for a second schedule?

**Use one schedule.** [07.4](07.4-ci-modes.md#outcome) recommends the direct Mac move (B) for full validation. We call B **Fast**. **Eco** would give the same snapshot cases to two Macs instead of three. It saves **24–26 cents** on a roughly $7 run. Even with a perfect split and immediate starts for the two snapshot workers it takes **two to two and a half minutes longer**. A second schedule would also need a way to select it and preserve it through retries.

Only [the controls](#how-close-was-the-replay) ran on hosted Macs. These are local estimates from two rounds on one proposed merge, measured from dispatch to the last required result. They omit the time from push to dispatch. [07](07-circleci-macos.md#refinement-trigger-and-resume-point) still owns the layout decision.

## What would we actually save?

| Active snapshot Macs | First run | Repeat | Compute saved per run | More paid medium Mac minutes to remove for $1 |
| --- | --- | --- | --- | --- |
| Three · measured B | 14:18 · $6.91 | 14:40 · $6.99 | — | 8.33 |
| Two · estimated | 16:24 · $6.67 | 17:07 · $6.73 | $0.24 / $0.26 | 6.31 / 6.18 |
| One · estimated | 25:18 · $6.42 | 26:54 · $6.48 | $0.49 / $0.52 | 4.28 / 4.03 |

**Could Eco replace Fast?** Even if we remove all setup, round one still has 1,067 seconds of cases. With two Macs that takes at least 533.5 seconds. B left only 529 seconds after the build and before verification started. In round two we need 587.5 and have 570. At these case speeds even a perfect split misses both waits. The table restores [the other work](ci-schedule-inputs.md#what-if-we-cut-the-snapshot-worker-count-again), about two minutes per active Mac. All other checks finish earlier.

**Could Eco work just for background runs?** To save [$1 in 20 minutes](README.md#q-85) requires removing 500 paid medium Mac seconds. Eliminating every snapshot second outside the cases, even the separate intake for new suites, saves only $0.78 and $0.83. One active Mac misses the time limit even with an instant build at the estimated setup cost.

**What could change the result?** Even 24 cents would be worth considering for everyone if two workers could match B alone and under load. To match the recorded waits, subtract each worker’s overhead from the 529 and 570 seconds available above, then double the remainder. That leaves about 815 and 882 seconds of cases with immediate snapshot starts. If cases speed up, measure B again too. It could also finish sooner.

**Could a cheaper builder make up the $1?** A medium Mac at unchanged speed alongside two active workers saves $0.77 and $0.73 combined. To reach $1, [the smaller Mac](ci-schedule-inputs.md#what-if-we-cut-the-snapshot-worker-count-again) would have to build in about 145 and 97 occupied seconds or less instead of 262 and 234. Matching B’s wait would require about 136 and 87 seconds. No trial measured that speedup or the extra contention for a medium Mac. A cheaper build could help every run.

## Does Eco free a Mac for the waiting PR?

A PR arrives 4:06 after main. The first build holds the only large Mac for 301.8 seconds including launch. The PR queues for 55.8 seconds. Eco requests one fewer medium Mac when the build reports at 302.1 seconds. By then the PR already has its large Mac.

![Illustrative replay of main and a PR. With one large Mac the PR waits 56 seconds for its builder and finishes in 15:14 on Fast, even when main uses Eco. Using Eco for both takes 17:24 on the PR. With three large Macs Fast takes 14:18.](illustrations/ci-build-queue.svg)

This example uses round one, 15 medium Macs, a slot held during launch and the quickest Eco launch. If launch happens before taking a slot, the queue falls to 15.7 seconds and the Fast PR finishes in 14:34. Giving main Eco still leaves that wait unchanged. Neither example establishes how CircleCI allocates Macs.

### What if agents opt in?

We compared **the same waiting PR** under four policies, holding arrivals, order, capacity and launch assumptions fixed. A negative change means a shorter wait. Each row covers 17,280 comparisons, including ties where no run requests Eco.

| Policy | Wait vs all Fast | Wait vs all Eco | Group saving vs all Fast |
| --- | ---: | ---: | ---: |
| Fast for everyone | — | −210.3 to −8.5 s | — |
| Eco for everyone | +8.5 to +210.3 s | — | $0.24–$1.21 |
| Eco on main only | 0 s | −210.3 to −8.5 s | $0–$0.26 |
| Eco on main and willing agents | −99.2 to +9.4 s | −236.5 to −8.5 s | $0–$0.95 |

Group savings compare each of the 10,080 matching sets of requests, including [cancellations and retries](#what-happens-to-the-bill-when-a-run-stops). A group without an eligible run costs the same. Every group that changed saved at least $0.24 in the model.

**Only three simultaneous PRs changed a waiting PR’s finish when agents opted in.** The effect went both ways with three large and 14 medium Macs in round one.

- **99.2 seconds faster.** Two agents got priority. With slots reserved through launch, 9.2 seconds of Eco launch delay and intake ahead of snapshots and units, the waiting unit job queued for 32.7 seconds instead of 131.9. The PR finished in 14:51 instead of 16:30.
- **9.4 seconds slower.** Two waiting PRs got priority. With launch before allocation and units ahead of snapshots and intake, both Eco workers were ready after just 4.1 seconds. They took two slots at second 312.2. One waiting PR’s longest snapshot worker started at 334.8 instead of 312.2. Snapshots overtook units and the PR finished in 14:28 instead of 14:18.

With 15 or 18 medium Macs the best improvements were 38.2 and 25.1 seconds. With one large Mac the builders spaced out the test jobs enough to erase the difference. None changes the saving per successful run.

We allowed [two seconds per finish](07.4-ci-modes.md#acceptance-and-verification). Compared with Fast for everyone, the agent policy gave exactly the same finish 16,646 times. Another 134 differences of up to four seconds either way were inconclusive. For example, an estimated gain of 1.3 seconds could instead be a delay. Paired launch and finish times would settle such cases. The remaining 464 improvements and 36 delays, including both examples above, exceed that allowance. The mix of examples does not tell us how often either outcome will happen.

## What happens to the bill when a run stops?

**Cancellation.** The largest apparent saving was $1.21 on a group costing $19.00. In round two with three large and 18 medium Macs, slots held during launch and slow Eco launches, the canceled agent cost $5.01 on Fast and $4.32 on Eco. The remaining $0.52 came from **two** completed runs. Both went from 14:40 to 18:10. The canceled PR never went green.

**Retry.** Take the illustrated capacity and launches, start both PRs together and give the waiting PR priority. Fail the agent’s last snapshot worker at its usual finish. Complete started work, omit verification and immediately retry the entire CircleCI workflow with a new build. Keep the original successful GitHub checks. The waiting PR takes 14:18 either way.

| Assignment | Agent’s failed attempt | Retry | Agent green from first request | Group compute |
| --- | ---: | ---: | ---: | ---: |
| Both Fast | 18:53 | 14:18 | 33:11 | $20.73 |
| Only the agent uses Eco | 21:03 | 16:29 | 37:32 | $20.24 |

### Would the report catch a missing failure?

The failed Fast attempt costs 11,516 credits. The successful retry costs 11,518 including two for verification. Drop or rename **only the failure** in a synthetic PR and the [weekly collector](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L176-L257) reports the same green finish with just 11,518 of 23,034 credits. Renaming both can erase the PR. The report measures pipeline creation to simultaneous CircleCI success. It cannot establish contributor wait.

We supplied recorded and synthetic API responses to the collector locally. The four controls under their two original workflow names returned no PR rows. Mapping them to `iOS CI` recovered 51,321 credits. We checked 32 cancellation and retry examples, including 16 retries also tested across separate pipelines. The collector rejected a duplicate attempt, missing price and duplicate price. An independent comparison with expected workflow IDs, outcomes and credits caught all ten changes, including deleting both records for one attempt, substituting an ID, changing credits or marking the failure successful. [07a](07a-ci-migration.md#would-the-weekly-report-notice-a-lost-job) should keep that independent comparison through any rename.

## How close was the replay?

We matched [the four workflow records](ci-layout-results.md#which-source-actually-ran), all 36 CircleCI jobs and 12 GitHub jobs to [the inputs](ci-schedule-inputs.md#what-does-a-replay-need). C used three additional test Macs. It cost more than B in both rounds.

| Control | Dispatch to green, recorded → replay (s) | Mac minutes, recorded → replay | Credits | Compute from bill → from seconds |
| --- | ---: | ---: | ---: | ---: |
| B1 | 858 → 858.3 | 53.4 → 53.43 | 11,518 | $6.91 → $6.94 |
| B2 | 880 → 880.0 | 54.6 → 54.56 | 11,653 | $6.99 → $7.02 |
| C1 | 790 → 790.3 | 67.5 → 67.50 | 14,291 | $8.57 → $8.61 |
| C2 | 784 → 784.2 | 65.7 → 65.68 | 13,859 | $8.32 → $8.35 |

Use each workflow’s reported credits once. Adjust only changed paid seconds and subtract any verifier that never ran. For a cancellation charge only work through the cutoff. The largest difference between rates and credits was under four cents before rounding. The overall decision holds with four cents per run and two seconds per finish.

[GitHub and data estimates](ci-layout-results.md#how-did-we-check-cost) stay separate. Actions adds about $0.04 per original request ($0.05 for C2). Storage and transfer allowances were $0.53, $0.32, $0.54 and $0.33 in table order. Actual data charges for Eco, cancellation and retries are unknown.

### How did we vary the workload?

- Use [the ten arrival groups](07.4-ci-modes.md#what-happens-when-runs-overlap) including the retry. Count every ordering of simultaneous requests, 28 orders in total. For the two staggered pairs reserve a medium Mac for an outside archive from 47 to 313 seconds after main starts. Exclude that release from validation totals. In the cancellation example start the waiting PR, agent and main at 0, 27 and 104 seconds. Stop the agent at second 604 and release its slots.
- Use the earliest free Mac of the right size in order of readiness. Break ties by run order, then use builder, website, tools, Mac lint, Bumper and host order for independent jobs. Try all six orders of units, snapshots and intake, with worker indices ascending. Release slots at the last step, add 0.3 seconds to report each Mac job, start tests after their build reports and verify after both native results. Run GitHub checks in parallel.
- Try one or three large Macs with 14, 15 or 18 medium Macs. Keep observed launch delays, either reserving a slot through launch or queuing after it. In each case give both Eco workers the fastest or slowest observed active launch that round (4.1 or 9.2 seconds, then 8.7 or 63.3). Also try immediate starts for **all** jobs. Only occupied time costs money.
- Cross both rounds, 28 orders, six capacities, six priorities and five launch assumptions. That gives 10,080 matched cases per policy. Repeating with unrounded worker times and separately reversing snapshot index order preserved the conclusions. These are possible schedules, with no probability attached.

<details>
<summary>Elapsed times, extra wait, peak Macs, paid minutes and cost for each group</summary>

F means Fast and E means Eco, in arrival order. For simultaneous PRs list waiting PRs before agents. FF therefore covers both two waiting PRs and a waiting PR with an agent using Fast. A repeated range (×2 or ×3) applies to each of those runs. Ranges combine different examples, so their endpoints need not occur together.

Times are minutes and seconds from each request. Extra time compares with a single successful run on the same schedule under the same assumptions. It includes the failure and rebuild for a retry. Peak counts simultaneously working validation Macs. Minutes and CircleCI compute cover the whole group. Immediate launches here can also shorten the builder’s wait, unlike the first table.

| Group | Assignment | Elapsed by arrival | Extra over running alone | Peak | Mac min | Compute |
| --- | --- | --- | --- | ---: | ---: | ---: |
| One | F | 13:36–14:40 | 0:00 | 6–7 | 53.4–54.6 | $6.91–$6.99 |
| One | E | 15:44–18:10 | 0:00 | 6 | 51.4–52.4 | $6.67–$6.73 |
| Two | FF | 13:36–19:20 ×2 | 0:00–5:02 ×2 | 11–14 | 106.9–109.1 | $13.82–$13.98 |
| Two | EE | 15:44–22:47 ×2 | 0:00–5:02 ×2 | 11–12 | 102.8–104.8 | $13.34–$13.47 |
| Two | FE | 13:36–19:20, 15:44–22:47 | 0:00–5:02 ×2 | 11–13 | 104.8–107.0 | $13.58–$13.73 |
| Three | FFF | 13:36–24:22 ×3 | 0:00–10:04 ×3 | 15–18 | 160.3–163.7 | $20.73–$20.98 |
| Three | EEE | 15:44–27:24 ×3 | 0:00–10:04 ×3 | 15–18 | 154.2–157.2 | $20.00–$20.20 |
| Three | FFE | 13:36–24:22 ×2, 15:44–27:24 | 0:00–10:04 ×3 | 15–18 | 158.3–161.5 | $20.49–$20.72 |
| Three | FEE | 13:36–24:22, 15:44–27:24 ×2 | 0:00–10:04 ×3 | 15–18 | 156.2–159.4 | $20.25–$20.46 |
| Main first | FF | 13:36–14:40, 13:36–15:14 | 0:00, 0:00–0:56 | 11–13 | 106.9–109.1 | $13.82–$13.98 |
| Main first | EE | 15:44–18:10, 15:44–18:41 | 0:00, 0:00–0:56 | 10–12 | 102.8–104.8 | $13.34–$13.47 |
| Main first | EF | 15:44–18:10, 13:36–15:14 | 0:00, 0:00–0:56 | 10–12 | 104.8–107.0 | $13.58–$13.73 |
| PR first | FF | 13:36–14:40, 13:36–15:14 | 0:00, 0:00–0:56 | 11–13 | 106.9–109.1 | $13.82–$13.98 |
| PR first | EE | 15:44–18:10, 15:44–18:41 | 0:00, 0:00–0:56 | 10–12 | 102.8–104.8 | $13.34–$13.47 |
| PR first | FE | 13:36–14:40, 15:44–18:41 | 0:00, 0:00–0:56 | 11–13 | 104.8–107.0 | $13.58–$13.73 |
| Cancel | FFF | 13:36–14:40, 9:37 stop, 13:36–22:38 | 0:00, —, 0:00–8:20 | 13–17 | 127.1–151.3 | $16.78–$19.51 |
| Cancel | EEE | 15:44–18:10, 9:37 stop, 15:44–25:40 | 0:00, —, 0:00–8:20 | 13–17 | 123.1–141.3 | $16.29–$18.31 |
| Cancel | FFE | 13:36–14:40, 9:37 stop, 15:44–25:40 | 0:00, —, 0:00–8:20 | 13–17 | 125.1–149.2 | $16.54–$19.26 |
| Cancel | FEE | 13:36–14:40, 9:37 stop, 15:44–25:40 | 0:00, —, 0:00–8:20 | 13–17 | 125.1–143.4 | $16.54–$18.57 |
| Retry | FF | 13:36–19:20, 26:45–33:24 | 0:00–5:02, 13:06–18:53 | 11–14 | 160.3–163.7 | $20.73–$20.97 |
| Retry | EE | 15:44–22:47, 31:02–40:24 | 0:00–5:02, 15:17–22:14 | 11–12 | 154.2–157.2 | $20.00–$20.20 |
| Retry | FE | 13:36–19:20, 31:02–40:24 | 0:00–5:02, 15:17–22:14 | 11–13 | 156.2–159.4 | $20.24–$20.46 |

</details>
