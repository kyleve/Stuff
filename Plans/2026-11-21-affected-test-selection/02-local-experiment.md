# 02 — Would recent feature changes run fewer bundles?

Status: complete. [#555](https://github.com/kyleve/Stuff/pull/555) includes the results. This experiment depended on [01 — Local selection](01-selection.md) and answered [US-02, R-04 and Q-02](README.md) within the same exclusions.

## Summary

Developers needed to know whether selecting affected tests would actually narrow typical local runs.

1. **Compare selection across six merged PRs.** Four selected fewer bundles and two kept the full suite.
2. **Separate coverage from speed.** Bundle counts alone cannot predict elapsed time or CI savings.

## What the size of a diff hides

A two-file persistence fix and a 149-path UI change both selected five bundles. An 11-path tooling change kept the entire suite because the runner could not establish which tests depended on it. The reach of a dependency mattered more than the length of the diff.

## Why these six PRs?

The November 21, 2026 review called for four to six examples across different parts of the repository. Many of the 55 most recent merges returned by `gh pr list` optimized the tests themselves. We included focused app fixes to see what would happen during ordinary feature work. The sample was deliberately varied, so four narrower runs out of six cannot predict the fraction of all PRs that would benefit.

| PR | Why include it? | Selected | Skipped |
| --- | --- | ---: | ---: |
| #506 | Shared screen roots changed many UI files and snapshots. | 5 | 23 |
| #496 | Device Layout Lab touched both shared rendering code and WhereUI. | 13 | 15 |
| #494 | Flyover pan and zoom had downstream UI consumers. | 6 | 22 |
| #537 | A remote-history counter fix touched only two WhereCore paths. | 5 | 23 |
| #495 | Data compatibility spanned app, extension, rules and specification files. | 28 | 0 |
| #503 | The Astro prototype command tested what happens with unfamiliar tooling. | 28 | 0 |

A full selection was a useful result. We needed to know when one unfamiliar file would make it unsafe to skip even an apparently unrelated test. No minimum reduction or timing improvement was required.

## What stayed fixed

Checking out each historical app would change both the selector and its dependencies. Instead we held the checkout fixed at `d3955cb26` and varied only the paths presented to the selector. Each comparison used the complete landed diff from the first parent, including documentation, configuration and both sides of moves.

The [replay instructions](RESULTS.md#method) explain how to reproduce that distinction. In particular, `--head` excludes local paths from the comparison, but edits to the checkout's manifests can still change the graph.

## Execution record and outcome

The initial trial used the working implementation. After step 01 was published, all six comparisons ran again on November 21 against the pinned revision. Each recorded parent was also the merge base. In every report the selected and skipped lists covered all 28 iOS bundles exactly once, and the four independent checks remained enabled. An independent reviewer reproduced the selections.

The [saved data](selections.json) and [report](RESULTS.md) contain the commit pairs, bundle lists and reasons for the two full selections. The experiment stopped at previewing those six selections. The [command regression and simulator smoke run](01-selection.md#execution-record) checked the runner separately.

That completed the local comparison. CI selection was outside this series under X-01. The [later cost study](RESULTS.md#decision) considered how much work the CI workers could actually avoid.
