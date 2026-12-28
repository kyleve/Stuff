# How much of the CI bill can scheduling change?

These are planning inputs for [07.4](07.4-ci-modes.md). These two candidates from [07.3](ci-layout-results.md#which-source-actually-ran) ran on the same proposed merge. B used one unit Mac and three active snapshot Macs. C used two and five. Both kept a separate intake Mac for new suites. Each row includes one shared iOS build and all other validation.

## What did the two rounds cost?

Suppose two bottom PRs arrive. Someone is waiting on the first PR. An agent is working on the other. Use the [actual CircleCI credits](ci-layout-results.md#how-did-we-check-cost) for each completed run once. Assume no retries, cancellations or change in work when the runs overlap.

| Two PRs on the same workload | First round | Repeat |
| --- | ---: | ---: |
| Both get B | $13.82 | $13.98 |
| Waiting PR gets C, agent gets B | $15.49 | $15.31 |
| Both get C | $17.15 | $16.63 |

The middle row saves $1.66 and $1.32 compared with two C runs. It adds exactly that much compared with two B runs. Round only after adding or subtracting credits. This example prices **two completions**. [Which PR waits for a machine](07.4-ci-modes.md#what-happens-when-runs-overlap) needs a separate comparison.

**How much came from the split?** Compare just [units and snapshots](ci-layout-results.md#how-much-did-three-more-macs-buy) at the recorded prices. They used 6,610 credits on B1 and 9,009 on C1, then 7,140 on B2 and 9,362 on C2. Keeping everything else fixed gives premiums of $1.44 and $1.33. The whole-run differences above include variation elsewhere. Neither comparison saves money against B.

## What if we cut the snapshot worker count again?

[The figure](07.4-ci-modes.md#would-fewer-machines-suffice) uses the [two measured pairs](ci-layout-results.md#what-changed-the-wait) for the blue bars. Orange estimates changing just B’s active snapshot Macs. Every snapshot still runs. For illustration, let all active workers start immediately, divide case time perfectly and repeat the average amount of other work per active worker. Keep the intake worker and all other jobs unchanged.

The green lines show [the background target](README.md#q-85). Allow 20 minutes from dispatch. Subtract $1 from each round’s direct-move price before rounding for display. At $0.0006 per credit, 11,518 and 11,653 credits give limits of $5.9108 and $5.9918. A layout intended for everyone still has to match B’s wait on a blocking PR.

| Input in seconds | B1 | B2 |
| --- | ---: | ---: |
| Dispatch to build finish | 302 | 277 |
| Three active snapshot Macs combined | 1,431.856 | 1,562.587 |
| Snapshot cases combined | 1,067 | 1,175 |
| Other work per active Mac | 121.62 | 129.20 |
| Both native groups done to verification | 27 | 33 |

Subtract the [case seconds](ci-layout-results.md#how-much-did-three-more-macs-buy) from the active Macs’ total time. Divide the remainder by three. This includes checkout, fetching products, starting the simulator and work inside the test command. Some of that work could follow the tests to another Mac.

For example, two workers in round one would need about 534 seconds of cases each plus 122 seconds of other work. Including the build and verification gives `302 + 1067 / 2 + 121.62 + 27 ≈ 984` seconds. Check that the units, intake, sites, tools and other checks would all finish earlier. At [$0.12 per medium Mac minute](https://circleci.com/pricing/price-list/) one fewer start saves about $0.24. Subtract that from the unrounded cost of B1. A single active worker removes two starts.

Even removing **all** snapshot time outside the cases, including intake, would save only $0.78 and $0.83 at these case speeds. Subtract case seconds at $0.002 each from the snapshot job’s 4,858 and 5,304 credits at [$15 per 25,000 credits](https://circleci.com/pricing/). This is a limit under those assumptions. Real intake still owes a report, and [case speeds varied](ci-layout-results.md#how-much-did-three-more-macs-buy).

A smaller builder is another possible source of savings. The large Mac costs twice as much per minute. At unchanged speed, switching just that job to medium would save $0.52 and $0.47. Taking twice as long erases the saving. A medium builder would also contend with the test Macs. No run measured that substitution.

**Could both changes add up?** At the same builder speed, eliminating one active snapshot start and halving the price of the builder together would save $0.77 and $0.73. Eliminating two would save $1.01 and $0.98, with the wait already over 25 minutes. Those figures describe a favorable example. They give Eco credit for a cheaper build that might work for every PR.

To check the $1 target, take the occupied large builder seconds `L` and the desired additional saving `D` in dollars after reducing the worker count. A medium builder can occupy at most `2 × L − D / 0.002` seconds to save that much. Check the remaining time before the wait limit separately. If the result requires the smaller Mac to build faster, call out the missing evidence.

## What does a replay need?

These are **delay / occupied seconds**, rounded to tenths, in worker index order. For instance, B2 snapshot worker 0 first ran 63.3 seconds after the builder finished and occupied its Mac for 506.4 seconds. Bill only the latter. Use the [same workflow links and configuration revisions](ci-layout-results.md#which-source-actually-ran) to inspect the source records.

| Job or worker | B1 | B2 | C1 | C2 |
| --- | ---: | ---: | ---: | ---: |
| Builder | 40.1 / 261.7 | 43.0 / 233.7 | 55.1 / 253.6 | 41.9 / 231.8 |
| Website | 64.4 / 369.6 | 6.4 / 335.5 | 46.2 / 368.8 | 21.7 / 332.7 |
| Tools | 48.9 / 263.3 | 6.3 / 259.1 | 46.6 / 311.0 | 16.1 / 286.9 |
| Mac lint | 65.3 / 60.9 | 59.0 / 81.4 | 46.3 / 52.2 | 17.4 / 42.1 |
| Bumper | 57.6 / 142.3 | 55.8 / 112.7 | 47.1 / 155.2 | 12.0 / 116.5 |
| Host | 65.7 / 119.1 | 58.4 / 104.5 | 46.4 / 199.5 | 5.9 / 115.1 |
| Unit 0 | 1.9 / 527.0 | 5.1 / 551.8 | 12.8 / 320.7 | 2.4 / 351.0 |
| Unit 1 | — | — | 12.8 / 333.9 | 2.3 / 413.9 |
| Snapshot 0 | 9.2 / 482.7 | 63.3 / 506.4 | 12.7 / 443.3 | 60.8 / 422.1 |
| Snapshot 1 | 6.2 / 505.6 | 8.8 / 534.7 | 9.2 / 366.9 | 24.1 / 413.5 |
| Snapshot 2 | 4.1 / 443.6 | 8.7 / 521.5 | 8.7 / 437.1 | 21.3 / 422.2 |
| Snapshot 3 | — | — | 7.6 / 417.2 | 12.7 / 369.1 |
| Snapshot 4 | — | — | 7.2 / 356.1 | 4.9 / 389.0 |
| Intake | 2.5 / 30.2 | 5.9 / 32.3 | 2.5 / 34.6 | 3.4 / 35.1 |

To reproduce, use `circleci workflow get UUID --json` and `circleci job get JOB_UUID --json` for each of the [four workflows](ci-layout-results.md#what-could-change-between-runs). Match IDs and successful outcomes. Within each execution use the first step start through the last step end, including gaps. The builder uses a large M4 Pro. Every other Mac is medium. The launch delay includes all time from readiness to the first step. The original records cannot separate provisioning from waiting for capacity.

- Units and snapshots become ready when the builder job stops. For the first six rows, take the builder job stop time less the published build duration as the dispatch time. That gives the same origin to within a second even after logs expire.
- Allow 0.3 seconds for each Mac job to report after its last worker. Observed gaps were 0.2–0.4 seconds. After both native jobs, allow [27, 33, 25 and 27 seconds](ci-layout-results.md#how-much-did-three-more-macs-buy) respectively for the Linux coverage result. Include the [Actions checks](ci-layout-results.md#what-could-change-between-runs) in parallel. They took 198, 176, 188 and 215 seconds, well before native verification.
- Start from the [reported credits](ci-layout-results.md#how-did-we-check-cost) including the Linux verifier. First-to-last step times at list prices are a cross-check. The earlier reconciliation allowed up to $0.04 per run for differences in the billing clock and rounding. Investigate larger gaps. For changes use the difference in occupied seconds at $0.004 per large Mac second or $0.002 per medium second. Price started Linux work separately. Report Actions, transfers and storage separately from CircleCI compute.
