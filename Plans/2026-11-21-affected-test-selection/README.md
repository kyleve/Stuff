# Local affected-test selection

Changing `TestStore.swift` can change a Where screenshot. Both the ordinary UI tests and the snapshot tests compile that file, but the old `./test` selected only the ordinary tests. Editing the app that hosts most test bundles was worse. The command could select nothing.

[PR #555](https://github.com/kyleve/Stuff/pull/555) taught the local runner to follow a change to multiple consumers. A contributor can now run `./test --dry-run` to see which bundles would run, which would be skipped and why. The preview is also useful for spotting omissions. A later study found [one involving installer artwork](01-selection.md#the-installer-artwork-exception).

## Outcome

The [six-PR experiment](RESULTS.md) found room to narrow four runs by 15–23 of the 28 iOS bundles. Two diffs contained files the selector could not account for, so it kept all 28. We measured which bundles the command would run. Their sizes and build costs vary too much to infer a time saving from those counts.

The change stayed local. The [CircleCI workflow](../../.circleci/continue.yml) still runs the full unit suite and snapshot shards when iOS validation is required. [Documentation shortcuts and reuse of verified PR results on main](../../Tools/AGENTS.md#ci-selection) have their own rules. A local selection cannot satisfy them.

## Design and order

The repository already described most dependencies in its build manifests. The earlier [vendor evaluation](https://linear.app/kve/issue/STU-147) favored trying that information first. Extending the existing model let the runner explain a selection without a new service or coverage collection.

```mermaid
flowchart TD
    Local["Branch diff and local edits"] --> Policy
    Replay["Pinned PR diff for preview"] --> Policy
    Graph["Checkout manifests and known generated inputs"] --> Policy
    Policy["Tools/test_selection.py follows each file to its consumers"] --> Preview["Text or JSON preview"]
    Policy -->|Local execution only| Run["Existing ./test runner applies the selection"]
```

Preview and execution share the decision. For a historical preview, only the list of changed paths comes from the old commits. The checkout still supplies the dependencies. To reproduce the experiment we therefore needed to save both revisions of each change and the revision of the selector itself.

## User stories and requirements

**US-01.** A contributor wants to skip unrelated tests locally and see whether the runner understood the change. [01 — Local selection](01-selection.md) delivered R-01 through R-03 with the artwork exception below.

**US-02.** A CI maintainer needs repeatable examples before deciding whether to narrow runs. [02 — Local experiment](02-local-experiment.md) used the published selector to answer R-04 once its interface was stable.

| ID | What we needed | What landed |
| --- | --- | --- |
| R-01 | Find every consumer of shared files, resources, package products, hosts and generated inputs. | The reported misses were fixed. Registered artwork remains a gap under [STU-345](https://linear.app/kve/issue/STU-345). |
| R-02 | Keep both rename paths and local edits. Handle missing history and unfamiliar inputs explicitly. | The runner widens the selection when ownership is uncertain and stops if it cannot read the graph. |
| R-03 | Inspect the decision without starting checks, builds or simulators. | Text and JSON previews use the same policy as execution. |
| R-04 | Replay complete landed diffs and separate bundle counts from timing evidence. | The [report](RESULTS.md) explains the six [saved selections](selections.json). |

## Exclusions

The owner requested local evidence first. **X-01** kept CI skipping and merge validation reuse unchanged. **X-02** kept the existing test grouping and ruled out adding a vendor service or coverage instrumentation.

**X-03** limited claims to execution scope. Building a chosen scheme can still compile tests that will be skipped. **X-04** kept app behavior and snapshot references unchanged.

## Questions and resolutions

Both questions closed on November 21, 2026.

- **Q-01. Should CI skip bundles now?** The owner's request in [STU-343](https://linear.app/kve/issue/STU-343/fix-local-affected-test-selection-and-measure-representative-prs) limited both steps to local work. X-01 records that decision.
- **Q-02. Which changes would exercise different decisions?** Reviewing recent merged PRs yielded four cases involving UI, shared code or persistence and two broader controls. [The sample](02-local-experiment.md#why-these-six-prs) records the choices and their limits.

## Plan review

The November 21 review used base `ddb0a8546`. It checked the order of the two steps, the flags, failure behavior and acceptance criteria. It also corrected the replay method. Local edits had to stay out of the path list, and the report had to identify the checkout that supplied the graph.

Independent review caught four [implementation defects](01-selection.md#what-review-changed) and reproduced the six selections after the fixes. The later [100-PR study](RESULTS.md#decision) exposed the remaining limit of R-01. A file can have a known owner and still feed a second consumer outside the manifests.

## Planning checkpoint

The requested local fix and experiment merged in [#555](https://github.com/kyleve/Stuff/commit/327b3f58e6896ce72a037aef0462187ff78e711b). The tested PR head `506d87bf1` and the merge have the same Git tree. STU-343 closed after merge verification.

The December 2, 2026 review checked both completed steps against main at `e7f6b738b`. No step awaits execution here. [STU-345](https://linear.app/kve/issue/STU-345) owns the outstanding artwork case. Until that changes, include the installer snapshots explicitly when editing registered icons.
