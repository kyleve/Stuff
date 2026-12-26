# 08 · Prove useful selection before skipping anything

- Status: outline
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md), [03](03-installer-handoff.md)
- Shared context: [Overview](README.md)

## Summary

A shorter test run only helps if it catches the failures a full run would find.

1. **Predict which checks an installer edit needs while every check still runs.** Compare the predictions with actual results and deliberately introduced failures.
2. **Make predictions for whole native bundles, site workspaces and tool package suites.** Keep possible consumers together when their inputs are uncertain.
3. **Measure the savings before allowing a skip.** Enabling any reduction requires a separate decision.

## Which checks could a template edit affect?

An installer template edit reaches the site, its generated pages and the WebKit bundle. Keep the full InstallerKit and Flyover tool suites running. Today they exercise the two site builders separately. The [deployment workflow](../../.github/workflows/installer-pages.yml) assembles the tree on main. Include a combined assembly check once [05](05-flyover-and-pages.md) provides it. It does not grant signing authority. A new site registers with npm and its producer, without edits to a central source scanner. If an input can still be read from anywhere, keep its possible consumers running together.

A shared test host or a snapshot shard is an execution choice. Keep model concerns and inexpensive global guards broad until a narrower decision would save meaningful work.

## What has to be true before a skip?

A file can affect a check through compilation, a resource, generated data, command execution or a test-only input. Constrain those reads for the normal build, test, preview and publication paths. A check inside a command we already skipped proves nothing.

1. **Supply the actual inputs.** For a candidate consumer, build from a clean checkout or worker containing only its declared inputs, installed dependencies and toolchain. A symlink back to a complete checkout defeats that test. Include lockfiles, platform, environment, configuration, scripts, shared fixtures and resources. Keep uncontrolled consumers in a full group.
2. **Use each producer's real definition.** Read evaluated SwiftPM and Tuist targets and resources, package requirements, npm workspaces and the producer commands that actually stage artifacts. An orchestration edge exists because a real step supplies that input. Reject cycles. Never execute PR manifests with secrets. If the proof costs a full build, run that family in full.
3. **Check the boundary even on a skip.** Before considering reduction, require a known full green base under the same enforcement rules. Always compare the definitions and complete consumer inputs. Any change to the reader, its allowed inputs, test inventory, enforcement or runner forces that consumer and downstream checks. A new or uncontrolled reader on the target invalidates the proof. Unknown ownership, broken graph extraction or unbounded effects mean a full run. A broken validation step must still report failure.
4. **Evaluate two complete trees.** Compare the actual target revision to the prospective merge. Walk downstream separately in each tree and combine obligations afterward. Retain both sides of deletes, renames, mode changes and moved consumers. If an old obligation cannot be mapped to a surviving check, widen and inspect the removal. Never mix edges across versions to create paths that existed in neither. Missing history or a moving target cannot produce an empty result. Keep local scope explicit.
5. **Explain each decision.** Report the changed input, path through producers and consumer, or reason for retaining a broad group. Reconcile the intended checks against the actual worker results. Keep the small existing inventory checks. No second registry of paths, cost-based exemptions or reuse of prior PR successes.

## A bounded trial

Start with the installer family only. Leave everything running while logging predicted obligations. Use the [controlled cases](experiments.md) and [#814's replay examples](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/README.md#what-exactly-should-the-replay-check). A green comparison alone is weak evidence. A forced failure shows whether the proposed checks would have caught it.

For example, the target branch adds a fifth InstallerKit test that expects Flyover's old color. The PR changes only the color. Both branches pass on their own. The fifth test fails on the proposed merge, while all Flyover tests still pass. The table describes what a future scheduler must do in this and other probes.

| Mutation | Required observation |
| --- | --- |
| Installer CSS, artwork or public catalog validation | Check the website, WebKit and both tool suites. Also check the combined tree once available. |
| Flyover accent, no other reader | The Flyover site may run alone only when unrelated consumers cannot read that file. |
| Same accent, target branch adds the installer reader | Reject the undeclared read before any skip or include both sites and catch the fifth test’s failure. |
| Flyover’s real native wire fixture | Include Swift `FlyoverTests`, the Python validator suite and the Flyover site. The trial forced only the website failure. |
| Synthetic shared stylesheet | Include the Flyover and InstallerKit sites that both declare it. |
| Moved or deleted reader, changed script, new fourth app or workspace | Preserve old obligations and discover new ones, or run the whole affected family with a reason. |
| Missing package, stale output or unavailable graph | No false green result. Failing the producer cannot reuse yesterday's files. |

## Refinement trigger and resume point

Measure actual savings [under Q-14](README.md#questions-and-resolutions) after the first package handoff. Compare the simplest full-family command with an existing runner over the **same** inputs. Count installation, declaration upkeep, special cases, Mac allocations, transfer time and end-to-end cost. Reject a candidate on any missed required consumer. Cut scope if another parser or provider-specific discovery service appears.

Only after review of measured savings and correctness should a separate change enable one class of skips, with an immediate switch back to full execution. Keep full main validation and explicit manual full runs as controls. The later product and provider moves have no dependency on this experiment.

[US-01–03 and R-01, R-05–07](README.md#requirements) apply. [X-01–03](README.md#not-required-and-explicitly-avoided) apply to the reset. No forecasting, selection or adoption started in production.
