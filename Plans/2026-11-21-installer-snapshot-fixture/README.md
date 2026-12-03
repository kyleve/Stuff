# Cache the installer-site snapshot fixture

An iOS change can leave the installer website untouched. Even then, the shared test builder used to install the site's npm packages and generate the same twelve offline pages for WebKit. On [PR #555](https://app.circleci.com/workflow/4d564cf3-6055-4f7d-8335-8ec870e3c961/job/54de3385-fff7-4e48-af42-f1680c346db8), installation alone took 28.720 seconds.

Those pages travel together in one JSON file, the fixture. Reusing that file lets the simulator make all 24 image comparisons again. A change in WebKit or the snapshot code can still show up even when the HTML stays the same.

[PR #557](https://github.com/kyleve/Stuff/pull/557) shipped the cache. The first miss cost an extra 3.1 seconds. A hit saved **31.6 seconds** across preparation and the snapshot build. The [trial](01-fixture-cache.md#circleci-trial) explains why total CI spending actually rose on those two PR builds.

## Where reuse belongs

The shared builder prepares the fixture once. A receipt records which inputs produced it, its length and a digest of its bytes. After a restore, the builder checks all three before handing the file to Xcode. The diagram follows the iOS test builder as shipped. It omits local builds and the transfer of compiled products to the snapshot workers.

```mermaid
flowchart TD
    Key[Hash the inputs and restore the matching entry] --> Check{Do the receipt and file match?}
    Check -->|No or missing| Render[Install packages and render the pages with Astro]
    Render --> Save[Write the JSON and receipt for reuse]
    Check -->|Yes| Copy[Copy the JSON into ToolsSnapshotTests]
    Save --> Copy
    Copy --> Capture[Run all installer comparisons in WebKit]
```

**Q-01. Can the test builder opt in on its own?** Closed. We checked all three jobs that shared the setup command. Each could choose its own settings during project generation. Only the iOS test builder sets `TUIST_PREBUILT_INSTALLER_SITE_FIXTURE` to select the copy phase in [Project.swift](../../Project.swift). Local projects still generate fresh pages, which matters when a developer edits the site between builds.

**Q-02. Is a hit worth the transfer and the cost of a miss?** Closed. The ordinary warm build saved about 210 large-Mac credits and the miss cost about 21. Of the 89 final PR revisions that incurred native CI costs in the replay, 58 left the source inputs unchanged. That made reuse worth keeping even though expiry and runner changes can reduce the hit rate.

## What the trial had to prove

**US-01.** A CI maintainer wants to avoid repeated site builds while keeping every installer image comparison trustworthy. [Step 01](01-fixture-cache.md) covered the whole trial.

| ID | Decision or acceptance condition |
| --- | --- |
| R-01 | A miss runs the production renderer. A verified hit skips both dependency installation and rendering. |
| R-02 | Changes to the generator, renderer, packages, tools or registered artwork invalidate reuse. Missing or damaged output rebuilds. |
| R-03 | Compare fixture bytes and all 24 captures. Measure a real miss and hit, including transfer. |
| X-01 | Limit reuse to the shared iOS test builder. Preserve local development, publication, shard assignments and merge validation. |

## What changed after the trial

[PR #558](../2026-11-21-snapshot-inventory/README.md) moved the snapshot inventory check to the unit worker. [PR #559](https://github.com/kyleve/Stuff/pull/559) let the [installer suite](../../Tools/SnapshotTests/InstallerSiteSnapshotTests.swift) reuse one offline web view across its batch. It still loads each variant and compares the same 24 images. Neither change contributed to the measured saving above.

An edit to Where's dark icon illustrates a separate limit. The builder hashes the registered PNG, so the edit invalidates the fixture. The local test selector can still overlook the installer suite when only that PNG changes. [STU-345](https://linear.app/kve/issue/STU-345) tracks that [selection gap](../2026-11-21-affected-test-selection/01-selection.md#the-installer-artwork-exception).

## Planning checkpoint

The owner selected this trial on November 21, 2026 after the [100-PR cost replay](https://github.com/kyleve/Stuff/pull/556). That study closed without merging, but its [report](https://github.com/kyleve/Stuff/blob/92f9817df8fe66ce602e98e5a82b72bb03fd6f65/Plans/2026-11-21-ci-selection-cost/RESULTS.md) remains available.

Work for [STU-346](https://linear.app/kve/issue/STU-346) started from `327b3f58e` on `perf/cache-installer-snapshot-fixture` and merged as `f17188c51`. Independent review caught a cache miss between identical checkouts and verified the correction and recovery tests.

The December 2 review checked the [completed trial](01-fixture-cache.md) against main at `e7f6b738b`. The cache is still in use. No implementation remains in this series.
