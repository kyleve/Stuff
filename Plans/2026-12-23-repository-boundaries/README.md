# Repository boundaries and test coverage

**Build what the change can reach.** [08.6](08.6-ios-selection.md) introduced iOS selection for PRs. [08.7](08.7-main-validation.md) applies the same rule on main and checks the whole revision daily when needed. Uncertain inputs keep the full build. Every validation still runs all checks outside iOS.

We started by running everything to get room to simplify the dependencies. [04](04-tools-and-delivery.md) broke a cycle between Python files. [04.1](04.1-python-boundaries.md#where-was-the-cycle) found one between two whole packages. [04.2](04.2-python-fixtures.md) removed the two-way dependency and put both cycle checks in lint. [04a](04a-signing-and-publication.md#which-imports-disappeared) removed a one-way dependency the cycle checks allowed. The download command used to import the GitHub uploader through the signing worker.

Changing one Flyover color broke a [temporary installer reader on the target branch](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped). Changing a real Swift fixture broke a Flyover website test. [Turbo missed both](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency) until we provided the missing inputs. A skipped test cannot tell us what it was about to read.

- [01 · Run every test](01-run-every-test.md) describes validation on the stack base.
- [02 · Test module boundaries](02-boundary-trials.md) links the [inventory](inventory.md), [reproduction steps](experiments.md) and [tool comparison](research.md).
- [02a · Normalize the layout](02a-normalize-layout.md) delivers the agreed subset of [#818](https://github.com/kyleve/Stuff/pull/818) in [#820](https://github.com/kyleve/Stuff/pull/820). [03 · Installer handoff](03-installer-handoff.md) is complete in the same PR.
- [03a · Flyover trial](03a-flyover-trial.md) reused one Where export in two Linux viewers. The [results](03a-flyover-trial.md#what-to-keep) support a dedicated capture scheme and the existing Python modules.

## Planning checkpoint

**December 31, 2026.** The owner approved [08.7a](08.7a-ownership-validation.md) for implementation in [#896](https://github.com/kyleve/Stuff/pull/896). [The completed checks](08.7a-ownership-validation.md#execution-record) accounted for all 44 paths with no exceptions. The staged check added about a tenth of a second. All three selection requests stayed identical. After merge, await the owner’s request for [08.8](08.8-native-resources.md#refinement-trigger-and-resume-point).

### Earlier checkpoints

**December 31, 2026.** The owner requested [08.8 refinement](https://github.com/kyleve/Stuff/blob/040e7f46ef69448a2e8814f577cab040c6286479/Plans/2026-12-23-repository-boundaries/08.8-native-resources.md) on [#896](https://github.com/kyleve/Stuff/pull/896). The [reviewed plan](#reviewing-native-resource-ownership) is ready. It includes [ordinary Apple documentation](#q-114) and [activation after local proof](#q-115). No selector change yet. When implementation is requested, start with [the folder check](https://github.com/kyleve/Stuff/blob/040e7f46ef69448a2e8814f577cab040c6286479/Plans/2026-12-23-repository-boundaries/08.8-native-resources.md#1-check-folder-expansion-before-trusting-absence).

**December 31, 2026.** At the owner’s request, [#896](https://github.com/kyleve/Stuff/pull/896) records [three outlines](#q-111). We [replayed the two image cases](#which-images-do-native-targets-read) and [checked the first reduced PR](#what-did-the-markdown-only-run-cost). Next, discuss [08.8 · Native resources](08.8-native-resources.md#refinement-trigger-and-resume-point) and [Q-112](#q-112). No new skips or implementation requested.

**December 31, 2026.** [#885](https://github.com/kyleve/Stuff/pull/885) and [#890](https://github.com/kyleve/Stuff/pull/890) merged. At the owner’s request, the [remaining 08 outline](08-affected-checks.md#refinement-trigger-and-resume-point) now includes [#893’s PNG fallback](08-affected-checks.md#why-did-a-plan-illustration-trigger-full-ios) in the review of full iOS runs. Continue [checking adoption](#post-merge-cleanup-and-verification) and discuss further reductions before changing CI.

**December 30, 2026.** At the owner’s request, [08.7](08.7-main-validation.md#outcome) is delivered in [#890](https://github.com/kyleve/Stuff/pull/890) above [#885](https://github.com/kyleve/Stuff/pull/885). [Review](#reviewing-selection-on-main) covered both changes to the rollout. [Replaying 18 pushes](08.7-main-validation.md#what-would-the-last-18-pushes-have-cost) projects $30.32 lower compute spend including two full daily runs. Check [adoption](#post-merge-cleanup-and-verification) as the stack lands.

**December 30, 2026.** [#885](https://github.com/kyleve/Stuff/pull/885) enables [iOS selection](08.6-ios-selection.md#outcome) for bottom PRs with a verified main target. That PR itself runs full. [The matched WhereUI request](08.6-ios-selection.md#which-workers-should-run) took 13:12 and $3.42 on one Mac against 15:33 and $6.97 for full coverage. [The replay](08.6-ios-selection.md#what-could-the-20-revisions-have-saved) shows why the long-term saving depends on the mix of PRs and stale results. The [wider InstallerKit comparison](08-affected-checks.md#refinement-trigger-and-resume-point) remains an outline.

The [rollout checklist](#post-merge-cleanup-and-verification) still needs a real stack promotion and the first automatic Where publication after [the recovery](https://github.com/kyleve/Stuff/actions/runs/52500906306).

**December 29, 2026.** [#885](https://github.com/kyleve/Stuff/pull/885) delivered [08.5](08.5-native-selection.md#outcome) after [#883](https://github.com/kyleve/Stuff/pull/883) merged the plan. [Review](#reviewing-the-native-results) and [cleanup](08.5-native-selection.md#cleanup) are complete. The [small-run recommendation](#q-100) prompted [Q-101](#q-101). [The scheduling decision](#q-101) left [the cutoffs](#q-102) open.

**December 29, 2026.** [#878](https://github.com/kyleve/Stuff/pull/878) delivered the [four original changes](08.4-test-inputs-and-commands.md#outcome) and [all three follow-up groups](08.4a-test-fixtures.md#outcome) requested after the [wider audit](08.3-repository-structure.md#follow-up--what-do-the-tests-read-before-they-need-it). [08](08-affected-checks.md#refinement-trigger-and-resume-point) remained an outline.

**December 29, 2026.** [08.3](08.3-repository-structure.md) is complete in [#878](https://github.com/kyleve/Stuff/pull/878). See the [inventory](inventory.md#december-29-inventory), [eight edits](08.3-repository-structure.md#where-did-each-edit-lead), [two local trials](08.3-repository-structure.md#what-did-the-two-local-trials-show) and [review](#reviewing-the-repository-layout-results).

**December 28, 2026.** At the owner’s request, [08.2](08.2-installer-configuration.md#outcome) is complete in [#862](https://github.com/kyleve/Stuff/pull/862). [Changing product inputs](08.2-installer-configuration.md#what-reached-each-consumer) no longer changes the shared WebKit examples. The public site still uses each product’s artwork. Full validation continues. Next, refine [08.3](08.3-repository-structure.md#refinement-trigger-and-resume-point) on request. It and [08](08-affected-checks.md) remain outlines.

The [reviewed results](#reviewing-the-savings-results) leave the time for a smaller run unknown. The owner will decide whether to [time WebKit and feed tests together versus all four InstallerKit bundles](08.1-estimate-savings.md#3-stop-for-discussion) and whether to try predicting checks.

**December 28, 2026.** At the owner’s request, [08.2](08.2-installer-configuration.md) is ready in [#862](https://github.com/kyleve/Stuff/pull/862) with a [short enrollment list](#q-92) and per-product settings. The [disposable trials](#can-the-installer-examples-stand-alone) and [reviews](#reviewing-the-installerkit-configuration-plan) are complete. Wait for an implementation request before [step 1](08.2-installer-configuration.md#1-check-the-real-products-and-pin-the-historical-feed). [08.3](08.3-repository-structure.md) and [08](08-affected-checks.md) remain outlines. Full validation continues.

**December 28, 2026.** The owner requested two outlines before [08](08-affected-checks.md) in [#862](https://github.com/kyleve/Stuff/pull/862). [08.2](08.2-installer-configuration.md) separates app configuration from InstallerKit and gives the web examples their own apps. [08.3](08.3-repository-structure.md) reviews the repository for similar dependencies. The [input comparison](#which-icons-do-the-installer-examples-check) and [outline reviews](#reviewing-installerkit-and-repository-ownership) are complete. The outlines left [registration discovery](#q-92) for refinement.

**December 28, 2026.** The owner requested the [offline estimate](08.1-estimate-savings.md#execution-record) after reviewing [#862](https://github.com/kyleve/Stuff/pull/862). 08.1 is complete. At the owner’s request, [08 now distinguishes dependencies, file matches and checks that always run](08-affected-checks.md#what-can-invalidate-a-check). It remains an outline. Full validation continues.

**December 28, 2026.** The owner installed Where Dev from [#859](https://github.com/kyleve/Stuff/pull/859). [06a.4](06a.4-agent-bootstrap.md#installing-and-retiring-a-pr-build) records the signed build, device install and channel retirement. At the owner’s request, we also closed [#814](https://github.com/kyleve/Stuff/pull/814) without merging and superseded the earlier [filtering rollout](../2026-12-21-shared-test-selection/03-verified-rollout.md#outcome) and [avoidance audit](../2026-12-22-repository-ownership/05-weekly-audit.md#outcome).

**Post-merge cleanup, December 28, 2026.** After [#820](https://github.com/kyleve/Stuff/pull/820) landed and [#855](https://github.com/kyleve/Stuff/pull/855) restored Pages, [#857](https://github.com/kyleve/Stuff/pull/857) removed the [temporary Ruby fallback](06a.5-ruby-scope.md#retiring-the-ruby-fallback). [Both Python signing checks passed on main](https://app.circleci.com/workflow/ee2ad3b3-f967-4d35-96a4-66161bc63a0e/job/7768af94-8f84-42e2-aec9-6f56bdc94fbd). [07a](07a-ci-migration.md#after-the-switch) records the first main run, ordinary PR and upper lint result.

**[07a · Full validation on CircleCI](07a-ci-migration.md#outcome).** The owner requested the [reviewed migration](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Plans/2026-12-23-repository-boundaries/07a-ci-migration.md). Both layouts passed on [one merge](07a-ci-migration.md#comparison-on-820). [#820](https://github.com/kyleve/Stuff/pull/820) records the final PR and manual results, [Q-87’s allowance](#q-87) and the switch before merge.

**[07 · Choose the full validation layout](07-circleci-macos.md#outcome) is complete.** December 28, 2026. The owner requested the decision on [#820](https://github.com/kyleve/Stuff/pull/820) and chose Fast, CircleCI for all validation and bottom-up merges. [Q-44](#questions-and-resolutions) is closed after [review](#reviewing-the-full-validation-layout). Discuss the [07a rehearsal](07a-ci-migration.md#refinement-trigger-and-resume-point) next. No migration or settings change was requested. The full PR check in [Q-13](#questions-and-resolutions) must be proved before switching. [Q-86](#q-86) later moved the live promotion check after the switch.

**[07.4 · Fast and Eco](07.4-ci-modes.md#outcome) is complete.** December 28, 2026. The owner requested the [reviewed local experiment](#reviewing-the-eco-decision) on [#820](https://github.com/kyleve/Stuff/pull/820). The [results](ci-schedule-results.md) and [review](#reviewing-the-schedule-results) support one schedule. Next, discuss the four investigations together for the [07 decision](07-circleci-macos.md#refinement-trigger-and-resume-point). No live changes or paid trials.

**[07.3 · Compare CI layouts](07.3-ci-layouts.md#outcome) is complete.** December 27, 2026. The owner requested execution of the [reviewed plan](#reviewing-the-ci-layout-comparison) on [#820](https://github.com/kyleve/Stuff/pull/820). The [six trials](ci-layout-results.md) and [review](#reviewing-the-measured-ci-layouts) support using the direct Mac move as a baseline. [07.4](07.4-ci-modes.md#refinement-trigger-and-resume-point) is next for discussion. Live checks stay in place.

**[07.2 · Test performance](07.2-test-performance.md#outcome) is complete.** December 27, 2026. The owner requested [a conclusion without a prototype](#q-80). The [two full PR runs](ci-observations.md#did-the-same-tests-finish-last-on-the-repeat) took 15:23 and 14:38. Neither the long unit test nor repeated image work offered a credible, safe 30-second saving. [Review and verification](#reviewing-the-test-performance-decision) are recorded on [#820](https://github.com/kyleve/Stuff/pull/820). [07.3](07.3-ci-layouts.md) was the next outline for discussion.

**[07.1 · Measure CI](07.1-measure-ci.md#outcome) is complete.** December 27, 2026. The owner asked to measure the rewritten suites after merging only [#819](https://github.com/kyleve/Stuff/pull/819). The [first full run](ci-observations.md#how-long-did-the-first-full-run-of-820-take) of [#820](https://github.com/kyleve/Stuff/pull/820) against `main` passed in **15:23**. The [26 earlier events](#what-can-we-learn-before-the-stack-lands) stay separate. Look at the slowest snapshot worker before profiling the calendar test. [07.2](07.2-test-performance.md) was an outline at that point.

**[06b · Web tooling](06b-web-tooling.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. The owner requested implementation after [the editor decision](#q-59). The [execution record](06b-web-tooling.md#execution-record) and [review](#reviewing-the-web-tooling-delivery) cover all four steps. Next, refine [07 · CI layout comparison](07-circleci-macos.md#refinement-trigger-and-resume-point) before changing jobs.

**[06a.5 · Ruby scope](06a.5-ruby-scope.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. [The general suite](06a.5-ruby-scope.md#4-fastlane-and-general-discovery) runs without Ruby on Mac and Linux. Ruby belongs to Fastlane, its checks and [main’s temporary preflight](06a.5-ruby-scope.md#when-can-the-ruby-preflight-go). Next, refine [06b · Web tooling](06b-web-tooling.md#refinement-trigger-and-resume-point) before comparing [CI layouts](07-circleci-macos.md).

**[06a.4 · Checkout setup and agent tools](06a.4-agent-bootstrap.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. The owner requested [both steps](#q-75) after [proposal review](#reviewing-checkout-setup-and-agent-tools). The [execution record](06a.4-agent-bootstrap.md#execution-record) covers both platforms, recovery and remaining Linux limits. The [delivery review](#reviewing-the-checkout-delivery) covers the handoffs. Refine [06a.5](06a.5-ruby-scope.md#refinement-trigger-and-resume-point) next. No later implementation was requested.

**[06a.3 · Python tools](06a.3-python-tools.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. The owner requested all four steps after [proposal review](#reviewing-the-python-tools-proposal) and [decisions Q-67–70](#questions-and-resolutions). The [execution record](06a.3-python-tools.md#execution-record) links the commits and checks. The [delivery review](#reviewing-the-python-tools-delivery) covers the shared dependencies and remaining limits. [06a.4 · Agent bootstrap](06a.4-agent-bootstrap.md#refinement-trigger-and-resume-point) remains an outline for discussion. Its first question is how to validate YAML on a fresh checkout.

**[06a.3 · Python tools](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Plans/2026-12-23-repository-boundaries/06a.3-python-tools.md) was ready for discussion in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. [The proposal review](#reviewing-the-python-tools-proposal) covered the four command migrations and their independent test responsibilities.

**[06a.2 · Signing operations](06a.2-signing-operations.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. The owner requested both steps after [proposal review](#reviewing-signing-operations) and chose [pinned signing with independent cleanup](06a.2-signing-operations.md#which-python-starts-signing) during execution. [Delivery review](#reviewing-the-signing-delivery) and [verification](06a.2-signing-operations.md#progress-and-execution-record) cover both commits. The stack remains open. [06a.3 · Python tools](06a.3-python-tools.md#refinement-trigger-and-resume-point) is next for refinement. No later implementation has been requested.

**[06a.2 · Signing operations](https://github.com/kyleve/Stuff/blob/f2703da5b8c84a939b70a0d563553634d3844ec1/Plans/2026-12-23-repository-boundaries/06a.2-signing-operations.md) was ready for discussion in [#820](https://github.com/kyleve/Stuff/pull/820).** The owner requested refinement on December 27, 2026 after [06a.1](06a.1-fastlane-gem.md#outcome). The [command](#can-setup-stop-launching-itself) and [cleanup trials](#can-a-failed-archive-clean-up-without-bundler) and [both reviews](#reviewing-signing-operations) are complete. Discuss the [two steps](06a.2-signing-operations.md#review-focus) before implementation. Later phases remain outlines.

**[06a.1 · Fastlane](06a.1-fastlane-gem.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. The owner requested the three steps after [proposal review](#reviewing-the-fastlane-proposal). [Delivery review](#reviewing-the-fastlane-delivery) and [verification](06a.1-fastlane-gem.md#verification) cover the result. The stack remains open. [06a.2 · Signing operations](06a.2-signing-operations.md) is next for refinement. Later phases remain outlines. No further implementation has been requested.

**[06a · Command ownership](06a-command-ownership.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 27, 2026. The owner requested the eight steps after the [command](#reviewing-the-command-split) and [Ruby](#reviewing-the-ruby-boundary) reviews. [Delivery review](#reviewing-the-command-delivery) and [verification](06a-command-ownership.md#final-verification) cover the implementation. The stack remains open. [06a.1 · Fastlane](https://github.com/kyleve/Stuff/blob/d1b5b3303b247f76fd61ac29af6bd5c50c7aa030/Plans/2026-12-23-repository-boundaries/06a.1-fastlane-gem.md) is next for refinement. [06b · Web tooling](06b-web-tooling.md) can be refined independently. No later implementation has been requested.

**[06a · Command ownership](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Plans/2026-12-23-repository-boundaries/06a-command-ownership.md) was ready for discussion in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested investigation and a plan. [Review](#reviewing-the-ruby-boundary) covered the [Fastlane trial](#what-did-the-fastlane-gem-prove) and [five migration outlines](#where-should-ruby-stop). [06b](06b-web-tooling.md) can follow 06a independently. Compare CI layouts after both paths finish. [Q-62](#questions-and-resolutions) leaves YAML delivery for 06a.4. [Discuss 06a](06a-command-ownership.md#refinement-trigger-and-resume-point) before implementation. No production work started on these changes.

**[06a · Command ownership](https://github.com/kyleve/Stuff/blob/7bd894335a50efdc5ac124c0eeb2057cf80a6ff6/Plans/2026-12-23-repository-boundaries/06a-command-ownership.md) was ready for discussion in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. [Review](#reviewing-the-command-split) covered [explicit lint](06a-command-ownership.md#what-should-lint-check), focused tests, Flyover, reporting, Ruby and [the web launcher rename](06a-command-ownership.md#which-command-runs-web-prototypes). The owner chose [managed editor previews](#can-a-product-share-the-server-without-using-the-prototype-command), a separate [06b outline](06b-web-tooling.md) before the CI redesign and [full validation for root command edits in 08](08-affected-checks.md#what-if-a-root-command-changes). [Q-59](#questions-and-resolutions) leaves the local browser test default for 06b.

**[06 · RegionKit](06-region-release.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested implementation of [the reviewed command and recovery plan](https://github.com/kyleve/Stuff/blob/8053f2701614ee0ac438be9aabd6f51fd0686bd0/Plans/2026-12-23-repository-boundaries/06-region-release.md). All 386 shipped files matched. [Verification and limits](06-region-release.md#progress-and-execution-record) include the missing raw North American downloads. [06a · Command ownership](06a-command-ownership.md#refinement-trigger-and-resume-point) remained next for refinement.

**[06 · RegionKit](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06-region-release.md) was ready for discussion.** December 26, 2026. The owner chose Python for the whole offline build, indexed drawings and no in-app regeneration. [The trial](#can-python-generate-all-the-outlines) reproduced all 386 files. [Review](#reviewing-the-python-rewrite) closed Q-12, Q-27 and Q-46–48. The Ruby check moved to [06a](06a-command-ownership.md). That revision retained the five command modes.

**[06 · RegionKit](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md) was ready for discussion in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested refinement after [05.2](05.2-offline-assembly.md#outcome). [Local trials](#what-does-a-region-edit-change) and [review](#reviewing-the-regionkit-plan) closed [Q-12, Q-27 and Q-45](#questions-and-resolutions). That review covered [the proposal](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md#review-focus). [Implementation](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md#refinement-trigger-and-resume-point) was deferred.

**[05.2 · Offline assembly](05.2-offline-assembly.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested implementation after [review](#reviewing-offline-assembly). [Delivery review](#reviewing-the-offline-assembly-delivery) and [verification](05.2-offline-assembly.md#progress-and-execution-record) cover the finished workflow. No phase is executing. [06 · RegionKit](06-region-release.md#refinement-trigger-and-resume-point) was next for discussion. All five remaining phases still needed refinement.

**[05.2 · Offline assembly](05.2-offline-assembly.md) is ready for discussion in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested refinement and review first under [Q-32](#questions-and-resolutions). [The trial](#can-pages-replace-one-site-without-running-a-builder) reproduced the complete site offline. [Review](#reviewing-offline-assembly) covered membership, the final catalog read and recovery. Discuss [the three choices](05.2-offline-assembly.md#review-focus) before implementation. [05.1](05.1-installer-and-editor.md#outcome) remains the latest implementation. [Resume here](05.2-offline-assembly.md#refinement-trigger-and-resume-point) after an execution request.

**[07 · CI design](07-circleci-macos.md) and [07a · Migration](07a-ci-migration.md) are reviewed outlines in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner endorsed [the grouping principle](#how-should-we-group-ci-checks). [Review](#reviewing-the-ci-split) covered both outlines and their impact on 05.2, 06a and 08. The job layout and provider checks remain open under [Q-44 and Q-13](#questions-and-resolutions). No CI or settings change. Discuss [05.2 · Offline assembly](05.2-offline-assembly.md#refinement-trigger-and-resume-point) next. Execution awaits a new request.

**[06a · Command ownership](06a-command-ownership.md) is a reviewed outline in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested a planning update between 06 and 07. [Review](#reviewing-command-ownership) covered the rule and its use in 07 and 08. Decide the scope of focused local requests during [06a refinement](06a-command-ownership.md#refinement-trigger-and-resume-point) under Q-42. No implementation was requested. [05.2](05.2-offline-assembly.md#refinement-trigger-and-resume-point) remained next for discussion.

[05.1 · InstallerKit and Station Type](05.1-installer-and-editor.md#outcome) is complete on [#820](https://github.com/kyleve/Stuff/pull/820). December 26, 2026. The owner requested implementation after [plan review](#reviewing-the-installer-and-editor-plan). Each product now builds and checks its own files. The workflow still uploads one tree. The [delivery review](#reviewing-the-installer-and-editor-delivery) covers verification and limits. [05.2](05.2-offline-assembly.md#refinement-trigger-and-resume-point) remained an outline.

**[05 · Flyover](05-flyover-and-pages.md#outcome) is complete in [#820](https://github.com/kyleve/Stuff/pull/820).** December 26, 2026. The owner requested implementation after the [whole-site review](#reviewing-the-whole-site-refresh). A clean Mac recorded Where without web tools. Two Linux viewers reused that capture. A combined build kept all installer and editor files intact. [Execution and limits](05-flyover-and-pages.md#execution-record) cover the simulated release and the live checks still needed at rollout. No live publication.

The owner withdrew the proposed image trial and paused for review of [Phase 05](https://github.com/kyleve/Stuff/compare/7b77d3afaa0dd5d79ba078e8c7a6369673c97206...f65f0d537be82030f8fbb1785e16fd63f6878598). The [measurements](experiments.md#would-jpeg-shrink-flyover) remain available.

**One complete Pages refresh.** December 26, 2026. The owner chose [independent builders and a shared deployment](#why-publish-everything-together). The [timings and retry trial](experiments.md#what-did-the-pages-workflow-spend-time-on) and [reviews](#reviewing-the-whole-site-refresh) are complete. [05a](05a-pages-deployment.md) is superseded. [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point) was ready pending an implementation request.

**One owner for every published file.** December 26, 2026. The owner approved the [release unit principle](#what-can-ship-independently). The [comparisons](experiments.md#pages-release-units) and [reviews](#reviewing-release-units) for Q-36–38 are complete. [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point) was ready pending an implementation request. The later phases were outlines.

**One Flyover site per registered app.** December 26, 2026. The owner chose a shared Mac and separate app releases. [05](05-flyover-and-pages.md#what-if-only-where-succeeds) covers recording, capture publication and website builds. At that point [05a](https://github.com/kyleve/Stuff/blob/91d132a9121574e59c9676a00b44fd33b6235f49/Plans/2026-12-23-repository-boundaries/05a-pages-deployment.md) proposed deploying each finished site independently. The [two-app trial](#can-where-publish-if-mr-review-fails) and [reviews](#independent-flyover-sites) are complete. [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point) was ready pending an implementation request.

December 26, 2026. The owner requested [research](#what-does-a-flyover-archive-prove) and discussion before implementation. After the [first review](#planning-the-flyover-handoff), the owner accepted retries inside one job. The [first retry review](#retrying-a-failed-capture) covered a whole batch. The [per-app review](#independent-flyover-sites) supersedes that policy.

December 26, 2026. At the owner’s request, we [retired redundant tests after 04a](#retiring-probes-after-04a). At that point the five remaining phases adopted R-12 to [decide which checks to keep](#which-checks-should-survive-a-trial). [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point) was an outline awaiting [Q-11](#questions-and-resolutions).

December 25, 2026. The owner requested a refresh against [main at `3e223343a`](https://github.com/kyleve/Stuff/commit/3e223343afbcef56e9cabac7b5902b62820598c4). [The base plan](https://github.com/kyleve/Stuff/blob/6288e380c5f713a219f5aa8ebfc19311e94ea43a/Plans/2026-12-23-repository-boundaries/README.md) describes the original eight phases. On [#820](https://github.com/kyleve/Stuff/pull/820), the summaries cover nine completed phases and five outlines. The refresh keeps their decisions, dependencies and status intact. The next decision is still which Flyover captures to support in [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point). No new phase has started.

December 23, 2026. [#819](https://github.com/kyleve/Stuff/pull/819) at `6abeb1217` was the unmerged stack base. [01](01-run-every-test.md#hosted-verification) and [02](02-boundary-trials.md#progress-and-execution-record) are complete. This series follows [STU-407](https://linear.app/kve/issue/STU-407), [the earlier ownership plan](../2026-12-22-repository-ownership/README.md) and [#814](https://github.com/kyleve/Stuff/pull/814).

After the [layout trial](#research-and-evidence), the owner requested a separate stack step above #819. [02a](02a-normalize-layout.md#resume-point) is complete in [#820](https://github.com/kyleve/Stuff/pull/820). Both PRs remain open.

December 23, 2026. The owner requested a plan revision and consistency review after the InstallerKit and Pages trials. The [review](#installerkit-and-pages) closed the caller question and integrated the decisions on independent products and one deployment queue. The [remaining questions](#questions-and-resolutions) affect later outlines.

December 23. [03](03-installer-handoff.md#progress-and-execution-record) is complete in [#820](https://github.com/kyleve/Stuff/pull/820). The [reassessment](03-installer-handoff.md#decision-after-the-trial) weighs the extra tooling against the failures it caught. Signing authority, Pages deployment and the run-all policy are unchanged.

December 23. The owner authorized only [03a](03a-flyover-trial.md#progress-and-resume-point) after the InstallerKit handoff. [#820](https://github.com/kyleve/Stuff/pull/820) now contains the [reviewed evidence](https://github.com/kyleve/Stuff/commit/a579023da3e66eec7a8d894ed86b1cd266ce8b73). The prototype is gone.

December 25. The owner requested the [dependency rule](#does-this-dependency-need-to-exist) and a narrow proposal after 03a. [Review](#removing-unnecessary-dependencies) closed [Q-23](#questions-and-resolutions).

December 25. The owner asked to reconsider [04 and 04a](#why-start-with-the-catalog) before implementation. [Review and offline trials](#reviewing-the-receipt) closed Q-24.

December 25. The owner authorized [04 only](04-tools-and-delivery.md#progress-and-execution-record) under [the reviewed plan](https://github.com/kyleve/Stuff/commit/d8e56953f7b2b3ec195ae0a2a1eab7af7e59c735). The [verified implementation](https://github.com/kyleve/Stuff/commit/b7fa565cf8e9b563823e9d26036cd0013294b6ed) is on [#820](https://github.com/kyleve/Stuff/pull/820) above the unchanged #819. Both PRs remain open.

December 25. The owner asked to finalize [04a](04a-signing-and-publication.md) after [04’s receipt test](04-tools-and-delivery.md#review-and-verification) passed. [Offline trials](#what-if-the-ipa-changes-during-the-pr-check) and [review](#verifying-one-signed-build) closed Q-25. That proposal was ready on [#820](https://github.com/kyleve/Stuff/pull/820). The [next experiment](04.1-python-boundaries.md) now precedes that implementation.

December 25. The owner requested the [04.1 trial](04.1-python-boundaries.md) before 04a. [Review](#python-trial-results) and publication of the [results](https://github.com/kyleve/Stuff/commit/293fe3ff3a39470996f668503b5b94e56033bdd0) are complete on [#820](https://github.com/kyleve/Stuff/pull/820). The owner selected [04.2](04.2-python-fixtures.md#progress-and-resume-point) next. The proposal was ready for a separate implementation request. [04a](04a-signing-and-publication.md#refinement-trigger-and-resume-point) returned to draft. Revisit Ruby under Q-27.

December 25. The owner requested execution of [04.2](04.2-python-fixtures.md) on [#820](https://github.com/kyleve/Stuff/pull/820) at [`48989b50e`](https://github.com/kyleve/Stuff/tree/48989b50efeb07640088869669599a1ea8805953). The baseline checks reproduced [04.1](04.1-python-boundaries.md). The [fixture move](https://github.com/kyleve/Stuff/commit/455af4b578f8a7b70f0159ca87e974ba8f85d907) and [cycle checks](https://github.com/kyleve/Stuff/commit/2184425783c7ee0f5c3ec463e68e59010905af9f) are complete. [Hosted lint](https://github.com/kyleve/Stuff/actions/runs/51880858865/job/160399633440) confirmed all 161 Python files. [04a](04a-signing-and-publication.md#refinement-trigger-and-resume-point) was the next draft. No further implementation was requested at that point.

December 25. The owner requested execution of [04a](04a-signing-and-publication.md#refinement-trigger-and-resume-point) on [#820 at `f97daa20b`](https://github.com/kyleve/Stuff/tree/f97daa20bd26713cc2f089ac7c13dc7db81155d8). [Implementation and verification](04a-signing-and-publication.md#outcome) are complete. [#819](https://github.com/kyleve/Stuff/pull/819) and [#820](https://github.com/kyleve/Stuff/pull/820) remain open. The next candidate is [05](05-flyover-and-pages.md#refinement-trigger-and-resume-point). Revisit Q-11 with retained Flyover exports before choosing the supported versions. No later phase has started.

## User stories

| ID | Who needs what |
| --- | --- |
| US-01 | A contributor can use a small explicit local scope, then rely on complete coverage when a PR reaches the bottom of a stack. |
| US-02 | An app or site maintainer can identify the producer, consumers, tests and release path of an output before changing it. |
| US-03 | A tools maintainer can add a package and prove its dependencies with its real runner, without teaching a classifier another language. |
| US-04 | A maintainer can refresh the whole Pages site from published inputs without rebuilding apps or recording screenshots. A failed website build leaves the last complete site available. |
| US-05 | A contributor waiting on one PR wants a fast answer. With several agents running, they may prefer a lower bill for the same checks. |

## Requirements

| ID | Required result | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | For the reset, delete automatic test selection, reuse and skipped-work evidence. Validate every ordinary bottom PR and main push including documentation. Keep basic upper checks and the explicit PR opt-out. | US-01 | [01](01-run-every-test.md). R-27 governs the later iOS rollout. |
| R-02 | Plain `./test` checks every model and runs all host, unit and snapshot tests. Named and filtered requests run the selected tests and their inputs. Keep artifact execution. Run lint explicitly, including all Bumper checks. | US-01 | [01](01-run-every-test.md), revised by [06a](06a-command-ownership.md#what-should-lint-check) and preserved in [06a.3](06a.3-python-tools.md) |
| R-03 | Keep signed publication separate. Plan an archive for every eligible app on main. Keep the existing validation providers in this step. | US-02 | [01](01-run-every-test.md), preserved by [04](04-tools-and-delivery.md), [04a](04a-signing-and-publication.md), [06a.1](06a.1-fastlane-gem.md), [06a.2](06a.2-signing-operations.md), [06a.4](06a.4-agent-bootstrap.md#when-can-a-pr-be-signed) and [06a.5](06a.5-ruby-scope.md#when-can-the-ruby-preflight-go) |
| R-04 | Inventory languages, products and responsibilities, including generators, checks, shared data, tools and publication. Compare real repositories and build tools. | US-02, US-03 | [02](02-boundary-trials.md) and [08.3 inventory refresh](inventory.md#december-29-inventory) |
| R-05 | Try local Python and Ruby packages and reproduce the missing stylesheet reader. Explain what simpler structure can prevent and where full coverage must remain. | US-03 | [02](02-boundary-trials.md) |
| R-06 | Design explicit boundaries for developer tooling, InstallerKit, Flyover and RegionKit. Plan moving the remaining Mac jobs to CircleCI and eventual test selection. | US-01–03 | [02](02-boundary-trials.md), [03a trial](03a-flyover-trial.md), [03–08](#execution-order-and-planning-horizon) |
| R-07 | Design for a small pinned bootstrap, an installer handoff first, then whole bundles, workspaces and package suites with uncertain consumers kept together. | US-01–03 | [03](03-installer-handoff.md), [03a](03a-flyover-trial.md), [04](04-tools-and-delivery.md), [04.2](04.2-python-fixtures.md), [04a](04a-signing-and-publication.md), [05](05-flyover-and-pages.md), [05.1](05.1-installer-and-editor.md), [06](06-region-release.md), [06a](06a-command-ownership.md), [06a.1–5](#where-should-ruby-stop), [06b](06b-web-tooling.md), [08.6](08.6-ios-selection.md), [08](08-affected-checks.md), [08.8](08.8-native-resources.md), [08.9](08.9-web-and-tool-checks.md), [08.10](08.10-installer-consumers.md) |
| R-08 | Make the app host and each private test helper easy to find without changing what builds, runs or ships. | US-01–03 | [02a](02a-normalize-layout.md) |
| R-09 | Keep the native updater scoped to its host and the web library open to all registered apps. Validate retained history, publish the feed, exact manifests and rendered pages together, and preserve existing URLs. | US-02, US-03 | [03](03-installer-handoff.md), [04](04-tools-and-delivery.md), [04a](04a-signing-and-publication.md), [05.1](05.1-installer-and-editor.md), [05.2](05.2-offline-assembly.md), [08](08-affected-checks.md) |
| R-10 | Build and check InstallerKit, Station Type and each Flyover app site as [release units](#what-can-ship-independently). Give each file one owner. Allow independent builds and local replacement. Build every required site afresh for deployment and verify the whole tree offline. Share one Mac job per main commit with at most one successful daily capture per app and commit. | US-04 | [05](05-flyover-and-pages.md), [05.1](05.1-installer-and-editor.md), [05.2](05.2-offline-assembly.md), [06a](06a-command-ownership.md#where-should-recording-start), [08](08-affected-checks.md) |
| R-11 | Queue the full refresh, read current inputs after waiting and publish one complete tree. Prevent retries from deploying or pruning with stale outputs. | US-04 | [05](05-flyover-and-pages.md), [05.1](05.1-installer-and-editor.md), [05.2](05.2-offline-assembly.md), [08](08-affected-checks.md) |
| R-12 | When removing a dependency, run the real consumer without it. Break a required input or restore the forbidden dependency and show the failure. [Decide which checks to keep](#which-checks-should-survive-a-trial) before closing the phase. | US-01–04 | [Every step from 04 through 08](#execution-order-and-planning-horizon) |
| R-13 | Keep binary publication and catalog changes independently testable. Choose release notes from accepted builds of the same app and channel. Progress and retirement need no binary. | US-02, US-03 | [04](04-tools-and-delivery.md), [04a](04a-signing-and-publication.md) |
| R-14 | Make Python public interfaces and new dependencies easy to review. Compare isolated installs and forbidden imports. Remove the shared fixture cycle and check cycles under Tools before 04a. Preserve pre-mise jobs and [cleanup](06a.2-signing-operations.md#which-python-starts-signing). Use pinned Python for signing commands and preparation. Enforce Python package boundaries in RegionKit. Check literal Ruby file cycles across the repository in 06a. Guard the gem’s imports and extend both Python checks as owners move. | US-02, US-03 | [04.1](04.1-python-boundaries.md), [04.2](04.2-python-fixtures.md), [04a](04a-signing-and-publication.md), [06](06-region-release.md), [06a](06a-command-ownership.md), [06a.1–5](#where-should-ruby-stop) |
| R-15 | Keep public commands thin. Let developers and CI run each independently selectable check through a private operation with an observable result. Preserve coverage when splitting commands. Rename `./prototype` to `./web-prototype` and [`./ide` to `./xcode`](#q-73). Keep other root entry points. Predict full validation for root command changes in 08. Keep recording independent of lint and the test wrapper. Isolate results by checkout. For flakiness reports, warn on partial evidence and preserve the previous report on no evidence. | US-01–03 | [06a](06a-command-ownership.md), [06a.2–5](#where-should-ruby-stop), [06b](06b-web-tooling.md), [07](07-circleci-macos.md), [07a](07a-ci-migration.md) and [08.6](08.6-ios-selection.md), [08](08-affected-checks.md) |
| R-16 | Compare full CI layouts on the same work. Preserve results, permissions and cost reporting across PRs and main. Move remaining Mac and Linux validation to CircleCI and isolate the effect from test selection. | US-01–04 | [05.2](05.2-offline-assembly.md), [06a](06a-command-ownership.md), [06a.3](06a.3-python-tools.md#which-checks-must-survive-each-move), [06a.5](06a.5-ruby-scope.md), [07](07-circleci-macos.md), [07a](07a-ci-migration.md), [08.6](08.6-ios-selection.md), [08](08-affected-checks.md) |
| R-17 | Use one local command with explicit actions. Generate the catalog and drawings offline in Python. Keep Swift loading them on demand and tracking independently. Refuse incomplete exports and stale candidates. Keep replay cache-only. Restart an interrupted installation only on request, from the verified saved files alone. | US-02, US-03 | [06](06-region-release.md) |
| R-18 | Require one explicit Astro project for a prototype. Give Station Type managed previews through its own workspace. Share preview machinery while each site owns the inputs and setup for its checks. | US-01–03 | [06a](06a-command-ownership.md#which-command-runs-web-prototypes), [06b](06b-web-tooling.md) |
| R-19 | Limit Ruby to the private Fastlane gem, its integration and checks. Move other Ruby commands, helpers and tests to Python. Preserve startup, signing authority, recovery and independently visible results. Finish tool and web changes before comparing full CI layouts. | US-01–03 | [06a.1–5](#where-should-ruby-stop), [07](07-circleci-macos.md), [07a](07a-ci-migration.md) |
| R-20 | Run `./setup` after cloning, including for agents. Keep skill installation out of mise, session startup and workspace generation. Mac setup must leave a generated workspace without opening Xcode. | US-01–03 | [06a.4](06a.4-agent-bootstrap.md) |
| R-21 | Measure wait and cost separately. Look for cheaper tests before adding orchestration. Favor [fast, simple full validation](#how-should-we-group-ci-checks). Evaluate a second schedule only for the same coverage. Keep its savings separate from test selection. | US-01, US-05 | [07.1](07.1-measure-ci.md), [07.2](07.2-test-performance.md), [07.3](07.3-ci-layouts.md), [07.4](07.4-ci-modes.md), [07](07-circleci-macos.md), [07a](07a-ci-migration.md), [08.6](08.6-ios-selection.md), [08](08-affected-checks.md) |
| R-22 | Separate repository settings, app registrations and InstallerKit’s implementation. Render fictional apps through the ordinary website pipeline. Validate all real registrations and their declared artwork separately. Preserve signing eligibility and published contracts. | US-02, US-03 | [08.2](08.2-installer-configuration.md), [08](08-affected-checks.md) |
| R-23 | Review ownership across the repository before predicting checks. Trace representative edits to real consumers. Justify prework by the dependency or duplicated app decision it removes and the behavior it preserves. | US-02, US-03 | [08.3](08.3-repository-structure.md), [08](08-affected-checks.md) |
| R-24 | Keep unrelated settings, assets and workflows out of test setup. Check real product wiring separately. Decide optional host coverage and the default Flyover export location once each. | US-01–03 | [08.4](08.4-test-inputs-and-commands.md) and [08.4a](08.4a-test-fixtures.md) |
| R-25 | Predict app builds and whole test bundles separately. Explain the diff and reasons on the target and merge. Distinguish broad impact, policy and missing information. Compare matched coverage, wait and compute before enabling any reduction. | US-01–03, US-05 | [08.5 · Native comparison](08.5-native-selection.md), [08.6 · iOS rollout](08.6-ios-selection.md), [08 · Cross-language checks](08-affected-checks.md), [08.8](08.8-native-resources.md), [08.9](08.9-web-and-tool-checks.md), [08.10](08.10-installer-consumers.md) |
| R-26 | Keep selection, scheduling and verification separate. Compare three iOS layouts on the same request. Changing the number of Macs must preserve the requested builds and tests and the evidence required to pass. | US-01, US-05 | [08.6 · History and layout choice](08.6-ios-selection.md#choose-among-measured-layouts), [08 · Scheduling](08-affected-checks.md#how-many-macs-should-run-the-same-request) |
| R-27 | For the first rollout, enable iOS reductions only on eligible bottom PRs. Preserve the required check and all non-iOS work. Prove zero builds explicitly. Keep uncertain work and manual runs full. R-28 updates main after 08.6. Restore full execution on demand. | US-01, US-05 | [08.6](08.6-ios-selection.md) |
| R-28 | Select iOS work on the entire main push and on the proposed bottom PR merge, without requiring previous success on main. Run all validation daily unless the exact revision already passed in full. | US-01, US-05 | [08.7](08.7-main-validation.md) |
| R-29 | Trust the producer’s actual declarations, including overly broad ones. Accept an absent native reader for [ordinary content](#q-114) only after checking all input paths on both sides. Keep the other checks. | US-01–03, US-05 | [08.8](08.8-native-resources.md) |
| R-30 | Catch visible ownership errors in the staged tree. Validate the proposed checkout independently of test selection. Limit exceptions to [specific defects](#q-118) and keep a local escape hatch. | US-01–03, US-05 | [08.7a](08.7a-ownership-validation.md), [08.8](08.8-native-resources.md) |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | No new skip decisions, production package conversions or repository moves in the base. | Assess them independently of the reset. |
| X-02 | No live signing, credentials, publication, branch protection edits or merges during verification. | Validation is independent of release authority. |
| X-03 | No requirement to retain old selector APIs, directory names or both tool languages. | Compatibility with the selector constrained #814. |

## Discovery

The former archive planner imported test selection. Test setup, native builds, web assignments and result verification all had their own views of what should run. Even a selected installer test could see old HTML through a separate input cache. The reset deletes those decisions, renders the fixture fresh and keeps the independent checks of what actually ran.

Before 04 the same problem appeared in release tooling. Removing `installable` must retire every app on that PR. The [distribution command](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_distribution.py#L444-L451) asked the feed client to do it. That [client](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_update_feed.py#L282-L303) reached back into the command to check the label, edited the catalog and requested a site build. [The writer](../../Tools/InstallerKit/catalog_writer.py) now checks the live PR. The same [manager](../../Tools/InstallerKit/catalog_manager.py) applies the rules for both commands.

[The earlier investigation](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/LESSONS.md) needed only 45 lines to walk a graph and check for cycles. Inferring its edges took most of the work. [The inventory](inventory.md#what-is-actually-tangled) shows two distinct changes. Removing the selector eliminated the 15-file Python cycle. Giving the catalog one owner removed the last pair of mutually importing Python commands. [#818](https://github.com/kyleve/Stuff/pull/818) breaks the RegionKit Ruby cycle, but its moves leave the Python cycles intact. Preserve useful moves separately, especially the shipping `App/` convention and the single-direction RegionKit launcher. Avoid a wholesale merge across deleted code.

Some dependencies survived 04. Adding a build stamp meant checking [the archive request](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/circleci_archive.py#L70-L84) and [the publisher](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/installer_distribution.py#L276-L290) separately. The signing worker also imported the GitHub uploader through the distribution command. Even a Flyover test loaded that code through a fixture. [04a](04a-signing-and-publication.md#which-checks-belong-together) gives the comparison one owner while keeping three independent checks.

After 05, dropping the [editor workspace](../../Web/SubwayMosaic/README.md) broke [the installer command](https://github.com/kyleve/Stuff/blob/23530e54b70ad0002c2c4d3b54b99e0491e08b1a/Tools/InstallerKit/installer_update_site.py). Dropping only its icon let the build succeed with a broken link. [05.1](05.1-installer-and-editor.md#what-would-a-broken-icon-do) gave Station Type its own builder and file checks. The products share a locked installation. Each builds without the other’s sources.

Before [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip), [omitting the macro command](#what-did-the-command-traces-show) would also have lost the attribution and backup tests. [Three independent steps](../../.circleci/continue.yml#L547-L562) now share a Mac. They can be requested separately even though skipping one alone would save no machine.

Before [06](06-region-release.md#why-change-the-whole-command), a North American replay started in Ruby, ran the converter in Python and returned to Ruby to encode the exact bytes it certified. Conversion and the offline build now share [one Python encoder](../../Apple/Apps/Where/RegionKit/Tools/tiny_wkb.py). Only conversion needs GIS libraries. Python builds the fixed outlines. Swift still simplifies geometry for the interactive map’s current zoom.

Before [06a.2](06a.2-signing-operations.md#why-did-setup-enter-the-command-twice), `./signing setup` called a Python helper that started `./signing refresh`. No Ruby or Python import cycle identified this. Setup and refresh now call the same [private launcher](../../Tools/InstallerKit/signing_lane.py). The [Fastlane trial](#what-did-the-fastlane-gem-prove) tested the narrower package boundary.

[PR #725](https://github.com/kyleve/Stuff/pull/725) put Mr Review’s images in the installer tool. [The web examples](#which-icons-do-the-installer-examples-check) still missed a broken Mr Review icon because none of them showed that app. [08.2](08.2-installer-configuration.md) checks every registered app directly and gives the shared examples their own data.

In [08.3](08.3-repository-structure.md#what-would-justify-more-prework) a registration edit broke a file test that never ran the Swift method. Moving an API in a fixture left both commands green even though one silently dropped coverage. A third dependency appears before tests run. [Importing a distribution test](08.3-repository-structure.md#why-can-an-unrelated-app-stop-test-discovery) reads every enrolled app’s settings.

[Where and Mr Review](#who-uses-the-two-app-icons) both supply website artwork. Where also bundles its primary icon. A directory rule for installer art could hide an actual app change, and an extension rule alone would miss [other ways into a test](#which-images-do-native-targets-read). [08.7a](08.7a-ownership-validation.md) first checks whether a resource declaration can silently lose a tracked file.

### When does a green PR describe the wrong work?

[07](07-circleci-macos.md#where-does-each-required-check-go) proposed replacing six results with one. Suppose a contributor runs the full suite manually on an upper PR. It passes. The PR then moves down the stack. If both routes share a workflow name, GitHub can show the manual pass on the PR head although it never tested the proposed merge. [07a](07a-ci-migration.md#what-happens-when-a-pr-moves-down-the-stack) separates the results while sharing the actual jobs.

## Shared decisions

**Consistent responsibilities across languages, with idiomatic structure within each language.** Give the shipping host a distinct `App/` directory alongside the product's modules. Keep a private test helper with its tests. Retain Swift's `Sources/` and the websites' `src/` and `tests/`. For an installable project use Python’s `src/<package>/` or Ruby’s `lib/`. The owner chose this sequence after comparing [the two layouts](#research-and-evidence) on December 23. A [checkout-only Python package](04.1-python-boundaries.md#what-should-the-reader-expose) can sit beside its callers. Apply [that choice to RegionKit](06-region-release.md#where-should-the-code-live) in Python. Enforce public interfaces and dependencies for that package. Keep the [Ruby cycle check](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands) with the remaining commands.

### Who owns a tool’s inputs?

**The tool owns the format and behavior. Each caller owns its choices. [Tests own their examples](../../.agents/references/test-design.md#which-data-should-a-test-use).** For [InstallerKit](08.2-installer-configuration.md), the root lists the [enrolled product directories](#q-92). Each product owns its identity, branding and signing settings. Use fictional app data to exercise the real renderer. Keep a separate check for the actual registrations. [08.3](08.3-repository-structure.md#what-would-adding-one-more-app-require) applies the same principle to Flyover.

### Does this dependency need to exist?

**Whenever we find ourselves adding a special case to represent a dependency, we should first investigate whether that dependency needs to exist.**

Trace an ordinary command from setup to the result someone uses. Ask what information its consumer actually needs. A Where capture needs a simulator. It built an unrelated installer fixture because a test scheme prepared both targets. Filtering the tests came too late. By contrast, Swift, Python and the viewer all check the [same manifest example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json). Changing that example really does concern all three.

- **Remove the unnecessary work at its source.** Use ordinary one-way imports within one tool. Pass verified files when producers can run independently. Require installation when it protects a real consumer. [03 and 03a](03a-flyover-trial.md#what-to-keep) justify keeping InstallerKit's installed package and using Flyover's existing modules.
- **Prove the difference.** Deny the unwanted input from setup through the real command. Break an input it still needs or restore the unwanted read and require a visible failure. Keep the smallest useful regression check with the owner. A successful isolated helper says little about its caller.
- **Keep the remaining dependencies visible.** Source imports and actual build inputs are distinct. A shared runner can schedule independent checks together. Permission to publish is a separate decision. Let the existing build or producer declare a real input. When readers cannot be bounded, run them together and explain why. Avoid a second list of paths for a selector.

### What can a selector request?

**Each check owns its inputs. The selector follows those definitions. CI decides where to run the work.** On December 29 the owner chose [native builds and tests first](#q-98). Being required to compile a shared library for one app does not make every other app a consumer of the edit. [08.5](08.5-native-selection.md#why-can-where-stay-out-of-a-mr-review-build) separates these two decisions.

**If a declaration includes too much, fix it at the producer.** An unused image still changes the bundle if the target copies it. Honor that dependency until the declaration changes. The owner confirmed this for [app artwork](#q-112) on December 31. Apply it to generated inputs too. Avoid exceptions in the selector for particular apps or filenames.

**A full test run cannot validate a missing dependency.** A misplaced Swift file can sit outside every target and never compile. [Fail validation](#q-116) for a broken declaration on the proposed revision. If valid inputs leave the comparison uncertain, run the full suite.

Aim to run everything on very few ordinary bottom PRs. [Explain the exceptions](08-affected-checks.md#what-can-invalidate-a-check) so a missing input can be fixed without weakening coverage. [Check the whole main tip daily when needed](08.7-main-validation.md#when-can-the-daily-run-be-skipped). Manual validation always runs in full. Changing a root command still [predicts full validation](08-affected-checks.md#what-if-a-root-command-changes).

[08.6](08.6-ios-selection.md) made the first exception to the reset. Determine the work before looking at cost. [Use recent reports](#q-107) to place it, then verify the result against that original request. Count [the planner](#q-104) even when the decision saves every iOS build. [08.8](08.8-native-resources.md) keeps the same separation.

**Every independently selectable check should also be independently executable.**

A check needs a way to run it and see its result without triggering unrelated work. One Mac can still run many checks and reuse a build. The selector should never have to know which extra checks a particular shell flag happens to start. Until they can run separately, keep them together.

The owner asked for thin root wrappers on December 26. A public command such as `./test` can offer convenient defaults by invoking private commands. Keep each decision with its owner and share lower-level work such as resolving the simulator. Apply the same rule to other shell tools when they combine responsibilities. [06a](06a-command-ownership.md#what-belongs-in-a-root-command) applies this to lint, recording, host checks and diagnostics.

**Separate validation from recording.** A Where rule failure should fail full validation even if nobody records that app. An unrelated violation should never stop a recording. [The proposed commands](06a-command-ownership.md#what-should-lint-check) keep all of Bumper in explicit lint. A job can call a single check without inheriting the local defaults.

### How should we group CI checks?

**Design checks around what needs to be verified. Group them into jobs around how efficiently and safely they can execute together.**

A check answers a question such as “Does the link from Flyover to the app library work?” A job runs one or more checks. It can use several machines, as the snapshot job does. One required result can depend on several jobs. For example, `Tool Tests` requires successful results from both repository tools and models.

On December 26 the owner endorsed comparing full CI layouts in [07](07-circleci-macos.md) before [07a](07a-ci-migration.md) implements the chosen one. The [previous outline](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Plans/2026-12-23-repository-boundaries/07-circleci-macos.md) started with destinations for today’s jobs. Mac validation belongs on CircleCI. The [subsequent decision](07-circleci-macos.md#decisions-and-revisions) covers the schedule and provider. Preserve the [event policy](01-run-every-test.md#how-it-works), coverage and separation of release authority throughout.

[05.2](05.2-offline-assembly.md#how-can-ci-check-the-whole-site) provides a standalone check of the combined tree. [06a](06a-command-ownership.md#what-belongs-in-a-root-command) separates commands. Neither decision requires a new machine or a new required status. [08](08-affected-checks.md#would-a-smaller-run-help) measures what skipping work could save beyond a better full run.

**Before building infrastructure to avoid expensive work, can we make that work unnecessary or substantially cheaper?**

On December 27 the owner opened the whole layout for reconsideration, including snapshot execution. Keep Mac validation on CircleCI as the destination. For blocking PRs aim for **under 15 minutes, ideally under 10 most of the time**. Optimize speed first, simplicity second. Treat $3 or less per run as a soft goal. Main and nonblocking validation may take longer. [The historical runs](#how-much-could-faster-snapshots-save-alone) show why worker cost and contributor wait need separate measurements.

[07.3](07.3-ci-layouts.md#outcome) compared [two worker splits after one build per run](#q-81) within the [trial budget](#q-82). Use the direct move as the [07.4 baseline](07.4-ci-modes.md#would-fewer-machines-suffice). The [Linux trial](ci-layout-results.md#can-one-result-cover-validation) kept [provider choice](#q-83) separate from the timed comparisons. Keep full results distinct from upper lint even at the same PR head.

The event determines coverage. A schedule determines where and when to run that work. [07.4](ci-schedule-results.md) compared [the direct move](#q-84) and a cheaper layout as single schedules first. Eco would slow a waiting PR. The [background savings](#q-85) fell short of the threshold for adding routing and retry rules.

On December 28 the owner chose **one Fast schedule and one validation provider**. Put Linux lint and TLA+ models on CircleCI alongside the Mac jobs. Keep the two Linux jobs independent. Merge from the bottom of the stack. An upper PR finishes lint but still owes full validation once promoted. The [result map](07-circleci-macos.md#where-does-each-required-check-go) covers the six existing requirements. [07a](07a-ci-migration.md#how-do-we-switch-required-checks) requires proof on #820 before an authorized change of protections. [Q-86](#q-86) places the first real promotion check after the switch. Signing, release automation and reporting keep their separate owners.

### Which checks should survive a trial?

**When a permanent architectural constraint replaces an experimental verification technique, retire the experiment.**

Before retiring a probe, name the failure it caught. Reintroduce it in a disposable copy and verify that the permanent check catches it for the right reason. Keep coverage for any distinct behavior the replacement cannot check. Record the result and its limits in the phase, then remove the redundant probe.

For example, [import lint](../../.importlinter) can reject a download helper that imports the signing worker, even in a function the tests never call. Rerunning the download suite with signing imports blocked adds little. Starting the command on system Python still matters because lint runs on a newer interpreter.

Test combinations where the decision lives. Keep a real handoff when it can reveal a different failure. For each lost reply, retry publication in a fresh job and check the remaining GitHub release writes. Once every retry produces the same receipt bytes as a clean publication, pass one recovered receipt to the catalog writer to verify the handoff.

### Which responsibilities belong together?

| Responsibility | Proposed owner and allowed direction |
| --- | --- |
| Values and formats | Pure libraries define identifiers, file formats and validation. No checkout search, deployment calls, secrets or test imports. |
| Products and producers | Swift targets, sites and private tool packages depend on those definitions. A producer accepts named inputs and emits a complete output. Runtime code consumes data without importing its generator. |
| Integration | Thin app hosts, command entry points and provider adapters compose libraries, supply files and own effects. Shared transport does not import product policy. |
| Checks | Unit suites import their owner. Integration checks consume real outputs. A consumer owns its tests and local fixtures. Put deliberately shared examples with the versioned contract. |
| Operations | CI chooses machines and assembles results. Trusted controllers independently decide eligibility, publish, recover or retire. No dependency from policy back into CI. |

Keep [SwiftPM](../../Package.swift), [Tuist](../../Workspace.swift) and [npm workspaces](../../package.json) as build owners. Keep transport free of product policy, reporting independent of publication and private helpers beside their tests. Keep the shell entry points small.

### Where should Ruby stop?

**Keep Ruby for the Fastlane integration and its tests. Move the remaining Ruby tools and their tests to Python, one owner at a time.** The owner chose this direction on December 26 ([Q-27, Q-60–61](#questions-and-resolutions)). It replaces the [earlier option](research.md#which-language-should-own-a-new-tool) of keeping Ruby wherever it already worked, including a potential shared file transaction gem.

| Step | Review this change independently |
| --- | --- |
| [06a.1 · Fastlane](06a.1-fastlane-gem.md) | A real local gem owns device registration, Match and Gym. Check the built package, its public imports and both unsigned controllers. |
| [06a.2 · Signing operations](06a.2-signing-operations.md) | Setup and refresh share one Python launcher. Keychain preparation and cleanup moved together in a separate change. |
| [06a.3 · Tools](06a.3-python-tools.md) | Read dependencies with SwiftPM. Verify a new backup in Where. Use the same Tuist settings for install and icon removal. Protect simulator claims and keep file replacement usable by agents. |
| [06a.4 · Checkout setup and agent tools](06a.4-agent-bootstrap.md) | Separate developer setup from workspace generation, then move skill installation and guidance checks to Python. |
| [06a.5 · Remaining Ruby calls](06a.5-ruby-scope.md) | [Separate Python and Fastlane suites](06a.5-ruby-scope.md#what-changes-for-a-contributor). Retain the import check without Bundler. Give the CI timeout to the existing process group owner. |

[06a](06a-command-ownership.md) still owns command responsibilities and literal Ruby cycle lint. It can finish before any port. A migration should remove a complete old call path. Avoid creating a package per file or keeping two implementations in sync after the last caller moves. Use [the trial rule](#which-checks-should-survive-a-trial) when carrying coverage over.

### Which tools need the parser?

**Install once during setup. Read through the prepared interpreter.** [06a.4](06a.4-agent-bootstrap.md#how-do-we-keep-checks-offline) introduces a checkout-local uv project at `Tools/Python`. Use it for agent validation and the ordinary tool suites. Keep link maintenance available with Git and Python alone. [The trials](#can-the-reader-run-without-writing) explain why the reader should never start a package manager.

Share the locked PyYAML dependency. Each consumer owns the meaning of its input. [06a.4](06a.4-agent-bootstrap.md#what-is-a-valid-skill) rejects aliases in skill metadata. [06a.5](06a.5-ruby-scope.md#which-calls-escape-a-file-inventory) accepts workflow aliases and keeps `on` as a key. [07](07-circleci-macos.md#which-checks-actually-require-a-mac) should count preparation where each check actually runs. No CI job needs a full developer setup.

### Who owns an installer release?

The app and the website answer different questions about the same release history. The app knows what is installed. The website shows the latest build of each active channel. The catalog records which releases are available, including when a replacement fails or a PR retires.

| Responsibility | Inputs and result |
| --- | --- |
| [Distribution policy](../../Tools/InstallerKit/distribution_policy.py) | Event, app registration and observed branch or PR state → request a build, retire a PR or do nothing. Trusted commands fetch facts and act on the result. |
| Builder and signer | Approved app, revision, channel and run identity → stamped IPA signed on [CircleCI](../../Tools/InstallerKit/circleci_archive.py). Check the registered product and any required signed entitlements before staging. |
| [Archive retrieval](../../Tools/InstallerKit/circleci_distribution.py) | Selected pipeline, successful job and expected artifact → downloaded IPA checked against the original request, or confirmed main supersession. |
| [Binary publisher](04a-signing-and-publication.md#which-bytes-reach-github) | Inspect the IPA again, recheck permission and publish those bytes through [GitHub Releases](../../Tools/InstallerKit/github_releases.py). Hand a receipt to the catalog after verifying the asset. |
| [Git history](../../Tools/InstallerKit/git_history.py) | Source revision and optional previous revision in a repository → commit IDs, subjects and evidence of incomplete or rewritten history. |
| [Catalog manager](../../Tools/InstallerKit/catalog_manager.py) | Current catalog and one authorized change → next catalog or stop. It selects the previous release for this app and channel. |
| [Catalog writer](../../Tools/InstallerKit/catalog_writer.py) | Load one revision, recheck live facts, apply the edit, save if changed and request Pages when needed. Recompute after a conflict. |
| Installation files | [03's producer](03-installer-handoff.md#one-catalog-two-outputs) validates retained history and emits public `updates.json` and an exact `.plist` manifest for every retained release on an active channel. |
| Website | The same catalog, registration and artwork → private `site.json` and images → [Astro](../../Web/InstallerKit/README.md) library, app and channel pages. Join the pages and installation files from one catalog revision. |
| Embedded updater | [InstallerKit](../../Apple/Shared/InstallerKit/README.md) reads the public feed. [InstallerKitUI](../../Apple/Shared/InstallerKitUI/README.md) shows builds of the host app. The host owns identity, branding and navigation. |
| Pages publisher | [Pages](../../Tools/Pages/stage.py) builds the installer, editor and selected viewers separately. [Offline assembly](../../Tools/Pages/assembly.py) checks their files and links together. [The workflow](../../.github/workflows/installer-pages.yml) rechecks the catalog before one upload. |

These are responsibilities. Several can share an ordinary module or run in the same CI job. Keep each rule in one place, give its callers only the inputs they need and test each handoff with a real producer output. A successful publication never authorizes skipping validation.

### What can ship independently?

**Every published file has one owner, and every release unit can be replaced without rebuilding unrelated units.** This is a property of the builders and [offline assembly](05.2-offline-assembly.md#what-defines-a-release-unit). For publication, we choose to run all the builders and deploy one complete site.

One Flyover site fits under one directory. An installer update [also changes files outside the app directory](experiments.md#which-files-change-with-a-where-build). Keep [one installer release](05.1-installer-and-editor.md#why-rebuild-the-whole-installer). Rendering all 921 pages [took about one second](experiments.md#how-expensive-is-a-full-installer-build) locally and requires no new signed binary.

### Why publish everything together?

On December 26 the owner chose [one queued refresh](05.2-offline-assembly.md#who-queues-the-refresh) in place of [independent site publication](05a-pages-deployment.md). The expensive work already produced the signed apps and screenshots. Pages reads the catalog and published captures. It never builds or signs an app or records a screen. A new viewer can ship with yesterday’s images.

The [capture ZIP and finished site](experiments.md#what-does-flyover-reuse-save) each compressed to about 425 MB for Where. The [five observed uploads](experiments.md#what-did-the-pages-workflow-spend-time-on) each contained the full site. Keeping finished websites elsewhere would add a second store and version tracking without avoiding that upload. We accept that a broken editor or viewer can delay an installer update, including removal of a retired build’s install links. Correct the problem and refresh from current inputs.

### Why start with the catalog?

Use the existing **publication receipt** as the boundary. It records which binary reached GitHub. It cannot decide what users can install. A retirement needs no receipt from a new build. A replacement whose upload succeeded can still fail its final PR check.

[04](04-tools-and-delivery.md#review-and-verification) proved the receiving side first. In a replay, the writer accepted the receipt while the label was present. It skipped the same receipt after the label disappeared. [04a](04a-signing-and-publication.md#recovery-and-handoff-results) exercised that same consumer with receipts recovered after three different interruptions.

The [earlier proposal](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/04-tools-and-delivery.md) would have removed seven imports but left catalog edits and retries together in a storage module. Phase 04 kept the import probes while the catalog rules moved and left signing for a separate review. After 04a we [reassessed those probes](#which-checks-should-survive-a-trial) against the permanent lint rules.

### What remains for InstallerKit?

[03](03-installer-handoff.md) separated the website inputs from the installation files. The [comparison](03a-flyover-trial.md#what-to-keep) supported a separate installer catalog package and ordinary Python modules for the Flyover viewer. The IPA reader has a different set of callers. The table tracks completed work and the remaining handoffs.

| Follow-up | Where it belongs | How to tell it helped |
| --- | --- | --- |
| Package cost reviewed | [03a · Flyover trial](03a-flyover-trial.md#what-to-keep) | Keep the installed catalog and pre-mise adapters. Passing the workspace directly preserved all 144 files with registered artwork. |
| Release catalog verified | [04 · Catalog changes](04-tools-and-delivery.md#review-and-verification) | A conflict forced a fresh comparison and approval. Retirement worked in memory. Each command ran with the other blocked. |
| Choose the Python interface | [04.1 · Package trial](04.1-python-boundaries.md#what-does-installation-add) | Both package layouts kept callers stable. An isolated installation exposed an undeclared import. |
| Separate fixtures and check cycles | [04.2 · Python fixtures](04.2-python-fixtures.md) | Keep both generator commands and compare their outputs. Verify lint sees each Python file under Tools. |
| Produce and publish the IPA | [04a · Signed builds](04a-signing-and-publication.md) | Verify the identity independently at staging, download and publication. Upload the checked bytes. Keep repository write access off the signer. |
| Separate website builds | [05.1 · Installer and editor](05.1-installer-and-editor.md#which-output-does-each-product-own) and [05.2 · Assembly](05.2-offline-assembly.md) | The installer builds when Station Type is broken. Flyover can build without an installer directory. The [current deployment](../../.github/workflows/installer-pages.yml) still requires all sites. |
| Separate app inputs from shared examples | [08.2 · Configuration and examples](08.2-installer-configuration.md#what-reached-each-consumer) | Changing Where’s icon leaves the example pages alone. Breaking an unpublished app’s declared artwork fails real validation. |

### Post-merge cleanup and verification

A phase can be complete on this stack while `main` still runs older code. On December 27, 2026, the owner asked to track those handoffs here.

**Record the removal condition for every temporary compatibility measure in the change that introduces it.** Add an unchecked item here, link the owning phase and say what to remove. Check off each item with a link to the run or commit that verifies it.

- [x] **[#819 merged](https://github.com/kyleve/Stuff/pull/819).** After resolving conflicts on #820, [Actions](https://github.com/kyleve/Stuff/actions/runs/52182580473) and [CircleCI](https://app.circleci.com/workflow/6d3ebe70-b142-4aff-9f97-d6837ea80c35) passed on `069538cc1` against `main`. This push leaves [promotion without a head change](07a-ci-migration.md#what-happens-when-a-pr-moves-down-the-stack) untested.
- [x] **[07a · Required check](07a-ci-migration.md#outcome).** After the [PR](https://github.com/kyleve/Stuff/runs/161926354636) and [manual](https://github.com/kyleve/Stuff/runs/161935483439) runs passed, the owner authorized replacing six requirements with `PR validation - 5f599fdc` from CircleCI app `18001`. [#820](https://github.com/kyleve/Stuff/pull/820) went from blocked to clean on the same merge. Other protections stayed unchanged.
- [x] **[#820 reached main](https://github.com/kyleve/Stuff/commit/940f7d1ae506c698501f86eb86686a0a706cf75b).** [Distribution](https://github.com/kyleve/Stuff/actions/runs/52361638473) automatically signed and [published Where](https://github.com/kyleve/Stuff/releases/tag/installer-where-main-52361638473-1), the only eligible app present.
- [x] **[07a · First main run](07a-ci-migration.md#after-the-switch).** All 11 [validation jobs](https://app.circleci.com/workflow/f7469b1a-ed14-4eda-a12b-0abe61bea04b) tested `940f7d1ae`. Each charge matched the job ID. Signing and Pages ran separately.
- [ ] **[07a · First real promotion](07a-ci-migration.md#what-if-promotion-changes-no-code).** [#836 passed both upper lint jobs](07a-ci-migration.md#after-the-switch) and stayed blocked. Verify an upper manual pass also leaves full validation outstanding. After the lower PR lands, match the new PR result to the promoted merge and both parents. Push again if needed. Pause merges if an old pass qualifies.
- [x] **[07a · Baseline for 08](08-affected-checks.md#would-a-smaller-run-help).** [#855](https://github.com/kyleve/Stuff/pull/855) records the first ordinary PR’s wait, work, job timings and charges. It ran once with the new requirements.
- [x] **[06a.4 · First installable PR using `./xcode`](06a.4-agent-bootstrap.md#installing-and-retiring-a-pr-build).** [Distribution](https://github.com/kyleve/Stuff/actions/runs/52373846338) built #859’s exact head. The owner installed it. [Pages](https://github.com/kyleve/Stuff/actions/runs/52376438061) retired just that channel after closure.
- [x] **First Pages deployment after #820.** [#855](https://github.com/kyleve/Stuff/pull/855) fixed tool lookup. [Run 5701](https://github.com/kyleve/Stuff/actions/runs/52366412192) built and deployed on attempt 1, beyond [run 5697](https://github.com/kyleve/Stuff/actions/runs/52269306453), the last pre-switch run. After [run 5703](https://github.com/kyleve/Stuff/actions/runs/52367668123) the live feed, three install links and manifest matched [the new IPA](https://github.com/kyleve/Stuff/releases/tag/installer-where-main-52366412367-1).
- [x] **[First Where capture](05-flyover-and-pages.md#what-happens-on-the-first-day).** On December 29, 2026, the [scheduled run](https://github.com/kyleve/Stuff/actions/runs/52491180651) recorded Where at `f35431217` but could not find its new draft in the release list. We verified the original ZIP against the receipt and attached it to the empty draft. [Recovery](https://github.com/kyleve/Stuff/actions/runs/52500906306) published [the capture](https://github.com/kyleve/Stuff/releases/tag/flyover-capture-where-f35431217f57b6ec4519486c2644e25d4ead6818) without another recording. After [Pages deployed](https://github.com/kyleve/Stuff/actions/runs/52501031239), we followed [the directory](https://kyleve.github.io/Stuff/flyover/) to [Where](https://kyleve.github.io/Stuff/flyover/where/). The live manifest matched the capture’s 64 screens and 458 screenshots. Both About images and all eight of their thumbnails matched byte for byte.
- [ ] **First automatic Where publication.** Once [the publisher](../../Tools/Flyover/flyover_releases.py) uses the returned draft ID on `main`, verify that the next scheduled run for a new commit publishes `capture.zip` and requests Pages without manual recovery. The scheduler skips commits it already reserved.
- [x] **[Retire the temporary Ruby preflight](06a.5-ruby-scope.md#retiring-the-ruby-fallback).** [Main](https://app.circleci.com/workflow/f7469b1a-ed14-4eda-a12b-0abe61bea04b/job/ebee1a52-bf61-4ec0-87a6-6ffe7eaa7f85) passed the Python check. [Removed the Ruby branch and transition fixtures](https://github.com/kyleve/Stuff/commit/4842d121d5a03975619e6830f9adb2427e30ae13). Both controllers still check the same unsigned source independently.
- [x] **[08.6 · First full push and promotion](08.6-ios-selection.md#5-rehearse-choose-layouts-and-activate).** [#885 on main](https://app.circleci.com/workflow/fbcfd995-7dc3-4051-86ab-855f75671e25) passed all 11 jobs and supplied a compatible timing report. After [upper lint](https://app.circleci.com/workflow/667b1344-1324-46a4-a822-aa05fd2b6616), #890 needed [fresh PR validation](https://app.circleci.com/workflow/507c47f7-7302-424b-a6cf-a1f63a73fada). Both full runs matched all 3,419 iOS results, including two skips.
- [x] **08.6 · First reduced PR.** [#893 ran full iOS](08-affected-checks.md#why-did-a-plan-illustration-trigger-full-ios). [The first revision of #896](#what-did-the-markdown-only-run-cost) passed with no iOS builds. It still used six Macs including planning.
- [ ] **[08.6 · First choice using history](08.6-ios-selection.md#keep-a-short-history-in-circleci).** Confirm cold-start behavior and read three compatible main reports back from CircleCI. On the next eligible choice compare the forecast, worker count, actual times, cost and coverage with the fixed fallback.
- [ ] **[08.7 · Selection on main](08.7-main-validation.md#recovery).** [#890 on main](https://app.circleci.com/workflow/f2d54e10-a0c7-4fa3-9804-71ff65be1c2a) passed all 11 jobs at `dd8493ab4` in 15:56 for $7.60. The daily coverage check accepted that exact revision locally. Still verify a selected push, both daily outcomes, combined charges and independence of the two Where builds.
- [ ] **[08.8 · First eligible change](08.8-native-resources.md#recovery).** After adoption, compare the pinned inputs, declared readers, requested and actual work, planner duration, end-to-end wait and credits on an ordinary change newly eligible for selection. Keep [the #893 estimate](#what-could-893-have-saved) separate.

## Research and evidence

### Which images do native targets read?

[One plan PNG](08-affected-checks.md#why-did-a-plan-illustration-trigger-full-ios) explained #893’s full iOS request. [#895](https://github.com/kyleve/Stuff/pull/895) exposed the same problem without a PNG edit. This was an upper PR. We replayed its [61 changes](https://github.com/kyleve/Stuff/compare/7588112abf81c67b3e943040077a279948fedf5c...d8633cfee96edc9f099198e9f59562d2bc06304f) locally with #890’s selector. The two trees match the actual stack parent `ace3593f0` and proposed merge `13ea03d40` byte for byte.

| Step with the same two revisions | Result |
| --- | --- |
| Apply [#890’s first check](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/CI/ios.py#L94-L109) | 18 JPEGs and two JSON files under `Web/SubwayMosaic/public/streets/` request full iOS before graph evaluation. |
| Evaluate both trees despite that result | No changed file had a modeled native reader on either side. [Selection](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/CI/ios.py#L128-L136) still requested full iOS for `nyc.json`. |
| Let just those 20 files use the existing site content rule in memory | The native inputs matched. Swift layout and implicit dependency checks passed. The selector requested zero iOS builds. |

The same proposed merge showed why an extension or folder alone cannot settle [Q-112](#q-112).

| Input inspected in the merge | Direct owner in the native graph |
| --- | --- |
| Where’s `AppIcon.png` | Where app through Tuist |
| `AppIconClassic.png` in the preview catalog | WhereUI library through SwiftPM |
| `about.Default_iPad.png` in `__Snapshots__` | WhereUI snapshot tests |
| Station Type’s `package.json` | `ToolsSnapshotTests` through the [InstallerKit fixture inputs](../../Tools/InstallerKit/Examples/fixture_files.py#L7-L29) |
| `angles.png` in Plans and `amsterdam-2005.jpg` on the site | None found |

The graph can identify a reader. Its silence alone cannot establish that every reader declared its inputs. We discarded the temporary rule. The replays did not measure savings or change web and tool coverage.

### What did the Markdown-only run cost?

On [#896’s first revision](https://github.com/kyleve/Stuff/commit/59456e7062ade3d166630a80521b35a71c1e7630), [setup](https://app.circleci.com/workflow/7c1220c9-7773-486c-a812-1b04b65a09d7) compared `dd8493ab4` with merge `09f407f57` while main was running. The local replay matched. Neither Markdown file had an iOS reader, native inputs matched and both Swift checks passed. The planner chose zero iOS build or test workers. [All seven other jobs and final verification](https://app.circleci.com/workflow/9fa0996b-7514-4c5d-be47-62753847cc9a) passed, as did the required PR check.

CircleCI used **3,735 credits ($2.24) in 9:27**, including 1:51 and 371 credits for the planning Mac. Five other Macs still ran. Matching job IDs to CircleCI Insights gave 1,342 credits for web tests and 1,046 for tool tests. [08.9](08.9-web-and-tool-checks.md) asks how much of that work is essential.

### Who uses the two app icons?

On December 31 we ran the [original input reader](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/Apple/ios_inputs.py#L468-L531) in a clean checkout of [main at `dd8493ab4`](https://github.com/kyleve/Stuff/tree/dd8493ab494204429142a4159b38497dc629e507). We varied one Git blob ID at a time in memory against that fixed graph. The last column shows the existing selector’s answer to one illustrative edit per row. These are local decisions. We did not modify icons or build an app.

| PNGs under `Apple/` | Count | Direct native owner | Current example |
| --- | ---: | --- | --- |
| Snapshot references | 1,002 | Five image test bundles | An About reference selected `WhereUISnapshotTests`. |
| App icons | 6 | [Where](../../Apps/Project.swift#L229-L230) | `AppIcon.png` selected Where and `WhereTests`. |
| Preview icons | 6 | [WhereUI](../../Package.swift#L256-L259) | `AppIconClassic.png` reached two apps, a test host and four test bundles. |
| Mr Review site artwork | 2 | None found | `Dapper.png` forced full iOS after evaluation. |

The [Where](../../Apple/Apps/Where/.installerkit/app.json) and [Mr Review](../../Apple/Apps/MrReview/.installerkit/app.json) registrations both supply artwork. The [registration test](../../Tools/InstallerKit/Tests/test_installer_apps.py#L30-L63) verified the website files byte for byte. Mr Review’s optional app source was absent. The plan must still handle a future native reader without changing the selector.

All 96 Markdown files under `Apple/`, including 52 agent guides and 34 READMEs, hit the early full rule. None had a native owner on this revision. In contrast, the [snapshot generator](../../Tools/InstallerKit/Examples/fixture_files.py#L7-L29) receives **every** file under `Web/InstallerKit`, including its README. Keep that real boundary until its producer changes it.

### When can an empty folder lookup be wrong?

On the planning Mac, a disposable directory contained one tracked path supplied to [the reader](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/Apple/ios_inputs.py#L365-L380), `Product/Resources/Examples/example.png`. The exact directory matched the file. `Product/resources` existed on disk too, yet yielded zero children because the Git prefix comparison is case sensitive. A checkout-root reference (`.`) also yielded zero. This exercised the lookup directly.

We repeated the filesystem check with a lowercased `__snapshots__` directory. The [spelling Swift uses](../../Apple/Shared/SnapshotKitTesting/Sources/SnapshotReferenceURL.swift#L18-L23) opened the same file, but the [Git name check](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/Apple/ios_inputs.py#L524-L531) missed the directory. All six declared snapshot roots and their current references matched on main. We found no such failure in the current exports. [08.7a checks the expansion](08.7a-ownership-validation.md#1-establish-ownership-from-the-existing-declarations) so a failed lookup cannot authorize an omission.

### Which files lack an iOS consumer?

On [the reviewed checkout](https://github.com/kyleve/Stuff/commit/040e7f46ef69448a2e8814f577cab040c6286479), we applied the [existing path policy](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/CI/ios.py#L55-L85) under `Apple/` and `Tools/SnapshotTests/`. We followed each candidate through [the evaluated graph](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/Apple/ios_inputs.py#L468-L531) to simulator products. **44 paths, including seven Swift files, reached none.** [An edit to one alone](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/CI/ios.py#L128-L136) requested full iOS. That tells us which test plan CI chooses. It cannot tell us whether the file belongs where it is.

| Paths | What owns them | How to check |
| ---: | --- | --- |
| 27 | RegionKit’s generator inputs and records | The module’s [tool data](../../Apple/Apps/Where/RegionKit/README.md#source-data-not-bundled) includes 21 Europe geometry files, five JSON files and a Python requirements file. They live under the module’s `Tools/`. [Region checks](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/.circleci/continue.yml#L519-L526) cover the generator. SwiftPM separately [copies the shipped resources](../../Package.swift#L178-L181). |
| 8 | InstallerKit’s product registrations | Follow [the enrollment list](../../.installerkit/apps.json) through [settings, signing and declared artwork](../../Tools/InstallerKit/installer_apps.py#L101-L134). Six settings files and two Mr Review icons have no simulator consumer. [Where’s icon](#who-uses-the-two-app-icons) also has an app reader and falls outside this count. |
| 4 | Periscope’s Mac tests | Keep [the SwiftPM test target](../../Package.swift#L286-L317) as the source owner. [The host job](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/.circleci/continue.yml#L552-L555) runs these tests separately. |
| 3 | CreditKit’s attribution inputs | [`./attribution --list`](../../Apple/Shared/CreditKit/Tools/command.py#L12-L37) identifies Where’s configuration. Its tool tests read [a sample Swift manifest](../../Apple/Shared/CreditKit/Tools/Tests/Host/test_manifest.py#L17) and [sample pins](../../Apple/Shared/CreditKit/Tools/Tests/Commands/test_attribution.py#L27) under `Tools/Tests/Fixtures/`. The sample manifest is test data. |
| 2 | A standalone benchmark | Ask SwiftPM for sources of [JournalBenchmark](../../Apple/Shared/Periscope/Prototypes/JournalBenchmark/Package.swift) with `swift package --package-path <package> describe --type json`. A `Prototypes/` path alone proves nothing. |

[08.7a verified the five groups](08.7a-ownership-validation.md#1-declared-inputs) without exceptions. Keep these counts as discovery evidence only. A new native reader always counts, even for a tool’s input.

### How much work belongs in pre-commit?

We compared two read-only probes on the same prepared Mac at [`040e7f46e`](https://github.com/kyleve/Stuff/commit/040e7f46ef69448a2e8814f577cab040c6286479). They measured different checks.

| Work | Local observation | What those probes excluded |
| --- | --- | --- |
| Read 5,334 index paths, load the staged test manifest and match native references against six declared roots | 48.56 ms median over nine runs, including Git and Python startup | The complete hook, exception handling and validation of suite membership |
| Evaluate [one native export](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/Apple/ios_inputs.py#L572-L599) with packages already available | 1.41–2.39 seconds over three runs for 3,391 input paths | A cold package install, added CI time and the complete validator |

The path probe used `git ls-files --cached -z`, `git show :Tests/Project.swift` and the [existing root reader](https://github.com/kyleve/Stuff/blob/b61bdc0567c7b39f4268c71f04118ba2fd06e68b/Tools/Testing/snapshot_shards.py#L51-L82) on staged text. All 1,026 native references matched. A separate check found neighboring suite files for all of them. We excluded 226 browser references. A neighboring file alone cannot prove that an active target compiles it.

In a temporary Git index, a reference outside the declared root failed the path check even after an unstaged repair to the manifest. Staging that repair and undoing it in the working tree passed. The wrong case for `__Snapshots__` failed. These probes used paths alone. See [the measured hook](08.7a-ownership-validation.md#2-staged-tree-and-exceptions) and [CI verification](08.7a-ownership-validation.md#3-required-ci-validation) for the final implementation.

### Which revisions should 08.8 replay?

Use the same pinned Git trees with the existing and proposed selectors. These [local replays](08.8-native-resources.md#how-do-we-compare-like-for-like) evaluate the iOS decision only. The first two predate the revised main policy. #895 was an upper PR.

| Input | Base → proposed merge | Current → intended iOS work |
| --- | --- | --- |
| [#893 · 49 files](08-affected-checks.md#why-did-a-plan-illustration-trigger-full-ios) | `de00f5117` → `ace3593f0` | Full for the plan PNG → zero builds |
| [#895 · 61 files](#which-images-do-native-targets-read) | `ace3593f0` → `13ea03d40` | Full for 20 public files → zero builds |
| [#896 · two plan pages](#what-did-the-markdown-only-run-cost) | `dd8493ab4` → `09f407f57` | Zero builds → zero builds |

If a temporary merge ref expires, the corresponding PR heads `7588112ab`, `d8633cfee` and `59456e706` have the same trees. Check the exact tree IDs below before substituting for local evidence. Never substitute a head for the pinned merge in CI.

| Merge | Git tree |
| --- | --- |
| `ace3593f0` | `6b1fe9168202621db65f92104b4313a950779124` |
| `13ea03d40` | `e3a9c7f74715d79de6bbadac145d4189a81fbe11` |
| `09f407f57` | `571b4c23fd33f26977f06e88687ef7a4290f6302` |

### What could #893 have saved?

We matched [setup](https://app.circleci.com/workflow/61586757-3c48-4215-b3aa-7f2ea8d7c130) and [validation](https://app.circleci.com/workflow/83537577-6a1c-474f-b474-709fe08da3e0) job IDs to CircleCI Insights. Of 12,015 credits, 8,682 went to iOS builds and tests, 43 to planning and 3,290 to all other jobs including verification. The last native worker finished 7:28 after the last retained job, web tests.

| Same #893 work outside iOS | Planning | End to end | Credits | Compute |
| --- | ---: | ---: | ---: | ---: |
| Observed full run | 0:13 | 15:03 | 12,015 | $7.21 |
| Estimate with [#896’s first planner](https://app.circleci.com/workflow/7c1220c9-7773-486c-a812-1b04b65a09d7) | 1:51 | 9:14 | 3,661 | $2.20 |
| Estimate with [#896’s second planner](https://app.circleci.com/workflow/772288c1-cbfb-4601-b9c6-f79d9fb04eba) | 1:29 | 8:52 | 3,588 | $2.15 |

The estimates remove native jobs, substitute the two observed planning durations and charges, and hold queueing, overlap and verification fixed. They use the [repository rate](../../Tools/Reports/ci_cost.py) and unrounded times. The planner now has to evaluate both trees. Six Macs would still run, including planning. Neither example measures a reduced #893 run. A [daily full run](08.7-main-validation.md#what-would-the-last-18-pushes-have-cost) may also be necessary after a selected main push.

[The second #896 run](https://app.circleci.com/workflow/ef3d9289-26f7-4297-9665-f9b80df5d7ea) compared `dd8493ab4` with `40bf46d3e` and passed with zero iOS builds. It took 9:16 for 3,658 credits ($2.19), including 298 for planning and 2,434 for web and tool tests.

### How do we know what landed and what ran?

On December 30, 2026, [CircleCI’s pipeline variables](https://circleci.com/docs/guides/orchestrate/pipeline-variables/) documented `pipeline.git.base_revision` for GitHub OAuth and Bitbucket Cloud. On our GitHub App [push 5181](https://app.circleci.com/workflow/5d400deb-7214-4289-b118-9864b4313feb), that value was null. [GitHub activity](https://docs.github.com/en/rest/repos/repos#list-repository-activities) gave the exact main transition from `8c6324afc` to `eba71a345`. All 18 sampled pushes matched the previous main tip. The API calls a PR merge `pr_merge`.

The public CircleCI v2 pipeline record for [schedule 5192](https://app.circleci.com/workflow/d85808d9-7128-4bf5-ad35-292952067cd9) omitted the push record’s `circleci.event_type`. The public `/pipeline/<id>/values` response supplied the actual event (`schedule` or `push`), repository, main branch, configuration ref, path and both full SHAs on both runs. Looking up `Daily Where Audiences - 5f599fdc` by exact check name with `filter=all` returned one completed success from app `18001` on the scheduled SHA. Its external workflow ID and link both matched that same run. [08.7](08.7-main-validation.md#when-can-the-daily-run-be-skipped) uses those fields and the verified workflow to check prior coverage. A passing focused run has insufficient coverage even when the worker names match.

The public Insights endpoint listed the same 18 main workflow IDs as the authenticated report. Use this potentially delayed index [only for timing samples](08.7-main-validation.md#implementation). Ask GitHub about the exact commit for the daily decision. Without that separation, delayed statistics could trigger another full run or conceal a newer failure.

### What can we measure before choosing workers?

On December 29 we retrieved each snapshot job with [`./circleci-artifacts`](../../circleci-artifacts) and read the corresponding `test-ios` job’s public CircleCI v2 `tests` response. Each of these full main runs had 3,326 unit records, two skipped, and three timing XML files. [The shard reader](../../Tools/Testing/snapshot_shards.py) found all 85 suites exactly once per run, no failures or skips. The unit columns below sum `run_time` for the logical bundle. Image columns sum JUnit seconds by suite within the bundle.

| Main workflow | WhereUITests · 834 cases | WhereUISnapshotTests · 76 suites | InstallerKitUITests · 13 cases | InstallerKitUISnapshotTests · 5 suites |
| --- | ---: | ---: | ---: | ---: |
| [`62bb8cd7d`](https://app.circleci.com/workflow/a74da0e2-b2d3-4cc9-8016-0bdb313e3021) | 175.7 s | 1,111.6 s | 1.3 s | 37.9 s |
| [`2e4b42494`](https://app.circleci.com/workflow/a7e87bba-1a69-4302-9a2e-29faae4a316c) | 170.3 s | 1,099.7 s | 1.5 s | 39.6 s |
| [`4a08e43a0`](https://app.circleci.com/workflow/0621471b-f848-4214-9037-3c87f595a780) | 165.3 s | 1,071.6 s | 1.5 s | 39.6 s |

Both examples contain two bundles. The median image workload differs by about **28 times**. Those seconds overlap across workers and exclude startup. They cannot predict PR latency alone. [08.6](08.6-ios-selection.md#keep-a-short-history-in-circleci) will record each full or selected run to compare estimates with actual worker times.

One successful bundle, `BroadwayCatalogTests`, totaled 0.000 s on all three runs. [Preserve evidence of execution](08.6-ios-selection.md#keep-a-short-history-in-circleci) independently of elapsed time. Using the first job start and last finish in the three job lists above, these runs took 846, 868 and 845 seconds respectively. That leaves only 32–55 seconds before 15 minutes, even without the initial queue. Measure the cost of planning on full fallbacks as well as on small runs.

For `62bb8cd7d`, unauthenticated GETs returned the workflow and all 11 jobs, 3,326 records from job 9561, six artifact listings from job 9562 and a readable XML file. One compact verifier artifact per run avoids downloading a megabyte of case results for each sample. [CircleCI’s maximum artifact retention is 30 days](https://circleci.com/docs/guides/optimize/artifacts/). The owner chose [recent reports](#q-107) over a new long-lived store. [Timing-based splitting](https://circleci.com/docs/guides/optimize/parallelism-faster-jobs/) distributes tests among a given number of workers. We need to decide how many to start and account for the build and transfers too.

### When is a shared test binary safe to filter?

The [full unit target](../../Tests/Project.swift#L47-L73) merges sources, resources and dependencies for twelve libraries. [The original trial](../2026-11-20-ios-test-performance/05-group-library-test-host.md) found real compilation differences in the combined module. On December 29 two sample Swift files declaring `UpdateFixtures` passed `xcrun swiftc -typecheck` separately and failed together with an invalid redeclaration. [InstallerKit already uses this name](../../Apple/Shared/InstallerKit/Tests/UpdateTestSupport.swift#L4). This was a compiler demonstration, not a changed app build.

The three workflows above returned 944 grouped records each. Their summed times were 14.6, 14.8 and 15.5 seconds. [08.5](08.5-native-selection.md#3-which-mistakes-did-the-controls-expose) ran CreditKit’s eleven cases from this shared product. An in-memory one-case report also passed the [old bundle check](https://github.com/kyleve/Stuff/blob/62bb8cd7d81766d050dc84fb7a7d4e86ac2f1062/.circleci/verify_coverage.py#L61-L84). [Q-108](#q-108) therefore requires independent proof of which members can run alone and whether they ran in full.

### Can the WebKit producer run without Apple inputs?

On December 29 we compared the [fixture command](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py) in two disposable exports of `62bb8cd7d`. Both used the locked local dependencies with no links outside their input trees. The restricted copy kept `Tools/InstallerKit`, `Tools/Web`, the launcher, repository helper, `Web/InstallerKit`, other npm workspace manifests and root tool and package files. It contained no Apple, Plans or editor sources.

The first restricted run failed importing [the shared JSON reader](../../Tools/json_objects.py). Adding it gave byte-identical JSON for 12 pages, 456,043 bytes in each copy. The restricted command took 6.50 s and the complete copy took 6.67 s. This single comparison establishes feasibility, not a permanent boundary or performance difference. [08.6](08.6-ios-selection.md#prove-an-empty-result) must enforce the real producer’s inputs and catch a new reader.

### How can CircleCI start the right workers?

On December 29 a fresh export of [main](https://github.com/kyleve/Stuff/tree/62bb8cd7d81766d050dc84fb7a7d4e86ac2f1062) could not export its graph until Tuist 4.200.5 installed external packages. With Xcode 27.2 and cached downloads, one install took 10.88 s. The graph took 2.26 s and SwiftPM describe and dump took 0.52 s together. The dependency locks stayed unchanged. The raw JSON ordering varied. Compare the evaluated graph by identity.

Both the package and Apps projects are named `Stuff`. Tuist labels all 25 local package targets `remote` and links [PeriscopeCore to PeriscopeMacros](../../Package.swift#L105-L110) across destinations. Use the project path and target name in [discovery](08.6-ios-selection.md#1-make-the-decision-reproducible). Validate the resolved paths before normalizing them.

The implicit dependency check passed without generating a workspace in 1.64 s. The layout check needs a Git index. It failed in the bare export and passed in 0.72 s with the exact 1,808 tracked Swift paths. These are **one-tree local observations**. [Measure both trees and queues](08.6-ios-selection.md#where-does-the-work-go) before claiming savings.

[CircleCI dynamic configuration](https://circleci.com/docs/guides/orchestrate/dynamic-config/) permits one selected setup workflow and one continuation within six hours. Use a fresh pipeline after failure. The [old configuration](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/.circleci/continue.yml) is precedent for the handoff only. [Workspaces](https://circleci.com/docs/guides/orchestrate/workspaces/) serve downstream jobs within a workflow and can survive reruns. Pass bounded [pipeline parameters](https://circleci.com/docs/guides/orchestrate/pipeline-variables/) across the workflow boundary. Preserve existing trigger declarations and defaults and avoid resubmitting trigger values as continuation overrides.

CircleCI CLI 1.13.0 processed minimal configs for all five choices and changed image parallelism from four to one for three Macs. It left [filters and dependencies](https://circleci.com/docs/reference/configuration-reference/#requires) unevaluated, even processing a deliberately invalid setup value. A filtered dependency can disappear. Retain unconditional jobs feeding verification and check actual job membership. [An end-to-end trial](08.6-ios-selection.md#5-rehearse-choose-layouts-and-activate) must confirm routing and the [GitHub result](https://circleci.com/docs/guides/integration/status-updates/). No pipeline ran for this research.

[07a observed head configuration and merged sources](07a-ci-migration.md#comparison-on-820). [Setup jobs receive a continuation key](https://circleci.com/docs/guides/orchestrate/dynamic-config/#how-dynamic-config-works). Make eligibility checks on data first and keep the key out of project tools. Reading the planning artifact directly from the same pipeline lets the verifier detect a scheduler that silently reduced the request and recomputed its own digest.

### Which revision can we trust?

On December 29 the `gh api repos/kyleve/Stuff/branches/main/protection/required_status_checks` result required only `PR validation - 5f599fdc` from CircleCI app `18001`. The three main commits above had a distinct `Main validation - 5f599fdc` result. Under [08.6](08.6-ios-selection.md), a reduction required looking up the exact target via [GitHub check runs](https://docs.github.com/en/rest/checks/runs#list-check-runs-for-a-git-reference), including all attempts and pages. This required the latest unambiguous matching app, name, commit and completed success. We verified the linked CircleCI project, main push, revision, workflow and successful full job set. For `62bb8cd7d`, the public v2 workflow pointed to a pipeline whose `trigger_parameters` showed `circleci.event_type = push`, `git.branch = main` and the matching `git.checkout_sha`. [08.7](08.7-main-validation.md#when-can-the-daily-run-be-skipped) removes this prerequisite. Only the daily decision needs to prove earlier success.

GitHub can [use a head result](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#conflicts-between-head-commit-and-test-merge-commit). Main uses [loose required checks](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches#require-status-checks-before-merging). Verify the event and ordered parents during validation. This is a claim about a tested pair, with no new branch protection or guarantee against a later push.

Among the 15 first-parent merges from #855 through [#884](https://github.com/kyleve/Stuff/pull/884), five touched only `Web/SubwayMosaic` and two only `Plans`. [#881](https://github.com/kyleve/Stuff/pull/881/files) also changed `package-lock.json` and [shipped app data](../../Apps/Project.swift#L230). These path counts motivate testing [an empty request](08.6-ios-selection.md#prove-an-empty-result). They do not establish eligibility or a skip rate.

### What did the first Mr Review comparison measure?

In [#814’s matched run](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/07c-focused-native.md#outcome), both routes passed the same 513 tests and rendered 86 images. A focused Mac took 459.53 seconds. The full builder and workers took 524.76 seconds and used 13.05 Mac minutes versus 7.66. The clocks exclude queues. That trial changed the product set, machine size and transfers together. It cannot tell us which change mattered.

On December 29 [main](https://github.com/kyleve/Stuff/tree/4a08e43a0097b503e714d6c144a36d0dfe44ee6f) still had only Mr Review’s installer files. [The app branch](https://github.com/kyleve/Stuff/blob/42382a2b73407af6cf36910c3fd67a1faec89f1b/Workspace.swift#L39-L70) has two focused schemes selected by name prefix. [The current runner](../../Tools/Apple/native.py#L15-L57) also lists the names, but uses aggregate schemes for artifacts. [The earlier verifier](https://github.com/kyleve/Stuff/blob/62bb8cd7d81766d050dc84fb7a7d4e86ac2f1062/.circleci/verify_coverage.py#L88-L111) expected both full schemes. [08.5](08.5-native-selection.md#outcome) used the evaluated targets to narrow the builds without those two special schemes.

There is a reason to measure the workers too. For [#860](08.1-estimate-savings.md#what-if-860-needed-no-ios-build), the builder consumed 1,572 credits and the five test Macs used 6,969. At [the recorded rate](../../CI_COST.md#machines-and-rates) that is about $0.94 and $4.18 of the $6.98 total. This was a full run on a documentation change. It cannot predict Mr Review’s bill.

### Can bad settings prevent discovery?

On December 29 we tried the [08.3 source finding](08.3-repository-structure.md#why-can-an-unrelated-app-stop-test-discovery) in a disposable checkout of [`6e303e469`](https://github.com/kyleve/Stuff/tree/6e303e469dd0a1e0bb71e5a9e293c94b6cd6b2ee). Unfiltered `Tools.Testing.tool_tests --list` reported 902 cases. Adding `Fourth` to the enrollment list without its settings returned exit 1 before listing a single case. Restoring the list reproduced the original output.

### Which Flyover tests read the app list?

At [`f5545ec19`](https://github.com/kyleve/Stuff/tree/f5545ec194d3e5319a4100b1d932af51171929c2), [the web worker](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Tools/CI/web_worker.py#L153) runs a shell test from the Apple tree. [The CLI](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Tools/Flyover/flyover_cli.py#L60-L78) reads [the real registration](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Tools/Flyover/flyover_apps.py#L21-L32). Even the [temporary checkout](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L409-L426) copies it. [The Python case](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Tools/Flyover/Tests/test_flyover_export.py#L16-L57) supplies an app directly. Both paths reach [the exporter](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Tools/Flyover/flyover_export.py#L119-L131), which validates the bundle and forwards the method. [The Swift test](https://github.com/kyleve/Stuff/blob/f5545ec194d3e5319a4100b1d932af51171929c2/Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift#L10-L16) can return without recording when no export is requested.

The shared manifest is a useful comparison. [Swift](../../Apple/Shared/Flyover/Tests/FlyoverWebManifestTests.swift#L9), [Python](../../Tools/Flyover/Tests/test_flyover_schema.py#L15) and [Node](../../Web/Flyover/tests/catalog.test.ts#L63) deliberately consume one example. Separate copies would lose that agreement check. These are source observations. In the [registration trial](08.3-repository-structure.md#would-renaming-one-swift-method-break-the-web-job) the fake rejected the new name before the directory check. Swift stayed unchanged.

### Which icons do the installer examples check?

In [03](03-installer-handoff.md#L142), editing Where’s subtitle or its icon changed ten of twelve offline HTML pages. On December 28 at [`2238276dc`](https://github.com/kyleve/Stuff/commit/2238276dc491f62c0b600954c530a86c6b9ba704), we tested the opposite risk. Could a broken real icon escape the examples?

For each row, change only the named app’s light icon path to a missing PNG in memory. Run the same [nine example catalogs](https://github.com/kyleve/Stuff/blob/e0fe5aaea80dcd29abe43ebc69e3c9b0bc078dbe/Tools/InstallerKit/Examples/installer_update_fixtures.py#L74-L137) through the [catalog producer](../../Tools/InstallerKit/Catalog/src/installer_catalog/website.py#L86-L110). Then try one catalog containing that app. Each unmodified case succeeded.

| Missing icon | Examples rejecting the input | Single catalog containing that app |
| --- | ---: | ---: |
| Where | 7 of 9 | 1 of 1 rejected |
| Mr Review | 0 of 9 | 1 of 1 rejected |

The producer reads artwork for apps in the catalog. The other examples returned unchanged site data and installation files. The unmodified `full` feed matched the [reviewed Swift fixture](../../Apple/Shared/InstallerKit/Tests/Fixtures/installer-catalog-v3.json) byte for byte. This comparison exercised Python only. It measured neither rendered pixels nor CI savings. [08.2](08.2-installer-configuration.md) needs both stable examples and a check that visits every registration.

### Can the installer examples stand alone?

On December 28 at [`fff57e09c`](https://github.com/kyleve/Stuff/commit/fff57e09c7e5bf3fc18ba759308b61a5cdcd7ac3) we tried the [08.2 inputs](08.2-installer-configuration.md#what-does-a-fictional-app-test) in temporary directories on a Mac. These checks used existing code. They did not run a new discovery command, record WebKit images or sign an app.

**A fourth app exposed two gaps.** With all four enable variables set in the trial, [the local](https://github.com/kyleve/Stuff/blob/e0fe5aaea80dcd29abe43ebc69e3c9b0bc078dbe/Tools/InstallerKit/signing_project.py#L82-L94) and [remote](../../Tools/InstallerKit/distribution_checks.py) source checks both treated `Apple/Apps/Orchard` as present once we put `.installerkit` there. Requiring `Apple/Apps/Orchard/App` left only Where present. The unsigned checker then skipped a blank Orchard scheme. Parsing the signing record before filtering caught it. Python 3.9.6 and 3.12.16 agreed using synthetic trees and a substitute for Xcode inspection.

**Setup needs to preserve JSON types.** On both interpreters we added a nested test field to one [selected signing entry](https://github.com/kyleve/Stuff/blob/e0fe5aaea80dcd29abe43ebc69e3c9b0bc078dbe/Tools/InstallerKit/installer_setup.py#L41-L49). The current comparison accepted `true` changing to `1`. Re-encoding the selected records with sorted keys detected that edit. Both comparisons detected a changed scheme and ignored key order, whitespace and an unrelated valid edit. This exercised the comparison in isolation.

**The real registrations need no releases to check their icons.** We used the [installed CLI](../../Tools/InstallerKit/catalog_project.py) with three real identities and Orchard, each with empty channels. It returned all four identities and the four expected images. Replacing each image path in turn with a missing file failed all four runs without partial output. A duplicate ID and a duplicate bundle identifier also failed.

**An exact copy can still be a broken image.** The [artwork reader](../../Tools/InstallerKit/Catalog/src/installer_catalog/website.py#L10-L30) returned identical bytes for Mr Review’s 711,578-byte light icon and, separately, for a copy truncated to the first 33 bytes. Both retained the PNG signature. [`Tools.png`](../../Tools/png.py) rejected the truncated copy and accepted all four originals at their own dimensions. Where uses 1024 × 1024 pixels and Mr Review uses 512 × 512. Use this existing check in the registration test.

**The examples need no real app files.** With no registrations and an empty artwork directory, the original `full` catalog reproduced the 6,678-byte Swift feed. A duplicate commit in the second app’s older release prevented either output. We then replaced Where in all nine visual scenarios with a fictional brand in memory. The proposal calls it Lantern to distinguish it from the fourth registration, which the examples never read. With two temporary images the real Astro renderer and offline adapter produced all twelve pages, both images on the index and the monogram for missing details. Retiring that fictional app’s PR 42 channel left Example’s link active. All four Node tests passed on the generated data without display registrations.

**The proposed move preserved the assembled files.** For both layouts we used the same catalog with two builds each on main and PR 42 for each real app. We read the temporary root list and app files into today’s entry format, resolved icon paths, then used the checkout catalog functions, Astro and [site assembly](../../Tools/InstallerKit/installer_files.py). Orchard had no entry in that release catalog.

| Configuration | Output files | Manifests | Images | Total bytes |
| --- | ---: | ---: | ---: | ---: |
| Two current lists | 28 | 12 | 4 | 3,016,213 |
| Temporary root list and product settings | 28 | 12 | 4 | 3,016,213 |

Every path and byte matched. The three project descriptions agreed after allowing for the artwork locations. Repeat the comparison through the new reader during implementation. No live setup, preview server, deployment or timing trial was involved.

### What does one InstallerKit page require in CI?

At [the merge of #860](https://github.com/kyleve/Stuff/commit/f35431217f57b6ec4519486c2644e25d4ead6818), [the shared builder](https://github.com/kyleve/Stuff/blob/f35431217f57b6ec4519486c2644e25d4ead6818/.circleci/config.yml) still prepared both iOS schemes. The unit job checked the snapshot inventory. [The verifier](https://github.com/kyleve/Stuff/blob/f35431217f57b6ec4519486c2644e25d4ead6818/.circleci/verify_coverage.py) required a result from every worker. [08.1](08.1-estimate-savings.md#why-could-one-web-page-still-need-six-macs) separates doing less on those machines from avoiding them.

The [#814 findings](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/LESSONS.md#how-to-judge-the-next-attempt) make the simpler comparison important. If one answer for both installer edits saves most of the time, discovering every dependency could add work for little benefit. [08.1](08.1-estimate-savings.md#how-much-does-distinguishing-the-two-installer-edits-matter) identified two bundles that cover the known readers of both edits. The timing logs cannot establish how long either filtered command takes.

### What does a region edit change?

December 26, 2026. In temporary copies of [`eeade654e`](https://github.com/kyleve/Stuff/tree/eeade654ea21d6cf9c8b8d774efa7b022c8f8092/Apple/Apps/Where/RegionKit), we hashed each relative path under `Regions/` and the adjacent `regions.json`. The manifest lists 79 nodes, 77 of them loggable. The 151 distinct boundary files, 234 drawings and manifest total **386 files and 21,416,392 bytes**. Each row starts with those same files. The edits were confined to disposable checkouts.

| Independent change | Different files | Identical files | Result |
| --- | ---: | ---: | --- |
| Separate the renderer, candidate and installer | 0 | 386 | The normal command and read-only check passed. |
| Append `Trial name` to the aliases of `gb` | 1 | 385 | Only the manifest changed. |
| Change the `micro` tolerance from 1/60 to 1/80 | 72 | 314 | Only drawings changed. The original and split builds agreed. |

The existing command detected both edits in `--check` and refused previously prepared candidates. A missing California tracking polygon also failed the check without repair. A trial shortcut could reuse the four normalized files for review. The owner preferred full replay for these rare updates. We removed that shortcut and repeated the check and alias comparison.

**The earlier Ruby trial combined recovery and generation.** The split installer rejected an old candidate before writing. In another copy we interrupted adoption just after the first replacement, removed the candidate and made the same alias edit. Check left the files alone. The next no-argument run finished the saved manifest first (SHA-256 prefix `8bdf9364a`), then installed the edited one (`9adbfe7dc`).

We also interrupted the original writer, checked that a competing lock failed and made the current aliases invalid. Both the old code and the split code recovered that existing journal. They restored all four release files and all 386 generated files before reporting the new error. An invalid alias can therefore produce a failing command **after** a successful recovery. This is why [06 separates those operations](06-region-release.md#what-if-installation-stops-partway-through).

The split check passed in a read-only directory without the installer, shared transaction, candidate or GIS scripts. The builder also reproduced every file without an installed catalog or Swift package resolution. We compiled the [nine sources](https://github.com/kyleve/Stuff/blob/eeade654ea21d6cf9c8b8d774efa7b022c8f8092/Apple/Apps/Where/RegionKit/Tools/region_artwork.rb#L11-L17) from one directory. A tenth helper used by `micro` worked without changing the command. Removing it broke compilation.

### Can replay download a file?

[06 closed this path](06-region-release.md#when-can-the-converter-download). Before the fix, [the cache](https://github.com/kyleve/Stuff/blob/eeade654ea21d6cf9c8b8d774efa7b022c8f8092/Apple/Apps/Where/RegionKit/Tools/convert_boundaries.py#L156-L185) used Python `None` to request downloads. [Replay](https://github.com/kyleve/Stuff/blob/eeade654ea21d6cf9c8b8d774efa7b022c8f8092/Apple/Apps/Where/RegionKit/Tools/convert_boundaries.py#L1005-L1047) could pass it JSON `null`. We ran the public Ruby command with a failing recording stub in place of `curl`. A valid lock and an empty cache failed offline. Changing only `inputs` to `null` reached the stub. No data was downloaded.

The [locked release](../../Apple/Apps/Where/RegionKit/Tools/source/release/sources.lock.json) needs Python 3.12.14. With the same pinned wheels, [the checkout’s 3.12.16](../../.mise.toml) stopped at the toolchain check, hiding the bug. We used the matching environment for the control. All 47 raw North American downloads (311,909,343 bytes) were absent from the documented cache. **We could not replay that entire conversion.**

In a copy, selecting the cache reader from the command stopped seven bad requests without a fetch, cache creation or published candidate. We tried an old version, missing bytes, null, empty, mistyped, incomplete and duplicate pins. One malformed entry raised a bare key error. [06](06-region-release.md#when-can-the-converter-download) requires a useful diagnostic. Explicit refresh reached the same stub. A small synthetic download then replayed from a read-only cache. The reader rejected a different key, URL, length and same-length corruption.

### Which language crossings earn their keep?

The Python [tracking verifier](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py) certified the bytes that [Ruby](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tiny_wkb.rb) encoded. We replaced both Python calls to that writer with a temporary Python implementation. It matched all 130 North American originals from the normalized GeoJSON. With Ruby absent, [European replay](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/EUROPE.md) from copies of 21 verified cache entries matched all 23 generated release files on both Python versions. That removed a subprocess but duplicated the writer needed by ordinary offline builds. The experiment did not port adoption or demonstrate full North American certification.

A more useful cut was inside Python. Europe imported the North American converter for four data functions. Moving them to a sibling let Europe reproduce all 23 files without that converter, `statcan_topology`, `shapefile` or `pyproj`. Removing the sibling failed immediately. Fourteen adapter and tracking tests passed without Europe. Restoring Europe let the ordinary GIS runner pass all 17. Keep the [existing GIS environment](../../Apple/Apps/Where/RegionKit/Tools/requirements-boundaries.txt) shared.

### Can one Python writer serve both builds?

December 26, 2026. The owner asked to reconsider the [first proposal](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md). It had kept Ruby because moving **only** the encoder would duplicate it. The second trial included the ordinary offline build. All changes stayed in temporary copies of [`97d1f1811`](https://github.com/kyleve/Stuff/tree/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit).

- **First ordinary build with the Swift exporter.** We compiled the same nine Swift files with `ExportArtwork.swift`. Python 3.12.16 ran in isolation (`-IS`) with only that executable on its search path. The prototype read the checked-in sources, encoded the North American boundaries and the exporter’s drawings and assembled the manifest. All [386 paths and 21,416,392 bytes](#what-does-a-region-edit-change) matched. Adding `Trial name` to `gb` again changed only `regions.json`. The European source keys begin `at be ch de`. The [app’s choices](../../Apple/Apps/Where/RegionKit/Sources/Resources/regions.json) begin that group with `at be fr de`. Iterating over the lock would silently reorder the picker.
- **Conversion.** The same Python writer served the tracking verifier and European converter. With the North American adapter, provincial topology, `pyproj`, `shapefile` and Ruby unavailable, Europe reproduced all 23 files from copies of 21 verified cache entries on both 3.12.14 and 3.12.16. The cache stayed unchanged. The [missing North American downloads](#can-replay-download-a-file) still prevent a complete replay. Encoding the checked inputs cannot prove certification against the raw sources.

These are output comparisons. The prototypes did not port every input guard, command or failure case. [06](06-region-release.md#acceptance-and-verification) requires them before removing the existing tools.

### Can Python finish a Ruby installation?

Yes. This first trial tested the [earlier plan](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06-region-release.md). The [current design](#what-can-recovery-throw-away) drops automatic recovery and skips no targets.

We used the [real Ruby command and transaction](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/region_release.rb#L454-L531) with an interruption injected immediately after replacing `Regions/`. The old manifest and release were still installed. We copied the resulting journal and destinations into a Python-only fixture. The candidate path was gone. Checking preserved every byte. Python verified all three targets, skipped the matching directory and restored the other two before reporting a bad alias or missing new candidate. All digests matched Ruby’s.

In separate processes we stopped Python after moving an original aside and after replacing a target. Both retries finished from the same journal. We injected a write failure and saw the old targets restored. Failing rollback as well retained the backup and both diagnostics. A cleanup error left the new files installed. Corrupting the last staged target, adding an inventory entry or linking a staged file prevented installation. An exclusive lock on the new launcher blocked each of the three participating modes until release. These probes covered recovery and dispatch ordering. They did not run both launchers concurrently or implement the full new installer.

### What can recovery throw away?

**Discard the progress of an attempt. Keep the files needed to start again.** On December 26, 2026 we stopped Ruby [between two renames](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Tools/file_transaction.rb#L31-L42) in a disposable copy of [`c1ea22c0b`](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Apple/Apps/Where/RegionKit). We had changed a report’s whitespace and its recorded digest to distinguish two valid releases. The old one passed the full check. We then adopted a copy of the checked-in release.

- **With the journal set aside**, the installed release directory was missing. Its old contents were in a backup inside the journal. Its replacement was there too. With the candidate gone, the existing builder failed because `sources.lock.json` was missing.
- **With only the saved targets and their inventory restored**, the proposed `./regions recover` installed all three targets from fresh copies. It needed no attempt directories, original candidate or generator. The entire resources tree and release matched the checkout. The original Ruby check passed again.

A second interruption left new polygons beside the old index and report. In a Python-only copy we stopped recovery four times in succession, including with a target absent and with every replacement complete. Starting over still worked. A damaged final saved target prevented any writes. A simulated write failure after two replacements rolled back. Two competing recoveries produced one installation and one no-op. A subsequent alias error belonged to a separate invocation.

We also interrupted ordinary Ruby generation twice. An alias edit alone left the new index in place because Ruby skipped the unchanged drawings. With a damaged drawing to replace as well, the old index was still in place. In both cases Python reinstalled only the bundle, included the original alias edit and excluded a later edit. The four source files and localization kept the same contents and file identities. A linked journal stopped recovery.

These were process interruptions on a local filesystem. They give us evidence for [one explicit retry](06-region-release.md#what-if-installation-stops-partway-through) without per-file progress tracking. They do not establish power-loss safety.

### How would maintainers run RegionKit?

The [proposed launcher](06-region-release.md#where-should-the-code-live) passed ShellCheck. In a disposable checkout, six help forms and eleven argument errors ran without the GIS package. Bare help returned even under a held install lock. Checking worked with the installer and conversion packages absent. The held lock blocked checks, generation, adoption, recovery and both North American report reads.

We invoked it from RegionKit and from another directory with spaces and Unicode. Each of the four conversion actions selected the requested Python environment, its default cache and an explicit override in separate runs. Occupied output and output inside the cache failed before dispatch. The launcher preserved exit code 23. These tests used stand-ins for conversion and the small fixture builder. They exercised argument handling and dispatch without any downloads. The [full build trial](#can-python-generate-all-the-outlines) was separate.

### Can the existing checks cover a product package?

We added `Apple.Apps.Where.RegionKit.Tools` as a second root in a copy of [the import check](../../Tools/Architecture/python_imports.py) and [its contracts](../../.importlinter). [Grimp’s namespace support](https://grimp.readthedocs.io/en/stable/usage.html) let us include this directory without scanning all of Apple. Grimp 3.21 covered 186 existing Tools files and 21 product files, including stand-ins for the new commands. Removing `Tests/GIS/__init__.py` hid three suites from Grimp. Comparing against Git caught all three.

[Import Linter](https://import-linter.readthedocs.io/en/stable/contract_types/) 2.18 rejected a caller of a private bundle file, a dependency from Europe to the North American adapter and a package cycle between test directories without a file cycle. The file check caught a cycle through a public re-export. Checking direct imports by owner rejected a helper that used the installer, a GIS import, a bare sibling import and an unassigned module. A standard-library helper passed. An import of a nonexistent private sibling could pass the graph check. Keep the runtime suites. Adding a minimal second root to the miniature checkout also let all 18 existing [import-rule tests](../../Tools/Architecture/Tests/python_imports.py) pass with the locked checker.

With qualified imports the [ordinary runner](../../Tools/Testing/tool_tests.py) found one example command test without installed packages. The [GIS runner](../../Tools/Testing/run_unittests.py) found the 17 real cases in `Tests/GIS`. We added a failing test first to one directory, then to the other. Each time only the intended runner failed. This verifies discovery. Porting the 17 Ruby command cases remains implementation work.

We also tried the intermediate layout with the existing Ruby encoder and launcher. In a temporary checkout without its mise settings, the runner selected system Ruby 2.6 and failed. With [the repository’s Ruby 3.4.10](../../.mise.toml), the same command ran the example Python test and all 17 Ruby cases (639 assertions). All 17 relocated GIS tests passed separately. Keep both runners active through the switch.

The [Linux tools environment](../../.agents/references/environments.md#what-works-on-linux) has no Swift compiler. We tried a separate rendering directory with the existing standalone runner on a Mac. With `swiftc` hidden from the search path, the ordinary example and all 17 GIS cases passed. The rendering case failed visibly. Only the rendering suite detected an injected drawing failure. Restoring the compiler let the case render and compare all 386 files. This was a local tool-availability check. We did not run a Linux image.

### What does the Swift suite already prove?

[RegionArtworkTests](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tests/RegionArtworkTests.swift) at `97d1f1811` recomputes 234 outlines from full display boundaries and checks their ordered coordinates and projections. It also checks fallback when a reduced file is missing or damaged. All three cases passed with `./test --only RegionKitTests/RegionArtworkTests` on iPhone 17, iOS 27.2. Another 37 cases passed on the same simulator with the following selection.

```sh
./test --only RegionKitTests/RegionGeometrySimplifierTests --only RegionKitTests/RegionCatalogTests \
    --only RegionKitTests/RegionGeometryCatalogTests --only WhereUITests/RegionArtworkProjectionTests \
    --only WhereUITests/RegionOutlinePathCacheTests
```

The [New York comparison](06-region-release.md#what-does-the-app-read) uses [the shipped drawings](../../Apple/Apps/Where/RegionKit/Sources/Resources/Regions/us-NY/display). We decoded each with `TinyWKB.artworkRings` and applied the same [projection](../../Apple/Apps/Where/RegionKit/Sources/RegionArtworkProjection.swift) and scale. Each count omits the repeated closing point. The [source](../../Apple/Apps/Where/RegionKit/Tools/source/release/sources.lock.json) is the U.S. Census Bureau’s 2025 cartographic states at 1:500,000.

The [Swift tests](../../Tests/Project.swift) consume bundled resources. They never executed [the old exporter](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/ExportArtwork.swift). In a copy we first ran the former Ruby `--check` successfully. Then we changed only the exporter to start each New York micro ring one point later. The app’s sources, tests and installed resources were unchanged. The same check failed and left the installation intact. Regeneration in the copy changed just `us-NY/display/micro.twkb`. Swift confirmed the new sequence described the same closed path.

Substituting a triangle for each drawing let all 16 other Ruby command cases pass with 638 assertions and no compiler on the search path. That would have allowed separate rendering checks. The owner asked whether the builder itself could be independent of Swift.

### Can Python generate all the outlines?

Yes. The [Swift exporter](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/ExportArtwork.swift) and [in-app repair](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionArtwork+Loading.swift) both need the same fixed drawings. Once the owner ruled out repair, only one of those callers remained. The [interactive map](../../Apple/Apps/Where/WhereUI/Sources/Shared/RegionPolygonMap.swift#L83-L115) has its own job. It simplifies visible polygons according to zoom.

We adapted the [existing Python reader](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py) to give us plain coordinate lists. The experiment added 134 lines of geometry code, including the choices for Hawaii, Portugal and Spain. The core is a closed-ring simplifier. Split the ring at its farthest vertex, remove points close to the straight segments on each arc and keep at least three vertices. Framing, wrapping around the date line and preserving holes take much of the remaining work.

Each interpreter started with a script and the checked-in source inputs. No installed resources, application code or compiler were needed. We ran Python with `-IS` and a search path with no executables on macOS. We compared every relative path and file digest separately after building.

| Trial | Result |
| --- | --- |
| Original inputs, Python 3.9.6, 3.12.14 and 3.12.16 | All 386 files matched on each run. The index was 56,670 bytes and the 234 drawings totaled 436,969 bytes. The 151 other files hold tracking and full display boundaries. |
| Add `Trial name` to `gb` on 3.12.16 | Only `regions.json` changed. |
| Change `micro` from 1/60 to 1/80 in Python and separately in the Swift generator | Each changed the same 72 drawings. All 386 outputs agreed between the two runs, including every frame in the index. |
| Use the original frame for both visibility and simplification | 32 drawings changed, including the Hawaii picker. The [two scales](06-region-release.md#what-must-the-exporter-guarantee) matter even when the index stays the same. |

A separate validator derived the required names from each region. It accepted the release and rejected nine faults, including an absent Hawaii picker with its index entry also removed, a duplicate size, an invalid extent and truncated data. A valid New York stamp under the California path passed the structure check. A byte comparison against a fresh build detected exactly that file. Keep [one real regeneration check](06-region-release.md#which-tests-need-the-whole-release) alongside the native consumer tests.

The [existing Python decoder](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Tools/tracking_accuracy.py#L201-L234) accepted a triangle with its count of one polygon encoded in six bytes. [Swift](../../Apple/Apps/Where/RegionKit/Sources/TinyWKB.swift#L80-L92) refused that file. Both accepted the ordinary one-byte count. Limiting Python to five bytes rejected the bad count and accepted all 385 geometry files.

We compiled a small Swift 6 reader with the real polygon and projection decoders. It read every Python-generated drawing. We then damaged just Portugal’s wide projection. The [current decoder](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Apple/Apps/Where/RegionKit/Sources/RegionCatalog.swift#L32-L48) lost access to all four sizes. Decoding frames independently kept the stamp, border and normal watermark usable and reported the wide frame as unavailable. The reader kept `Hashable` and `Sendable` by representing a malformed frame with an enum case. It rejected two frames claiming the same size. This isolated reader did not run the app’s fault or UI handling.

These trials exercised the current data and specific edits. They do not establish parity for future input, Linux behavior, full validation of untrusted data or a North American replay. Retire the separate rendering trial, dummy exporter and cross-language comparison. In [06](06-region-release.md#what-does-the-app-read), the index and files are the handoff. The two simplifiers serve different purposes and need no permanent equality test.

### What can a Ruby package enforce?

We repeated [02’s local gem experiment](experiments.md#ruby) with the working renderer. Both a checkout module and a locally installed gem produced all 386 files. A private file rename left the checkout caller unchanged. [RubyGems](https://guides.rubygems.org/specification-reference/) rejected a missing declared encoder dependency at install time. Omitting the declaration let installation succeed. The isolated build failed at import, and adding the encoder to the load path hid the omission. A gem makes a dependency reviewable when someone declares it.

[Packwerk](https://github.com/Shopify/packwerk#limitations) resolves constants through Zeitwerk. These scripts use relative imports. With Ruby 3.4.10 we tried [Prism call nodes](https://docs.ruby-lang.org/en/3.4/Prism/CallNode.html) and [TSort](https://docs.ruby-lang.org/en/3.4/TSort.html) without installing anything. The scan found 55 distinct literal links among 49 `.rb` files, `Gemfile`, `fastlane/Fastfile` and `sync-agents`. The only cycle joined the RegionKit launcher to its release command.

In a copy with split modules and updated test imports, the cycle disappeared. Rewriting five fixed paths as relative imports exposed five more links. Three computed loads remained outside that graph. We injected a guarded reverse import, self-import and three-file cycle. All failed. So did a caller importing a private renderer and a new helper importing the shared transaction, **both without a cycle**. An ordinary helper passed.

When we excluded the six RegionKit Ruby files without changing any callers, the same scan found 43 literal links across 46 files and no cycle. [06a](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands) starts with the literal file check. [The Fastlane trial](#what-did-the-fastlane-gem-prove) revisits package enforcement. [06](06-region-release.md#what-should-python-lint-reject) applies the stronger dependency checks to Python.

**One runtime check still matters.** Moving the launcher’s installer import to startup left its graph unchanged. The split `--check` succeeded without installer code, then failed on that single change. Holding the lock in another process kept all three participating commands waiting without writes. Each completed when released.

A partial test migration exposed two different meanings for `YEARS`. Keep the year pattern separate from the mapping between products and release years. Five adapted generator cases passed, including the small in-memory hierarchy, disk-full failure and full byte comparison. Two adapted command cases passed with the isolated check and a stand-in converter for refresh and replay. We did not migrate the rest of the suite.

### Can Pages replace one site without running a builder?

Yes, in a disposable trial on December 26 at [`1abbfc7d3`](https://github.com/kyleve/Stuff/tree/1abbfc7d3f67c820ac0d6ef81da572a919e878e3). We used the [pinned tools](../../.mise.toml), actual Astro builds and synthetic inputs on a Mac. We held all the other sites constant and compared each file’s path and SHA-256 digest. The [two staging functions used by the workflow](https://github.com/kyleve/Stuff/blob/1abbfc7d3f67c820ac0d6ef81da572a919e878e3/.github/workflows/installer-pages.yml#L63-L81) produced **55 files totaling 3,162,060 bytes**. The temporary assembler reproduced every file, including the hidden marker and Flyover directory.

To repeat, build [`full` and `retired`](../../Tools/InstallerKit/Examples/installer_update_fixtures.py) for `fixture/Stuff`, [the editor](../../Tools/SubwayMosaic/site.py) at `https://fixture.github.io/Stuff/subway-tile/` and two [fixture captures](../../Tools/Flyover/Tests/Support/flyover_bundle_support.py) at different commits through the [fake release service](../../Tools/Flyover/Tests/Support/flyover_release_fixtures.py). Use the [real renderer](../../Tools/Flyover/flyover_render.py) and [directory writer](../../Tools/Pages/flyover_directory.py). Assign the marker to Pages. Hand only local files and descriptions to a separate Python process under `-I`. Python audit hooks denied opening the checkout, creating sockets and starting subprocesses. We triggered all three denials.

| One replacement | Files edited or removed | Files outside that unit, all byte-identical |
| --- | --- | --- |
| Close PR 42 for Where and Example | 5 edited, 4 removed | 36 |
| Switch only the installer to the `retired` example | 3 edited, 2 removed | 36 |
| Change a comment in the editor’s `tile.svg` | 1 edited | 39 |
| Use a newer Where capture with the same fixture pixels | 1 edited | 46 |
| Add `docs/` to the control, then replace its only page | 1 edited | 55 |

For the **PR closure**, run the [retirement writer](../../Tools/InstallerKit/catalog_writer.py) on `full` with a closed PR response. Fail the first dispatch after the save, then retry. One write sufficed. The replacement had 51 files. The feed and four pages changed. Both PR channels lost their install actions and four manifests disappeared. All eight releases stayed in history and the four main manifests matched. The separate `retired` fixture disables only Where’s channel and marks its history changed. It leaves Example active and tests a narrower replacement.

The synthetic Flyover change affected only its manifest. The documentation site added two links and needed no change to assembly. The two-app control had 30 local navigation links. The full installer with one eligible viewer yielded 46 files and with zero viewers yielded 37. First use without captures yielded 21. These tiny captures exercise the handoff. See [05’s larger build](05-flyover-and-pages.md#execution-record) for size context.

[Today’s helpers](https://github.com/kyleve/Stuff/blob/1abbfc7d3f67c820ac0d6ef81da572a919e878e3/Tools/Web/site_files.py#L8-L46) admit hard-linked files, mixed-case directory aliases and a new file under a foreign route. The trial rejected these, `docs/.env`, missing or altered files, an unexpected unit, a mismatched capture identity and broken links in the Flyover directory and documentation site. An interrupted rename exposed no result. With one app, 3,068,165 bytes passed a test ceiling of that size and failed with one byte less. A corrupt Mr Review ZIP in [the current inclusion step](https://github.com/kyleve/Stuff/blob/1abbfc7d3f67c820ac0d6ef81da572a919e878e3/Tools/Flyover/flyover_pages.py#L42-L75) left 45 staged files and raised an error before upload.

**Does discovery notice a broken link?** In a temporary repository with just the prototype, [test discovery](../../Tools/Testing/tool_tests.py) and an app library and docs fixture, we changed only `/Stuff/apps/` to `/Stuff/appz/`. We rebuilt the inventory from the new bytes. The focused test, Pages group and default runner each went from exit 0 to 1 and back to 0 after repair. Each failure named `docs/index.html` and the bad target. We ran the existing suites separately.

**How much does checking the copy cost?** We generated 2,252 synthetic files of 200,000 bytes each. Across three runs on the same Mac and the same 450.4 MB, the median inventory took 0.244 seconds. Streaming to a fresh directory in 128 KiB chunks and checking each digest took 0.466 seconds. Total median 0.710 seconds. No image rendering, network transfer or hosted CI time is included.

We replayed [the v3 archive command](https://github.com/actions/upload-pages-artifact/blob/56afc609e74202658d3ffba0e8f6dda462b719fa/action.yml#L24-L38) with GNU tar 1.35 and compared all 55 regular files, including the zero-byte `.nojekyll`. The tar was 3,235,840 bytes. Count the published file bytes against [the site limit](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits). Archive padding is a separate concern. The action dereferences links and excludes `.git` and `.github`, so [05.2](05.2-offline-assembly.md#who-owns-the-combined-tree) checks what enters the tree before packaging.

### What can the last catalog read catch?

At the same revision, we tried both orders of a saved two-app retirement and a new Where capture. We placed the input read before, between and after the changes. The [real catalog client](../../Tools/InstallerKit/github_catalog.py) used a [fake branch](../../Tools/InstallerKit/Tests/Support/catalog_fixtures.py). We supplied the two fetched capture selections locally. The proposed check compared the installer’s source and decoded feed with a fresh read. We recorded whether it would permit upload.

- Three runs read the old catalog. All three stopped. In the other three the retirement was already present. One of those could still use the older capture. The next read saw both changes in all six cases.
- Unchanged published and first-use inputs passed. Seven mismatches and four read failures stopped, including an empty published catalog replacing first use and a different revision with identical data. Replacing the private snapshot after assembly made the reopened snapshot agree with GitHub. Only the original revision exposed the swap.
- A retirement immediately **after** the final read can still follow a successful check. The writer’s request for another refresh remains necessary. If dispatch fails, [request a fresh run](05.2-offline-assembly.md#what-if-a-refresh-fails).

**Two decoding checks.** Ordinary Python equality treated `active: true` and `active: 1` as equal. The [feed producer](../../Tools/InstallerKit/Catalog/src/installer_catalog/catalog.py) rejected the number. Comparing normalized JSON retained the type difference while allowing key reordering. Separately, a repeated capture key ending in `null` passed [selection validation](../../Tools/Flyover/flyover_releases.py) after normal decoding and omitted Where. Checking the key pairs at decode time rejected it and preserved a valid null for another app.

These deterministic cases support one extra catalog read. The [existing queue](05-flyover-and-pages.md#how-should-pages-retry), retry rules and interruption checks stay in place. We found no affected specification or new ordering protocol to model. We tested local values and commands. No hosted queue, upload, deployment or pruning ran.

### What do the four web installs buy?

December 26. At [`b678c6018`](https://github.com/kyleve/Stuff/tree/b678c6018c1b9fcaebb3fd3eefecffda13d54447), the [seven Actions jobs](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/.github/workflows/ci.yml#L22-L215) use four Mac and three Linux runners. The [five CircleCI job definitions](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/.circleci/config.yml#L636-L661) use seven Mac workers and one Linux worker. These are configured allocations for one successful full validation, excluding retries, schedules and publication. They do not all run at once. An ordinary upper PR has only the two GitHub lint jobs in validation. The separate trusted planner can still run.

- **GitHub.** The [lint job](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/.github/workflows/ci.yml#L46-L63) installs the npm tools for [ESLint and Stylelint](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/package.json#L10-L19). [Repository tools](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/.github/workflows/ci.yml#L79-L94) installs the same lockfile separately. Running [the Pages workflow test](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tools/Pages/Tests/test_stage.py#L33-L108) with a fake catalog response and recording its subprocess calls showed two real Astro builds, InstallerKit and Station Type.
- **CircleCI.** The [web worker](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tools/CI/web_worker.py#L152-L170) installs the workspaces for site checks and tests. The [iOS builder](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/.circleci/config.yml#L472-L483) also [installs them](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/.circleci/config.yml#L168-L206). We ran [the native fixture command](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tests/Project.swift#L4-L8) locally. It generated 12 distinct offline pages for [`ToolsSnapshotTests`](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tests/Project.swift#L305-L314). No simulator was used.
- **Other setup.** The [first hosted tool job](https://github.com/kyleve/Stuff/actions/runs/51446377903/job/158976464018) spent 60 seconds on npm, 47 on Bundler and 8m 21s running Python and Ruby suites. [Models](https://github.com/kyleve/Stuff/actions/runs/51446377903/job/158976463975) took 2m 59s in parallel. [01’s hosted comparison](01-run-every-test.md#hosted-verification) includes web and native work on CircleCI. The [earlier native measurements](../../CI_COST.md#what-a-full-run-costs) exclude web. Neither establishes savings from regrouping jobs.

**A fourth site.** In a separate local probe, [`join_files`](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tools/Web/site_files.py#L24-L45) combined four synthetic index files. Changing only the link in `docs/index.html` from `/Stuff/apps/` to `/Stuff/appz/` still produced four entries, even though the second destination was missing. A conflicting `Apps/index.html` was rejected. This checked the current path collision logic. [05.2](05.2-offline-assembly.md#how-can-ci-check-the-whole-site) checks the link itself.

### How much could faster snapshots save alone?

December 27, 2026. The four successful full PR runs sampled from #819 predate the [tool](06a.5-ruby-scope.md) and [web](06b-web-tooling.md) changes. **Units finished after 13 minutes every time.** Even if snapshots had finished first, these runs would all have missed ten minutes. The [comparison](07.1-measure-ci.md#why-look-beyond-snapshots) explains why we should investigate both.

Times are minutes and seconds from the start of GitHub’s CircleCI check, rounded to whole seconds. The head links open Actions. The finish links open CircleCI. “Max gain” is the positive gap between snapshot and unit completion, or zero when units finished last. Hold all other waits, including final verification, fixed. This illustrates an upper bound on improving the snapshot job alone under that assumption.

| PR head | Tool Tests | Units | Snapshots | Finish | Max gain | CircleCI credits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [d28bf758](https://github.com/kyleve/Stuff/actions/runs/51967407281) | 11:29 | 13:30 | 12:49 | [13:52](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c) | 0s | 9,351 |
| [6288e380](https://github.com/kyleve/Stuff/actions/runs/51892428603) | 12:39 | 13:20 | 14:52 | [15:17](https://app.circleci.com/workflow/7b6fbe82-c750-4d4b-8a0a-ec37bf524b3a) | 92s | 10,238 |
| [6abeb121](https://github.com/kyleve/Stuff/actions/runs/51449531500) | 12:16 | 13:06 | 13:51 | [14:17](https://app.circleci.com/workflow/0de65ce6-5e03-4732-8a51-d15aad0c9232) | 45s | 9,791 |
| [95005b34](https://github.com/kyleve/Stuff/actions/runs/51446377903) | 11:20 | 14:05 | 15:22 | [15:46](https://app.circleci.com/workflow/6bd5f224-5ff0-4362-96fb-bef596f932ed) | 77s | 10,235 |

We matched GitHub check runs and job statuses by head and workflow URL, then matched each job ID to [CircleCI Insights](https://circleci.com/docs/api/v2/) on `codex/rebuild-repo-test-boundaries`. Check and job timestamps can differ by a second. These clocks omit the wait before the check started. All four are successful examples. They cannot tell us how often PRs meet the target.

**Time and spend give different leads.** At the [Performance additional-credit rate](https://circleci.com/pricing/) used in [the weekly report](../../CI_COST.md#what-a-full-run-costs), $15 per 25,000 credits, CircleCI alone averaged $5.94. Snapshots used 21,745 of 39,615 credits, about $3.26 per run. These are compute estimates. GitHub charges, canceled runs, other attempts and publishing are outside this sample.

**Case durations are clues.** The [CircleCI test results](https://app.circleci.com/workflow/f534c68e-b9a1-49e5-93b8-16526735412c/job/964ac5e3-54a9-4802-82ee-6d2926928cee) reported 93 passing snapshot cases per run. Each unit report had 3,313 passes and two skips. WhereUI accounted for 93% of summed snapshot time and 51% of summed unit time. Across the four runs the [calendar zoom test](../../Apple/Apps/Where/WhereUI/Tests/CalendarContentViewTests.swift#L189-L193) averaged 62.7 seconds and [main tabs](../../Apple/Apps/Where/WhereUI/SnapshotTests/MainTabsSnapshotTests.swift#L11-L13) averaged 110.2. These durations can overlap. The [capture log](../../Tools/Apple/native.py#L96-L101) has finer detail than the successful job’s JUnit artifact. One case can render many images.

**Upper PRs are different.** At [`831b8b6b6`](https://github.com/kyleve/Stuff/actions/runs/52171059064) the two lint jobs started together. Web took 79 seconds including 54 for npm. The Mac took 68 seconds. Eliminating all 54 seconds could save at most 11 on that run. There is no full result on that head.

### What can we learn before the stack lands?

December 27, 2026. [07.1](07.1-measure-ci.md#outcome) traced the [six required results](ci-observations.md#what-would-have-to-pass-on-820) and reconciled [the historical workflows](ci-observations.md#what-determined-the-full-wait-on-819) to the developer’s clock. **On every full #819 run, two independent checks exceeded ten minutes.** Even if iOS had been instant, the old tool suite would have kept the PR waiting. The [first full #820 event](ci-observations.md#how-long-did-the-first-full-run-of-820-take) came after this survey. Tool Tests still exceeded ten minutes.

[07.2](07.2-test-performance.md#outcome) compared the [first two full PR runs](ci-observations.md#did-the-same-tests-finish-last-on-the-repeat) and kept the tests unchanged. For [07.3](07.3-ci-layouts.md) a [third full run](ci-observations.md#what-fits-inside-ten-minutes) again finished with snapshots. WhereUITests used just over half the unit case time on all three runs. [07.3 measured both paths](ci-layout-results.md#how-much-did-three-more-macs-buy) with a fresh build of the same tests in each layout. Replacing just the unit or snapshot times saved at most 17 seconds in replay. Splitting both helped on both manual runs. [Waiting for Macs](ci-layout-results.md#what-changes-with-the-measured-worker-times) can erase the gain. [The original priorities](#q-78) and deferred decisions still apply.

### What could a slower CI schedule actually save?

December 28, 2026. The owner accepted the [direct Mac move](07.3-ci-layouts.md#outcome) as the baseline for [07.4](07.4-ci-modes.md). Under [Q-84](#q-84) compare [the price of two PRs](ci-schedule-inputs.md#what-did-the-two-rounds-cost) with giving both the direct move. Paying extra to speed up one PR does not qualify as a saving.

In the two direct-move trials the active snapshot workers spent about two minutes each outside the cases. Eliminating two paid minutes of setup at [medium Mac rates](https://circleci.com/pricing/price-list/) could save about 25 cents at unchanged case speeds. [Inputs and limitations](ci-schedule-inputs.md) include all four sets of recorded worker times. No slower schedule ran during refinement.

The [local comparison](ci-schedule-results.md#what-would-we-actually-save) subsequently found that even dividing the cases perfectly between two Macs left too much work for each. Giving Eco to just the willing agents could [save a waiting PR 99 seconds or cost it nine](ci-schedule-results.md#what-if-agents-opt-in). The [bill for a successful background run](ci-schedule-results.md#what-would-we-actually-save) fell by only 24–26 cents. [07.4 recommends one schedule](07.4-ci-modes.md#outcome).

### Could a PR label choose Eco?

December 27. [CircleCI’s GitHub event fields](https://circleci.com/docs/guides/orchestrate/github-trigger-event-options/) expose the applied label on a labeling event. An ordinary update includes the PR title and head branch but cannot use that field to recover a previously applied label. [Actions defaults](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#pull_request) and [our workflow](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L1-L13) also give us no run just for editing a title or label. The [current opt-out](../../Tools/README.md#continuous-integration) already takes effect when validation is triggered.

A persistent label could require another lookup. A title marker or branch convention might be easier to carry on every push. The [comparison](07.4-ci-modes.md#outcome) found no need for a signal. No trigger or setting changed.

December 28. Only CircleCI needs to vary the Mac assignments in the proposal. Leave the Linux commands unchanged. CircleCI supports [job parallelism from a pipeline value](https://circleci.com/docs/reference/configuration-reference/#parallelism). Changing the number alone would conflict with [the assignment check](../../Tools/Testing/snapshot_shards.py#L168-L176). A [retry can inherit earlier results](https://circleci.com/docs/guides/orchestrate/workspaces/). Require independent proof of the source, assignment and attempt.

### What actually starts a promoted PR?

December 28, 2026. At [`3c669aa6e`](https://github.com/kyleve/Stuff/tree/3c669aa6e36f995750c95f9501d08a747bca9f22), [#820](https://github.com/kyleve/Stuff/pull/820) targeted `main` but its original position was **2 of 2**. [GitHub distinguishes the lowest unmerged PR](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/optimizing-ci-for-stacked-pull-requests) by comparing the immediate base and the stack base. Using `position == 1` would have skipped full validation.

The project’s only GitHub pipeline definition, `build-and-test`, had the `only-build-prs` trigger enabled and `all-pushes` disabled. The [preset](https://circleci.com/docs/guides/orchestrate/custom-trigger-rules/#2-list-the-event-types-and-presets-your-provider-supports) listed `opened`, `reopened` and `synchronize` plus default branch and tag pushes. The daily schedule is separate. Neither the preset nor a stack position proves that a base change alone starts a run.

| Lower PR merged · UTC | Next PR | Head before → after | Force push | CircleCI PR pipeline |
| --- | --- | --- | --- | --- |
| [#795](https://github.com/kyleve/Stuff/pull/795) · Dec 21, 23:51:18 | [#796](https://github.com/kyleve/Stuff/pull/796) | `7b9cbeec3` → `88668c11e` | 23:51:21 | 4456 · 23:51:24 |
| [#801](https://github.com/kyleve/Stuff/pull/801) · Dec 22, 13:11:44 | [#804](https://github.com/kyleve/Stuff/pull/804) | `7c3036a1f` → `5a5fcee10` | 13:11:48 | 4493 · 13:11:53 |

Both events were `synchronize`. Times omit fractions of a second. These examples establish the trigger path after a push. They predate the current suite. [#820 also needed a push](ci-observations.md#how-long-did-the-first-full-run-of-820-take) after conflict resolution. We have no observation of automatic delivery on an unchanged head.

For the [diagram](07a-ci-migration.md#what-happens-when-a-pr-moves-down-the-stack), we read the open layers in [stack 837](https://api.github.com/repos/kyleve/Stuff/stacks/837) and their proposed commit parents on December 28. All 15 formed one chain. Each first parent was `main` at the bottom or the preceding test merge above it. Each second parent was the layer’s own head. A local comparison rejected swapped parents, a raw branch head in place of the prior merge, a missing middle layer, a different tip and a changed trunk. This is an observed shape. A different stack could expose a different case.

We also fetched only `refs/pull/851/merge` into a temporary bare repository, with `--filter=tree:0 --depth=16`. We checked `git --no-replace-objects rev-list --first-parent --parents --max-count=15 FETCH_HEAD` against two anonymous reads of [PR #851](https://api.github.com/repos/kyleve/Stuff/pulls/851) and [stack 837](https://api.github.com/repos/kyleve/Stuff/stacks/837). All **30 parent positions** matched, including trunk `459335479` and tip `296941af8`. Use the PR’s `stack.base.sha`. The stack response’s top-level `base` had only a branch name. These fixture sizes belong to this observation alone.

The anonymous responses agreed with `gh api` and reported a [60-request allowance](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api). With two reads per job and two lint jobs, 14 upper PRs starting together could use 56 requests if they shared one IP. Check the actual responses on both executor types. A developer machine cannot establish hosted reliability.

**How to repeat the read.** Use `gh api` for `repos/kyleve/Stuff/pulls/N`, [the stack](https://docs.github.com/en/rest/pulls/stacks#get-a-pull-request-stack), repository activity and `git/commits/SHA`. Use the same observation time for every ref. Record a moved or unavailable merge as inconclusive. With CircleCI CLI 1.13.0, use `circleci pipeline list` and `circleci project trigger list` for the project from `gh variable get INSTALLER_CIRCLECI_PROJECT`. Read `provider/event-presets` with `filter[provider]=github_app`. Match [PR runs by number, head and time](ci-observations.md#how-to-repeat-the-measurement). The activity windows above were Dec 21 22:50 through Dec 22 01:00 and Dec 22 07:55 through 14:16 UTC.

### What can a PR job verify without a token?

On [#820’s run](https://app.circleci.com/workflow/58f2f150-2732-4436-8b5b-87658c169b8d), GitHub attached all six required checks to [the head](https://github.com/kyleve/Stuff/commit/3c669aa6e36f995750c95f9501d08a747bca9f22/checks). Neither checks nor commit statuses appeared on proposed merge `29f406c4f`. [GitHub can use the head when there is no merge result](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#conflicts-between-head-commit-and-test-merge-commit). Compare `commits/SHA/check-runs?filter=all` and `commits/SHA/statuses` for both commits. [CircleCI reports workflow checks and job statuses separately](https://circleci.com/docs/guides/integration/status-updates/). The required checks had `strict: false`. A result at the head does not by itself establish which base the job tested.

We compared the [public v2 job list](https://circleci.com/api/v2/workflow/58f2f150-2732-4436-8b5b-87658c169b8d/job) with `circleci api api/v2/workflow/ID/job`. All five job records matched, including IDs, dependencies and results. The [v3 list](https://circleci.com/docs/guides/toolkit/api-v3-developers-guide/) agreed on the IDs. A public v3 request for the individual snapshot job returned 404. The authenticated CLI showed four executions. We have no evidence that a PR job can always obtain step details.

In [the existing test fixture](https://github.com/kyleve/Stuff/blob/3c669aa6e36f995750c95f9501d08a747bca9f22/.circleci/Tests/test_verify_coverage.py#L16-L61) we kept the build and cases fixed. With the current unit and snapshot job IDs, both the verifier and a comparison to the job list passed. We then put [the previous snapshot job](https://app.circleci.com/workflow/6d3ebe70-b142-4aff-9f97-d6837ea80c35/job/80ed679f-3fa6-445b-bb76-a03f6fe6635d) on **all four** synthetic reports. The reports still agreed. The verifier passed and the comparison caught all four. The real runs supplied the IDs only.

This supports testing the public list inside [the existing verifier](07a-ci-migration.md#what-has-to-fail-on-both-sides). We read completed runs from a developer machine. [The v2 reference](https://circleci.com/docs/api/v2/#operation/listWorkflowJobs) describes authentication. Verify access, completeness and timing from a running job. Withhold success if the list is unavailable. Never add a token to PR code to make the experiment work.

### Can the weekly report reconstruct a PR’s position?

In the [two promotion windows](#what-actually-starts-a-promoted-pr), CircleCI’s `runs/search` returned 25 distinct PR pipelines. The PR objects in `event.vcs.pull_requests` contained only the number. Six pipelines reported `not_run` without a workflow list. For #796, pipeline 4445 had no workflow. Pipeline 4456 then succeeded after the lower merge. Looking up #796’s base today would classify both with the same base.

[The weekly collector](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/Reports/ci_cost_circleci.py#L145-L175) skips these empty records. The current response cannot tell a title opt-out from a missing workflow. The v2 response for pipeline 4982 also had an empty webhook body. [07a](07a-ci-migration.md#would-the-weekly-report-notice-a-lost-job) must distinguish an observed charge from proof that a workflow was expected.

### What did the workflow rename hide?

We used [the existing cost test fixture](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tools/Reports/Tests/test_ci_cost_circleci.py#L128-L183) with simulated provider responses. In both trials `iOS CI` passed at 30 seconds for 100 credits. A second workflow failed at 40 seconds and passed on retry at 50 seconds. Each attempt cost 10 credits. Only its name changed between trials.

| Name in the replay | Reported PR credits | Credits for failures | Reported seconds to green |
| --- | ---: | ---: | ---: |
| `Web CI`, a recognized historical name | 120 | 10 | 50 |
| `Site checks trial`, an invented name | 100 | 0 | 30 |

[The PR collector](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Tools/Reports/ci_cost_circleci.py#L176-L211) excludes unknown workflows when attributing costs to PRs. Renaming the only workflow in a third trial dropped the entire PR check. These numbers describe the experiment, not a live billing error. [07a](07a-ci-migration.md#would-the-weekly-report-notice-a-lost-job) must account for this when changing workflow names or membership.

**What happens when the last old run leaves the report?** On December 28 we replayed the [workflow history fixture](https://github.com/kyleve/Stuff/blob/f1c317d9cd5b56613973bcb55a65fa21d51f9ac1/Tools/Reports/Tests/test_ci_cost_circleci.py#L17-L38) against [the weekly reader](https://github.com/kyleve/Stuff/blob/f1c317d9cd5b56613973bcb55a65fa21d51f9ac1/Tools/Reports/ci_cost_circleci.py#L50-L89). We used one synthetic successful run per active name. The reader accepted `iOS CI` alone and both `iOS CI` and `Validation example` together. With only a `Validation example` run in the date range, it raised `Missing CircleCI workflow history`, even when the provider still listed both names. A successful week of overlap cannot prove the report will work after a rename.

### How often do root commands change?

On December 26 we examined the 200 first-parent commits ending at [this branch’s base on main, `3e223343a`](https://github.com/kyleve/Stuff/tree/3e223343afbcef56e9cabac7b5902b62820598c4). All [22 current root commands](inventory.md) have Git mode `100755`. Nineteen use shell. The other three are `prototype`, `sync-agents` and `xcstrings`.

| Commits on main | Any root command changed | A root shell script changed | `./test` changed |
| --- | ---: | ---: | ---: |
| Most recent 100 | 9 | 9 | 8 |
| Preceding 100 | 8 | 6 | 5 |

We read `git log --first-parent --diff-merges=first-parent --raw --no-renames -n 200 3e223343a`. Count each commit once per column if a root path was executable before or after the change. We inspected interpreter lines on both sides for the language comparison and checked counts against path history. The two extra commits changed [`prototype`](https://github.com/kyleve/Stuff/commit/2193072f6a1c988f797c77c14c3b6cf0923d8ca0) and [`sync-agents`](https://github.com/kyleve/Stuff/commit/c954dd31e00b85b7a473ec341d193e188106867e).

Seven of the nine hits in the first row also changed `.circleci/` or `.github/workflows/`. This sample includes work on test selection itself. It measures how often a path changed, without establishing how many PRs would cost more after [06a](06a-command-ownership.md). [08](08-affected-checks.md#what-if-a-root-command-changes) measures the additional work separately.

[Main was three commits further along](https://github.com/kyleve/Stuff/tree/b0ed47b824c8e3f6e3de59002981cb766ad81093) when we verified the sample. Repeating the same count there gave 15 hits in 200 commits. The two non-shell examples had just moved out of the window.

We compared ten pairs of trees in a disposable Git repository with `git diff-tree --raw --no-renames -r -z`. The before and after modes and paths identified all eight command changes, including moves, permissions and a new Ruby command. A nested implementation edit and a README edit left the launcher alone. This checks the available Git evidence only.

### Can we rename the prototype launcher?

Yes, on this branch. The [CircleCI worker on main](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/CI/web_worker.py#L147-L166) and [the worker on #819](https://github.com/kyleve/Stuff/blob/d28bf75878f426a06f33a5b115a351ee664a1f5e/Tools/CI/web_worker.py#L89-L108) run `./prototype build` to build Station Type. Each worker serves its output on localhost at `/Stuff/subway-tile/` for [Playwright](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/CI/web_worker.py#L220-L235). [GitHub Pages](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/.github/workflows/installer-pages.yml#L43-L60) publishes a separate copy [built by InstallerKit](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/InstallerKit/installer_update_site.py#L82-L104).

Since [05.1](05.1-installer-and-editor.md#outcome), the [browser worker](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/CI/web_worker.py#L90-L108) and [Pages assembly](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Pages/stage.py#L94-L101) each build their own copy with [Station Type’s builder](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/SubwayMosaic/site.py#L97-L122). Neither uses the prototype launcher. Moving the rename alone to an older branch would break its browser tests.

The 33 [prototype policy](../../Tools/Web/Tests/test_prototype.py) and [command tests](../../Tools/Web/Tests/test_prototype_command.py) passed with the existing name. In a disposable copy the new filename updated help automatically, but diagnostics still named the old launcher. After updating those and the test fixture, both suites passed all 33 cases. From another directory the renamed command could read an earlier log and preserved a malformed server record. This first trial used simulated tooling.

### Can a product share the server without using the prototype command?

Yes. The [current parser](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Tools/Web/prototype.py#L356-L388) rejects zero or two project arguments for all six actions. In a disposable project, `logs ""` and `logs .` both read that project’s log. [Path resolution](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Tools/Web/prototype.py#L32-L38) treats an empty value as the working directory. The proposed explicit check rejected all three invalid forms and accepted `.` for a sample project’s check and build.

The owner wanted to keep managed previews for Station Type. We tried plain `astro dev` first. Astro 7.4.0 started a background process in our agent session. We stopped that process and used an available loopback port for a separate trial with the [existing ownership checks](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Tools/Web/prototype.py#L114-L179).

In a disposable copy we started the editor with the old launcher, renamed the module and pointed both callers at it. The editor’s npm scripts found and reused the same process. We removed both root launchers, read the original server’s status and log through npm and stopped it. A busy port blocked a second project. One [interaction](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Web/SubwayMosaic/tests/browser/agencies.spec.ts#L68-L75) passed in desktop Chromium and phone-sized WebKit with `MOSAIC_URL` set. With both launchers still absent the workspace could start, inspect and stop a second preview. We verified the port closed.

The updated command and policy suites passed all 33 cases. The editor check reported no diagnostics across 181 files. The [production builder](../../Tools/SubwayMosaic/site.py) emitted 16 files without either launcher. These trials used copies of the sources with the installed dependencies. They did not exercise LAN access, a physical phone, the default port or the entire browser suite.

### What can the three Astro sites share?

At [`40379338f`](https://github.com/kyleve/Stuff/tree/40379338fdb9f6f5a8de27a23e9157b416749160) all three [npm workspaces](../../package.json) use one pinned Astro, lockfile and [build launcher](../../Tools/Web/astro_site.py). [Browser experiments](../../.agents/skills/planning/references/browser-prototypes.md) use that installation too. They need no workspace registration. We verified that npm accepts each workspace directory after `-w`. All three have `check` and `test:unit`. Only [Flyover](../../Web/Flyover/package.json) and [InstallerKit](../../Web/InstallerKit/package.json) already have `dev` and `preview`.

**Flyover.** In a disposable copy we removed only [the exporter](../../Tools/Flyover/flyover_export.py). Both `npm run dev -w Web/Flyover -- --help` and the corresponding `preview` request failed on [the CLI import](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Tools/Flyover/flyover_cli.py#L8-L16). Calling [the viewer](../../Tools/Flyover/flyover_site.py) directly worked without the exporter, app registry or root launcher. With [a synthetic atlas](../../Tools/Flyover/Tests/Support/flyover_test_support.py) and a stand-in server, dev staged the same two files and preview the same six. Both excluded an extra file, rejected absent input, propagated exit 17 and removed temporary outputs. This did not test a live viewer. The direct call used a positional path and bypassed [public path handling](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Flyover/flyover_cli.py#L75-L125). [06b](06b-web-tooling.md) must preserve those checks.

**Station Type.** [Playwright](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/SubwayMosaic/playwright.config.ts) defaults to port 4397. [The CI worker](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/CI/web_worker.py#L89-L115) builds and serves an isolated copy and overrides that address. [Flyover’s browser suite](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/Flyover/playwright.config.ts) starts its own fixture server. That difference motivates a workspace-owned editor test in 06b. A combined build or shared catalog would add dependencies to both sites.

### Which editor did the test open?

On December 27 we copied the tracked inputs from [8ca8ff3f4](https://github.com/kyleve/Stuff/tree/8ca8ff3f4fd9f1c53c45850ec985f00fed106491) into disposable Mac checkouts with Node 24.22.0, npm 11.19.1, Astro 7.4.0 and Playwright 1.64.1. We used `npm ci --offline` and the installed Chromium and WebKit. These are local trials for [06b](06b-web-tooling.md). CI jobs, shipped sites and the current commands are unchanged.

We built a working editor at `/`, served it on port 4397 and made the current [editor page](../../Web/SubwayMosaic/src/pages/index.astro) throw during the build. We ran [the direct sign link test](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/SubwayMosaic/tests/browser/lightbox.spec.ts#L162-L178) with `mise exec -- npm run test:browser -w Web/SubwayMosaic -- --project=desktop -g 'a direct sign link defers'` and two workers, recording line and JSON results.

| Source | Target selection | Requests to the old editor | Outcome |
| --- | --- | ---: | --- |
| Broken | Current local default | 4 | Passed |
| Broken | Proposed fresh build | 0 | Failed at the build |
| Broken | Fresh build with `CI=true` and an inherited `MOSAIC_URL` | 0 | Failed at the build |
| Broken | Explicit local `MOSAIC_URL` | 4 | Passed against that URL |

With a working build, we pointed both the local override and the worker’s internal address at the previous server. CI mode made zero requests to it. The explicit local run made four. Shutting down the chosen preview failed the test with a connection error.

We alternated the same working test six times per option, reversing the order each pair. Median wall time on this Mac was 1.75 seconds fresh and 1.09 seconds with an explicit preview. The 0.66-second difference is a local observation. It informed [the local default](#q-59). The [published route](../../Tools/Pages/stage.py#L78-L102) remains Pages’ responsibility.

### Can the web worker stop the test server?

We paused one extra Chromium case after visiting each site. We triggered [the worker’s alarm](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L26-L64) and tried [06a.5’s group cleanup](06a.5-ruby-scope.md#commit-2--stop-the-timed-command-and-its-writers) with a timed wait and with SIGTERM. We tried the existing Flyover server and a trial Station Type server launched through [Playwright’s `webServer` option](https://playwright.dev/docs/test-webserver), including graceful shutdown for the editor. A successful Flyover test also left a temporary viewer on disk.

With the pinned launcher, each server ran in a separate process group. Both still accepted connections 0.4 seconds after the command returned in all three interruptions. We stopped the trial servers explicitly. [The current editor worker](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L89-L115) already serves its own build in process. Moving the editor to another detached server would have introduced this failure there.

We moved the listener into [Playwright global setup](https://playwright.dev/docs/test-global-setup-teardown) for each product. We read the small built sites into memory, removed the staging directories and listened on available loopback ports. All ten runs closed their ports. We checked success, an assertion failure, SIGTERM, a wait expiring after 5.5 seconds and the same forced alarm for each site. Both assertion failures retained JSON and a trace ZIP. These probes started after the page loaded. A forced kill during an earlier build can still leave scratch files.

In a separate trial a successful leader’s child wrote a file after [the old worker](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L49-L64) returned. [The shared owner](../../Tools/process_group.py) stopped it on exits 0 and 23. Two commands lasting 0.5 and 0.6 seconds exhausted one budget of 0.9 seconds with inherited or captured output. No third command started. This uses one owner for each command and the existing deadline mechanism. [The 13 models](../../Specifications/Where/README.md) cover other protocols. The stimulus and resulting socket, file and process states are directly testable here.

### What stayed the same in both browser runs?

We ran `mise exec -- npm run test:browser -w Web/Flyover` and the corresponding `Web/SubwayMosaic` command with the [worker’s reporter, output and two-worker options](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L182-L201) and `CI=true`. The original editor used `mosaic_site`. The trial used the two in-process servers with [the editor’s GitHub download](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Web/SubwayMosaic/tests/browser/renderings.spec.ts#L30-L38) removed. Each row matched by project, file, suite, case title, Playwright ID, expectation, result and retry. The existing verifier accepted all four reports.

| Workspace | Projects | Current | Prototype |
| --- | ---: | --- | --- |
| Flyover | 6 | 199 passes, 5 skips | 199 passes, same 5 skips |
| Station Type | 3 | 76 desktop, 76 phone, 8 rendering passes | 76 desktop, 76 phone, 8 rendering passes |

Removing one project’s results failed each check. Removing Station Type’s `test:browser` script instead silently dropped the editor from [the existing list](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L168-L182). [`npm query .workspace`](https://docs.npmjs.com/cli/v11/commands/npm-query/) gave us the installed workspaces’ locations and scripts in one call. Checking for a missing command beside the suite caught the omission. With Python unavailable, `--list` still found all 364 cases without building a site.

We installed a fourth workspace, `@stuff/fourth`, in a separate copy of the npm workspace definitions. The same query identified all three browser suites. We ran only the new one. Its two Chromium projects passed and the existing verifier accepted the report. Adding a third configured project without any results made verification fail.

In an isolated Git repository with local LFS objects, `mise exec -- npm run setup:browser --workspaces --if-present` restored a pointer to the exact BART lettering PNG and verified 52 tracked files. A failed fetch stopped setup. The validator rejected an unresolved pointer, a missing file, a symlink, non-PNG bytes and an empty inventory. The signature check says nothing about rendering accuracy. The eight rendering cases still compare the images.

### What does a preview need to import?

We removed the Flyover launcher, exporter, app lookup, registrations, publication module, recorder and Apple Xcode helper from the scratch checkout. We used [`write_capture`](../../Tools/Flyover/Tests/Support/flyover_test_support.py) for a second, unregistered app, added the local marker and built the viewer separately for `preview`. Both npm commands displayed Gallery and its image in Chromium. Restoring just the launcher let `./flyover` serve from an unrelated directory. We changed the original PNG after startup. All four servers kept the copied bytes and excluded an extra file.

The npm preview refused a missing directory, the checkout root, a linked root, an unmarked directory, a nested link and a capture without the viewer. The proposed [import rule](06b-web-tooling.md#commit-1--open-a-capture-without-loading-the-recorder) passed in the [lint fixture](../../Tools/Architecture/Tests/python_imports.py) and failed when we put an exporter import inside a function in the shared Astro helper.

An early trial returned status 2 for `--port -1` via npm and 1 via the launcher. Sharing the parser restored status 1. For six cases each in dev and preview, both commands agreed on status, standard output and final diagnostics. The npm usage line lists only its own commands. Restoring an eager export import prevented the launcher from reaching its path check while npm still worked. Both commands failed, but only npm reported the protected path. That is why [the launcher test](06b-web-tooling.md#commit-1--open-a-capture-without-loading-the-recorder) needs the diagnostic.

With one foreground runner, InstallerKit’s `retired` dev and preview sessions served byte-identical feeds and six active manifests. We sent SIGINT and SIGTERM directly to the npm or root process across all six sessions. Using `exec` in npm scripts let the Python owner finish cleanup. We observed exits 130 and 143, closed ports and no remaining preview directories.

We also injected [an unconfirmed stop](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/process_group.py#L17-L18) into both modes of both products. We made the installer preview self-contained before releasing the prepared catalog. All four cases raised the error, printed the retained path and kept the serving files intact. All four cleaned up on exit 17. We reran the six live sessions and the 13 managed prototype command tests after separating the foreground helper. These were separate trials of the proposed handoffs. We did not run a full hosted job or record an app.

### What belongs in the lint command?

On December 26 we timed one sequential pass at `40379338f` with existing local caches. [`./test --architecture-only`](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L313-L335) took **37.36 s**, including **36 Bumper rule tests**. Eight other checks together took **10.41 s**. Those were the [six GitHub Mac formatting steps](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/.github/workflows/ci.yml#L24-L44), [Swift layout](../../Tools/Architecture/swift_layout_lint.py) and [npm lint](../../package.json). These timings describe the current commands on this Mac. They cannot predict the cost of an entire proposed lint run or CI.

[The direct import and layout tests](../../Tools/Architecture/Tests) passed all five cases. Both suites include a real checkout scan alongside their examples. [The CircleCI builder](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/.circleci/config.yml#L149-L155) repeats layout and checks the generated project’s dependencies. Tuist accepts some transitive imports, so its inspection cannot replace the [direct import check](../../.bumper/RULES.md#direct-imports).

The three [Astro type checks](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/CI/web_worker.py#L163-L169) passed separately with `mise exec -- npm run check --workspaces`. The npm lint regression command passed eight Node and 24 Python tests. We also hid `rg` by setting `PATH=/usr/bin:/bin` for [`./sf-symbols --lint`](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/sf-symbols#L41-L52). It reported a missing executable and still printed “SF Symbol lint passed”. [06a](06a-command-ownership.md#what-should-lint-check) must distinguish “no matches” from a failed scan.

### Which local requests trigger unrelated work?

On December 26 we checked [`40379338f`](https://github.com/kyleve/Stuff/tree/40379338fdb9f6f5a8de27a23e9157b416749160) after [06](06-region-release.md#outcome). The [real command](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L337-L354) `./test --skip-architecture PeriscopeMacrosTests` passed. The four top-level calls included a [Flyover command test](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) with a real viewer build, simulated capture and **17 viewer tests**, **2 attribution tests**, **37 backup tests** and **28 macro tests**. The SwiftPM output reported zero XCTest cases before the 28 Swift Testing cases.

The two Ruby suites also passed when invoked directly with `mise exec -- ruby`. Neither appears in the [normal tool inventory](../../Tools/Testing/tool_tests.py). Of the checked-in automation callers, [the GitHub Mac step](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/.github/workflows/ci.yml#L161-L171) depends on the macro shortcut to run both. The [web worker](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/CI/web_worker.py#L153-L171) requests workspace units and the Flyover command separately. The [backup upgrade driver](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb#L315-L327) needs a particular Swift test and its configuration. The [skill’s handoff](../../.agents/skills/upgrade-where-backup/SKILL.md#handoff) promises a Ruby regression result. Today the driver gets it implicitly from `./test`. A narrower command would lose that evidence.

We ran 25 scenarios with the real shell command and [stand-ins for external programs](../../Tools/Testing/Tests/test_xcode_command_contracts.py). We traced the requested commands. No iOS tests ran in this simulation. [Earlier traces](#what-did-the-command-traces-show) explain the two environment flags.

| Request or fault at that revision | What the shell actually started |
| --- | --- |
| `WhereCoreTests` or the upgrade driver’s `--only` | Flyover, attribution, backups and focused units. A simulated backup exit 39 stopped the driver’s test request before generation. |
| `--snapshots`, a named Where image bundle or an image filter file | Flyover and attribution before snapshots. No backup suite. |
| `--all --only WhereCoreTests/Suite` | All four host calls plus filtered units. Replacing `--all` with `--everything` also started the whole snapshot suite. |
| `--snapshots --only WhereCoreTests/Suite` | Unfiltered images plus filtered units. The [documented rerun](../../.agents/skills/running-tests/references/snapshots.md#select-coverage) uses a filter from the image scheme itself. |
| `--all WhereCoreTests` and the reverse order | A named unit and then, in the second run, all units. [An existing test](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Testing/Tests/test_xcode_command_contracts.py#L1093-L1146) protects this precedence. |
| Optional Mr Review checkout | The fixture’s named unit used the smaller scheme. Its host request ran only the product runner after Bumper configuration and lint. This checkout lacks that app. |

We also traced three mixed requests with the same fake Xcode. A named bundle and two `--only` identifiers alongside `--only-file` reached [the unit command](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L584-L597) with only the file. An [image filter](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L451-L460) was lost the same way. An empty file passed validation when a separate `--only` had already supplied an identifier. These traces establish what the wrapper forwarded. They do not establish which tests Xcode would run.

### Where should the private commands live?

We compared two layouts using `mise exec -- python3 -B -m Tools.Testing.tool_tests --list` and [the current path rules](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/repository.py#L45-L63). Of **833 cases**, 127 belong to `Testing`. Moving only `profile_results.py`, `flaky_results.py` and their tests puts eight cases in `Apple` and leaves 119 in `Testing`. The projected total stays 833. Both tests disappear under `Tools/Apple/Testing/Tests`. Keep them directly under `Tools/Apple/Tests`.

We projected the direct Python imports from the checkout onto each layout. The Apple commands use [shared test readers](../../Tools/Testing/xcode_results.py). Putting a caller of Apple execution inside `Tools.Testing` would add a package cycle through different files. A [separate caller](06a-command-ownership.md#what-belongs-in-a-root-command) avoids that return dependency.

Moving the readers with the commands would also break the cycle. We counted 15 Python files to move in that version and five other Python callers to update, including all three CircleCI readers. The four-file version leaves those readers alone. This comparison models paths and direct imports only. It excludes the [Swift scanner](../../Tools/Testing/GroupedTestSuites.swift), command strings and fixture copies. Repeat discovery and real lint after moving code.

### What can a failed run tell us?

We gave [the reporting commands](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Testing/Tests/test_xcode_command_contracts.py#L1272-L1329) identical fake tools in temporary checkouts. Both returned 29 on a build failure. With a test exit of 65 and usable results, profiling returned 65. Flakiness analysis returned zero and reported the observed mix of passes and failures.

We then supplied malformed results for the only suite run. With either a passing or failing child, `./flaky` warned, reported “No flaky tests detected” and replaced the previous report. [The reader](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Testing/flaky_results.py#L204-L251) keeps useful partial results, but an entirely unreadable run provides no evidence. [Q-51](#questions-and-resolutions) covers that distinction.

One more trial fed [the suite reader](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Testing/flaky_results.py#L20-L48) one failure and one skipped or incomplete outcome for three requested runs. It classified both cases as flaky with one failure out of three. Neither case included a pass. [Count actual observations](06a-command-ownership.md#which-helpers-should-the-specialist-tools-share) in both the full runs and the retries.

With a [synthetic Xcode result](../../Tools/Testing/Tests/test_xcode_results.py), an isolated retry had two `Repetition` children, one pass and one failure. Without a summary, [the retry reader](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Testing/flaky_results.py#L37-L66) reported only the parent failure. With a malformed summary it accepted a negative failure count. These examples exercise the reader directly. Verify the real Xcode output during execution.

### What Ruby imports remain after 06?

A read-only scan with the [pinned Ruby](../../.mise.toml) 3.4.10, Prism 1.5.3 and TSort reproduced [the inventory](inventory.md#what-is-actually-tangled) at `40379338f`. We found 46 Ruby files, 43 distinct literal relative imports and no cycle. We counted calls with no receiver or an explicit `Kernel` receiver. A method name alone also matched `Marshal.load`.

Of eight computed file loads, [five are fixed paths](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands). The other three depend on discovered files, the checkout root or the trusted installer controller. [The earlier injection trial](#what-can-a-ruby-package-enforce) supports the proposed lint rule. Neither scan establishes complete runtime dependencies.

### What did the Fastlane gem prove?

On December 26 at [`7bd894335`](https://github.com/kyleve/Stuff/tree/7bd894335a50efdc5ac124c0eeb2057cf80a6ff6), we copied [the workflow](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/signing_workflow.rb) into a disposable local gem. The caller supplied the controller directory. The gem exposed a factory, kept its workflow class private and dropped the Ruby checkout helper. With Ruby 3.4.10 and Bundler 2.6.9, `bundle lock --local` added only the local gem and its dependency on the existing Fastlane. Frozen `bundle check` passed with 2.241.1. In a clean process the pinned Fastlane parser loaded the scratch Fastfile through that bundle and listed all three lanes.

We built and unpacked the gem, then loaded only its packaged library from outside the checkout. [Twelve adapted workflow cases](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/Tests/signing_workflow_test.rb) passed with 68 assertions. The trial used fake actions and temporary profiles, the real Python profile checks and Gym’s real export configuration checks. This trial kept the Ruby workflow. The [December 27 trial](#what-if-the-profile-and-project-agree-on-the-wrong-app) exercises the proposed Python handoff.

We also called the archive lane from the scratch Fastfile with its frozen path bundle, fake Match and Gym actions, a separate source directory and stand-ins for the project and profile tools. The valid case reached both actions for Where. Supplying the source as the controller stopped before Match. Changing only `WHERE_AUDIENCE` after regeneration stopped between Match and Gym. This tests the lane wiring without signing or Apple services.

| One change at a time | Result | What to keep |
| --- | --- | --- |
| Rename a private file and change its internal import | The unchanged public call still returned `Where Development`. | One public entry. |
| Omit that helper from [the gemspec’s files](https://guides.rubygems.org/specification-reference/#files) | The frozen local path bundle loaded. Requiring the unpacked gem failed. | Smoke-test the packaged files without the development copy. |
| Add a conditional `require 'stuff_signing'` inside the helper | Ruby loaded the cycle even with the condition true. Relative-only lint missed it. Resolving the gem name with Prism and TSort exposed both files. | [Check both import forms](06a.1-fastlane-gem.md#which-imports-can-cross-the-boundary). |

A separate in-memory example made [file replacement](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/file_transaction.rb) import [agent files](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/Agents/agent_files.rb). No file cycle appeared. Grouping the files by owner exposed the loop because [the installer](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/Agents/agent_skill_installer.rb) already uses file replacement. The Python ports can use [both existing checks](04.2-python-fixtures.md#outcome). The temporary Ruby tools need no new package system.

### Which settings must the controller protect?

[The Ruby workflow](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/signing_workflow.rb#L141-L148) sets the team after reading required settings. [The final Python check](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/signing_profiles.py#L178-L201) merges the same settings last. In memory, we changed one expected value at a time. A wrong team, bundle ID, profile UUID or signing style failed as expected. Repeating the wrong value in `required_settings` made each case pass.

None of [the three registrations](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-signing-apps.json) overlaps those keys. This is a risk for a future descriptor. [06a.1](06a.1-fastlane-gem.md#which-code-chooses-the-build) now rejects those keys in the registration.

### Can each controller check its own inputs?

We ran the actual unsigned probes from [the local snapshot of main](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/InstallerKit/signing_preflight.rb) and [the branch](https://github.com/kyleve/Stuff/blob/7bd894335a50efdc5ac124c0eeb2057cf80a6ff6/Tools/InstallerKit/signing_preflight.rb) in separate processes. Both used the same synthetic project and workspace, fake Xcode responses and a nested Mr Review app. The selected source’s Ruby files would abort if loaded.

Both passed. Changing one controller’s required setting for Mr Review failed only its probe. Reversing the change reproduced the opposite result. These revisions use the same Ruby code. This supports calling each checkout’s own probe during the transition. The [follow-up](#which-controller-catches-a-new-app) uses different implementations and real generated source.

### What if the profile and project agree on the wrong app?

On December 27 we exercised the existing [archive lane](https://github.com/kyleve/Stuff/blob/3e223343afbcef56e9cabac7b5902b62820598c4/Tools/InstallerKit/signing_workflow.rb#L43-L75) and a private gem prototype based on [06a](https://github.com/kyleve/Stuff/tree/d1b5b3303b247f76fd61ac29af6bd5c50c7aa030). Both ran through Fastlane 2.241.1’s own Fastfile parser. Device registration, Match, profile decoding and the actual build were stand-ins. Gym’s option checks and plist generation were real.

We used the [development and beta widget IDs](../../Apps/Project.swift#L33-L59) in fake Xcode responses. Both lanes requested development. A valid-looking beta profile alone stopped both. Making the regenerated widget report beta too let the original lane call the build. [Keeping the initial ID by target](06a.1-fastlane-gem.md#what-crosses-between-python-and-ruby) stopped the prototype before a second generation. This is a reproduced validation gap. It says nothing about whether Xcode would sign that input.

- **Real project.** The proposed lane ran `./ide --no-open` twice on a separate checkout. The initial query resolved Where’s three development IDs. The second generated project selected all three synthetic UUIDs. Gym kept the UUIDs and the Development iCloud setting despite a conflicting Match suggestion.
- **Failure points.** Reversed rows passed. Missing, duplicate or extra rows stopped before Match. Changing only the regenerated audience, team, ID, profile specifier or signing style stopped before Gym. A failing fake decoder’s stderr reached the old lane’s log. The prototype captured both streams and reported the target alone.
- **Who supplies the rules.** A selected source with incompatible registration and failing controller files still built through the fake actions. Substituting that directory as the controller failed before Match. Local refresh and registration reached fake Match in write mode. Simulated CI rejected both and kept archives read-only.

After review we replayed 30 cases through the disposable Fastfile with synthetic inputs. Three archive paths, registration and refresh succeeded. The other 25 stopped as expected, including a failed project check before device registration. These trials exercise the handoffs without signing, building an IPA or changing a keychain.

### Which controller catches a new app?

We generated the exact [06a head](https://github.com/kyleve/Stuff/commit/d1b5b3303b247f76fd61ac29af6bd5c50c7aa030) once. The [Ruby check on main](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/InstallerKit/signing_preflight.rb) and the proposed Python check under system Python 3.9.6 ran in separate checkouts without a bundle. Both passed for Where. Changing just one checkout’s required audience failed only its check, [in both directions](06a.1-fastlane-gem.md#can-one-controller-hide-a-broken-one).

We also simulated the [rollout](06a.1-fastlane-gem.md#can-one-controller-hide-a-broken-one) using nested checkouts and fake Xcode responses. First, the deployed Ruby probe and proposed Python check both passed. Then we replaced the deployed probe with Python and both checks passed again. With both scripts present, a broken Python import failed without invoking Ruby. A missing candidate command failed even with the old probe present.

A separate synthetic requirement set to `null` passed when the matching Xcode key was missing. We repeated the trial with explicit key and string checks. It failed as intended.

Throw and Mr Review were absent from the real project. Synthetic projects exercised both single-target lanes, nested directories, missing components, links and files. We then added Example and ExampleWidgets to the [app list](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-apps.json) and [signing rules](https://github.com/kyleve/Stuff/blob/3685c04e25080da1710eb037f546bf0eca4f661b/.github/installer-signing-apps.json) in the proposed controller alone. With matching project inputs, the unmodified prototype reached the fake build. Requiring a preview audience and returning production for the widget failed only the proposed check. The deployed controller knew nothing of Example. Neither CI logic nor the gem needed a fourth app case.

### How will the gem tests run?

At `d1b5b3303`, `mise exec -- python3 -B -m Tools.Testing.tool_tests --list` reported 712 Python and 145 Ruby cases. Move the five [preflight cases](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/Tests/signing_preflight_test.rb) to the project owner. Split the 12 [workflow cases](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/Tests/signing_workflow_test.rb) between project policy and Fastlane behavior. Keep [four profile cases](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/Tests/test_signing_profiles.py) with Python and [nine state cases](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/Tests/signing_state_test.rb) with their current owner through 06a.1. Account for behavior rather than preserving counts.

A small launcher fed two nested gem tests to the existing runner. Minitest ran outside Bundler and started a child with the frozen bundle. The real Fastfile exercised the prototype and fake actions. With a required helper omitted from the gemspec, the lane test still passed and the isolated package test failed. No files, an empty file and a wholly skipped suite each failed. The [delivery](06a.1-fastlane-gem.md#3-private-gem-and-required-suite) repeats these checks with the migrated suite.

The existing [worker](../../Tools/InstallerKit/circleci_archive.py) imports the same profile module before mise. With the prototype in place, `prepare --help` and all 15 synthetic worker tests passed with system Python 3.9.6 and site packages disabled.

With Ruby 3.4.10 and Bundler 2.6.9, moving the Fastlane pin to the local gem preserved every locked external version. `bundle exec fastlane lanes` listed all three lanes. We repeated the [omitted helper and conditional cycle trials](#what-did-the-fastlane-gem-prove). Only the isolated load caught the omission. The extended Prism check diagnosed both edges, direct private imports, a path back to tests or checkout helpers and computed loads. A gemspec containing an abort did not execute. These are static checks of supported imports.

With the prototype and launcher present, `mise exec -- npm run lint:imports` kept all 11 contracts after extending the download and publication rules. Importing the project module from download or importing setup or publication from the project each broke the expected rule. With the added endpoints in the fixtures, all 24 Python import tests passed.

### Can setup stop launching itself?

On December 27, 2026 we compared [the controller at `dfa7bb40d`](https://github.com/kyleve/Stuff/tree/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit) with a disposable Python launcher. The [public command](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/signing_command.rb#L12-L79) parses setup, the [private setup command](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/installer_setup.py#L235-L267) parses again and [refresh](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/installer_setup.py#L148-L178) starts the public command again. The figure in [06a.2](06a.2-signing-operations.md#why-did-setup-enter-the-command-twice) counts repository argument parsing, excluding Fastlane’s own processing.

We used the [setup fixture](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/Tests/test_installer_setup.py#L23-L75) outside the controller, with fake Git, GitHub, mise and Fastlane. We added a registered `fourth-app` under `Apple/Apps/Fourth` and varied the source, label and process result. The same 19 cases ran on both paths. The command and test directories contained spaces and Unicode.

| Observation | At `dfa7bb40d` | Python trial |
| --- | --- | --- |
| Successful setup, public command entries / refreshes | 2 / 1 | 1 / 1 |
| PR checks / enable writes / publication requests on success | 4 / 1 / 1 | 4 / 1 / 1 |
| Ambient password and key path visible to `gh variable set` | Both | Neither |
| Registration or source `ide` removed by fake PR install | Stopped before Bundler | Stopped before Bundler |
| Refresh exit 42 through setup / directly | 42 / 42 | 42 / 42 |
| Refresh killed by SIGTERM, setup / direct child | 143 / signal 15 | 143 / signal 15 |
| Failed bundle check with status 47 | 1 and install hint | 1 and install hint |

The [checkout](../../Tools/InstallerKit/installer_setup_pr.py#L90-L98) verifies `ide` **before** preparing the PR tools. Removing the second command also removes the later check unless the launcher takes it over. A label first observed after checkout and lost after refresh stopped enablement. First observing it after refresh and losing it just before publication left `FOURTH_APP_DISTRIBUTION_ENABLED` set. Neither case published. The trial also read back that variable through [enabled app discovery](https://github.com/kyleve/Stuff/blob/e0fe5aaea80dcd29abe43ebc69e3c9b0bc078dbe/Tools/InstallerKit/installer_apps.py#L134-L143).

On system Python 3.9.6 the 32 setup, credential and Where cases passed before and after changing only the fixtures’ file lists for the new layout. A sandbox warning on standard error required rerunning the prototype suite outside the sandbox. Direct operations worked without setup modules. A caller’s `Tools` package on `PYTHONPATH` could shadow the controller at startup. [Python’s `-E`](https://docs.python.org/3.9/using/cmdline.html#cmdoption-E) kept the controller import working. `-I` also dropped the checkout itself. This experiment ends at the lane arguments. [06a.1](06a.1-fastlane-gem.md#verification) separately exercised the gem.

### Which Python loads the checker?

The command trial stopped at the lane boundary. A second trial ran the proposed launcher from a temporary source through the controller’s frozen bundle, real Fastfile and private gem. A mise stand-in passed the lane name and arguments to the [existing fake actions](../../Tools/InstallerKit/Fastlane/test/support/fastlane_actions.rb). We put a conflicting `Tools` package on `PYTHONPATH`.

Both the archive and local maintenance cases failed inside [the project call](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/Fastlane/lib/stuff_signing.rb#L72-L80). The first interpreter ignored the caller’s path but still passed it to the child. Clearing `PYTHONPATH` and `PYTHONHOME` for the whole lane worked. Applying `-E -B -S` at the child also passed both cases and all 48 assertions. [Step 1](06a.2-signing-operations.md#1-replace-the-command-and-remove-the-return-trip) chooses the narrower change at the interpreter that loads the checker. A separate run through setup reached the same fake actions and made one simulated write to `WHERE_DISTRIBUTION_ENABLED`.

### What if the app ID stays the same?

In eight more cases we held GitHub’s registrations constant and changed the controller or the reply to a write. At `dfa7bb40d`, editing the app name or scheme during either PR installation or refresh still allowed enablement. [Setup](06a.2-signing-operations.md#who-can-enable-distribution) in the revised trial compared both selected entries again. All four edits stopped the next operation. Editing another app and moving `main` without changing the selected entries both passed.

The fake service then recorded a variable write or dispatch and returned an error. The revised setup preserved the child status and warned that the write was unconfirmed. The 32 cases passed again after updating the assertion about a failed enable request. These are local checks between synchronous operations. We found no applicable protocol model. Revisit protocol verification if operations can overlap or machines become reusable.

### Can a failed archive clean up without Bundler?

[CircleCI supplies a fresh macOS VM per job](https://circleci.com/docs/guides/execute/using-macos/). The [archive job](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L407-L469) runs cleanup once. [`when: always`](https://circleci.com/docs/reference/configuration-reference/#the-when-attribute) covers earlier step failures. A cancellation that kills the job or the job’s runtime limit can prevent it. CircleCI also documents [end-of-job teardown](https://circleci.com/docs/reference/configuration-reference/#the-teardown-attribute). Moving cleanup past the artifact step would change the job’s ordering. Keep that ordering here.

On December 27 we ran the [old wrapper](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/.github/installer-signing.sh) and a disposable Python replacement in temporary homes. Only a fake `security` was on the command path. The fake mise could start Ruby 3.4.10 or fail with 47. We injected a failed unlock after keychain creation.

| Next action on the same test machine | At `dfa7bb40d` | Python trial |
| --- | --- | --- |
| Break the bundle and request cleanup with deletion set to fail | Stopped at Bundler. All six state files remained. | Reached deletion. Only the recovery record and failed keychain remained. |
| Invoke cleanup again with the bundle still broken and deletion working | Stopped at Bundler again | Restored both paths in order and finished without credentials |
| Add a warning on stderr to a successful two-path list read | Tried to restore three entries | Restored the two stdout paths |

With a working bundle, a failed deletion still left both secret files in the old state. Its [separate profile record](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/signing_state.rb#L29-L55) also survived stops just before claiming the profile directory or just after releasing it. Cleanup then insisted on a missing marker even though the directory was empty. Conversely, a replacement state directory with a copied empty marker passed the old ownership check.

The trial stored [one recovery record](06a.2-signing-operations.md#what-if-preparation-fails-halfway). We stopped the process at 12 points during preparation and nine during cleanup, including claim creation, release, individual file removal and retirement. A fresh process could clean up after each stop. A second cleanup had nothing left to do. A stop outside the active directory’s lifetime can leave a private scratch directory containing at most a non-secret record. Ten error and search-list cases and 23 ownership cases included an empty list, failed restore, deletion that falsely reported success, links, copied state, unexpected profiles and a second owner.

We also took search permission away from the runner directory with all six old files still inside. The old shell guard returned success. The revised guard returned failure for this case, a linked runner and a file in place of the runner directory. Both wrappers handled genuinely absent paths and ordinary cleanup. We restored access and verified recovery on the same simulated runner.

At `dfa7bb40d`, `python3 -B -m Tools.Testing.tool_tests --group InstallerKit --group Where --group CI --list` listed 296 cases, including nine Ruby state cases. `python3 -B -m Tools.InstallerKit.fastlane_tests --list` listed ten. The [nine Ruby cases](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/Tests/signing_state_test.rb) and [three wrapper cases](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Tools/InstallerKit/Tests/test_installer_signing_command.py) passed before the trial. The trial used the macOS `security(1)` command contract for `list-keychains -d user` and `-s`. The fakes exercise our sequencing and arguments. They cannot verify macOS behavior, the hosted runner or erasure of credentials. We used no real keys, keychains, signing services or publication.

### Which Ruby tests would a port miss?

The [46-file scan](#what-ruby-imports-remain-after-06) still matched `7bd894335`. `mise exec -- python3 -B -m Tools.Testing.tool_tests --language ruby --list` found **140 cases in 21 files**. Listing Minitest methods separately found **37 Where backup cases and two CreditKit generator cases**. These 39 run through [the host commands](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip). Use these counts to find callers, then check the behavior each case protects.

Running the same command without `--list` passed all 140 cases on the Mac. In the restricted environment, two stderr assertions caught Xcode filesystem diagnostics. The unchanged suite passed outside it. Running `mise exec -- ruby` on [the backup suite](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb) and [the attribution suite](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb) separately passed all 39. These results describe `7bd894335`.

Counting the 43 `.rb` files, `sync-agents`, Gemfile and Fastfile alone misses [embedded Ruby in CI and Python](06a.5-ruby-scope.md#which-calls-escape-a-file-inventory). A search for invocations matters as much as the file count. The optional Mr Review runner was absent.

### Can attribution trust the dependency list?

On December 27 we took the [Where report inputs](../../Apple/Apps/Where/App/attribution-sources.json) at [`bfc02e88d`](https://github.com/kyleve/Stuff/tree/bfc02e88d2a0abfd0a0ba0eb4c44d89b2230a5ec) into disposable directories. The [Ruby reader](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Shared/CreditKit/Tools/generate-attribution.rb#L143-L200) and a Python trial using [SwiftPM’s evaluated manifest](https://docs.swift.org/main/documentation/packagemanagerdocs/packagedumppackage/) agreed on 25 targets, six linked external packages and three shipping libraries. We used Swift 6.4.2 from Xcode 27.2, Python 3.12.16 and Ruby 3.4.10 on macOS.

![Changing one WhereCore dependency. Ruby counted a comment and lost two valid links. SwiftPM recognized the actual declarations in all four inputs.](illustrations/attribution-graph.svg)

Change just the [ZIPFoundation product link](../../Package.swift#L192-L199). Commenting it out left Ruby’s `--check` green. A space before the colon in `package :` or using a Swift constant instead of a literal made the same report look stale. Even a syntax error passed. SwiftPM rejected invalid syntax. Adding a real link to `swift-snapshot-testing` promoted it to library in both readers. A commented link promoted it only in Ruby.

Use `swift package --package-path <package> --scratch-path <temporary> dump-package`. The default invocation created build directories. The explicit scratch directory kept the copies clean. The old macro fixture needed a tools version and a real `Package.swift`. A local dependency appeared as `fileSystem`. A bare name appeared as [`byName`](https://docs.swift.org/main/documentation/packagedescription/target/dependency/), which can denote a product or a target. This trial measured declarations, without building an app or resolving packages.

We fed both writers the checked-in notices through a stand-in for `gh`. It answered only requests for the 41 full repository and revision pairs derived from the lockfile and tool and skill pins. Both produced the committed 361,505 bytes. A second 518-byte report matched for binary selection, quoting, Unicode, CRLF, missing title and revision fallback. Repeating this with full revisions in place of fixture abbreviations preserved the bytes. A malformed location and an abbreviated pin failed before the first request. The replay verifies requests and output. It cannot establish the current contents of GitHub.

Offline, changing a version or order, removing a pin or emptying a notice failed. Changing a revision behind the same displayed version, editing nonempty notice text or removing the license name passed. [Step 1](06a.3-python-tools.md#1-which-libraries-does-where-ship) can reject an unreadable credit locally. Only generation fetches the pinned text.

### Which imports and suites were invisible?

The [existing import checker](../../Tools/Architecture/python_imports.py) covered 241 Python files. It missed [Where’s archive test](../../Apple/Apps/Where/Tools/Tests/Commands/test_where_archive.py). Adding only CreditKit as another root still let a shared tool import a product that used a different shared module. Neither file imported itself indirectly.

In a copy of the tracked Python sources, `mise exec -- npm run lint:imports` with `Tools` and `Apple` as roots counted 248 files including six trial CreditKit files. Valid public use passed. We broke the direction from products to shared tools, a private import and a cycle between packages separately. A fourth app entered the scan automatically. Adding a return import failed. RegionKit still rejected an unknown owner. The 25 existing import checks passed with the wider scan and again with the CreditKit rules in the test checkout. With stand-in modules for all four moves, all 15 contracts held. A private backup import, an import from the icon library back into Where and a cycle through the backup command each failed separately.

We also put competing `Apple` and `Tools` packages on `PYTHONPATH`. System and pinned Python loaded the caller’s package with `-B`. Both loaded the checkout’s backup probe with `-E -B -S`. A copied `./test` still inherited the conflict until we removed the override for the child.

The [two host suites](#which-ruby-tests-would-a-port-miss) still passed separately at `bfc02e88d`. In a copy of [the command fixture](../../Tools/Testing/Tests/test_xcode_command_contracts.py) we switched both callers to small Python host suites with fake Apple tools. Twelve `./test` runs distinguished broad, focused, delegated and artifact requests. Eight faults stopped the command. Each suite failed independently when missing, empty, all-skipped or red. The [workflow guard](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/Tools/CI/Tests/test_ci_workflows.py#L196-L234) accepted both proposed commands in memory and rejected 12 changes including a wrong suite, a masked failure and a missing offline check. These are caller trials. Neither product suite has moved yet.

### When did an unverified ZIP look verified?

We exercised the [converter](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Apps/Where/Tools/upgrade-backup.rb) and [driver](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb) in a disposable copy with a synthetic v8 ZIP and its unpacked directory. The v12 records matched independently constructed expectations, including the supplied device, model and nickname. Both preserved all 102,409 bytes of a binary attachment and the original inputs. We compared decoded records and file bytes, ignoring ZIP timestamps. Missing identity, conflicting model, future version and Boolean version failed conversion.

- **Overwriting.** The driver rejected an existing destination. A stand-in for mise created a file after the driver checked the path. The real converter replaced it. In a Python trial two simultaneous hard links to one new destination installed one complete file. The loser reported a conflict.
- **Verification.** A stand-in for `./test` returned zero without decoding. The driver announced success. A nonzero exit left the ZIP. In a separate copy the real test launcher forwarded the exact selector and configuration and rejected zero completions. The fake Xcode process could still report a different passing case and exit zero.
- **Checking the result.** With synthetic Xcode results the [existing readers](../../Tools/Testing/xcode_results.py#L95-L117) let us require exactly the requested pass in a new work directory. Skipped, other, empty, malformed, duplicate, failed, stale and nonzero runs all failed that rule. [Step 2](06a.3-python-tools.md#2-when-is-a-where-backup-verified) still needs real production decoding of generated data. No user backup or simulator was involved.

### Which build did the installer pick?

In copies of [Where’s installer](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Apple/Apps/Where/install#L116-L127) we used generated app directories with markers A and B and replaced all build and device commands. We paused `a/Stuff` after its build, let `b/Stuff` finish, then resumed A. Both installed **B** in the fixture. The installer keys its products and inventory by the last path component.

In a separate copy of [the project and its helpers](../../Apps/Project.swift#L36-L78) without generated files, we ran `mise exec -- tuist dump --path Apps` with pinned Tuist 4.200.5. Evaluation took 0.85 s, a repeat 0.13 s, and a changed manifest 0.40 s on this Mac. There was no project generation, package installation or device access. A Python reader joined all three visible Where run schemes to the expected configurations, bundle IDs and icon names. It ignored the hidden `Where` scheme. Duplicating or hiding a visible scheme, dropping a configuration, changing the type of an ID or disagreeing on the icon failed.

For Debug we replaced `"AppIcon"` with `"AppIcon" + "Solid"`. Tuist returned `AppIconSolid` for both the compiler and Where. In a copy with the same change, `./icons --remove solid --dry-run` proposed removing the primary. The [literal search](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Tools/Icons/icon_catalog.rb#L211-L219) refused the equivalent `"AppIconSolid"`. [Steps 3 and 4](06a.3-python-tools.md#3-which-checkout-owns-this-device) can share the evaluated settings. This is evidence about the project description, before Xcode builds.

### Can pruning erase a live claim?

A claim records which checkout owns a simulator’s unique ID (UDID). We ran two copies of the current [simulator command](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/simulator#L334-L389) against the same disposable registry and a stand-in for `xcrun`. We paused at the inventory read, without relying on timing.

| What we changed | What happened at `bfc02e88d` |
| --- | --- |
| Prune read an empty list. A second process claimed C before prune resumed. | Prune erased the new claim for live C. |
| A vanished and B had its name. | Resolution refused B. Prune forgot A. The next resolution took B. |
| We requested recreation with both A and B present. | The command deleted A and adopted B without creating anything. |
| We deleted A, looked up the same name and deleted again. | The second delete removed B, even when B became available only after the first deletion. A different-runtime B survived. |
| A was gone. Creation returned C but recording C failed. | The old claim remained. A later lookup correctly refused to adopt C. |
| We changed the saved owner to a missing checkout without changing the filename. | Prune deleted the device despite the inconsistent owner. |

On this Mac `fcntl.flock` and the shell’s `/usr/bin/lockf` excluded one another in both directions. A stand-in child holding an inherited descriptor kept the lock after its parent closed it. Both `--shared` calls picked the same first available ID and warned about duplicates. Only the booting call waited. Neither wrote a claim. [Step 3](06a.3-python-tools.md#who-may-delete-a-simulator) must still exercise interruption through the new launcher.

### Which files survive a failed change?

In disposable copies of Where’s catalogs we ran `./icons` with the current Mac resizer. A three-appearance add produced three 1024-pixel app images and two 840-pixel previews. Dry runs changed no destination. Refresh reproduced the previews exactly and removal restored the original manifest values. A second ID `pRiDe` was accepted next to `pride`. Asking to remove `pRiDe` picked the first entry, Pride.

A small Python trial applied file and directory replacements, a deletion and an insertion on the local filesystem. Ten injected failures around renames restored all originals. Failing one restore kept its backup beyond staging cleanup and let other restores finish. Two failed backup removals left the new set installed and both paths available. A directory containing a relative skill link worked. Replacing a link itself or overlapping paths failed.

An interrupt delivered just after moving an original left one path missing in the naive trial. On both Pythons we recorded the signal and finished the operation before acting on it. Both `SIGINT` and `SIGTERM` left two new files on success and two original files on a forced rename failure. [Step 4](06a.3-python-tools.md#what-can-the-user-retry) makes no crash recovery promise.

**Baseline for all four steps.** On December 27 the five groups `CreditKit`, `Where`, `Environments`, `Icons` and `Shared` in `mise exec -- python3 -B -m Tools.Testing.tool_tests` listed and passed 52 Python and 63 Ruby cases. The two separate Ruby host suites passed 2 and 37. Use this inventory to trace behavior. Apply [the retention rule](#which-checks-should-survive-a-trial) before adding a permanent check. The trials used disposable files, local tools and simulated external calls. No production code changed.

### When does setup need YAML?

[Before refinement](https://github.com/kyleve/Stuff/blob/1bf1555caea60d833a2b41ef15aa3272dda77b2b/Plans/2026-12-23-repository-boundaries/06a.4-agent-bootstrap.md), disabling Ruby’s YAML reader let plain sync and `--git-add` finish. Both `--check` and `--install` reached it even with an existing skill. Add and update also validate fetched candidates. Neither system Python 3.9.6 nor pinned 3.12.16 provided YAML in isolation.

The following December 27 trials used [`1bf1555ca`](https://github.com/kyleve/Stuff/tree/1bf1555caea60d833a2b41ef15aa3272dda77b2b), macOS 27 on Apple silicon, mise 2026.10.25, Python 3.12.16, uv 0.14.0 and Ruby 3.4.10. All changes to commands, manifests and inputs stayed in disposable directories.

### Can mise report a failed install?

[Postinstall](https://mise.jdx.dev/hooks.html) ran even on a no-op install and on a Mac with only `mise install python`. The latter had no uv. On both Mac and Linux, with both tools present but an empty package cache and no network, the hook failed. **Mise warned and returned 0.** A Python executable was left on disk without the parser. Running the same preparation explicitly returned failure. Supplying the cached wheel and retrying succeeded. `MISE_NO_HOOKS=1` correctly skipped the hook. Repeated installs entered it once per invocation.

The Mac also passed from an empty mise and uv home with only the two tool pins and no hook. Mise warned that one GitHub attestation per tool could not be checked and accepted the remaining attestations. The [Linux guest](https://github.com/crc-org/vfkit/tree/v0.6.4) ran Alpine 3.25.1 on arm64 without a network or shared disk. We supplied the pinned binaries and, for the warm run, a cache containing the matching musl wheel. These were parser and hook trials with a stand-in for skill fetching. They did not exercise the full Linux installer on the cloud image.

For [the Mac comparison](06a.4-agent-bootstrap.md#what-do-i-run-after-cloning), start with no Tuist marker and keep manifests unchanged. Run [today’s launcher](https://github.com/kyleve/Stuff/blob/1bf1555caea60d833a2b41ef15aa3272dda77b2b/ide) with `--bootstrap --no-open` and then `--no-open`. Compare the proposed `./setup` and `./xcode --no-open` sequence. Real mise ran the two-pin configuration with and without the hook. The platform, package, skill and Git commands logged their arguments. We counted installer calls (3 → 1), setting `core.hooksPath` (2 → 1), Tuist installs (1 → 2) and generations (2 → 2). Making skill installation exit 54 stopped the proposed sequence before hook activation or generation.

### Where can the parser live?

| Delivery tried | What we measured | Maintenance cost |
| --- | --- | --- |
| [Locked uv project](https://docs.astral.sh/uv/concepts/projects/sync/) under `Tools/Python` | A 32-line lock for Python 3.12. Only PyYAML installed. Worked on both platforms. | One environment per checkout. The first setup needs a wheel. |
| [Root workspace](https://docs.astral.sh/uv/concepts/projects/workspaces/) dependency group | Also installed only PyYAML on Mac. The root lock grew from 13 to 105 lines. | Shares lock changes with the catalog and needs a group-specific Python constraint. |
| Bundle the reader | 17 source files and the notice from [PyYAML 6.0.5](https://pypi.org/project/PyYAML/6.0.5/) compressed to 42,559 bytes. The ZIP loaded on both platforms. | Track third-party code and reproduce the archive on updates. Upstream requires Python 3.10 or newer, so an import on 3.9 gives no support guarantee. |

Both uv layouts still installed only the catalog with `uv sync --locked --offline --no-cache --no-editable --package installer-catalog` in a separate empty environment. The root group would work. The separate lock keeps unrelated changes apart. The [license at PyYAML’s 6.0.5 revision](https://github.com/yaml/pyyaml/blob/49e3d3a50246d84656b8670c10a5256119be9de8/LICENSE) matches the 1,101 bytes in the PyPI source release. CreditKit can use its existing GitHub source.

We also tried the unchanged 118,102-byte [ruamel.yaml wheel](https://pypi.org/project/ruamel.yaml/0.19.1/). Direct ZIP imports failed on both Mac interpreters. Repacking it with a namespace directory worked, but its SourceForge project would need a new notice source in [CreditKit](../../Apple/Shared/CreditKit/README.md). [Explicit setup](#q-71) removed the reason to ship either library in Git.

### Can the reader run without writing?

In the prepared project, run the same parser with a fresh cache per command. `uv sync --check --locked --offline`, `uv run --locked --offline` and even `uv run --no-sync --offline` each left ten entries in the new cache tree on Mac. The environment’s Python with `-E -s -B` left the temporary home and checkout unchanged, even with a conflicting `yaml.py` on `PYTHONPATH`. With that environment under `Tools/Python` we discovered 814 Python cases, ran the 46 existing Ruby agent cases and passed all 16 Python import contracts covering 285 sources.

On Mac, moving `yaml` out of the environment but leaving its version metadata in place made `uv sync --locked` report success while `import yaml` failed. An offline retry with `--reinstall-package pyyaml` restored the module from cache. Setting the project environment explicitly left a separate active environment and its marker untouched.

On Mac and Linux a [SafeLoader](https://pyyaml.org/wiki/PyYAMLDocumentation) restricted for skills agreed with [the existing metadata reader](https://github.com/kyleve/Stuff/blob/1bf1555caea60d833a2b41ef15aa3272dda77b2b/Tools/Agents/agent_skill.rb#L43-L58) on the names and descriptions of 13 owned and four installed skills. Of 23 synthetic inputs only two changed. Ruby treated unknown and Python-specific tags as data. The trial rejected both. Both readers accepted duplicate keys, so do not claim duplicate detection.

The [Ruby workflow bridge](../../Tools/Testing/workflows.py) and ordinary PyYAML safe loading interpret bare `on` as a boolean. Ruby’s JSON conversion made it `"true"`. Using a separate safe reader that treated only true and false as implicit booleans restored `on`. Once we corrected that key in each Ruby comparison, all five GitHub documents and CircleCI matched recursively, including types, job conditions, aliases and nulls. The trial read the documents without executing their contents.

### Can the workspace trust an installation marker?

With Xcode 27.2 and Tuist 4.200.5 we ran `./ide --no-open` with hooks disabled on a disposable checkout. A fresh local package directory took 13.25 s including generation. Three warm runs took 1.72, 1.64 and 1.65 s. Invalidating the marker twice and touching the unchanged manifest once gave 2.29, 2.36 and 2.32 s. The median difference was **0.67 s**. These are workspace preparation times on one Mac. We did not build the app.

Moving only `Tuist/.build/checkouts/SFSafeSymbols` aside left [the marker](https://github.com/kyleve/Stuff/blob/1bf1555caea60d833a2b41ef15aa3272dda77b2b/ide#L237-L244) current. Generation failed on a missing `Package.swift`. Invalidating the marker restored the checkout and generated successfully with Git restricted to local transfers. The tracked tree was clean.

On December 27 [main’s controller](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/InstallerKit/signing_workflow.rb#L65) still launched `ide` in the selected source. So did [#819’s controller](https://github.com/kyleve/Stuff/blob/d28bf75878f426a06f33a5b115a351ee664a1f5e/Tools/InstallerKit/signing_workflow.rb#L65). Only `ide` was present at the four heads labeled `installable` on that date, [#759](https://github.com/kyleve/Stuff/tree/eff6d3e39693d2d48d53a4100971b65ab4acf234), [#753](https://github.com/kyleve/Stuff/tree/744e86480cdb6c2e0413c463bab9e328c4684632), [#714](https://github.com/kyleve/Stuff/tree/e64fa7c415582415ae96128e858711513aa65786) and [#295](https://github.com/kyleve/Stuff/tree/c19517f15c0685a0336384c8c35264773ce59b1c). We generated the workspace, then renamed the launcher. Both unsigned checks still passed on Where and its two extensions. This verifies inspection only. [The new command](06a.4-agent-bootstrap.md#when-can-a-pr-be-signed) still needs a real generation trial.

### What survives a failed skill install?

We supplied [the current command](https://github.com/kyleve/Stuff/blob/1bf1555caea60d833a2b41ef15aa3272dda77b2b/sync-agents) with two local Git remotes. Hiding the second left the first skill installed. The session hook said it would link only owned skills but linked both the owned and installed skills. Restoring the second source and retrying completed all three links. Placing a simulated retained backup beside the first skill made ordinary sync link that directory too.

Adding a skill with the same name as an owned skill replaced its contents. A linked ignore file was correctly refused. A separate `--git-add` after an add staged no earlier changes, whereas a combined add staged the two metadata files and preserved unrelated staged work. A locked index still returned success. These observations inform [the write boundary](06a.4-agent-bootstrap.md#what-can-a-failed-sync-leave-behind).

### Which tests actually need Ruby?

On December 27 we tried [06a.5](06a.5-ruby-scope.md) in disposable copies of [`327c8dbbc`](https://github.com/kyleve/Stuff/blob/327c8dbbcf9fcae218d3617305a2b00a1d9f1940/Tools/Testing/tool_tests.py). The old general command discovered 854 Python and 18 Ruby cases. The [Fastlane command](https://github.com/kyleve/Stuff/blob/327c8dbbcf9fcae218d3617305a2b00a1d9f1940/Tools/InstallerKit/fastlane_tests.py) listed ten more. [The split](06a.5-ruby-scope.md#what-changes-for-a-contributor) moves all eleven import and checkout cases to Fastlane and replaces seven command cases with eight. Three Python discovery cases changed with the runner interface.

We used Mac Xcode 27.2 and a clean Ubuntu 24.04 arm64 guest with Git LFS, mise, the [pinned tools](../../.mise.toml) needed for Python and web tests, `Tools.Python.prepare` and `npm ci`. Linux had neither Ruby nor Swift. On Mac we disabled mise Ruby and put failing Ruby and Bundler commands first on PATH.

| General tool command | Observed outcome |
| --- | --- |
| Original `--language python` on Ubuntu | 854 discovered. Three workflow setup errors prevented 26 cases from starting. Of 828 started, one workflow case errored, three discovery tests and one shell fixture failed and four Mac-only cases skipped. |
| Trial on Ubuntu | 862 discovered, 857 passed, five Mac-only skips. Three require Xcode’s SwiftSyntax, one stamps installer metadata and one checks [Swift help](#why-did-swift-fail-on-help). |
| Trial on Mac | Same 862 records by case, group, language and file. All passed. No blocked command ran. |
| Separate Fastlane trial on Mac | 21 passed. Minitest ran outside Bundler. The real frozen lanes used synthetic actions. |

Run `Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests` with and without `--list`. Use `mise exec --` on Linux for the installed tools. A clean path matters. Before providing Git LFS and putting mise in its setup location, four hydration errors and two website failures obscured the comparison.

With Ruby blocked, [the three focused commands](06a.5-ruby-scope.md#acceptance-and-verification) passed 172, 240 and 208 cases respectively on the final Mac prototype. These groups overlap.

The 39 Reports and 21 CircleCI helper cases passed separately on Mac system Python with `-B -S`. On Ubuntu, `./tla-check -- LaunchLifecycle` fetched the pinned Java and TLC without Ruby. Then `./tla-check` passed all 108 cases across 13 specifications offline. [The action](https://github.com/jdx/mise-action/blob/v5/action.yml#L51-L54) can supply mise alone. We did not run a modified hosted workflow.

### What did the workflow tests miss?

All five GitHub workflows came back from [the Ruby bridge](https://github.com/kyleve/Stuff/blob/327c8dbbcf9fcae218d3617305a2b00a1d9f1940/Tools/Testing/workflows.py) with the trigger named `"true"`. Plain PyYAML also treated `on` as a boolean. With [a safe loader](https://pyyaml.org/wiki/PyYAMLDocumentation) limited to workflow rules, all six parsed documents, including CircleCI and 25 jobs in total, matched the old JSON after correcting just those five keys. We kept global defaults unchanged, verified booleans, nulls and an alias, and rejected a Python-specific tag.

We ran the CI, Flyover and Pages workflow and staging modules with Ruby blocked. All 29 cases passed. Flipping either archive condition failed a routing case. Removing `always()` initially passed all six examples. [GitHub applies a default success check](https://docs.github.com/en/actions/reference/workflows-and-actions/expressions#status-check-functions) in its absence, so a failure could suppress its own report. Checking for the status function caught the deletion. An unknown call and a wrong controller argument also failed.

### Which controller still needs Ruby?

On December 27 [main at `b0ed47b82`](https://github.com/kyleve/Stuff/blob/b0ed47b824c8e3f6e3de59002981cb766ad81093/Tools/InstallerKit/signing_preflight.rb) had the old preflight and `ide`. From a disposable copy of main, `mise exec -- ruby Tools/InstallerKit/signing_preflight.rb . "$source"` accepted the existing generated Where Development project. From the PR source, `/usr/bin/python3 -B -S -m Tools.InstallerKit.signing_project check --source "$source"` accepted the same app, share extension and widget. These are inspections. They exercise neither [launcher compatibility](06a.4-agent-bootstrap.md#when-can-a-pr-be-signed) during real signing nor a release.

### Can a successful step leave a writer?

Yes. On Mac system Python 3.9 we ran the same short process tree through [the old Ruby body](https://github.com/kyleve/Stuff/blob/327c8dbbcf9fcae218d3617305a2b00a1d9f1940/.circleci/config.yml#L264-L298) and a Python wrapper around [the existing group owner](../../Tools/process_group.py). Both returned 0, 37, 143 for TERM and 53 for a failed pipeline with `pipefail`. When a leader returned zero with a child waiting to write, only the old wrapper allowed a file to appear after success.

With a one-second budget the trial returned 124 in 1.30 seconds after a cooperative writer finished cleanup and in 11.09 seconds after terminating a writer that stayed alive after TERM. Sending TERM only to the wrapper returned 143 and stopped a cooperative supervisor’s separate worker group. Sending INT only to the wrapper returned 130. Both the leader and its writer received INT and stopped. When we forced a permission error on checks for group exit after a successful child, the wrapper returned 1 with a diagnostic. The command ran once. We checked leader and child PIDs. Use these timings as observations only.

The [web worker](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Tools/CI/web_worker.py#L49-L64) starts its own session. We replayed one successful command that starts a short-lived writer. The outer wrapper stopped the writer when it launched that command directly. With `web_worker.run` in between, the writer survived and wrote a file after success. Using `Tools.process_group` to own the inner group prevented the write. [06b](06b-web-tooling.md#4-discover-suites-and-check-their-results) verified both successful exit and cancellation.

A [wait timeout](https://docs.python.org/3.9/library/subprocess.html#subprocess.Popen.wait) alone leaves cleanup to the caller. [Group signals](https://docs.python.org/3.9/library/os.html#os.killpg) reach members of that group. They cannot cover arbitrary detached processes. We compared all six commands and budgets in parsed config. No CircleCI worker or live capture ran. This is local process ownership with no change to publication or retry protocols. No existing model covers the wrapper. The ordering failures reproduced with bounded processes and readiness markers.

### Why did Swift fail on help?

Ruby’s temporary directory helper stripped `ü` from the old test’s prefix. Python kept it. With this Xcode, `swift-driver` trapped when `TMPDIR` contained `ü`, even with a UTF-8 locale. Varying just the home or working directory succeeded. We kept a plain temporary cache path, put the Unicode and spaces explicitly in the working directory and ran all 22 commands on Mac. The Linux guest could run 21.

The [unlaunchable tool fixture](https://github.com/kyleve/Stuff/blob/327c8dbbcf9fcae218d3617305a2b00a1d9f1940/Tools/Testing/Tests/test_xcode_command_contracts.py#L1180-L1194) used a missing interpreter. Bash 3.2 on Mac returned 126 and Bash 5.2 on Ubuntu returned 127. Using `#!/bin` in the executable fixture makes both shells reject a directory as the interpreter with 126. The production pipeline stayed unchanged.

### When will Mr Review need to change?

[The first PR, #741](https://github.com/kyleve/Stuff/blob/1657bbd06b6141087bed4d12dea610ce6c3fcccb/Apple/Apps/MrReview/Tools/host_tests.rb), already calls `Tools/repository.rb`. [#742](https://github.com/kyleve/Stuff/blob/ea28baa6a4766543058999c40d0eb2d6e7082703/Apple/Apps/MrReview/Tools/host_tests.rb) and [#714](https://github.com/kyleve/Stuff/blob/e64fa7c415582415ae96128e858711513aa65786/Apple/Apps/MrReview/Tools/test.rb) each contain nine Ruby files under the product plus the [root Ruby launcher](https://github.com/kyleve/Stuff/blob/e64fa7c415582415ae96128e858711513aa65786/mr-review). All three have the API package. Only the last has app sources. Main and #820 have neither. This makes [two source checks](06a.5-ruby-scope.md#how-does-mr-review-join) useful even though the optional runner is absent here.

Using Node’s `path.matchesGlob` on the five Git trees, the package pattern matched #741, #742 and #714. The app pattern matched six Swift files, all on #714. We did not run GitHub’s `hashFiles`. [The #714 workflow](https://github.com/kyleve/Stuff/blob/e64fa7c415582415ae96128e858711513aa65786/.github/workflows/ci.yml#L388-L410) also checks for `Tools/test.rb` before renderer setup and server compilation. That stack must replace those guards and keep its Catalyst plugin check.

In a disposable fixture `./test MrReviewHostTests` returned 0 or 37 with the Python stand-in, 2 with the API but no runner and 1 with no API. We inspected the other stack and ran no real Mr Review tests or Catalyst builds. [Q-76](#q-76) leaves those ports with that stack.

### Can a whole suite disappear?

Removing `package_test.rb` from both Git and disk left `fastlane_tests --list` successful with nine lane cases. The trial required the lane, package, import and checkout files as well as discovering new tests. It rejected the same removal, a missing indexed file, an empty file, a duplicate case, a broken load and an entirely skipped package beside passing lanes. Omitting `gym_options.rb` from the gemspec broke the unpacked gem check.

Before installing the frozen bundle the trial ran all nine import mutations without Fastlane. Prism checked 13 Ruby sources and seven local imports, down from 15 and nine. A new library helper passed. A new unrelated Ruby file, shebang command, gemspec, guarded cycle, private import, computed import and library dependency on a test each failed with the intended diagnostic. The first `./lint` run stopped at two broken [API guide links](../../.agents/references/api-design.md). After moving the links in the trial, both `./lint` and the exact upper PR command rejected the same untracked Ruby launcher. Removing it restored the standalone check. The [scope rule](06a.5-ruby-scope.md#when-can-the-general-ruby-runner-go-away) complements the invocation search because Prism only sees Ruby sources.

### What did the command traces show?

December 26. We traced the root commands at [`92e99aa4d`](https://github.com/kyleve/Stuff/tree/92e99aa4d7765a2eba1707f8ace8677feaddef18) with [the repository’s command fixture](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Tools/Testing/Tests/test_xcode_command_contracts.py). Real wrappers logged calls to stand-ins for Xcode, mise and other tools. These traces show what the commands request. They do not measure build time or prove a simulator result.

- **Same arguments, different checks.** We read [the Mac host step](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/.github/workflows/ci.yml#L159-L164) from YAML. Locally the macro request also runs the Flyover command test. The CI setting leaves it to the web job. Both invoke the attribution and backup tests. In three separate CI simulations, failing attribution, backup or macros returned 38, 39 or 47 respectively. Each failure stopped the remaining work in that step.
- **One more handoff inside Flyover.** These counts are top-level calls. The [command test](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L8-L17) builds the actual web shell and uses [simulated capture](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L31-L46). It also [runs the viewer units](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L549-L553) locally. The [web worker](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Tools/CI/web_worker.py#L161-L170) runs those units across workspaces first and sets `FLYOVER_UNITS_IN_WEB_JOB=true` to avoid repeating them. These are source observations. The replay stubbed the command test.
- **Different scopes.** Plain `./test` requested models, architecture, host checks and both native schemes. A focused Where unit request also invoked attribution, the Flyover command test and the backup regression. A focused Mr Review request used its smaller scheme without those checks. For the same Where export method, `--only` chose the full snapshot scheme while `--flyover-record` chose the dedicated scheme. [05’s actual capture](05-flyover-and-pages.md#execution-record) demonstrates why the distinction matters.
- **Same failed test, different results.** With simulated test exit 65, `./profile --tests-only --no-snapshots` returned 65. `./flaky --suite-runs 1 --iterations 2 --no-update` returned 0 and reported its observations. In a separate probe, two disposable checkouts with identical directory names shared a temporary home. The second [flaky run](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/flaky#L96-L112) cleared a marker in the first run’s results.
- **A directory move can lose tests.** [Existing discovery](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Tools/repository.py#L45-L65) assigned a hypothetical `Tools/Apple/Tests/test_flaky_results.py` to the Apple group. Neither `Apple/Tools/Tests/test_flaky_results.py` nor `Tools/Apple/Testing/Tests/test_flaky_results.py` was discovered. [Python import rules](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/.importlinter) start at `Tools`. Verify both the test inventory and the rules before choosing a layout.

Repository evidence suffices for [06a](06a-command-ownership.md). Measure actual jobs in [08](08-affected-checks.md#would-a-smaller-run-help). [`./profile --ci-shape`](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/profile#L51-L61) uses two cold build directories. [CircleCI](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/.circleci/config.yml#L472-L514) shares one build across test workers.

### Does either site need the other?

[The isolated builds](05.1-installer-and-editor.md#progress-and-execution-record) reproduced every installer and editor file. Mac CI and Pages now use the same [production editor builder](../../Tools/SubwayMosaic/site.py). It [caught a missing icon](05.1-installer-and-editor.md#what-would-a-broken-icon-do). [Retirement planning](../../Tools/InstallerKit/installer_distribution.py) also reads the published catalog. The [rehearsal](experiments.md#can-a-site-refresh-retire-both-apps) exercised that caller after a lost dispatch reply.

The [GitHub Contents response](https://docs.github.com/en/rest/repos/contents?apiVersion=2022-11-28#get-repository-content) supplies data and its file revision together. [Looking up the branch](https://docs.github.com/en/rest/git/refs?apiVersion=2022-11-28#get-a-reference) distinguishes a missing file from first use. [Access problems can also produce a 404](https://docs.github.com/en/rest/using-the-rest-api/troubleshooting-the-rest-api#404-not-found-for-an-existing-resource). Keep the normal read single and verify access on the absence path.

[GitHub retries](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/re-run-workflows-and-jobs) keep the event revision, but the [workflow](../../.github/workflows/installer-pages.yml) explicitly asks [checkout](https://github.com/actions/checkout#usage) for `main`. [05.1](05.1-installer-and-editor.md#how-do-we-switch-without-dropping-the-editor) rejects both obsolete installer commands before any build. Start a fresh run. The queue, submission and cleanup protocol is unchanged.

### What does a Flyover archive prove?

On December 26 at [`65b094ccb`](https://github.com/kyleve/Stuff/tree/65b094ccbd4584da374af77b0b098e19d95f73c0), we checked seven release records from December 20–26. We verified [the December 20 ZIP](https://github.com/kyleve/Stuff/releases/tag/flyover-atlas-50607442624-1) against GitHub’s digest and its clean source `c0d4cef26e`. On macOS we used the existing unpacker, copied only the capture files and built a fresh Astro shell. All 2,253 input files matched by hash afterward. That covers the manifest, 452 screenshots and 1,800 thumbnails across 64 screens and both phone profiles, totaling 452,550,322 bytes.

The Python validator accepted the rebuilt site. TypeScript read the manifest and selected thumbnails for all 452 images. This was a file and parser check. [03a](03a-flyover-trial.md#did-both-viewers-reuse-the-capture) exercised a changed viewer in a browser. The owner waived archive compatibility, so we stopped the historical viewer replay after one complete example.

Two temporary apps exposed a gap. With a registry containing Where and a second app, [the original bundle check](https://github.com/kyleve/Stuff/blob/65b094ccbd4584da374af77b0b098e19d95f73c0/Tools/Flyover/flyover_bundle.py) accepted both a two-app batch and a one-app batch that mentioned only Where. It also accepted a single light profile. The producer normally looped over all apps. The receiver could not independently detect omissions.

Removing HTML or JavaScript broke the same check even with intact capture data. A missing declared thumbnail broke validation of [the v1 example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) with matching temporary images. Both Python and TypeScript rejected schema 999. [05](05-flyover-and-pages.md#what-crosses-the-boundary) separates the checks and supplies expected membership from the producer’s trusted checkout.

### Can Where publish if Mr Review fails?

The owner chose [one recording operation per app](05-flyover-and-pages.md#what-if-only-where-succeeds), one shared Mac setup and a separate website under `/flyover/<id>/`. We tried Where and a **simulated** Mr Review against [`b2623bc33`](https://github.com/kyleve/Stuff/tree/b2623bc33301b4d01d59711e81d226c780fbfd05). The real registry has only Where. Adding a temporary declaration to the target list expanded [the snapshot inventory](../../Tools/Testing/test_runner.py) from six bundles to seven without changing its parser.

In a disposable Python harness we used the existing [export staging](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/Flyover/flyover_export.py), [fixtures](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/Flyover/Tests/Support/flyover_test_support.py), [workflow polling](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/circleci_pipeline.py) and [image versioning](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/Flyover/flyover_pages.py). We simulated native commands, a per-app loop, the artifact listing and the previous releases. A is the previous commit and B is the requested commit.

| Simulated result at B | Where test calls | Mr Review test calls | Inputs for the next build |
| --- | ---: | ---: | --- |
| Mr Review failed before or after writing files, tested in both app orders | 1 | 3 | Where B, Mr Review A |
| Mr Review succeeded on its third attempt | 1 | 3 | Both B |
| Mr Review returned success with no files | 1 | 1 | Where B, Mr Review A |
| Both tests passed but the Mac workflow failed | 1 | 1 | Both A |

All seven cases gave the expected inputs. When Mr Review failed twice and then passed, retrying the whole batch in an earlier comparison ran Where three times. Keeping the retry inside the loop ran Where once. This justifies accepting rare re-rendering after a failed test without trying to classify its failure.

The [old batch packer](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/Flyover/flyover_bundle.py) rejected a mixed-commit ZIP even though both fixtures passed individually. Each passed a separate archive round trip at its original SHA. Versioning the served copies preserved both source directories. [The viewer](../../Web/Flyover/src/scripts/controls.ts) reads its own manifest for the displayed commit. The fixtures used the old archive format. This trial did not exercise Xcode, a hosted Mac or deployment.

**Does sharing a Mac save setup?** In [the command fixture](../../Tools/Testing/Tests/test_xcode_command_contracts.py) with fake Xcode tools, we ran `./ide --no-open` and four focused `./test --only` invocations with host checks disabled. That generated the workspace five times and ran four architecture checks. With one `./test --architecture-only` and `--no-generate --skip-architecture` on each invocation we counted one generation, one architecture check and the same four test commands. [05’s worker rehearsal](05-flyover-and-pages.md#execution-record) subsequently ran the dedicated recording route with the real simulator.

**What needs protection during cleanup?** We used [the retention fixtures](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/Flyover/Tests/test_flyover_retention.py) with legacy tags to simulate six releases. Mr Review’s live capture was 29 days old and its latest was 22 days old. With Where as the one deployed tag, [the old calculation](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Tools/Flyover/flyover_retention.py) marked both Mr Review releases for deletion. Applying the same protection separately to each app kept both. No releases were changed.

### Does the same commit show the same screen?

The owner challenged an inference from unequal ZIP digests. ZIP timestamps and the real `build.generatedAt` can change even when every screenshot matches. We compared three verified releases of [`04ee600398`](https://github.com/kyleve/Stuff/commit/04ee600398a170de52c5b326573f2a8fbb910a63), all reporting Xcode 27.2 build 27B52, iPhone 17 and iOS 27.2. This separate investigation compared files and pixels without rebuilding the viewer.

| Daily run | Asset ID | “Add evidence” date and time in the light capture |
| --- | --- | --- |
| [December 23](https://github.com/kyleve/Stuff/releases/tag/flyover-atlas-51297838471-1) | 927113005 | Dec 23, 2026 · 1:40 AM |
| [December 24](https://github.com/kyleve/Stuff/releases/tag/flyover-atlas-51555499104-1) | 933624336 | Dec 24, 2026 · 1:39 AM |
| [December 25](https://github.com/kyleve/Stuff/releases/tag/flyover-atlas-51762952233-1) | 939798803 | Dec 25, 2026 · 1:40 AM |

We compared all 2,259 paths and file hashes across the three ZIPs, then decoded every differing PNG with the installed `sharp` 0.35.5. Only the generation time differed in the parsed manifests. **432 of 452 screenshots and 1,781 of 1,800 thumbnails were byte-identical.** Both Add evidence screenshots and their eight thumbnails changed with the clock. The remaining 18 screenshots and 11 thumbnails varied by at most one level per 8-bit channel. The cause of that smaller variation is unknown.

[The original fixture](https://github.com/kyleve/Stuff/blob/7b77d3afaa0dd5d79ba078e8c7a6369673c97206/Apple/Apps/Where/WhereUI/Sources/Preview/PreviewSupport.swift#L843) omitted the clock when it constructed [the model](../../Apple/Apps/Where/WhereUI/Sources/Model/AddEvidenceModel.swift). [The Flyover world](../../Apple/Apps/Where/WhereUI/Sources/Developer/Flyover/WhereFlyoverWorld.swift) already uses the fixed reference date. The owner chose a fixture fix and one successful daily capture per commit. Keep the true capture time and use the digest for transfer integrity.

### Can a retry start the same capture twice?

[GitHub concurrency](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/control-workflow-concurrency) serializes the daily controllers. It cannot stop work that [CircleCI](../../Tools/circleci_pipeline.py) already accepted. We compared two points at which [05](05-flyover-and-pages.md#when-can-we-start-circleci) could create a commit tag. In both designs a controller skips an existing tag.

| When the tag appears | Two GitHub runs | Four GitHub runs |
| --- | --- | --- |
| At publication | Two workers succeed | Same counterexample |
| Before the start request | 122 distinct states, no violation | 284 distinct states, no violation |

With a late tag, the first controller lost contact. The retry saw no tag, started a second worker and both succeeded. With an early tag a request rejected before worker start could retry and succeed. A failed or still-running worker stayed reserved. A pruned release left its tag intact. [The implementation checks](05-flyover-and-pages.md#acceptance-and-verification) must cover those sequences.

The trial modeled one terminal worker result and one publication. [The revised design](05-flyover-and-pages.md#when-can-we-start-circleci) retains the same reservation before launch and separates app tags from that reservation. Only the launch comparison carries over. The model does not cover per-app attempts, partial success, uploads or retention of several releases. Verify these separately.

The safety claim is verified only for these bounds and assumptions. Each accepted start creates one worker, [tag creation](https://docs.github.com/en/rest/git/refs#create-a-reference) is exclusive, only a confirmed rejection before a worker starts can clear the reservation, and nothing else rewrites tags or reruns a worker. An uncertain start can leave the commit reserved. The model establishes no automatic recovery, provider behavior or live deployment guarantee.

<details>
<summary>How to repeat the bounded retry trial</summary>

Recreate `CaptureAdmission` in a disposable copy under `Specifications/Where/CaptureAdmission/` and run `./tla-check CaptureAdmission`. Keep this trial outside normal test discovery. The [pinned runner](../../tla-check) checked the JAR and used PlusCal 1.11, tla2tools 1.7.4 and Temurin 21.0.8+9.

Model one commit and two or four serialized GitHub runs. Start with no tag, no publication and no jobs. Give each run separate check, reserve, start, observe, clear-on-rejected-start and publish actions. Allow interruption before starting, loss of contact after starting, and loss before publication. Let CircleCI complete any running job with success or failure independently of its controller. A separate retention action can remove one published release while preserving the tag.

| Case | Generated / distinct states | Depth | Result |
| --- | --- | --- | --- |
| `LateTag2`, `LateTag4` | 144 / 108, 131 / 98 | 11, 11 | `OneSuccess` falsified in both |
| `EarlyTag2`, `EarlyTag4` | 218 / 122, 494 / 284 | 16, 26 | Types, at most one success and valid publication verified for these bounds, no deadlock |
| `Retry2`, `Late2`, `Pruned2`, `Failure2` | 129 / 87, 34 / 28, 40 / 32, 51 / 40 | 12, 8, 8, 9 | Each deliberately negated reachability check failed as expected |

Check the same safety conditions for both tag policies. Count successful workers independently of publication. Require a tag and a successful job whenever a release exists. No fairness or progress claim. The model covers one SHA. Check stale drafts across commits and the proof of rejection in implementation. A local failure before submitting any request is another safe case to check outside this model.

</details>

### What did the Python trial change?

The [shared test area and InstallerKit](04.1-python-boundaries.md#where-was-the-cycle) used one another. Moving code to its consumers broke the cycle while keeping the generated web and native inputs identical. The [two cycle checks](04.1-python-boundaries.md#why-check-both-files-and-packages) cover files and whole packages. [Checking the file inventory](04.1-python-boundaries.md#can-a-green-check-miss-files) revealed that 33 Python files were missing from the first scan.

The downloader’s path to the uploader needed a different check. [Import Linter](04.1-python-boundaries.md#which-checks-failed) traced a new helper even when the import never executed. A package made the intended API visible. An isolated installation revealed a missing dependency, but even a declared dependency could be wrong. [04a](04a-signing-and-publication.md#what-can-a-caller-import) proposes a checkout package for the reader and keeps the catalog installed for its website caller.

### What if the IPA changes during the PR check?

On December 25 at [`f2fd50ffb`](https://github.com/kyleve/Stuff/tree/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81), the [publish command](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/installer_distribution.py#L271-L321) decoded the host plist three times across the command and [`finish`](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/installer_distribution.py#L50-L112). After a live PR check, [the uploader](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/github_releases.py#L69-L88) reopened the path to read and hash the file. We exercised the command with a synthetic Where build for `pr-42`, run 12, attempt 1. On `GET /pulls/42` the fake replaced the path with an equal-size IPA stamped for a different commit.

To reproduce the pair, use [the Where fixture](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/Tests/Fixtures/where_distribution_fixtures.py) for repository `fixture/Stuff` and feed `https://fixture.github.io/Stuff/updates.json`. Set `CFBundleExecutable` to `Where` and add `Payload/Where.app/Where` containing the UTF-8 bytes of `synthetic host` without a newline. Use forty `a` characters for the planned source A and forty `d` characters for the replacement D. Keep the controller commit separate (forty `b` characters).

Both files were 2,942 bytes. The current code uploaded D and issued a receipt for A. The service reported the correct digest for D. In a disposable copy we checked and uploaded a single bounded byte string. The upload and receipt then both identified A. [The comparison](04a-signing-and-publication.md#which-bytes-reach-github) tests a local file change, without evidence of one in production.

**Which checks belong together?** We ran [staging](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/circleci_archive.py#L70-L96), [download](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/InstallerKit/circleci_distribution.py#L32-L59) and publication separately. Each rejected changes to the eight installer stamps, bundle ID, three Where settings and one missing extension profile. Only publication rejected an invalid `CFBundleVersion`. [Throw stages without display versions](../../Tools/InstallerKit/Tests/test_circleci_archive.py). Keep those checks at publication. Only staging checked the signed iCloud environment.

#### Why split the checks?

We ran 13 inputs against each of three catalog states (newer, equal and older). With run 13 accepted and run 12 arriving, the original publisher rejected each of the seven run fields when changed alone. It skipped a dirty Git state, wrong Where setting, wrong bundle ID, bad version, missing extension profile and valid input. The first shared reader checked everything except versions up front. Four skips turned into errors. Keeping [the catalog comparison between the two groups](04a-signing-and-publication.md#when-does-the-publisher-skip-an-older-build) restored all 39 outcomes without another plist read.

#### Which dependencies disappeared?

Both CircleCI commands failed to load with `github_releases` blocked. In the trial a shared IPA reader served all three checks. The two commands shared the archive request and public GitHub read. All 31 [archive](../../Tools/InstallerKit/Tests/test_circleci_archive.py) and [download](../../Tools/InstallerKit/Tests/test_circleci_distribution.py) tests passed with the release client, distribution and feed commands, catalog writer and history blocked. The publish command worked with the signing registry removed.

[The shared fixture](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/Tests/Fixtures/circleci_distribution_fixtures.py#L1-L42) imported the archive command for its installer helpers. With `Tools.InstallerKit` blocked, the [pipeline](../../Tools/Tests/test_circleci_pipeline.py) and [Flyover](../../Tools/Flyover/Tests/test_flyover_distribution.py) suites failed to import. Moving just those helpers to InstallerKit test support let all 16 tests pass under the same block.

#### Can a retry recover?

We ran the real [GitHub client](../../Tools/InstallerKit/github_releases.py) against [a simulated release server](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Tools/Tests/Fixtures/github_releases_fixtures.py). Dropping a reply after the server stored each change gave the [three recovery cases](04a-signing-and-publication.md#what-if-github-saved-the-change). We discarded the first job directory and retried only publication on workflow attempt 2 with the original IPA. Each case recovered the same receipt for archive attempt 1. A missing label, a new head or a newer catalog build produced a skip (exit 0) without a receipt or further release writes. A bad digest, wrong size, incomplete upload, changed asset ID during publication or wrong final URL yielded no receipt on that attempt. After an ID change, a fresh retry verified the published asset without relying on a prior ID and needed no further writes.

On success [04’s consumer](04-tools-and-delivery.md#4-command-boundaries) saved once and requested Pages once. The catalog producer emitted `updates.json` and `manifests/where/pr-42/12-1.plist` pointing at the same asset. Removing the label before the consumer ran stopped both effects. A duplicate eligible receipt against the saved catalog repeated only the Pages request. We used an isolated copy without a Git remote. Keep [the duplicate test](../../Tools/InstallerKit/Tests/test_catalog_writer.py) on injected history so a synthetic SHA cannot trigger a remote fetch.

GitHub documents [the run and attempt counters](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#github-context), [published tag lookup](https://docs.github.com/en/rest/releases/releases?apiVersion=2022-11-28#get-a-release-by-tag-name) and [the possibility of a partial asset](https://docs.github.com/en/rest/releases/assets?apiVersion=2022-11-28#upload-a-release-asset). Preserve [the current API pin](../../Tools/InstallerKit/github_api.py), draft recovery and the stricter local rule against overwrites.

We replayed the current code and revised trial with `-B -S` on macOS Python 3.9.6 and the pinned 3.12.16. We simulated GitHub, CircleCI and the entitlement command. These checks cover command behavior and the local handoffs. They cannot prove cross-job byte identity, real signatures, device installation or provider behavior.

### Rehearsing the 04a handoffs

December 25, 2026. In a disposable copy of [#820 after 04.2](https://github.com/kyleve/Stuff/tree/f6c9a7573c126cd940c59f8de929af74648bb3cc), we tried [04a’s three steps](04a-signing-and-publication.md#steps). The [archive job on main](https://github.com/kyleve/Stuff/blob/3e223343afbcef56e9cabac7b5902b62820598c4/.circleci/continue.yml#L498-L560) matched [the stack](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/.circleci/config.yml#L406-L468) byte for byte. The [per-app workflow](../../.github/workflows/installer-distribute-app.yml) also matched.

**What changed for callers?** Renaming the reader’s private file required one re-export change and no caller edits. On Python 3.9.6 and 3.12.16, [12 startup checks](experiments.md#can-the-controller-still-start), 222 discovered Python tests and 83 focused tests agreed before and after. The full 222 Python tests and 11 installed catalog tests passed on the pinned runtime. In isolated processes, 13 staging and 18 download tests passed with publication imports blocked. The 17 pipeline and Flyover tests passed without InstallerKit.

**Would lint catch a regression?** The [small lint checkout](../../Tools/Architecture/Tests/python_imports.py) failed even for valid code because the new rules referred to absent modules. With stand-ins for those paths, its 10 existing tests passed. The trial checked all 164 Python files (161 plus three), kept five Import Linter contracts and rejected 21 bad imports, including a helper that reached the uploader. Public and intra-package imports passed. [Static analysis has limits](04a-signing-and-publication.md#what-can-a-caller-import).

**Do all three checks agree?** We temporarily required the existing `WhereSwiftCompilationMode` stamp through registration alone. Staging, download and publication accepted `wholemodule` and rejected missing or incorrect values on both interpreters. No production setting changed. The original publisher and the trial agreed on [all 39 cases](#why-split-the-checks) per interpreter, with 31 failures, six skips and two publications.

**Which file reached the server?** We ran the same simulated HTTP service with both publishers. Replacing the 2,942-byte IPA during the PR read reproduced [the mismatch](#what-if-the-ipa-changes-during-the-pr-check) only on the original. The trial uploaded A and issued A’s receipt. A small size limit let us check zero, both sides of the limit, the exact limit and a file growing or shrinking during the read.

**Can another job finish?** After [three lost replies](04a-signing-and-publication.md#what-if-github-saved-the-change), fresh processes needed two, one and zero release writes respectively. All three recovered the same receipt as a clean publication. Revoking permission prevented further writes. The eligible receipt reached the real writer and produced the expected public feed and plist. Removing the label before the writer ran prevented both the catalog save and the site request.

These tests used synthetic archives, simulated services and an unsigned local trial. They established feasibility. [Implementation checks](04a-signing-and-publication.md#final-verification) now include the unsigned native preflights.

### What determines the release notes?

At [`88141d4a5`](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Tools/InstallerKit/installer_update_feed.py#L343-L404) we ran the writer from that revision with macOS Python 3.9.6, real local Git history and fake GitHub responses. These were synthetic Where builds on `pr-42`. No IPA was signed or published.

We passed the file from [`finish --receipt`](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) unchanged to `installer_update_feed --receipt`. With a synthetic Where IPA and the label removed, there was no catalog write or site request. With the label present, the same file produced one write and one request. We verified the saved catalog through 03's producer functions. The public feed and `manifests/where/pr-42/2-1.plist` pointed to the expected build. This is why 04 could go first.

The [retained tests](../../Tools/InstallerKit/Tests/test_release_history.py) create three local commits. In the earlier replay we seeded 100, 101 and 102 with consecutive revisions [`a579023da`](https://github.com/kyleve/Stuff/commit/a579023da3e66eec7a8d894ed86b1cd266ce8b73), [`0e16e721d`](https://github.com/kyleve/Stuff/commit/0e16e721dbba3a16f247143ab3925e6862928999) and [`88141d4a5`](https://github.com/kyleve/Stuff/commit/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3). We started with 100 active, varied 101 and passed 102's receipt to `publish_receipt`. These commits changed plans. The history includes all intervening repository commits.

| Injected event | Observed result |
| --- | --- |
| 101 accepted | 102 recorded one commit since 101. |
| 101 failed | 100 stayed active. 102 recorded both commits since 100. |
| First write rejected with 409 or 422, then 101 present on reload | The writer recomputed the range from 101 and requested Pages once. This deliberately stressed the retry path. Normal workflow requests for one channel are serialized. |
| PR retired after the failed replacement, then a late receipt for 102 | History survived, progress cleared and the late receipt triggered no write or Pages request. |

Starting instead with 101 active, we failed 102's catalog write and then, in a separate run, its Pages request. Calling `publish_status` with the corresponding failed attempt left 101 available in the first run. In the second, 102 stayed in the catalog and the writer retried only the Pages request. These results support [separating the decisions from the writes](04-tools-and-delivery.md#where-does-authority-change-hands). They make no claim about live delivery.

### Earlier evidence

**Why run both installer commands?** At [`0e16e721d`](https://github.com/kyleve/Stuff/tree/0e16e721dbba3a16f247143ab3925e6862928999/Tools/InstallerKit), Python 3.9.6 loaded each command without its peer. [Even no-op paths broke](04-tools-and-delivery.md#how-can-we-tell-the-cycle-is-gone) once called. Replaying [two different PR responses](04-tools-and-delivery.md#which-pr-response-authorizes-a-write) exposed a second problem. The writer used a later title even when that response had lost the label. These were offline observations of existing code.

**Why test a real Flyover export?** At `ec256132d`, [a synthetic Where atlas](../../Tools/Flyover/Tests/Support/flyover_bundle_support.py) passed bundle validation. [Dev mode’s copy step](../../Tools/Flyover/flyover_site.py) kept two of six allowed files, the manifest and a PNG. Removing only the old stylesheet still failed validation before the copy. That small example exposed a dependency on a file the viewer would replace. [03a](03a-flyover-trial.md#did-both-viewers-reuse-the-capture) tested a real export with two viewers. We later [dropped the older-release requirement](05-flyover-and-pages.md#what-happens-on-the-first-day).

**Why two installer outputs?** In [the follow-up trials](experiments.md#installerkit-follow-up-on-the-normalized-layout), removing installation files from Astro's inputs preserved all 144 assembled files. A synthetic error in an older release broke two Swift readers without changing the displayed website data. Replacing the installer preserved all 24 sibling files. A [fresh Python environment still reused stale code](experiments.md#will-a-new-environment-pick-up-edited-source) until we bypassed uv's cache. These experiments used local files. The [queue example](05.2-offline-assembly.md#who-queues-the-refresh) shows how one refresh can pick up two requests.

**Which moves help the next change?** We replayed the layout from #818 (`56df6b148`) over #819 (`6abeb1217`) in disposable checkouts. The adapted replay touched 295 files. The host and four private helpers alone touched 68 before documentation updates. Both preserved all 115 original production Python import pairs after matching moved files. The full version added nine Python launchers and rewrote six imports of `prepare_site` that [03](03-installer-handoff.md) would need to revisit. Both starting layouts produced identical package sources and 12 identical offline pages in the [installer trial](experiments.md#can-the-installer-site-consume-an-artifact).

In both layouts, a deliberately failing test in `Presentation/tests` left the InstallerKit Python inventory at 188. Direct discovery failed as expected. Moving that test into the group's `Tests/` raised the count to 189. The [required tool job](../../.circleci/continue.yml) now runs the installed package tests explicitly. Separately, a five-file Ruby extraction reproduced the RegionKit cycle removal, passing 17 tests and reproducing 385 geometry files and 79 catalog nodes. Evaluate it in [06](06-region-release.md). We discarded all prototypes.

[The tool comparison](research.md) covers the practices of Dropbox, Meta, Tinder, Shopify and Uber and the cost of taking over their prerequisites. Borrow graph extraction from the real build and evaluate each revision separately. Start without another task registry. Keep selection off until the command performing the work actually uses the declared inputs.

[The evaluated Apple graph](inventory.md#how-far-does-a-native-edit-travel) distinguishes 24 logical unit bundles from 13 full-scheme targets. A Flyover edit reaches four unit bundles. Treating the group as indivisible would run 15. A target count cannot predict Mac savings. [The historical baseline](../../CI_COST.md#what-a-full-run-costs) attributed 62.6% of native credits to snapshots.

## Execution order and planning horizon

**Current horizon.** Review [the 08.7a implementation](08.7a-ownership-validation.md#outcome) in [#896](https://github.com/kyleve/Stuff/pull/896). The [44 files](#which-files-lack-an-ios-consumer) show why ownership and eligibility for smaller runs are separate decisions. [08.8](08.8-native-resources.md) depends on those checks. [08.9](08.9-web-and-tool-checks.md) and [08.10](08.10-installer-consumers.md) remain outlines. Continue [adoption checks](#post-merge-cleanup-and-verification) as real runs arrive.

[01](01-run-every-test.md), [02](02-boundary-trials.md), [02a](02a-normalize-layout.md), [03](03-installer-handoff.md), [03a](03a-flyover-trial.md) and [04](04-tools-and-delivery.md) are complete. [04.1](04.1-python-boundaries.md), [04.2](04.2-python-fixtures.md#outcome) and [04a](04a-signing-and-publication.md#outcome) are also complete. [05](05-flyover-and-pages.md#outcome), [05.1](05.1-installer-and-editor.md#outcome) and [05.2](05.2-offline-assembly.md#outcome) complete the Pages work. [06](06-region-release.md#outcome) completed the RegionKit work. [06a](06a-command-ownership.md) completed the [command split](06a-command-ownership.md#outcome). [06a.1](06a.1-fastlane-gem.md#outcome) completed the Fastlane boundary. [06a.2](06a.2-signing-operations.md#outcome) completed the signing command and temporary keychain migration. [06a.3](06a.3-python-tools.md#outcome) completed the four tool migrations. [06a.4](06a.4-agent-bootstrap.md#outcome) separated setup from workspace generation and moved agent tools to Python. [06a.5](06a.5-ruby-scope.md#outcome) separated general tests from Fastlane. [06b](06b-web-tooling.md#outcome) gave each workspace its own browser suite and verified the [worker inputs and results](06b-web-tooling.md#4-discover-suites-and-check-their-results) for [07](07-circleci-macos.md). [07.1](07.1-measure-ci.md#outcome) completed the survey and measured the first full run after #819 merged. [07.2](07.2-test-performance.md#outcome) completed the search for a quick win. [07.3](07.3-ci-layouts.md#outcome) compared three layouts. [07.4](07.4-ci-modes.md#outcome) completed the schedule comparison. [07](07-circleci-macos.md#outcome) settled the layout. [07a](07a-ci-migration.md#outcome) delivered the migration. The [rollout checklist](#post-merge-cleanup-and-verification) tracks remaining observations. [08.1](08.1-estimate-savings.md#execution-record) estimated savings on the adopted layout. [05a](05a-pages-deployment.md) is superseded.

| Proposed order | Stopping point |
| --- | --- |
| [02a · App and test layout](02a-normalize-layout.md) | Where host and private test helpers with their callers. Keep existing package roots and commands. |
| [03 · Installer handoff](03-installer-handoff.md) | One installed Python project, separate install and web outputs, and an unchanged WebKit fixture contract. |
| [03a · Flyover trial](03a-flyover-trial.md) | Test capture and viewer independence in both directions. Compare the tooling needed with 03 and discard the prototype. |
| [04 · Release catalog](04-tools-and-delivery.md) | Handle a receipt, progress, cleanup and retirement through one writer. Verify the resulting catalog and site request. |
| [04.1 · Python package and linting trial](04.1-python-boundaries.md) | Compare the same reader in a checkout and an isolated installation. Challenge import rules with real and deliberately broken paths. |
| [04.2 · Python fixtures and cycles](04.2-python-fixtures.md) | Move private helpers to their owners, keep both entry points and check module and package cycles throughout Tools. |
| [04a · Signed builds](04a-signing-and-publication.md) | Verify and publish one signed build through the existing receipt. Exercise 04’s real consumer. |
| [05 · Flyover](05-flyover-and-pages.md) | Use one Mac to record each app separately. Publish successful captures and build one complete release unit per app. Keep local export browsable. |
| [05.1 · InstallerKit and Station Type](05.1-installer-and-editor.md#outcome) | Build the installer and editor independently. Regenerate the entire installer from one catalog. |
| [05.2 · Offline assembly and Pages](05.2-offline-assembly.md) | Verify independent outputs offline. Use the existing queue to rebuild every required website and deploy one complete tree. |
| [06 · RegionKit](06-region-release.md) | [One local command](06-region-release.md#which-command-owns-each-write) builds the catalog and drawings in Python. [Swift reads them on demand](06-region-release.md#what-does-the-app-read). Keep replay cache-only. Restart interrupted installs separately from saved files. |
| [06a · Command ownership](06a-command-ownership.md) | [Separate lint from tests](06a-command-ownership.md#what-should-lint-check). Run host checks separately and let tests, Flyover, profiling and flakiness analysis share Apple execution. [Check Ruby cycles](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands). [Separate Station Type from the prototype command](06a-command-ownership.md#which-command-runs-web-prototypes). |
| [06a.1 · Fastlane gem](06a.1-fastlane-gem.md) | Check both controllers independently. Carry the original target identities through Match. Package the Fastlane actions and check their imports. |
| [06a.2 · Signing operations](06a.2-signing-operations.md) | Run signing and preparation with pinned Python. Recover on the same Mac with system Python alone. |
| [06a.3 · Python tools](06a.3-python-tools.md) | Read real dependencies. Verify Where backups, isolate installs and protect icon changes. [All four steps](06a.3-python-tools.md#execution-record) retain independent checks. |
| [06a.4 · Checkout setup and agent tools](06a.4-agent-bootstrap.md) | Setup and generation have separate commands. The [Python installer and guidance checks](06a.4-agent-bootstrap.md#2-python-installer-and-offline-checks) use the same environment in CI and locally. |
| [06a.5 · Ruby scope](06a.5-ruby-scope.md) | Remove incidental Ruby from CI and verify the remaining Fastlane checks separately. |
| [06b · Web tooling](06b-web-tooling.md) | Run each browser suite from its workspace. Check [server lifetimes](06b-web-tooling.md#what-should-the-sites-share), independent previews and complete reports. |
| [07.1 · Measure CI](07.1-measure-ci.md) | [Required checks](ci-observations.md#what-would-have-to-pass-on-820), [observed times and costs](07.1-measure-ci.md#outcome) and the [first full #820 run](ci-observations.md#how-long-did-the-first-full-run-of-820-take). |
| [07.2 · Test performance](07.2-test-performance.md) | [Keep the tests unchanged](07.2-test-performance.md#could-we-remove-enough-work-safely). No credible quick win met [the owner’s target](#q-80). |
| [07.3 · Execution layout](07.3-ci-layouts.md) | [Two rounds](ci-layout-results.md) compared the original jobs, a direct Mac move and three more test Macs. [07a](07a-ci-migration.md#after-the-switch) verified the single required result on an ordinary PR. |
| [07.4 · Fast and Eco](07.4-ci-modes.md) | [The local comparison](ci-schedule-results.md) favors the direct move for all full runs. Smaller splits save too little to justify a separate schedule. |
| [07 · Owner decision](07-circleci-macos.md) | Use [Fast on CircleCI](07-circleci-macos.md#where-does-each-required-check-go) with [bottom-up merging](07-circleci-macos.md#why-does-promotion-need-a-rehearsal). |
| [07a · Migrate CI](07a-ci-migration.md) | [Verify the first real promotion](#post-merge-cleanup-and-verification) after the switch. Other PRs update before merging. |
| [08.1 · Estimate savings](08.1-estimate-savings.md) | [The estimates](08.1-estimate-savings.md#3-stop-for-discussion) leave the benefit of a smaller run unresolved. |
| [08.2 · InstallerKit configuration and examples](08.2-installer-configuration.md) | [Complete](08.2-installer-configuration.md#outcome). Every enrolled app has independent validation. Moving the settings preserved all 28 files in the three-app comparison. |
| [08.3 · Repository structure](08.3-repository-structure.md) | [Complete](#reviewing-the-repository-layout-results). The owner selected [all four cleanups](#q-96). |
| [08.4 · Test inputs and commands](08.4-test-inputs-and-commands.md) | [Complete](08.4-test-inputs-and-commands.md#outcome) in [#878](https://github.com/kyleve/Stuff/pull/878). |
| [08.4a · Test fixtures](08.4a-test-fixtures.md) | [Complete](08.4a-test-fixtures.md#outcome) in [#878](https://github.com/kyleve/Stuff/pull/878). [Q-97](#q-97) covers all three groups. |
| [08.5 · Native selection](08.5-native-selection.md) | [Complete](08.5-native-selection.md#outcome) in [#885](https://github.com/kyleve/Stuff/pull/885). [Measured](08.5-native-selection.md#5-what-did-each-schedule-cost) the same 529 cases on full and focused builds. See [the small-run result](#q-100). |
| [08.6 · iOS selection](08.6-ios-selection.md) | [Delivered in #885](08.6-ios-selection.md#outcome). Keep [adoption evidence](#post-merge-cleanup-and-verification) separate from [the comparison](08.6-ios-selection.md#which-workers-should-run). |
| [08.7 · Main validation](08.7-main-validation.md) | [Delivered in #890](08.7-main-validation.md#outcome). Select on PRs and main pushes. Check full coverage at the daily trigger. |
| [08 · Cross-language checks](08-affected-checks.md) | Shared rules for validation and the three selection steps below. |
| [08.7a · Ownership validation](08.7a-ownership-validation.md) | [Complete](08.7a-ownership-validation.md#outcome) in [#896](https://github.com/kyleve/Stuff/pull/896). Check the final index and require evaluated ownership in Mac lint. |
| [08.8 · Native resources](08.8-native-resources.md) | [Ready](08.8-native-resources.md#review-focus) after 08.7a. Then allow verified content changes to omit iOS builds. Keep the other checks. |
| [08.9 · Web and tool checks](08.9-web-and-tool-checks.md) | Compare [a plan edit](#what-did-the-markdown-only-run-cost) with a Station Type change. Account for every required result. |
| [08.10 · InstallerKit consumers](08.10-installer-consumers.md) | Revisit [the two installer edits](08-affected-checks.md#would-a-smaller-run-help) using the preceding results. |

[04](04-tools-and-delivery.md) needs 03. [04.1](04.1-python-boundaries.md) builds on 04. Its findings guide [04.2](04.2-python-fixtures.md), which supplies the fixture layout and lint checks for [04a](04a-signing-and-publication.md). The inserted numbers keep 04a’s reviewed filename and links stable.

[05](05-flyover-and-pages.md) uses 03 and 03a. [05.1](05.1-installer-and-editor.md) used the same handoff. Its workflow switch depended on [04a’s installer contracts](04a-signing-and-publication.md#outcome) and [05’s Pages workflow](05-flyover-and-pages.md#outcome). [05.2](05.2-offline-assembly.md) combines the outputs of 05 and 05.1 to finish the Pages work. [05a](05a-pages-deployment.md) remains only as a record of the superseded proposal.

[06](06-region-release.md) uses [02’s inventory](02-boundary-trials.md) and extends [04.2’s Python checks](04.2-python-fixtures.md). In [06a](06a-command-ownership.md), the command work needs [01’s local contract](01-run-every-test.md) and [05’s recording path](05-flyover-and-pages.md). The [web launcher rename](06a-command-ownership.md#which-command-runs-web-prototypes) uses [05.1’s editor builder](05.1-installer-and-editor.md#outcome). [06 removed the observed Ruby cycle](inventory.md#what-is-actually-tangled), so the repository-wide Ruby rule needs no temporary exception.

[06a.1](06a.1-fastlane-gem.md) adds package checks to 06a’s lint and uses [04a’s controller boundary](04a-signing-and-publication.md#outcome). [06a.2](06a.2-signing-operations.md) consumes the gem. [06a.3](06a.3-python-tools.md) uses 06a’s separate commands and 04.2’s checks. [06a.4](06a.4-agent-bootstrap.md) updates 06a.2’s signing controller and uses 06a.3’s file replacement code. [06a.5](06a.5-ruby-scope.md) needs both 06a.2 and 06a.4 to close out the general runner.

We originally expected [06b](06b-web-tooling.md) to need only 06a. [The late writer](#can-a-successful-step-leave-a-writer) makes the worker depend directly on [06a.5](06a.5-ruby-scope.md#commit-2--stop-the-timed-command-and-its-writers) as well. [07.1](07.1-measure-ci.md) needs **both 06a.5 and 06b** so setup and test changes do not count as layout savings. Each investigation informs the next. [07](07-circleci-macos.md) records the owner’s decision after 07.4. [07a](07a-ci-migration.md) uses that decision to compare the proposed result with the actual checks. A failed rehearsal leaves the current requirements in place.

The [original estimate proposal](https://github.com/kyleve/Stuff/blob/f35431217f57b6ec4519486c2644e25d4ead6818/Plans/2026-12-23-repository-boundaries/README.md#L1278) called for revisiting any early estimate after the migration. [07a](07a-ci-migration.md#after-the-switch) has now landed. [08.1](08.1-estimate-savings.md) used that layout. Neither [open rollout observation](#post-merge-cleanup-and-verification) changes the recorded runs. Keep [01](01-run-every-test.md) and [02](02-boundary-trials.md) as history.

[08.2](08.2-installer-configuration.md#outcome) separated example data from real registrations while preserving [the setup checks from 06a.2](06a.2-signing-operations.md#who-can-enable-distribution) and [earlier installer work](#what-remains-for-installerkit). [08.3](08.3-repository-structure.md) compared the remaining inputs with [02a](02a-normalize-layout.md). [08.4](08.4-test-inputs-and-commands.md#outcome) delivered the [four requested changes](#q-96). [08.4a](08.4a-test-fixtures.md#outcome) removed unrelated inputs from test setup before [08.5](08.5-native-selection.md). The [08.5 comparison](08.5-native-selection.md#outcome) and [07a verifier](07a-ci-migration.md#outcome) supply the prerequisites for [08.6](08.6-ios-selection.md).

## Questions and resolutions

| ID | Status | Decision and evidence | Effect and next action |
| --- | --- | --- | --- |
| Q-01 | closed | Owner, December 23. Implement the reset, publish a plan and research, keep later work to prototypes. | R-01–06, X-01–03. Scope verified in both deliveries. |
| Q-02 | closed | Owner, December 23. Bottom PRs and pushes to main run everything. Upper stacks keep basic checks. Keep `NO-CI` for PRs. | R-01. Integrated into the event table in 01. |
| Q-03 | closed | Owner, December 23. Plain `./test` runs all native tests and models. Keep explicit scopes. | R-02. 01 separates CI artifacts from local defaults. |
| Q-04 | closed | Trials, December 23. Package metadata and runtime checks alone miss undeclared reads. | R-05–07. [08](08-affected-checks.md) requires constrained inputs and validation before reduction. |
| Q-05 | closed | Inventory, December 23. Keep host, test support, site and RegionKit conventions from #818. Prefer idiomatic package roots in Tools. | R-04–07. [Layout comparison](inventory.md#keep-the-useful-parts-of-818), 03–06. No merge dependency. |
| Q-06 | closed | Owner, December 23. Archive every eligible app on main. Keep existing validation providers during the reset. Plan remaining Mac migration separately. | R-03, R-06. 01 covers the unprivileged planner and unchanged providers. |
| Q-07 | closed | Owner, December 23. Prove one InstallerKit slice first, including real packages and a clean handoff to the site and snapshot fixture. | R-05–07. [03](03-installer-handoff.md) uses [the rehearsed handoff](experiments.md#can-the-installer-site-consume-an-artifact). |
| Q-08 | closed | Owner, December 23. Whole native bundles, site workspaces and tool package suites are useful. Keep uncertain consumers together. | R-06, R-07. [08](08-affected-checks.md) keeps uncontrolled consumers together. |
| Q-09 | closed | Owner, December 23. A pinned Python and package installer through mise are acceptable. Keep startup small and the root commands stable. | R-05–07. [03](03-installer-handoff.md) includes clean setup and an installed consumer. See Q-55 and [Q-73](#q-73) for later naming decisions. |
| Q-10 | closed | Previously deferred. The December 23 [caller trace](03-installer-handoff.md#which-callers-must-keep-working) identified pre-mise and main-checkout callers. Preserve all deployed commands through 03. Rechecked [archive and publication callers](04a-signing-and-publication.md#which-callers-must-keep-working) on main and the stack on December 25. | R-03, R-07. [Trial](experiments.md#can-the-controller-still-start). Reopen before removing an interface in [04](04-tools-and-delivery.md) or [04a](04a-signing-and-publication.md). |
| Q-11 | closed | What older atlas and viewer combinations must be served? | R-06, R-10. After 03a proved one pairing, we planned a replay of retained releases. On December 26 the owner waived support for pre-change Flyover archives. Start with [the new capture family](05-flyover-and-pages.md#what-happens-on-the-first-day). The later [whole-site decision](#why-publish-everything-together) removed the proposed website rollback copies. |
| Q-12 | closed | Can a smaller generator remove a language crossing and still reproduce the release? | R-06, R-17. Deferred to [06](06-region-release.md). The [first trial](#which-language-crossings-earn-their-keep) duplicated the encoder. Reopened December 26 when the owner proposed Python for the [whole build](#can-one-python-writer-serve-both-builds), then again for [fixed outlines](#can-python-generate-all-the-outlines). After matching both the release and an edit, the owner chose Python for both. |
| Q-13 | open | Which trigger and required check names work across real stack events? | R-01, R-06, R-16. Reopened December 28 after [#820’s upper checks](02a-normalize-layout.md#hosted-verification). [The comparison](07a-ci-migration.md#comparison-on-820) observed `PR validation - 5f599fdc` from app `18001`. [Main, #855 and upper lint](07a-ci-migration.md#after-the-switch) passed. Under [Q-86](#q-86) verify the [first genuine promotion](#post-merge-cleanup-and-verification). Push again if a current result is missing. Pause merges if an old pass qualifies. New triggers need owner coordination. |
| Q-14 | deferred | How much time and spend can a safe installer-only decision actually save? | R-06–07, R-21. Reopened December 28 after [07a](07a-ci-migration.md#after-the-switch) supplied a full run. [08.1](08.1-estimate-savings.md#how-wide-is-the-uncertainty) bounds the savings. On December 29 the owner chose to measure native build scope first. On December 31 the owner chose to [establish native ownership and web and tool obligations first](#q-111). After [08.9](08.9-web-and-tool-checks.md), compare which build and suites the [two installer requests](08.10-installer-consumers.md) need. |
| Q-15 | closed | Owner, December 23. After the trial, extend Q-01 to implement the focused layout from Q-05 above #819. | R-08. [02a](02a-normalize-layout.md) covers the host and private helpers. [03](03-installer-handoff.md) still owns packaging. |
| Q-16 | closed | Owner, December 23. Keep the per-app updater and the cross-app website. | R-09. [Ownership](#who-owns-an-installer-release), [03](03-installer-handoff.md) and [04](04-tools-and-delivery.md). |
| Q-17 | closed | Should a working website go live when another build is broken? | R-10–11. The owner chose independent releases on December 23. On December 26 the owner accepted one [whole-site deployment](#why-publish-everything-together). Keep the builders independent. A missing required output blocks the refresh. |
| Q-18 | closed | Do finished sites need separate storage? | R-09–11. On December 26 the owner withdrew the December 23 private repository and GitHub App proposal. [05a](05a-pages-deployment.md) is superseded. Keep the existing public IPAs, catalog, captures and URLs. |
| Q-19 | closed | What should wait in the queue? | R-11. The owner kept the December 23 queue on December 26. [05.2](05.2-offline-assembly.md#who-queues-the-refresh) now queues the full operation before fetching inputs. Independent builders can share the same setup. |
| Q-20 | closed | How do we recover after interruption or out-of-order updates? | R-11. Previously deferred for per-site ordering and rollback. The December 26 decision removes that state. [05](05-flyover-and-pages.md#how-should-pages-retry) guards stale retries and [interrupted deployments](05-flyover-and-pages.md#recovery). [05.2](05.2-offline-assembly.md#what-if-a-refresh-fails) keeps these checks for the combined refresh. |
| Q-21 | closed | Owner, December 23. Plan the Flyover comparison next. Keep the three [InstallerKit follow-ups](#what-remains-for-installerkit) visible. | R-06–07, R-09–10. [03a](03a-flyover-trial.md) was a disposable experiment. 04 and 05 stayed outlines during the trial. |
| Q-22 | closed | Which parts of 03 help separate Flyover capture from the viewer, and what can we simplify in InstallerKit? | R-06–07. [03a’s measurements](03a-flyover-trial.md#what-to-keep) support verified files, existing Flyover modules and a direct InstallerKit workspace argument. See [05](05-flyover-and-pages.md#can-the-viewer-run-without-capture) and [05.1](05.1-installer-and-editor.md#which-output-does-each-product-own). Keep InstallerKit’s installed consumer. |
| Q-23 | closed | Owner, December 25. Investigate removing dependencies before adding special cases. Apply the [rule](#does-this-dependency-need-to-exist) to the remaining work. | R-03, R-06–07, R-09–12. The first review detailed [04](04-tools-and-delivery.md) and left the binary producer for [04a](04a-signing-and-publication.md). [Reviewed](#removing-unnecessary-dependencies) for planning only. |
| Q-24 | closed | Owner, December 25. Organize InstallerKit around [who owns each decision](#who-owns-an-installer-release) and reconsider 04 and 04a before implementation. | R-03, R-06–07, R-09, R-12–13. [Receipt trials and review](#reviewing-the-receipt) support the catalog first in 04 and the binary producer in 04a. No blocker for 04. |
| Q-25 | closed | Can a verified release still contain different bytes from the IPA whose stamp the publisher checked? | R-03, R-09, R-12–13. A [file replacement trial](#what-if-the-ipa-changes-during-the-pr-check) reproduced this on December 25. [04a](04a-signing-and-publication.md#which-bytes-reach-github) calls for one immutable copy. [Replayed retries](#can-a-retry-recover) confirmed the same checks apply. |
| Q-26 | closed | How visible are the public interface and a new dependency? Which violations can a tool catch? | Owner, December 25. R-06–07, R-12, R-14. Judge reviewability independently of enforcement. [04.1](04.1-python-boundaries.md#what-does-installation-add) found stable exports in both packages. [Import rules](04.1-python-boundaries.md#which-checks-failed) caught cycles and indirect imports. Retain command tests. |
| Q-27 | closed | How do we get the same package, cycle and dependency checks for Ruby? | R-14. Owner, December 25. Revisit Ruby at the next substantial Ruby change after [the gem trial](experiments.md#ruby). Reopened December 26 for 06. The owner chose literal Ruby file cycles across the repository and stronger rules in RegionKit. Reopened for the Python rewrite. The owner moved the [Ruby check to 06a](06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands). Keep the [package rules in 06](06-region-release.md#what-should-python-lint-reject) for Python. Reopened December 26. R-19. The owner chose a private Fastlane gem. [Package and import trials](#what-did-the-fastlane-gem-prove) informed [06a.1](06a.1-fastlane-gem.md#which-imports-can-cross-the-boundary). |
| Q-28 | closed | Where should we remove the cycle between InstallerKit and shared tests? | Owner, December 25. R-06, R-12, R-14. Plan [04.2](04.2-python-fixtures.md) as a short prerequisite to 04a. Move the fixtures and reject Python module and package cycles across Tools. |
| Q-29 | closed | Does the IPA reader need an installable distribution now? | Owner requested a recommendation, December 25. R-07, R-14. Prefer a [checkout package](04a-signing-and-publication.md#what-can-a-caller-import) for these three callers. [Reconsider](04.1-python-boundaries.md#what-should-the-reader-expose) for an independently installed caller or a third-party dependency. The owner authorized this reader in 04a. Broader adoption remains a separate decision. |
| Q-30 | closed | Should the daily Flyover ZIP open as a website? | Owner, December 26. R-06–07, R-10. Keep only [capture data](05-flyover-and-pages.md#what-crosses-the-boundary). Pages and local export provide the viewer. |
| Q-31 | closed | What should visitors see before the first fresh capture? | Owner delegated the simplest transition, December 26. R-10. Reuse the [empty Flyover index](05-flyover-and-pages.md#what-happens-on-the-first-day) on confirmed absence. Fail on lookup or validation errors. No archive migration or deletion. |
| Q-32 | closed | Which website phase should be detailed now? | Owner, December 26. R-06–07, R-09–12. Detail [05](05-flyover-and-pages.md) first and leave the next two phases as outlines. Revisited after Flyover. The owner requested [05.1](05.1-installer-and-editor.md) for discussion before implementation. After [review](#reviewing-the-installer-and-editor-plan), the owner requested [implementation](05.1-installer-and-editor.md#outcome). On December 26 the owner selected [05.2](05.2-offline-assembly.md) for refinement and review before implementation. [Review](#reviewing-offline-assembly) resolved the design questions. The owner then requested implementation of 05.2. |
| Q-33 | closed | Should a daily run repeat a successful capture at the same commit? | Owner, December 26. R-06, R-10, R-12. Apply [one success](05-flyover-and-pages.md#when-can-we-start-circleci) to each registered app and main SHA. Fix the [date leak](#does-the-same-commit-show-the-same-screen) alongside it. Keep local exports repeatable. |
| Q-34 | closed | How can we retry a failed capture without launching another worker? | Owner, December 26. R-10, R-12. [Retry the failed app’s test](05-flyover-and-pages.md#what-can-retry) up to three attempts total. The earlier whole-batch policy required proving how far a failed test got. The owner accepts rare repeated rendering. |
| Q-35 | closed | Can Where publish while Mr Review fails? | Owner, December 26. R-10–11. [05](05-flyover-and-pages.md#what-if-only-where-succeeds) shares a Mac and publishes successful captures independently. Under the [revised deployment decision](#why-publish-everything-together), a broken required website blocks the full upload. Keep [recording every app](08-affected-checks.md#could-we-record-only-changed-apps). |
| Q-36 | closed | What can be replaced independently? | Owner, December 26. R-09–11. Preserve the [release unit rule](#what-can-ship-independently) for builds and local assembly. One [installer](05.1-installer-and-editor.md), one editor and each Flyover site have disjoint paths. Production builds all units together. |
| Q-37 | closed | Is it worth reusing files for unchanged apps within InstallerKit? | R-09–10, R-12. On December 26 the owner questioned the benefit after signing. The [trial and timings](experiments.md#which-files-change-with-a-where-build) support [full regeneration in 05.1](05.1-installer-and-editor.md#why-rebuild-the-whole-installer). No per-app reuse work or blocker for 05. |
| Q-38 | closed | Is copying Flyover assets more expensive than building the viewer? | R-10–11. The owner raised transfer costs on December 26. [Local copying and rendering](experiments.md#what-does-flyover-reuse-save) each took under half a second. The [hosted comparison](experiments.md#what-did-the-pages-workflow-spend-time-on) measured combined steps. It supports [one deployment](#why-publish-everything-together) without establishing a transfer speedup. No blocker for 05. |
| Q-39 | closed | Should we switch Flyover to JPEG during 05? | R-06–07, R-10. Owner, December 26. [JPEG lost transparency](experiments.md#would-jpeg-shrink-flyover). Keep PNG for [05](05-flyover-and-pages.md#outcome). |
| Q-40 | deferred | Is a smaller lossless capture worth adopting? | R-06–07, R-10, R-12. On December 26 the owner paused at 05 for review. If the owner reopens compression, start with the [existing measurements](experiments.md#would-jpeg-shrink-flyover). No work is scheduled. |
| Q-41 | closed | How should root commands delegate before the Mac migration and selection work? | Owner, December 26. R-02, R-06–07, R-15. Add [06a](06a-command-ownership.md) after 06. Keep `./test` thin and operations private. Apply [independent execution](#what-can-a-selector-request) to other shell tools as well. [07](07-circleci-macos.md) and [08](08-affected-checks.md) can still measure the existing jobs. [Review](#reviewing-command-ownership) confirmed that coverage and providers stay in place. |
| Q-42 | closed | Which host checks belong in a focused run? Deferred to 06a then reopened December 26 after [tracing callers](#which-local-requests-trigger-unrelated-work). The owner first chose only the requested tests and existing architecture checks, including for `--snapshots` with its required build inputs. | R-02, R-15. [06a](06a-command-ownership.md#what-should-a-focused-request-run) revises 01’s shortcuts. Q-52 now moves architecture checks to explicit lint. |
| Q-43 | closed | Should we reconsider job boundaries before moving Mac validation? Owner, December 26. Compare full layouts first. Keep [the guiding principle](#how-should-we-group-ci-checks). | R-01, R-06, R-15–16. [07](07-circleci-macos.md) owns the comparison. [07a](07a-ci-migration.md) owns the move. [Review](#reviewing-the-ci-split) confirmed the scope. No workflow or setting changes in this revision. |
| Q-44 | closed | Which grouping should we adopt? | R-16, R-21. December 27 expanded the comparison to [layouts](ci-layout-results.md) and [schedules](ci-schedule-results.md). On December 28 the owner chose [Fast, one validation provider](07-circleci-macos.md#where-does-each-required-check-go) and [bottom-up merging](07-circleci-macos.md#why-does-promotion-need-a-rehearsal). [Review](#reviewing-the-full-validation-layout) confirmed the handoff to 07a. The full PR check in [Q-13](#questions-and-resolutions) must be proved before switching. [Q-86](#q-86) later moved the live promotion check after the switch. |
| Q-45 | closed | How should a maintainer handle a pending boundary candidate after changing aliases or artwork? | R-06–07, R-12, R-17. Owner, December 26. Updates are rare. Keep full replay in [06](06-region-release.md#what-happens-when-a-name-changes). Do not add a separate command to rebuild an older candidate. |
| Q-46 | closed | Can Python finish an interrupted Ruby installation and keep the offline command independent of GIS packages? | R-06, R-12, R-17. Opened December 26 for [06](06-region-release.md). [An interrupted Ruby install](#can-python-finish-a-ruby-installation) recovered in Python alone. [The two suites](#can-the-existing-checks-cover-a-product-package) ran separately. Keep the journal, switch launchers once and isolate conversion. |
| Q-47 | closed | Where should the Swift rendering checks run? | R-06–07, R-12, R-14. December 26. The owner chose to keep [ordinary Python tests](../../.agents/references/environments.md#what-works-on-linux) portable and asked about Swift coverage. Reopened when Q-12 removed the exporter. [06](06-region-release.md#which-tests-need-the-whole-release) now needs one portable regeneration check and native consumer tests. No separate rendering suite. |
| Q-48 | closed | What should happen when an outline is missing or damaged? | R-06–07, R-17. Owner, December 26. [Reject the export](06-region-release.md#what-does-the-app-read). Keep `regions.json` as an index. On a failed request, log a fault, assert in debug and omit the decoration in release. Keep tracking available. No regeneration. |
| Q-49 | closed | How should a maintainer invoke RegionKit? | R-06, R-12, R-17. Owner, December 26. Replace the implicit write, four mode flags and separate European script with [one product-local command](06-region-release.md#which-command-owns-each-write). Use explicit actions, default caches and help on no arguments. |
| Q-50 | closed | Should a new write also recover a pending installation? | R-06, R-12, R-17. Owner, December 26. Stop and point to `./regions recover`. Do one operation per invocation. [Start over](#what-can-recovery-throw-away) from the complete saved files and discard prior attempts after success. |
| Q-51 | closed | What if `./flaky` has no usable results? Opened December 26 after [a simulated loss of evidence](#what-can-a-failed-run-tell-us). The owner chose failure with the previous report retained. Keep partial results with a warning. | R-12, R-15. Distinguish [failed tests from missing results](06a-command-ownership.md#which-helpers-should-the-specialist-tools-share). |
| Q-52 | closed | Should architecture checks stay implicit? The owner proposed a separate lint command on December 26 and chose explicit lint for every scope. The first proposal kept rule tests in `./test`. The owner then asked to move Bumper itself into lint. | R-01–02, R-15–16. [Keep configuration, rule tests and source checks together](06a-command-ownership.md#what-should-lint-check). This supersedes the architecture part of Q-42. Preserve the full CI job. |
| Q-53 | closed | Should a validation rule block a Flyover recording? The owner chose validation only on December 26. | R-06, R-10, R-15. [Both local and daily recording](06a-command-ownership.md#where-should-recording-start) drop Bumper. Preserve 05’s setup, output checks and retry policy. |
| Q-54 | closed | How should a selector handle a root command edit? The owner chose all root commands on December 26, irrespective of language. | R-01, R-06–07, R-15. [08](08-affected-checks.md#what-if-a-root-command-changes) predicts full validation and measures extra runs. No [`.ciconfig`](../2026-12-22-repository-ownership/01-explain-ownership.md#when-a-declaration-is-justified) or inline dependencies for root commands. No change to 06a implementation scope. |
| Q-55 | closed | What should the Astro tool be called? The owner requested `./web-prototype` on December 26. | R-07, R-15. [06a](06a-command-ownership.md#which-command-runs-web-prototypes) changes the public name, preserving the six operations and server ownership. [Caller check and trial](#can-we-rename-the-prototype-launcher). |
| Q-56 | closed | Should Station Type keep a managed background preview? | R-15, R-18. Owner, December 26. [Keep the shared manager](06a-command-ownership.md#which-command-runs-web-prototypes) and give the editor its own workspace commands. [Live handoff](#can-a-product-share-the-server-without-using-the-prototype-command). |
| Q-57 | closed | Should the prototype command reject shipping sites? | R-07, R-18. Owner, December 26. [Require a single explicit directory](06a-command-ownership.md#which-command-runs-web-prototypes). Keep valid paths usable anywhere and separate the callers by purpose. |
| Q-58 | closed | How far should the web changes go in 06a? | R-06–07, R-15, R-18. Owner, December 26. Limit 06a to the launcher and managed editor previews. Add [06b](06b-web-tooling.md) before [07](07-circleci-macos.md) for [workspace and server ownership](#what-can-the-three-astro-sites-share). |
| Q-59 | closed | How should local Station Type browser tests choose their target? | <a id="q-59"></a>R-12, R-18. Deferred December 26 and reopened December 27 after [the stale editor trial](#which-editor-did-the-test-open). The owner chose [fresh builds by default](06b-web-tooling.md#which-editor-should-the-browser-suite-test) on December 27. Only local runs may use an explicit `MOSAIC_URL`. [Review](#reviewing-the-web-tooling-proposal) cleared the final blocker for 06b. |
| Q-60 | closed | How far should Python replace Ruby? | R-14, R-19. Owner, December 26. Use Ruby for Fastlane and its tests. Move the CLI, temporary keychain lifecycle and remaining tools to Python. Keep 06a focused and split the [migrations by owner](#where-should-ruby-stop). |
| Q-61 | closed | When do we measure CI layouts? | R-16, R-19. Owner, December 26. Finish [the tool migrations](06a.5-ruby-scope.md) and [06b](06b-web-tooling.md) before [07’s comparison](07-circleci-macos.md#refinement-trigger-and-resume-point). Keep web work independent. |
| Q-62 | closed | How does a fresh checkout get YAML without recursive installation? | R-07, R-19. Deferred until 06a.4, reopened December 27. [Q-71](#q-71) and [Q-72](#q-72) allow [locked preparation](#which-tools-need-the-parser) for 06a.4 and 06a.5. See [the comparison](#where-can-the-parser-live) and [review](#reviewing-checkout-setup-and-agent-tools). |
| Q-63 | closed | What must stay fixed across Match and regeneration? | R-03, R-12, R-19. The [December 27 trial](#what-if-the-profile-and-project-agree-on-the-wrong-app) supports [checking each original target and bundle ID](06a.1-fastlane-gem.md#what-crosses-between-python-and-ruby) before and after regeneration. [Review](#reviewing-the-fastlane-proposal) resolved this for 06a.1. |
| Q-64 | closed | Which checks depend on entering `./signing` again? | R-03, R-07, R-19. The [December 27 trial](#can-setup-stop-launching-itself) kept the app and source checks in [06a.2’s launcher](06a.2-signing-operations.md#why-did-setup-enter-the-command-twice). A [second trial](#what-if-the-app-id-stays-the-same) added both selected entries to setup’s checks. [Review](#reviewing-signing-operations) confirmed both boundaries. |
| Q-65 | closed | What can cleanup discard when one operation fails? | R-03, R-12, R-19. Owner, December 27. Remove the deploy key and password files whenever safe. Retain what a retry needs. The [06a.2 retry](06a.2-signing-operations.md#what-if-preparation-fails-halfway) worked without either secret file in the [reviewed trial](#reviewing-signing-operations). |
| Q-66 | closed | Which signing operations require the pinned Python? | R-07, R-14, R-19. Owner, December 27. [Pin the CLI and preparation](06a.2-signing-operations.md#which-python-starts-signing). Cleanup must work without mise. [Revision review](#reviewing-signing-operations). |
| Q-67 | closed | How far should refinement go? | R-12, R-15, R-19. Owner, December 27. Detail all four migrations as separately reviewable steps in [06a.3](06a.3-python-tools.md#what-can-move-independently). |
| Q-68 | closed | How should a report read Swift dependencies? | R-07, R-12, R-19. Owner, December 27. Use [SwiftPM for generation and offline checks](06a.3-python-tools.md#1-which-libraries-does-where-ship) whenever a report reads a Swift manifest. Document the missing toolchain on the default Linux host. |
| Q-69 | closed | Does Where need a conversion-only command? | R-12, R-15, R-19. Owner, December 27. Redesign the command freely. [Always verify with Swift](06a.3-python-tools.md#what-counts-as-a-decoder-pass). If verification fails, keep the upgraded ZIP and identify it as unverified. |
| Q-70 | closed | When may the tools evaluate the app project? | R-07, R-12, R-15, R-19. Owner, December 27. Use [one Where reader backed by Tuist](06a.3-python-tools.md#which-app-will-be-installed) for install and [icon removal](06a.3-python-tools.md#4-can-we-remove-this-icon), including `--dry-run`. Help, listing, adding and refreshing icons remain independent of Tuist. |

### Q-71

#### Should Claude install skills before setup?

**Closed.** R-07, R-19–20. Owner, December 27. [Require checkout setup](06a.4-agent-bootstrap.md#what-do-i-run-after-cloning) for all agents and remove the session hook. This resolves the only caller asking for a parser before mise.

### Q-72

#### Should `mise install` still install external skills?

**Closed.** R-07, R-19–20. Owner, December 27. Move this to [`./setup`](06a.4-agent-bootstrap.md#what-can-fail-during-setup) along with the rest of bootstrap. [The hook trial](#can-mise-report-a-failed-install) showed why setup must check the result itself.

### Q-73

#### Who resolves the Swift dependencies and generates the workspace?

**Closed.** R-07, R-15, R-20. Owner, December 27. After considering a separate Swift command, [rename `./ide` to `./xcode`](06a.4-agent-bootstrap.md#why-check-packages-on-every-generation). Run `./xcode --no-open` at the end of Mac setup. This revises Q-09 for one launcher.

### Q-74

#### Should signing keep accepting the old launcher during the switch?

**Closed.** R-03, R-15, R-19. Owner, December 27. [Accept the gap](06a.4-agent-bootstrap.md#when-can-a-pr-be-signed) and require affected PRs to update. Keep the two unsigned checks. No forwarding file.

### Q-75

#### How should setup and the Python migration land?

**Closed.** R-12, R-19–20. Owner, December 27. Use [one phase with two separately verified commits](06a.4-agent-bootstrap.md#what-do-i-run-after-cloning). Prove the new setup command with the Ruby installer first.

### Q-76

#### Does Mr Review get a Ruby exception?

**Closed.** R-01, R-15, R-19. Owner, December 27. Keep [06a.5](06a.5-ruby-scope.md#how-does-mr-review-join) strict. [The separate stack](#when-will-mr-review-need-to-change) owns the Python host runner and its other ports at integration. Keep host and Catalyst coverage conditional. Recheck the actual trees before execution.

### Q-77

#### Should command help depend on Swift?

**Closed.** R-01, R-15, R-19. Owner, December 27. After confirming that [the command itself is Swift](../../xcstrings), keep its real help case beside [the other help checks](06a.5-ruby-scope.md#which-help-check-needs-a-mac). Report that one as Mac-only on Linux. A missing interpreter on Mac still fails.

### Q-78

#### How should we evaluate full CI?

**Closed.** R-01, R-06, R-12, R-16, R-19, R-21. Owner, December 27. [Prioritize speed, then simplicity](#how-should-we-group-ci-checks). Measure the full wait, look for an easy improvement in the tests, then compare whole layouts and possible schedules. The owner requested [07.1](07.1-measure-ci.md) in detail and [the other investigations](#execution-order-and-planning-horizon) as outlines for review. The owner subsequently reviewed 07.1 and requested [execution if possible before #819 lands](07.1-measure-ci.md#execution-record).

### Q-79

#### Does every PR need the fastest schedule?

**Closed.** R-01, R-16, R-21. Owner, December 27. Evaluate a cheaper option for concurrent agent work, main and nonblocking validation. Keep coverage identical. [07.4](07.4-ci-modes.md) can recommend one schedule. Labels are optional. The owner later chose one schedule under Q-44. No [mode signal](#could-a-pr-label-choose-eco) is needed. No mode decision blocks measurement.

### Q-80

#### How much sooner should a small change to the tests finish a full PR?

**Closed.** R-01, R-12, R-16, R-21. Owner, December 27. Look for a credible saving of roughly 30 seconds on the whole PR. After seeing how the [last job changed](07.2-test-performance.md#how-much-sooner-would-the-pr-finish), the owner asked to close [07.2](07.2-test-performance.md) on the evidence without a prototype. Discuss [07.3](07.3-ci-layouts.md) separately with the tests unchanged. This threshold applied to the quick win only. The overall [CI goals](#how-should-we-group-ci-checks) still apply.

### Q-81

#### Which test split should we compare with a direct Mac move?

**Closed.** R-01, R-16, R-21. Owner, December 27. Keep one shared build. Compare [two unit workers and five planned snapshot workers plus intake](07.3-ci-layouts.md#what-is-open-to-change) with the current split. [Both paths have finished last](ci-observations.md#did-the-same-tests-finish-last-on-the-repeat). This settled which alternative to test. The owner later chose Fast under Q-44. [Review](#reviewing-the-ci-layout-comparison).

### Q-82

#### How much should 07.3 spend to compare layouts?

**Closed.** R-16, R-21. Owner, December 27. [Start locally and allow up to about $100 total](07.3-ci-layouts.md#4-when-is-a-hosted-run-worth-the-cost) if hosted evidence would change the decision. Count extra trials on both providers. This sets the budget for execution. Refinement alone starts no trials. [Review](#reviewing-the-ci-layout-comparison).

### Q-83

#### Should Linux validation stay on GitHub?

**Closed.** R-01, R-03, R-06, R-16, R-21. Owner, December 27. [Consider moving all validation to CircleCI](07.3-ci-layouts.md#could-one-provider-simplify-the-checks) if it simplifies the required results. Linux stayed on GitHub for the timed comparison. On December 28 the owner chose [one validation provider](07-circleci-macos.md#decisions-and-revisions) under Q-44. Revisit settings only under Q-13. [Review](#reviewing-the-ci-layout-comparison).

### Q-84

#### What has to get cheaper to justify a second schedule?

**Closed.** R-16, R-21. Owner, December 28. [07.4](07.4-ci-modes.md#what-decision-would-this-settle) must find genuine savings below the roughly $7 [direct move](ci-layout-results.md#what-changed-the-wait). Keep one schedule if the only difference is paying extra for speed. The [two-PR example](ci-schedule-inputs.md#what-did-the-two-rounds-cost) explains why calling the direct move Eco and the faster split Fast would miss this test. [Review](#reviewing-the-ci-schedule-comparison) checked the comparison. The owner later chose Fast under Q-44.

### Q-85

#### What minimum saving and maximum total wait would make Eco worthwhile?

**Closed.** R-16, R-21. Owner, December 28. The [first draft](https://github.com/kyleve/Stuff/blob/4b9ae4381b9443acfa2dd70faa62a63a10b03830/Plans/2026-12-23-repository-boundaries/07.4-ci-modes.md#what-decision-would-this-settle) left the threshold open. The owner accepted at least $1 saved per successful background run within 20 minutes total, without delaying a waiting PR. Also consider [using the cheaper schedule for everyone](07.4-ci-modes.md#what-decision-would-this-settle) under the usual [blocking PR goal](#how-should-we-group-ci-checks). [Review](#reviewing-the-eco-decision) confirmed that each single schedule can qualify independently. The owner subsequently chose [Fast](07-circleci-macos.md#decisions-and-revisions) under Q-44.

### Q-86

#### Can a stalled promotion require a new push?

**Closed.** R-01, R-16. Owner, December 28. Yes. [Both observed promotions](#what-actually-starts-a-promoted-pr) got a new head. Use normal stack updates and require a fresh push if full validation does not start. A manual or old pass cannot count.

This updates the order in [07.3](07.3-ci-layouts.md#outcome), [the trial results](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) and [07](07-circleci-macos.md#why-does-promotion-need-a-rehearsal). They originally called for a real promotion before switching. #820 already targets main. The owner chose to [switch on #820’s evidence](07a-ci-migration.md#how-do-we-switch-required-checks) and verify the next stack afterward. Other PRs update before landing. No compatibility period. This sets the order. The owner retains control of settings and the merge.

### Q-87

#### What should we spend on the hosted rehearsal?

**Closed.** R-16, R-21. Owner, December 28. [Q-82](#q-82) covered 07.3 alone. The owner chose [local checks first and up to about $100 in extra runs](07a-ci-migration.md#how-much-may-the-rehearsal-cost) for 07a when execution is requested. Count failures, retries and extra overlap. This sets a ceiling for the proposal. No trial starts during refinement.

### Q-88

#### Which changes should the savings estimate cover?

**Closed.** R-06–07, R-16, R-21. On December 28 the owner chose [two InstallerKit examples and the six Markdown files from #860](08.1-estimate-savings.md#which-changes-are-we-comparing). The installer examples keep the shared native build. The documentation comparison asks how much a change could save if it needed no native checks. No exemption was approved. [Review](#reviewing-the-savings-estimate) checked that the examples stay separate.

### Q-89

#### How will we decide whether to try predicting tests?

**Closed.** R-01, R-06–07, R-21. On December 28 the owner asked to see [time, cost and implementation tradeoffs](08.1-estimate-savings.md#3-stop-for-discussion) before deciding. No numerical cutoff. [08](08-affected-checks.md#a-bounded-trial) would test predictions while everything runs. An actual skip would require another decision. [Review](#reviewing-the-savings-estimate) confirmed the stopping point. On December 29 [Q-103](#q-103) supplied that decision for iOS alone. Wider reductions still need a separate decision.

### Q-90

#### Which app inputs belong in shared InstallerKit tests?

**Closed.** R-09, R-12, R-22. On December 28 the owner agreed to [app-owned settings](08.2-installer-configuration.md#where-should-an-app-maintainer-work) and proposed injecting a fictional app into snapshots. The [icon comparison](#which-icons-do-the-installer-examples-check) shows why [real validation](08.2-installer-configuration.md#how-will-we-tell-the-split-worked) must stand on its own. [08](08-affected-checks.md#which-handoffs-add-test-dependencies) distinguishes the two inputs. [Review](#reviewing-installerkit-and-repository-ownership) confirmed the separate feed comparison.

### Q-91

#### Should we review the file layout before predicting checks?

**Closed.** R-23. On December 28 the owner requested a fresh [repository-wide review](08.3-repository-structure.md) after InstallerKit. [08](08-affected-checks.md#refinement-trigger-and-resume-point) waits for that assessment. [Review](#reviewing-installerkit-and-repository-ownership) confirmed the stopping point before any moves.

### Q-92

#### How should InstallerKit find registrations without granting permission to sign?

**Closed.** R-03, R-22. The outline left discovery open. On December 28 the owner chose [a list of product directories](08.2-installer-configuration.md#where-should-an-app-maintainer-work) in `.installerkit/apps.json`. One enrollment edit makes an accidental deletion detectable. Each app keeps its ID and all other details. [The fourth-app trial](#can-the-installer-examples-stand-alone) and [review](#reviewing-the-installerkit-configuration-plan) confirmed why [source and permission](08.2-installer-configuration.md#what-keeps-a-new-registration-from-enabling-signing) need separate checks.

### Q-93

#### How far should the repository review go?

**Closed.** R-12, R-23. On December 29 the owner allowed [up to two local trials](08.3-repository-structure.md#what-did-the-two-local-trials-show) during 08.3. Use disposable copies and leave repository code and CI alone. The owner requested execution after refinement. [Review](#reviewing-the-repository-layout-proposal) confirmed the trial limits.

### Q-94

#### Can repeated app configuration justify prework if the same checks still run?

**Closed.** R-23. Yes. On December 29 the owner asked to consider it alongside unnecessary dependencies. The [report](08.3-repository-structure.md#what-would-justify-more-prework) must distinguish two copies of a decision that can drift from independent checks that detect a defect. [Review](#reviewing-the-repository-layout-proposal) checked this distinction.

### Q-95

#### When should a test read a real product file?

**Closed.** R-12, R-23. On December 29 the owner asked for [controlled samples by default](../../.agents/references/test-design.md#which-data-should-a-test-use) in the shared test guide now. Keep product inputs when a sample would miss a specific failure. [08.3](08.3-repository-structure.md#what-would-adding-one-more-app-require) applies the rule. [Review](#reviewing-the-repository-layout-proposal) clarified the real artwork example. The guidance change alone left tests unchanged. [Q-96](#q-96) and [Q-97](#q-97) cover the later edits.

### Q-96

#### Which findings should we address before predicting tests?

**Closed.** R-12, R-23, R-24. After reviewing [the results](08.3-repository-structure.md#what-would-justify-more-prework) on December 29, the owner requested all four cleanups in 08.4 on [#878](https://github.com/kyleve/Stuff/pull/878). Isolate InstallerKit discovery and Flyover file tests, unify the Mr Review host decision and share Flyover’s local default before [refining 08](08-affected-checks.md#refinement-trigger-and-resume-point). [Review](#reviewing-the-four-cleanup-steps) confirmed [08.4](08.4-test-inputs-and-commands.md) covers all four. [Timing and prediction](#q-89) remain separate decisions.

### Q-97

#### How much of the additional test setup should change in this PR?

**Closed.** R-12, R-23, R-24. On December 29 the owner asked for a deeper investigation after the initial InstallerKit finding. [08.3](08.3-repository-structure.md#which-inputs-belong-in-narrower-checks) records the evidence. After the four changes in [Q-96](#q-96) the owner approved [groups A–C](08.4-test-inputs-and-commands.md#what-else-did-the-deeper-audit-find) in the same PR. [Review](#reviewing-the-fixture-results) confirmed [08.4a](08.4a-test-fixtures.md#outcome) preserves the real checks. [Q-89](#q-89) keeps prediction a separate decision.

### Q-98

#### Should we select native builds as well as tests from the outset?

**Closed.** R-06–07, R-21, R-25. On December 29 the owner chose app-level builds and whole test bundles, starting with Mr Review and Where. Include both the target and prospective merge. Explain every decision. The app branch can adapt before landing. [Review](#reviewing-the-native-selection-plan) confirmed [08.5](08.5-native-selection.md) can use disposable inputs without changing that branch. [Q-103](#q-103) later supplied the [adoption decision](#q-89) for iOS.

### Q-99

#### How much hosted work can the native comparison use?

**Closed.** R-16, R-21. On December 29 the owner chose [local proof first, then up to $50 in extra CircleCI compute](08.5-native-selection.md#5-price-only-locally-verified-work) when execution is requested. [Review](#reviewing-the-native-selection-plan) included failed attempts and verification in that limit. The Phase 07 allowances do not carry over.

During execution the owner accepted a monitored limit and asked us to cancel early if a job looks wrong. CircleCI's [maximum job duration](https://circleci.com/docs/reference/configuration-reference/) exceeds the trial budget. Use an 18-minute deadline from dispatch, allow another 16 minutes for cancellation and teardown, and reconcile each run before spending more. A provider outage could outlast that allowance.

### Q-100

#### Can a private app edit avoid unrelated builds? How do build scope and scheduling each affect cost and wait?

**Closed.** R-12, R-21, R-25. [08.5](08.5-native-selection.md#outcome) left Where out of a private Mr Review edit and confirmed the reverse direction. Keeping six Macs and narrowing the build saved 77 seconds and $0.45. [Running that smaller request on one Mac](08.5-native-selection.md#5-what-did-each-schedule-cost) saved a further $0.82. The timing difference depends on queues. Prefer one Mac for similar small requests. [Review](#reviewing-the-native-results) confirmed the comparison. [The adoption decision](#q-103) followed. [The cross-language comparison](08-affected-checks.md#refinement-trigger-and-resume-point) remains open.

On December 29 the owner clarified that a minute or two of extra wait matters little for a small run if it is meaningfully cheaper. Apply this preference to the [same selected tests](08.5-native-selection.md#4-compare-the-same-tests-three-ways). Keep the [speed goals](#how-should-we-group-ci-checks) for full PRs.

### Q-101

#### Who decides how many Macs to use? Can that change what has to pass?

**Closed.** R-21, R-25–26. On December 29 the owner chose [three responsibilities and three iOS layouts](08-affected-checks.md#how-many-macs-should-run-the-same-request) after [Q-100](#q-100). A scheduler can trade wait for cost without changing the selected work or how we verify coverage. [Review](#reviewing-the-scheduling-decision) confirmed that this decision leaves CI unchanged. [Q-104](#q-104) counts the planning Mac separately from those build and test workers.

### Q-102

#### When would three or six Macs be worth the extra cost?

**Closed.** R-21, R-26. The owner asked about the boundary on December 29. [08.5](08.5-native-selection.md#could-we-just-start-fewer-macs) measured one workload on one and six Macs. The original deferral ended when the owner requested [08.6](08.6-ios-selection.md#choose-among-measured-layouts). [Review of Q-102–108](#reviewing-ios-adoption) confirmed readiness. On December 30, [08.6 measured all three](08.6-ios-selection.md#which-workers-should-run). One Mac met the cost and wait preference on the matched request. Keep six for larger workloads and uncertain timing. Omit three until a measured workload warrants it.

### Q-103

#### Should iOS selection reach bottom PRs in one phase or three?

**Closed.** R-01, R-21, R-25–27. On December 29 the owner chose [one phase](08.6-ios-selection.md#5-rehearse-choose-layouts-and-activate) after [08.5](08.5-native-selection.md#outcome) established that a focused run is practical. Rehearse reduced paths on disposable inputs. Include activation and a switch back to full in the same verified implementation PR. Run that PR in full and check the first eligible ordinary PR after adoption. This planning request stops before implementation.

### Q-104

#### Should each bottom PR pay for a planning Mac?

**Closed.** R-21, R-25–27. On December 29 the owner accepted [one planning Mac](08.6-ios-selection.md#where-does-the-work-go) to evaluate Tuist before choosing workers. A second copy of the project graph would need independent maintenance. Show planning overhead separately and include it in total PR time and cost.

### Q-105

#### Can a PR omit the entire iOS build?

**Closed.** R-12, R-25, R-27. On December 29 the owner chose to include [proven empty requests](08.6-ios-selection.md#prove-an-empty-result). Keep all other checks. Mixed or uncertain changes keep full iOS when scope cannot be established. The broader [Linux-only docs idea](08-affected-checks.md#could-a-documentation-only-pr-avoid-starting-a-mac) is separate.

### Q-106

#### What may the implementation spend on extra hosted comparisons?

**Closed.** R-21, R-26–27. On December 29 the owner set [local checks first and about $50 extra](08.6-ios-selection.md#5-rehearse-choose-layouts-and-activate) for future execution, including the three-Mac comparison, fallback and handoff. This allowance is specific to 08.6 and separate from [08.5](#q-99). No paid trial during planning.

### Q-107

#### Where should the scheduler get recent timings?

**Closed.** R-21, R-26. On December 29 the owner required measured history for timing decisions and chose [small per-run CircleCI reports](08.6-ios-selection.md#keep-a-short-history-in-circleci). Use three recent compatible full main samples, with a fixed fallback when evidence is thin. Keep suite times usable for a future rebalance. No change to rebalancing in 08.6.

### Q-108

#### If one library changes, should CI compile and run all twelve members of the shared test module?

**Closed.** R-12, R-25–27. On December 29 the owner chose [a shared build and selective execution](08.6-ios-selection.md#which-parts-of-a-shared-binary-must-run) when safe. Keep the combined compilation to catch conflicts. Run every suite of the selected libraries where the input and suite owners are proven. Retain the whole group on uncertainty about sharing. Local focused reruns stay unchanged.

### Q-109

#### Must the target have a successful full main run before CI can select iOS work?

**Closed.** R-27–28. On December 30, 2026, the owner accepted relying on required PR checks and [daily coverage](08.7-main-validation.md#when-can-the-daily-run-be-skipped). Use [the same selector](08.7-main-validation.md#which-revisions-do-we-compare) after merge. This replaces the full target prerequisite and full validation on every push from [08.6](08.6-ios-selection.md). Keep #885 intact. [Reviewed](#reviewing-selection-on-main).

### Q-110

#### What if a main push already tested the entire revision?

**Closed.** R-21, R-28. On December 30, 2026, the owner chose to [skip the duplicate](08.7-main-validation.md#when-can-the-daily-run-be-skipped) if that exact commit already passed all checks. A selected run, a failure or uncertain evidence still needs a full run. [Reviewed](#reviewing-selection-on-main).

### Q-111

#### Which reductions should we investigate after the iOS rollout?

**Closed.** R-07, R-25–28. On December 31, 2026, the owner chose to record [three outlines](#execution-order-and-planning-horizon). Discuss [native resource ownership](08.8-native-resources.md) first. Then examine [web and tool checks](08.9-web-and-tool-checks.md) that still run even on an empty iOS request. Use both results for [InstallerKit](08.10-installer-consumers.md). [Review](#reviewing-the-three-selection-outlines) covered the order and examples. [Q-89](#q-89) still governs further skips.

### Q-112

#### When can we omit iOS builds and test workers for a content change?

**Closed.** R-07, R-12, R-25, R-28–29. On December 31 the owner asked to rely on package declarations and to tighten broad globs at the package. Use [evaluated SwiftPM and Tuist resources](08.8-native-resources.md#why-do-we-need-more-than-package-resources), snapshot ownership and actual generator inputs. [The folder probe](#when-can-an-empty-folder-lookup-be-wrong) rules out trusting every empty lookup. Retain obligations on moves and removals. Keep full iOS for unsupported readers. [Reviewed](#reviewing-native-resource-ownership).

### Q-113

#### Which results must remain when a website or tool suite is unnecessary?

**Deferred.** R-07, R-25–28, R-30. The [first reduced PR](#what-did-the-markdown-only-run-cost) still paid for both large jobs. After 08.8 separates missing input information from an unaffected product, [08.9](08.9-web-and-tool-checks.md) must trace each required result to its producer and verifier. A plan edit must still check agent guidance, [validate ownership](#q-116) and detect omitted CI checks. This blocks a smaller web or tool run, without changing the current iOS rule.

### Q-114

#### Which content should use the resource rule first?

**Closed.** R-22, R-25, R-29. On December 31 the owner added [ordinary Apple documentation](#who-uses-the-two-app-icons) alongside plan content, Station Type assets and app artwork. Keep agent guidance and every other non-iOS check. [08.8](08.8-native-resources.md#which-edits-can-qualify) limits when an absent reader can justify less work. [Reviewed](#reviewing-native-resource-ownership).

### Q-115

#### Should verified cases take effect in the implementation PR?

**Closed.** R-21, R-25–29. On December 31 the owner chose [local proof and ordinary CI](08.8-native-resources.md#acceptance-and-verification) with no extra paid trials. Enable verified cases in that change. The change itself must run in full. Confirm [the first eligible run](#post-merge-cleanup-and-verification) after adoption. This answers [Q-89](#q-89) for these cases only. Implementation still needs a separate request. [Reviewed](#reviewing-native-resource-ownership).

### Q-116

#### When should an unresolved owner fail validation?

**Closed.** R-12, R-29–30. On December 31 the owner agreed to [check the proposed checkout independently](08.7a-ownership-validation.md#what-must-have-an-owner). A source outside every target can escape even a full run. Fail structural validation when a required owner is missing. Keep full iOS for an uncertain comparison. [These five groups](#which-files-lack-an-ios-consumer) show why the absence of an iOS consumer alone cannot be an error. [Reviewed](#reviewing-ownership-validation).

### Q-117

#### How much of the check belongs in pre-commit?

**Closed.** R-21, R-30. On December 31 the owner requested early feedback and agreed to the [split between the final Git index and complete lint](08.7a-ownership-validation.md#what-would-a-contributor-see). Keep the staged check offline and portable. [The cost difference](#how-much-work-belongs-in-pre-commit) supports leaving the evaluated graph to the prepared Mac and required CI lint. [Reviewed](#reviewing-ownership-validation).

### Q-118

#### How can contributors work through an existing defect?

**Closed.** R-25, R-30. On December 31 the owner requested an escape hatch and a way to record existing defects. [The proposed controls](08.7a-ownership-validation.md#when-can-a-commit-proceed) separate a local one-commit bypass from an auditable exception for one defect. Keep complete lint mandatory, reject stale exceptions and require full iOS for an affected path. Start with no exceptions. [Reviewed](#reviewing-ownership-validation).

## Plan review

Reviewed December 23 against `04ee60039`, #814 at `234062e86` and #818 at `56df6b148`. The first review covered the design of 01 and 02 before execution.

- An independent reader asked why the installer checks a different revision. Added the README-only example, identified both layouts and distinguished files supplied to the trials from files the process can access. The reader rechecked the revised examples.
- A separate technical reviewer checked the source, trials and required contexts. We corrected cancellation of consecutive main pushes, required a positive model result, kept upper lint, specified the fresh fixture build and recorded the cost of compiling on idle days. The reviewer confirmed the revised plan. Q-01, Q-02, Q-03 and Q-06 were integrated and closed after these checks.

The second review covered both results and the six outlines. The independent reader asked which failures were forced and whether installation alone exposed missing dependencies. The [experiments](experiments.md) and [future checks](08-affected-checks.md) now distinguish the two and explain the fresh-checkout steps. A technical reviewer independently reproduced the graph counts and identified the Python reader of the Flyover sample, package tests the old discovery convention would miss and catalog writes required on failure. We added [generator traces](inventory.md#who-consumes-generated-files), corrected [03](03-installer-handoff.md) through [05](05-flyover-and-pages.md) and kept both tool suites in [08](08-affected-checks.md) pending the combined Pages check. Both reviewers rechecked the repairs. Q-04, Q-05 and Q-07 through Q-09 are integrated. The five deferred questions affect later work only.

### Phase 02a

December 23 against `6abeb1217`. An independent reader asked which helpers move and why stop before reorganizing all tools. Added an exact path, the import comparison and distinct inputs for Node and Astro. The reader rechecked the explanations. A separate technical review verified the callers, dependency order and test discovery. It confirmed that a report would combine multiple apps under “App”. Added product labels and regression cases to the host step, clarified the follow-up order, and rechecked the plan and its local links. Q-15 is integrated. Neither pass substitutes for running the checks.

### InstallerKit and Pages

December 23 against `92ef66395`. Early independent architecture input identified retained installs, private repository tag identity and partial deployment retries as distinct checks. The review covered the whole series, with execution detail for 03.

- An independent reader asked when a retired install disappears and how to reproduce the Node and cache trials. Added the I1 to I2 example, the prepared file location, the named scenario and the base sync command. The reader rechecked the revised instructions.
- A separate technical reviewer identified gaps in Swift compatibility, package test discovery, local preview and the old Pages bootstrap. Added the shared public example, an installed test with a passing-case guard, dev and preview checks, and a clean Linux replay. The review also distinguished capture and viewer versions, preserved main and manual releases, and traced the pre-install Python imports into 08. The reviewer rechecked these changes against the callers and found no remaining blocker for 03.
- Checked the [local trials](experiments.md#installerkit-follow-up-on-the-normalized-layout), dependency order, statuses, IDs and relative links. Rendered both diagrams at narrow and wide sizes. Q-10 and Q-16 through Q-19 are integrated. Q-11 and Q-20 still require the product and deployment rehearsals in 05 and 05a. This review did not verify an implementation or a hosted deployment.

### Flyover comparison

December 23 against `ec256132d`. Independent architecture input traced the shared snapshot scheme into the installer fixture. The [browser suite](../../Web/Flyover/tests/browser/server.mjs) also supplies synthetic images. The trial calls for a cold build and a separate check of real files.

- An independent reader spotted that the opening left the InstallerKit decision unclear. It now asks what 03 could safely shed. [05](05-flyover-and-pages.md) names the files the viewer reuses. The reader rechecked both.
- A separate technical reviewer found missing Linux inputs, two host checks to run separately and a need to compare the source identity across machines. Added those checks and separated the synthetic browser build from the measurement. The reviewer rechecked the commands, ten Python modules, handoff, failure cases and limits.
- Verified the phase order, IDs, local links and [03’s line counts](03-installer-handoff.md#decision-after-the-trial). Integrated Q-21. At that review, Q-22 awaited the experiment and Q-11 remained a decision for 05.

### Flyover trial results

December 23 against `2d19971e9`. Independent test review caught a hidden mobile label and a gap in matching image paths. All eight checks then compared the visible inspect button and the same card, variant and response bytes across A and B for each screen size and engine.

- Architecture and simplicity reviews separated the scheme dependency from the host checks, and the installed package from file assembly. Rechecked the [capture file list and direct workspace argument](03a-flyover-trial.md#what-to-keep) in separate probes.
- An independent reader asked which files survive and whether the installer probe ran. Clarified the disposable inputs, measured comparison and current dev behavior. The reader rechecked the capture and viewer changes.
- A separate technical review traced [05](05-flyover-and-pages.md#can-the-viewer-run-without-capture) through the full export, host scripts and `StuffTestHost`. Clarified where the first build stopped and which wrapper calls still need Astro. Rechecked those paths and the simulated interruption. Closed Q-22. [Older release support](05-flyover-and-pages.md#refinement-trigger-and-resume-point) was still deferred under Q-11 at that review.

### Removing unnecessary dependencies

December 25 against [`0e16e721d`](https://github.com/kyleve/Stuff/tree/0e16e721dbba3a16f247143ab3925e6862928999). Reviewed [04](04-tools-and-delivery.md) for execution and [04a through 08](#execution-order-and-planning-horizon) as outlines. Independent architecture review found the second PR read. We reproduced [the conflicting responses](04-tools-and-delivery.md#which-pr-response-authorizes-a-write) and both missing imports offline on Python 3.9.6.

- An independent reader initially expected a label removal after approval to prevent the write. Added the same timeline for both designs and clarified what each later phase can change. The reader rechecked those examples and the order of the retry cases.
- A separate technical reviewer traced the callers and reproduced the failures. We moved caller updates into each extraction step, added isolation checks for setup, Pages and CircleCI and separated portable tests from Mac compatibility checks. The reviewer rechecked the changes, including the first read after a conflict.
- Verified phase order, links, IDs, the figure at 360 and 540 px, and the [existing commands](04-tools-and-delivery.md#which-other-callers-must-work-in-isolation). The retained suite passed 196 Python and 26 Ruby tests. The installed catalog passed 11, workflow guards 12, and system Python passed 12 startup probes and 39 compatibility tests. These results describe the baseline. No implementation, preflight, signing or deployment took place in this review.

### Reviewing the receipt

December 25 against [`88141d4a5`](https://github.com/kyleve/Stuff/tree/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3). Independent architecture review identified the existing receipt as a place to separate the work. We checked [04](04-tools-and-delivery.md) in detail, [04a](04a-signing-and-publication.md) as an outline and the remaining phase dependencies.

- An independent reader asked whether sharing the IPA validator meant checking the file only once. We named all three checks and showed why a rejected write can change 102’s comparison base. The reader rechecked both examples and the [recovery cases](04-tools-and-delivery.md#recovery).
- A separate technical reviewer distinguished lost eligibility from unchanged releases that still request Pages. We [passed the actual receipt file](#what-determines-the-release-notes) between commands and tested both retirement paths with Where and Throw on PR 42. Only whole-PR retirement removed both sets of PR manifests. Neither changed Where’s main channel. The reviewer rechecked the corrections, including sibling releases and cleanup retries.
- Checked links, IDs, ordering and the [diagram](illustrations/installer-ownership.svg) at 360 and 560 px. Repeated the same suites and startup checks as [the previous review](#removing-unnecessary-dependencies) with the same passing counts. These trials cover current code with synthetic files and fake providers. No new implementation, signing, preflight or deployment.

### Verifying one signed build

December 25. Reviewed [04a](04a-signing-and-publication.md) for execution against [`f2fd50ffb`](https://github.com/kyleve/Stuff/tree/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81) and [main](https://github.com/kyleve/Stuff/tree/6b5c2a776ccd9a2b0223e3dc998f226a740ba534). Checked the series for scope and dependencies. No feedback on #819 or #820 at that head as of December 26, 00:14 UTC.

- Independent architecture review found a second file read, the signing configuration dependency and InstallerKit imports in a shared fixture. [Disposable trials](#what-if-the-ipa-changes-during-the-pr-check) confirmed each. Keeping the Mac entitlement and publication version checks separate preserved the second app’s staging behavior.
- An independent reader initially mistook a run number for an app version and the PR check for human approval. Named all three checks, showed why a retry keeps the original archive attempt and explained the temporary draft URL. The reader rechecked the summary, example, skip and recovery outcomes.
- A separate technical reviewer reproduced the file swap, lost replies and the [39 ordering cases](#why-split-the-checks). We corrected four skips in the trial, moved the upload test change into the client step and kept duplicate recovery with the existing writer test. The reviewer rechecked the caller comparison and acceptance criteria. The new Where setting example needs no app branch in the verifier.
- Checked the [comparison](illustrations/ipa-publication.svg) at 360 and 530 px, links, IDs, phase order, lint and 12 startup commands. On the unchanged source, 106 focused tests passed on each Python. InstallerKit passed 222 Python and 26 Ruby tests, its installed catalog passed 11, and CircleCI configuration passed 27. These suites overlap. The trials used fake services and synthetic files. No production change or live delivery was verified.

### Reviewing the Python experiment

December 25. Reviewed [04.1](04.1-python-boundaries.md), its effect on [04a](04a-signing-and-publication.md) and the [Ruby follow-up](https://github.com/kyleve/Stuff/blob/48fb55610cd22a5109b6c9a4b59ce145c7cc6181/Plans/2026-12-23-repository-boundaries/06-region-release.md#refinement-trigger-and-resume-point) against [`48fb55610`](https://github.com/kyleve/Stuff/tree/48fb55610cd22a5109b6c9a4b59ce145c7cc6181). Checked the series order and scope. No feedback on #819 or #820 at that head as of December 26, 00:31 UTC.

- Independent architecture review traced how product lookup, signing profiles and the shared fixture reach different callers. Preserved the product check and added controls for both real test consumers.
- An independent reader initially understood “download” to mean installing an app. Named the GitHub job, explained the older build skip and gave the same catalog import in three environments. The reader rechecked the explanation. We also included a forwarding file to keep the rename comparison fair.
- A separate technical reviewer reproduced the original import failures. Added a real local Git index for test discovery, separate directions for the cycle control, both import spellings, and an explicit Ruby revisit. The reviewer rechecked the scope, callers and dependencies. This review establishes readiness to run the experiment.

### Python trial results

December 25. Reviewed [04.1’s results](04.1-python-boundaries.md), [04.2](04.2-python-fixtures.md) for execution and [04a](04a-signing-and-publication.md) as its consumer against [`0c4ec806d`](https://github.com/kyleve/Stuff/tree/0c4ec806ddac7429a4acf0a125a117831fc11140). Checked the remaining series for scope and dependencies. No feedback on #819 or #820 through the [published results](04.1-python-boundaries.md#progress-and-execution-record) as of December 26, 01:19 UTC.

- Independent architecture and simplicity reviews identified the risk of mixing inspected inputs and an indirect import that the first command never called. Replayed the [single public entry point](04.1-python-boundaries.md#what-should-the-reader-expose) and called a new helper during download. Kept the dormant import as a separate control. The experiment used disposable copies.
- An independent reader confused artifact retrieval with installing an app. Named the GitHub job, distinguished the unchanged outputs from the moved fixtures, and clarified [what the receipt proves](04a-signing-and-publication.md#which-bytes-reach-github). The reader rechecked the explanations and the [two kinds of cycle](04.1-python-boundaries.md#why-check-both-files-and-packages).
- Separate technical review reproduced the package counts and checked the output hashes. We tested a loop through a package’s own re-export, a three-file diagnostic and a deep cycle that the default rule missed. Added the missing-source control and documented the [installed import gap](04.1-python-boundaries.md#can-a-green-check-miss-files). The reviewer rechecked coverage, the order of work and the evidence behind Q-26, Q-28 and Q-29. Q-27 stays deferred.
- On the unchanged sources, 222 InstallerKit Python tests, 28 pipeline, Flyover and CI tests, and 11 installed catalog tests passed. Agent guidance, lint, Git links and the figure at 360 and 600 pixels passed. These checks do not verify production adoption, native snapshots or signing.

### Python fixture and lint delivery

December 25. Independent architecture, simplicity and test design reviews exposed [a source the graph could miss](04.2-python-fixtures.md#coverage-and-cycle-checks), a risk of writing to an inherited Git index and mocked settings that masked errors in the Flyover command. The fixes passed the restored and failing cases. Final correctness review found no further issue. [04a’s handoff](04a-signing-and-publication.md#refinement-trigger-and-resume-point) identifies the remaining one-way imports.

### Preparing signed builds for execution

December 25. Reviewed [04a](04a-signing-and-publication.md) after [04.2 at `f6c9a7573`](https://github.com/kyleve/Stuff/tree/f6c9a7573c126cd940c59f8de929af74648bb3cc). The series keeps the receipt boundary and existing approvals. No new decision blocks 04a. Ruby remains deferred under Q-27.

- Independent architecture review and [rehearsal](#rehearsing-the-04a-handoffs) identified the upload mock, separate trust requirements for archive preparation and publication, and the lint checkout’s missing modules. We tested the replacement transport, a registration change and the import checks. The plan now moves each test with its caller.
- An independent reader initially mistook the receipt for GitHub’s digest confirmation. The reader rechecked the revised [summary](04a-signing-and-publication.md#summary) and Where example. We named the file that changes during the PR check.
- A separate technical reviewer reproduced the replacement, 39 ordering cases and all three retries with simulated services in memory. The reviewer checked both diagrams and confirmed the revised [lint scope](04a-signing-and-publication.md#what-can-a-caller-import) covers Python under `Tools`. Acceptance now distinguishes the two catalog import names from the two catalog modules that can write.
- Rechecked links, dependencies, [deployed callers](04a-signing-and-publication.md#which-callers-must-keep-working) and figures at 360 and 600 pixels. The unchanged checkout passed 222 Python and 26 Ruby InstallerKit tests, 11 installed catalog tests, 30 pipeline, Flyover and CI tests, and 27 CircleCI tests. Lint and all 18 lint tests passed after formatting the Python example. No implementation, signing or deployment.

### Phase summaries

December 25. Reviewed the summaries against the [original eight phases](https://github.com/kyleve/Stuff/tree/6abeb121711f4a76c75d2a67b59bbd468833e65d/Plans/2026-12-23-repository-boundaries) and [the series through 04a](https://github.com/kyleve/Stuff/tree/c4dae2590dfcdcc1c3a5eeffa5b672e8823686be/Plans/2026-12-23-repository-boundaries). An independent reader rechecked the limits of the staged site trial, retirement timing, download job and RegionKit’s `--check` mode.

Technical review narrowed [04a’s retry guarantee](04a-signing-and-publication.md#what-if-github-saved-the-change) to GitHub release writes and clarified that [08](08-affected-checks.md#summary) predicts InstallerKit checks even when the changed file belongs to another product. We checked links and prerequisites on both branches. This editorial update leaves the earlier experiments and their evidence in place.

### Retiring probes after 04a

December 26. The owner adopted the [trial rule](#which-checks-should-survive-a-trial) for R-12. An independent reader asked for an example and flagged 04’s earlier instruction to keep import probes. We dated that choice and used the recovered receipt to explain what stays. Independent technical review confirmed the five later outlines already use R-12 and identified startup as a separate guarantee. No feedback on #819 at `6288e380c` or #820 at `e3b6bbb22` as of 15:18 UTC.

In a disposable copy of [the original checkout](https://github.com/kyleve/Stuff/tree/e3b6bbb22f4a644a751556a627c88d34ef5b12bd), lint rejected 22 of 24 forbidden static imports. The two misses were the site loading the distribution and feed commands. A [site rule](../../.importlinter) rejected both and a path through the data helper while allowing catalog reads. We removed the three wrappers that reran 41 cases. All 41 still run normally. Static lint missed a dynamic import. The affected commands use ordinary imports, and we kept [startup checks](../../Tools/InstallerKit/Tests/test_circleci_archive.py) with site packages disabled.

The [publication tests](../../Tools/InstallerKit/Tests/test_distribution_boundaries.py) still retry all three lost replies. Two valid writer calls cover current and withdrawn approval, down from eight. Deliberately disabling archive validation, retaining the oldest history or skipping an equal build now fails the corresponding test. The original 04a trials remain the record of the wider comparison.

We counted subprocesses before and after [the cleanup in #820](https://github.com/kyleve/Stuff/tree/0f3608ff524d9f6359fe084a03ec94b8f8bf5e01). The preview, site data and site generation suites went from 40 catalog environment setups to 22 and from 22 Astro builds to 16. Four tests now inspect [one read-only site](../../Tools/InstallerKit/Tests/test_installer_update_site.py). The expected publication bytes still come from an independent run. The import rule tests needed 42 lint runs, down from 63.

During review of [the CI tests in #819](https://github.com/kyleve/Stuff/tree/d28bf75878f426a06f33a5b115a351ee664a1f5e), we appended `|| true` to a required command in a temporary copy. The old check accepted it. The revised check rejects it. A separate test shows why one passing case covers its unit bundle but cannot cover a different snapshot suite. The workflows and the run-all policy are unchanged.

### Planning the Flyover handoff

December 26. An independent architecture review traced capture through mise setup, the shared scheme and the host checks. It also found the catalog read that loses the revision and the editor test that uses a different build. These shaped [05](05-flyover-and-pages.md), [05.1](05.1-installer-and-editor.md) and [05.2](05.2-offline-assembly.md).

- **Readability.** The reader flagged the first-run delay, the difference between an expired success and an interrupted reservation, and two ways to get an empty index. We also clarified the missing-catalog failure, interrupted deployment and the coverage retained during prediction. The reader rechecked the revised explanations.
- **Technical review.** A separate reviewer caught stale drafts, uncertain worker completion and a smoke check that would pass without exercising export settings. We added the ordinary suite, kept the old commands working until the paired switch and reran the [retry model](#can-a-retry-start-the-same-capture-twice) with the stricter rule. The reviewer checked the revised proposal, counts and traces. Q-11 and Q-30 through Q-33 are integrated.
- **Scope.** Verified all 16 phases, dependencies and local links, including the two new outlines. The diagram rendered at 360 and 536 pixels. The existing 98 Flyover Python tests, 15 viewer units and two loader cases passed. This review exercised no new native capture, hosted publication or deletion.

### Retrying a failed capture

December 26. Reviewed the [retry policy](05-flyover-and-pages.md#what-can-retry) against [`4017f1b5b`](https://github.com/kyleve/Stuff/commit/4017f1b5bb0cceb2f828f094a3569ea809ccaa41). The owner accepted the first-day behavior and asked for a few attempts before giving up on a commit.

- **Readability.** An independent reader asked what counts as an attempt and what happens if the command fails after writing all the images. The reader rechecked the whole-batch example, the uncertain result and the distinction between a lost upload and a lost reply.
- **Technical review.** A separate reviewer found that logging can fail after rendering and cleanup can hide the files. At that point we required proof of early failure before cleanup. [The per-app design](05-flyover-and-pages.md#what-can-retry) removes that condition. The shared time limit and protection of the prior deployment remain.
- **Scope.** Checked the plan links and dependency order. All 32 existing tests covering Flyover CI, distribution, retention, workflows and CircleCI polling passed. The [earlier model](#can-a-retry-start-the-same-capture-twice) covers worker starts. The new retry cases await implementation. No live capture or publication.

### Independent Flyover sites

December 26. Reopened Q-33–34 after the owner simplified the definition of success. Q-35 adds independent site releases. An independent architecture review traced the shared worker, the current all-or-nothing artifact lookup and the single release protected by cleanup. See the [two-app trial](#can-where-publish-if-mr-review-fails).

- **Readability.** An independent reader identified two different meanings of a failed workflow. The reader rechecked the outcome table, who supplies expected sites, what blocks the queue and the last published capture used for future comparisons.
- **Technical review.** A separate reviewer found repeated workspace generation, incomplete thumbnail fixtures and missing checks for packaging and upload failures. The reviewer rechecked those changes, reproduced the cleanup risk and found no remaining blocker in 05. Q-33–35 are integrated. [Q-20](#questions-and-resolutions) stays with 05a.
- **Scope.** At [`b2623bc33`](https://github.com/kyleve/Stuff/tree/b2623bc33301b4d01d59711e81d226c780fbfd05), 98 existing Flyover tests, six CircleCI polling tests and five focused [command tests](../../Tools/Testing/Tests/test_xcode_command_contracts.py) passed. Checked the 16-phase dependency order, local links and both diagrams at 360 pixels and full width. The new behavior remains an implementation check. No live capture, deployment or change to CI.

### Reviewing release units

December 26. At [`18dc51116`](https://github.com/kyleve/Stuff/tree/18dc5111681dfdc7def03eaecdffea0d260f0078), an independent architecture review traced a retirement across apps and identified two gaps in relying on link and collision checks alone. The [file trial](experiments.md#which-files-change-with-a-where-build) reproduced stale pages with valid links. Adding `apps/where/new.html` to a complete installer tree passed the collision check. [05.2](05.2-offline-assembly.md#what-defines-a-release-unit) requires checking each file against its owner.

- **Readability.** An independent reader rechecked the distinction between failed recording and damaged release, the stale status example and the first use of stored sites in 05a. The queue example now shows why two changes to Where can still conflict.
- **Technical review.** A separate reviewer reproduced the stale status, extra file and multi-app retirement cases and checked the Flyover measurements. Both reviewers rechecked [the distinction between a failed public download and a missing private site](https://github.com/kyleve/Stuff/blob/91d132a9121574e59c9676a00b44fd33b6235f49/Plans/2026-12-23-repository-boundaries/05a-pages-deployment.md#what-starts-a-release). Q-36–38 are integrated. No blocker for 05. [Q-20](#questions-and-resolutions) remains with 05a.
- **Scope.** Ran 33 existing InstallerKit tests and 19 Flyover tests. Checked the [local measurements](experiments.md#pages-release-units), the chart at 360 and 560 pixels, links and the 16-phase dependency order. No new deployment code, hosted transfer measurement or live publication.

### Reviewing the whole-site refresh

December 26. An independent architecture review at [`91d132a91`](https://github.com/kyleve/Stuff/tree/91d132a9121574e59c9676a00b44fd33b6235f49) traced the existing queue through cleanup. A [retry trial](experiments.md#can-a-newer-run-number-contain-older-pages) reproduced a stale build passing the current guard. The proposal now requires a fresh build from the same attempt.

- **Readability.** An independent reader caught conflicting promises about independent releases in 05.1. The reader rechecked when inputs are read, what blocks the single upload and how to retry.
- **Technical review.** A separate reviewer reproduced the retry failure and found that a non-main request could displace a waiting refresh. Pages could also finish a submission after the job timed out. Both reviewers rechecked [queue isolation and cutover](05-flyover-and-pages.md#how-should-pages-retry), [interruption](05-flyover-and-pages.md#recovery) and cleanup against the original checkout. Q-17–20, Q-35–36 and Q-38 are integrated. No blocker for 05.
- **Scope.** Passed 84 existing Flyover and InstallerKit tests. Checked [five runs](experiments.md#what-did-the-pages-workflow-spend-time-on), local links, all 24 dependencies and the new diagram at 360 and 560 pixels. The retry trial used simulated responses. No workflow changes, provisioning or live deployment.

### Reviewing the Flyover implementation

December 26. Compared the [reviewed scope](https://github.com/kyleve/Stuff/tree/7b77d3afaa0dd5d79ba078e8c7a6369673c97206) with the [implemented boundary](05-flyover-and-pages.md#outcome). No feedback on #819 or #820 at 18:07 or 19:11 UTC.

- **Architecture and simplicity.** Independent reviewers traced recording through delivery. A second adapter needed no dispatch changes. Keep the app catalog local and wait for a second real adapter before sharing its test setup. Keep one queue and rebuild the whole site.
- **Correctness and lifecycle.** Reviews found that a lost upload reply could trigger a second upload. Check the draft receipt first. An interrupted deployment could hide behind a skipped attempt. Look back to the last confirmed submission. [The provider and workflow checks](05-flyover-and-pages.md#execution-record) exercise both failures.
- **Tests and readability.** Reviewers checked which failures survive the disposable trials and what callers need to know about partial success. Separate plan passes clarified the first refresh, the environment needed to reproduce the Mac run and the [limitations of the format comparison](experiments.md#would-jpeg-shrink-flyover).

### Reviewing the installer and editor plan

December 26. Refined [05.1](05.1-installer-and-editor.md) against [`d188a0fdf`](https://github.com/kyleve/Stuff/tree/d188a0fdf130ba11305562b56b48c64091d12f23). No comments, reviews or unresolved threads on #819 or #820 at 19:48 or 20:04 UTC.

- **Architecture.** An independent reviewer found the retirement caller and the retry that could drop Station Type. We traced both workflow generations and [reproduced the silent omission](experiments.md#what-would-reach-the-upload-step). Keep one private catalog read and a small caller for the two checked results.
- **Readability.** An independent reader asked whether a closed PR’s page disappears, and when the public feed changes. The reader rechecked [the failed refresh and retry](05.1-installer-and-editor.md#why-rebuild-the-whole-installer), both URLs and the distinction between removing temporary files and pruning published captures.
- **Technical.** A separate reviewer checked the proposed commands, dependencies, diagram and failure paths. We distinguished a missing file from an invalid response and moved the affected tests into each step. The reviewer rechecked the private input, [two-app retirement](experiments.md#can-a-site-refresh-retire-both-apps) and startup requirements. All three focus links resolved. All 16 plans and 24 dependency links remain acyclic.
- **Evidence and limits.** The [Mac trials](experiments.md#can-each-site-build-on-its-own), 118 existing Python tests and three system Python 3.9.6 startup checks passed. The figure rendered at 360 and 536 pixels in Chromium and WebKit. These were planning trials. The [execution record](05.1-installer-and-editor.md#progress-and-execution-record) covers the delivered commands, native captures and workflow rehearsal.

### Reviewing the installer and editor delivery

December 26. Reviewed [the implementation](https://github.com/kyleve/Stuff/compare/23530e54b70ad0002c2c4d3b54b99e0491e08b1a...d0edea3ceffe09e67c60b88b2f3a02cd8fdae9f1) against [the agreed plan](https://github.com/kyleve/Stuff/blob/23530e54b70ad0002c2c4d3b54b99e0491e08b1a/Plans/2026-12-23-repository-boundaries/05.1-installer-and-editor.md). Independent reviews covered correctness, state, architecture, simplicity, test design and documentation. The [execution record](05.1-installer-and-editor.md#progress-and-execution-record) includes the results and remaining limits.

- **Which build did the Mac test?** An independent reader mistook the Mac output for the files Linux uploads. The [summary](05.1-installer-and-editor.md#summary) now distinguishes the two builds. The [retirement example](05.1-installer-and-editor.md#why-rebuild-the-whole-installer) also compares saving PR 42’s retirement before and after the catalog read.
- **Which checks stay in CI?** The technical review separated the staging test from the Linux upload rehearsal and corrected which commands invoke Astro. A separate failure probe confirmed server shutdown. The experiment links now point to the versions under test.
- **Can the build expose a credential?** A malformed authorization header or HTTP status could appear in a diagnostic. The reader now rejects line breaks and [the transport](../../Tools/InstallerKit/github_api.py) reports the failure category. The [Flyover build](../../Tools/Flyover/flyover_site.py) now shares the same restricted environment as the other production builds.
- **Can both tools work but the workflow fail?** A test that called the Python functions directly missed a renamed flag. The [handoff test](../../Tools/Pages/Tests/test_stage.py) now reads the actual workflow arguments, fetches a fixture and builds both sites. The [import checks](../../Tools/Architecture/Tests/python_imports.py) also reject an indirect fetch from staging.
- **Which URL is authoritative?** Two parsers could disagree about the editor’s public domain. The [production test](../../Tools/SubwayMosaic/Tests/test_site.py) uses a domain where the difference matters. The builder checks the same URL that Astro uses.

The [paired run](05.1-installer-and-editor.md#what-would-a-broken-icon-do) justifies keeping validation with each product. The [single deployment](#why-publish-everything-together) remains a shared failure point. The last-minute catalog check and verification across all outputs remain in [05.2](05.2-offline-assembly.md). No production publish, signing or recording was part of this work.

### Reviewing command ownership

December 26. Reviewed the [06a outline](06a-command-ownership.md) and its use in [07](07-circleci-macos.md#how-do-we-know-the-host-checks-came-across) and [08](08-affected-checks.md#would-a-smaller-run-help) against [`92e99aa4d`](https://github.com/kyleve/Stuff/tree/92e99aa4d7765a2eba1707f8ace8677feaddef18). An independent architecture review identified both calls from Flyover into `./test` and the different failure rules for profiling and flakiness analysis.

- **Readability.** An independent reader thought the local shortcut ran just the three checks in the Mac diagram. The reader rechecked the four local calls, the separate web job and the open decision about focused requests. The migration now starts with an intact job for comparison. The selection example explains how two passing branches can fail together.
- **Technical review.** A separate reviewer caught a reference to only two of the three Mac checks in 08 and an ambiguous count in [the trace notes](#what-did-the-command-traces-show). We corrected both, identified the workflow test that pins the current call and rechecked the three outlines. [Q-42](#questions-and-resolutions) blocks readiness of 06a alone.
- **Verification.** Six existing workflow, web worker and command tests passed locally. Checked the diagram in Chromium and WebKit at 360 and 536 pixels, the plan links and 26 dependencies across 17 numbered files. This was a planning review. No new runner, provider move or test reduction was exercised.

### Reviewing the CI split

December 26. Reviewed [07](07-circleci-macos.md) and [07a](07a-ci-migration.md) against [`b678c6018`](https://github.com/kyleve/Stuff/tree/b678c6018c1b9fcaebb3fd3eefecffda13d54447), with the related changes in 05.2, 06a and 08. Independent architecture input connected job placement to both native coverage verification and [weekly cost reporting](#what-did-the-workflow-rename-hide).

- **Readability.** A separate reader initially took “direct move” to mean moving page generation. The revised comparison fixes the destination for Mac validation and varies the grouping. The reader rechecked the two-PR example, the fixture handoff and the separation of parallel verification from the authorized switch.
- **Technical review.** A second reviewer reproduced the cost replay and found that the current `Tool Tests` join cannot read the result of a moved job. The outlines now require both results, exclude PR caches from release jobs and separate trigger setup from cutover. The [fixture comparison](07-circleci-macos.md#why-does-an-ios-build-install-npm-dependencies) must rule out duplicate rendering. The reviewer rechecked these changes.
- **Checks and limits.** Passed 28 workflow, web worker and reporting tests, 28 CircleCI helper tests and the [Pages integration test](#what-do-the-four-web-installs-buy). Verified the current 85-suite snapshot plan, both revised illustrations at phone and desktop widths in Chromium and WebKit, agent guidance, local links and 29 dependencies across 18 plans. We exercised existing code only. No new hosted layout, iOS build, signing, deployment or settings changes.

### Reviewing offline assembly

December 26. We reviewed [05.2](05.2-offline-assembly.md) against [`1abbfc7d3`](https://github.com/kyleve/Stuff/tree/1abbfc7d3f67c820ac0d6ef81da572a919e878e3). Both PR heads matched the checkout at 22:04 UTC. Neither had new review feedback. Independent architecture review traced a second viewer and a documentation site. It identified where directory ownership, mixed-case aliases and the catalog handoff could fail. [Local trials](#can-pages-replace-one-site-without-running-a-builder) informed the draft.

An independent reader found that the single-channel example could be mistaken for closing the whole PR. We repeated the trial with the two-app writer, clarified both cases and distinguished private cleanup from capture retention. The reader rechecked the explanations. We also clarified that a retirement already included in the installer can pass.

Independent technical review found two [decoding gaps](#what-can-the-last-catalog-read-catch). The plan now calls for type-sensitive feed comparisons and repeated-key rejection before capture selection. The revised steps also test an event SHA older than the checkout, a replaced private snapshot, a broken link under ordinary discovery and startup before mise. Both reviewers rechecked their findings. No blocker remains.

At that revision the Pages group passed three tests. A focused run passed 56 more in the Pages deployment, Flyover workflow, viewer inclusion, retention, bundle, site file, installer file, feed and Station Type suites. The three existing commands started under macOS Python 3.9.6. The diagram fit at 320, 360 and 560 pixels in Chromium and WebKit. All 18 plans formed an acyclic graph with 29 dependencies. This is a planning review. No production change, hosted queue, signing, native build or deployment was tested.

### Reviewing the offline assembly delivery

December 26. We traced a second app, a documentation site and a two-app retirement through 04, 05, 05.1 and [05.2](05.2-offline-assembly.md#progress-and-execution-record). Keep one caller and one offline assembler. A second app needs registration and its own capture. A new kind of site needs a builder and a route in the caller. Neither needs the copier or another product to recognize it. The [Flyover directory](../../Tools/Pages/flyover_directory.py) links to the app library, so Pages now owns it along with the marker. Builders keep their own checks.

- Independent architecture and simplicity reviews found a duplicated editor route, an early output check that missed a linked parent and imports that could bypass product boundaries through a helper. The caller now derives the editor URL from its mount. The assembler requires a private parent. [Import checks](../../.importlinter) cover indirect dependencies too.
- File handling review exposed a cleanup failure after rename. [Staging](../../Tools/Web/site_files.py) now finishes with the rename. Each attempt owns its work directory exclusively. The destination checks protect existing outputs. They do not coordinate concurrent writers to the same path.
- Correctness review found links that lost a semicolon or retained dot segments and a test helper unavailable in system Python. [Navigation](../../Tools/Pages/navigation.py) resolves paths under the configured base, including same-origin absolute links. A separate check passed 33 cases across three bases, including a Unicode host and its browser spelling. All 17 Pages tests passed on macOS Python 3.9.6.
- Test review tried five changes that initially passed. The tests now fail if a verification step can continue on error, staging rereads a replaced snapshot, an all-null selection enables pruning, the renderer reports the wrong digest or a required entry point disappears. The temporary probes stay out of the suite.

The queue and deployment protocol are unchanged. The final read reduces the interval in which a catalog write can overtake the installer. The [ordering rehearsal](05.2-offline-assembly.md#progress-and-execution-record) confirmed why a subsequent refresh is still necessary. The direct failure cases cover this read without adding a coordination model.

### Reviewing the RegionKit plan

December 26. This review covered the **earlier Ruby proposal**. The [original 06 plan](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md) follows [05.2 at `eeade654e`](https://github.com/kyleve/Stuff/tree/eeade654ea21d6cf9c8b8d774efa7b022c8f8092). At 00:19 UTC on December 27 the base [#819](https://github.com/kyleve/Stuff/pull/819) still pointed to `d28bf7587` and [#820](https://github.com/kyleve/Stuff/pull/820) to `eeade654e`. Neither had review feedback. Independent architecture and recovery investigations informed the [temporary trials](#what-does-a-region-edit-change). The existing RegionKit tool group passed 17 Ruby cases with 639 assertions. The separate GIS runner passed 17. We did not run the app, a live refresh or the complete historical North American replay.

An independent reader first thought adoption compared proposed files with the current app. We put the alias edit after candidate preparation, named both sides of the comparison and illustrated a failed regeneration after successful recovery. The reader confirmed the explanation and diagram. Both writer rows now show the recovery step.

Independent technical review found two gaps. A full release check would reject partial hierarchy fixtures before exercising their rules. A cycle check cannot detect the time an import runs. The [test plan](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md#which-tests-need-the-whole-release) now exercises a shared in-memory operation and reuses an existing isolated command run. We also distinguished the European accuracy requirement and added fresh-checkout prerequisites and real launcher contention.

The reader rechecked which tests stay. The technical reviewer rechecked the migration, dispatch and lock probes. We clarified that the existing locked gems serve other tool suites. No new RegionKit gem is required. The diagram fit at 320, 360 and 496 pixels in Chromium and WebKit. Links, the 18-plan graph with 29 dependencies, `./sync-agents --check` and `git diff --check` passed. That review applied only to the Ruby design.

### Reviewing the Python rewrite

December 26, 2026. At 01:10 UTC on December 27, [#819](https://github.com/kyleve/Stuff/pull/819) and [#820](https://github.com/kyleve/Stuff/pull/820) still pointed at `d28bf7587` and `97d1f1811` respectively. Neither had comments, review summaries or inline threads. That [earlier Python proposal](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06-region-release.md) left [05.2](05.2-offline-assembly.md#outcome) as the last implementation.

- **Architecture and recovery.** Keeping the existing journal lets Python finish a Ruby installation. The [recovery trial](#can-python-finish-a-ruby-installation) showed why recovery must precede reading today’s aliases. Early review also identified the compiler dependency in ordinary tests. After the owner ruled out rebuilding missing drawings, the [Python-only trial](#can-python-generate-all-the-outlines) removed that dependency. We preserved explicit full detail, the interactive map and the app’s separate tracking path.
- **Reader review.** An independent reader initially thought the app build would change. The [opening](06-region-release.md#summary) now distinguishes the checked-in sources from raw downloads. In [06a](06a-command-ownership.md#what-could-a-macro-decision-accidentally-skip) the same broken backup illustrates both focused test choices. Only Ruby lint needs 06. The reader rechecked both pages.
- **Technical review.** A separate reviewer caught the two drawing scales and Python’s more permissive integer decoder. We reproduced both differences and checked that independent frame decoding can keep the catalog’s value semantics. The reviewer verified the new evidence, the Ruby job and the New York outlines. All nine focus links resolve. The 18 plans have 31 prerequisites and no cycles. [02](02-boundary-trials.md) shares a baseline with 01 and depends on no earlier phase.

The three RegionKit figures fit at 320, 360 and 496 pixels in Chromium and WebKit. `git diff --check` and `mise exec ruby -- ./sync-agents --check` passed. We ran the existing [native suites](#what-does-the-swift-suite-already-prove) as discovery. The [trial limits](#can-python-generate-all-the-outlines) still apply. Production commands, device fault handling and CI have yet to change.

### Reviewing the RegionKit commands

December 26, 2026. Reviewed the proposed command and recovery changes against [`c1ea22c0b`](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06-region-release.md). This revision changes the plan only. At 01:32 UTC on December 27, [#819](https://github.com/kyleve/Stuff/pull/819) and [#820](https://github.com/kyleve/Stuff/pull/820) still pointed to `d28bf7587` and `c1ea22c0b`. Neither had comments, review summaries or inline threads.

- **Ownership and interruption.** Separate architecture and recovery investigations identified two risks. The European fetch could write to the cache before checking its destination. A North American change report could mix two installations. [Validate paths first](06-region-release.md#when-can-the-converter-download) and read the report inputs under a short lock. [The command](#how-would-maintainers-run-regionkit) and [restart](#what-can-recovery-throw-away) trials used disposable copies.
- **Reader review.** An independent reader initially took recovery to mean restoring the old release. The [example](06-region-release.md#what-happens-when-a-name-changes) now follows new polygons beside the old index. The reader confirmed that recovery installs the approved update in full and only a blocked command needs to run again.
- **Technical review.** A separate reviewer identified a gap between checking a destination and renaming into it. The [publication rule](06-region-release.md#when-can-the-converter-download) now requires exclusive use at that point. We also guarded GIS setup against failure to create its temporary directory. The reviewer rechecked the collision test, both kinds of interruption, all five focus links, file counts and figures. The 18 phases still have 31 prerequisites and no cycles.

All three figures fit at 320, 360 and 496 pixels in Chromium and WebKit. The first CI run selected the entire Markdown page for ShellCheck because the example included a shell header at the start of a line. We reproduced it, moved the header into prose and ran `./shellcheck` successfully. `git diff --check` and `mise exec ruby -- ./sync-agents --check` passed. We ran the three operator examples through the temporary command in sh, zsh and Bash with stand-in builders. No live refresh, full North American replay, app change or CI change was part of this revision.

### Reviewing the command split

December 26. Reviewed [06a](06a-command-ownership.md) against [`40379338f`](https://github.com/kyleve/Stuff/tree/40379338fdb9f6f5a8de27a23e9157b416749160) and the earlier phases it revises. The initial independent architecture review distinguished [Swift dependency checks](#what-belongs-in-the-lint-command) and caught the duplicated layout pass.

- **Reader review.** An independent reader expected a Ruby scan on every invocation and counted Bumper on upper PRs. We named the two upper jobs, clarified that Ruby runs in lint and [compared the same filter](06a-command-ownership.md#what-should-a-focused-request-run) with broad and named requests. The reader rechecked those choices, the backup skill and wrapper ownership. We added a worked example for nested retries.
- **Technical review.** A separate reviewer found that [backup verification](06a-command-ownership.md#what-should-a-focused-request-run) promises two results and a green ordinary run can skip the decoder. The reviewer also identified lost file filters and a missing retry shape. We reproduced the [filter loss](#which-local-requests-trigger-unrelated-work) and [retry issue](#what-can-a-failed-run-tell-us), specified both backup calls and both Flyover methods, and corrected the wrapper guidance in the steps. Recheck covered the affected callers, the original six focus links and both figures.
- **Root commands and the rename.** The reader caught ambiguity about upper PRs and an outdated description of Pages assembly. The revised [08 outline](08-affected-checks.md#what-if-a-root-command-changes) limits the rule to eligible PRs and retains the current assembly checks. The technical reviewer reproduced the [historical counts](#how-often-do-root-commands-change). We pinned the sample and included moves and permission changes. Both reviewers rechecked the [05.1 prerequisite](06a-command-ownership.md#which-command-runs-web-prototypes). The rename trial exposed an assertion that matched both names. Require the exact prefix and both recovery hints.
- **Web follow-up, December 26.** The architecture reviewer found the [empty argument](#can-a-product-share-the-server-without-using-the-prototype-command) and overlapping Git LFS setup. A fresh reader initially took the [Flyover trial](#what-can-the-three-astro-sites-share) for a shipped change. The reader confirmed the revised scope, [stale editor example](06b-web-tooling.md#which-editor-should-the-browser-suite-test) and post-06b baseline. A separate technical reviewer caught the working directory in [the launcher check](06a-command-ownership.md#can-we-still-trust-the-evidence) and requested a stronger handoff. We repeated it with both launchers absent when stopping the original server. The reviewer rechecked the instructions, links and all 34 dependencies across 19 phases.
- **Limits.** These are checks of the plan, existing code, synthetic results and disposable trials. Xcode result formats, new command behavior and full hosted coverage still need implementation verification.

### Reviewing the Ruby boundary

December 26. The independent architecture review at [`7bd894335`](https://github.com/kyleve/Stuff/tree/7bd894335a50efdc5ac124c0eeb2057cf80a6ff6) identified the preflight’s private method call, hidden setup round trip and bootstrap constraint. [Controller probes](#can-each-controller-check-its-own-inputs) and [a link trial](#when-does-setup-need-yaml) narrowed the transition.

An independent reader mistook the controller check for one controller testing two revisions. We showed both on the same PR head, distinguished the missing-file and cycle trials, named both Python checks and listed the four bootstrap paths. The reader also caught a misplaced delimiter in Q-27. The reader rechecked the revised explanations and Q-27.

A separate technical reviewer found a gap between the command and workflow tests. Both could pass without calling the Fastfile’s public gem entry. We [replayed the archive lane with fake actions](#what-did-the-fastlane-gem-prove), reproduced [four setting conflicts](#which-settings-must-the-controller-protect), and added both cases to [06a.1](06a.1-fastlane-gem.md#refinement-trigger-and-resume-point). The review also identified [two fixtures that copy Ruby files](06a.2-signing-operations.md#refinement-trigger-and-resume-point), existing Python product tests, other YAML callers and [Flyover’s place in the integration test](07-circleci-macos.md#why-does-an-ios-build-install-npm-dependencies). The reader rechecked the example and the change from two sites to three.

Both reviewers rechecked the affected passages. The technical reviewer verified the 24 plans and 43 dependencies. We checked the diagrams at 320 and 720 pixels and [ran the current Ruby suites](#which-ruby-tests-would-a-port-miss). This closes [Q-27 and Q-60–61](#questions-and-resolutions) for planning. Verify the new Python checks, old and new controllers together and fresh checkout YAML setup during their respective migrations. [Q-62](#questions-and-resolutions) leaves the last decision open.

### Reviewing the command delivery

December 27. Reviewed [the implementation since the command proposal](https://github.com/kyleve/Stuff/compare/4b03dcda730edf6fcefa7fd72557b58997d14fcf...7422e6d817edc9e7d348d264485999701bf22f99) in [#820](https://github.com/kyleve/Stuff/pull/820). The parent [#819](https://github.com/kyleve/Stuff/pull/819) stayed at `d28bf7587`. Independent reviewers checked architecture, correctness, simplicity, test coverage and readability. A separate correctness pass caught missing unnumbered retries and a recording group that might still be writing. The reviewer rechecked both [at `7422e6d81`](https://github.com/kyleve/Stuff/commit/7422e6d817edc9e7d348d264485999701bf22f99) and reported no remaining issue in those paths.

- **Add another recording.** A disposable second registration reached only the simulated `Flyover-InspectorSnapshotTests` scheme and its one method. The test launcher was absent. A real new app still needs an actual snapshot target, a hosted method and its registration. The [workspace](../../Workspace.swift#L41-L62) derives the recording scheme from that target.
- **Add another host check.** A new suite needs its own invocation, a place in [the broad local requests](../../Tools/run_tests.py) and a visible CI step. Neither the macro suite nor the recording command needs to know about it. Keep the split even when three commands share a machine.
- **Trust the result.** Review found a stale manifest, a grouped suite that could be attributed to the wrong bundle and a parent process that could return before its writer. A real Swift test showed that Xcode repeats retry numbers across arguments. The [execution record](06a-command-ownership.md#progress-and-execution-record) shows the corrections and the tests that distinguish them.

The two hardest cases were mapping grouped tests to their original bundles and interpreting incomplete Xcode output. The Apple tools own those decisions. A later selector can request a whole bundle without duplicating them. [06a.1](06a.1-fastlane-gem.md) and [06b](06b-web-tooling.md) remain outlines. [Q-62](#questions-and-resolutions) still belongs to fresh-checkout bootstrap in 06a.4.

### Reviewing the Fastlane proposal

December 27, 2026 at [`d1b5b3303`](https://github.com/kyleve/Stuff/commit/d1b5b3303b247f76fd61ac29af6bd5c50c7aa030). The independent architecture reviewer traced a new app with a widget and found that the original bundle ID could be lost. We reproduced the [paired mismatch](#what-if-the-profile-and-project-agree-on-the-wrong-app) and [added a fourth app](#which-controller-catches-a-new-app) to temporary fixtures. Retain the existing single-lane ordering and signing-state owner. No concurrent protocol changes.

An independent reader initially understood the unsigned check to be responsible for wrong profiles. We separated the two problems in the summary, named both widget IDs beside the figure and added the control case. The audience table now states which project setting stays fixed. The reader confirmed both examples and asked which controller registered Example. We named both files in the proposed checkout and the reader confirmed the distinction.

Technical review found two distinct `profiles.json` files, references to retiring tests, and a pre-mise caller of the profile module. The plan now protects the cleanup record, pairs documentation changes with the owning moves, distinguishes the independent comparison from fail-fast CI and requires system Python and isolated package checks. The disposable prototype exercised the Fastfile using `Repository.root` and the isolated load inside the test runner.

Both reviewers rechecked the clarifications. The technical reviewer found no remaining blocker after tracing the fourth app through both controllers, Match and Gym. We repeated the unsigned comparison with [the current main](https://github.com/kyleve/Stuff/tree/b0ed47b824c8e3f6e3de59002981cb766ad81093), which has the same signing files as the stack base. The plan graph, links and both render widths passed review. This establishes a proposal only.

### Reviewing the Fastlane delivery

**Which work would combining 06a.1–3 save?** We tried the existing `./signing` interface from another directory with the [packaged workflow](06a.1-fastlane-gem.md#3-private-gem-and-required-suite). All three lanes kept their arguments. [06a.2](06a.2-signing-operations.md) can replace the caller directly. Keep the [temporary Ruby check](#post-merge-cleanup-and-verification) until the deployed controller runs Python. Combining local changes cannot bring that date forward. The temporary keychain needs its own recovery tests. [06a.3](06a.3-python-tools.md) has separate callers and output contracts.

**What did the reviews change?** A second export could claim the output directory while Match ran. The lane now claims it exclusively before Gym. A competing synthetic IPA survived unchanged. Tests also caught a decoder diagnostic that quoted a private encoding name. Failures now distinguish unavailable signing assets from errors in the project or the runner’s temporary state. Recovery names the source revision to use.

The architecture and correctness reviews tried a fourth app with two targets and an extra required setting. Reordered rows exported the correct IDs. Only the controller that registered the app rejected a bad widget setting. Invalid iCloud values now fail when reading the registration. [Ruby lint](https://github.com/kyleve/Stuff/blob/40ac6bc4a30ba809c3c075187f34d16d6e87b719/Tools/Architecture/ruby_imports.rb) covers helpers anywhere in the gem’s library, case variants and paths back into the checkout. [Python lint](../../.importlinter) also excludes setup’s credential and PR helpers.

The simplicity, test and readability reviews found that a no-op unsigned command and a lost profile check after regeneration could escape. The existing tests now drive the command and exercise a wrong UUID after regeneration. The lane fixture uses Match’s key formatter and rejects unknown Fastlane actions. Only the [distinct failure cases](06a.1-fastlane-gem.md#3-private-gem-and-required-suite) belong in the permanent suite. No change to cross-job coordination or signing authority was needed.

### Reviewing signing operations

December 27, 2026. Reviewed [06a.2](06a.2-signing-operations.md) against `dfa7bb40d`. The owner requested refinement before implementation. The [command](#can-setup-stop-launching-itself) and [runner trials](#can-a-failed-archive-clean-up-without-bundler) used temporary directories and fake services.

The independent reader could trace one refresh in both versions at 343 and 840 pixels. The [PR example](06a.2-signing-operations.md#who-can-enable-distribution) now names both controller files and distinguishes a request never sent from a lost response. The steps make empty CI variables and the difference between an absent directory and a missing record explicit. The reader rechecked the full phase and affected overview sections and found the ambiguities resolved.

A separate technical reviewer identified a [second Python startup](#which-python-loads-the-checker), [changed entries under a stable ID](#what-if-the-app-id-stays-the-same) and [false success on an inaccessible directory](#can-a-failed-archive-clean-up-without-bundler). We reproduced all three. The steps now cover both interpreters, comparisons of the selected entries, lookup errors and lost replies. They also include the catalog suite, guidance sync and the recovery location in diagnostics.

On rereading, the reader asked which directory mismatch stops all cleanup. [Step 2](06a.2-signing-operations.md#2-move-preparation-and-cleanup-together) now separates a replaced signing directory from a changed profile directory. The reader confirmed the distinction. The technical reviewer then rechecked the steps, source, trial results, links and dependencies. No blocker remains for [Q-64–65](#questions-and-resolutions). One owner and synchronous steps let us exercise the relevant interruption points directly. No existing protocol specification was affected. The trials did not validate live keychains, hosted signing or cancellation.

**Runtime revision, December 27.** While executing from `f2703da5b`, the owner chose [one pinned CLI](06a.2-signing-operations.md#which-python-starts-signing) in Q-66. An independent reader needed the meaning of “controller” sooner and a reason that even help uses the pin. The reader confirmed the revised example. A separate technical reviewer traced Where’s help through signing and found it in the dependency-free command list. [Step 1](06a.2-signing-operations.md#1-replace-the-command-and-remove-the-return-trip) now moves that case to the wrapper. [Step 2](06a.2-signing-operations.md#2-move-preparation-and-cleanup-together) must also reject preparation without the pin before touching any files or keychains. The reviewer also found that mise overrides could replace the pin. An offline trial with a valid override resolved an unavailable repository version to the override. Requesting the exact checked-in version rejected it. The gem now receives the same interpreter path.

### Reviewing the signing delivery

December 27, 2026. We reviewed the change from `f2703da5b` across the [CLI](06a.2-signing-operations.md#1-one-command-and-one-lane), the Fastlane gem and [runner cleanup](06a.2-signing-operations.md#2-recover-on-the-same-runner).

**How does a fourth app fit?** The architecture and simplicity reviews traced the same [fourth-app example](#can-setup-stop-launching-itself). Adding an app uses the existing registrations and lane. Setup owns remote changes. The shared launcher owns the final source and app check. The separate state owner has no app-specific work. A single runner executes these operations in order. We checked interrupted processes directly. There is no new coordination protocol to model.

**Can invalid state look safe?** Correctness and lifecycle review found that parsing shell words could join adjacent quoted keychain paths. A damaged record could also repeat a field or supply a path Python could not encode. The [state tests](../../Tools/InstallerKit/Tests/test_signing_state.py) exercise those cases. An inaccessible parent once looked like successful cleanup. The wrapper now leaves ambiguous paths, including overlong names, to a filesystem lookup that can report the error.

**What if the caller changes?** Following a symlink and then `..` could select a different checkout. The wrappers now resolve the physical directory. Test review also found that checking a CircleCI step name would miss a broken command. The [workflow test](../../Tools/CI/Tests/test_ci_workflows.py) checks the arguments, output directory, order, unconditional cleanup and allowed uploads. The fake `security` records search-list reads and writes separately. Final review found no outstanding material issue.

### Reviewing the Python tools proposal

December 27, 2026. Reviewed the [four steps](06a.3-python-tools.md#what-can-move-independently) at `bfc02e88d` and their handoffs to the rest of the series. The owner chose SwiftPM, required Swift verification and the shared Tuist reader. Within the delegated backup redesign, require a fresh output path so a failed verification cannot replace an earlier backup.

- **Design.** An independent architecture reviewer separated offline drift detection from pinned notice retrieval and flagged inconsistent overwrite behavior. Two lifecycle reviewers traced claims, backup preservation and the decoder. Disposable trials reproduced a lost claim, a competing write and an unrelated pass.
- **Readability.** An independent reader clarified which tools Linux needs, when to regenerate notices and how forgetting A can expose B to deletion. The reader checked the figure and reread the revised instructions, including the distinction between a preview image and a dry run.
- **Technical review.** A separate reviewer checked the series, all four focus links, the narrow and wide figure and the trial evidence. We applied the same ownership check to deletion, recreation and pruning. We repeated the same-name and conflicting Python package cases, including the decoder’s child process. We added attachment path checks, private diagnostics and interruption at a rename. The reviewer rechecked the changes. The binary fixture’s short revisions now have an explicit rejection case in the plan.

The trials covered selected inputs and failure paths. The [implementation record](06a.3-python-tools.md#execution-record) adds the Mac, simulator and hosted results. Physical installs remained out of scope.

### Reviewing the Python tools delivery

December 27, 2026. Independent architecture, simplicity and correctness reviewers traced [the four steps](06a.3-python-tools.md#execution-record) from `ac267d5e0` through the staged changes published in `1b57e4db3`. Focused reviews covered tests, lifecycle and the last fixes. The [decisions](06a.3-python-tools.md#what-changed-in-review) explain the failures behind the changes.

**What would a fourth audience require?** A shared scheme and matching settings in the Tuist project automatically protect its primary on removal. The installer still needs an explicit choice to expose a new configuration. Help, listing, adding and refreshing icons need no project evaluation. Mac `sips` creates previews. Adding another app to CreditKit requires a config and one registration. Lint already covers its Python files. Only reports that evaluate Swift manifests need SwiftPM.

**What makes cleanup safe?** A decoder pass and confirmation that Xcode stopped are independent. The [host tests](../../Apple/Apps/Where/Tools/Tests/Host/test_upgrade.py) exercise both. The [file operation](../../Tools/file_transaction.py) also separates recovery from a cleanup failure after commit. It assumes stable paths and one writer. Its [directory-link test](../../Tools/Tests/test_file_transaction.py) covers a relative link that resolves after installation. Agent setup still needs its own proof in [06a.4](06a.4-agent-bootstrap.md).

**What stays separate?** The runner discovers the portable suites under each owner. The Mac job still runs the [two host suites](06a.3-python-tools.md#which-checks-must-survive-each-move) independently. The [fourth commit](https://github.com/kyleve/Stuff/commit/1b57e4db31d605bcd2f1507650af30db5e93cb2a) passed the three upper-stack checks. Five validation jobs, publication and retirement skipped as expected. Full CI runs on bottom PRs and main.

### Reviewing checkout setup and agent tools

December 27, 2026. Reviewed [06a.4](06a.4-agent-bootstrap.md), its [06a.5 handoff](06a.5-ruby-scope.md#which-calls-escape-a-file-inventory) and the dependency order at `1bf1555ca`. The [deployed controller](#can-the-workspace-trust-an-installation-marker) was at `b0ed47b82`.

- **Design.** An independent architecture reviewer traced skill installation, partial failure, staging and the different meanings of YAML. We [reproduced the link and staging failures](#what-survives-a-failed-skill-install) and checked both readers. The reviewer revisited ownership when explicit setup replaced the session hook.
- **Readability.** An independent reader needed to know which checkout must change before signing. We added the [controller table](06a.4-agent-bootstrap.md#when-can-a-pr-be-signed), distinguished inspection from generation and showed the misread workflow trigger. The reader rechecked those changes, standalone prerequisites, hook behavior, recovery and the limits of the trials.
- **Technical review.** A separate reviewer traced both steps through the source, focus links and fixtures and checked the figure at 340 and 940 pixels. We added 06a.2 as a direct prerequisite, placed launcher checks before source tool setup, corrected two CI references and covered retained backups. We [reproduced a broken import after a successful sync](#can-the-reader-run-without-writing) and verified targeted repair. The reviewer rechecked the revisions.

The 24 plans have 44 dependencies and no cycle. This closes Q-62 and [Q-71](#q-71) through [Q-75](#q-75). The [Mac and Linux trials](#can-mise-report-a-failed-install) used stand-ins for skill fetching. Full setup, hosted workflow changes and real signing were outside this review.

### Reviewing the checkout delivery

December 27, 2026. Independent architecture, simplicity, correctness, lifecycle, test design and readability reviews covered [the requested starting point](https://github.com/kyleve/Stuff/tree/49994d97a51af36668af7cd09c48fcbad21b74e1), [the launcher commit](https://github.com/kyleve/Stuff/commit/c660aa4f8c3b2cfb0406a49589f6f795316d7340) and the assembled Python changes on [#820](https://github.com/kyleve/Stuff/pull/820). We reviewed affected callers against the [stack parent](https://github.com/kyleve/Stuff/tree/d28bf75878f426a06f33a5b115a351ee664a1f5e). No live credentials, signing or publication of apps.

**What changes for another YAML consumer?** A new reader can use [the prepared interpreter](../../Tools/Python/environment.py) and supply its own document rules. Adding a dependency belongs in [the project](../../Tools/Python/pyproject.toml), its lock and attribution. A damaged parser could report the right version and still fail after migrating copies. Preparation and the command now exercise loading and alias events before any changes. [Tests](../../Tools/Agents/Tests/test_preparation.py) distinguish failed sync, failed repair and successful recovery.

**Can another skill fail safely?** The first implementation linked every discovered directory after installing one skill. A later error could expose an unsafe tree or let an incorrect pin replace tracked files. [Ownership checks](../../Tools/Agents/skills.py) now run first. Installation publishes only the new skill alongside existing links until the remaining inputs pass. Review also found that the Ruby installer used different backup names. The [recovery tests](../../Tools/Agents/Tests/test_recovery.py) now verify that sync leaves both generations untouched.

**What did the reruns catch?** A relative launcher could follow `CDPATH` into another checkout. A misplaced `--git-add` could turn invalid usage into an install. We exercised both commands in [disposable directories](../../Tools/Agents/Tests/test_guidance.py), checked malformed YAML and multiline anchors and clarified which checkout a signing error refers to. Mutations confirmed the tests catch writes during checks, installation into the wrong environment and implicit mise setup during generation. The [platform results](06a.4-agent-bootstrap.md#where-is-ruby-still-needed) separate the remaining Ruby and Swift requirements.

### Reviewing the Ruby scope proposal

December 27, 2026. Reviewed [06a.5](06a.5-ruby-scope.md) against [`327c8dbbc`](https://github.com/kyleve/Stuff/tree/327c8dbbcf9fcae218d3617305a2b00a1d9f1940) and the [deployed preflight](#which-controller-still-needs-ruby). The 24 plans have 44 dependencies and no cycle. [Q-76](#q-76) and [Q-77](#q-77) are closed.

- **Architecture.** An independent reviewer traced the remaining checkout callers. The proposal keeps the Fastfile tied to its own source and moves the helper, its tests and the import check together. [The trials](#can-a-whole-suite-disappear) exposed a missing suite that could still leave the command green.
- **Readability.** A fresh reader found it unclear which signing check survives and when Ruby must be available. We separated normal setup, verification without Ruby and the two real unsigned checks. The reader confirmed the revised examples, including the Swift help skip and workflow status guard.
- **Technical review.** Another reviewer verified the suite inventories, parser rules, source references and figure at 340 and 732 pixels. We added [interrupt and shutdown checks](#can-a-successful-step-leave-a-writer), identified [additional Mr Review guards](#when-will-mr-review-need-to-change) and assigned the web worker’s separate process group to [06b](06b-web-tooling.md#refinement-trigger-and-resume-point). Both the reader and technical reviewer rechecked the changes.

The proposal changes no production commands. We did not exercise modified hosted workflows, live signing or Mr Review builds.

### Reviewing the Ruby scope delivery

December 27, 2026. Reviewed the [four steps](06a.5-ruby-scope.md#execution-record) against [the approved proposal](https://github.com/kyleve/Stuff/tree/b74b065ca224aa947a59c1d56c0d2c1efd3c1902). The [Ruby ownership decision](#where-should-ruby-stop) held when we tried adding both an ordinary test group and a public gem test.

- **Architecture and correctness.** The dedicated runner now puts the public gem on the test load path. The unpacked package check remains isolated. An early `exit 0` could bypass result accounting in either language. Both commands now reject it. We verified that lint recognizes path-qualified and quoted Ruby interpreters and skips an argument named `ruby` on another command.
- **State and lifecycle.** Review found two cleanup races and a misleading cancellation status. [The group owner](06a.5-ruby-scope.md#2-timed-jobs) keeps the handle until shutdown and distinguishes an external interrupt from its own deadline. A separate session remains [its creator’s responsibility](06b-web-tooling.md#4-discover-suites-and-check-their-results).
- **Test design and simplicity.** The old pipeline test could pass with the timer removed. The revised checks caught all 12 mutations, including the bypassed timer, changed budgets, a surviving writer, unconfirmed shutdown and a quoted status function. The Ruby reporter now keeps only case IDs and files until serialization. The model launcher fixture reuses the Python checker’s pins.
- **Readability.** The general runner now reports which cases skipped and why. The required-check table names Fastlane separately. [The prior Linux setup](06a.4-agent-bootstrap.md#execution-record) links to the discovery behavior measured at that revision.

The [verification record](06a.5-ruby-scope.md#4-fastlane-and-general-discovery) distinguishes local runs from hosted jobs. No real signing, release, capture or Mr Review build ran.

### Reviewing the web tooling proposal

December 27, 2026. An independent architecture reviewer traced a new browser project, a second Flyover app and the current process groups at [`8ca8ff3f4`](https://github.com/kyleve/Stuff/tree/8ca8ff3f4fd9f1c53c45850ec985f00fed106491). The [server trials](#can-the-web-worker-stop-the-test-server) exposed a second group outside the worker’s control. The [proposal](06b-web-tooling.md#what-should-the-sites-share) keeps the browser listener with the test runner.

An independent reader was unsure whether a fresh build would also download LFS files. The [target choice](06b-web-tooling.md#which-editor-should-the-browser-suite-test) now separates local builds from explicit reference setup and gives the measured cost. A second pass clarified the caller’s directory and when to remove retained inputs. The reader confirmed the revisions.

A separate technical reviewer found that a usage error changed status, an eager launcher import could evade the lint rule and cleanup could delete inputs while Astro was still running. [Revised trials](#what-does-a-preview-need-to-import) exercised all three. The reviewer rechecked both commands, the failure evidence, [all 364 browser results](#what-stayed-the-same-in-both-browser-runs), the diagram at two widths and the 24-plan dependency graph. No hosted worker ran. [Q-59](#q-59) was the sole open decision at that review.

After the owner’s December 27 answer, we rechecked [the command table](06b-web-tooling.md#which-editor-should-the-browser-suite-test) and [acceptance checks](06b-web-tooling.md#browser-commands-and-the-worker) against [the reviewed proposal](https://github.com/kyleve/Stuff/blob/d11083eaf2681515147e08fb9cdf74302244bf40/Plans/2026-12-23-repository-boundaries/06b-web-tooling.md) and [the recorded trials](#which-editor-did-the-test-open). The checks now distinguish a broken checkout from an unreachable preview. The graph of 24 plans and 45 dependencies remains acyclic. This review reused the trial results. No runtime behavior changed.

### Reviewing the web tooling delivery

December 27, 2026. Independent reviewers traced [the four steps](06b-web-tooling.md#execution-record) from the [approved starting point](https://github.com/kyleve/Stuff/tree/74b264c36f1136f51e6a771837e507e0b531f9f1) through their callers and failure paths.

- **Architecture and simplicity.** A second app can use the viewer with a saved capture and no recorder registration. A fourth workspace used the installed engines with no worker edit. Keep managed previews separate. The foreground helper chooses its own temporary root and each product prepares its own files.
- **Lifetime and correctness.** Review found cancellation during staging, a hangup that could strand Astro and a nested shutdown race. Equal grace periods could kill a preview owner just before it stopped its own child. The worker now gives that owner six seconds to terminate and reap its group, within the [outer wrapper’s allowance](../../Tools/CI/timeout.py). [Regression checks](../../Tools/CI/Tests/test_web_worker.py) interrupt a nested owner and check the actual server process. These are local process lifetimes with directly observable exits. No durable coordination state or existing model changed.
- **Test design.** A project can contain both a pass and a failed or retried case. The verifier checks nested results and tracks passes by project ID. Trials included shared and empty display names. CI also rejects focused tests that would omit the other cases.
- **Readability.** Flyover help distinguishes a capture from an export with its viewer. An editor preview needs a directory URL ending in `/` because a relative navigation would otherwise open its parent. Reference setup handles help before fetching anything.

[Local verification](06b-web-tooling.md#4-discover-suites-and-check-their-results) covers the full web command. The next comparison still needs real hosted timings.

### Reviewing CI priorities and measurement

December 27, 2026. Reviewed [07](07-circleci-macos.md), [07.1](07.1-measure-ci.md) and the five later outlines through [08](08-affected-checks.md) against [#820](https://github.com/kyleve/Stuff/pull/820) at [`831b8b6b6`](https://github.com/kyleve/Stuff/tree/831b8b6b64037c80c418a3ee84cf5ffe9765910c) above [#819](https://github.com/kyleve/Stuff/pull/819). The [owner’s priorities](#q-78) and [conditional mode trial](#q-79) are integrated.

- **Architecture.** An independent reviewer followed a new snapshot suite through stack promotion. The worker count, assignments and verifier have to agree. [07.4](07.4-ci-modes.md#would-fewer-machines-suffice) requires one inventory across any schedules.
- **Readability.** A fresh reader mistook unit completion for the full result. We added the final 22-second wait, explained the upper PR and named both jobs behind `Tool Tests`. The reader checked the revised examples, retry behavior and both chart widths.
- **Technical review.** A separate reviewer found that a restarted check could make two successes appear to overlap. The [clock](07.1-measure-ci.md#2-when-did-the-developer-get-an-answer) now requires simultaneous success. [07a](07a-ci-migration.md#would-the-weekly-report-notice-a-lost-job) distinguishes contributor wait from the weekly CircleCI measure. We separated historical controls, partial charges and current observations, and corrected the [host example](08-affected-checks.md#could-a-flyover-color-change-break-installerkit). The reviewer rechecked the changes and the chart against the recorded times.

The survey observes existing events. No coordination protocol or model changes. Recheck ordering if a proposed trigger or reporting mechanism creates new state. The [historical evidence](#how-much-could-faster-snapshots-save-alone) establishes neither current full-run timing nor delivery of new triggers. [Q-13 and Q-44](#questions-and-resolutions) remain deferred.

### Reviewing the CI survey

December 27, 2026. [07.1](07.1-measure-ci.md#outcome) used the [reviewed design](https://github.com/kyleve/Stuff/blob/92ab5ef566f427cee5bebd6183665348b9fa1de1/Plans/2026-12-23-repository-boundaries/07.1-measure-ci.md). Two independent reviewers checked the delivery.

- **Readability.** The first reader initially attributed both providers to the two upper runs. We identified the checks by PR, worked through the 30-second example and clarified the columns. The reader rechecked both chart widths and the distinction between the frozen survey and promotion. We aligned the summary with that sequence.
- **Technical review.** The second reviewer identified missing controller evidence on main. We documented the three observed Ruby pairs and the seven runs without host probes. The reviewer verified the correction, job map, clocks, credits, retry replays, dependencies and chart against source and saved records.

The survey measured existing behavior. No coordination change or new model. Promotion without a head change, representative timings, retry costs and the GitHub Mac rate remain open. Keep [Q-13 and Q-44](#questions-and-resolutions) deferred.

### Reviewing the test performance decision

December 27, 2026. [07.2](07.2-test-performance.md) compares the first two full #820 runs through [`277d5305d`](https://github.com/kyleve/Stuff/tree/277d5305d8a8daeb543dcfbb32e5c91a7d1d01aa). The owner set the [decision threshold](#q-80) and requested a conclusion without a prototype.

- **Architecture.** An independent reviewer traced the comparison through the snapshot assertion. Recording, reference resolution and panel checks would still need to work. We left them intact.
- **Readability.** An independent reader initially took the second push for a retry. We distinguished the pushes, worked through the 14:28 example and separated the two measurement windows. The reader rechecked those passages and the image counts.
- **Technical review.** A separate reviewer found that our initial analysis missed the [difference report](ci-observations.md#what-did-comparison-time-include). We matched the paths to the tracked files and separated simulator setup from the test phase. The reviewer rechecked both fixes, the six chart estimates at two sizes, suite identities, checkout trees, attempts, queue example, costs and plan dependencies against local records.

These checks establish the comparison and its limits. Two successful runs cannot predict the usual wait or isolate time spent on matching pixels. No coordination change or new model.

### Reviewing the CI layout comparison

December 27, 2026. [07.3](07.3-ci-layouts.md) and the [07 outline](07-circleci-macos.md) use the first three full #820 runs through [`5ee167783`](https://github.com/kyleve/Stuff/tree/5ee167783b4585e56b8ddd625296e968c03e8a54). [Q-81](#q-81), [Q-82](#q-82) and [Q-83](#q-83) set the scope.

- **Design.** An independent architecture review identified the opportunity to split both native jobs, the verifier’s single unit report and the risk of assuming an upper merge has ordinary parents. [The trial](07.3-ci-layouts.md#2-prove-that-the-extra-workers-get-the-right-tests) checks a new bundle, intake and mixed retries.
- **Readability.** An independent reader needed the four Mac groups named and a way to see what would stop a PR with missing models. The reader rechecked [the comparison](07.3-ci-layouts.md#could-one-provider-simplify-the-checks), the difference between timing and consolidation, and the limits of the cost example.
- **Technical review.** A separate reviewer caught the risk of counting queue time twice, a skipped model satisfying a required result, use of a shared simulator locally and a missing parent check on manual dispatch. We corrected [the replay](ci-observations.md#how-much-time-is-left-on-a-snapshot-worker), [failure cases](07.3-ci-layouts.md#3-check-what-can-turn-a-pr-green) and [trial setup](07.3-ci-layouts.md#how-do-we-isolate-each-run). The reviewer checked the revisions, dependency order, run records and chart at 360 and 636 pixels.

At design review, no alternative had run. The [subsequent experiment](ci-layout-results.md) measured manual runs. Q-13 and Q-44 still govern rollout and adoption.

### Reviewing the measured CI layouts

December 27, 2026. [07.3](07.3-ci-layouts.md#execution-record) tested [the same proposed merge](ci-layout-results.md#which-source-actually-ran) six times. Review covered the trial configuration and local comparisons, then the seven documentation and illustration changes against [`e71e77880`](https://github.com/kyleve/Stuff/tree/e71e778806de6617828fe4fdee0849335d051534).

- **Before starting the Mac jobs.** Independent correctness and test reviews led us to distinguish expected failures from passes, preserve host diagnostics, verify the controller checkout before trusting its tools and vary launch order within each PR. We checked [failure cases](ci-layout-results.md#what-could-incorrectly-turn-a-check-green) and [worker order](ci-layout-results.md#what-changes-with-the-measured-worker-times) separately. The trial crash filter still missed two files. The existing directory copy recovered both locally.
- **Architecture.** The independent reviewer replayed all three layouts with a whole snapshot job relabeled. Workers still agreed with each other. Only the [offline comparison with CircleCI’s records](ci-layout-results.md#can-the-split-preserve-coverage) caught the stale identity. We recorded where the check ran and added prior attempts and a missing verifier to [the migration checks](07a-ci-migration.md#what-has-to-fail-on-both-sides).
- **Simplicity.** A separate reviewer checked the times, costs and [overlap estimates](ci-layout-results.md#what-changes-with-the-measured-worker-times). Counting jobs could miss a removed controller command inside a successful job. We now ask for evidence per check, leaving the rollout free to regroup the work.

We checked the chart against both rounds, the plan links and dependency order, and the [budget](ci-layout-results.md#how-did-we-check-cost) against provider records. Hosted failure uploads, stack promotion and actual capacity remain open. [07.4](07.4-ci-modes.md) still needs a decision on how much extra wait is worthwhile.

### Reviewing the CI schedule comparison

December 28, 2026. [07.4](07.4-ci-modes.md) refines the experiment on [#820](https://github.com/kyleve/Stuff/pull/820) from [`eb9466556`](https://github.com/kyleve/Stuff/tree/eb946655616552eed27b004e16631bc0e7b311b3). [Q-84](#q-84) changed which schedules merit comparison. [Q-85](#q-85) was open at this review.

- **Architecture.** Holding the builder and other jobs fixed isolates the effect of the worker split. Two maintained partitions could drift when a suite is added. Only a promising comparison warrants testing [one source of assignments](07.4-ci-modes.md#can-both-schedules-follow-one-inventory).
- **Readability.** An independent reader checked each numbered page and the [chart](illustrations/ci-schedule-cost.svg) at 360 and 636 pixels. We separated paid setup from queue time, named the direct move as Fast and made the example’s total wait explicit. The reader rechecked those changes.
- **Technical review.** An independent reviewer checked all 36 jobs from [the four earlier workflows](ci-schedule-inputs.md#what-does-a-replay-need). The rounded inputs reproduced each finish within 0.3 seconds and each Mac total within 0.1 minute. We fixed the waiting PR comparison, specified the retry, preserved each round’s total case time when dividing work and required evidence of the selected schedule after promotion.

We checked the chart values, local links and phase order. The smaller allocations are estimates. No new schedule ran. Actual trigger delivery, capacity and retry behavior still need [migration evidence](07a-ci-migration.md#what-has-to-fail-on-both-sides).

### Reviewing the Eco decision

December 28, 2026. [Q-85](#q-85) settled the limits left open in [the first draft](https://github.com/kyleve/Stuff/tree/4b9ae4381b9443acfa2dd70faa62a63a10b03830).

- **Architecture.** Independent review found the draft required coverage evidence only if two schedules survived. [Verify a single replacement](07.4-ci-modes.md#can-both-schedules-follow-one-inventory) even if routing fails.
- **Readability.** A separate reader initially took the eight-Mac trial for Fast. We named the five-Mac baseline up front and added [two examples](07.4-ci-modes.md#what-decision-would-this-settle). The reader rechecked the distinction, the cost allowance and the [chart](illustrations/ci-schedule-cost.svg) at 360 and 636 pixels.
- **Technical review.** The technical reviewer found that alternating names could put the slowest suites on the same Mac. We switched the single replacement to the existing timing-based balancer. [Acceptance](07.4-ci-modes.md#acceptance-and-verification) now distinguishes a proven tie from an uncertain estimate. The reviewer rechecked both fixes, supporting inputs, links and dependency order.

The chart compares estimates with earlier measurements. No new schedule was timed. [07](07-circleci-macos.md#refinement-trigger-and-resume-point) still owns the recommendation and owner decision.

### Reviewing the schedule results

December 28, 2026. Independent reviewers checked the [07.4 results](ci-schedule-results.md) against [the approved experiment](https://github.com/kyleve/Stuff/blob/2a629a5fb5e9ce720e5b4ff1556e07f2cb37e885/Plans/2026-12-23-repository-boundaries/07.4-ci-modes.md) on [#820](https://github.com/kyleve/Stuff/pull/820).

- **Architecture.** Even a small saving could qualify if it worked for everyone. We preserved both ways [new timings could change the recommendation](ci-schedule-results.md#what-would-we-actually-save). One schedule keeps one assignment, one intake and the same retry rules.
- **Simplicity.** Subtracting the endpoints of two bill ranges can compare different arrivals. We added [paired savings](ci-schedule-results.md#what-if-agents-opt-in) and checked the [queue illustration](illustrations/ci-build-queue.svg) at 360 and 690 pixels.
- **Correctness.** An independent calculation matched finishes, costs, Mac minutes and peaks across 40,320 group replays. Review separated 134 small differences from exact ties. The [nine-second delay and 99-second improvement](ci-schedule-results.md#what-if-agents-opt-in) both exceed the allowance. We checked the [retry records](ci-schedule-results.md#would-the-report-catch-a-missing-failure) against the expected attempts.

The comparison changes no coordination or runtime state. No new protocol model was needed. [Q-44](#questions-and-resolutions) still needs the owner’s choice. [07a](07a-ci-migration.md) owns hosted delivery and reporting.

### Reviewing the full validation layout

December 28, 2026. Independent reviewers checked the [07 decision](07-circleci-macos.md), diagram and handoff to [07a](07a-ci-migration.md) and [08](08-affected-checks.md) on [#820](https://github.com/kyleve/Stuff/pull/820) against [`f1c317d9c`](https://github.com/kyleve/Stuff/tree/f1c317d9cd5b56613973bcb55a65fa21d51f9ac1).

- **Architecture.** Following an upper PR through promotion exposed two ways to misread success. A skipped job can look green, and a manual pass can share the promoted head. The [rehearsal](07a-ci-migration.md#what-happens-when-a-pr-moves-down-the-stack) must distinguish both from a fresh result on the proposed merge.
- **Readability.** An independent reader asked when lint alone is enough and what a second provider would change. We added the two-PR example and explained why Actions needs its own jobs to combine their results. The reader rechecked both, the empty worker, the retry estimate and the reporting example.
- **Technical review.** An independent reviewer checked the six requirements, both diagram sizes, source and trial records. We made the merge an observation of the owner’s normal work, separated the cost of a consolidated restart and [replayed reporting after the old name disappeared](#what-did-the-workflow-rename-hide). The reviewer rechecked the fixes.

[The decision checks](07-circleci-macos.md#execution-record) cover current workflows. No protocol changed. Reassess ordering in 07a if a new component coordinates results across runs. Trigger delivery, independent proof of coverage, hosted diagnostics and combined timing remain open.

### Reviewing the migration

December 28, 2026. We reviewed [07a](07a-ci-migration.md), its diagram, [07’s decision](07-circleci-macos.md#why-does-promotion-need-a-rehearsal) and the [08 baseline](08-affected-checks.md#would-a-smaller-run-help) against [`3c669aa6e`](https://github.com/kyleve/Stuff/tree/3c669aa6e36f995750c95f9501d08a747bca9f22). [Q-86](#q-86) and [Q-87](#q-87) reflect the owner’s decisions.

- **Architecture.** An independent reviewer traced a failed prerequisite. A final job alone might never start. Use a PR-only workflow result. Have the [workflow tests and Linux verifier](07a-ci-migration.md#make-an-incomplete-run-fail) catch each other’s omission. If a change replaces the whole workflow, reviewers must compare it with the agreed job list.
- **Readability.** An independent reader initially took Fast for a reduced suite and expected a promotion before switching. The reader rechecked [the switch table](07a-ci-migration.md#when-could-820-merge), the manual run, the stale result example and the updated [parent diagram](illustrations/ci-stack-parents.svg) at 364 and 728 pixels. We matched the baseline rule in the checklist and the plan.
- **Technical review.** A separate reviewer verified [all 30 parent positions](#what-actually-starts-a-promoted-pr), six required results and the [provider records](#what-can-a-pr-job-verify-without-a-token). The recheck covered a stale pass at the head, the old manual route, [unknown event intent](#can-the-weekly-report-reconstruct-a-prs-position), a missing verifier, and which evidence waits for the next stack.

The current CI and reporting groups passed 78 tests and the CircleCI helpers passed 21. We repeated the [stale report comparison](#what-can-a-pr-job-verify-without-a-token), checked the shard plan, guidance and cross-references, and verified 28 phases with 54 acyclic dependencies. No new component coordinates concurrent runs. The [ordered examples](07a-ci-migration.md#what-if-promotion-changes-no-code) cover the proposed checks. Hosted access, final timing, check identity and live promotion remain unproved.

### Reviewing the CircleCI implementation

December 28. Reviewed [07a’s result](07a-ci-migration.md#outcome) against the [starting revision](https://github.com/kyleve/Stuff/tree/bf4089dbf289829bc2cc33369c0bf60bfdeacd80). The [execution record](07a-ci-migration.md#execution-record) links the isolated failures, comparison and checks.

- **Correctness.** Even a successful job can omit work. [Tool tests](../../Tools/CI/Tests/test_ci_workflows.py) check the actual configuration and [the verifier](../../.circleci/verify_coverage.py) checks the running workflow and its reports. A temporary Git repository exercises unsigned generation with stand-ins for external tools. An early successful exit used to fool a command search.
- **Architecture.** Adding a Mac source check changes [one list](../../Tools/CI/mac_lint.py). Workspaces and snapshot suites still use their own inventories. Review found that independent jobs could be serialized, or a warm cache could hide a dropped install. [The final checks](07a-ci-migration.md#checking-the-final-layout) exercise both.
- **Simplicity.** One assignment serves three events. Reuse checkout and the native workspace. Each workflow verifies its own attempt. No service coordinates promotions or retries and no protocol model changed. Keep the [promotion check](07a-ci-migration.md#what-if-promotion-changes-no-code) with the person merging.

### Reviewing the post-merge cleanup

December 28, 2026. Against `29e3a1a29`, the independent reviewer confirmed both checks still use the same source and found two stale descriptions. Updated the Mac lint name and the status of the single required result. The workflow test rejected ten changes to controller choice, source, missing work and failure handling. The final verifier accepted the 890-case tool report and rejected a copy with the controller test renamed. Kept its original ID.

### Reviewing the savings estimate

December 28, 2026. Reviewed [08.1](08.1-estimate-savings.md) and the [08 outline](08-affected-checks.md) against [the source after #860](https://github.com/kyleve/Stuff/tree/f35431217f57b6ec4519486c2644e25d4ead6818).

- **Architecture.** An independent reviewer traced the two schemes, compiled suite check and empty worker result. The estimate separates shorter test execution from a different workflow that could avoid the whole native build.
- **Readability.** An independent reader initially paired each edit with one PR. The [comparison table](08.1-estimate-savings.md#which-changes-are-we-comparing) now pairs both installer edits with every schedule. The [diagram](08.1-estimate-savings.md#why-could-one-web-page-still-need-six-macs) distinguishes one snapshot job from its four Macs. The reader rechecked both widths and the revised examples.
- **Technical review.** A separate reviewer found that treating uncertain timings independently could credit both alternatives for the same omitted tests. [The method](08.1-estimate-savings.md#2-change-one-assumption-at-a-time) now holds common savings fixed and preserves known WebKit time. The [#860 comparison](08.1-estimate-savings.md#what-if-860-needed-no-ios-build) accounts for Swift layout lint and Tuist’s dependency check on the builder. Both fixes passed recheck.

Verified the three PR heads and linked workflows, the diagram at 360 and 552 pixels, the review links and 58 links in the dependency fields across 29 plans. The estimate reads existing records and changes no coordination behavior. No model, replay, predictor or new timing measurement was needed for this review.

### Reviewing the savings results

December 28, 2026. Reviewed [08.1’s delivery](08.1-estimate-savings.md#execution-record) and [08’s stopping point](08-affected-checks.md#refinement-trigger-and-resume-point) against [the proposal](https://github.com/kyleve/Stuff/blob/31c7ca6e091be140a1f7545eac295eb26cbc18ff/Plans/2026-12-23-repository-boundaries/08.1-estimate-savings.md). At 22:00 UTC, [#862](https://github.com/kyleve/Stuff/pull/862) had no comments, reviews or review threads at `31c7ca6e0`.

- **Readability.** An independent reader initially attributed the four-bundle times to two bundles. The [table](08.1-estimate-savings.md#which-changes-are-we-comparing) and [#857 example](08.1-estimate-savings.md#how-much-does-distinguishing-the-two-installer-edits-matter) now separate the two fixed requests from choosing per edit. The reader rechecked the comparisons and the distinction between observed and illustrative times.
- **Technical review.** A separate reviewer reproduced all six comparisons and the [documentation limit](08.1-estimate-savings.md#what-if-860-needed-no-ios-build). Giving every worker the same time hid how much longer the feed tests could take than WebKit. The reviewer rechecked the [unequal timings](08.1-estimate-savings.md#how-wide-is-the-uncertainty), job charges, filter expansion and which option requires a new way to report zero units.

Checked both figures at 360 and 552 pixels, the worksheet against the tables, the links and all 89 question IDs. The 29 plans have 57 dependencies. [02](02-boundary-trials.md) links 01 only to explain their shared baseline. No filtered command ran. [Q-14](#questions-and-resolutions) stays open.

### Reviewing what can invalidate a check

December 28, 2026. Rechecked the [08 clarification](08-affected-checks.md#what-can-invalidate-a-check) against [#862 at `4527decdb`](https://github.com/kyleve/Stuff/tree/4527decdb93b060851a1e4350ce640978d59caab). No review feedback was pending at 22:39 UTC. The [documentation example](08-affected-checks.md#could-a-documentation-only-pr-avoid-starting-a-mac) separates today’s Mac job from the proposed Linux check and the five Macs left in the estimate. Reproduced the missing link in memory and the rejected README symlink in a temporary model. No CI or trial scope changed.

### Reviewing InstallerKit and repository ownership

December 28, 2026. Reviewed [08.2](08.2-installer-configuration.md), [08.3](08.3-repository-structure.md) and the [08 handoffs](08-affected-checks.md#which-handoffs-add-test-dependencies) against [#862 at `2238276dc`](https://github.com/kyleve/Stuff/tree/2238276dc491f62c0b600954c530a86c6b9ba704). No GitHub comments, reviews or threads were pending on December 29 at 00:58 UTC.

- **Readability.** An independent reader initially attributed the missing icon to absent source. The revised example explains which apps a catalog includes. The reader rechecked that explanation, the signing example and the separate decisions about timing and predictions.
- **Technical review.** A separate reviewer reproduced the [icon comparison](#which-icons-do-the-installer-examples-check) and checked the Swift fixture bytes. We clarified which retirement operation covers removed registrations and separated the feed comparison from visual inputs in the proposed checks. The reviewer rechecked those changes and the native and web test callers.

Checked the changed links, 92 question IDs and 64 dependencies across 31 plans. [Q-92](#q-92) remained open at the outline review. No configuration moved and no new screenshots, signing, deployment or timing trials were requested.

### Reviewing the InstallerKit configuration plan

December 28, 2026. Reviewed [08.2](08.2-installer-configuration.md) and its handoffs in [#862 at `fff57e09c`](https://github.com/kyleve/Stuff/tree/fff57e09c7e5bf3fc18ba759308b61a5cdcd7ac3) with the proposed plan changes. No GitHub comments, reviews or threads were pending on December 29 at 01:38 UTC.

- **Discovery.** Independent architecture and test reviewers traced a fourth app and the [#725](https://github.com/kyleve/Stuff/pull/725) branding change. Their findings informed the separate source check, the real registration test and the independent Swift example.
- **Readability.** An independent reader initially thought the site had rendered an app with a missing image. The revised opening says which examples included each app. The reader rechecked that explanation, the PR-only registration case and the distinct fictional apps.
- **Technical review.** A separate reviewer identified the [truncated image and JSON type cases](#can-the-installer-examples-stand-alone). We reproduced both and revised the checks. The reviewer rechecked those changes, safe product names, both unsigned controllers, retirement and the feed test without example artwork.

[Q-92](#q-92) is resolved. All five prerequisites are complete. Checked the changed links, 92 question IDs and 65 dependencies across 31 plans. No new ordering or retry guarantee needs a protocol model. The trials leave the actual migration, setup workflow and pixel review for implementation.

### Reviewing the InstallerKit configuration delivery

December 28, 2026. Reviewed the implementation on [#862](https://github.com/kyleve/Stuff/pull/862) against `f35431217` on main and [the agreed plan](https://github.com/kyleve/Stuff/blob/e0fe5aaea80dcd29abe43ebc69e3c9b0bc078dbe/Plans/2026-12-23-repository-boundaries/08.2-installer-configuration.md). The original [#725](https://github.com/kyleve/Stuff/pull/725) change now fits in Mr Review’s own directory. [The control edits](08.2-installer-configuration.md#what-reached-each-consumer) confirmed which dependencies disappeared.

- **Architecture and simplicity.** A settings-only checkout can already contain `App/` if an icon lives there. [Source markers](08.2-installer-configuration.md#decisions-and-revisions) must be separate. Distribution passes the apps it already read to its source checks. Planning for all three enabled apps read seven files instead of reopening records for 19 reads.
- **State and correctness.** A repeated JSON key could hide a scheme change. The setup test failed before the shared decoder rejected duplicate fields. The IPA reader keeps its own copy of requirements so changes to the original settings cannot alter an inspection. A single wrongly capitalized product passed on a Mac and would fail on Linux. The reader and regression test now require exact spelling.
- **Tests and onboarding.** Removing a guard confirmed that a settings-only app could escape the explicit request check. Another test mistook a failed lookup for rejection of an unsafe path. The tests now distinguish both failures. Moving Where’s icons also exposed an assumption about its layout. A synthetic icon now exercises that rule. The [guide](../../Tools/InstallerKit/README.md#add-an-app) shows both path roots.

No required checks or publication policy changed. [08.2’s execution record](08.2-installer-configuration.md#execution-record) covers the verification and limits.

### Reviewing the repository layout proposal

December 29, 2026. Reviewed [08.3](08.3-repository-structure.md) and the [test data rule](../../.agents/references/test-design.md#which-data-should-a-test-use) against [main at `f5545ec19`](https://github.com/kyleve/Stuff/tree/f5545ec194d3e5319a4100b1d932af51171929c2). [#862](https://github.com/kyleve/Stuff/pull/862) and [#876](https://github.com/kyleve/Stuff/pull/876) had no conversation comments, reviews or inline threads.

- **Architecture.** An independent reviewer traced the next Flyover app, Mr Review’s absent runner and RegionKit’s backup reader. The plan compares files that happen to be shared with inputs that protect a real contract.
- **Readability.** An independent reader separated giving WebKit its own examples from proving the result with a fourth app. We named the web worker, showed what each caller would request in the Mr Review trial and clarified that both temporary trees get the same move. The reader rechecked the examples. We checked the diagram at 360 and 536 pixels.
- **Technical review.** A separate reviewer traced the commands and evidence. Apps can omit icons. A declared path must lead to a valid image. The Flyover script can hide two different errors behind the same failure. We narrowed the guide’s example and specified the [diagnostics to preserve](https://github.com/kyleve/Stuff/blob/ae7a9bdbf286dd3938389486619b97447673c60d/Plans/2026-12-23-repository-boundaries/08.3-repository-structure.md#3-test-at-most-two-uncertainties). The revised cases distinguish a request from a completed test and catalog membership from packaged files.

Checked local links, the command syntax and referenced test names, 95 question IDs and 65 dependencies across 31 plans. [Q-93](#q-93), [Q-94](#q-94) and [Q-95](#q-95) are resolved. No coordination behavior changes. Neither trial ran. The [timing and prediction decisions](#q-89) stay with the owner.

### Reviewing the repository layout results

December 29, 2026. Reviewed [08.3](08.3-repository-structure.md) at [`ae7a9bdbf`](https://github.com/kyleve/Stuff/tree/ae7a9bdbf286dd3938389486619b97447673c60d) against [main](https://github.com/kyleve/Stuff/tree/f5545ec194d3e5319a4100b1d932af51171929c2). [#878](https://github.com/kyleve/Stuff/pull/878) had no conversation comments, reviews or inline feedback. The two trials used a detached checkout with fake capture and host tools. Both [restored baselines](08.3-repository-structure.md#what-did-the-two-local-trials-show) passed. The checkout was clean before removal.

- **Architecture and simplicity.** The early review found a live registration read in a copied Flyover checkout and another at Python import time. Separate final reviewers identified the required [host guard](../../Tools/CI/validation.py#L24-L35) and a valid but wrong [smoke method](../../Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift#L41-L51). Checking that a method exists would miss that mistake. We kept one independent product expectation in the proposal and narrowed the InstallerKit change to direct calls.
- **Readability.** An independent reader asked what the file test must protect and which bundles each timing request includes. We explained the overwrite risk, named both sets and separated Flyover’s local default from its test inputs. The reader rechecked the changes.
- **Technical review.** A separate reviewer checked all eight paths and both sets of logs. We distinguished generation of offline pages from WebKit capture and verified when the site checks artwork paths and when it reads images. We corrected the owners of eligibility and package classification. The reviewer rechecked the revised account.

Verified the illustration at 360 and 536 pixels, the guidance check, diff whitespace, local links and line ranges, 96 question IDs and 65 acyclic dependencies across 31 plans. The [two-versus-four comparison](08.3-repository-structure.md#does-this-change-the-two-versus-four-comparison) still needs a separate timing decision. No selector, live capture, real host test or release ran in this review.

### Reviewing the four cleanup steps

December 29, 2026. Reviewed [08.4](08.4-test-inputs-and-commands.md) and the [08 outline](08-affected-checks.md) against [`6e303e469`](https://github.com/kyleve/Stuff/tree/6e303e469dd0a1e0bb71e5a9e293c94b6cd6b2ee). At 11:55 UTC [#878](https://github.com/kyleve/Stuff/pull/878) had no conversation comments, reviews or threads.

- **Architecture.** An independent reviewer traced enrolling another app, changing a recorder, moving the optional API and switching the default. The publisher also read real settings in setup. Include those cases. Keep the real viewer available while the file tests use their own project.
- **Readability.** A fresh reader asked which host runs qualify, how a valid smoke method could be wrong and which edits reach the Swift reader. We clarified both summaries and the [Where example](08.4-test-inputs-and-commands.md#2-test-the-destination-with-a-sample-recorder). The reader rechecked the changes.
- **Technical review.** A separate reviewer checked the series, source and safeguards. We specified the artifact and opt-out cases, exact failure status, the required CI guard and the different starting directories for npm and the root command. These are synchronous choices over existing inputs. The changes leave publication, competing writes and process lifetimes alone. Focused failure cases suffice without another protocol model.

The [reproduced discovery failure](#can-bad-settings-prevent-discovery), runner checks and workspace commands supply the evidence needed to start. Verified links, 96 question IDs and 67 dependencies across 32 plans. The owner requested execution in the same PR.

### Reviewing the wider test audit

December 29, 2026. The [follow-up](08.3-repository-structure.md#follow-up--what-do-the-tests-read-before-they-need-it) and [08.4](08.4-test-inputs-and-commands.md) use [`6e303e469`](https://github.com/kyleve/Stuff/tree/6e303e469dd0a1e0bb71e5a9e293c94b6cd6b2ee).

* An independent architecture reviewer traced a Where rename, an invalid web URL and a missing workflow. Those examples clarify which integration checks to retain.
* A fresh reader needed the scope decision and the difference between an empty report and a missing one. The [opening](08.4-test-inputs-and-commands.md#summary) and [comparison](08.4-test-inputs-and-commands.md#what-else-did-the-deeper-audit-find) now make both clear. On recheck we clarified that only the registration changed in the Swift trial.
* A separate technical reviewer confirmed the counts and limits from the five logs. Hiding files alone can let a directory copy pass. The revised proposals observe copies while inputs are present and disable snapshot recording explicitly. Checked source order again. A missing app source stops the request before the signing descriptor is read. This review covers the design. [Q-97](#q-97) gates only the extra groups.

### Reviewing the four cleanups

December 29, 2026. Independent architecture, simplicity, correctness and test design reviews covered the [change against main](https://github.com/kyleve/Stuff/compare/3f6b66b9d0f02eb9c977ab1816d36b53200d2d59...0114690c0ceefe24b67a202255fbbd0948741670) and its callers. Correctness, test design and process lifetime checks followed the fixes.

- **One decision per command.** A package move now needs one edit in [the Apple tool](../../Tools/Apple/mr_review.py). Export, dev and preview use the same [local default](../../Tools/Flyover/flyover_preview.py). The real default must be registered. The sample checks both an explicit app and a changed default so a command cannot quietly target a different app’s directory.
- **A successful exit can leave a writer behind.** The first CI implementation replaced itself with the child to preserve status. A fake writer changed a file after that step had returned. The [correction](https://github.com/kyleve/Stuff/commit/e75d73a99be10b8d0113b4e7e0e03fc45fe854f4) uses the same supervised process group as the local command. Both paths stopped the writer even on cancellation. The [workflow test](https://github.com/kyleve/Stuff/commit/3aefdb15d7af2c534ee06d922998d1075b9d73e6) holds the writer’s input open until it checks for exit. Restoring direct execution failed that check. A separate mutation that skipped a missing runner also failed.
- **Real checks stay narrow.** The [before and after counts](08.4-test-inputs-and-commands.md#outcome) show which fixtures stopped reading product files. A new app still has to supply valid artwork and a registered recorder still needs a real snapshot bundle. The [remaining setup candidates](08.4-test-inputs-and-commands.md#what-else-did-the-deeper-audit-find) prompted a [separate review](#reviewing-the-fixture-results).

The [editor in #873](https://github.com/kyleve/Stuff/tree/469c657f065e9c8cb9c2ce2dc6b5ff7fd4d4088c/Web/SubwayMosaic/src) changed while we reviewed the branch. All three Station Type builder cases passed against that source in the disposable checkout. No selector or job changes follow from those results.

### Reviewing the additional fixture changes

December 29, 2026. Reviewed [08.4a](08.4a-test-fixtures.md) against [`39021991d`](https://github.com/kyleve/Stuff/tree/39021991d144992580b085ac0a08480a1b733f63) after [Q-97](#q-97).

* The architecture review raised the risk of missing a numbered worker or using this checkout’s optional host in a shutdown test. The plan checks live assignments including intake and fixes the host input in the shutdown case.
* A fresh reader asked which settings authorize signing and which RegionKit inputs the sample keeps. The plan separates the local and trusted settings, describes both source locks and counts each test once per file and stage.
* The technical review retained a complete report handoff against the actual checkout and a comparison with the seven required test IDs. The plan names the distribution worker separately from its caller.

### Reviewing the fixture results

December 29, 2026. Independent architecture, correctness, simplicity and test design reviews covered [the PR against main](https://github.com/kyleve/Stuff/compare/c17de83e0609f8071200abe6fc01287c958ffa88...c13d44df9b1d57b2b2c360a0cdd64ed64c99ba87) and its callers. Correctness and simplicity reviewers rechecked [the final site fixture](https://github.com/kyleve/Stuff/commit/cf20f828ac397b493d536810a651ce537513dcdc).

* **Could a real registration change a sample?** Enrolling two valid apps broke five tests. Using an empty list missed a different defect when the catalog contained history for a removed app. The [revised tests](08.4a-test-fixtures.md#execution-record) keep one sample registration. The public builder still checks real registration and artwork.
* **Could the wrong behavior still pass?** A malformed signing file, a misplaced suite in a correctly labeled report and a missing Flyover dev launch each escaped a different assertion. Repeating those failures now catches all three.
* **Which inputs remain necessary?** The [comparison](08.4a-test-fixtures.md#outcome) distinguishes the one live inventory check from report examples. Four RegionKit cases can run before preparing any release data. File reads alone cannot authorize a skip.

### Reviewing the native selection plan

December 29. Reviewed [08.5](08.5-native-selection.md) and its place before [08](08-affected-checks.md) against [main](https://github.com/kyleve/Stuff/tree/4a08e43a0097b503e714d6c144a36d0dfe44ee6f), [Mr Review](https://github.com/kyleve/Stuff/tree/42382a2b73407af6cf36910c3fd67a1faec89f1b) and [the earlier comparison](#what-did-the-first-mr-review-comparison-measure). At 16:58 UTC [#878](https://github.com/kyleve/Stuff/pull/878) at `ed5315d95` had no comments, reviews or inline threads.

* Independent architecture and performance reviewers separated app builds from test requests and build scope from scheduling. A fresh readability reviewer found that the local reference and A sounded identical. The reviewer rechecked the [four rows](08.5-native-selection.md#4-compare-the-same-tests-three-ways), [drawing](08.5-native-selection.md#why-can-where-stay-out-of-a-mr-review-build) and revised controls.
* Independent technical and test reviewers found that a merge-only prediction could pass and a green test report could hide missing argument runs or images. They rechecked [the controls](08.5-native-selection.md#3-try-to-break-the-prediction), [worker setup](08.5-native-selection.md#can-a-clean-worker-reproduce-the-run) and [comparison evidence](08.5-native-selection.md#how-will-we-detect-missing-work). Performance review confirmed the [budget calculation](08.5-native-selection.md#5-price-only-locally-verified-work).
* Checked the plan links, dependency order, command options and figure at narrow and wide sizes. Source review leaves the actual builds, coverage and costs open under [Q-100](#q-100).

### Reviewing the native results

December 29. Compared the [frozen inputs](08.5-native-selection.md#1-which-edit-did-we-test) with the [reviewed revision](https://github.com/kyleve/Stuff/blob/41674bc41938203c88346731e500f775e3dc1dd8/Plans/2026-12-23-repository-boundaries/08.5-native-selection.md). [#883](https://github.com/kyleve/Stuff/pull/883) merged during the trial. We replayed the five report commits on `62bb8cd7d` after [#884](https://github.com/kyleve/Stuff/pull/884) changed only Station Type. The plan files were identical after replay.

* **Architecture.** A test host could appear among both prerequisites and omissions. We separated hosts from affected apps and replayed the [new-reader control](08.5-native-selection.md#3-which-mistakes-did-the-controls-expose). The reviewer checked the live revision and SwiftPM guards and found that [local Mr Review requests](08.5-native-selection.md#outcome) still require the two named schemes. Keep them until the local runner changes.
* **Coverage.** The runner summarized five expected failures as passes. The test reviewer checked the XML breakdown, child results, assignments, references and hosted job identities against the [local comparison](08.5-native-selection.md#local-comparison). Every accepted layout matched. We retained the unexplained [failed attempt](08.5-native-selection.md#which-run-did-we-exclude) in the bill only.
* **Performance.** Independent review of the job records confirmed the four charges, queue calculation, figure and [whole-PR illustration](08.5-native-selection.md#what-might-a-whole-pr-cost). We distinguished GitHub completion from workflow stop and clarified rounding on the chart.
* **Delivery.** Reviewed `62bb8cd7d..e520df0ea` and the corrections. Checked the figure at 352 and 1,224 pixels, the prediction excerpt, local links, 100 questions and 70 dependency links across 34 plans. `./sync-agents --check` and `git diff --check` passed. Only the plans and figure changed. No production coordination changed.

### Reviewing the scheduling decision

December 29. Reviewed the [08 outline](08-affected-checks.md#how-many-macs-should-run-the-same-request) against [the experiment in #885](https://github.com/kyleve/Stuff/blob/e7bb7494d9e6600cbbe28b661d798e7bda12a2a2/Plans/2026-12-23-repository-boundaries/08.5-native-selection.md#5-what-did-each-schedule-cost).

* The independent reader flagged a prediction that sounded like live policy. We clarified that full validation continues and made the effect of queues explicit. The reader rechecked both points.
* The independent technical reviewer checked the timing and cost differences and the two verifier checks. We distinguished the measured machine classes from the proposed tiers and specified which jobs owe results. Rechecked links, tables and dependencies. [Three Macs and the cutoffs](#q-102) remain unmeasured.

### Reviewing iOS adoption

December 29. Reviewed [08.6](08.6-ios-selection.md), the [later outline](08-affected-checks.md) and the [08.5 handoff](08.5-native-selection.md#resume-point) against [main at `62bb8cd7d`](https://github.com/kyleve/Stuff/tree/62bb8cd7d81766d050dc84fb7a7d4e86ac2f1062) and [#885 at `e4c41c98e`](https://github.com/kyleve/Stuff/tree/e4c41c98e095772285b755b6ca3bb86f71600d9a).

- **Readability.** A fresh reader distinguished CreditKit’s filtered execution from independent compilation after revision. We compared equal-size requests, showed whole-PR Mac counts and clarified that both InstallerKit edits get both requests. The second read confirmed the distinction. Inspected the workflow diagram at 375 and 860 pixels.
- **Architecture and correctness.** Independent early and technical reviews found that a product can lack tests and a partial run can pass the existing verifier. Reproduced a passing one-method report. [The grouped build](#q-108), complete suite checks, two-tree discovery and [fixture isolation](#can-the-webkit-producer-run-without-apple-inputs) now cover the missing cases. Rechecked the collision, changed expectation, shared-state write and optional reader against the revised rules.
- **Workflow and recovery.** Independent lifecycle review caught a scheduler that could rewrite both the assignment and its digest. [Keep the original request](08.6-ios-selection.md#4-keep-one-required-workflow) on the setup job, pass its contents to workers, and verify it independently. Rechecked first rollout without a planner on main, Flyover guards, failed setup, stale attempts and rollback. No current protocol model covers CI. One continuation and immutable evidence per attempt let us test cancellation and missing records directly.
- **Performance.** Independent review reproduced [the three samples](#what-can-we-measure-before-choosing-workers) and found valid zero-duration bundles. The new comparison includes the static full schedule, planner overhead, replay costs and direct verification of recent charges. Keep the weekly audit for closed weeks.

Checked links, the 35-plan dependency order, both prerequisites, 27 requirements and 108 question IDs. [Q-102–108](#q-102) are integrated. The actual choice of layouts, hosted handoff, adoption costs and production results remain implementation checks. This review changed no CI behavior.

### Reviewing iOS selection results

December 30. Reviewed [the implementation](08.6-ios-selection.md#execution-record) from the plan and preceding commits through the final rollout changes against [the merge base](https://github.com/kyleve/Stuff/tree/62bb8cd7d81766d050dc84fb7a7d4e86ac2f1062). Rechecked the proposed merge on [main at `eba71a345`](https://github.com/kyleve/Stuff/commit/eba71a34555724d3c0c774f0297e8b5cf8146b1e).

- **Architecture and simplicity.** [Reviewing an adjacent app](08.6-ios-selection.md#did-the-final-changes-keep-the-same-boundaries) caught the Mac-only targets. Removing a duplicate size read also kept a measurement failure out of the build path.
- **Correctness and lifecycle.** [Reader and product checks](08.6-ios-selection.md#5-test-the-same-edit-with-and-without-selection) now catch evaluated external dependencies, indirect source reads and misplaced extensions. Rechecked wrong merge IDs with identical parents, damaged schedules, a target without a planner and the full override. [The live PR](08.6-ios-selection.md#what-did-the-first-live-pr-reveal) also exposed a stale PR base field. The checkout regression now advances main while leaving that field unchanged.
- **Test design.** Three checks could pass even after weakening important guarantees. [The amended examples](08.6-ios-selection.md#did-the-final-changes-keep-the-same-boundaries) now distinguish a stale success from the latest failure, a genuine empty decision from always running everything and a missing case from a missing suite.
- **Performance.** Independent review reconciled job timestamps, [actual charges](08.6-ios-selection.md#what-did-each-placement-cost) and worker choices. The full run missed 15 minutes. Only the initial queue is known when placing work. Check forecast error on fresh PRs after [adoption](#post-merge-cleanup-and-verification).

### Reviewing selection on main

December 30, 2026. Reviewed [08.7](08.7-main-validation.md) and [the remaining outline](08-affected-checks.md) against [#885 at `822edf816`](https://github.com/kyleve/Stuff/tree/822edf8160b757f3a4ddda0afcc27e7919ef9e86). No comments, reviews or threads were pending.

- **Readability.** An independent reader found the old prerequisite implicit. Made it explicit and followed the same commit through two daily checks. The reader confirmed the example and corrections to the prior instructions.
- **Technical review.** A separate reviewer checked the source and public pipeline records. Move timing reads to the pinned base in step 1 so image requests still work. [The event fields](#how-do-we-know-what-landed-and-what-ran) differ between scheduled and ordinary pushes. Require the current trigger to rule out a force push even if GitHub still reports an older update to that SHA. Rechecked both decisions, scope and test plan. No CI model is affected. This review establishes readiness only.
- **Implementation review.** A replaced setup file could claim a daily skip with a plausible workflow ID. A regression test reproduced that. [Submission](../../.circleci/setup.py) now validates the original full request and checks for prior coverage directly. A different test caught an unlabeled workflow that crossed the weekly reporting boundary. The [collector](../../Tools/Reports/ci_cost_circleci.py) checks its earlier pipeline without counting that PR again.
- **Scope and cost.** Independent reviewers checked the replay, push ranges, test inputs and timing history. Both main routes start with only the evidence reader’s `Tools` tree. Selection materializes the two full trees only after preflight. Distinct workflow names keep earlier full runs out of selected spend. The new guards reject a wrong workflow, a missing branch input and a replacement for either audience build.

### Reviewing the plan illustration fallback

December 31, 2026. Checked the [08 example](08-affected-checks.md#why-did-a-plan-illustration-trigger-full-ios) against [merged #890](https://github.com/kyleve/Stuff/commit/dd8493ab494204429142a4159b38497dc629e507). Separated the measured cost from potential savings and the PNG rule from the former requirement for a passing target. Reproduced the archived request and the local alternative. All 17 [selection tests](../../Tools/CI/Tests/test_ios.py) passed. The PNG resource case remains proposed.

### Reviewing the three selection outlines

December 31, 2026. The readability review prompted a [generator example](08.8-native-resources.md#why-do-we-need-more-than-package-resources), a [required result inside the tool job](08.9-web-and-tool-checks.md#what-did-a-plan-edit-cost) and a [comparison of both installer requests](08.10-installer-consumers.md#refinement-trigger-and-resume-point). We clarified why [08.6 kept one and six Macs](08-affected-checks.md#how-many-macs-should-run-the-same-request).

The technical review checked [both replay ranges](#which-images-do-native-targets-read), the input rules and the verifier. We kept InstallerKit’s existing coverage intact, distinguished an unsupported reader from an invalid test inventory and identified the nine required tests by their [verifier rule](../../Tools/CI/validation.py#L30-L43). All 17 [iOS selection tests](../../Tools/CI/Tests/test_ios.py) passed. The dependency graph of 39 plans is acyclic. [Q-112](#q-112), [Q-113](#q-113) and [Q-14](#questions-and-resolutions) remain for refinement. All three plans are outlines.

### Reviewing native resource ownership

December 31, 2026. Reviewed [08.8](08.8-native-resources.md), the shared [selection rules](08-affected-checks.md) and both later outlines against [main](https://github.com/kyleve/Stuff/commit/dd8493ab494204429142a4159b38497dc629e507) and [#896’s original outlines](https://github.com/kyleve/Stuff/commit/2bb8e2fda99d271fb71e20ffc3e189412c2debfe). The independent architecture and performance reviews led to checking the producer’s inputs before accepting an empty result and [counting the planning Mac](#what-could-893-have-saved).

- **Readability.** An independent reader flagged what still runs and why the first check alone was insufficient. They rechecked the [two icons](08.8-native-resources.md#how-it-works), the `nyc.json` example, old readers on moves and the distinction between individual regressions and a frequency estimate.
- **Technical.** The independent reviewer identified the [snapshot directory spelling](#when-can-an-empty-folder-lookup-be-wrong), a direct graph test that could bypass the Git check, and the need for full commit IDs and a separate PR sample. We reproduced the spelling gap and rechecked the [revised controls](08.8-native-resources.md#acceptance-and-verification), three tree pairs, inventories and #893 costs. No coordination protocol changes.
- **Limits.** All 39 existing selection, handoff, coverage and InstallerKit checks we ran passed, as did agent guidance and snapshot shard validation. Checked the local links and all 39 plans for dependency cycles. Implementation, the deliberate app failure and the first eligible CI observation remain ahead. [08.9](08.9-web-and-tool-checks.md) and [08.10](08.10-installer-consumers.md) remain outlines.

### Reviewing ownership validation

December 31, 2026. Reviewed [08.7a](08.7a-ownership-validation.md), the revised [08.8](08.8-native-resources.md), [shared rules](08-affected-checks.md) and later outlines against [main](https://github.com/kyleve/Stuff/commit/dd8493ab494204429142a4159b38497dc629e507) and [the preceding proposal](https://github.com/kyleve/Stuff/blob/040e7f46ef69448a2e8814f577cab040c6286479/Plans/2026-12-23-repository-boundaries/08.8-native-resources.md). Independent architecture and performance reviews separated staged checks from evaluated membership. [The probes](#how-much-work-belongs-in-pre-commit) support scanning the index without running a native export per commit.

- **Readability.** An independent reader initially interpreted the 44 paths as errors and InstallerKit registration as a native reader. They rechecked [the Mac test and two icons](08.8-native-resources.md#how-it-works), the [Linux-only constraint](08-affected-checks.md#could-a-documentation-only-pr-avoid-starting-a-mac), local and CI inputs, and the effect of one matching exception.
- **Technical.** A separate reviewer identified how an intent-to-add placeholder, a changed pin or a pre-existing failure could mislead validation. We revised and rechecked [the controls](08.7a-ownership-validation.md#acceptance-and-verification) for those cases, a repair on a broken base, and an exception where an app already reads the file. [Review establishes whether the defect predates the change](08.7a-ownership-validation.md#when-can-a-commit-proceed). The reviewer also verified replay tree IDs and reference counts. No coordination protocol changes.
- **Limits.** Agent guidance, shard inventory, plan links and dependencies across all 40 numbered plans checked out. These probes preceded implementation. No new CI trials.

### Reviewing ownership implementation

December 31, 2026. Reviewed implementation against [the approved revision](https://github.com/kyleve/Stuff/commit/b61bdc0567c7b39f4268c71f04118ba2fd06e68b) and the complete [#896 diff](https://github.com/kyleve/Stuff/pull/896/files). Independent reviews covered correctness, architecture, simplicity, tests, lifecycle, readability and performance.

- A resource reader could conceal a missing compiler or a changed input role. [The graph](../../Tools/Apple/ios_inputs.py#L52-L78) now preserves both roles. [The selector](../../Tools/CI/ios.py#L125-L234) widens when it cannot prove isolation. We verified a source copied by an app and a reference with two readers.
- Review caught linked paths, declarations with different spelling, and validation that could succeed on a changed checkout. [The controls](08.7a-ownership-validation.md#execution-record) include a broken base, a staged-only correction, a tracked pin change and a wrong revision.
- The hook reads the index and small declarations without opening image contents. CI reuses package caches and the existing success record. [The paired timings and limits](08.7a-ownership-validation.md#2-staged-tree-and-exceptions) distinguish local measurements from the ordinary PR run. No new coordination protocol.

## Review and delivery

Revision `6f1f72e0-a81f-455c-9fd7-27ae8f5392a9` began in [the reviewed plan](https://github.com/kyleve/Stuff/commit/fcc478d6ba4799ba765a4ef4c7d57801a4627b0d). [PR #819](https://github.com/kyleve/Stuff/pull/819) delivers 01 and 02. The [first verified head](https://github.com/kyleve/Stuff/tree/95005b342c42ccafa4a69abc844c18e290f707e8) contains the reset and proposal. The PR stays open as a base for further work. [STU-407](https://linear.app/kve/issue/STU-407) remains In Review because selective execution is still an open problem.

Revision `068ba988-f427-4ee0-bed4-0502a0a0b41d` adds [02a](02a-normalize-layout.md) on top of #819 in [the reviewed proposal](https://github.com/kyleve/Stuff/commit/2b99efc5c6d4ad511a63736a95182fb01132ffcf). [PR #820](https://github.com/kyleve/Stuff/pull/820) delivers [the reviewed implementation](https://github.com/kyleve/Stuff/tree/214c1fb613802c67cdd76bbc47540eff93fe2b23). The earlier deliveries keep their original revision.

Revision `91b25f5f-ec67-43e4-8e02-01dbd131d36d` in [#820](https://github.com/kyleve/Stuff/pull/820) covers [the reviewed plans](https://github.com/kyleve/Stuff/commit/effb34f1eaaaebeb8376b087f0f5de57bf42112a) for 03, 04, 05, 05a and 08. The [phase 03 implementation](https://github.com/kyleve/Stuff/tree/be397441a2638875ad6f6d8280a0e6a7e6234022) follows that revision. The host and helper changes above retain their reviewed 02a revision.

Revision `a1785af2-c03a-4138-8b89-9900edff6b36` in [#820](https://github.com/kyleve/Stuff/pull/820) introduced [the 03a comparison](https://github.com/kyleve/Stuff/commit/2d19971e902b8eae0b5442a60576caa1b6d4ef35). The [verified trial](https://github.com/kyleve/Stuff/tree/a579023da3e66eec7a8d894ed86b1cd266ce8b73) informs [05’s packaging choice](05-flyover-and-pages.md#can-the-viewer-run-without-capture). The delivered 03 work retains its original revision.

Revision `edee73b7-868d-4773-8c77-1058ad6f0133` in [#820](https://github.com/kyleve/Stuff/pull/820) applies the [dependency decision](#does-this-dependency-need-to-exist) to [the original 04 proposal](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/04-tools-and-delivery.md) and the [04a through 08 outlines](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/README.md#execution-order-and-planning-horizon). Work through 03a retains its original revisions.

Revision `eae07cfa-0c71-406a-8ca8-e2f4b21b1bc5` in [#820](https://github.com/kyleve/Stuff/pull/820) revises [04](04-tools-and-delivery.md) and the [04a outline](04a-signing-and-publication.md) around [the publication receipt](#why-start-with-the-catalog). The same PR delivers [04](04-tools-and-delivery.md#final-checks). The other phases retain their earlier revisions.

Revision `be55ddc0-bb8c-4cea-a819-1428e0db6e04` in [#820](https://github.com/kyleve/Stuff/pull/820) refines [04a](04a-signing-and-publication.md) after [04’s delivery](04-tools-and-delivery.md#final-checks). [The earlier outline](https://github.com/kyleve/Stuff/blob/f2fd50ffb1ab5eae8c50dc9f64acc2c6d1654e81/Plans/2026-12-23-repository-boundaries/04a-signing-and-publication.md) records the original scope. Implementation awaits a separate request.

Revision `6b93486d-24ea-497d-87b0-1033f336ee18` in [#820](https://github.com/kyleve/Stuff/pull/820) inserts [04.1](04.1-python-boundaries.md) before [04a](04a-signing-and-publication.md). The [previous proposal](https://github.com/kyleve/Stuff/blob/48fb55610cd22a5109b6c9a4b59ce145c7cc6181/Plans/2026-12-23-repository-boundaries/04a-signing-and-publication.md) remains the reference for publication behavior. This revision covers the experiment and its effect on the design. Implementation of 04a awaits a separate request.

Revision `6b8286fb-3214-4fe5-bc77-cc613974ff52` in [#820](https://github.com/kyleve/Stuff/pull/820) records the [04.1 results](04.1-python-boundaries.md) and inserts [04.2](04.2-python-fixtures.md) ahead of [04a](04a-signing-and-publication.md). The [experiment as proposed](https://github.com/kyleve/Stuff/blob/0c4ec806ddac7429a4acf0a125a117831fc11140/Plans/2026-12-23-repository-boundaries/04.1-python-boundaries.md) remains the reference for the trial. The [04.2 proposal](https://github.com/kyleve/Stuff/blob/48989b50efeb07640088869669599a1ea8805953/Plans/2026-12-23-repository-boundaries/04.2-python-fixtures.md) guided the [fixture move](https://github.com/kyleve/Stuff/commit/455af4b578f8a7b70f0159ca87e974ba8f85d907) and the [cycle checks](https://github.com/kyleve/Stuff/commit/2184425783c7ee0f5c3ec463e68e59010905af9f).

Revision `0371dc0f-c7a5-4aab-9661-a851852cbb8b` in [#820](https://github.com/kyleve/Stuff/pull/820) prepared [04a](04a-signing-and-publication.md) for execution after [04.2](04.2-python-fixtures.md#outcome). [The rehearsal](#rehearsing-the-04a-handoffs) informed the changes to [the previous draft](https://github.com/kyleve/Stuff/blob/f6c9a7573c126cd940c59f8de929af74648bb3cc/Plans/2026-12-23-repository-boundaries/04a-signing-and-publication.md). Earlier deliveries retain their original revisions.

The owner then requested execution of 04a on the same PR. [Archive and download](https://github.com/kyleve/Stuff/commit/aeea4dedcc3c87358469fe6baad50a0f7cb01cee), [publication](https://github.com/kyleve/Stuff/commit/63cd6472587d39208498cda78d692f911f22b0e2) and [recovery](https://github.com/kyleve/Stuff/commit/f5a9a619e29c33395182638221f200c6f8b3ae9c) delivered [04a](04a-signing-and-publication.md#outcome). The [dependency comparison](04a-signing-and-publication.md#which-imports-disappeared) records the result for all four commands.

Revision `5fdec510-534f-43d5-a314-e43ea974b0da` in [#820](https://github.com/kyleve/Stuff/pull/820) refines [05](05-flyover-and-pages.md) and splits [the earlier outline](https://github.com/kyleve/Stuff/blob/65b094ccbd4584da374af77b0b098e19d95f73c0/Plans/2026-12-23-repository-boundaries/05-flyover-and-pages.md) into Flyover, [the other builders](05.1-installer-and-editor.md) and [offline assembly](05.2-offline-assembly.md). [05a](05a-pages-deployment.md) and [08](08-affected-checks.md) follow that split. Planning only.

Revision `6fc0d820-291c-40b5-9185-4d7d82aa89ed` in [#820](https://github.com/kyleve/Stuff/pull/820) records [the retry policy](05-flyover-and-pages.md#what-can-retry) agreed after discussion of [the first 05 proposal](https://github.com/kyleve/Stuff/blob/4017f1b5bb0cceb2f828f094a3569ea809ccaa41/Plans/2026-12-23-repository-boundaries/05-flyover-and-pages.md). No execution requested.

Revision `5e248a15-7376-43ea-804d-81c91092e652` in [#820](https://github.com/kyleve/Stuff/pull/820) updates [05](05-flyover-and-pages.md), [05.2](05.2-offline-assembly.md), [05a](05a-pages-deployment.md) and [08](08-affected-checks.md). It replaces [the shared capture and retry policy](https://github.com/kyleve/Stuff/blob/b2623bc33301b4d01d59711e81d226c780fbfd05/Plans/2026-12-23-repository-boundaries/05-flyover-and-pages.md) with independent app results. Planning only.

Revision `c1958678-fedc-48b8-a0d6-ddb5e16adc4f` in [#820](https://github.com/kyleve/Stuff/pull/820) generalizes [the separate sites](https://github.com/kyleve/Stuff/blob/18dc5111681dfdc7def03eaecdffea0d260f0078/Plans/2026-12-23-repository-boundaries/05.2-offline-assembly.md) into [release units](05.2-offline-assembly.md#what-defines-a-release-unit). [05](05-flyover-and-pages.md) supplies the first example, [05.1](05.1-installer-and-editor.md) keeps the installer together after the file and timing comparisons and [05a](https://github.com/kyleve/Stuff/blob/91d132a9121574e59c9676a00b44fd33b6235f49/Plans/2026-12-23-repository-boundaries/05a-pages-deployment.md) proposed queuing changes by unit. Planning only.

Revision `7a7c0cf5-791d-4b6c-bd99-708332c1375f` in [#820](https://github.com/kyleve/Stuff/pull/820) replaces [05a](05a-pages-deployment.md) with [one Pages refresh](05.2-offline-assembly.md#who-queues-the-refresh). [05](05-flyover-and-pages.md#how-should-pages-retry) covers retries, [05.1](05.1-installer-and-editor.md) retains separate builders and [08](08-affected-checks.md) checks the combined workflow. This was the [planning checkpoint](https://github.com/kyleve/Stuff/commit/7b77d3afaa0dd5d79ba078e8c7a6369673c97206).

The owner requested [05](05-flyover-and-pages.md#outcome) under that revision on the same PR. [Fixture](https://github.com/kyleve/Stuff/commit/156d299c0354931397b5f6aba62cc3ecc35b169f), [native capture](https://github.com/kyleve/Stuff/commit/98846d2b49997b754f3bdc48b4f0e547aacd695f), [site builder](https://github.com/kyleve/Stuff/commit/be701bdd135687af6a978f06272ecfdc216e0e71) and [delivery](https://github.com/kyleve/Stuff/commit/f65f0d537be82030f8fbb1785e16fd63f6878598) complete that work. The stack remains open. Neither test selection nor a live cutover is part of this delivery.

[Revision `95d4052d-d466-4a07-b7f2-9d88e2f20380`](https://github.com/kyleve/Stuff/commit/67c90809c86c60091f5c6aeb7050dad05c54086d) proposed an image compression trial in [#820](https://github.com/kyleve/Stuff/pull/820). The owner withdrew it before execution. The [Phase 05 delivery](05-flyover-and-pages.md#outcome) is unchanged.

Revision `691c79dc-6356-470d-9977-45170aa76217` in [#820](https://github.com/kyleve/Stuff/pull/820) guided [05.1](05.1-installer-and-editor.md#outcome). The [reviewed plan](https://github.com/kyleve/Stuff/blob/23530e54b70ad0002c2c4d3b54b99e0491e08b1a/Plans/2026-12-23-repository-boundaries/05.1-installer-and-editor.md) and [trials](experiments.md#can-each-site-build-on-its-own) led to [separate InstallerKit and Station Type builds](https://github.com/kyleve/Stuff/tree/d0edea3ceffe09e67c60b88b2f3a02cd8fdae9f1) and one Pages upload.

Revision `5f7c5e85-ac86-436d-befa-74d81d338f69` in [#820](https://github.com/kyleve/Stuff/pull/820) adds [06a · Command ownership](06a-command-ownership.md) and carries the [independent execution rule](#what-can-a-selector-request) into [07](07-circleci-macos.md) and [08](08-affected-checks.md). This revision changes the plan only. The [05.1 delivery](https://github.com/kyleve/Stuff/blob/92e99aa4d7765a2eba1707f8ace8677feaddef18/Plans/2026-12-23-repository-boundaries/05.1-installer-and-editor.md#outcome) remains the latest implementation.

Revision `837c91c1-21c6-4d70-b602-cb150da00972` in [#820](https://github.com/kyleve/Stuff/pull/820) splits [07’s design comparison](07-circleci-macos.md) from [07a’s migration](07a-ci-migration.md). It aligns [05.2](05.2-offline-assembly.md), [06a](06a-command-ownership.md) and [08](08-affected-checks.md) with [the CI principle](#how-should-we-group-ci-checks). [05.1](https://github.com/kyleve/Stuff/blob/b678c6018c1b9fcaebb3fd3eefecffda13d54447/Plans/2026-12-23-repository-boundaries/05.1-installer-and-editor.md#outcome) remains the latest implementation.

Revision `869c20be-9331-4b9e-b562-b02cfefc482e` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [05.2 outline](https://github.com/kyleve/Stuff/blob/1abbfc7d3f67c820ac0d6ef81da572a919e878e3/Plans/2026-12-23-repository-boundaries/05.2-offline-assembly.md) for discussion. [The local trials](#can-pages-replace-one-site-without-running-a-builder) inform [offline assembly](05.2-offline-assembly.md) and the [catalog check](05.2-offline-assembly.md#which-catalog-did-we-build). The owner requested implementation after reviewing [the proposal](https://github.com/kyleve/Stuff/commit/07fcde49c044f99ffa5f7ba2a37ef23d92e0577c). [The verified code](https://github.com/kyleve/Stuff/tree/67aec593634a3c376cfefdd899ef88336ae8a8b3) and [outcome](05.2-offline-assembly.md#outcome) are in the same PR.

Revision `469ebde7-efbf-4ef0-ab83-cbc757a08542` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [06 outline](https://github.com/kyleve/Stuff/blob/eeade654ea21d6cf9c8b8d774efa7b022c8f8092/Plans/2026-12-23-repository-boundaries/06-region-release.md) into the [RegionKit proposal](https://github.com/kyleve/Stuff/blob/97d1f1811d549c1fe1b663efc6953e72995c306f/Plans/2026-12-23-repository-boundaries/06-region-release.md). The [trials](#what-does-a-region-edit-change) and [review](#reviewing-the-regionkit-plan) guide planning only. [05.2](05.2-offline-assembly.md#outcome) remains the latest implementation.

Revision `bec6027c-3c6d-4bd0-a3ca-65bd61420092` in [#820](https://github.com/kyleve/Stuff/pull/820) replaced that proposal with [Python generation and Swift consumption](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06-region-release.md), and moved [literal Ruby cycle checks](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Plans/2026-12-23-repository-boundaries/06a-command-ownership.md#how-will-we-check-the-remaining-ruby-commands) to 06a. The [review](#reviewing-the-python-rewrite) and [experiments](#can-python-generate-all-the-outlines) establish a plan only.

Revision `49379c92-62e4-42f2-8fec-a683269e5ccf` in [#820](https://github.com/kyleve/Stuff/pull/820) gives [06](06-region-release.md#which-command-owns-each-write) explicit actions and [one recovery command](06-region-release.md#what-if-installation-stops-partway-through). The [review](#reviewing-the-regionkit-commands) covers the proposal. The owner requested execution in the same PR. [Six implementation steps](https://github.com/kyleve/Stuff/compare/8053f2701614ee0ac438be9aabd6f51fd0686bd0...23bbd6b66917b7ec44a72f7f2a2c12c3580d0726) delivered the [verified Python build and Swift reader](06-region-release.md#outcome). [Reassessment](06-region-release.md#decisions-and-revisions) kept the file handoff and left the remaining Ruby check in 06a.

Revision `34b73825-2016-4b85-b9fa-7f107a32dbae` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [06a outline](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Plans/2026-12-23-repository-boundaries/06a-command-ownership.md) into a [command ownership proposal](https://github.com/kyleve/Stuff/blob/7bd894335a50efdc5ac124c0eeb2057cf80a6ff6/Plans/2026-12-23-repository-boundaries/06a-command-ownership.md) for discussion. It adds [06b](06b-web-tooling.md) ahead of [07](07-circleci-macos.md), aligns [07a](07a-ci-migration.md) with the new baseline and updates [08’s outline](08-affected-checks.md#what-if-a-root-command-changes) with the root command rule. [06](06-region-release.md#outcome) remains the latest implementation.

Revision `683a40b7-03f8-4b41-bd22-fa9463a1c93d` in [#820](https://github.com/kyleve/Stuff/pull/820) keeps the [06a command split](06a-command-ownership.md) separate from [06a.1–5](#where-should-ruby-stop). [07](07-circleci-macos.md) and [07a](07a-ci-migration.md) use the post-migration requirements. [08](08-affected-checks.md) keeps the signing consumers together. The owner requested 06a after [proposal review](#reviewing-the-ruby-boundary). The [eight steps and review fixes](https://github.com/kyleve/Stuff/compare/4b03dcda730edf6fcefa7fd72557b58997d14fcf...7422e6d817edc9e7d348d264485999701bf22f99) deliver [command ownership](06a-command-ownership.md#outcome). See the [delivery review](#reviewing-the-command-delivery) for evidence and limits.

Revision `a3e642c0-e974-4dca-b4f8-3e5acb3879dc` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [06a.1 outline](https://github.com/kyleve/Stuff/blob/d1b5b3303b247f76fd61ac29af6bd5c50c7aa030/Plans/2026-12-23-repository-boundaries/06a.1-fastlane-gem.md) into the [reviewed proposal](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Plans/2026-12-23-repository-boundaries/06a.1-fastlane-gem.md). It guided the [three implementation steps](https://github.com/kyleve/Stuff/compare/bcdb79e3482ecf9d73ef5be505a166b59ffed485...40ac6bc4a30ba809c3c075187f34d16d6e87b719) after the [prototype](#what-if-the-profile-and-project-agree-on-the-wrong-app) and [review](#reviewing-the-fastlane-proposal). The [outcome](06a.1-fastlane-gem.md#outcome) links the reporting correction and the [delivery review](#reviewing-the-fastlane-delivery).

Revision `7bfc5187-58de-4bf1-b08f-816ba732c49a` in [#820](https://github.com/kyleve/Stuff/pull/820) refines the [06a.2 outline](https://github.com/kyleve/Stuff/blob/dfa7bb40d4d1c1be6db8ecdb601ad77a2638653d/Plans/2026-12-23-repository-boundaries/06a.2-signing-operations.md) into [two signing steps](https://github.com/kyleve/Stuff/blob/f2703da5b8c84a939b70a0d563553634d3844ec1/Plans/2026-12-23-repository-boundaries/06a.2-signing-operations.md#steps). [Review](#reviewing-signing-operations) covers the proposal.

Revision `267e686f-e517-4af5-8fbb-62022720ce78` in [#820](https://github.com/kyleve/Stuff/pull/820) adopts the owner’s [runtime decision](06a.2-signing-operations.md#which-python-starts-signing) during execution of 06a.2. It guided [both implementation steps](https://github.com/kyleve/Stuff/compare/f2703da5b8c84a939b70a0d563553634d3844ec1...bbf34288fb11693c38f78212aca31c9030162a1b). The [delivery review](#reviewing-the-signing-delivery) and [outcome](06a.2-signing-operations.md#outcome) record the checks and limits.

Revision `72ed096b-c137-4ad5-80fb-36d6190c147a` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [06a.3 outline](https://github.com/kyleve/Stuff/blob/bfc02e88d2a0abfd0a0ba0eb4c44d89b2230a5ec/Plans/2026-12-23-repository-boundaries/06a.3-python-tools.md) into [four steps](06a.3-python-tools.md). The owner requested refinement for discussion. [Review](#reviewing-the-python-tools-proposal) found no blocker. At 14:49 UTC on December 27, 2026, neither #819 nor #820 had comments, reviews or review threads at `d28bf7587` and `bfc02e88d` respectively. The owner then requested execution. This revision guided [all four commits](https://github.com/kyleve/Stuff/compare/ac267d5e0b588e67c7599cb9e81fc07844bd482b...1b57e4db31d605bcd2f1507650af30db5e93cb2a). See the [delivery review](#reviewing-the-python-tools-delivery) and [outcome](06a.3-python-tools.md#outcome).

Revision `1bca0be4-63dd-4b0f-bf09-97fd7263f1a7` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [06a.4 outline](https://github.com/kyleve/Stuff/blob/1bf1555caea60d833a2b41ef15aa3272dda77b2b/Plans/2026-12-23-repository-boundaries/06a.4-agent-bootstrap.md) into [two separately verifiable commits](06a.4-agent-bootstrap.md#what-do-i-run-after-cloning). The owner requested refinement for discussion. [Review](#reviewing-checkout-setup-and-agent-tools) found no remaining blocker. At 17:18 UTC on December 27, 2026, neither #819 nor #820 had comments, reviews or review threads at `d28bf7587` and `1bf1555ca` respectively. The owner then requested both steps. [Setup and generation](https://github.com/kyleve/Stuff/commit/c660aa4f8c3b2cfb0406a49589f6f795316d7340) and [agent installation](06a.4-agent-bootstrap.md#2-python-installer-and-offline-checks) deliver that revision on [#820](https://github.com/kyleve/Stuff/pull/820). At 18:02 UTC neither #819 nor #820 had comments, reviews or review threads at `d28bf7587` and `c660aa4f8` respectively.

Revision `2131b240-9946-427e-9671-ed8dbed52333` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [06a.5 outline](https://github.com/kyleve/Stuff/blob/327c8dbbcf9fcae218d3617305a2b00a1d9f1940/Plans/2026-12-23-repository-boundaries/06a.5-ruby-scope.md) into [four proposed commits](06a.5-ruby-scope.md#what-changes-for-a-contributor). The owner requested trials and [review](#reviewing-the-ruby-scope-proposal) for discussion. At 18:39 UTC on December 27, 2026, neither #819 nor #820 had comments, reviews or review threads at `d28bf7587` and `327c8dbbc` respectively.

The owner then requested execution of [that revision](https://github.com/kyleve/Stuff/blob/b74b065ca224aa947a59c1d56c0d2c1efd3c1902/Plans/2026-12-23-repository-boundaries/06a.5-ruby-scope.md) in [#820](https://github.com/kyleve/Stuff/pull/820). [Workflow tests](https://github.com/kyleve/Stuff/commit/cd8eec766ff0485992d5bd5d02ec4812f96c76b1), [timeouts](https://github.com/kyleve/Stuff/commit/8bb75fdcbc23a328530a663e4fc2afc01d36b526), [command tests](https://github.com/kyleve/Stuff/commit/d2d285d1e569be7476eaa5354808ff45ad1ab76e) and [the Fastlane boundary](06a.5-ruby-scope.md#4-fastlane-and-general-discovery) complete 06a.5. See [delivery review](#reviewing-the-ruby-scope-delivery).

Revision `a913d474-ae1a-4ac6-a645-22316e4a6a30` in [#820](https://github.com/kyleve/Stuff/pull/820) expands [the 06b outline](https://github.com/kyleve/Stuff/blob/8ca8ff3f4fd9f1c53c45850ec985f00fed106491/Plans/2026-12-23-repository-boundaries/06b-web-tooling.md) into a [web tooling proposal](https://github.com/kyleve/Stuff/blob/d11083eaf2681515147e08fb9cdf74302244bf40/Plans/2026-12-23-repository-boundaries/06b-web-tooling.md#review-focus) for discussion. At that point [06a.5](06a.5-ruby-scope.md#outcome) was the latest implementation. [07](07-circleci-macos.md) follows both.

Revision `18525d2b-9d05-48ab-a27b-dc062f59edaa` in [#820](https://github.com/kyleve/Stuff/pull/820) incorporates [the owner’s decision](#q-59) into [06b](https://github.com/kyleve/Stuff/blob/74b264c36f1136f51e6a771837e507e0b531f9f1/Plans/2026-12-23-repository-boundaries/06b-web-tooling.md#which-editor-should-the-browser-suite-test). It guided [the four implementation steps](06b-web-tooling.md#execution-record) and [delivery review](#reviewing-the-web-tooling-delivery).

Revision `fccb9552-f532-450f-9e33-46a42daafcbe` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [previous CI comparison](https://github.com/kyleve/Stuff/blob/831b8b6b64037c80c418a3ee84cf5ffe9765910c/Plans/2026-12-23-repository-boundaries/07-circleci-macos.md) into [four investigations](#execution-order-and-planning-horizon). It guided [the read-only 07.1 survey](07.1-measure-ci.md#execution-record) after [proposal review](#reviewing-ci-priorities-and-measurement). [07](07-circleci-macos.md) remains the owner’s decision before [07a](07a-ci-migration.md). [08](08-affected-checks.md#would-a-smaller-run-help) measures selection within the chosen schedule. [Survey review](#reviewing-the-ci-survey) covers the limited evidence. No CI or test changes.

Revision `e82c3e0e-694b-4332-affb-4cfdcd2ce6c1` in [#820](https://github.com/kyleve/Stuff/pull/820) replaces the [07.2 outline](https://github.com/kyleve/Stuff/blob/277d5305d8a8daeb543dcfbb32e5c91a7d1d01aa/Plans/2026-12-23-repository-boundaries/07.2-test-performance.md) with [the comparison](07.2-test-performance.md#outcome) and [the decision to stop](#q-80). [Review](#reviewing-the-test-performance-decision) covers the evidence and its limits. No prototype. [07.3](07.3-ci-layouts.md) remains an outline.

Revision `eff03f9f-7609-4c96-be87-b4e6db21425f` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [07.3 outline](https://github.com/kyleve/Stuff/blob/5ee167783b4585e56b8ddd625296e968c03e8a54/Plans/2026-12-23-repository-boundaries/07.3-ci-layouts.md) into a [reviewed comparison plan](07.3-ci-layouts.md#review-focus). [Review and limits](#reviewing-the-ci-layout-comparison) cover the proposed assignments, evidence and trial budget. The owner requested execution under that revision. [The six runs](ci-layout-results.md) and [delivery review](#reviewing-the-measured-ci-layouts) complete 07.3 on [#820](https://github.com/kyleve/Stuff/pull/820). Production CI and settings stay unchanged.

Revision `ea3d12d1-63ee-476b-8db5-cb783d41f7e3` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [07.4 outline](https://github.com/kyleve/Stuff/blob/eb946655616552eed27b004e16631bc0e7b311b3/Plans/2026-12-23-repository-boundaries/07.4-ci-modes.md) into a [local comparison](07.4-ci-modes.md) using [the recorded inputs](ci-schedule-inputs.md). [Review and open decision](#reviewing-the-ci-schedule-comparison) cover refinement only.

Revision `25d7afc9-e0cc-44d4-bc41-4e853ce995dc` in [#820](https://github.com/kyleve/Stuff/pull/820) updates [the 07.4 draft](https://github.com/kyleve/Stuff/blob/4b9ae4381b9443acfa2dd70faa62a63a10b03830/Plans/2026-12-23-repository-boundaries/07.4-ci-modes.md) with [the agreed decision criteria](07.4-ci-modes.md#what-decision-would-this-settle). [Review](#reviewing-the-eco-decision) established readiness. The owner requested execution on December 28. [The local results](ci-schedule-results.md) support one schedule. Adoption is separate.

Revision `90b4afde-9d9f-4613-9f0e-747b0d8cb195` in [#820](https://github.com/kyleve/Stuff/pull/820) replaces the [07 outline](https://github.com/kyleve/Stuff/blob/f1c317d9cd5b56613973bcb55a65fa21d51f9ac1/Plans/2026-12-23-repository-boundaries/07-circleci-macos.md) with [the decision](07-circleci-macos.md#outcome) and [reviewed handoff](#reviewing-the-full-validation-layout) to 07a and 08. Checked feedback on #819 and #820 at `f1c317d9c` on December 28 at 15:21 UTC. No open discussion. No workflow or protection changes.

Revision `290f1ad9-f567-4546-bbbd-d4cd5a011604` in [#820](https://github.com/kyleve/Stuff/pull/820) expands the [07a outline](https://github.com/kyleve/Stuff/blob/3c669aa6e36f995750c95f9501d08a747bca9f22/Plans/2026-12-23-repository-boundaries/07a-ci-migration.md) into the [reviewed migration plan](#reviewing-the-migration). Checked feedback on #819 and #820 at `3c669aa6e` on December 28 at 16:15 UTC. No discussion was outstanding. This planning revision changed no workflows or settings. The [implementation on the same PR](07a-ci-migration.md#outcome) follows that revision. [Review and results](#reviewing-the-circleci-implementation) leave the switch with the owner.

The owner requested [the cleanup](https://github.com/kyleve/Stuff/commit/4842d121d5a03975619e6830f9adb2427e30ae13) under [#820](https://github.com/kyleve/Stuff/pull/820)’s 06a.5 revision `2131b240-9946-427e-9671-ed8dbed52333`. [#855](https://github.com/kyleve/Stuff/pull/855) fixed Pages and supplied the [ordinary PR measurement](07a-ci-migration.md#after-the-switch) for 07a. Neither merged PR had outstanding review feedback at 19:23 UTC on December 28.

Revision `fb6de50f-1fd8-47f4-85d7-8225de9d7968` follows [#820](https://github.com/kyleve/Stuff/pull/820) and [#860](https://github.com/kyleve/Stuff/pull/860). [#862](https://github.com/kyleve/Stuff/pull/862) contains [the original proposal](https://github.com/kyleve/Stuff/blob/31c7ca6e091be140a1f7545eac295eb26cbc18ff/Plans/2026-12-23-repository-boundaries/08.1-estimate-savings.md), the [requested offline estimate](08.1-estimate-savings.md#execution-record) and the [08 outline](https://github.com/kyleve/Stuff/blob/2238276dc491f62c0b600954c530a86c6b9ba704/Plans/2026-12-23-repository-boundaries/08-affected-checks.md). The owner reserved the choice about the trial.

Revision `e631263c-ace4-4f0c-bbc9-9b4d6fb2184b` in [#862](https://github.com/kyleve/Stuff/pull/862) adds [08.2](https://github.com/kyleve/Stuff/blob/fff57e09c7e5bf3fc18ba759308b61a5cdcd7ac3/Plans/2026-12-23-repository-boundaries/08.2-installer-configuration.md) and [08.3](08.3-repository-structure.md) before [08](08-affected-checks.md). All three were outlines at that revision. The completed estimate retains its revision.

Revision `4b118795-37f2-4729-bd91-be9ece8590d4` in [#862](https://github.com/kyleve/Stuff/pull/862) guided [08.2](https://github.com/kyleve/Stuff/blob/e0fe5aaea80dcd29abe43ebc69e3c9b0bc078dbe/Plans/2026-12-23-repository-boundaries/08.2-installer-configuration.md) after [Q-92](#q-92). The same PR delivers [all three steps](08.2-installer-configuration.md#execution-record). [The review](#reviewing-the-installerkit-configuration-delivery) covers the original branding change, signing checks and example isolation. The estimate retains its revision. 08.3 and 08 remain outlines.

Revision `e9aa269a-0afa-4ed4-aa09-c30d1ea4e222` in [#878](https://github.com/kyleve/Stuff/pull/878) follows [#862](https://github.com/kyleve/Stuff/pull/862) and [#876](https://github.com/kyleve/Stuff/pull/876). It proposed [08.3](https://github.com/kyleve/Stuff/blob/ae7a9bdbf286dd3938389486619b97447673c60d/Plans/2026-12-23-repository-boundaries/08.3-repository-structure.md) and recorded the [test data rule](#q-95). The owner then requested execution. The same PR delivers [the findings](08.3-repository-structure.md#what-would-justify-more-prework) and [the inventory](inventory.md#december-29-inventory). [Q-96](#q-96) records the follow-up decision.

Revision `695bdd8d-2ba3-44b0-9908-ff17df44282f` in [#878](https://github.com/kyleve/Stuff/pull/878) guides [08.4](https://github.com/kyleve/Stuff/blob/0f9a05c5578a5449979a68be712d73b2f607fcff/Plans/2026-12-23-repository-boundaries/08.4-test-inputs-and-commands.md) following [the 08.3 report](https://github.com/kyleve/Stuff/blob/c5e7c12fcd331cfc99dfa5191a694028d946f6e3/Plans/2026-12-23-repository-boundaries/08.3-repository-structure.md). The owner requested all four changes in this PR. [08](08-affected-checks.md) remains an outline.

Revision `2f5e45b5-a303-4aa2-99cf-ef4006400929` in [#878](https://github.com/kyleve/Stuff/pull/878) adds the [08.3 audit](https://github.com/kyleve/Stuff/blob/d247cefe62a4c62c78a3c8f6684332b1812ebbc4/Plans/2026-12-23-repository-boundaries/08.3-repository-structure.md#follow-up--what-do-the-tests-read-before-they-need-it) and [refines 08.4](https://github.com/kyleve/Stuff/blob/d247cefe62a4c62c78a3c8f6684332b1812ebbc4/Plans/2026-12-23-repository-boundaries/08.4-test-inputs-and-commands.md). It guides [InstallerKit discovery](https://github.com/kyleve/Stuff/commit/5916e18fb8a8c935e346edb3ee4e11b1141c59a2), [Flyover tests](https://github.com/kyleve/Stuff/commit/053d76de1e5f518ca302712f14bdb4bed9d9437f), [Mr Review host checks](https://github.com/kyleve/Stuff/commit/c391a7513bb2fde4d40c05ebb388bfe26e963790) and [the local default](https://github.com/kyleve/Stuff/commit/0114690c0ceefe24b67a202255fbbd0948741670). The [reviewed implementation](https://github.com/kyleve/Stuff/tree/3aefdb15d7af2c534ee06d922998d1075b9d73e6) includes [the corrections](#reviewing-the-four-cleanups). The [outcome](08.4-test-inputs-and-commands.md#outcome) supports [STU-407](https://linear.app/kve/issue/STU-407), which stays open.

Revision `013df8ab-3cf1-44be-8aa3-f70b4972388b` in [#878](https://github.com/kyleve/Stuff/pull/878) covers [08.4a](https://github.com/kyleve/Stuff/blob/4f2f2039bfe9455859b83b64d9e937916e6b2009/Plans/2026-12-23-repository-boundaries/08.4a-test-fixtures.md) after [the original four cleanups](https://github.com/kyleve/Stuff/blob/39021991d144992580b085ac0a08480a1b733f63/Plans/2026-12-23-repository-boundaries/08.4-test-inputs-and-commands.md#outcome). The [reviewed implementation](https://github.com/kyleve/Stuff/tree/cf20f828ac397b493d536810a651ce537513dcdc) delivers [all three groups](#q-97). [Results](08.4a-test-fixtures.md#outcome) support [STU-407](https://linear.app/kve/issue/STU-407), which remains open.

Revision `41c7a338-7760-4f94-8b49-c2e5debf589a` in [#883](https://github.com/kyleve/Stuff/pull/883) follows [#878](https://github.com/kyleve/Stuff/pull/878). It guides [the native experiment](https://github.com/kyleve/Stuff/blob/41674bc41938203c88346731e500f775e3dc1dd8/Plans/2026-12-23-repository-boundaries/08.5-native-selection.md) and moves the [InstallerKit comparison](08-affected-checks.md#would-a-smaller-run-help) after it. The owner then requested [execution](08.5-native-selection.md#execution-record). [STU-407](https://linear.app/kve/issue/STU-407) stays open.

[#885](https://github.com/kyleve/Stuff/pull/885) delivers [08.5](08.5-native-selection.md#outcome) under revision `41c7a338-7760-4f94-8b49-c2e5debf589a` from [#883](https://github.com/kyleve/Stuff/pull/883). [The review](#reviewing-the-native-results) covers [runs A, B and C](08.5-native-selection.md#5-what-did-each-schedule-cost) and the failed attempt. [08](08-affected-checks.md#refinement-trigger-and-resume-point) stays an outline.

Revision `87cd24e5-71f9-4880-b28d-e644c48a503f` in [#885](https://github.com/kyleve/Stuff/pull/885) records [the scheduling decision](#q-101) for [08](08-affected-checks.md#how-many-macs-should-run-the-same-request). [The cutoffs](#q-102) remain open. No CI changes.

Revision `54296397-cde9-4640-bfd7-dd3a09748177` in [#885](https://github.com/kyleve/Stuff/pull/885) covers the [08.6 implementation and results](08.6-ios-selection.md#outcome). [The owner chose one adoption phase](#q-103) ahead of wider prediction. The earlier trial evidence and its named revision remain unchanged.

Revision `1113929b-c730-4cd2-9a2c-5278cc7f2894` in [#890](https://github.com/kyleve/Stuff/pull/890) covers [08.7](08.7-main-validation.md#outcome). The owner requested a separate PR above #885 to [change when main runs in full](#q-109) and [reuse verified daily coverage](#q-110). Both slices work independently in order. #885 retains the original full-push policy until #890 lands.

Revision `555355d0-0b09-47db-b278-0bea10984fd8` in [#896](https://github.com/kyleve/Stuff/pull/896) follows [#890](https://github.com/kyleve/Stuff/pull/890). It records [the first reduced PR](#what-did-the-markdown-only-run-cost) and the outlines for [08.8](08.8-native-resources.md), [08.9](08.9-web-and-tool-checks.md) and [08.10](08.10-installer-consumers.md). CI behavior is unchanged.

Revision `e26af85c-ec01-4237-9da8-2e1116a8b4f3` in [#896](https://github.com/kyleve/Stuff/pull/896) refines [08.8](08.8-native-resources.md) after [the original outlines](https://github.com/kyleve/Stuff/commit/2bb8e2fda99d271fb71e20ffc3e189412c2debfe). [The rollout decision](#q-115) applies when the owner requests implementation.

Revision `ebb9b5fd-b2aa-4e76-bb44-a63c438a133b` in [#896](https://github.com/kyleve/Stuff/pull/896) adds [08.7a](08.7a-ownership-validation.md) before [08.8](08.8-native-resources.md). It moves the folder check from [the previous proposal](https://github.com/kyleve/Stuff/blob/040e7f46ef69448a2e8814f577cab040c6286479/Plans/2026-12-23-repository-boundaries/08.8-native-resources.md#1-check-folder-expansion-before-trusting-absence) into validation. The owner asked to review this revision before implementation.

[The approved revision](https://github.com/kyleve/Stuff/commit/b61bdc0567c7b39f4268c71f04118ba2fd06e68b) guided [08.7a implementation](08.7a-ownership-validation.md#outcome) in [#896](https://github.com/kyleve/Stuff/pull/896). The owner subsequently authorized that prerequisite alone. [STU-407](https://linear.app/kve/issue/STU-407) remains open for the broader selection work.
