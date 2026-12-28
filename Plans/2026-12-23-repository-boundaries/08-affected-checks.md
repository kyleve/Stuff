# 08 · Prove useful selection before skipping anything

- Status: outline
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md), [03](03-installer-handoff.md), [07a · Verified full layout](07a-ci-migration.md) for the prediction trial only
- Shared context: [Overview](README.md)

## Summary

A shorter test run only helps if it catches the failures a full run would find.

1. **Measure what a smaller run could save first.** Stop if even perfect predictions would save too little time or Mac capacity.
2. **Predict which InstallerKit checks a change needs.** Consider whole native bundles, site workspaces and tool package suites. If we cannot rule out a [shared color](#could-a-flyover-color-change-break-installerkit), predict both site suites. On bottom PRs that run validation, predict a full run if any root command changes.
3. **Test predictions while every check still runs.** Compare the results with deliberately introduced failures. Enabling any reduction requires a separate decision.

## Which checks could a template edit affect?

After [03](03-installer-handoff.md), an installer template edit should reach the site, its generated pages and the WebKit bundle. Keep the full InstallerKit and Flyover tool suites running. Today they exercise the two site builders separately. The [deployment workflow](../../.github/workflows/installer-pages.yml) assembles the tree on main.

Keep [05.2’s offline assembly check](05.2-offline-assembly.md#which-sites-go-into-the-deployment) and [the test that runs all builders](../../Tools/Pages/Tests/test_stage.py). Exercise [the queued workflow](05.2-offline-assembly.md#who-queues-the-refresh) with fake services, including interleaved updates and a failed retry. Neither check needs release authority. A new site registers with npm and its producer, without edits to a central source scanner.

### Could a Flyover color change break InstallerKit?

In the [accent probe](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency), a PR changes a Flyover color. The target branch adds a fifth InstallerKit site test that expects the old color. Each branch passes alone. On the merge all 15 Flyover tests pass, but the new InstallerKit test fails.

Flyover always runs in this comparison. Predict whether the change also requires InstallerKit. Check that prediction by running every test in both cases.

| Readers of the color | Predicted site units | Broad coverage retained | What runs in the trial |
| --- | --- | --- | --- |
| Only Flyover, with isolation verified | Flyover | Both tool suites, global guards and the Pages assembly checks | Full validation |
| An installer test on the target branch now reads it too | Flyover and InstallerKit, or reject the undeclared read | Same coverage | Full validation, including the failing installer test |

Apply [the independent execution rule](README.md#what-can-a-selector-request). Before [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip), omitting the macro command would also have dropped attribution and backup tests. [All three now run separately](../../.circleci/config.yml). Skipping macros would still require proof that they are unaffected. Running the other two in that job still starts the Mac.

When updating predictions after [the tool migrations](06a.5-ruby-scope.md), include the separate Fastlane gem suite and the [two unsigned probes](06a.1-fastlane-gem.md#can-one-controller-hide-a-broken-one). For example, changing the Python settings check can affect the Ruby archive without a Python import from the gem. Group those consumers together until the handoff is verified. Keep release authority out of validation.

A shared test host or a snapshot shard is an execution choice. Keep model concerns and inexpensive global guards broad until a narrower decision would save meaningful work.

## What if a root command changes?

**Predict full validation when a PR targeting `main` changes any root command and has no `NO-CI` opt-out.** A one-line edit can redirect a whole check to a different implementation. Keep [06a’s launchers](06a-command-ownership.md#what-belongs-in-a-root-command) simple. Inferring behavior from shell or maintaining matching comments or `.ciconfig` entries would duplicate information that can drift.

| Two edits to the same tool | What 08 would predict |
| --- | --- |
| [Change the module launched by `./pr-change-counts`](https://github.com/kyleve/Stuff/commit/f1138923dc1abdc73ae0c0d51ec7a7b16a1e1802) | Full validation, regardless of other edits. |
| [Change the report calculation and tests](https://github.com/kyleve/Stuff/commit/3e223343afbcef56e9cabac7b5902b62820598c4) while leaving the launcher alone | This rule adds no work. The implementation and its consumers still need coverage. |

Inspect the root entries on **both sides** of the comparison. Include every top-level executable regardless of language. Cover additions, edits, deletions, moves into or out of the root and changes to the executable bit. Treat uncertain command identity as a reason to run everything. Report the path and reason. Do not treat an unchanged launcher as evidence that its target stayed the same.

For example, [the web prototype rename](06a-command-ownership.md#which-command-runs-web-prototypes) would predict a full run on a normal bottom PR. An edit to the shared Python module alone still needs coverage for both the editor and prototypes. [Q-54](README.md#questions-and-resolutions) preserves [01’s event policy](01-run-every-test.md#how-it-works). Upper PRs keep basic checks, `NO-CI` still applies to PRs, and main pushes run everything. Leave local requests and release rules alone. Every required check still runs during the experiment.

**Measure the extra work.** [History](README.md#how-often-do-root-commands-change) shows how often root commands changed in one sample. Replay the same eligible prospective merges with and without this rule, offline. Count each comparison once even when several launchers change. Exclude cases that already required full validation from the extra runs. Estimate the additional Mac allocations and time. Report unknown costs separately.

## Would a smaller run help?

An early estimate can precede the CI redesign. Use [hosted runs](01-run-every-test.md#hosted-verification) for the baseline. The [local command traces](README.md#what-did-the-command-traces-show) explain why profiling uses a different build arrangement.

After [07a](07a-ci-migration.md#what-can-08-use), repeat the estimate using complete [Fast runs on CircleCI](07-circleci-macos.md#where-does-each-required-check-go). Use the verified rollout timings. The [earlier measurements](07-circleci-macos.md#what-would-we-compare) kept Linux on GitHub. Exclude upper lint, manual runs, main, [#820’s comparison](07a-ci-migration.md#comparison-on-820) and the wait for the settings change from the ordinary PR baseline. Hold the tests, job layout, [four npm installs](07-circleci-macos.md#why-does-an-ios-build-install-npm-dependencies) and schedule fixed. Only additional work avoided by a future selection counts as savings.

Start with recent installer edits and full-run results. For one template edit and one catalog change, trace the checks required by the actual commands. Ask which **whole jobs, Mac allocations and minutes on the slowest path** would disappear even with perfect predictions. For example, suppose a shard runs two bundles on one Mac. Dropping one bundle still starts that Mac. Dropping both could avoid the entire allocation if no other step needs it. Count the setup we can actually avoid and the time saved on the remaining job. Compare against a simple full-family command. If there is no worthwhile saving after setup and verification, record that result under [Q-14](README.md#questions-and-resolutions) and stop before building a predictor.

When a proposed rule needs an exception, retrace the command first. A shared snapshot scheme can prepare an unrelated fixture. Separate the preparation where possible and prove the change with that fixture unavailable. A shared wire example is a real dependency. Keep all its readers. Until the proof exists, keep the full group.

## Which handoffs add test dependencies?

Start with [03's two outputs](03-installer-handoff.md#one-catalog-two-outputs). Trace the installed producer into the Node example, site render and offline pages for `ToolsSnapshotTests`. Trace its public feed separately into the Swift compatibility checks and its installation files into the joined tree. A historical commit could break installed apps without changing the rendered pages. Keep the native per-app UI tests distinct from the WebKit bundle.

The same catalog source also runs before package installation. Follow its checkout imports through app registration, signing setup, archive preparation, planning, the feed writer and fixture factory. Keep the system Python command probes and retained tool suites in the comparison. Trace the reviewed public example into `InstallerKitTests` and the exact-byte check. The installed-package test alone misses those edges.

After [04](04-tools-and-delivery.md#what-happens-when-a-pr-loses-its-label), `installer_distribution` and `installer_update_feed` both depend on the shared policy even though neither imports the other. Change the label rule and require both callers' tests. An import removed inside a suite does not split that suite.

[05](05-flyover-and-pages.md) separates capture from the viewer. [05.1](05.1-installer-and-editor.md) separates the other two builders. [05.2](05.2-offline-assembly.md) checks the installer, editor and each included Flyover site together. Verify that the checks receive freshly built outputs from the tested revision. Published capture inputs, a successful deployment and the queue’s handling of duplicate requests are never evidence for a test skip.

## Could we record only changed apps?

[05](05-flyover-and-pages.md#what-can-retry) gives the daily loop a list of registered apps and a one-app operation. Keep the full list in 05. A future experiment can change which apps enter the loop without changing how a test records them. Keep the InstallerKit trial first. Selective recording needs its own evidence and approval.

Compare each app to **its own last verified published capture**. A valid ZIP whose upload failed cannot supply the website. Suppose Mr Review changes at B and its recording fails. At C only Where changes. Looking just at B to C would miss the outstanding Mr Review change since A. A new app, missing history or uncertain inputs require recording. Use the complete input set, including registration, native dependencies, assets, fixtures, profiles, renderer and toolchain. A shared renderer change can require both apps. A viewer-only change should need no new images once isolation is proven.

First predict while recording every app. Check a failed previous capture, a shared input and a viewer-only change. Measure Mac time saved after shared setup. This concerns daily artifacts only. A published screenshot cannot stand in for a PR test.

## What has to be true before a skip?

A file can affect a check through compilation, a resource, generated data, command execution or a test-only input. Constrain those reads for the normal build, test, preview and publication paths. A check inside a command we already skipped proves nothing.

1. **Supply the actual inputs.** For a candidate consumer, build from a clean checkout or worker containing only its declared inputs, installed dependencies and toolchain. A symlink back to a complete checkout defeats that test. Include lockfiles, platform, environment, configuration, scripts, shared fixtures and resources. Keep uncontrolled consumers in a full group.
2. **Use each producer's real definition.** Read evaluated SwiftPM and Tuist targets and resources, package requirements, npm workspaces and the producer commands that actually stage artifacts. An orchestration edge exists because a real step supplies that input. Reject cycles. Never execute PR manifests with secrets. If the proof costs a full build, run that family in full.
3. **Check the boundary even on a skip.** Before considering reduction, require a known full green base under the same enforcement rules. Always compare the definitions and complete consumer inputs. Any change to the reader, its allowed inputs, test inventory, enforcement or runner forces that consumer and downstream checks. A new or uncontrolled reader on the target invalidates the proof. Unknown ownership, broken graph extraction or unbounded effects mean a full run. A broken validation step must still report failure.
4. **Evaluate two complete trees.** Compare the actual target revision to the prospective merge. Walk downstream separately in each tree and combine obligations afterward. Retain both sides of deletes, renames, mode changes and moved consumers. If an old obligation cannot be mapped to a surviving check, widen and inspect the removal. Never mix edges across versions to create paths that existed in neither. Missing history or a moving target cannot produce an empty result. Keep local scope explicit.
5. **Explain each decision.** Report the changed input, path through producers and consumer, or reason for retaining a broad group. Reconcile the intended checks against the actual worker results. Keep the small existing inventory checks. No second registry of paths, cost-based exemptions or reuse of prior PR successes.

## A bounded trial

Only if the estimate justifies a trial, predict obligations for the installer family and leave everything running. Use the other families below as controls for missed inputs. They gain no selection logic. Use the [controlled cases](experiments.md) and [#814's replay examples](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/README.md#what-exactly-should-the-replay-check). A green comparison alone is weak evidence. A forced failure shows whether the proposed checks would have caught it.

Use the [fifth InstallerKit test](#could-a-flyover-color-change-break-installerkit) and the other probes below to check the predictions.

| Mutation | Required observation |
| --- | --- |
| Add, redirect, rename or delete a root command, move it across the root boundary or toggle execute permission in either direction | Predict full validation each time. Repeat for a non-shell command such as [the web prototype rename](06a-command-ownership.md#which-command-runs-web-prototypes). Changing its private implementation alone should bypass only [this rule](#what-if-a-root-command-changes). |
| Installer CSS or artwork | Check the website, WebKit and both tool suites. Check the combined tree through the Pages suite. |
| Catalog validation or an older retained release | Also exercise the public feed with Swift, the installed producer and exact manifests. Detect the [duplicate-commit case](experiments.md#what-can-a-green-website-miss) even with identical HTML. |
| A shared helper uses syntax valid only on Python 3.12 | Catch the pre-install import failure on 3.9 even if the installed suite passes and no output changes. Run the affected tool suites without signing. |
| Pages workflow or offline assembly | Exercise path ownership, missing units, full refreshes and stale retries. Keep full coverage for uncertain callers. |
| Flyover accent, no other reader | Among site unit commands, predict Flyover alone only when unrelated consumers cannot read that file. Keep downstream assembly and shared checks. |
| Same accent, target branch adds the installer reader | Reject the undeclared read before any skip or include both sites and catch the fifth test’s failure. |
| Flyover’s real native wire fixture | Include Swift `FlyoverTests`, the Python validator suite and the Flyover site. The trial forced only the website failure. |
| Synthetic shared stylesheet | Include the Flyover and InstallerKit sites that both declare it. |
| Moved or deleted reader, changed non-root script, new fourth app or workspace | Preserve old obligations and discover new ones, or run the whole affected family with a reason. |
| Missing package, stale output or unavailable graph | No false green result. Failing the producer cannot reuse yesterday's files. |

## Refinement trigger and resume point

Check the estimate [under Q-14](README.md#questions-and-resolutions) with paired runs on the same revisions. Include [the cost of root command changes](#what-if-a-root-command-changes). Compare the simplest full-family command with an existing runner over the **same** inputs in a separate replay. Keep the required run complete. Count installation, declaration upkeep, special cases, Mac allocations, transfer time and end-to-end cost. Reject a candidate on any missed required consumer. Cut scope if another parser or provider-specific discovery service appears.

Only after review of measured savings and correctness should a separate change enable one class of skips, with an immediate switch back to full execution. Keep full main validation and explicit manual full runs as controls. The product and provider changes can proceed independently of this experiment.

[US-01–05 and R-01, R-05–07, R-09–12, R-15–16 and R-21](README.md#requirements) apply. [X-01–03](README.md#not-required-and-explicitly-avoided) apply to the reset. No forecasting, selection or adoption started in production.
