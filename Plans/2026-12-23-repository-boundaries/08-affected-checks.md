# 08 · Trace checks across languages

- Status: outline
- Depends on: [01](01-run-every-test.md), [02](02-boundary-trials.md), [03](03-installer-handoff.md), [07a · Verified full layout](07a-ci-migration.md), [08.1 · Estimate savings](08.1-estimate-savings.md), [08.5 · Native comparison](08.5-native-selection.md), [08.6 · iOS adoption](08.6-ios-selection.md), [08.7 · Main validation](08.7-main-validation.md)
- Shared context: [Overview](README.md) · [Native first](README.md#q-98) · [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

A web edit can require an iOS test. A plan edit can avoid every iOS build and still pay for every website. First, [08.7a](08.7a-ownership-validation.md) checks that files which need an owner have one. A misplaced source can go uncompiled even on a full run. Then use [three steps](README.md#q-111) to decide which checks each change needs.

1. **[08.8 · Ask the build which files it includes.](08.8-native-resources.md)** Follow evaluated resources, tests and generators. A website icon needs an iOS build if the app bundles it. An unbundled icon can avoid that build if both revisions confirm no native reader.
2. **[08.9 · Account for the web and tool jobs.](08.9-web-and-tool-checks.md)** Compare a plan edit with a Station Type change. Keep [file rules and permanent checks](#what-can-invalidate-a-check) visible alongside dependency edges.
3. **[08.10 · Trace InstallerKit across languages.](08.10-installer-consumers.md)** Use [two edits](#would-a-smaller-run-help) to decide which readers must stay together.

Use the [same separation of selection, scheduling and verification](#how-many-macs-should-run-the-same-request) throughout. [08.8’s rollout decision](README.md#q-115) covers the verified iOS cases once implementation is requested. The web, tool and InstallerKit comparisons remain proposals. Wider reductions still need evidence against full controls and their own decision.

## What can invalidate a check?

**[Each check owns its inputs](README.md#what-can-a-selector-request).** An app build is a check in its own right. Use the same rule for a test, a generator or a source check, independently of which CI job runs it.

| Reason to run a check | How to decide | Example |
| --- | --- | --- |
| Dependency | Follow changed inputs through the build and its outputs to their readers. | An InstallerKit template changes the generated page that `ToolsSnapshotTests` opens in WebKit. |
| File match | Use the check’s own file selection, configuration and tool version. | Editing [`.swiftformat`](../../.swiftformat) can change lint results without a Swift edit. [ShellCheck](../../shellcheck) finds scripts by shebang, so `*.sh` misses some. |
| Repository-wide | Include the check whenever validation runs. | Check agent guidance, [native ownership](08.7a-ownership-validation.md) and [verify that the expected checks ran](../../Tools/CI/validation.py). |

Evaluate the rules on [both the target and the proposed merge](#what-has-to-be-true-before-a-skip). Include a check if any rule requires it on either side. A file match can add work even when no package changed. Keep uncertain consumers together. Use the owner’s existing rules to avoid synthetic packages and a second list of paths.

**For ordinary PRs targeting main, the selector should rarely predict a full run.** Before proposing a skip, replay a representative set of eligible PRs. Report the denominator, how many would still run everything and how many Macs, credits and minutes each choice costs. Separate genuine impact, [deliberate policy](#what-if-a-root-command-changes) and missing evidence. Retain overlapping reasons, counting each PR revision once. Invalid evidence must stay visible. [08.5’s controlled examples](08.5-native-selection.md#3-try-to-break-the-prediction) test the explanation but cannot estimate that frequency.

### Could a documentation-only PR avoid starting a Mac?

Today, `./sync-agents --check` is the [first check](../../Tools/lint.py#L15-L23) in [CircleCI’s `lint-mac` job](../../.circleci/continue.yml#L415-L423). It took 0.27 seconds locally after setup. The [guidance checker](../../Tools/Agents/guidance.py#L106-L144) follows links. Hiding [`stage.py`](../../Tools/Pages/stage.py) from it in memory broke a link in [InstallerKit’s instructions](../../Web/InstallerKit/AGENTS.md) without changing any Markdown. Keep the check on every validation run.

A `.md` suffix alone cannot rule out other checks either. For example, the [TLA+ model inventory](../../Tools/TLA/model_inventory.py#L60-L80) accepts an ordinary `README.md` but rejects a symlink at the same path.

Moving guidance and verification to Linux alone would still leave a Mac. [08.7a’s required ownership lint](08.7a-ownership-validation.md#3-require-the-check-on-the-actual-ci-checkout) evaluates the native build on a prepared Mac even for a plan edit. Any Linux-only proposal must also satisfy that obligation and prove that no other checks need a Mac.

The estimate for [#860](08.1-estimate-savings.md#what-if-860-needed-no-ios-build) included five Macs. The [first zero-build path](08.6-ios-selection.md#prove-an-empty-result) still uses a planning Mac and all five Macs outside the iOS jobs. A Linux-only run remains unmeasured and needs separate approval.

### Why did a plan illustration trigger full iOS?

[#893](https://github.com/kyleve/Stuff/pull/893) changed 45 Station Type files, three plan pages and [one PNG](https://github.com/kyleve/Stuff/blob/7588112abf81c67b3e943040077a279948fedf5c/Plans/2026-12-20-street-signs/illustrations/angles.png). [Setup](https://app.circleci.com/workflow/61586757-3c48-4215-b3aa-7f2ea8d7c130) requested full iOS for `illustrations/angles.png` before checking either dependency graph. Under `Plans/`, [the selector](../../Tools/CI/ios.py#L42-L47) only admits Markdown and SVG files for analysis.

The iOS build and tests accounted for **$5.21** of the [run’s $7.21](https://app.circleci.com/workflow/83537577-6a1c-474f-b474-709fe08da3e0). The target was still running CI, which would also have required full iOS before [#890](08.7-main-validation.md#which-revisions-do-we-compare). Replaying the [same 49 files](https://github.com/kyleve/Stuff/compare/de00f5117ca54d6f0fa1ba86f862bd1f3a81bdf0...ace3593f0a08620fd26429ecff5d6b41162d4c3d) locally after #890 reproduced the PNG fallback. When we let just that PNG follow the SVG rule, both Swift checks passed and the selector requested zero iOS builds. Net savings remain unmeasured.

The first idea was to give ordinary PNGs in `Plans/<series>/illustrations/` the SVG rule. That leaves [Station Type’s photos and data](README.md#which-images-do-native-targets-read) and [the two installer icons](README.md#who-uses-the-two-app-icons) unexplained. [08.8](08.8-native-resources.md#how-do-we-check-real-declarations) instead holds the file constant and changes which target bundles it. Keep every reader on either side.

## How many Macs should run the same request?

In [08.5](08.5-native-selection.md#could-we-just-start-fewer-macs), three of four snapshot workers downloaded Mr Review’s build and ran no tests. Running the same focused build and tests on one Mac [saved $0.82](08.5-native-selection.md#5-what-did-each-schedule-cost) and covered all 529 requested cases. Splitting the work might still pay off when more suites can run in parallel.

Keep [three responsibilities](README.md#q-101) separate so a cheaper schedule can never excuse a missing test.

1. **Selection decides what and why.** Follow inputs on the target and prospective merge. Explain the required app builds, test hosts and whole bundles before considering time or cost.
2. **Scheduling decides where.** Assign that fixed request to workers. Explain the choice with estimated wait and cost. An unknown duration affects the estimate alone.
3. **Verification checks what actually ran.** Match products and results to the original request and each assignment for this revision and run. A worker assigned no tests must report zero. Every layout must [reject a missing snapshot result or a report from another job](08.5-native-selection.md#local-comparison).

[08.5](08.5-native-selection.md#5-what-did-each-schedule-cost) established two endpoints for Mr Review. The table counts the builder and test workers. [08.6](08.6-ios-selection.md#where-does-the-work-go) adds one planning Mac and counts it in PR wait and spend, even for an empty result. The 08.5 measurements below predate the planner.

| Workload tier | Build and test arrangement | Mr Review experiment · time and compute |
| --- | --- | --- |
| Small · **1 Mac** | Build, run units, list snapshot suites and run them in sequence. Keep the products on disk. | 8:27 · $0.97 |
| Medium · **3 Macs** | Build once. Run units and list suites on one worker while another runs all selected snapshots. | Untested |
| Large · **6 Macs** | Build once. Keep the unit worker and split the snapshots across four workers as in [full CI](../../Tools/README.md#native-handoff-on-circleci). | 8:49 · $1.79 |

[The trial](08.5-native-selection.md#5-what-did-each-schedule-cost) compared one medium Mac with a large builder and five medium workers. Times include queues and Linux verification. One Mac finished **22 seconds sooner**. Subtracting observed queues puts it **23 seconds behind** six Macs. The cost saving is the stronger reason to use one Mac here.

The [verifier](../../Tools/CI/ios_coverage.py) derives the expected reports from the original request and the [actual layout](../../Tools/CI/ios_scope.py). On one Mac, both sets of results must belong to the builder. The same rule must protect future changes to the [job list](../../Tools/CI/validation.py).

**Choose by estimated PR wait and cost.** For small requests, favor the cheapest layout expected to finish [within about a minute or two](README.md#q-100) of the fastest when the saving is meaningful. Keep the [overall PR time goals](README.md#how-should-we-group-ci-checks). Any future fast or eco preference would affect only scheduling.

[08.6](08.6-ios-selection.md#which-workers-should-run) compared all three on a WhereUI change. Three Macs finished first. One cost $0.51 less and finished within the agreed two minutes. Six still serve large requests and uncertain timings. No measured workload justified keeping three under [that preference](README.md#q-102), so [the scheduler](../../Tools/CI/ios_schedule.py) compares one with six.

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

[Select a check on its own](README.md#what-can-a-selector-request) only if it runs and reports separately. Before [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip), omitting the macro command would also have dropped attribution and backup tests. [All three now run separately](../../.circleci/continue.yml#L540-L551). Skipping macros would still require proof that they are unaffected. Running the other two in that job still starts the Mac.

When updating predictions after [the tool migrations](06a.5-ruby-scope.md), include the separate Fastlane gem suite and the [two unsigned probes](06a.1-fastlane-gem.md#can-one-controller-hide-a-broken-one). For example, changing the Python settings check can affect the Ruby archive without a Python import from the gem. Group those consumers together until the handoff is verified. Keep release authority out of validation.

A shared test host or a snapshot shard is an execution choice. Keep model concerns and inexpensive global guards broad until a narrower decision would save meaningful work.

## What if a root command changes?

**Predict full validation when a PR targeting `main` changes any root command and has no `NO-CI` opt-out.** A one-line edit can redirect a whole check to a different implementation. Keep [06a’s launchers](06a-command-ownership.md#what-belongs-in-a-root-command) simple. Inferring behavior from shell or maintaining matching comments or `.ciconfig` entries would duplicate information that can drift.

| Two edits to the same tool | What 08 would predict |
| --- | --- |
| [Change the module launched by `./pr-change-counts`](https://github.com/kyleve/Stuff/commit/f1138923dc1abdc73ae0c0d51ec7a7b16a1e1802) | Full validation, regardless of other edits. |
| [Change the report calculation and tests](https://github.com/kyleve/Stuff/commit/3e223343afbcef56e9cabac7b5902b62820598c4) while leaving the launcher alone | This rule adds no work. The implementation and its consumers still need coverage. |

Inspect the root entries on **both sides** of the comparison. Include every top-level executable regardless of language. Cover additions, edits, deletions, moves into or out of the root and changes to the executable bit. Treat uncertain command identity as a reason to run everything. Report the path and reason. Do not treat an unchanged launcher as evidence that its target stayed the same.

For example, [the web prototype rename](06a-command-ownership.md#which-command-runs-web-prototypes) would predict a full run on a normal bottom PR. An edit to the shared Python module alone still needs coverage for both the editor and prototypes. [Q-54](README.md#questions-and-resolutions) keeps basic checks on upper PRs and `NO-CI` on PRs. [Main pushes](08.7-main-validation.md#which-revisions-do-we-compare) now use the same iOS policy as bottom PRs, including full validation for root command edits. Leave local requests and release rules alone. Every required check still runs during the experiment.

The [08.6 replay](08.6-ios-selection.md#how-often-did-the-edit-need-an-ios-build) found **no extra runs** in 19 recovered merges. None edited a root executable. We could not recover the twentieth merge. [Earlier history](README.md#how-often-do-root-commands-change) includes launcher changes, so keep measuring. Count one extra run per merge only when this rule alone required full validation.

## Would a smaller run help?

[08.1](08.1-estimate-savings.md#how-much-does-distinguishing-the-two-installer-edits-matter) found that the homepage heading and duplicate-commit rule both reach WebKit. Only the rule also reaches the Swift feed reader. Would choosing one group for both edits be simpler? Compare these fixed requests on the same build if the owner chooses to measure them.

| Apply to both installer edits | Two bundles | Four bundles |
| --- | --- | --- |
| WebKit and Swift feed reader | Run both | Run both |
| Native updater UI tests and UI snapshots | Omit both | Run both |

The [timing ranges](08.1-estimate-savings.md#how-wide-is-the-uncertainty) overlap. [#860’s separate limit](08.1-estimate-savings.md#what-if-860-needed-no-ios-build) assumes no iOS build and cannot apply to either edit.

Record elapsed test time on each worker, including the cost of running only one case. A timing comparison alone cannot prove an omission safe. Include the cost of setup, verification and maintaining input declarations. Keep the [adopted CI layout](07-circleci-macos.md#where-does-each-required-check-go) fixed when attributing savings to selection. [Local profiling](README.md#what-did-the-command-traces-show) uses a different build arrangement.

When a proposed rule needs an exception, retrace the command first. A shared snapshot scheme can prepare an unrelated fixture. Separate the preparation where possible and prove the change with that fixture unavailable. A shared wire example is a real dependency. Keep all its readers. Until the proof exists, keep the full group.

## Which handoffs add test dependencies?

**Follow each generated output to its own readers.** [03](03-installer-handoff.md#one-catalog-two-outputs) showed why. A stylesheet change can reach the offline HTML that `ToolsSnapshotTests` opens in WebKit without changing the public feed. An older release can invalidate that feed without changing a single page. Trace the installed producer into the Node examples, rendered site and offline pages. Trace the feed into Swift and the installation files into the assembled Pages tree. Keep the embedded updater’s UI tests distinct from WebKit.

[08.2’s control edits](08.2-installer-configuration.md#what-reached-each-consumer) separated two paths. The WebKit examples read fictional artwork. Where’s primary icons reach the real registration check, the public site and the native app. Confirm those reads against [08.3’s findings](08.3-repository-structure.md#what-would-justify-more-prework). A folder name alone cannot prove independence. Keep both paths whenever the evidence is incomplete.

The same catalog source also runs before package installation. Follow its checkout imports through app registration, signing setup, archive preparation, planning, the feed writer and fixture factory. Keep the system Python command probes and retained tool suites in the comparison. Trace the reviewed public example into `InstallerKitTests` and the exact-byte check. The installed-package test alone misses those edges.

After [04](04-tools-and-delivery.md#what-happens-when-a-pr-loses-its-label), `installer_distribution` and `installer_update_feed` both depend on the shared policy even though neither imports the other. Change the label rule and require both callers' tests. An import removed inside a suite does not split that suite.

[05](05-flyover-and-pages.md) separates capture from the viewer. [05.1](05.1-installer-and-editor.md) separates the other two builders. [05.2](05.2-offline-assembly.md) checks the installer, editor and each included Flyover site together. Verify that the checks receive freshly built outputs from the tested revision. Published capture inputs, a successful deployment and the queue’s handling of duplicate requests are never evidence for a test skip.

## Could we record only changed apps?

[05](05-flyover-and-pages.md#what-can-retry) gives the daily loop a list of registered apps and a one-app operation. Keep the full list in 05. A future experiment can change which apps enter the loop without changing how a test records them. Leave recording until after native validation and InstallerKit. Selective recording needs its own evidence and approval.

Compare each app to **its own last verified published capture**. A valid ZIP whose upload failed cannot supply the website. Suppose Mr Review changes at B and its recording fails. At C only Where changes. Looking just at B to C would miss the outstanding Mr Review change since A. A new app, missing history or uncertain inputs require recording. Use the complete input set, including registration, native dependencies, assets, fixtures, profiles, renderer and toolchain. A shared renderer change can require both apps. A viewer-only change should need no new images once isolation is proven.

First predict while recording every app. Check a failed previous capture, a shared input and a viewer-only change. Measure Mac time saved after shared setup. This concerns daily artifacts only. A published screenshot cannot stand in for a PR test.

## What has to be true before a skip?

A file can affect a check through compilation, a resource, generated data, command execution or a test-only input. Constrain those reads for the normal build, test, preview and publication paths. A check inside a command we already skipped proves nothing.

1. **Supply the actual inputs.** For a candidate consumer, build from a clean checkout or worker containing only its declared inputs, installed dependencies and toolchain. A symlink back to a complete checkout defeats that test. Include lockfiles, platform, environment, configuration, scripts, shared fixtures and resources. Keep uncontrolled consumers in a full group.
2. **Use each producer's real definition.** Read evaluated SwiftPM and Tuist targets and resources, package requirements, npm workspaces and the producer commands that actually stage artifacts. An orchestration edge exists because a real step supplies that input. Reject cycles. Never execute PR manifests with secrets. If the proof costs a full build, run that family in full.
3. **Check the boundary even on a skip.** [08.7](08.7-main-validation.md#which-revisions-do-we-compare) dropped the full green base requirement. Compare the definitions and complete consumer inputs at the two pinned revisions. Any change to the reader, its allowed inputs, test inventory, enforcement or runner forces that consumer and downstream checks. A new or uncontrolled reader on the target invalidates the proof. Only a complete check can establish that a file has no reader. An incomplete comparison or unbounded effects mean a full run. Independently [validate the proposed checkout](08.7a-ownership-validation.md#what-must-have-an-owner) even if the planner never runs. A broken declaration or failed required check blocks success. A defect confined to the old revision must allow a repair.
4. **Evaluate two complete trees.** Compare the actual target revision to the prospective merge. Walk downstream separately in each tree and combine obligations afterward. Retain both sides of deletes, renames, mode changes and moved consumers. If an old obligation cannot be mapped to a surviving check, widen and inspect the removal. Never mix edges across versions to create paths that existed in neither. Missing history or a moving target cannot produce an empty result. Keep local scope explicit.
5. **Explain each decision.** Show the changed input and its dependency path or the file rule it matched. Identify checks that always run and explain any broader fallback. Reconcile the intended checks against the actual worker results. Keep the small existing inventory checks. No second registry of paths, cost-based exemptions or reuse of prior PR successes.

## A bounded trial

These are the controls for [08.10](08.10-installer-consumers.md). [08.5](08.5-native-selection.md#2-what-did-the-predictor-request) saw the script that prepares site fixtures. The [current graph](../../Tools/InstallerKit/Examples/fixture_files.py) also includes files available to the script. Check which outputs and readers those files can affect.

A prediction trial is a dry run. Before looking at outcomes, a prototype lists the checks it would request and the reason for each. Run full validation anyway. If the [new reader](#could-a-flyover-color-change-break-installerkit) fails and the list omits its suite, reject that prediction even if every listed check passed.

Limit new predictions in this comparison to the installer family. Keep the [web and tool checks from 08.9](08.9-web-and-tool-checks.md) in view and use other families as controls for missed inputs. Use the [controlled cases](experiments.md) and [#814's replay examples](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/README.md#what-exactly-should-the-replay-check). A green comparison alone is weak evidence. A forced failure shows whether the proposed checks would have caught it.

Use the [fifth InstallerKit test](#could-a-flyover-color-change-break-installerkit) and the other probes below to check the predictions.

| Mutation | Required observation |
| --- | --- |
| Add, redirect, rename or delete a root command, move it across the root boundary or toggle execute permission in either direction | Predict full validation each time. Repeat for a non-shell command such as [the web prototype rename](06a-command-ownership.md#which-command-runs-web-prototypes). Changing its private implementation alone should bypass only [this rule](#what-if-a-root-command-changes). |
| Installer CSS or template | Check the website, WebKit and both tool suites. Check the combined tree through the Pages suite. |
| Artwork supplied by a fictional installer app | Exercise the example producer and WebKit. Verify a missing declared image still fails. |
| Where’s real icon or an app registration absent from the current feed | Cover real registration validation, product and website consumers, including Where’s own app for its shipped files. Check the current example build still works without real registrations before ruling out WebKit. |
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

[08.4](08.4-test-inputs-and-commands.md#which-native-tests-can-see-the-original-edits) confirmed the [08.3 findings](08.3-repository-structure.md#does-this-change-the-two-versus-four-comparison) for [the original edits](08.1-estimate-savings.md#which-changes-are-we-comparing). [08.4a](08.4a-test-fixtures.md#outcome) completed [the remaining fixture work](README.md#q-97).

[08.7a](08.7a-ownership-validation.md#resume-point) is the current horizon. After that prerequisite, [08.8](08.8-native-resources.md#refinement-trigger-and-resume-point) can widen eligibility. Its [pinned comparisons](README.md#which-revisions-should-088-replay) include #893’s illustration. Then use [08.9](08.9-web-and-tool-checks.md) to measure which checks remain outside iOS. Include planning cost on both trees and the [root command costs](#what-if-a-root-command-changes) from 08.6.

Keep [08.10’s InstallerKit comparison](08.10-installer-consumers.md#refinement-trigger-and-resume-point) separate. Use [the iOS measurements](08.6-ios-selection.md#outcome) to revisit [Q-14](README.md#questions-and-resolutions). Keep [the reader added on the target](08.5-native-selection.md#3-which-mistakes-did-the-controls-expose) as a control.

During an approved prediction trial, replay the **same** inputs with the simplest command that runs the whole family and with an existing runner. Keep existing obligations in force and use an explicit full control on the same input. Count installation, declaration upkeep, special cases, Mac allocations, transfer time and end-to-end cost. Reject a candidate on any missed required consumer. Cut scope if another parser or provider-specific discovery service appears.

For any **additional** class of skips, [Q-89](README.md#q-89) still requires separate approval after reviewing cost and correctness. Keep [daily full coverage of main](08.7-main-validation.md#when-can-the-daily-run-be-skipped) and full manual validation as controls and preserve an immediate return to full.

[US-01–05 and R-01, R-05–07, R-09–12, R-15–16 and R-21–30](README.md#requirements) apply. [X-01–03](README.md#not-required-and-explicitly-avoided) apply to the reset. The wider trial remains unstarted.
