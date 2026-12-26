# 02 — Download the references assigned to each snapshot worker

Status: complete. No dependencies. This covers [R-02 and R-03](README.md#stories-requirements-and-exclusions).

## Summary

Each CircleCI snapshot worker downloaded hundreds of reference images it would never use.

1. **Fetch and verify only the images for the assigned suites.**
2. **Include new suites automatically.** The worker that picks up an unassigned suite also gets its references.

## What a worker downloads

A CircleCI worker checks out small Git LFS pointers in place of the approved PNGs. Before tests run, it needs to replace those pointers with the images its suites will read. This step is called hydration in the job log.

In November all four active Macs downloaded all 877 images. Worker 2 used only 207. We already had a list telling that worker exactly which suites to run. Using the same list for downloads meant a new suite could bring its own references even before anyone assigned it a permanent worker.

## How a worker finds its images

The [CircleCI job](../../.circleci/continue.yml) writes one assignment file. The last worker takes any new suites missing from the checked-in plan and exits early if there are none. The diagram shows how an active worker uses the file, omitting build setup.

```mermaid
flowchart TD
    A[Assigned suites] --> B[Find tracked PNGs beside the test sources]
    B --> C[Fetch images and check assigned files]
    C --> D[Run the assigned tests]
    A --> D
    D --> E[Check JUnit results against the assignment]
    A --> E
```

The [shard command](../../Tools/snapshot_shards.py) looks up the source by test bundle and suite name. This matters when two bundles both have a file called `NewTests.swift`. In the [regression fixture](../../Tools/Tests/test_snapshot_shard_hydration.py), one such file lives under a nested directory in the bundle's second source root. Its references live under `__Snapshots__/NewTests/` beside that file. The other bundle's references can stay as pointers.

This follows the [Swift reference resolver](../../Shared/SnapshotKitTesting/Sources/SnapshotReferenceURL.swift). Selecting the whole suite directory picks up theme groups and special traits without duplicating Swift's filename rules in Python.

### When to skip, widen or stop a download

- **No images.** A probe can run without any references. If the assignment selects no tracked PNGs, the command skips the pull. An empty include filter could download everything.
- **Punctuation.** A comma in an image filename is harmless because the filter names the directory. A comma in the suite directory would split the Git LFS pattern list. For directories outside the supported character set, the command logs the exception and fetches all snapshot PNGs.
- **Missing data.** An unknown suite or failed pull stops the worker. Even a successful pull can leave a locally modified pointer in place. The command opens every selected file and fails if it is missing or still has the pointer header. This check also runs after a wider pull. Unassigned pointers are fine. After correcting the failure, the worker can retry the same assignment.

The offline test used real Git LFS with an empty local object store. It checked assigned file contents, untouched pointers and the two objects actually downloaded. It also exercised the fallback, empty selections, unknown suites, an unavailable remote and a pointer left behind after a successful pull. The shard, hydration and CI tool checks passed all 52 tests. Ruff lint and formatting, `./snapshot-shards check` and `git diff --check` passed.

## How much data did the workers need?

Replaying the [historical assignments](https://github.com/kyleve/Stuff/blob/62984d360f0add06930166aa44df2f72e63c0e2f/.circleci/snapshot-shards.json) against the committed pointers accounted for all 877 paths exactly once. The intake worker was empty. We counted each object ID only once per worker because two files can share the same image.

| Worker | Assigned paths | File sizes including duplicates | Distinct object bytes |
| --- | ---: | ---: | ---: |
| 0 | 212 | 257.2 MiB | 269,655,519 |
| 1 | 233 | 233.0 MiB | 244,353,866 |
| 2 | 207 | 127.8 MiB | 134,040,122 |
| 3 | 225 | 194.5 MiB | 199,455,443 |
| Total | 877 | 812.5 MiB | 847,504,950 |

With empty caches, four full pulls required 3,390,019,800 object bytes. Selecting directories reduced that by **75%**. These are uncompressed object sizes. The actual time saved depends on the network and cache state.

## CI verification

[Control job 2560](https://app.circleci.com/workflow/2da703c7-3b59-44e8-a524-33c58bcb3a97/job/34891a08-e4c1-42e2-8abe-ddfc73340c3c) ran `4f5b9d520`. [Candidate job 2562](https://app.circleci.com/workflow/df6d565c-6c0f-450f-a067-ce45ea4fd1f5/job/e2998bf0-229f-4fe0-bb99-367433cb4bab) ran `62984d360`, including the [faster review report](01-review-diagnostics.md). Each used four isolated active Macs and an empty intake worker. The two jobs overlapped for 63.210 seconds.

| Hydration step | All references | Assigned references |
| --- | ---: | ---: |
| Worker 0 | 21.212 s | 7.763 s |
| Worker 1 | 20.842 s | 6.695 s |
| Worker 2 | 26.401 s | 6.202 s |
| Worker 3 | 28.529 s | 5.817 s |
| Sum across workers | 96.984 s | 26.477 s |

All four candidate workers logged the expected path counts. Both jobs passed 935 captures, 78 test functions and 71 suites. JUnit results and traces agreed on test identities, capture policies, pixels and tiles. The candidate completed 1,818 waits without retries. In the control, worker 2 recovered from an extra Device Layout Lab timeout.

The workers run in parallel. The slowest hydration step fell from **28.529 s to 7.763 s**. The longest test phase fell from 381.213 s to 371.329 s. The whole job fell from 556.963 s to 484.078 s (72.885 s, 13.09%).

There was another large difference. Worker 2 spent 46.015 s checking out source in the control and just 3.105 s in the candidate. Worker 0 finished last in the candidate. With one pair, the individual download times give the clearest evidence for the effect of selecting directories.

## Outcome

[PR 530](https://github.com/kyleve/Stuff/pull/530) recorded the trial. [PR 535](https://github.com/kyleve/Stuff/pull/535) merged the command, CI step and tests from `82b775cf7`. [Independent review](README.md#horizon-and-review) verified the allocation, timings and fallback. This step is complete.

[PR 542](https://github.com/kyleve/Stuff/pull/542) later reduced the plan to three regular workers plus intake. [PR 631](https://github.com/kyleve/Stuff/pull/631) moved eight intake suites into the regular assignments. At `e7f6b738b`, the same command follows the [current assignments](../../.circleci/snapshot-shards.json). Recalculate the object totals for that partition before estimating the benefit of a cache.
