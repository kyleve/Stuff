# Repository boundaries and test coverage

**Run everything now. Prove the first boundary in InstallerKit.** A site test today starts Python inside the checkout, and an iOS test builds that site. In a disposable copy we could remove the checkout from the renderer, run the four Node tests from prepared data and reproduce the same 12 WebKit pages, byte for byte. [That handoff](03-installer-handoff.md) is the first proposed change after this base.

There is a reason to do this before buying a scheduler. Changing one Flyover color broke a [temporary installer reader on the target branch](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped). Changing a real Swift fixture broke a Flyover website test. [Turbo missed both](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency) until we provided the missing inputs. A skipped test cannot tell us what it was about to read.

- [01 · Run every test](01-run-every-test.md) describes the behavior that changes in this PR.
- [02 · Test module boundaries](02-boundary-trials.md) links the [inventory](inventory.md), [reproduction steps](experiments.md) and [tool comparison](research.md).
- [The follow-ups](#execution-order-and-planning-horizon) are proposals. This PR is the **unmerged base** of the new stack.

## Planning checkpoint

December 25, 2026. At the owner’s request, this base incorporates [main at `3e223343a`](https://github.com/kyleve/Stuff/commit/3e223343afbcef56e9cabac7b5902b62820598c4). The eight summaries describe the two completed phases and six proposals as they stood on [#819](https://github.com/kyleve/Stuff/pull/819). See [#820](https://github.com/kyleve/Stuff/pull/820) for subsequent decisions, deliveries and the next planning step.

### Original scope of the base

Updated December 23, 2026 against `04ee60039`. The owner requested the reset, research and disposable prototypes as the unmerged foundation of a new stack. This series follows [STU-407](https://linear.app/kve/issue/STU-407), [the earlier ownership plan](../2026-12-22-repository-ownership/README.md) and [#814](https://github.com/kyleve/Stuff/pull/814). [#818](https://github.com/kyleve/Stuff/pull/818) at `56df6b148` moves the shipping host into `App/` and groups tool code under `Sources/` beside `Tests/`. Evaluate those conventions independently. No authorization to land this change, implement the proposed reorganizations or switch selection on.

[PR #819](https://github.com/kyleve/Stuff/pull/819) is the open stack base on `main`. [01](01-run-every-test.md#hosted-verification) and [02](02-boundary-trials.md#progress-and-execution-record) are complete. The owner chose [03](03-installer-handoff.md#refinement-trigger-and-resume-point) for the next planning horizon. Leave it as an outline until requested. Start by inventorying active callers under [Q-10](#questions-and-resolutions). No implementation of the outlines is authorized.

## User stories

| ID | Who needs what |
| --- | --- |
| US-01 | A contributor can use a small explicit local scope, then rely on complete coverage when a PR reaches the bottom of a stack. |
| US-02 | An app or site maintainer can identify the producer, consumers, tests and release path of an output before changing it. |
| US-03 | A tools maintainer can add a package and prove its dependencies with its real runner, without teaching a classifier another language. |

## Requirements

| ID | Required result | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | Delete automatic test selection, reuse and skipped-work evidence. Validate every ordinary bottom PR and main push including documentation. Keep basic upper checks and the explicit PR opt-out. | US-01 | [01](01-run-every-test.md) |
| R-02 | Plain `./test` checks every model and runs host, architecture, unit and snapshot tests. Retain explicit scopes and artifact execution. | US-01 | [01](01-run-every-test.md) |
| R-03 | Keep signed publication separate. Plan an archive for every eligible app on main. Keep the existing validation providers in this step. | US-02 | [01](01-run-every-test.md) |
| R-04 | Inventory languages, products and responsibilities, including generators, checks, shared data, tools and publication. Compare real repositories and build tools. | US-02, US-03 | [02](02-boundary-trials.md) |
| R-05 | Try local Python and Ruby packages and reproduce the missing stylesheet reader. Explain what simpler structure can prevent and where full coverage must remain. | US-03 | [02](02-boundary-trials.md) |
| R-06 | Design explicit boundaries for developer tooling, InstallerKit, Flyover and RegionKit. Plan moving the remaining Mac jobs to CircleCI and eventual test selection. | US-01–03 | [02](02-boundary-trials.md), [03–08](#execution-order-and-planning-horizon) |
| R-07 | Design for a small pinned bootstrap, an installer handoff first, then whole bundles, workspaces and package suites with uncertain consumers kept together. | US-01–03 | [03](03-installer-handoff.md), [04](04-tools-and-delivery.md), [08](08-affected-checks.md) |

## Not required and explicitly avoided

| ID | Boundary | Reason |
| --- | --- | --- |
| X-01 | No new skip decisions, production package conversions or repository moves in the base. | Assess them independently of the reset. |
| X-02 | No live signing, credentials, publication, branch protection edits or merges during verification. | Validation is independent of release authority. |
| X-03 | No requirement to retain old selector APIs, directory names or both tool languages. | Compatibility with the selector constrained #814. |

## Discovery

The former archive planner imported test selection. Test setup, native builds, web assignments and result verification all had their own views of what should run. Even a selected installer test could see old HTML through a separate input cache. The reset deletes those decisions, renders the fixture fresh and keeps the independent checks of what actually ran.

[The earlier investigation](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/LESSONS.md) needed only 45 lines to walk a graph and check for cycles. Inferring its edges took most of the work. [The inventory](inventory.md#what-is-actually-tangled) shows what deletion alone accomplished. The 15-file Python cycle disappeared. The installer writer and planner still refer to each other. [#818](https://github.com/kyleve/Stuff/pull/818) breaks the RegionKit Ruby cycle, but its moves leave the Python cycles intact. Preserve useful moves separately, especially the shipping `App/` convention and the single-direction RegionKit launcher. Avoid a wholesale merge across deleted code.

## Shared decisions

Use two views of the same system. **Source dependencies** describe who can import what. **Build inputs** include everything actually supplied to produce or validate an output. A command can import nothing from another package and still use its generated data.

| Responsibility | Proposed owner and allowed direction |
| --- | --- |
| Values and formats | Pure libraries define identifiers, file formats and validation. No checkout search, deployment calls, secrets or test imports. |
| Products and producers | Swift targets, sites and private tool packages depend on those definitions. A producer accepts named inputs and emits a complete output. Runtime code consumes data without importing its generator. |
| Integration | Thin app hosts, command entry points and provider adapters compose libraries, supply files and own effects. Shared transport does not import product policy. |
| Checks | Unit suites import their owner. Integration checks consume real outputs. A consumer owns its tests and local fixtures. Put deliberately shared examples with the versioned contract. |
| Operations | CI chooses machines and assembles results. Trusted controllers independently decide eligibility, publish, recover or retire. No dependency from policy back into CI. |

Keep [SwiftPM](../../Package.swift), [Tuist](../../Workspace.swift) and [npm workspaces](../../package.json) as build owners. The [language trials](experiments.md#will-a-package-catch-a-missing-import-dependency) support local Python distributions and Ruby gems with consumer-specific checks. Prefer Python for new tool policy, Ruby where it has a real advantage and shell for bootstrap. Keep public commands, tested behavior and narrow privileges.

## Research and evidence

[The tool comparison](research.md) covers the practices of Dropbox, Meta, Tinder, Shopify and Uber and the cost of taking over their prerequisites. Borrow graph extraction from the real build and evaluate each revision separately. Start without another task registry. Keep selection off until the command performing the work actually uses the declared inputs.

[The evaluated Apple graph](inventory.md#how-far-does-a-native-edit-travel) distinguishes 24 logical unit bundles from 13 full-scheme targets. A Flyover edit reaches four unit bundles. Treating the group as indivisible would run 15. A target count cannot predict Mac savings. [The historical baseline](../../CI_COST.md#what-a-full-run-costs) attributed 62.6% of native credits to snapshots.

## Execution order and planning horizon

Only [01](01-run-every-test.md) and [02](02-boundary-trials.md) were detailed and authorized for delivery. They share a source baseline and can be reviewed independently. Use [03](03-installer-handoff.md) to test the next design before standardizing it. A later outline may need several small PRs. No step needs to grow to cover the whole repository.

| Proposed order | Stopping point |
| --- | --- |
| [03 · Installer handoff](03-installer-handoff.md) | One installed producer, staged renderer and unchanged native fixture. No publication changes. |
| [04 · Tools and delivery](04-tools-and-delivery.md) | Extract a decision from the two-way installer relationship. Migrate one real tool consumer at a time. |
| [05 · Flyover and Pages](05-flyover-and-pages.md) | An independently testable atlas and viewer. Then a separate assembler for three site outputs. |
| [06 · RegionKit](06-region-release.md) | Keep offline generation reproducible and adoption explicit. Independent of the web work. |
| [07 · Mac validation](07-circleci-macos.md) | Equivalent required checks on CircleCI before retiring GitHub Mac jobs. Independent of packaging. |
| [08 · Affected checks](08-affected-checks.md) | Compare predictions with forced results for one family. Other families keep running. |

After 03, choose among independent follow-ups by their own evidence. The installer experiment in 08 can begin before 04–07 are complete. No later outline is a prerequisite for the reset.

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
| Q-09 | closed | Owner, December 23. A pinned Python and package installer through mise are acceptable. Keep startup small and the root commands stable. | R-05–07. [03](03-installer-handoff.md) includes clean setup and an installed consumer. |
| Q-10 | deferred | Which deployed or historical commands must survive the path transition? | R-03, R-07. Trace controller/source pairs before [03](03-installer-handoff.md) and [04](04-tools-and-delivery.md) move entry points. |
| Q-11 | deferred | What older atlas and viewer combinations must be served? | R-06. Replay retained releases before choosing a split in [05](05-flyover-and-pages.md). |
| Q-12 | deferred | Can a smaller generator remove a language crossing and still reproduce the release? | R-06. Compare offline output and recovery in [06](06-region-release.md) before replacing code. |
| Q-13 | deferred | Which trigger and required check names work across real stack events? | R-06. Observe a stack and verify provider identities before the settings change in [07](07-circleci-macos.md). |
| Q-14 | deferred | How much time and spend can a safe installer-only decision actually save? | R-06, R-07. Collect paired runs in [08](08-affected-checks.md) before enabling any skip. |

## Plan review

Reviewed December 23 against `04ee60039`, #814 at `234062e86` and #818 at `56df6b148`. The first review covered the design of 01 and 02 before execution.

- An independent reader asked why the installer checks a different revision. Added the README-only example, identified both layouts and distinguished files supplied to the trials from files the process can access. The reader rechecked the revised examples.
- A separate technical reviewer checked the source, trials and required contexts. We corrected cancellation of consecutive main pushes, required a positive model result, kept upper lint, specified the fresh fixture build and recorded the cost of compiling on idle days. The reviewer confirmed the revised plan. Q-01, Q-02, Q-03 and Q-06 were integrated and closed after these checks.

The second review covered both results and the six outlines. The independent reader asked which failures were forced and whether installation alone exposed missing dependencies. The [experiments](experiments.md) and [future checks](08-affected-checks.md) now distinguish the two and explain the fresh-checkout steps. A technical reviewer independently reproduced the graph counts and identified the Python reader of the Flyover sample, package tests the old discovery convention would miss and catalog writes required on failure. We added [generator traces](inventory.md#who-consumes-generated-files), corrected [03](03-installer-handoff.md) through [05](05-flyover-and-pages.md) and kept both tool suites in [08](08-affected-checks.md) pending the combined Pages check. Both reviewers rechecked the repairs. Q-04, Q-05 and Q-07 through Q-09 are integrated. The five deferred questions affect later work only.

## Review and delivery

Revision `6f1f72e0-a81f-455c-9fd7-27ae8f5392a9` began in [the reviewed plan](https://github.com/kyleve/Stuff/commit/fcc478d6ba4799ba765a4ef4c7d57801a4627b0d). [PR #819](https://github.com/kyleve/Stuff/pull/819) delivers 01 and 02. The [first verified head](https://github.com/kyleve/Stuff/tree/95005b342c42ccafa4a69abc844c18e290f707e8) contains the reset and proposal. The PR stays open as a base for further work. [STU-407](https://linear.app/kve/issue/STU-407) remains In Review because selective execution is still an open problem.
