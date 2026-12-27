# 06a · Make root commands thin and checks independently runnable

- Status: outline
- Depends on: [01 · Full validation and explicit scopes](01-run-every-test.md), [05 · Hosted Flyover recording](05-flyover-and-pages.md), [06 · Build RegionKit’s catalog and outlines in Python](06-region-release.md) for Ruby lint only.
- Shared context: [Overview](README.md), [STU-407](https://linear.app/kve/issue/STU-407)

## Summary

One command that looks like a macro test also runs two unrelated Ruby suites, so skipping it could hide a broken backup upgrade.

1. **Keep `./test` as a thin public wrapper.** Delegate to private commands for models, architecture, host checks and native tests. Preserve full runs and explicit scopes. Decide what else a named bundle should run during refinement.
2. **Let Flyover request a recording directly.** Testing and recording share Apple execution. Only Flyover decides what to export.
3. **Give specialist tools a platform owner.** Start with `./profile` and `./flaky`. Share setup where it prevents mistakes and preserve each tool’s interpretation of a failed test.
4. **Check literal Ruby imports across the repository.** Catch cycles even when a command loads a helper only for a rarely used option.

## What could a macro decision accidentally skip?

Today `./test --skip-architecture PeriscopeMacrosTests` starts **four top-level checks** locally. It runs the Flyover command test, CreditKit attribution, Where backup upgrades and Periscope macros. The flag switches off Bumper’s architecture checks.

The [GitHub Mac host step](../../.github/workflows/ci.yml) uses the same arguments with `FLYOVER_COMMAND_IN_WEB_JOB=true`. The [CircleCI web job](../../.circleci/config.yml) runs the Flyover command test, leaving **three checks in the GitHub step**. Only Periscope macros appear in the arguments.

![The Mac step currently asks for macros and implicitly runs attribution and backup tests. The proposal names all three checks on the same Mac.](illustrations/host-checks.svg)

In a [local replay](README.md#what-did-the-command-traces-show), breaking the backup check stopped the macro invocation before the macro tests started. A future selector that dropped that invocation would lose the only backup check in this step.

The [Flyover command test](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) builds the website shell, simulates capture and runs the viewer unit tests. That’s how a local macro request can end up needing Node. The [web worker](../../Tools/CI/web_worker.py) already runs those units across the workspaces, so it asks the command test to omit that part.

**Keep all four in plain `./test` and full CI.** Have CI request attribution, backup upgrades and macros explicitly on the same Mac. The private backup command can run and report a failure on its own. Keep the Flyover command test and viewer units on the web worker. Keep the separate Mr Review host run when present.

**Decide the focused shortcut in 06a.** [Q-42](README.md#questions-and-resolutions) stays open. Keeping the current local grouping catches a broken backup before the requested macros start and keeps Node as a prerequisite. Running only the named bundle and its prerequisites could pass locally with that same backup bug. Plain `./test` and full CI would catch it either way.

## What belongs in a root command?

[Every independently selectable check should also be independently executable.](README.md#what-can-a-selector-request) A private command is an operation the repository can invoke and test directly. It does not need a new root script or a separate CI job.

| Owner | Responsibility |
| --- | --- |
| Public wrapper | Keep public arguments, help and defaults. Validate usage before setup. Delegate and return the result. |
| Private command | Decide what the request means and what counts as success. Compose the checks for a local scope or request one check directly. |
| Apple execution | Generate the workspace when needed, resolve the scheme and filters, acquire the checkout’s simulator, build or reuse artifacts, run the requested tests and return results and diagnostics. |
| CI job | Request the checks it owns. Reuse preparation and reconcile the results with the expected checks. |

Keep the existing [tooling contract](../../Tools/AGENTS.md#ownership) for startup, output streams, status and interruption. Apply this split when another shell wrapper starts deciding policy for several callers. A short launcher like [`./prototype`](../../prototype) already delegates to its owner.

## Where should recording start?

Today [Flyover](../../Tools/Flyover/flyover_export.py) asks [`./test`](../../test) to record. That script calls [Flyover](../../Tools/Flyover/flyover_apps.py) back to validate the registered method. The [daily worker](../../Tools/Flyover/flyover_ci.py) also calls `./test --architecture-only` once before the loop.

Keep `./flyover capture` and `./flyover export`. Let Flyover resolve the registered app and method, prepare export settings and validate the output. Ask the shared Apple runner to verify bundle membership and run the one method in the [dedicated scheme](../../Workspace.swift). The daily worker can call the private architecture check once and reuse setup across apps. Replace the internal `./test --flyover-record` bridge, its callers and the corresponding help and instructions together.

A filter alone still builds the aggregate scheme. In [05’s clean capture](05-flyover-and-pages.md#execution-record) that path failed preparing an unrelated installer fixture. Keep ordinary snapshot smoke coverage, ignore inherited export settings during tests and disable reference recording during export. Preserve cancellation, the one-Mac loop and [per-app retries](05-flyover-and-pages.md#what-can-retry).

## Which helpers should the specialist tools share?

[`./profile`](../../profile) stops on a failed test. [`./flaky`](../../flaky) needs that observation to compare failures with passes. Both need reliable build results and already share [Xcode result parsing](../../Tools/Testing/xcode_results.py). Keep timing, repetition and reporting with the respective commands.

Two worktrees named `Stuff` currently share `./flaky` output because it uses just the directory name. Starting a second run can clear the first run’s results. Use the full checkout identity as `./test` and `./profile` already do. Keep workspaces for distinct purposes separate.

Start with private Apple implementations under `Tools/Apple/` alongside [`Tools/Web/`](../../Tools/Web). Keep root launchers for existing users and automation. Confirm [test discovery](../../Tools/repository.py) and [import checks](../../.importlinter) still cover the moved code. Choose the exact paths after tracing the callers. No repository-wide move or new command framework is needed.

## How will we check the remaining Ruby commands?

[06](06-region-release.md) removes the only Ruby cycle we found. [The owner chose](README.md#questions-and-resolutions) to keep the **repository-wide** check here. Suppose a command loads a helper, and one option in that helper loads the command again. Lint should flag that cycle even when no test exercises the option.

Use [the Prism and TSort trial](README.md#what-can-a-ruby-package-enforce) with the pinned Ruby. Add `Tools/Architecture/ruby_imports.rb` alongside [the Python check](../../Tools/Architecture/python_imports.py). Read tracked and unignored new files from the [checkout root](../../Tools/repository.rb). Include `.rb`, `.gemspec`, `Gemfile`, `Fastfile`, `Rakefile` and scripts with Ruby shebangs. Resolve literal `require_relative` calls, including guarded calls, `Kernel` receivers and paths with or without `.rb`. Report cycles and self-imports with file and line numbers. Reject invalid syntax and missing or unresolved relative targets.

Make five fixed test imports relative in [Environments](../../Tools/Environments/Tests), [Icons](../../Tools/Icons/Tests/icon_catalog_test.rb) and [the transaction tests](../../Tools/Tests/file_transaction_test.rb). Recheck the three computed loads in the [test runner](../../Tools/Testing/tool_tests.rb), [agent test](../../Tools/Agents/Tests/sync_agents_test.rb) and [signing controller](../../Tools/InstallerKit/signing_preflight.rb). Record what remains invisible. This check covers literal file imports. [08](08-affected-checks.md) still needs to group uncertain consumers.

## Review focus

- [The Mac step](#what-could-a-macro-decision-accidentally-skip) Can the backup regression still fail the job if no macro tests are requested?
- [Flyover](#where-should-recording-start) Can a new app record without adding a branch to `./test` or dragging installer fixtures into its build?
- [The two reports](#which-helpers-should-the-specialist-tools-share) Would sharing an exit policy turn a failed profile green or prevent a flakiness report?
- [Ruby imports](#how-will-we-check-the-remaining-ruby-commands) Would a new helper that conditionally imports its caller fail lint? Such a cycle can stay dormant in ordinary tests.

## Refinement trigger and resume point

The Apple command work can use 01 and 05 alone. Enable the repository-wide check after [06](06-region-release.md) removes the existing cycle. No temporary exemption is needed. Before marking 06a ready, trace the callers of named bundles, compare the two local behaviors above and resolve [Q-42](README.md#questions-and-resolutions) with the owner. Start the extraction with a Where recording, then separate the host checks and apply the useful pieces to profiling and flakiness detection.

- Run a real capture without the root test wrapper, Node or the installer fixture producer. Reject an unregistered or missing method and an empty capture. Check that interrupting the process leaves no writer behind.
- Compare plain `./test` and full CI against the current inventory, including the viewer units. Check focused runs against the agreed scope. Trace `--build-artifacts` through `--test-artifacts`, snapshot enumeration and shard results.
- Update the [workflow test](../../Tools/CI/Tests/test_ci_workflows.py) that requires the macro invocation and its environment flag. Check the three host requests and the [web worker’s coverage](../../Tools/CI/Tests/test_web_worker.py). Break the backup test with macros absent. Require a visible failure both alone and in the full run. A macro invocation that reports zero tests must still fail.
- Replay one failing test through both reporting tools and a failed build through each. Start two same-named worktrees and verify that each retains its own results. Compare discovered tool tests before and after any move.
- Land the Ruby rule with [its catalog](../../Tools/README.md), mutation tests in `Tools/Architecture/Tests`, the [Lint & Formatting job](../../.github/workflows/ci.yml#L24-L42) that already installs Ruby and [workflow guard](../../Tools/CI/Tests/test_ci_workflows.py). Inject a guarded cycle, a self-import and a three-file cycle. Accept a one-way dependency and ignore comments and strings. Check that ordinary discovery runs the tests.

Use [the trial rule](README.md#which-checks-should-survive-a-trial) to keep lasting coverage small. Keep the existing providers and run-all policy. [07](07-circleci-macos.md) compares ways to group the checks. [07a](07a-ci-migration.md) migrates the agreed jobs. [08](08-affected-checks.md) can estimate savings independently. No test or capture selection starts here.

[US-01–03](README.md#user-stories) and [R-02, R-06–07, R-10, R-12, R-14, R-15–16](README.md#requirements) apply. Respect [X-01–03](README.md#not-required-and-explicitly-avoided). See [Q-03, Q-08–09, Q-27 and Q-41–42](README.md#questions-and-resolutions).
