# 06a · Make root commands thin and checks independently runnable

- Status: complete
- Depends on: [01 · Full validation and explicit scopes](01-run-every-test.md), [05 · Hosted Flyover recording](05-flyover-and-pages.md), [05.1 · Production editor builder](05.1-installer-and-editor.md#outcome) for the web launcher rename, [06 · RegionKit](06-region-release.md#outcome) for Ruby lint only.
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

Before 06a, a failure in the backup upgrader could prevent a macro test from starting. Recording Where ran the repository’s architecture checks. Now `./test PeriscopeMacrosTests` runs the macro suite alone and `./flyover capture --app where --output DIR` records one app. [Verification](#progress-and-execution-record) covers both focused runs and the checks retained in full validation.

1. **Give lint one entry point.** `./lint` includes formatting, source checks and all of Bumper. `./lint architecture` runs just the Swift architecture checks.
2. **Run only what a focused request needs.** Plain `./test` keeps all models, host tests and both native suites. Named tests and snapshots keep their build inputs. Full CI keeps every check.
3. **Let Flyover own recording.** Tests and recordings share the code that runs Xcode. Flyover chooses the method, owns the files and decides when to retry.
4. **Keep root commands small.** Move Apple execution, profiling and flakiness analysis under `Tools/Apple`. If no results are usable, `./flaky` must fail and preserve the last report.
5. **Catch Ruby cycles in lint.** Start with literal relative imports across the checkout. [06a.1](06a.1-fastlane-gem.md) adds package rules when Fastlane gets its local gem.
6. **Rename `./prototype` to `./web-prototype`.** Require one explicit project. Give Station Type its own workspace commands backed by the same preview manager. Retire the old name without an alias.

## Review focus

- [Lint](#what-should-lint-check) Can a Where rule block recording or testing? Full validation still needs to catch the violation.
- [Local scopes](#what-should-a-focused-request-run) If the backup suite breaks, which requests should still reach the requested Swift test?
- [The Mac step](#what-could-a-macro-decision-accidentally-skip) Can each of the three checks fail CI by itself? Leaving one hidden could lose coverage later.
- [Recording](#where-should-recording-start) Can a second app export without touching `./test` or building the installer website?
- [The reports](#which-helpers-should-the-specialist-tools-share) What distinguishes a failing test from an unreadable run? One is useful data for `./flaky`.
- [Ruby imports](#how-will-we-check-the-remaining-ruby-commands) Would a reverse import inside a rarely used option fail lint?
- [Station Type](#which-command-runs-web-prototypes) Can the editor still stop an earlier preview if the prototype launcher is gone?

## What should lint check?

Before 06a, [the test wrapper](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L313-L335) checked Bumper configuration, tested the rules against examples and scanned source. A Where import violation could stop a macro test or a Flyover capture. [One local pass took 37 seconds](README.md#what-belongs-in-the-lint-command).

**Give Bumper one home.** Run `./lint architecture` for the Swift architecture checks. Run `./lint` for all the rows below. Run architecture checks explicitly. To run both locally use `./lint && ./test`. Neither command reproduces all CI jobs.

| Local checks | CI owner |
| --- | --- |
| `./lint architecture` includes Bumper configuration, rule tests and source lint in that order | [Bumper Bowling](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L133-L157) |
| `./lint architecture` also checks Swift imports against each target’s direct dependencies | [Repository tools](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L81-L113) on the Mac, as an explicit step |
| Guidance links, ShellCheck, SwiftFormat, SF Symbols, string catalogs, attribution report and [Ruby cycles](#how-will-we-check-the-remaining-ruby-commands) | [Lint & Formatting](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L25-L47) |
| `mise exec -- npm run lint` including Python import rules | [Web Checks & Tests](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L48-L66) on GitHub Linux |
| `mise exec -- npm run check --workspaces` for all three Astro sites | [CircleCI web](../../Tools/CI/web_worker.py#L153-L171) |
| [Swift layout](../../Tools/Architecture/swift_layout_lint.py) | [CircleCI iOS builder](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L149-L155) |

Apply the [existing event policy](01-run-every-test.md#how-it-works). Upper PRs run **Lint & Formatting** and the GitHub Linux **Web Checks & Tests** lint step, subject to `NO-CI`. They skip Bumper and the direct Swift import scan. Full CI runs every row. Jobs call the operations they own.

**Keep all three Bumper actions together.** Preserve the full Mac job’s cache settings, evaluation timeout and timings. It needs no new Node or mise setup. Full CI also keeps the existing tests of lint tooling, including `npm run test:lint`. For example, `./lint` checks the committed attribution report. The [generator tests](#what-could-a-macro-decision-accidentally-skip) still run with the host tests.

**Expose both Swift checks hidden in Python tests.** Previously [a layout test](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Architecture/Tests/test_swift_layout_lint.py#L12-L21) scanned the same checkout again. Keep the invalid examples and the builder’s real layout pass. Run [the direct import scan](../../Tools/Architecture/direct_imports.py) and its Swift reader outside the test suite. Keep its shared-source and project parsing tests. An explicit check must fail when its tools are missing. Keep the Mac-specific examples runnable in full CI and the portable tests usable on Linux.

**Check the checkout without preparing a project.** Run the check-only commands from the repository root on a Mac with the pinned tools, `rg` and npm dependencies available. Report the failing command and preserve its status. Allow normal build and tool caches. Never auto-fix files, install the site dependencies, launch a simulator or invoke `./ide` for lint. The [Tuist check](../../.agents/references/targets.md#direct-dependencies-and-type-identity) still runs after generation on the iOS builder. It checks a different dependency graph. Snapshot assignments and RegionKit regeneration also stay with their owners.

## What should a focused request run?

The [backup upgrade driver](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb#L315-L327) verifies one upgraded archive by asking `./test --only` to run a Swift decoder. Before 06a this also started three unrelated checks, including a website build. We [made the Ruby regression suite fail](README.md#which-local-requests-trigger-unrelated-work) in a disposable checkout. The Swift test never started.

**Run the decoder even when the upgrader’s Ruby suite is broken.** Plain `./test` and full CI still check the upgrader. [Q-42 and Q-52](README.md#questions-and-resolutions) change [01’s local shortcuts](01-run-every-test.md#how-it-works). No test request below runs lint or any part of Bumper.

**Keep both results for a real upgrade.** The [backup skill’s handoff](../../.agents/skills/upgrade-where-backup/SKILL.md#handoff) promises a Ruby regression result and a Swift decoder result. That caller must request [the Ruby suite](#what-could-a-macro-decision-accidentally-skip) separately from the upgrade driver. Report both even if one fails. Never infer a regression pass from decoding an archive.

“Full host checks” means the Flyover command test, its viewer units, CreditKit attribution tests, Where backup upgrades, Periscope macros and the Mr Review host runner when present.

| Local request after the change | What runs |
| --- | --- |
| `./test` | All models first, full host checks, units and images |
| `./test --everything` | Full host checks, units and images |
| `./test --all` | Full host checks and units |
| `./test --snapshots` | Images, including the installer fixtures that require Node |
| `./test WhereCoreTests` or `./test --only WhereCoreTests/Suite` | Just those units |
| `./test --snapshots --only-file image-suites.txt` | The image suites listed in this example file |
| `./test PeriscopeMacrosTests` | The Mac macro suite, without a simulator or Node |
| `./test PeriscopeMacrosTests WhereCoreTests` | Both requests, with the simulator used only for Where |

**Mixed selections.** Keep [last-scope precedence](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Testing/Tests/test_xcode_command_contracts.py#L1093-L1146) for positional bundles and broad switches. `--all WhereCoreTests` selects Where. Reversing the order selects the full unit run. Keep explicit host names when the positional scope wins.

**Explicit tests take priority over broad defaults.** `--only` and `--only-file` name iOS tests. Use the following examples with the same suite. [Before 06a](README.md#which-local-requests-trigger-unrelated-work), the second example also started every snapshot.

| Arguments after `./test` | Coverage |
| --- | --- |
| `--everything --only WhereCoreTests/Suite` | The suite alone |
| `--snapshots --only WhereCoreTests/Suite` | The same suite alone. Its name selects the unit scheme. |
| `WhereUITests --only WhereCoreTests/Suite` | All Where UI units plus the named core suite |
| `WhereCoreTests --only WhereCoreTests/Suite` | All of WhereCoreTests once. The whole bundle was explicitly named. |

Combine the bundle names that survived the last scope switch with repeated `--only` arguments and any identifiers in `--only-file`. For example, `WhereUITests --everything --only WhereCoreTests/Suite` requests just the suite. The later broad scope replaced the named bundle.

Accept a single nonempty file. With a file, require all iOS selections to fit one scheme. Reject repeated file arguments and invalid combinations before setup. [Forwarding the original file alone](README.md#which-local-requests-trigger-unrelated-work) loses additional requests. Preserve the [artifact reader’s mapping](#what-happens-to-the-shared-ci-build) on CI.

Keep `--skip-host-tests` for callers that delegate checks. Reject an explicit host request with hosts disabled or a missing host runner before setup. Keep [Mr Review’s smaller schemes](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L297-L312) when present. [Artifact modes](#what-happens-to-the-shared-ci-build) have their own rules.

## What could a macro decision accidentally skip?

[The previous Mac job](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/.github/workflows/ci.yml#L152-L166) requested only `./test --skip-architecture PeriscopeMacrosTests` by name. An environment flag left the Flyover check to CircleCI. Attribution and backups ran inside that macro request. Both are absent from the general Python and Ruby [tool inventory](README.md#which-local-requests-trigger-unrelated-work).

![Before 06a, the Mac job asked for macros and implicitly ran attribution and backup tests. It now requests all three checks by name.](illustrations/host-checks.svg)

**Keep the same job.** Give the three checks [named steps](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L158-L175), in order. The first two already have commands. Use those commands locally as well.

| Check | Independent invocation from the repository root |
| --- | --- |
| CreditKit attribution | `mise exec -- ruby Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb` |
| Where backup upgrades | `mise exec -- ruby Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb` |
| Periscope macros | `python3 -B -m Tools.Apple.macros` |

Keep `TEST_WORKDIR` for macro diagnostics and preserve the job’s failure and artifact handling. Leave the separate optional Mr Review host and Catalyst steps and both unsigned preflights in place. Keep models on [`./tla-check`](../../tla-check).

**Untangle the web checks too.** The [shell test](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) exercises command behavior by building a real viewer shell with a simulated native capture. That build is necessary. Its final npm unit command can run separately. Request both from the local full run using the shell test and `mise exec -- npm run test:unit --workspace stuff-flyover-site`. Keep [the web worker](../../Tools/CI/web_worker.py#L153-L171) running the units once via `--workspaces` and the shell test once. Remove both `FLYOVER_COMMAND_IN_WEB_JOB` and `FLYOVER_UNITS_IN_WEB_JOB` with their callers.

## What belongs in a root command?

[Every independently selectable check should also be independently executable.](README.md#what-can-a-selector-request) A private operation can be a function or an existing command. A new host suite needs one runnable check, a place in the full local run and an explicit CI call. It need not become another public command or required status.

| Owner | Responsibility |
| --- | --- |
| `./lint`, `./test`, `./profile`, `./flaky` | Select this checkout, forward arguments and return the child’s status. Use the short [Flyover launcher](../../flyover) as a precedent. |
| `Tools/lint.py` | Compose checkout checks. `Tools/Architecture` owns the Bumper, import and layout rules. |
| `Tools/run_tests.py` | Implement the public test interface. Resolve the local request, compose named checks and combine results. No Xcode command construction. |
| `Tools/Apple/` | Own the macro suite. Resolve native schemes and filters. Share project, simulator, build and execution mechanics with recording and diagnostic commands. |
| `Tools/Testing/` | Keep the shared [target inventory](../../Tools/Testing/test_targets.py), [group mapping](../../Tools/Testing/grouped_tests.py), [results](../../Tools/Testing/xcode_results.py), [progress](../../Tools/Testing/test_runner.py) and snapshot reports. |
| `Tools/Flyover/` | Select the app, prepare a recording request and validate or discard the output. Keep site generation and publication here. |
| Workflows | Ask for each check they own. Preserve required coverage and prove that the jobs ran. |

**Why a separate caller?** Apple execution already needs the test readers. Putting the new caller inside `Tools.Testing` would introduce a [package cycle](README.md#where-should-the-private-commands-live). With these paths, `Tools.run_tests` and Flyover can both use Apple execution. Apple can use the shared readers. None of those dependencies goes back up.

**Where the wrapper ends.** The [root command guide](../../Tools/README.md#root-commands-and-tools) explains the division of responsibilities. For these four commands the launcher and its Python entry module together form the wrapper. Give the entry module the public arguments, help, defaults and orchestration. Keep parsing and policy in directly tested functions. Use the existing [tooling contract](../../Tools/AGENTS.md#ownership) for other commands.

Apply the same principle when revisiting other root commands. [`./simulator`](../../simulator) and [`./ide`](https://github.com/kyleve/Stuff/blob/49994d97a51af36668af7cd09c48fcbad21b74e1/ide) still contain substantial logic and stay out of this phase. [08](08-affected-checks.md#what-if-a-root-command-changes) treats changes to any root command conservatively, even a five-line launcher.

Use checkout-local Python compatible with system Python 3.9. Keep any shell needed for the raw pipeline beside its owner. Check help and invalid combinations before tool setup. Resolve checkout resources from [the source file](../../Tools/repository.py) and keep caller-relative Flyover output. Preserve stdout, stderr, child status and interruption. No new package install or command framework.

## Which command runs web prototypes?

A prototype starts with a directory. Station Type is a product with [its own npm workspace](../../Web/SubwayMosaic/package.json). Give each a natural entry point and let them share one managed Astro server per project. [The live trial](README.md#can-a-product-share-the-server-without-using-the-prototype-command) kept an editor running across the rename.

| From the repository root with the pinned tools | What it does |
| --- | --- |
| `./web-prototype start Plans/my-experiment/Prototype` | Serve just that example project. Use `status`, `logs` or `stop` with the same directory. |
| `./web-prototype check DIR` or `./web-prototype build DIR` | Check or build one explicit Astro project. |
| `mise exec -- npm run dev -w Web/SubwayMosaic` | Start or reuse Station Type on port 4397. Add `-- --lan` to opt in to phone access. |
| `mise exec -- npm run dev:stop -w Web/SubwayMosaic` | Stop that editor preview. Use `dev:status` and `dev:logs` to inspect it. |
| `mise exec -- npm run check -w Web/SubwayMosaic` | Run the existing editor check. Use [the editor builder](../../Web/SubwayMosaic/README.md#github-pages) for production output. |

**Require exactly one nonempty project argument** for each prototype action. An empty shell variable [can silently select the current directory](README.md#can-a-product-share-the-server-without-using-the-prototype-command). Accept an explicit `.`, caller-relative and absolute paths, including another checkout. Require `astro.config.mjs`. For example, `./web-prototype status Web/SubwayMosaic` and `mise exec -- npm run dev:status -w Web/SubwayMosaic` should report the same server. No site discovery or path classification is needed.

**Keep one server owner.** Rename [the Python implementation](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Tools/Web/prototype.py) to `Tools.Web.astro_project`. The thin `./web-prototype` launcher imports it. The editor’s four npm scripts invoke it directly, supplying the editor directory and the start port. They must work without either root launcher. Preserve loopback by default, explicit LAN access, ownership checks, Astro’s record and log and `.astro/prototype-command.lock`. Point both callers to the actual log on failure.

[Main and #819](README.md#can-we-rename-the-prototype-launcher) use `./prototype build` for browser tests. Pages builds a separate copy. Since [05.1](05.1-installer-and-editor.md#outcome), [browser CI](../../Tools/CI/web_worker.py#L90-L106) and [Pages](../../Tools/Pages/stage.py#L94-L101) both use the dedicated editor builder. Leave those paths intact. [06b](06b-web-tooling.md) will revisit who starts browser tests and who serves temporary inputs.

## Where should recording start?

Before 06a, [Flyover](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Flyover/flyover_export.py#L122-L149) asked [`./test`](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L202-L220) to record. The shell called [Flyover](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Flyover/flyover_apps.py#L63-L83) back to check the method against the same registry. The [daily worker](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Flyover/flyover_ci.py#L55-L84) also invoked `./test --architecture-only`.

![Before 06a, Flyover asked the test wrapper to run the Where recording, then looked up the method again. It now passes the resolved method directly to Apple execution.](illustrations/command-owners.svg)

1. **Flyover selects once.** Keep `./flyover capture` and `./flyover export`. Resolve the [registered app](../../.github/flyover-apps.json) and its single method. Require a fresh destination and explicit valid profiles after applying defaults. Collect revision metadata before staging. Use the Apple device and runtime defaults for both the capture and its metadata.
2. **Apple runs one hosted test.** Check that the method’s bundle belongs to the snapshot inventory. Use [`Flyover-<bundle>`](../../Workspace.swift#L41-L62) with its renderer pins, exact method filter and reference recording disabled. Keep the Xcode version check. A filter on the aggregate scheme alone [still prepared installer fixtures](05-flyover-and-pages.md#execution-record).
3. **Flyover accepts two pieces of evidence.** Require a successful command and validated files for the requested app, profiles and commit. Local export adds the viewer only after validation. Preserve replacement and recovery of earlier output.

Keep a child process for one recording attempt so cancellation covers its writers. A private adapter under `Tools/Flyover` can call the same Apple operation as tests from that child. Replace the [existing runner argument](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Apple/Shared/Flyover/Tools/Tests/flyover_test.sh#L32-L43) and the bridge in one change. Pass only the selected method, preparation state and allowlisted recording settings. Build the test process environment afresh, clearing inherited `FLYOVER_EXPORT_*` and `TEST_RUNNER_FLYOVER_EXPORT_*`. Only the adapter supplies export settings. Keep the backup driver’s independent test configuration intact.

**Neither recording path runs Bumper** under [Q-53](README.md#questions-and-resolutions). Local capture generates through `./ide --no-open`. Daily capture uses the [prepared workspace](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L385-L407) on one unsigned Mac. Keep shared caches disabled.

Keep the existing [retry policy](05-flyover-and-pages.md#what-can-retry). Stop and reap the recording process group before discarding staging or starting another attempt. Only a failed hosted command gets up to two retries per app. Cancellation stops the loop. Invalid output or packing failure fails that app immediately. Preserve successful siblings and the existing controller’s treatment of missing apps.

A new app with an existing snapshot bundle adds an adapter and registration. A new bundle also needs the normal project and workspace declaration. Neither requires a new branch in `./test`.

## What happens to the shared CI build?

CircleCI [builds once](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L478-L515) and runs different parts on other machines. A request for `WhereCoreTests` may have to look up the actual suite names in a grouped test bundle. Picking the smaller local scheme here could lose coverage.

- **Build.** Keep `--build-artifacts` separate from ordinary test execution. A full producer builds `Stuff-iOS-FullTests` and `StuffSnapshotTests` for a generic simulator without booting one. Keep [the manifest](../../Tools/Apple/artifacts.py), identity checks and output paths. Preserve the current producer’s host rules for broad requests, including no backup regression. CircleCI explicitly delegates all host checks. A failed macro run still allows a successful build to finish writing the manifest and must leave the command red.
- **Consume.** `--test-artifacts` runs without generation, rebuilding, models or host checks. Validate the complete request against the manifest before simulator boot. Resolve the artifact’s schemes and translate filters through its [group ownership](../../Tools/Testing/grouped_tests.py). Preserve the [logical names in JUnit](../../.circleci/xcresult_to_junit.py), snapshot enumeration, assignments and [coverage check](../../.circleci/verify_coverage.py). Only an independently verified empty shard may omit execution.
- **Run locally.** Preserve `--no-generate` and `--no-build`, the individual bundle scheme for focused units, grouped full units, and the existing smaller Mr Review schemes. Keep [serial snapshots and pinned render settings](../../.agents/references/targets.md#targets). Normal image runs still use `StuffSnapshotTests`. Filtering a method does not trim the build graph.

The caller selects the work. Pass Apple execution one concrete build, existing workspace run or verified artifact run at a time. A report needs the phase, status, log and any result bundle. **Keep the cause of failure.** For example, a failed test takes precedence over a later broken log pipe. A successful child cannot mask failed logging or a zero-test result. Preserve the [raw diagnostics](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/test#L9-L35), progress, timings, review output, status files and CI markers. Leave the existing report and coverage readers in place.

## Which helpers should the specialist tools share?

[`./profile`](../../profile) and [`./flaky`](../../flaky) both resolve a simulator, generate a workspace and build. The same [simulated test failure](README.md#what-can-a-failed-run-tell-us) stopped profiling and supplied useful evidence for flakiness analysis.

| Outcome | `./profile` | `./flaky` |
| --- | --- | --- |
| Build fails | Stop with the build failure | Stop with the build failure and keep the report |
| Test fails with readable results | Return the failing status and identify the leg | Count the failure and repeat suspects in isolation |
| A report cannot be fully read | Retain best-effort timing summaries after successful execution | Warn on partial evidence. Fail if there are no usable observations |

**Count observations.** The [previous reader](README.md#what-can-a-failed-run-tell-us) could count a skip as a pass. Use actual passes and failures for each test. One failure, one pass and a missing third run means one failure out of two observed, with a warning. A failure and a skip cannot establish a flake.

**Isolated retries.** Two repetitions of one test with a pass and a failure mean one failure in two attempts, even if [Xcode nests the results](README.md#what-can-a-failed-run-tell-us). Count them once. Ignore the parent and summary in that case. A pass and a failure for different parameter values in a single run cannot establish flakiness.

Use a valid summary for the same isolated retry when individual results are unavailable. Discard mismatched or impossible counts with a warning. Preserve [one logical identity for JUnit and timings](../../Tools/Testing/Tests/test_xcode_results.py).

**Protect the last report.** Distinguish zero observations from zero flakes. With only passes or only failures the command can report no flakes. With partial results, warn on stderr and mark the report partial. If no usable test results survive, exit nonzero even with `--no-update`. Never claim success or overwrite `FLAKY_TESTS.md` in that case. Complete the new report before replacing the previous one. `--no-update` never writes the report.

**Share only the mechanics.** Reuse checkout identity, [`./simulator`](../../simulator), [`./ide --no-open`](https://github.com/kyleve/Stuff/blob/49994d97a51af36668af7cd09c48fcbad21b74e1/ide), process invocation and [result traversal](../../Tools/Testing/xcode_results.py). Keep `./profile`’s timing flags, per-execution duration sums, combined build and test under `--tests-only` and separate cold directories under `--ci-shape`. That option no longer models [today’s CI](../../Tools/README.md#native-handoff-on-circleci). Keep `./flaky`’s warm products, repetitions, relaunch policy and scheme override.

Two checkouts called `Stuff` previously [shared the same result path](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/flaky#L96-L118). Follow `./test` and `./profile` by hashing the physical checkout path. Preserve `TEST_WORKDIR` and `PROFILE_WORKDIR` overrides. Use separate private paths per purpose, with clean observations per run. Leave the ambiguous old directory alone. This does not make simultaneous runs on one checkout’s simulator safe.

## How will we check the remaining Ruby commands?

[06](06-region-release.md#outcome) removed the only Ruby cycle we found. A new helper could still conditionally load the command that called it. The problem might surface only on one rarely used option. [Q-27](README.md#questions-and-resolutions) keeps repository-wide literal cycle checks in 06a.

Use [the pinned Ruby’s Prism parser and TSort](README.md#what-can-a-ruby-package-enforce). Run `mise exec -- ruby Tools/Architecture/ruby_imports.rb` locally and in [Lint & Formatting](https://github.com/kyleve/Stuff/blob/39338bebf47b0b0d2fac86980e85782188283977/.github/workflows/ci.yml#L25-L47). This job installs Ruby and runs on upper PRs too.

1. From [`Repository.root`](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Tools/repository.rb), inventory tracked files and unignored additions with null-delimited Git paths. Include `.rb`, `.gemspec`, `Gemfile`, `Fastfile`, `Rakefile` and scripts with Ruby shebangs. Handle empty files. Reject unavailable or linked Ruby inputs and invalid syntax.
2. Inspect calls without executing a source. Include literal `require_relative` in branches and methods, including explicit `Kernel` and `::Kernel` calls. Resolve against the calling file with or without `.rb`. Fail with a location on a computed relative path or a target outside the inventory. Ignore comments, strings and unrelated receivers.
3. Reject self-imports and cycles. Print a real path through the cycle with each caller’s file and line. Make [five fixed test loads](README.md#what-ruby-imports-remain-after-06) relative in [Environments](../../Tools/Environments/Tests), [Icons](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/Tools/Icons/Tests/icon_catalog_test.rb) and [file transactions](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/Tests/file_transaction_test.rb). No exemptions for the old RegionKit code.

[Discovered test files](https://github.com/kyleve/Stuff/blob/c1ea22c0b8de30856af00991df3c94e225c6fdf6/Tools/Testing/tool_tests.rb#L30-L36), [loading the extensionless agent command](https://github.com/kyleve/Stuff/blob/c660aa4f8c3b2cfb0406a49589f6f795316d7340/Tools/Agents/Tests/sync_agents_test.rb#L8-L9) and [the trusted signing controller](https://github.com/kyleve/Stuff/blob/bcdb79e3482ecf9d73ef5be505a166b59ffed485/Tools/InstallerKit/signing_preflight.rb#L23-L24) still use computed `require` or `load`. Preserve those boundaries. The rule cannot prove absence of runtime dependencies. [08](08-affected-checks.md) must still group uncertain consumers.

**Keep this step small.** The current checkout has no gem of its own. A conditional `require 'stuff_signing'` inside a future gem would evade the relative-only check. [The trial](README.md#what-did-the-fastlane-gem-prove) caught it by resolving the gem name too. Add that rule, the public interface and an explicit suite together in [06a.1](06a.1-fastlane-gem.md#which-imports-can-cross-the-boundary). No package conversions or Python ports in 06a itself.

## Steps

Each step should leave working commands. Keep [tool guidance](../../Tools/AGENTS.md), [testing instructions](../../.agents/skills/running-tests/SKILL.md) and [the trial rule](README.md#which-checks-should-survive-a-trial) beside the behavior they govern.

1. **Give lint its own entry point.** Update the [wrapper contract](../../Tools/AGENTS.md#ownership) and [tooling overview](../../Tools/README.md#root-commands-and-tools) for Python entry modules. Compose [the current checks](#what-should-lint-check) in `Tools/lint.py`. Put Bumper and direct imports under `Tools/Architecture`. Fix [the masked scanner error](README.md#what-belongs-in-the-lint-command) by accepting only `rg` exit 1 as no matches. Verify that the Mac job supplies `rg`. Switch the Bumper and import steps and [their guards](../../Tools/CI/Tests/test_ci_workflows.py) together. Retire the duplicate layout scan. Keep existing test and recording callers working through the extracted Bumper operation until their switches. Update [the rule catalog](../../.bumper/RULES.md#direct-imports), [dependency instructions](../../.agents/references/targets.md#direct-dependencies-and-type-identity) and [Swift layout instructions](../../Tools/README.md#swift-layout).
2. **Extract one Apple run.** Start with Where’s hosted method. Pull single-scheme execution out of [`./test`](../../test) under `Tools/Apple`. Keep the old caller for this step. Compare a normal snapshot filter with the isolated capture and test interruptions before adding another caller.
3. **Switch both Flyover callers.** Move local and prepared recording to [the direct handoff](#where-should-recording-start). Remove both Bumper calls from the recording path. Retire `--flyover-record`, the reverse lookup command, its help and old test doubles together. Keep the ordinary smoke case. Update [the recording instructions](../../Tools/README.md#root-commands-and-tools), [native guidance](../../.agents/references/targets.md), [Where examples](../../Apple/Apps/Where/WhereUI/README.md), [Flyover docs](../../Apple/Shared/Flyover/README.md#static-web-export) and [command tests](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh).
4. **Narrow test requests and name every CI check.** Wrap [the package builder](../../Tools/Testing/periscope_macro_package.py) in the macro operation. Move scope decisions to `Tools/run_tests.py`. Migrate [Mac steps](#what-could-a-macro-decision-accidentally-skip), [web checks](../../Tools/CI/Tests/test_web_worker.py), [CircleCI callers](../../.circleci/config.yml), guards and [viewer instructions](../../Web/Flyover/README.md) in the same change. Remove all Bumper calls from `./test`. Replace `./test --architecture-only` with `./lint architecture` and drop `--skip-architecture` everywhere. Migrate [backup verification](../../.agents/skills/upgrade-where-backup/SKILL.md#handoff) to the two explicit calls. Update [root rules](../../AGENTS.md), [test guidance](../../.agents/skills/running-tests/SKILL.md), help and the [root default](../../README.md#getting-started).
5. **Finish the test wrapper.** Move remaining scheme, artifact and diagnostic orchestration to the owners above. Update the fixture’s copied modules alongside each move. Preserve [public command contracts](../../Tools/Testing/Tests/test_xcode_command_contracts.py). Refresh the [command inventory](../../Tools/README.md#testing) and [CI map](../../Tools/README.md#continuous-integration) as each caller moves.
6. **Migrate the two reporting commands.** Move `profile_results.py`, `flaky_results.py` and their two unit test files under `Tools/Apple` and `Tools/Apple/Tests`. Reuse Apple operations from separate profile and flaky commands. Keep the [shared duration contract](../../Tools/AGENTS.md#validation). Recheck discovery. Isolate the flakiness report change from path-only moves.
7. **Enforce Ruby cycles.** Land the executable, five import edits, [rule catalog](../../Tools/README.md), local lint call, [CI invocation and guard](../../Tools/CI/Tests/test_ci_workflows.py) and mutations in `Tools/Architecture/Tests` together. The rule itself needs only [06](06-region-release.md#outcome).
8. **Separate the [two preview callers](#which-command-runs-web-prototypes).** Move the module, launcher, argument checks, diagnostics and [command fixtures](../../Tools/Web/Tests/test_prototype_command.py) together. Wire [the editor scripts](../../Web/SubwayMosaic/package.json) directly to the module. Update [root instructions](../../AGENTS.md), [the command list](../../README.md#project-structure), [tool examples](../../Tools/README.md#browser-prototypes), [local CI instructions](../../Tools/README.md#web-checks-on-circleci), [the planning skill](../../.agents/skills/planning/references/browser-prototypes.md) and [Station Type instructions](../../Web/SubwayMosaic/README.md#run-locally). External scripts must adopt the new name. Keep completed plan records historical. This can land independently on a branch that includes [05.1](05.1-installer-and-editor.md#outcome).

## Acceptance and verification

Run from the checkout root on a Mac with [the pinned tools](../../.mise.toml), Xcode [27.2](../../.xcode-version), LFS references and locked dependencies. Use the [running-tests guidance](../../.agents/skills/running-tests/SKILL.md). Use fresh temporary paths for `$out` in each example. Keep injection trials in disposable copies.

### Can one request succeed or fail on its own?

- **R-01–02, R-15–16.** Run `./lint architecture` without Node and `./lint` without generating a workspace. Verify each [row](#what-should-lint-check) locally and in its current job. Break a Bumper example, a source rule and a direct import separately. Hide `rg`, simulate a scan error and check a clean no-match result. Fail each broken check without running fixes. Verify the Mac example tests and exactly one full layout and direct import scan. Retain Tuist inspection after generation. Keep the six required names, full and upper event coverage, `NO-CI` and distribution rules unchanged.
- **R-02, R-12.** Make Bumper fail. Verify that `./lint` and `./lint architecture` fail, that `./test` and both recording paths never invoke it, and that the failure still reaches full CI. Retired flags and invalid lint scopes fail before setup. Add `lint` to [the public startup test](https://github.com/kyleve/Stuff/blob/7bd894335a50efdc5ac124c0eeb2057cf80a6ff6/Tools/Tests/public_command_contract_test.rb) and check help and all callers.
- **R-02, R-15.** Exercise the [scope table](#what-should-a-focused-request-run) with fake child programs. Compare [the baseline traces](README.md#which-local-requests-trigger-unrelated-work) and the new calls. Mix a named bundle, two `--only` flags and a file. Check the actual filters passed to Xcode, including any response file, for units, snapshots and grouped artifacts. Reject an empty file even with `--only`. Simulate Mr Review both present and absent. Run a real `./test --record never` through every model and both native schemes. Run `./test WhereCoreTests` and `./test PeriscopeMacrosTests` without Node. Check status, counts and diagnostics. Break a different host suite and prove the focused request still works.
- **R-02, R-12.** Rehearse the backup skill with synthetic data. Force its Ruby test to fail. In the [driver’s exact `--only` request](https://github.com/kyleve/Stuff/blob/ac267d5e0b588e67c7599cb9e81fc07844bd482b/.agents/skills/upgrade-where-backup/scripts/upgrade_and_verify.rb#L315-L325), pass `TEST_RUNNER_WHERE_BACKUP_VERIFICATION_CONFIG`. Prove [the decoder](../../Apple/Apps/Where/WhereCore/Tests/BackupServiceTests.swift#L33-L49) actually runs. It is disabled by default. A malformed configuration must fail inside the test. Verify separate results.
- **R-12, R-15–16.** Break attribution, backups and macros separately. Each direct invocation and its CI step must fail. Require the full local command to fail too. Repeat the backup fault with macros absent. Simulate a missing package pin, an empty Swift Testing run after a successful XCTest summary, a bad log path and a failed macro plus successful artifact build. Break a viewer unit and the shell test independently. Require each in local full validation and on the web worker.
- **R-06, R-10, R-12.** Run `./flyover capture --app where --output "$out/where"` with the test wrapper, Node and installer fixture producer unavailable. Check a real capture and its identity. Restore web dependencies for `./flyover export --app where --output "$out/site"` and `bash Apple/Shared/Flyover/Tools/Tests/flyover_test.sh`. Reject an unknown app, bad bundle, missing method and empty capture. Run `./test --only WhereUISnapshotTests/WhereFlyoverWebExportTests --record never` with inherited export variables pointing to a temporary destination. Require [both tests](../../Apple/Apps/Where/WhereUI/SnapshotTests/WhereFlyoverWebExportTests.swift#L11-L48) to complete with no external export files, no `FLYOVER_EXPORT_COMPLETE` marker and unchanged references. The smoke method alone ignores these settings. Simulate two apps, failed commands, bad output and cancellation with a live writer. Verify one setup, fresh attempts, no surviving writer and intact successful siblings.

### Can we still trust the evidence?

- **R-02, R-07, R-16.** Rehearse [the build](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L475-L484), [unit run and enumeration](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L499-L514) and [assigned snapshots](https://github.com/kyleve/Stuff/blob/bf4089dbf289829bc2cc33369c0bf60bfdeacd80/.circleci/config.yml#L566-L591) on one revision. Use the checkout simulator locally. Exercise grouped filters, missing or mismatched products before boot, wrong Xcode, launch failure, zero matches, broken progress, interruption and closed output. Compare raw diagnostics, actual modules and suites with [the expected inventory](../../Tools/README.md#native-handoff-on-circleci), including the empty intake case. A green upper PR alone cannot verify the worker handoff.
- **R-12, R-15.** Run `./profile --tests-only --no-snapshots` and `./flaky --suite-runs 1 --iterations 2 --no-update`. In disposable copies replay build exit 29, test exit 65, usable partial results, only skips and malformed results. Try nested mixed repetitions and a bad retry summary. With updates enabled, force a failed replacement and compare the previous report byte for byte. Check two same-named worktrees under a common temporary home. Logs and derived products must remain separate. Verify report warnings and per-test denominators.
- **R-14.** Run the [Ruby check](#how-will-we-check-the-remaining-ruby-commands) and `mise exec -- python3 -B -m Tools.Testing.tool_tests --group Architecture`. In a miniature checkout exercise guarded, self and three-file cycles, invalid syntax, an unresolved target and a new extensionless Ruby script. Check diagnostics and a valid one-way import. Include comments, misleading strings and another receiver. No signing or release action.
- **R-07, R-15, R-18.** Run `python3 -B -m unittest Tools.Web.Tests.test_prototype Tools.Web.Tests.test_prototype_command`. At the checkout root set `launcher="$PWD/web-prototype"`. From inside a disposable Astro project try no directory, an empty string and two directories. Reject them before launch or writes. Verify `"$launcher" --help`, `"$launcher" check .`, `"$launcher" build .`, both log hints and the exact `web-prototype:` error prefix. The [old assertion](https://github.com/kyleve/Stuff/blob/4b03dcda730edf6fcefa7fd72557b58997d14fcf/Tools/Web/Tests/test_prototype_command.py#L220-L226) accepts either name. Verify the old launcher is absent and check live references and skill links.
- **R-12, R-18.** Start an editor copy with the old launcher on a free loopback port. After the switch, confirm both callers find the same server. Verify the shared lock, port conflict and unrelated process guards. Make both root launchers unavailable in that copy. Use `dev:status`, `dev:logs` and `dev:stop` to inspect and stop only the original server. Confirm its port closed. Use `dev` to start a fresh editor with both launchers still absent. Run the [workspace check](../../Web/SubwayMosaic/package.json). Set `MOSAIC_URL` to the test URL and run [one browser case](../../Web/SubwayMosaic/tests/browser/agencies.spec.ts#L68-L75) in desktop Chromium and phone-sized WebKit. Stop the preview and build the [published path](../../Web/SubwayMosaic/README.md#github-pages) separately.

### What should survive the change?

- **R-06–07, R-12, R-14–16.** Compare `mise exec -- python3 -B -m Tools.Testing.tool_tests --list` before and after by case and file, accounting for moves and deliberate replacements. Run both languages without `--list`, `python3 -B -m Tools.Testing.run_unittests .circleci/Tests`, `./snapshot-shards check`, `mise exec -- npm run lint` and `mise exec -- npm run test:lint`. Exercise the workflow and web worker guards with a removed call and a masked failure. Verify group membership and Python import coverage after staging moves.
- Check help, malformed input and signal handling at public boundaries with minimal `PATH` and an unrelated working directory containing spaces and Unicode. Run `./shellcheck`, `./sync-agents`, `./sync-agents --check` and `git diff --check`. Record actual hosted coverage and limits on the reviewed revision.
- Keep focused tests of the decisions, representative command failures and real integration boundaries. Retire the temporary trace matrix, timing probes and duplicate failure runs after demonstrating that lasting checks catch the same regression. Never count a plan rehearsal as acceptance of new code.

## Recovery

On failure or interruption stop and reap children first. Keep logs, the last published Flyover directory and the prior report. Retry with fresh staging. Never reuse an unverified manifest. Rebuild and consume artifacts from the same checkout revision. Keep [the existing simulator and cache ownership rules](../../Tools/AGENTS.md#mutations). Revert both sides of a changed interface together if a step cannot be completed. Never rerun the daily publisher to diagnose a local failure.

## User stories and requirements

[US-01](README.md#user-stories) needs predictable scopes and coverage (R-01–02, R-15–16). US-02 needs an independent recorder (R-06–07, R-15). US-03 needs testable command owners and visible imports (R-12, R-14–15). US-02 and US-03 need managed previews independent of production builds (R-18). Keep US-04’s daily capture guarantees (R-10). See [shared requirements](README.md#requirements), [Q-03, Q-08–09, Q-27, Q-41–42 and Q-51–58](README.md#questions-and-resolutions).

## Not required and explicitly avoided

Keep [X-01–03](README.md#not-required-and-explicitly-avoided) and [the event policy](01-run-every-test.md#how-it-works). No automatic skips, new jobs, provider move, live signing, publication, settings change or new app. Keep the current signing, host and tool implementations until their [separate migrations](README.md#where-should-ruby-stop). [07](07-circleci-macos.md) evaluates layouts. [07a](07a-ci-migration.md) migrates them. [08](08-affected-checks.md) can use the independent operations after they exist.

## Decisions and revisions

December 26, 2026. The owner requested refinement and discussion of [the outline](https://github.com/kyleve/Stuff/blob/40379338fdb9f6f5a8de27a23e9157b416749160/Plans/2026-12-23-repository-boundaries/06a-command-ownership.md) before implementation. [Q-42](README.md#questions-and-resolutions) narrows focused requests. [Q-51](README.md#questions-and-resolutions) protects the last flakiness report. [Q-52–53](README.md#questions-and-resolutions) move Bumper entirely into lint and remove it from both recording paths. [Q-55](README.md#questions-and-resolutions) names the web launcher. The initial plan changed its name in the editor instructions too. After [Q-56–58](README.md#questions-and-resolutions), the editor instead calls the shared manager through npm. The remaining web work belongs to [06b](06b-web-tooling.md). The proposed module placement follows [the layout comparison](README.md#where-should-the-private-commands-live).

December 26. [Q-27 and Q-60–61](README.md#questions-and-resolutions) keep the literal check here and split the migration by owner. The Ruby commands and suite names above describe the state at the end of 06a. [06a.3](06a.3-python-tools.md) later changes the host callers and [06a.5](06a.5-ruby-scope.md) retires general Ruby test discovery. Keep the results through each move.

[05’s reservation model](README.md#can-a-retry-start-the-same-capture-twice) concerns overlapping workflow starts. Neither reservation nor the single-worker schedule changes here. Check the local ordering risk directly. Interrupt a live writer and prove it stops before the next attempt. No new model is needed for this change.

## Progress and execution record

[Discovery](README.md#which-local-requests-trigger-unrelated-work) covers the current command and simulated failures. The [managed preview trial](README.md#can-a-product-share-the-server-without-using-the-prototype-command) used a disposable copy. The [#820](https://github.com/kyleve/Stuff/pull/820) feedback check at 03:22 UTC on December 27 found no comments, reviews or threads at [`40379338f`](https://github.com/kyleve/Stuff/commit/40379338fdb9f6f5a8de27a23e9157b416749160). The [migration review](README.md#reviewing-the-ruby-boundary) rechecked the scope. No new PR feedback at `7bd894335` as of 04:07 UTC on December 27.

December 27, 2026. The owner requested execution of 06a on [#820](https://github.com/kyleve/Stuff/pull/820) at [`4b03dcda7`](https://github.com/kyleve/Stuff/commit/4b03dcda730edf6fcefa7fd72557b58997d14fcf). Both stack members were mergeable with no comments, reviews or threads at 04:17 UTC. `mise exec -- python3 -B -m Tools.Testing.tool_tests --list` found 833 cases before the split.

**1. Lint.** [The prior Mac job](https://github.com/kyleve/Stuff/actions/runs/52054808482/job/160954014858) reported success after six missing `rg` errors. Pinned the existing dependency through mise, regenerated attribution and verified scanner exits 1, 2 and 127. `./lint` passed including three Astro checks. `./lint architecture` passed without Node, including 36 Bumper examples and direct imports. A broken example, source rule and missing declaration each failed in a disposable checkout. Both lint modes returned an injected Bumper status 43. Architecture, workflow, Xcode and public command checks passed (4 + 51 + 2).

**2. Apple output.** The [one-scheme pipeline](../../Tools/Apple/test_output.sh) returns the first failure, including an empty selection reported directly by the progress reader. With the same simulated method, the ordinary request used `StuffSnapshotTests` and the recording used `Flyover-ExampleSnapshotTests`. Each passed one filter. Only the recording exported settings. ShellCheck, Python lint and all 51 progress and Xcode contract cases passed, including SIGINT and closed output.

**3. Recording.** Removed both calls back into `./test`. The recording child stays in the process group Flyover owns. Killing only the public caller stopped both a simulated Xcode process and a live descendant. The 96 Flyover cases covered two apps, retries, malformed captures, packaging and successful siblings. The shell test caught a missing Apple import in its copied checkout. The updated copy, real viewer shell, 17 viewer units and 39 Xcode cases passed. An isolated checkout without `./test`, Node or the fixture producers built Where’s dedicated scheme and began recording.

**4. Test selection.** The isolated Where capture finished with 452 images across 226 states and two profiles. A normal run of both hosted methods with stale export settings produced no export or marker. Without Node, `./test WhereCoreTests` had 1,027 passes and two intentional skips. `./test PeriscopeMacrosTests` passed 28 tests. The backup driver verified a synthetic v11 to v12 upgrade despite a deliberate Ruby regression. A malformed verification input failed in the Swift decoder (exit 65). The unmodified Ruby suite passed all 37 cases.

The 59 scope, Xcode and workflow cases, CircleCI tools, shell, guidance, public startup, viewer and attribution checks passed. Injecting a different failure into each of the five independent host commands failed both the full local run and the corresponding Mac or web step. Snapshots stayed independent. Mixed unit and image requests preserved every identifier in the response files.

**5. Native execution.** The real local export completed with its viewer and all 452 images. The default run passed all 13 model specifications, the host checks and the unit scheme (3,313 passes, five expected failures, two opt-in skips). Replaying both raw logs with the corrected progress reader recovered one Where completion and two full-suite completions that had followed an interleaved timestamp.

Moved the [manifest](../../Tools/Apple/artifacts.py) out of CircleCI so the Apple commands can carry verified paths and grouped ownership through boot. Kept the Linux verifier independent of Xcode. Review caught an incompatible fallback for a named grouped binary and a stale manifest after a failed rebuild. Rehearsals rejected both cases, mismatched metadata and invalid ownership before boot. Closed pipes preserved injected exits 47 and 65. A live writer left by a successful leader was stopped before returning. Nine repeated rounds passed for Ctrl-C, wrapper-only termination, closed output and recording cancellation after accounting for a transient macOS process-group exit race. The 82 command and reader cases, 21 CircleCI cases, 96 Flyover cases, viewer shell, ShellCheck and Python lint passed.

**6. Report ownership.** Moved the two report readers and their tests without behavior changes. All eight original reader cases remained discoverable. The Apple group (15), both command contracts and Python lint passed.

**6. Profiling.** The root launcher now delegates to [the Apple profiler](../../Tools/Apple/profile.py). Six fixture combinations exercised shared and separate builds, combined build and test, and each omission. Build exit 29 and test exit 65 stopped the appropriate leg. Malformed timing data after success warned and preserved the wall report. The 51 command and report cases and public startup checks passed.

**6. Observed results.** `./profile --tests-only --no-snapshots` completed in 372.92 seconds of combined build and test time. `./flaky --suite-runs 1 --iterations 2 --no-update` counted 3,313 passing tests, excluding two skips and five expected failures. With an invalid temporary backup input it retried only [the decoder](../../Apple/Apps/Where/WhereCore/Tests/BackupServiceTests.swift#L33-L49). Xcode reported one failed parent and two failed repetitions. [The reader](../../Tools/Apple/flaky_results.py) counted two failed retries. Neither run reported a flake or changed `FLAKY_TESTS.md`.

Replayed missing, unreadable, partial, all-pass, all-fail, contradictory and nested results with and without updates. A rejected replacement left the previous bytes intact. Two checkouts named `Stuff` kept all six work directories distinct. Review caught a real suite named like its bundle (`BroadwayCatalogTests`), stale profiling JSON, malformed result identities and incomplete repetitions. Reruns and JUnit now agree on that suite. The Apple, reporting, command, CircleCI and public contract suites passed.

**7. Ruby imports.** [The Prism check](https://github.com/kyleve/Stuff/blob/d545c1143146b9f1add3c09f636c60b48d373164/Tools/Architecture/ruby_imports.rb) accepted 48 Ruby files and 50 relative imports. Five mutation tests covered guarded, explicit and self calls, cycles, missing or linked inputs, syntax errors and a new extensionless command. The three affected groups passed 49 tests. All 13 workflow tests passed. Removing the step, masking its failure or setting `continue-on-error` tripped the workflow guard. Dynamic `require` and `load` still need their owning tests.

**8. Web callers.** Both [`./web-prototype`](../../web-prototype) and [the editor workspace](../../Web/SubwayMosaic/README.md#run-locally) recognized the old server’s PID and respected the same lock. With both launchers absent from a disposable checkout, npm read status and logs, stopped the old server and started a new one on 4397. Desktop Chromium and phone-sized WebKit passed the same station-template case. Both ports closed after their respective stops.

The 34 manager and command tests passed. From a disposable Astro directory, help and invalid requests needed no project writes. Checked the exact error prefix, both log hints, occupied port, explicit `check .` and `build .`. A separate [production build](../../Tools/SubwayMosaic/site.py) prepared 16 files for `/Stuff/subway-tile/`. Verified the live guidance and launcher references. No alias remains. Historical evidence now points at the source used for the experiments.

**Review · Build handoff.** [The Apple manifest reader](../../Tools/Apple/artifacts.py) now validates the grouped owners for unfiltered workers as well as reruns. It carries the same owners into failure reports. In a disposable checkout both real products and 153 suite owners resolved. Eight damaged manifests, including swapped schemes, a linked file and a missing map, failed before the simulator. Rebuilding an older valid output retires the stale manifest. The [command test](../../Tools/Testing/Tests/test_xcode_command_contracts.py) confirmed a foreign file stayed byte-identical.

**Review · Lifetimes.** Moved lint onto [the same foreground runner](../../Tools/process_group.py) and kept Flyover’s existing group around each whole attempt. Both a cooperative fake compiler and one ignoring termination had stopped when `./lint` returned. Fifteen leaders exited with status 29 while leaving a writer. Each writer was gone when its caller regained control. A focused [Bumper check](../../Tools/Architecture/Tests/test_lint.py) observed all three operations and the failing status. Rechecked permissions on existing test and profile directories.

**Review · Retry counts.** In a disposable Xcode scheme, a Swift test with two different arguments failed for one and passed for the other. Xcode numbered the retries separately under each argument. With duplicate inputs it reported each number twice. [The result reader](../../Tools/Testing/xcode_results.py) now groups those inputs by retry number. Replaying all three real cases (distinct, repeated and single inputs) counted two failed retries each and no flakes. Incomplete input groups fall back to the parent. The [public command test](../../Tools/Testing/Tests/test_xcode_command_contracts.py) combines observed failures and passes with an unreadable run, verifies the denominator and checks the warning in the saved report.

**Review · Unnumbered repetitions.** A single argument can carry two readable repetitions without identifiers. Preserved [that case](../../Tools/Apple/Tests/test_flaky_results.py) alongside the three numbered Xcode examples. The mixed pair counts as one failure in two attempts. Combining different inputs still requires matching retry numbers.

**Review · Interrupted writers.** If the caller still cannot confirm shutdown after sending a kill signal, cleanup and a second capture would both race a possible writer. The [worker](../../Tools/Flyover/flyover_ci.py) now stops and identifies the retained directory. A simulated failure to stop returned 1, or 130 and 143 on cancellation. The local export kept its old viewer. In the two-app [worker test](../../Tools/Flyover/Tests/test_flyover_ci.py) only the first app started and nothing was published.

### Final verification

**Shared build.** Rehearsed the CircleCI handoff locally at [`e0825b6c4`](https://github.com/kyleve/Stuff/commit/e0825b6c49d1a1c6db2d56ed995a00034342ca9a) with Xcode 27.2. Generated once, checked Swift layout and implicit dependencies, and built both schemes without booting a simulator. The unit worker and four snapshot assignments consumed those exact products serially on the checkout simulator. JUnit and the coverage verifier agreed.

| Worker | Assigned bundles or suites | Test results |
| --- | ---: | ---: |
| Units | 24 | 3,320 including two opt-in skips and five expected failures |
| Snapshots 1 | 37 | 39 |
| Snapshots 2 | 21 | 25 |
| Snapshots 3 | 27 | 29 |
| Intake | 0 | 0 |

Xcode’s enumeration matched all 85 assigned suites. Removing the intake report from a copy made verification fail. Restoring it passed. The 93 snapshot tests covered 1,146 images with `--record never`. All passed the existing comparisons. The review report found raw pixel differences in 327 images. Of those, 21 had a maximum channel difference of at least 128 on a 0–255 scale. We ran the six suites containing those 21 images with the previous launcher at [`4b03dcda7`](https://github.com/kyleve/Stuff/commit/4b03dcda730edf6fcefa7fd72557b58997d14fcf), using `--review --record never`. Across its 97 captures, the same 21 references had identical changed-pixel counts, bounding boxes and maximum channel differences. Neither run wrote references.

**Commands and checks.** At [`7422e6d81`](https://github.com/kyleve/Stuff/commit/7422e6d817edc9e7d348d264485999701bf22f99), `./lint`, `npm run test:lint` through mise, `./sync-agents --check`, `./snapshot-shards check` and `git diff --check` passed. Replayed the real Xcode output through `./flaky`. Changing one retry from failed to passed in a copy reported exactly one flake. The two final fixes cover missing repetition numbers and unconfirmed shutdown. The native rehearsal preceded those fixes.

Compared the inventory by file and test ID. The tool suites passed 712 Python and 145 Ruby tests, up from 693 and 140. Seven artifact cases moved from CircleCI. The four profile tests moved with their reader. The flakiness cases now exercise observed counts and report replacement. Two checkout scans became explicit lint checks. The remaining changes cover command decisions, process failure, product identity, Ruby imports and preview startup. The separate CircleCI suite passed 21 tests and the installed InstallerKit catalog passed 10. The probes and sample second app stayed in disposable checkouts.

**Limits.** The runs above used a local Mac. No signing, release, Pages deployment, hosted daily recording, physical-device or LAN test ran.

**Hosted checks.** [The upper-stack run](https://github.com/kyleve/Stuff/actions/runs/52068543862) at [`fa1aaae41`](https://github.com/kyleve/Stuff/commit/fa1aaae41f5a64d7c4c042c8c0db1284d51fe3a6) passed Lint & Formatting and the lint portion of Web Checks & Tests. [Plan distribution](https://github.com/kyleve/Stuff/actions/runs/52068540153) also passed. The [Mac log](https://github.com/kyleve/Stuff/actions/runs/52068543862/job/160997768695) confirmed 48 Ruby files, 50 relative imports and a successful SF Symbol scan with no missing commands. Seven jobs skipped under the existing policy. Full hosted validation applies on bottom PRs and `main`.

## Refinement trigger and resume point

Delivered on [#820](https://github.com/kyleve/Stuff/pull/820). The next planned discussion is [06a.1 · The Fastlane gem](06a.1-fastlane-gem.md#refinement-trigger-and-resume-point). [06b · Web tooling](06b-web-tooling.md#refinement-trigger-and-resume-point) can proceed independently. Both await refinement and separate authorization. The [YAML question](README.md#questions-and-resolutions) stays in 06a.4.

## Outcome

[Phase 06a](https://github.com/kyleve/Stuff/compare/4b03dcda730edf6fcefa7fd72557b58997d14fcf...7422e6d817edc9e7d348d264485999701bf22f99) is available for review in [#820](https://github.com/kyleve/Stuff/pull/820). The root launchers delegate to their owners. Use `./lint` for source checks and `./test` for all models, host checks and native tests. A named request reaches just the requested tests. Flyover records through Apple tooling, and Station Type has its own managed preview commands. The [verification](#final-verification) and [review](README.md#reviewing-the-command-delivery) cover the changed behavior and the limits of the upper stack. No automatic test selection was enabled.
