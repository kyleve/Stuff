# 01 — Make the local decision reusable

- Status: complete
- Depends on: None
- Shared context: [Overview](README.md) · [R-01 to R-03](README.md#requirements) · [US-01 and US-02](README.md#user-stories)

## Summary

Adding a model change to a focused test edit could cause the local runner to select every iOS bundle.

1. **Select model checks and affected native tests independently from the same change set.**
2. **Preview the same work the runner will execute without downloading the model checker.** CI adoption comes later.

## A test edit and a specification change

A contributor edits a WhereUI demo test and the LaunchLifecycle TLA+ specification. Today adding that specification makes local selection fall back to every iOS bundle. After this phase, the two files contribute work independently. A new module picks up the same behavior through its ordinary manifest declarations.

| Illustrative change | `./test --dry-run` reports | Plain `./test` executes |
| --- | --- | --- |
| LaunchLifecycle specification alone | LaunchLifecycle, no iOS bundles | Only `./tla-check -- LaunchLifecycle`, without a simulator |
| Also edit DemoModeTests.swift | Same model plus WhereUITests and usual independent checks | Checker once, independent checks and WhereUITests |
| Also edit the shared TestStore.swift | Same work plus WhereUISnapshotTests | Both bundles, independent checks and the checker once |

The model runner downloads about 350 MB on first use. A preview must never start that download.

This step changes local execution and gives CI an interface to compare. Provider routing stays unchanged until [02](02-compare-on-ci.md).

## Context and constraints

Follow the [tools contract](../../Tools/AGENTS.md), [target ownership](../../.agents/references/targets.md), [test guidance](../../.agents/skills/running-tests/SKILL.md) and [model runner](../../tla-check). The [root command](../../test) owns flags, subprocesses and exit status. [test_runner.py](../../Tools/test_runner.py) translates a report into execution requests. [test_selection.py](../../Tools/test_selection.py) owns the graph and [ci_paths.py](../../Tools/ci_paths.py) owns shared path rules. Preserve both script imports and `python3 -m Tools.…` callers.

## Steps

### Preserve the comparison before classifying it

CI and the local runner gather paths differently. The local path list currently loses the information that a Markdown file was made executable. Share the interpretation of Git records, including old and new modes. Keep the event-specific collectors.

- Walk the PR merge base through the pinned head with NUL-delimited raw records and renames disabled. Treat a move as an old path and a new path. Preserve deletions, type changes, unusual names and non-UTF-8 paths. Main's landed range still uses the verified before and after commits.
- Locally include staged, unstaged and untracked paths, preserving the least safe mode seen. Inspect untracked files without following symlinks. Keep `--head` restricted to preview and exclude local edits there. The checkout supplies the graph even in a historical preview.
- Remove only safe documentation before broad source-directory matching. Retain the current exceptions for rendered content, resources and fixtures. Guard any Markdown that is actually a declared build input at its path rule. Test nested guidance against a same-named file inside Resources. Executables, links and uncertain metadata cannot earn a documentation or model shortcut.
- Keep empty CI comparisons, missing history, unsafe inputs, graph-wide changes and unknown consumers on full validation. Locally distinguish a known empty change from unavailable history. Preserve the explicit local error for an unreadable manifest and give the existing `./test --everything` recovery command. CI can attempt the explicit full gate without the preview. If the same unreadable manifest breaks required inventory, imports or artifact validation, fail visibly. Never report that as successful full coverage.

### Collect all owners

Keep [Graph.read and Graph.select](../../Tools/test_selection.py) as the only Swift dependency traversal. Use SwiftPM on macOS and the declarations in [Apps](../../Apps/Project.swift) and [Tests](../../Tests/Project.swift). Retain resources, shared support, host and extension edges, transitive product consumers and existing site generator inputs. Preserve existing independent checks for native changes and the existing product-specific host and web commands. For safe model-only changes, leave out unrelated native and host checks. Report when an independent check covers a path and avoid dropping any native owner of the same path.

Fix the [registered artwork gap](../2026-11-21-affected-test-selection/01-selection.md#the-installer-artwork-exception) tracked in [STU-345](https://linear.app/kve/issue/STU-345). Reuse the [app registration parser](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/InstallerKit/Sources/installer_apps.py) for both icon appearances. Add the installer snapshot owner alongside every existing consumer. Follow the old and new registrations for moves, or widen if the registry changed or cannot be read. Use the compared Git trees for historical inputs and the working copy for local registrations. Test missing, malformed and escaping registrations. Keep this read-only and independent of signing.

Protect every shortcut that can avoid Mac evaluation. During full Mac validation of graph and policy changes, compare declared source and resource roots, including globs and known generated inputs, with the paths eligible for Linux-only routing. Cover potentially new paths as well as existing files. Reject new overlap with a model or web-only root unless its shortcut is disabled or widened in the same change. Add fixtures where a Swift target begins consuming a model file or a web input. The mixed dependency must survive local selection and the guard must reject leaving its CI shortcut in place.

### Run models independently

Today the local exception pairs a model with WhereCore. Replace that exception with a separate set of affected concerns. Use [the manifest layout](../../Where/Specifications/README.md) and share the safe name and file checks from [ci_changes.py](../../Tools/ci_changes.py). Check the event tree for CI, including sparse checkouts. Revalidate before execution against the actual checkout, including untracked models locally. GitHub must repeat this check on its synthetic merge even if the PR head was safe. A preview of an old change reports the model names from that revision even if the checkout does not have them.

- Deduplicate and sort valid concerns. Include them alongside unrelated production, tooling or global changes even when iOS coverage widens. A runner or shared checker change must exercise all discoverable models. Preserve a wider selection if another owner consumes a model input.
- A completely deleted concern cannot run. Explain it and widen coverage while retaining surviving affected models. A partial model missing its manifest or an unsafe path inside a concern must produce a visible failure without following links. Exercise malformed manifests, unsafe unchanged sibling files and cross-concern moves. On an unknown range run the full safe inventory or fail visibly if the inventory cannot be trusted.
- For default affected execution, invoke `./tla-check -- "${specs[@]}"` only with a nonempty validated argument array. Do this before any no-iOS early return. Propagate failure and interruption. Keep dry runs, explicit bundles, filters, architecture-only invocations, build producers and artifact consumers free of automatic model execution. Preserve the existing explicit suite scopes. Show first-use download expectations in help and [Tools/README.md](../../Tools/README.md).
- Avoid using `--skip-host-tests` as proof that models ran. CI assigns ownership explicitly in 02. Keep text, JSON and execution output in agreement about which checks this invocation owns.

### Expose a stable decision

Extend the existing JSON report additively where compatible. Retain comparison identities, mode, fallback reason, ignored and unowned paths, all bundle inventories, selected and skipped names, host tests, independent checks and reasons. Add a sorted `tla_specs` list and model reasons. Document the format version and reject unsupported versions in CI. Derive selected unit and snapshot names by intersecting `selected` with each inventory. An inventory by itself is never the selection.

Use one report for the human preview, JSON and execution arguments. Keep local names and reasons separate from provider job names. Keep raw paths out of shell code and provider output variables. Preserve diagnostics on stderr and machine output on stdout. Cover the changed behavior in the runner help, tooling documentation and [testing guidance](../../.agents/skills/running-tests/SKILL.md). Follow [guidance ownership](../../.agents/AGENTS.md) when editing it and run `./sync-agents` followed by `./sync-agents --check`.

## Acceptance and verification

Run from the repository root. Commit each verified step with its tests. Follow [the review and publication rules](../../AGENTS.md#working-in-this-repo).

| Contract | Exercise | Evidence required |
| --- | --- | --- |
| R-01 | Temporary Git repositories with staged, untracked, deleted, moved, mode-only and odd-name files. Run the public preview and command with fake children. | The same inputs select the same names and reasons. A pinned head excludes local edits. Preview launches no checks or downloads. |
| R-02 | Add a synthetic module through fixture manifests alone. Exercise a shared test helper, a production dependency, both icon appearances and a graph error. | All consumers appear. Unknowns widen or fail as specified. No workflow or list update for the module. |
| R-03 | Capture model-only, mixed, duplicate, unrelated and invalid input invocations using a fake checker. Force failure and cancellation. | Exact argv, invocation count, child status, stdout and stderr match the decision. Model-only execution starts no simulator. Explicit scopes remain unchanged. |

```sh
python3 -m unittest Tools.Tests.test_test_selection Tools.Tests.test_test_runner \
  Tools.Tests.test_grouped_tests Tools.Tests.test_xcode_command_contracts \
  Tools.Tests.test_tla_check Tools.Tests.test_ci_changes
./shellcheck
mise exec -- npm run lint
git diff --check
```

Keep tool tests offline. Also run a real Mac smoke check in an isolated checkout with a clean base. Make a comment edit in an existing LaunchLifecycle model, run `./test --base HEAD --dry-run --json` then `./test --base HEAD`. Repeat with an ordinary WhereUI test edit. Check the model outcomes against its manifest and record actual unit counts, host checks, errors and the absence of unrelated iOS work. Use the pinned runtime in the [testing skill](../../.agents/skills/running-tests/SKILL.md).

### Replay real changes

On macOS, from the root, use the PR checkout's graph. Confirm each object exists first. If a PR head is unavailable, fetch the PR through the repository workflow and verify the pinned object, or reproduce the same input classes in a temporary test fixture and state the limitation.

```sh
for head in 3d33d33f6 b4d3609cd 7da7dcbc8; do
  ./test --dry-run --json --base "$head^" --head "$head"
done
./test --dry-run --json --base 55705daee --head e0b0babc8
```

Compare names with the [matched examples](README.md#discovery-and-evidence). #553 selects WhereUITests, #398 selects WhereCoreTests and #735 reaches six unit bundles and WhereUISnapshotTests on the original graph. #754 also reports CloudSyncKitCommitVisibility, CloudSyncKitCompaction and CloudSyncKitEquivalence. Explain any graph drift with the changed manifest edges. Use deterministic fixtures for lasting assertions.

## Recovery

If local and candidate output disagree, retain the wider safe result, save the minimal failing fixture and correct ownership before moving on. Keep the old public format readable until every consumer migrates. Revert a broken verified step as a unit. Leave developer edits and earlier evidence intact.

## Boundaries and decisions

[Q-01 and Q-03](README.md#questions-and-resolutions) record the owner's December 21 decisions. [X-01 to X-04](README.md#exclusions) apply. This phase changes neither the set of build schemes nor the hosted jobs.

## Progress

- [x] Verify Git inputs, graph edges and model handling.
- [x] Compare public reports and actual commands, record smoke results, review and publish.

## Execution record

[PR #799](https://github.com/kyleve/Stuff/pull/799) implements revision `5dbfa397-0a07-4bba-9ae7-6a86c0a492ac` on `ci/narrow-pr-test-selection`.

- December 21, 2026. `97855d8d0` shares Git mode parsing and validates the complete local or committed model inputs. `python3 -m unittest Tools.Tests.test_tla_selection Tools.Tests.test_tla_check Tools.Tests.test_ci_changes` passed 63 tests.
- A cold `./tla-check` run in the PR checkout took 129 seconds including setup. All 108 cases across 13 concerns matched the manifest expectations. This measures local execution and exercises the existing bounded models. It does not verify CI scheduling or establish a hosted runtime.
- `448e864ff` integrated selection and the public command. Ran the acceptance suite above with `Tools.Tests.test_tla_selection`, `test_installer_apps`, `test_installer_site_data` and `test_snapshot_inventory` (179 passes), then `python3 -m unittest Tools.Tests.test_selection_ownership` (10 passes). The Ruby TLA+ command suite passed 3 tests. ShellCheck, npm lint, diff checks and both sync commands under mise passed. Four optional external skills were absent from this checkout.
- Replayed the four pinned comparisons. #553 selected WhereUITests, #398 dropped from seven bundles to WhereCoreTests, #735 kept six units and WhereUISnapshotTests, and #754 added the three named historical models to WhereCoreTests. Separate one-file Git fixtures swapping the registered PNG data for each appearance selected both WhereTests and ToolsSnapshotTests.
- Isolated checkout on iOS 27.2, implementation snapshot `d56317d0c` before the final review fixes. A LaunchLifecycle comment produced no native or independent work. Both previewed scenarios executed the checker once and matched all [nine manifest outcomes](../../Where/Specifications/LaunchLifecycle/manifest.json), including seven expected failures. Adding a DemoModeTests.swift comment ran only WhereUITests, passing the same 828 tests as the baseline. Bumper passed 36 tests and enforcement. Flyover, attribution (2 tests) and the backup upgrader (37 tests) passed. No reference images changed.
- Independent review identified missing-base replays reading local models, noncanonical roots bypassing the overlap guard and linked artwork hiding a consumer. Added regressions and rechecked all three. The missing-base replay at `e0b0babc8` now reports all 16 historical models. The Mac overlap check will join the full builder in 02.

## Resume point

Published at `0d62ce1dd` on [#799](https://github.com/kyleve/Stuff/pull/799). Continue with [02](02-compare-on-ci.md).

## Outcome

Preview and execution agree on the tested inputs. CI comparison and rollout remain separate.
