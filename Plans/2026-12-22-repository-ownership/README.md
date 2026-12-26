# Repository layout and test ownership

A stylesheet used by the installer website can change an iOS snapshot. A stylesheet used only by Flyover cannot. Putting both sites in `Web/` should make them easier to find while keeping that distinction visible to developers and CI.

A contributor should be able to create a conventional module, register it with its build system and ask `./test` what will run. An unknown owner means a warning and full validation. If a proposed skip would omit a known consumer, the PR must stop even when the full suite passes. The weekly audit should show how often missing evidence forced broader runs, which omissions blocked PRs and which cases are worth fixing.

[STU-407](https://linear.app/kve/issue/STU-407) tracks this proposal. It follows the [shared selection rollout](../2026-12-21-shared-test-selection/README.md) and [#807](https://github.com/kyleve/Stuff/pull/807). Their verification and rollout records stay with those changes.

**The selection redesign is paused.** In [15d](15d-module-inputs.md#which-test-would-we-have-skipped), changing one Flyover color broke a temporary InstallerKit test. The trial selector skipped that test before the build could enforce any restrictions. The live policy and [15c comparison](15c-dependency-graph.md#outcome) both caught it. Neither changed. [16 and 17](#planning-horizon) await a fresh decision.

[Lessons from the experiment](LESSONS.md) separate the layout conventions worth keeping from the evidence needed to skip a test.

## Execution order

| Phase | What a contributor gets |
| --- | --- |
| [01 · Explain ownership](01-explain-ownership.md) | See each suite, command, environment and job. Compare assignments and record why CI widened. Existing coverage remains the minimum. |
| [02 · Bring the sites together](02-web-workspaces.md) | Group the sites in `Web/`. Separate web checks from browser work and remove accidental repeats. |
| [03 · Group developer tools](03-developer-tools.md) | Make tool suites individually selectable. Measure candidates for Linux and narrower executable rules. |
| [04 · Organize Apple code and specifications](04-apple-and-specifications.md) | Keep the same test graph and model inventory through the Apple move. Verify hosted iOS work stays on CircleCI. |
| [05 · Retire redundant rules](05-weekly-audit.md) | Select web suites by consumer and run them on CircleCI macOS. Retire proven duplicates and track avoidance, fallbacks and fixes. |
| [06 · Simplify CI and distribution](06-ci-and-distribution.md) | Skip idle publication work, retire rollout machinery, shorten Tool Tests and build affected apps from their dependencies. |
| [07 · Request builds by app](07-app-requests.md) | Keep only the requested PR installs live. Then [share ownership](07a-app-ownership.md), [simplify registration](07b-app-registration.md) and [keep focused execution for the measured workload](07c-focused-native.md). |
| [08 · Add a website](08-website-conventions.md) | Register a fourth site with npm and get lint, unit and browser coverage without editing shared CI. |
| [09 · Organize tools](09-tool-sources.md) | Add a sixteenth group with `Tools/<Group>/Sources/` beside `Tests/`. Find private helpers and downstream tests without a new path rule. |
| [10 · Separate RegionKit generators](10-region-generators.md) | Check GIS conversion, reproduce shipped assets offline and select native consumers when their inputs change. |
| [11 · Select suites before jobs](11-suite-selection.md) | Explain the union of checks for a mixed diff and assign each once per required environment. |
| [12 · Simplify CI configuration](12-ci-configuration.md) | Remove duplicate routing and command lists while independently checking the results of each attempt. |

### Simplifying test selection

| Order | What changes for contributors |
| --- | --- |
| [13 · Own module boundaries](13-module-boundaries.md) | Put shared inputs and integration tests with their owners. Add a site without editing InstallerKit. |
| [14 · Read each tree once](14-repository-inventory.md) | Setup, selection and explanations use the same validated inventory inside each invocation. |
| [15 · Select affected modules](15-affected-modules.md) | Enforce private test boundaries and compare proposed requirements with live assignments. |
| [15b · Standardize module boundaries](15b-module-boundaries.md) | Follow smaller production modules while keeping whole test groups. Verify the moved consumers and repeat the comparison. |
| [15c · Select tests from the repository’s own targets](15c-dependency-graph.md) | Follow real consumers to whole test groups. Prove that required work can be selected without the old scanner. |
| [15d · Make module inputs replace discovery code](15d-module-inputs.md) | Rejected at the [web checkpoint](15d-module-inputs.md#outcome). The trial skipped a failing test. |
| [16 · Assign suites](16-suite-assignment.md) | Derive local commands and hosted assignments from the required suites. Verify what ran independently. |
| [17 · Retire old policy](17-selection-cutover.md) | Replay representative changes, switch safely and delete the redundant selection paths. |

## Adding a project after Phase 07

The fourth app exercised a useful constraint. Could a contributor add a conventional project without learning the internals of both CI providers? Apply the same test to sites and tools. A site still needs npm registration and a lockfile update. A conventional tool needs only its own files. A generator that crosses languages may need one local explanation of who consumes its inputs.

The [five example edits](#what-still-causes-unexpected-work) give the starting point for comparing selections.

**How much evidence is enough?** Add a short before-and-after note to each phase's execution record. Use the same edit on both sides. Name the shared files a contributor would touch, an exception or duplicate removed, and any change in selected suites or relevant ownership gaps. Include the approximate production line delta excluding tests and documentation from the ordinary diff. Explain meaningful growth. For 08–12 no line budget, new dashboard or CI gate is required. Run the two addition fixtures again in 12. The later [15d experiment](15d-module-inputs.md#how-will-we-know-it-got-smaller) has its own acceptance test.

## What the layout tells us

Keep existing root commands stable. [Where's two nested launchers](04-apple-and-specifications.md#4-move-the-rest-of-where-together) move with the product. Keep module tests, resources and snapshots beside their sources.

```text
Apple/Apps/Where/         Apple/Shared/Flyover/
Apple/Apps/MrReview/      (when present on main)
Web/Flyover/              Web/InstallerKit/       Web/SubwayMosaic/
Tools/CI/                 Tools/Flyover/          Tools/Reports/Tests/
Tools/Tests/Fixtures/     Apple/Apps/Where/RegionViewer/
Apple/Shared/Broadway/BroadwayCatalog/
Specifications/Where/
```

A root tells a reader where to start looking. It cannot prove that an input has only one consumer. The following examples use the proposed paths and show the extra checks that distinguish them. Standard validation and publication gates are omitted.

| Example edit | Where ownership comes from | What must survive |
| --- | --- | --- |
| `Apple/Shared/Flyover/Sources/…` | SwiftPM and Tuist reverse dependencies | Every affected native consumer |
| `Web/Flyover/src/…` | npm workspace and shell builder | Web tests and the command that builds the real shell |
| `Web/InstallerKit/src/…` | Workspace plus generated HTML fixtures | Web checks and `ToolsSnapshotTests` |
| `Tools/Reports/…` | Module convention and test discovery | Reports tests and every downstream consumer after proof |
| Unrecognized build input | No complete ownership proof | Full validation, a warning and a recorded reason |

## Which tests belong to which job?

Start with what every changed input requires. Combine those checks before choosing jobs. One job can run several suites, and the same suite can have several reasons to run. The plan should explain both directions, from a path to its checks and from a job to the tests it actually covers.

For example, I replayed two regular file edits against [the classifier on #807](https://github.com/kyleve/Stuff/blob/3df6e794e9e8fae66aff4bad24bed82bd2e62470/Tools/ci_changes.py#L211-L239). The combined case is an illustrative diff, not a hosted run. The comparison assumes no other consumers.

| Input | #807 selects | Proposed after verification |
| --- | --- | --- |
| Flyover `src/styles/base.css` | Lint, Tools, Web | Lint, Tools, Web |
| `.bumper/Tests/WhereProjectRulesTests.swift` | Lint, Tools, Bumper | Lint, Tools, Bumper |
| Both files | All five GitHub workers plus native CI | Lint, Tools, Web and Bumper |

The classifier on #807 looked for a single category covering both edits. The proposal combines each suite once per required environment. Adding a Swift input with an iOS consumer also requires **iOS tests on CircleCI**. After 05 the web checks already run there. An uncertain input still widens the run.

**CircleCI owns hosted iOS execution.** The owner relies on its prompt Xcode updates. The provider is a requirement alongside the toolchain and simulator runtime. An available GitHub Mac cannot substitute for CircleCI, even on retries or a full fallback. Keep local `./test` working on developer Macs.

## Review focus

- [Which test would we have skipped?](15d-module-inputs.md#which-test-would-we-have-skipped) Why did a direct edit and a reader introduced only on main give different protection?
- [What did enforcement buy?](15d-module-inputs.md#what-did-enforcement-buy) Why did the Mac build catch the private import while site selection missed it?
- [How much code was at stake?](15d-module-inputs.md#how-much-code-was-at-stake) Which responsibilities were still missing from the smaller implementation?

Earlier decisions remain reviewable below.

- [Where do the example catalogs go?](15c-dependency-graph.md#deliverable) Can both consumers share one real input while an edit to one test leaves the other alone?
- [What would Tuist or Nx replace?](15c-dependency-graph.md#build-tool-trials) Will the next module need fewer changes after counting setup and adapters?
- [Did this dependency ever exist?](15c-dependency-graph.md#4-walk-each-version-independently) Can a historical reader still require a suite without inventing a chain across versions?
- [What makes a skip safe?](#what-counts-as-a-correct-selection) Does a full run hide an omitted requirement or a failure to establish ownership?

- [Who owns a test helper?](15-affected-modules.md#what-can-another-group-use) Can a fourth group use a fake Xcode checkout without depending on another group's tests?
- [Where does selection stop?](15-affected-modules.md#when-does-a-dependency-lead-to-more-work) Does a Pages integration run pull every site into a Subway Mosaic change?

- [One more website](13-module-boundaries.md#publishing-a-fourth-site) — Can it join Pages without changing the installer, gaining a token or risking a partial deployment?
- [Build scope](13-module-boundaries.md#who-builds-each-output) — Can a broken editor block an incomplete Pages deployment while the installer still builds on its own?
- [Capture](13-module-boundaries.md#why-does-capture-use-the-test-runner) — Does each real export run only the selected capture while ordinary test runs retain their checks?
- [Boundaries](13-module-boundaries.md#what-is-a-module) — If a test starts consuming another module's fixture, what prevents a silent skip?
- [One inventory](14-repository-inventory.md#which-version-answers-which-question) — Can an import on the target branch add a test while leaving the PR head’s HTML cache key alone?
- [Reading the preview](14-repository-inventory.md#what-will-the-preview-say) — When two imports come from different versions, could a reviewer mistake them for a chain that existed in one checkout?
- [Retirement](17-selection-cutover.md#refinement-trigger) — What evidence would justify deleting the old scanners and what would stop the switch?

- [Shared styles](#when-one-site-changes-another) — If main starts reading the edited stylesheet, will the PR keep the native snapshot and will a checkout containing the import rebuild its HTML?
- [Fourth site](08-website-conventions.md#when-can-tool-tests-be-empty) — Can a web test lose a real tool consumer just because no import was recognized?
- [Tool entry points](09-tool-sources.md#what-stays-callable) — When the layouts differ, which checkout supplies signing code?
- [Mixed edits](11-suite-selection.md#how-it-works) — Could an empty contribution from a website cancel a required tool group?
- [RegionKit](10-region-generators.md#what-does-each-check-prove) — Can a passing offline build hide a broken converter?
- [Removing flags](12-ci-configuration.md#what-must-remain-independent) — Would a lost assignment or a previous attempt still turn a required check green?
- [Scoped installation](07-app-requests.md#what-happens-as-labels-change) — Does removing one request leave every other requested page available?
- [Distribution and CI](06-ci-and-distribution.md#steps) — Can a skipped archive strand an unpublished change or an old retry reactivate an ineligible channel?
- [Named and discovered tests](03-developer-tools.md#why-compare-individual-cases) — Can either route lose one publication case while the other stays green?
- [Moving Where](04-apple-and-specifications.md#4-move-the-rest-of-where-together) — Which callers would still look under the removed directory and miss a build or signing input?
- [Proof for a Reports edit](05-weekly-audit.md#2-map-required-work-to-existing-jobs) — Can CI omit an unrelated group and still catch a new consumer outside Reports?
- [Web selection](05-weekly-audit.md#which-sites-should-run) — Can an Apple fixture change select Flyover while an unrelated Swift edit avoids the web worker?
- [Required web result](05-weekly-audit.md#what-makes-the-required-check-pass) — Can a retry or another merge tree turn an incomplete run green?
- [Weekly reporting](05-weekly-audit.md#5-add-weekly-evidence-to-the-existing-tables) — Can retries, previews or a lost report inflate the apparent savings?

## Planning checkpoint

**December 23 · retrospective.** After the 15d decision the owner asked to [record the lessons](LESSONS.md) here and carry the layout changes separately from `main`. That work preserves main’s selection behavior. It does not resume 16 or 17.

**Phase 15d · complete on [#814](https://github.com/kyleve/Stuff/pull/814).** The owner requested execution on December 23 at `a86493425`. The lead on `codex/apple-app-ownership` in `8a1a/Stuff` ran the disposable trial, verified the [negative result](15d-module-inputs.md#outcome) and owns publication and [STU-407](https://linear.app/kve/issue/STU-407). [Next decision](15d-module-inputs.md#resume-point).

**Phase 15c · delivered in [#814](https://github.com/kyleve/Stuff/pull/814).** December 23. The owner requested [15c](15c-dependency-graph.md) at `c28f39d94`. The lead on `codex/apple-app-ownership` in `8a1a/Stuff` implemented [`181dd7b31`](https://github.com/kyleve/Stuff/commit/181dd7b31eac74ef6036be608be188b871527153), reconciled [independent reviews and verification](15c-dependency-graph.md#verification-and-review) and owns publication and STU-407. The owner subsequently requested 15d before [the original handoff](15c-dependency-graph.md#resume-point) to 16.

**Phase 15b · delivered in [#814](https://github.com/kyleve/Stuff/pull/814).** December 23. The owner authorized the [reviewed plan](15b-module-boundaries.md) at `bcf278955`. The lead on `codex/apple-app-ownership` in `8a1a/Stuff` integrated the work of `installer15b`, `tools15b` and `loads15b`, verified the [comparison and review](15b-module-boundaries.md#verification-and-review) through `e63fee0a9` and owns publication and [STU-407](https://linear.app/kve/issue/STU-407). [Original handoff](15b-module-boundaries.md#resume-point). The owner subsequently requested 15c before 16.

**Phase 15 · delivered in [#814](https://github.com/kyleve/Stuff/pull/814).** The owner authorized the [reviewed plan](15-affected-modules.md) at `cf4461b0e` on December 22. On `codex/apple-app-ownership` in `8a1a/Stuff`, the lead integrated the helper, product and boundary work from `helpers15`, `products15` and `boundaries15`. The lead verified the [implementation and comparison](15-affected-modules.md#verification-and-review) through `282bf8840` on December 23 and owns publication. [Original handoff](15-affected-modules.md#resume-point). The owner later inserted 15b before 16.

**Phase 14 · delivered on [#814](https://github.com/kyleve/Stuff/pull/814).** On December 22 the owner authorized [14](14-repository-inventory.md#execution-record) at `cea72ca58`. On `codex/apple-app-ownership` in `8a1a/Stuff`, `trees14` delivered shared reads and declaration checks, `hosted14` the provider and TLA+ changes, and `preview14` the explanations. The lead integrated [the changes](https://github.com/kyleve/Stuff/compare/8080d57dff426cacb831c605a4708d643f6dcf1e...fb0ab67e170a2f1c101d1873db1478dd9f983206), replayed the [baseline](#what-gets-read-twice) and handled review and publication. The [review findings](14-repository-inventory.md#review-and-design-decision) inform 15.

**Phase 13 · delivered on [#814](https://github.com/kyleve/Stuff/pull/814).** On December 22 the owner requested execution of [13](13-module-boundaries.md). The lead integrated [the implementation](https://github.com/kyleve/Stuff/compare/e90c1d854fcd18058e636db3d4b8c95fca25e64d...68135e0ed69e86a74b6996b571a456fe967bcf8c) and its [verification](13-module-boundaries.md#execution-record) on `codex/apple-app-ownership` in `8a1a/Stuff`. In that checkout `trial13` reported the packaging comparison, `pages13` delivered assembly, `capture13` delivered export isolation and shared native facts, and `domain13` delivered concern, generator and command boundaries. The lead addressed correctness, architecture, test design and simplicity findings. Check [hosted results](https://github.com/kyleve/Stuff/pull/814/checks) before merge. [STU-407](https://linear.app/kve/issue/STU-407) stays in review. This delivery supplied [14’s refinement trigger](14-repository-inventory.md#refinement-trigger).

**Selection correction complete on [#814](https://github.com/kyleve/Stuff/pull/814).** After the owner requested review under #815 and authorized fixes, the lead merged main at `b30d39f9b` on `codex/apple-app-ownership` in `8a1a/Stuff`. `web_readers` returned reader discovery and `mixed_local` returned local dispatch with their tests. The lead integrated and reviewed [the shared decision](#when-one-site-changes-another) in `7346949f9` and `b40f639f6`. See the [verification record](12-ci-configuration.md#execution-record) and [hosted checks](https://github.com/kyleve/Stuff/pull/814/checks) before merge.

**Original delivery of 08–12** — [#814](https://github.com/kyleve/Stuff/pull/814) implements the [approved revision](#review-and-delivery) on `codex/apple-app-ownership`. [Phase 12](12-ci-configuration.md#execution-record) records the mixed fixture, the actual PR preview, the local checks and the provider validation limit. [STU-407](https://linear.app/kve/issue/STU-407) stays In Review until merge and acceptance. The [Phase 05 live follow-up](05-weekly-audit.md#resume-point) and the deferred app-specific [Q-13](#q-13) remain separate.

**Phase 07a–c complete** — On December 22 the owner requested execution through the end of Phase 07 in [#814](https://github.com/kyleve/Stuff/pull/814). Starting at `9ecbb93ff`, the lead integrated the work on `codex/apple-app-ownership` in `8a1a/Stuff`. `graph7` returned the shared graph, `registry7` returned the signing and registration checks, and `trial7` returned the [paired measurements](07c-focused-native.md#outcome) from an isolated branch. The lead integrated [#813](https://github.com/kyleve/Stuff/pull/813), fixed the issues identified by independent reviewer `review7`, and published the results in #814. Phase 07 ended at `610594682`. See the [07a](07a-app-ownership.md#resume-point), [07b](07b-app-registration.md#resume-point) and [07c](07c-focused-native.md#resume-point) handoffs. [STU-407](https://linear.app/kve/issue/STU-407) remains in review pending merge and acceptance.

**Phase 07** — On December 22, after [#812](https://github.com/kyleve/Stuff/pull/812) landed at `8557e1bc2`, the owner requested a plan and a start on execution. A fourth conventional app should need no shared CI or publishing code changes. The lead owns planning, integration, verification and publication on `codex/apple-app-ownership` in `8a1a/Stuff`. Discovery found separate checks at setup, signing, publication and retirement. The lead integrated the planner and workflow with the tested setup and feed changes returned by `setup07` and `feed07` in this worktree. After independent review by `diff07`, the lead published the first delivery in [#814](https://github.com/kyleve/Stuff/pull/814). The follow-up revision completed 07a–c in the same review. See the [resume point](07-app-requests.md#resume-point). The Mr Review agent delivered [#813](https://github.com/kyleve/Stuff/pull/813) and owns its app sources.

**Phase 06** — On December 22 the owner requested a short follow-up and immediate execution after [#810](https://github.com/kyleve/Stuff/pull/810) fixed the main handoff and [#811](https://github.com/kyleve/Stuff/pull/811) cleaned up diagnostics. The lead owns review, integration, evidence and publication on `codex/ci-phase-6` in `8a1a/Stuff`, starting at `63f7d273f`. The lead integrates the [four steps](06-ci-and-distribution.md#steps) in order. Workers `retire06`, `speed06` and `graph06` return the CI cleanup, faster fixtures and native graph with focused results in that worktree. Leave the weekly audit unchanged.

- On 2026-12-22 the owner authorized execution and a final correctness and architecture review for [03](03-developer-tools.md#resume-point), [04](04-apple-and-specifications.md#resume-point) and [05](05-weekly-audit.md#resume-point).
- [01](01-explain-ownership.md#outcome) and [02](02-web-workspaces.md#outcome) are implemented and reviewed on [#808](https://github.com/kyleve/Stuff/pull/808). Planning baseline `29170c11c`, main `f1138923d`. [STU-407](https://linear.app/kve/issue/STU-407) remains in review.
- On 2026-12-22 the owner requested a [phase 05](05-weekly-audit.md) revision on #808 after comparing full web jobs at `5dca58946`. [Q-09](#q-09) and the revised [Q-06](#q-06) are incorporated and reviewed. That revision placed the provider switch and per-site selection in 05.
- Execution resumed at `888f8a35b` on `codex/repository-ownership-plan` in worktree `8a1a/Stuff`. The lead owns integration, verification, reporting and publication on #808. `discovery03` prepared the runner and historical model reader. `reviewgroups` checked the callers. `pathreview` checked the migration in a separate rehearsal. The lead integrated those fixes through `6fb3972c6`.
- For 05, `dependencies03`, `macdiagnostics` and `weekly05` prepared the group and web comparisons, Mac diagnostics and weekly collector in isolated scratch checkouts. They reported their patches and tests to the lead. `collector_review` supplied independent billing and coverage mutations. The lead integrated those changes and ran local and authenticated checks.
- `native_final`, `selection_final` and `whole_final` independently checked the migration, selection, billing and workflow boundaries. `patch_check` rechecked the pinned-object failure through GitHub. The lead fixed the findings through `d891e06e7`, reviewed the changes against `f1138923d` and recorded the [tool](03-developer-tools.md#execution-record), [Apple](04-apple-and-specifications.md#execution-record) and [audit](05-weekly-audit.md#execution-record) evidence on #808.
- On 2026-12-22 the owner requested the merge of #808 and immediate [05 rollout](05-weekly-audit.md#resume-point). Inspect the next ordinary PR and changed-main nightly after cutover. Keep the checks that detect missing coverage and correct problems as they appear.
- [#808](https://github.com/kyleve/Stuff/pull/808) landed as `9e3c60df3`. [Cutover PR #809](https://github.com/kyleve/Stuff/pull/809) landed as `749eee226` and adopts [05](05-weekly-audit.md#outcome) at revision `af856041-013f-45b4-9067-2c58c75fd623`. The lead integrated the setup, verifier and grouped runner from `circle_cutover`, `web_verifier` and `tool_execution`. Independent review by `cutover_review` identified missed consumers and provider evidence gaps. The [execution record](05-weekly-audit.md#cutover) covers the fixes and remaining live checks.

- Both CircleCI workers rejected the first main push after #809. The lead reproduced the [handoff mismatch](05-weekly-audit.md#main-push-handoff) and prepared a fix on `codex/ci-web-main-fix` in worktree `8a1a`. Independent review checked the setup, workers, diagnostics and coverage records.

## User stories

| ID | Story |
| --- | --- |
| US-01 | As a contributor I can discover an owner, add a module and inspect a proposed or actual diff before paying for CI. |
| US-02 | As a maintainer I can reorganize a product without losing an indirect test, a command or a deployment input. |
| US-03 | As a reviewer I can distinguish an honest gap from an unsafe omission and trust a passing check after a retry or merge. |
| US-04 | As the person paying for CI I can see why a check was expensive, how much work actually ran and whether there is a reproducible fix. |
| US-05 | As a reviewer I can request one or more apps on a PR and withdraw any of them without losing another app’s install page. |
| US-06 | As a maintainer I can add a site, tool or generator without repeating the same ownership decision across scripts, workflows and verifiers. |
| US-07 | As a tool author I can add a dependency once and get a useful failure if I cross an undeclared boundary. |
| US-08 | As a site author I can add another site to the existing Pages deployment without changing another product's publisher. |

## Requirements

| ID | Required outcome | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | Infer owners from authoritative inputs first. Local exceptions add missing consumers. New conventional modules need no CI entry. | US-01 | [01](01-explain-ownership.md), [05](05-weekly-audit.md), [14](14-repository-inventory.md), [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md) |
| R-02 | Explain paths, chains, selected and omitted work and uncertainty in readable text and versioned JSON. | US-01 | [01](01-explain-ownership.md), [14](14-repository-inventory.md), [15](15-affected-modules.md), [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md) |
| R-03 | Preserve safe fallback, pinned comparisons, manual full runs, nightly coverage, verified reuse and publication gates. Warn on gaps and block invalid policy or unsafe skips. | US-03 | [01](01-explain-ownership.md), [05](05-weekly-audit.md) and every move |
| R-04 | Record decision failures early, keep execution proof separate and audit ownership cheaply. | US-03, US-04 | [01](01-explain-ownership.md), [05](05-weekly-audit.md) |
| R-05 | Consolidate the sites with stable output and all consumers intact. | US-02 | [02](02-web-workspaces.md) |
| R-06 | Group tools by responsibility, preserve entry points and verify any narrower executable rule. | US-01, US-02 | [03](03-developer-tools.md) |
| R-07 | Separate Apple apps, libraries and specifications without changing build, test or distribution behavior. | US-02 | [04](04-apple-and-specifications.md) |
| R-08 | Retire only proven duplicates. Extend weekly PR economics with measured avoidance, recurring causes and separate reproducible fix PRs. | US-03, US-04 | [05](05-weekly-audit.md) |
| R-09 | Discover logical suites and map each to a command, required environment, assigned job and result. Detect missing and duplicate executions. | US-01, US-03 | [01](01-explain-ownership.md) through [05](05-weekly-audit.md) |
| R-10 | Keep all hosted iOS execution on CircleCI. In 05 use one CircleCI Mac per selected web run under the existing required check. Verify coverage, elapsed time and cost. | US-02, US-03, US-04 | [01](01-explain-ownership.md), [02](02-web-workspaces.md), [03](03-developer-tools.md), [04](04-apple-and-specifications.md), [05](05-weekly-audit.md) |
| R-11 | Plan distribution once, skip empty retirements and use the native dependency graph to select automatic archives without losing unpublished changes. | US-02, US-03 | [06](06-ci-and-distribution.md) |
| R-12 | Reduce setup and repeated tool test work while proving the same test obligations. | US-01, US-04 | [06](06-ci-and-distribution.md) |
| R-13 | Keep broad requests working, support exact app labels and enforce eligibility independently throughout setup, signing and retirement. | US-05 | [07](07-app-requests.md) |
| R-14 | Adopt a common app host layout and use one graph for tests, archives, discovery and explanations. | US-01–03 | [07a](07a-app-ownership.md) |
| R-15 | Register a conventional fourth product with no shared code edits. Infer defaults while retaining explicit trusted signing policy. | US-01–03, US-05 | [07b](07b-app-registration.md) |
| R-16 | Choose focused execution by measured workload and verified coverage. Evaluate product-local Tuist declarations only after discovery is reliable. | US-01–04 | [07c](07c-focused-native.md) |
| R-17 | Discover site checks and browser projects from the npm workspaces. Preserve special preparation and real cross-site readers. | US-01, US-06 | [08](08-website-conventions.md), [15d](15d-module-inputs.md) |
| R-18 | Standardize tool implementation under `Sources/`, keep tests beside it and preserve commands, test identities and trusted execution. | US-02, US-06 | [09](09-tool-sources.md), [15b](15b-module-boundaries.md) |
| R-19 | Distinguish generator inputs, shared sources and shipped outputs. Allow small additive declarations where inference would be fragile or disproportionate. | US-01–03, US-06 | [10](10-region-generators.md), [15d](15d-module-inputs.md) |
| R-20 | Select required suites from the whole diff before choosing jobs. Explain local and hosted differences and distinguish proven empty work from missing proof. | US-01, US-03, US-04 | [11](11-suite-selection.md) |
| R-21 | Remove duplicate policy from workflows and tooling. Preserve independently checked execution, diagnostics, publication boundaries and audit readers. | US-03, US-04, US-06 | [12](12-ci-configuration.md), [15d](15d-module-inputs.md) |
| R-22 | Enforce module boundaries. Keep one owner for shared inputs and use explicit additive relationships where manifests cannot express them. | US-02, US-06, US-07 | [13](13-module-boundaries.md), [15](15-affected-modules.md), [15b](15b-module-boundaries.md), [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md) |
| R-23 | Build every registered Pages site with one setup, validate a complete artifact, preserve deployment gates and measure each contribution. | US-02, US-08 | [13](13-module-boundaries.md) |
| R-24 | Reuse immutable facts once per distinct tree and invocation. Keep separate historical, runnable and provider identities. | US-01, US-03 | [14](14-repository-inventory.md), [15b](15b-module-boundaries.md), [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md) |
| R-25 | Select modules and whole test groups or bundles. Project required suites onto existing runners with independent evidence. | US-01, US-03, US-07 | [15](15-affected-modules.md), [15b](15b-module-boundaries.md), [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md), [16](16-suite-assignment.md) |
| R-26 | Retire redundant policy, measure the net production change and justify any broader work with matched cases. | US-04, US-06 | [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md), [16](16-suite-assignment.md), [17](17-selection-cutover.md) |
| R-27 | Give each command one predictable job. Build a single site independently. Keep regression suites in test runs. Capture and publication verify the inputs and artifacts they need. | US-06, US-08 | [13](13-module-boundaries.md), [16](16-suite-assignment.md), [17](17-selection-cutover.md) |
| R-28 | Infer separate production modules and whole test groups from one convention. Remove accidental cycles. Measure changes to required work on matched edits and retain every proven reader. | US-01–03, US-06, US-07 | [15b](15b-module-boundaries.md), [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md), [16](16-suite-assignment.md), [17](17-selection-cutover.md) |
| R-29 | Walk each tree’s production DAG independently. Combine suite requirements and explicit policy without relying on the legacy scanner or job assignments. Verify genuine readers, intentional reductions and conservative fallback separately. | US-01–04, US-06–07 | [15c](15c-dependency-graph.md), [15d](15d-module-inputs.md), [16](16-suite-assignment.md), [17](17-selection-cutover.md) |
| R-30 | Retire a whole discovery responsibility and shrink the maintained implementation, counting enforcement and setup. Reject the design if it cannot preserve correct cold selection and verified coverage. | US-01, US-03, US-06, US-07 | [15d](15d-module-inputs.md), [16](16-suite-assignment.md), [17](17-selection-cutover.md) |

## Not required and explicitly avoided

| ID | Boundary |
| --- | --- |
| X-01 | Avoid a second hand-maintained dependency graph, per-module jobs, executable configuration or allowing a local declaration to disable a check. |
| X-02 | No change to product behavior, identities, bundle names, deployment URLs, signing policy, snapshot expectations or protocol semantics. |
| X-03 | No blanket exemption for a directory, executable, mixed change or missing evidence. Preserve named models and both sides of moves. |
| X-04 | No spending threshold, speculative dollar savings, new paid controls for the weekly report, automatic merge or fixes bundled into the report PR. |
| X-05 | No iOS execution on GitHub or substitute provider, even if CircleCI is unavailable. Avoid a dedicated job per suite and keep required check names stable. |
| X-06 | No generic workflow generator, mandatory per-project CI file, new performance audit or refactor of app signing and discovery under [Q-13](#q-13). |
| X-07 | No new language interpreter, selection of individual cases within a suite, registry publication of private code or permanent parallel selector. Test runners still verify individual results. |
| X-08 | No partial Pages deploys, new deployment authority, changes to public paths or reuse of previous site output in this pass. |

## Discovery and research

### What did we pay for discovery?

The owner's December 23 concern is about maintained code. [#814](https://github.com/kyleve/Stuff/pull/814) includes app publishing and other work. `./pr-change-counts --base 04ee60039 --head afea01a81` reports 199 files in Tooling. Grouping the same rename-aware diff by destination gives these figures. They describe the PR before 15d, including both selectors.

| Tooling under | Lines added | Lines removed | Net lines |
| --- | ---: | ---: | ---: |
| `Tools/CI` | 4,632 | 2,007 | +2,625 |
| `Tools/Testing` | 2,456 | 1,314 | +1,142 |
| Remaining tooling | 4,075 | 2,501 | +1,574 |
| Total | 11,163 | 5,822 | +5,341 |

[15c alone](15c-dependency-graph.md#decision-for-assignment) added 965 net production lines by a different measure. Its graph walk and cycle check occupy 45 lines. On a prepared Mac, four local single-edit replays of `Tools/Reports/Tests/test_ci_cost.py` took a median 2.62 seconds. Collecting graph facts took 2.48 seconds and selecting from them took 0.14 milliseconds. Timers around `AffectedModules` construction and `select` are inside the replay time. These are diagnostic measurements, independent of hosted job durations.

At `afea01a81` we ran `python3 -B -m Tools.CI.Tests.Support.compare_affected --candidate-only --json Tools/Reports/Tests/test_ci_cost.py` twice on that Mac. We removed Node from `PATH` for the second run, retaining the same Python, Git, Swift and Ruby. The comparison reports which groups could require setup across the repository. These counts describe eligibility. No tests or installations ran.

| Same private Reports test | Direct reader | Forced wider coverage | Groups eligible for npm | For Bundler |
| --- | --- | --- | ---: | ---: |
| Prepared | Reports | None | 5 of 17 | 1 of 17 |
| Only Node unavailable | Reports | Tools, web and native | 17 of 17 | 17 of 17 |

[GitHub](../../.github/workflows/ci.yml) and [CircleCI](../../.circleci/config.yml) need decisions before installing selected dependencies. The second run also lost the proposed HTML key. The [15d baseline](15d-module-inputs.md#verification-and-review) repeated this with no installed npm packages. Narrow selection on a cold checkout remains unproven.

**Why start with websites?** The proposed reader parsed 270 web sources. It found 855 references inside a workspace, 158 to packages or built-ins and two other inputs. Flyover’s `manifest-v1.json` already has an additive declaration. The installer catalog enters through a [dedicated adapter](../../Web/InstallerKit/src/site-input.mjs). We removed the links attributed to workspace imports and imported resources in memory after parsing. Exactly one link disappeared. Across 4,706 single edits the suite sets, widening, violations and execution inputs including the proposed HTML key stayed identical. The Flyover example lost one alternate explanation. That exercise retained validation. A new sibling import could still invalidate a snapshot. [The CSS experiment](15d-module-inputs.md#what-did-enforcement-buy) showed where build enforcement stops.

**Why keep ordinary imports on trial?** The same inventory yielded 595 import links including 46 distinct module-to-module pairs and 43 command input lists. Repeating all imports in `.ciconfig` adds a second authority. [Private package experiments](13-module-boundaries.md#should-each-tool-become-a-package) also left sibling sources accessible. Prefer the smaller enforced alternative for each real command. No external capability claim or new dependency is needed to set up this experiment.

### What exactly should the replay check?

Reproduce the [15c score](15c-dependency-graph.md#what-did-the-graph-find) on `afea01a81` before changing the proposal. The following expectations are independent of both selectors and apply to separate edits before fallback. Keep [the checked-in cases](../../Tools/CI/Tests/Fixtures/reader_cases.json) too. Some extend this sample.

| Inputs and required readers | Pairs |
| --- | ---: |
| [Original inventory](#which-readers-must-the-graph-preserve) plus the app registry and `Tools/repository.py` for Where | 21 |
| `signing_preflight.rb` needs InstallerKit and both unsigned controllers. `regions.json` needs RegionKitTests and offline checks. The boundary declaration also needs offline checks. | 6 |
| `installer_update_fixtures.py` and installer `src/site-data.ts` each need site and snapshot tests. The private `site-data.test.ts` and `installer_update_site_snapshots.py` need their respective suites. | 6 |
| The Flyover manifest example needs all three language readers. `catalog.test.ts` needs the viewer. `flyover_test.sh`, `src/scripts/catalog.ts`, `flyover_site.py` and the root `flyover` command each need the shell export. | 8 |
| Reports reads `test_ci_cost.py` and `ci-validation-jobs.json`. PublicCommands covers `install` and `worktree`. | 4 |
| Mosaic `Archive.astro` needs the site and Pages. `archive.test.ts` needs the site. | 3 |

The seven exclusions are RegionKit for `install`, snapshots for the private installer test, installer site checks for the snapshot builder, Pages for the Mosaic unit test, shell export for each of the Flyover example and viewer test, and Architecture for signing alone. Keep this sample out of production policy.

### What can the build tools already tell us?

On December 23 we checked [`2472d9c43`](https://github.com/kyleve/Stuff/commit/2472d9c43fc03f352ff6a7eb1937f9e002a24cf9) on a prepared Mac. The [Tuist CLI](https://tuist.dev/en/docs/cli/graph) pinned at 4.200.5 exports JSON. Compare [the export](15c-dependency-graph.md#2-test-how-much-the-build-tools-can-own) with `NativeGraph.read` over `swift package dump-package` and the same project files.

| Local facts on this tree | [Current reader](../../Tools/Testing/NativeGraph/Sources/native_graph.py) | Tuist export |
| --- | ---: | ---: |
| All local targets | 61 | 62 |
| Individual test targets including the package host test | 31 | 31 |
| Direct local dependencies excluding the aggregate | 226 | 226 |
| Tracked Swift file and target pairs excluding the aggregate | 1,784 | 1,784 |
| Transitive dependencies of individual tests on local targets | 253 | 253 |

The extra target is [GroupedLibraryTests](../../Tests/Project.swift), assembled for full runs. Its 14 direct links duplicate members’ dependencies. Restrict the export to the root package, Apps and Tests. Resolve local products to their targets, normalize paths and exclude the aggregate when comparing sets. All four comparable sets matched. The 1,784 assignments cover 1,781 Swift files. At this revision the snapshot script had empty input and output lists. The [execution trial](15c-dependency-graph.md#build-tool-trials) checked resource ownership, historical globs, setup cost and other callers.

[Meta’s Buck2 change detector](https://github.com/facebookincubator/buck2-change-detector) uses changed files and before-and-after target graphs. [Bazel runtime data](https://bazel.build/reference/be/common-definitions#common.data) can include executable targets as well as files. Both are useful precedents without a build migration. [Nx 24](https://nx.dev/blog/nx-24-release) selects [affected tasks](https://nx.dev/docs/features/ci-features/affected) by inputs and outputs. Ordering alone does not propagate changes. [Other languages](https://nx.dev/docs/getting-started/tutorials/managing-dependencies) need declarations or plugins. The [Nx trial](15c-dependency-graph.md#build-tool-trials) preserved the simple examples but lost staged and removed readers.

Of 24 conventional Tools source modules, six contain both Python and Ruby. The [package trial](13-module-boundaries.md#probe-and-reader-trial) showed that source access can hide missing dependencies. The 19 `.inputs.txt` lists contain 190 entries for 120 distinct paths. Prefer a shared input owned by the command when several fixtures would repeat the same list.

### What is left without source text guesses?

On the same revision, we changed only the in-memory inputs to [AffectedModules](https://github.com/kyleve/Stuff/blob/c28f39d945b9cc946fc6447c7542769ebe9e4e31/Tools/CI/Sources/ci_affected.py). Count distinct source and destination pairs in `links`. Call `_reachable` separately for each regular path and count distinct path and suite pairs. This isolates the walk before native additions, direct policy and fallback. The [235-path comparison](#what-do-the-235-differences-mean) measures something different.

| Cumulative change to the proposed graph | Direct links | Reachable path and suite pairs |
| --- | ---: | ---: |
| Current comparison with web links | 2,530 | 2,205 |
| Omit all scanner-supplied web links | 1,676 | 2,205 |
| Also keep only Python import syntax in `references_for` | 1,650 | 2,058 |

All 854 removed web links stayed inside a workspace. The [earlier 717-link experiment](#which-readers-must-the-graph-preserve) removed only a subset. Keep the cross-workspace boundary test. A future stylesheet import may connect two sites.

Keeping Ruby imports, ordinary Python imports and explicit lists preserved the same 40 production module links. The other 26 lost links concerned launchers (15), JSON data (8) and the Flyover shell check (3). They changed 147 pairs across 111 paths, including 89 PublicCommands pairs. These are leads for investigation. The experiment still used the old source inventory and did not test safe skips.

Three local runs of `mise exec -- python3 -B -m Tools.Testing.tool_tests --group PublicCommands` took 1.08, 1.04 and 1.04 seconds including Python startup, excluding mise setup. All 145 assertions passed. An earlier sandboxed invocation failed the diagnostic check because Xcode emitted filesystem warnings. These timings are from a prepared Mac outside that sandbox. They justify testing a simple broad rule, without assuming the same cost on CI.

### What do the 235 differences mean?

On December 23 we inspected [`e63fee0a9`](https://github.com/kyleve/Stuff/commit/e63fee0a9681e99f70f89c9c466b6f3f85d56eca). Only plan files changed through `497cf6240`. A fresh replay there produced the same results for all 4,665 rows after excluding the commit and tree identities. The 15b [Mac replay](../../Tools/README.md#comparing-affected-suites) found 235 paths where the live comparison names a reader the proposal cannot explain. Each row simulates a single changed path. As the [`install` example](15c-dependency-graph.md#1-establish-independent-expectations) shows, a difference can reflect a real omission, an accidental match or both. It says nothing by itself about which jobs ran.

Of 242 paths with requirements unique to the old comparison, seven are [intentional Flyover viewer test differences](15b-module-boundaries.md#remaining-coverage-differences) outside the 235. On 46 paths the proposal adds work the old comparison lacks. On 26 of those, each selector names a requirement the other misses.

| Classification on this tree | Paths | Evidence |
| --- | ---: | --- |
| At least one disputed group with an inferred link | 201 | All 890 recorded group chains in this set contain such a link. An inference can be correct. |
| Mosaic unit tests | 29 | Only Pages differs. [Pages](../../Tools/Pages/Sources/build.py) invokes the production build. The proposal retains the site tests. |
| Other site or direct checks | 5 | The Flyover example and its declaration, InstallerKit guidance and preview, and `ci_origins.py`. |
| Total | 235 | 88 also have another reason for full validation. 69 more have a separate native gap. On 78, disagreement is the sole reason to widen. |

To reproduce, filter the pinned comparison's `proposed.widen.full` for `unreconciled readers`. For each `only_active` group, look up its chain in `active.readers`. Match consecutive file pairs against `active.origins.links` with kind `inferred`. This partitions the same paths by current evidence. [15b](15b-module-boundaries.md#remaining-coverage-differences) grouped them by their earlier history.

We removed six incidental links in memory and followed every alternative path in [the old graph](../../Tools/CI/Sources/tool_consumers.py). Three come from the directory named `flyover` in [assembly](../../Tools/Pages/Sources/build.py), [its tests](../../Tools/Pages/Tests/test_build.py) and [composition](../../Tools/Flyover/Sources/flyover_pages.py). Two come from comments mentioning `sync-agents` and `tla-check` in [attribution](../../Apple/Shared/CreditKit/Tools/generate-attribution.rb). One comes from [RegionKit's temporary directory](../../Apple/Apps/Where/RegionKit/Tools/Sources/region_release.rb) named `install`. This removed 136 disputed path/group pairs on 114 inputs. Every one still had other differences. Six also have a verified missing reader below.

### Which readers must the graph preserve?

Source inspection found at least 19 missing relationships across 17 of those 235 inputs before fallback. Use these as independent test expectations. The [Where test](../../Apple/Apps/Where/Tools/Tests/Commands/where_install_command_test.rb) illustrates the distinction. It copies `install` from the real repository and writes a fake `ide` locally. Only the first operation reads that command from the checkout.

| Consumer | Actual inputs to exercise independently | Pairs |
| --- | --- | ---: |
| Where installation tests | Root and Where install commands, `device_selection.rb`, `installer_apps.py` and `local_install.py` | 5 |
| [CI workflow tests](../../Tools/CI/Tests/test_ci_workflows.py) and [classifier test](../../Tools/CI/Tests/test_ci_changes.py) | Root npm lock, both CircleCI configs, GitHub CI and both distribution workflows, FileTransaction's declaration | 7 |
| [Flyover](../../Tools/Flyover/Tests/test_flyover_workflows.py) and [Pages](../../Tools/Pages/Tests/test_publication_contract.py) | Flyover reads continuation, daily export and Pages workflows. Pages also reads the Pages workflow. | 4 |
| [Stamp test](../../Tools/InstallerKit/Distribution/Tests/test_stamp_installer_info.py), [region release test](../../Apple/Apps/Where/RegionKit/Tools/Tests/Commands/region_release_test.rb) and [backup test](../../Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb) | Where's stamp script, the boundary input declaration and the shipped `regions.json` respectively | 3 |

Another test of the graph's shape used the same tree. The 40 direct product-to-product links were already acyclic. We omitted 717 links between web files that already pointed to the same workspace and folded the signing shim into Signing. The [reverse walk](https://github.com/kyleve/Stuff/blob/c28f39d945b9cc946fc6447c7542769ebe9e4e31/Tools/CI/Sources/ci_affected.py) reached identical terminal suite sets from all 1,266 starting nodes with 1,812 distinct links instead of 2,530. Eight cyclic components disappeared. This tests reachability on one tree only. Recheck explanations, historical inputs, native coverage and setup during [15c](15c-dependency-graph.md#acceptance-and-verification).

### Why does signing reach Architecture?

[Architecture tests](../../Tools/Architecture/Tests/test_direct_imports.py) import the native graph. [Testing](../../Tools/Testing/Selection/Sources/test_selection.py) also reads InstallerKit's registry. If each directory under `Tools` is one product, a change to signing looks like a change to the registry, which looks like a change to the graph. Real imports between CI, Testing, Pages and InstallerKit make this spread in both directions.

In [15's comparison](15-affected-modules.md#matched-comparison), 47 edits added 420 checks beyond active assignments. Count each changed path and additional check once, including separate language groups and direct checks. InstallerKit supplied 28 paths and 278 checks. The other 19 paths came from Testing (7), TLA (3), Web (3), Pages (2), Shared (2), the Ruby repository helper and the shard map. Of the 47, 26 also have a different check among the 215 paths with unresolved differences in the other direction.

On December 23 the lead replayed those 4,616 single-file edits at `282bf8840`. Each row changes the proposed [dependency graph](https://github.com/kyleve/Stuff/blob/c28f39d945b9cc946fc6447c7542769ebe9e4e31/Tools/CI/Sources/ci_affected.py) from the previous row. Hold path identities, active assignments, declarations, other readers and site and native facts constant. Count positive requirements before fallback. The last column counts distinct tool groups for the same `signing_preflight.rb` edit across all rows.

| Cumulative model | Paths adding checks | Additional checks | Groups for signing |
| --- | ---: | ---: | ---: |
| Phase 15 | 47 | 420 | 11 |
| Isolate signing alone | 47 | 420 | 11 |
| Separate four shared interfaces | 36 | 165 | 7 |
| Make archive builders private | 34 | 82 | 4 |
| Move the archive integration case | 33 | 46 | 3 |

The four interfaces are `installer_apps.py` and `installer_inputs.py` together, `native_graph.py`, both `tool_tests` implementations together and Pages' `sites.py`. Give each its own production identity while keeping its group's tests. Redirect the archive imports in the [shared fixture](../../Tools/Tests/Fixtures/circleci_distribution_fixtures.py) to a private helper and the archive-specific test reader in [Testing](https://github.com/kyleve/Stuff/blob/bcf2789550bc097ebfe52ade3a4d6e01d323bd05/Tools/Testing/Tests/test_native_graph.py) to InstallerKit. Recompute downstream requirements after each change.

For the signing edit the final three groups were InstallerKit, Pages and PublicCommands. The model leaves catalog reads coupled to publication. [The implementation](15b-module-boundaries.md#what-changed-in-the-graph) confirms that Pages still has two real readers after the split. PublicCommands accounts for 28 of the remaining 46 checks across all edits. Its smoke tests really invoke commands. Preserve those readers. These are modeled requirements. The replay neither moved code nor established safe skips, controller coverage, runtime or cost. Six unresolved loads still broadened tool selection in 15.

### Can we tell which file a test reads?

At `1ae3312ec` on a Mac, each row used `./test --explain Tools/Reports/Tests/test_ci_cost.py --json`. The Reports path was identical. Only the potential reader changed in a scratch checkout. Selection read source text before running anything. The setup column predicts extra installs for Tool Tests. Lint has its own npm setup.

| Reader present at selection time | Groups selected | Additional setup | What the separate test proved |
| --- | --- | --- | --- |
| Original checkout | Reports | None | Baseline |
| Testing writes the same name under a temporary root | Architecture, CI, Flyover, Reports, Testing | npm and Bundler | The temporary example passes without reading the real file. |
| Environments reads the real file by name | Environments, Reports | None | Emptying the Reports file breaks the reader. |
| Environments reads the same file in a loop | Reports | None | Emptying the Reports file still breaks the reader. Selection missed it without a warning. |

To reproduce the example, rename `test_summary` to `test_ci_cost` and `test_reader` to `test_worktree_cleanup` only within `SelectionCommandTests.test_preview_shares_reads_across_setup_and_selection` in [the Testing fixture](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/Testing/Tests/test_test_selection.py). For each real reader start clean. In [the Environments test](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/Environments/Tests/test_worktree_command.py) assert that `(REPOSITORY / "Tools/Reports/Tests/test_ci_cost.py").read_bytes()` is nonempty. Repeat with the path assigned to `name` by a loop over a one-item tuple. Run each reader directly before and after emptying the file in the disposable checkout. Both reads cross a [private boundary](#q-27). The legal comparison moves the input to shared support.

### Which products use each other?

At the same revision the [scanner at that revision](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/CI/Sources/tool_consumers.py) considered 610 sources and discovered 17 tool groups. In the pinned tree, count distinct file pairs in its caller map where both paths are in different `Tools/<group>/Sources/` directories. Its 57 pairs reduce to 23 directed group relationships. These are candidates to verify against actual imports and inputs.

[CI imports Pages](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/CI/Sources/web_selection.py), [Pages imports InstallerKit](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/Pages/Sources/build.py) and [InstallerKit imports CI and Testing](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/InstallerKit/Sources/installer_dependencies.py). [Testing also imports CI](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/Testing/Sources/test_selection.py). This corrected the provisional cycle in the outline. [Phase 15b broke this cycle](15b-module-boundaries.md#what-changed-in-the-graph). TLA+ feeds CI from outside the cycle. Reports and Icons are among the downstream consumers.

Three groups import helpers from Testing test cases. [Architecture](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/Architecture/Tests/test_direct_imports.py) uses its manifest builder. [CI](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/CI/Tests/test_ci_workflows.py) and [Flyover](https://github.com/kyleve/Stuff/blob/1ae3312ecaa342f008c32adc621db46f6e3516e3/Tools/Flyover/Tests/test_flyover_capture.py) use its fake Xcode checkout. Other imports cross the CI, CircleCI and Flyover test directories. [The migration](15-affected-modules.md#2-give-shared-code-one-home) separates those reusable parts from the cases.

### What gets read twice?

On December 22 we profiled the [Phase 13 checkout](https://github.com/kyleve/Stuff/tree/07121ca2e5e7b9ab180dcd3d850a36e6f09c23dd) on a Mac. A Reports preview still scans the same 606 sources twice. Selection finds readers across versions. Setup asks which tools the selected groups need in the checkout that will run them. On a single tree these questions use the same graph. A staged import can make the answers differ.

| One comparison at `07121ca2e` | Distinct inputs | Source scans | Workspace parses | Reader graphs |
| --- | ---: | ---: | ---: | ---: |
| Explain the Reports test | 1 | 2 | 4 | 2 |
| Explain worktree cleanup | 1 | 2 | 4 | 2 |
| Staged reader, changed again on disk | 3 | 5 | 9 | 2 |
| Target branch starts importing the stylesheet | 4 | 9 | 9 | 2 |

Count calls to [`_read` and `_Consumers`](../../Tools/CI/Sources/tool_consumers.py) and [`web_workspaces`](../../Tools/repository.py) with Python’s call profiler. A scan returns one source map. It need not reread every Git blob. The single-tree preview parses workspaces in declaration validation, reader discovery, site planning and setup. The [earlier six parses](#which-dependencies-does-the-scanner-find) preceded Phase 13. SwiftPM ran once per local preview.

For the first three rows use the [local cases](14-repository-inventory.md#1-replay-the-same-inputs). In the third, the common ancestor and head were the same commit. Each was scanned, followed by the index and working copy, then setup read the working copy again. The Reports-to-Environments chain appeared even though its import existed only in the index. Staging the comment in place of the import removed the link. Both groups remained selected by the changed files. Test the chain itself. In a separate [setup check](14-repository-inventory.md#1-replay-the-same-inputs), both previews selected Reports alone. Only the import present on disk caused Tool Tests to request npm.

For the fourth, use the [shared style fixture](../../Tools/CI/Tests/test_web_selection.py). Classification scanned four trees. Web planning repeated all four and loaded the merge again for its packages. The two calls requested 28 source blobs with ten distinct object IDs. The synthetic merge commit and the computed merge had the same root tree. The import added InstallerKit and native coverage. In a separate cache probe we supplied an empty required catalog fixture and verified the stylesheet was absent from the head’s inputs and present in the merge’s. These are local measurements of one setup path. They exclude independent provider checks and establish no elapsed-time savings. The existing web, mixed native, staged Markdown and cache tests passed separately on the starting code.

### Which dependencies does the scanner find?

At [`4e74ed8fc`](https://github.com/kyleve/Stuff/tree/4e74ed8fc02d53e8c80e2bd8fb8983519bd1f354), a preview of `Tools/Reports/Tests/test_ci_cost.py` selected only Reports among tool groups. A call trace of [the preview](../../Tools/Testing/Selection/Sources/test_selection.py) found two source scans and six workspace parses for that single working tree. Selection and [tool setup](../../Tools/CI/Sources/tool_consumers.py) each built the reader graph. Web planning and verification parsed the workspace list four more times. The providers' independent checks are separate from these counts.

For this inventory, count each direct input and reader file pair once in `_Consumers.callers`. Group files by the directory under `Tools/`, treating the repository helpers and root tests as Shared and the cost launcher as Reports. Compare Python pairs with import syntax and Ruby pairs with requires.

| Scope at that revision | Observation | Implication |
| --- | --- | --- |
| Between tool groups | 184 file pairs across 26 directed group relationships. 168 Python imports, 11 Ruby requires and five other references. | All 26 relationships also appear in imports or requires. Reports already imports CI, but a change to the [job catalog](../../Tools/CI/ci-validation-jobs.json) reaches [Reports](../../Tools/Reports/Sources/ci_cost_selection.py) only if CI owns that data too. |
| Between tool `Sources/` directories | All 45 pairs use imports or requires. CI, Testing, TLA and InstallerKit form a cycle. | Following group imports immediately could make a change to any of these four select all four. |
| Between the three websites | Zero direct references. The shared stylesheet was a [test example](../../Tools/CI/Tests/test_web_selection.py). | Wait for an actual shared resource before creating a shared web library. |
| Between a website and the rest of the repository | Ten genuine file reads or commands and four incidental mentions. | Comments, error messages and lint probes can create spurious dependencies. |

The counts describe what the scanner found. They cannot establish completeness. The [CI fixture](../../Tools/Tests/Support/git_repository.py) and the [command test fixture](../../Tools/Testing/Tests/test_xcode_command_contracts.py) copy files that it missed. A temporary Gemfile in a [scanner test](../../Tools/CI/Tests/test_tool_consumers.py) also makes CI look like a Bundler consumer. An absent edge alone cannot justify dropping a check.

The [public command contract](../../Tools/PublicCommands/Tests/public_command_contract_test.rb) is another example. Editing `Tools/Environments/Sources/worktree_cleanup.py` reaches that test through `worktree`. Its location selects the Shared group, which also selects CircleCI helpers, snapshot shards and lint-rule checks. That does not establish that all three checks depend on worktree cleanup.

For a reproducible size comparison, `git show` at `4e74ed8fc` returned **10,797 physical lines in 35 files**. Count every file in `Tools/CI/Sources/`, its sibling `ci-validation-jobs.json`, `Tools/repository.py`, `Tools/TLA/Sources/tla_selection.py`, `.circleci/{selection,installer_snapshot_fixture}.py` and `Tools/Testing/Sources/{test_selection.py,native_graph.py,focused.py,test_runner.py,tool_tests.py,tool_tests.rb}`. This deliberately broad baseline includes unchanged provider and runner code. Follow moved responsibilities, new package and policy metadata and any added workflow logic when comparing results. Report tests, generated locks and documentation separately. Moving a rule cannot count as deleting it.

### What can standard packaging supply?

Research on December 22 used the same checkout. [Tool discovery](../../Tools/repository.py) found 15 groups, six with both Python and Ruby tests. A test group and a language distribution need not be identical. [GitHub](../../.github/workflows/ci.yml) and [CircleCI](../../.circleci/config.yml) classify changes before installing project dependencies. Reading a PR, an earlier revision or a prospective merge must work without executing package setup from those trees.

| Ecosystem | Available mechanism | Constraint for [Q-22](#q-22) |
| --- | --- | --- |
| Python | [Standard project metadata](https://packaging.python.org/en/latest/specifications/pyproject-toml/) and [uv workspaces](https://docs.astral.sh/uv/concepts/projects/workspaces/) support private members with their own dependencies and one lockfile. | uv cannot prohibit undeclared imports by itself. The supported [Python 3.9](../../ruff.toml) predates [standard TOML parsing](https://docs.python.org/3/library/tomllib.html). |
| Ruby | [Bundler path gems](https://guides.rubygems.org/gemfile/#path) can use [RubyGems specifications](https://guides.rubygems.org/specification-reference/) for runtime and development dependencies. | A gemspec runs Ruby. The current [Gemfile](../../Gemfile) pins Fastlane. Requiring it to classify a change would reverse today's setup order. Ruby 3.4.10 and Bundler 2.6.9 are the checkout pins. |
| TLA+ | Each [concern](../../Specifications/Where/) has one manifest, read by [selection](../../Tools/TLA/Manifest/Sources/tla_selection.py) and [execution](../../Tools/TLA/Sources/tla_check.py). [TLC](https://github.com/tlaplus/tlaplus) runs the models. | Thirteen concerns declare 108 cases, including 73 expected failures. All 18 direct imports use standard modules. A local helper can still be an input even if it has no case. |

[npm workspaces](https://docs.npmjs.com/cli/v11/using-npm/workspaces/) can link a local library. Today's [web planner](../../Tools/CI/Sources/web_selection.py) expects runnable site scripts. [ESLint's import restriction](https://eslint.org/docs/latest/rules/no-restricted-imports) covers static imports only. [Packwerk](https://github.com/Shopify/packwerk) relies on Zeitwerk for Ruby constants, while our commands use relative requires. A package name alone cannot prove the absence of file reads or undeclared consumers.

For example, an InstallerKit contributor works on Python publication and Ruby signing. Turning that group into two packages could expose the libraries each language needs. It would still take one group to run both test suites, and a Ruby command that calls a Python command would still cross a language boundary. Metadata maintained only to satisfy CI would be another list to keep current.

The existing approach can also use [Python AST](https://docs.python.org/3/library/ast.html) and [Ruby Prism](https://docs.ruby-lang.org/en/3.4/Prism.html) to recognize normal imports. These libraries parse syntax. Neither proves which paths a program might open at runtime. The [GIS converter](../../Apple/Apps/Where/RegionKit/Tools/Boundaries/) uses a dedicated Python 3.12 environment. Bringing it into a workspace with a single Python compatibility range would complicate bootstrap.

These are source and tool inspections. No packaging migration or hosted trial has run. The existing [private tooling contract](../../Tools/AGENTS.md#ownership) and [isolated model capture](../../Tools/TLA/Sources/tla_capture.py) constrain any change to packaging.

### What gets published together?

The [Pages workflow](../../.github/workflows/installer-pages.yml) checks out trusted main. [InstallerKit](../../Tools/InstallerKit/Website/Sources/installer_update_site.py) writes the app pages, update feed, manifests and Subway Mosaic. A [separate step](../../Tools/Flyover/Sources/flyover_pages.py) brings in the latest complete Flyover release. The workflow uploads the result as one [Pages artifact](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages) and checks freshness before reusing a previous build. A failed deployment cannot authorize retention.

The [two editor checks](../../Tools/CI/Sources/ci_observation.py) are selected by method name. A [third test](../../Tools/InstallerKit/Website/Tests/test_installer_update_site.py) already checks that an incomplete build exposes no installer, but it is absent from that list. A publication suite could discover all three. Whether publication builds every site is a separate decision from how an ordinary PR selects tests.

On December 22, nine of the twelve latest `installer-pages.yml` runs on main through [51215340272](https://github.com/kyleve/Stuff/actions/runs/51215340272) succeeded. These medians use the successful jobs' step timestamps from GitHub Actions. The other eight runs were `51188496336`, `51188484446`, `51187425240`, `51187007234`, `51185826014`, `51182617498`, `51182452582` and `51181359421`.

| Build job | Install dependencies | Prepare installer and editor together | Add Flyover atlases | Upload artifact |
| ---: | ---: | ---: | ---: | ---: |
| 105 s | 53 s | 3 s | 25 s | 13 s |

The joint render step ranged from three to four seconds. These timings exclude deployment and measure neither site alone. A new release catalog or atlas can arrive without a source change. Reusing outputs by commit alone could publish an old release, and a partial cache hit could still require dependency installation.

### What does a Flyover capture actually run?

The [daily workflow](../../.github/workflows/flyover-daily.yml) asks [the capture worker](../../Tools/Flyover/Sources/flyover_ci.py) to run `./flyover export` for each registered app. [Export](../../Tools/Flyover/Sources/flyover_export.py) invokes [the test wrapper](../../test) with `--only` and the registered identifier. This filter selects the native capture. The wrapper runs its default checks before that filter takes effect.

On December 22 at `0c33f7ac7` the lead ran three commands against the same [command fixture](../../Tools/Testing/Tests/test_xcode_command_contracts.py). Use the Where snapshot bundle name in its test project, the [registered capture identifier](../../.github/flyover-apps.json) and an export directory. Log Swift and the Flyover shell check with stand-ins alongside the fixture's fake Xcode and mise. Vary only the flags before `--only`.

| Flags for the same capture | Architecture commands | Flyover shell | Attribution test | Matching capture filter and directory |
| --- | ---: | ---: | ---: | --- |
| None | 3 | 1 | 1 | Yes |
| `--skip-host-tests` | 3 | 0 | 0 | Yes |
| `--skip-host-tests --skip-architecture` | 0 | 0 | 0 | Yes |

The [real shell check](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) also invokes the loader and viewer units. The fixture measured command dispatch only. It did not run those tests or take screenshots. The capture still builds the shared snapshot scheme, which may prepare installer HTML. Changing what the scheme builds is a separate decision.

### What still causes unexpected work?

At `cc19035e3`, `./test --audit-ownership --json` found 186 gaps among 4,540 paths and zero violations. Of 82 gaps under Tools, 79 already had a chain to a tool group. All three sites had owners. Knowing one owner does not prove the absence of others.

These are single-file previews from `./test --explain PATH --json` on that checkout. Counts describe predicted assignments, not hosted timings. The last column shows the distinction each phase must establish before narrowing.

| Input | Tool groups | iOS bundles | Sites | What to establish |
| --- | ---: | ---: | ---: | --- |
| `Web/Flyover/tests/geometry.test.ts` | 15 | 0 | 1 | Which tool tests actually consume this file? |
| `Web/InstallerKit/tests/site-data.test.ts` | 15 | 1 | 1 | Can a unit test change generated HTML? |
| `Tools/Flyover/Tests/test_flyover_png.py` | 1 | 0 | 0 | Keep this scope for a private helper. |
| `Tools/Flyover/Tests/flyover_test_support.py` | 1 | 30 | 3 | Prove every caller is a test. |
| `Apple/Apps/Where/RegionKit/Tools/Tests/test_europe.py` | 15 | 30 | 3 | Separate GIS validation from shipping data. |

The [web selector](../../Tools/CI/Sources/web_selection.py) parses two Playwright source shapes. The [worker](../../Tools/CI/Sources/web_worker.py) separately names both browser sites. The [tool graph](../../Tools/CI/Sources/tool_consumers.py) can follow a comment in a shell script as a command reference. Prefer existing machine-readable data, then a narrow validated declaration when a parser would be harder to understand and maintain. A missing edge alone never grants a skip.

### Where is app identity repeated?

At `8557e1bc2`, the [planner](../../Tools/InstallerKit/Distribution/Sources/installer_distribution.py) asks for all enabled apps on labeled PRs. [Setup](../../Tools/InstallerKit/Distribution/Sources/installer_setup_pr.py) stores a single boolean. The [registry](../../.github/installer-apps.json) and [signing descriptors](https://github.com/kyleve/Stuff/blob/9ecbb93ff745058c5b45d60bb8b118105c04e0aa/.github/installer-signing-apps.json) repeat bundle information. [Focused iOS validation](../../.circleci/mr_review_tests.py) recognizes a product by test name. [#813](https://github.com/kyleve/Stuff/pull/813) separates the reader from its server. These are independent concerns even when they share one directory.

### Why start with evidence?

On [main at 427dd0db6](https://github.com/kyleve/Stuff/tree/427dd0db6d81da9d8bdb490241dda7959b444901), [SwiftPM and Tuist selection](../../Tools/Testing/Selection/Sources/test_selection.py) already maps native roots to bundles. [The three npm workspaces](../../package.json) still sit at three different depths. [The installer fixture cache](../../.circleci/installer_snapshot_fixture.py) covers the website only because its parent directory is an input. A move can quietly break invalidation even if every import still resolves.

The [#807 replay](https://github.com/kyleve/Stuff/pull/807) found 28 candidates across 421 first-parent changes. Pinned checks narrowed 24 and kept four full when installer data was missing. The proposed phases retain that caution. Replayed selections measure scope, not billed savings.

### How expensive is an ownership check?

On December 22, five consecutive local passes on the same Mac at `427dd0db6` covered 4,488 tracked paths and 30 logical iOS bundles. Each pass listed tracked names with `git ls-files -z`, rebuilt the graph from `read_package` and `read_projects`, read registered artwork, ran `validate_shortcuts` and called `Graph.select` once with all paths. Wall time came from Python’s monotonic performance counter.

| Existing operation | Median of five |
| --- | ---: |
| List paths | 11.2 ms |
| Build graph and load artwork | 185.3 ms |
| Check shortcut overlap | 0.4 ms |
| Select the combined diff | 186.0 ms |
| Entire pass | 381.7 ms |

The first total was 697.1 ms. These are independent medians. A combined selection can hide individual gaps. The sample excludes per-file explanations, history reads, new declarations, checkout and runner startup. It supports one indexed walk with a reused graph. [Phase 01](01-explain-ownership.md#acceptance-and-verification) measures the real audit before rollout.

### Existing boundaries

Early setup used a sparse checkout. At `cc19035e3`, [CircleCI setup](../../.circleci/config.yml) checks out the pinned tree without LFS downloads. The [skip job](../../.circleci/continue.yml) still fetches just two policy files. Linux selection must support pinned Git objects and cannot depend on SwiftPM. The Mac owns native selection. [The verifier](../../.circleci/verify_coverage.py) proves what ran. [The report reader](../../Tools/Reports/Sources/ci_cost_selection.py) currently reduces that proof to a scope label.

These are repository contracts. No external product claims or external research are required. Use the pins in [mise](../../.mise.toml), [Xcode](../../.xcode-version) and the lockfiles at execution time. Deterministic comparisons and identity checks cover the proposed read-only decisions. No new coordination protocol is planned. Reassess with the protocol skill before introducing mutable shared state or changing a modeled guarantee.

### What will move?

On 2026-12-22 at [29170c11c](https://github.com/kyleve/Stuff/tree/29170c11c40ad6ae0aa9974f98fd9027bf8a2743), the discovery pass found the following baselines. Counts describe that checkout. Refresh them against the last accepted phase before using them as migration checks.

| Source | Observed inventory | Consequence |
| --- | --- | --- |
| Git modes and [public command tests](../../Tools/PublicCommands/Tests/public_command_contract_test.rb) | 39 executable paths. 18 of the 22 root commands and both Where commands appear in the contract suite. | Check the four remaining root commands separately. An executable bit says nothing about its consumer. |
| Python and Minitest discovery | 885 Python IDs in 81 tool modules, 153 Ruby cases in 23 files, 82 CircleCI cases in seven modules. RegionKit has 17 statically identified methods in three files. | Compare identities and verify RegionKit with its own dependencies. These are inventory counts, not a new test run. |
| Git and the native graph on the Mac | 742 shared and 2,767 Where paths, including 148 specification files. SwiftPM has 23 products and 25 targets. The combined graph has 84 nodes and 282 direct edges. | Check resolved membership even when the number of targets is unchanged. |
| Bundle and shard readers | 24 ordinary logical bundles, six snapshot bundles and 85 snapshot suites, plus the host macro tests. | Preserve the grouped libraries and every assignment, including the empty shard. |
| Model manifests | 13 concerns and 108 cases, including 73 expected negative cases. | Compare exact expectations through the root move. |

One current fallback is reproducible. In `git diff --raw f1138923d 29170c11c` the Flyover shell regression kept mode `100755` at the same path. The Mac preview for the whole PR named that script as its first unsafe input and selected full coverage. Other changes in the PR independently require broad coverage. [03](03-developer-tools.md#which-executable-edits-might-narrow-later) isolates examples before proposing any change to this rule.

### What could a Reports edit avoid?

At `29170c11c` the preview `./test --explain Tools/Reports/ci_cost_selection.py --json` assigned lint and Tool Tests. I compared that selection with Python discovery. The four `test_ci_cost*` modules contained 33 cases and `test_pr_change_counts` contained eight. The proposed row uses the same input and inventory. It illustrates the group size before adding consumers.

| Same edit | Python cases in the tool suite | Required checks selected |
| --- | --- | --- |
| Current preview | All 885 | Lint & Formatting and Tool Tests |
| After proof in 05 | 41 in Reports plus any outside consumers | Lint & Formatting and Tool Tests, plus any other consumer's required job |

The current job also runs Ruby, CircleCI helpers and shard validation. Check each obligation independently. These counts alone cannot establish safe omissions or savings.

The [observation code](../../Tools/CI/Sources/ci_observation.py) currently restores a flat test prefix. [Signing preflight](../../Tools/InstallerKit/Signing/Sources/signing_preflight.rb) checks optional app directories before validating them. The [CircleCI reader](../../Tools/Reports/Sources/ci_cost_circleci.py) joins workflow charges but discards attempt identities when constructing its summary. These are the main reasons to change discovery first, compare deployed callers and attach diagnostics before aggregating.

### Why did #808 run full?

I checked three artifacts from `29170c11c` on December 22. [GitHub classification](https://github.com/kyleve/Stuff/actions/runs/51113209978/job/157839287273) evaluated merge checkout `648d66843`. [CircleCI setup](https://app.circleci.com/workflow/d30a5db3-1c3c-499e-aedd-309397139a0f/job/e80552a8-a34e-4b5c-a648-73e1ee3020b2) evaluated the branch head. Both recorded `global_input` and the same five CircleCI file examples.

[The CircleCI verifier](https://app.circleci.com/workflow/757eccd3-61b8-46e6-b18c-7f6a2a71d3d7/job/80b98f5f-c904-429d-b242-032b961c543b) reported all 24 unit bundles and 85 snapshot suites across six bundles. The setup job and pipeline matched the verifier's record even though the workflow IDs differed. The coverage record contains the words “Full validation requested by setup” in its fallback field. Treating any nonempty fallback field as a failure would misclassify this required full run. The [weekly example](05-weekly-audit.md#5-add-weekly-evidence-to-the-existing-tables) uses the recorded cause. This pre-merge sample leaves the first ordinary PR and changed-main nightly checks open.

### Why move the selected web work?

At [5dca58946](https://github.com/kyleve/Stuff/tree/5dca58946130b826c4caa71f9badb9e74549995a) the [GitHub job](../../.github/workflows/ci.yml) runs Flyover browsers and all three sites’ type checks and units even for a WhereCore edit. Selecting the right sites first avoids paying for that work. For the checks that remain, the owner chose CircleCI macOS for its speed and compatibility with the existing references.

On December 22 we measured one full web job per runner on the same tree. All covered the same three workspaces, 141 unit tests and 364 browser cases, including five expected skips. Times include setup through verification and exclude queueing and upstream selection. Each block below represents about 30 seconds.

| Runner and job | Elapsed | Job time | Compute / total credits | Outcome |
| --- | --- | ---: | ---: | --- |
| [GitHub xcode-27](https://github.com/kyleve/Stuff/actions/runs/51119186488/job/157863058042) | `████████████████████████` | 12m 02s | Unknown | Passed |
| [CircleCI m4pro.medium](https://app.circleci.com/workflow/7ffffa7a-0842-48c9-a78a-d758a31d0b3d/job/22e63ae3-9d25-4b1c-a847-58cb9ccc10c5) | `███████████` | 5m 21s | 1,072 / 1,073 | Passed |
| [CircleCI Linux large](https://app.circleci.com/workflow/90321a8d-027f-42f9-99ef-e6ee99c6a6d8/job/6f224534-5635-4405-a96d-5e489d619661) | `██████████████████████████████` | 14m 54s | 299 / 309 | Seven rendering failures |

At the [historical rate](../../CI_COST.md#machines-and-rates), total job charges were about $0.64 on the CircleCI Mac and $0.19 on Linux. The weekly audit uses compute credits. Linux bundled browsers and needed 31 different images out of 52. A [fresh Linux worker](https://app.circleci.com/workflow/4e69ab7c-b802-4be7-8ef0-94b45ce81f57/job/7d179722-2a89-4a17-962e-06ca9962dbba) reproduced those 31 exactly and passed with temporary references. Keep the Mac images.

The Mac saved 6m 41s on web. [Tool Tests](https://github.com/kyleve/Stuff/actions/runs/51119186488/job/157863057983) finished 6m 45s after GitHub web, so that change alone would have saved no time on #808. The existing read-only CircleCI client listed the Mac trial’s job and four artifacts without credentials. The trials excluded production handoff and focused routes. [Phase 05](05-weekly-audit.md#3-run-selected-web-suites-on-one-circleci-mac) verifies those boundaries separately.

How often would both browser suites run? Among the 24 most recent successful PR runs of `ci.yml` through [run 4412](https://github.com/kyleve/Stuff/actions/runs/51119186488), one needed a retry and three skipped web. Of the 20 remaining jobs, nine ran Flyover browsers alone, nine ran Mosaic browsers alone and two ran both. This December 21–22 sample spans different selection policies and excludes failures. It describes recent usage only. Measure the actual mix after rollout.

## Planning horizon

The [15d outcome](15d-module-inputs.md#outcome) stops the handoff under [Q-31](#q-31). [16](16-suite-assignment.md#refinement-trigger) and [17](17-selection-cutover.md#resume-point) remain outlines. The next owner decision is whether to revisit selection from the build commands and required coverage. No rewrite or cutover is authorized.

The December 22 request covered planning, then execution through 12. The addition fixtures in [12](12-ci-configuration.md#execution-record) exercise the completed site and tool conventions together. After #815, the owner reopened the affected selection guarantees within 08, 11 and 12. Other phases retain their original scope.

[Phase 07](07-app-requests.md) delivered scoped requests followed by [shared discovery](07a-app-ownership.md#outcome), [one registration](07b-app-registration.md#outcome) and [measured focused execution](07c-focused-native.md#outcome). Further Python and Ruby performance work stays outside this phase.

Phase 06 landed in #812. The five original phases have implementation detail. On December 22 the owner authorized the switch immediately after merging #808. Check the first ordinary PR, changed-main nightly and scheduled report on the new model as they arrive. The [phase 05 resume point](05-weekly-audit.md#resume-point) owns this follow-up.

## Shared decisions

### Where should a new dependency live?

On December 23 the owner asked that [the CI design rule](../../Tools/AGENTS.md#ci-selection) guide every future change. **Design a well-structured monorepo with a small test selector.** A contributor should be able to add the next command, module or site using its own inputs and ordinary registration.

At each remaining step, first ask what the owner could expose through its build, layout, shared resource or executable input. Prefer a change both execution and selection use. When a check is cheap, measure the cost of running it more broadly against the rules needed to narrow it. Explain that policy separately from real dependencies. Keep unproven boundaries covered.

In each phase review, repeat the next similar addition. Record any shared edits, duplicate definitions or new special cases and why the owner cannot remove them. Apply this to discovery in 15c and 15d, assignment in 16 and retirement in 17. Avoid moving complexity into adapters or configuration.

### What counts as a correct selection?

On December 23 the owner chose a dependency graph as the source of required suites and requested revised acceptance criteria under [Q-29](#q-29). The existing selector keeps scheduling during migration. Its output is comparison evidence. **Success means every proven reader has a requirement and every unsupported skip is prevented.** Matching the old output or reducing the disagreement count to zero is unnecessary.

Judge each input and obligation before combining changes or applying fallback. Check both directions, including obligations the new graph adds. A common cause can account for many pairs if the evidence covers every affected reader.

| Finding | Required outcome in 15c–17 |
| --- | --- |
| A real reader or policy obligation | Keep it with its source and a test that fails if it is lost. A missing requirement blocks acceptance even when a full run would cover it. |
| An incidental match or a deliberately narrower contract | Demonstrate the actual inputs and exercise a nearby real dependency. Explain why removing this path still covers every other reader. |
| Ownership or a relationship remains uncertain | Warn, preserve broader work and show what information is missing. The replacement must detect the uncertainty without the old scanner. |
| Invalid policy, private access or a production dependency cycle in the execution tree | Report the offending source and fail validation. Historical uncertainty preserves coverage. |

Recheck these findings against each revision. Keep the evidence with tests and the execution record. Never use the disputed paths as a runtime exception list. [15c](15c-dependency-graph.md) proves what must run. [15d](15d-module-inputs.md#outcome) lost part of that proof. [16](16-suite-assignment.md) and [17](17-selection-cutover.md) would need it before assigning suites and retiring policy.

### Modules and test groups

[15b](15b-module-boundaries.md#what-identifies-a-module) follows production dependencies at the smallest conventional module boundary. The whole existing test group runs when any member requires it. Testing a group ends that dependency path. It does not imply that every sibling product changed. Use native project and package definitions where available and keep the existing model manifests. For tools, infer the group and module from directories. Share genuine code through imports and use additive declarations for relationships a build system cannot express simply.

Moving current app readers and preserving unsigned preflight during a move leave the grants, identities, registration authority and [deferred app policy](#q-13) unchanged.

### What should a command do?

On December 22 the owner asked us to reconsider inherited behavior throughout 13–17. Start with what a caller is trying to do. A build consumes inputs and produces an artifact. A test command checks behavior. An export creates content. Pages assembles a complete site, and the trusted workflow deploys it.

For each changed command, choose one documented way to request the operation. Keep an old name, flag or adapter only when an identified caller still needs it. Update the callers, examples, help and tests in the same change. A test of an old spelling can change. A test that prevents incomplete publication still needs an owner. Preserve coverage, public URLs, credentials and verifiable results. These constraints have consequences beyond the command itself.

### How a change reaches a runner

On December 22 the owner chose module and bundle granularity, language-owned dependencies and enforceable boundaries. This proposal replaces the fine-grained searches used to justify some skips in 08–12. Keep those checks until a replacement can detect an undeclared dependency. A directory convention by itself proves too little.

```mermaid
flowchart TD
    A["Changes and trees"] --> B["Inventory per tree"]
    M["Manifests and rules"] --> B
    B --> C["Affected modules"]
    C --> D["Required suites and reasons"]
    D --> E["Local"]
    D --> F["GitHub"]
    D --> G["CircleCI"]
    E --> H["Verify results"]
    F --> H
    G --> H
```

The arrows describe the proposed flow of information. The inventory reads package metadata and local declarations. Affected modules include downstream consumers. Each provider derives its own assignments and checks its own evidence. Linux can decide portable work and whether the native Mac is required. The Mac supplies SwiftPM facts before selecting iOS bundles. A missing native fact cannot authorize a Linux skip. Apple builds stay on CircleCI, selected sites share one CircleCI Mac and GitHub independently checks provider results.

Under [Q-30](#q-30), walk each version separately, then combine its required suites with the others. This supersedes the combined graph used by [15b](15b-module-boundaries.md#what-identifies-a-module) and proposed in the first 15c revision. Every dependency chain must hold in one version. Measure graph builds per distinct tree while keeping [14’s limits on repeated reads](14-repository-inventory.md#acceptance-and-verification). Retain all reasons and all unresolved risks. A reader found on the merge base, PR head, base tip or prospective merge may add work. Local edits also include the index and working tree. Only the intended execution checkout supplies runnable suites. A proven empty assignment needs evidence. Missing selection information widens coverage. Missing required results, contradictory assignments, invalid declarations and known omissions fail verification. These guarantees apply to every phase.

The [earlier stylesheet example](#when-one-site-changes-another) remains a safety test during migration. A genuinely shared style belongs to one shared resource. Each consumer names it in its build inputs or through a package dependency. An undeclared direct import must be caught before dropping reader inference. Combine the required suites from all changed inputs. [Q-13](#q-13) remains deferred for app registration and signing policy.

The design preserves existing retry, cancellation and publication authority. No new coordination protocol is proposed. Exercise stale attempts and partial output with deterministic tests. Reassess protocol verification before adding cross-run reuse or changing which attempt may deploy or retire a release.

For 08–12 follow [Tools guidance](../../Tools/AGENTS.md#ci-selection), the [testing skill](../../.agents/skills/running-tests/SKILL.md) and the [CI contract](../../.agents/references/environments.md). Paths in the plans describe the starting checkout. Update live callers and links as owners move. Run checks from the repository root. Make each step a verified commit, review the complete diff and record actual results and remaining limits before publication.

Keep the Linux preflight conservative. Derive SwiftPM ownership on a Mac. A Linux shortcut needs a validated boundary that cannot overlap a native input. Preserve evidence from both trees, actual merge content and the current provider attempt. Missing selection information widens coverage. Invalid policy, a demonstrated omission or missing results fail verification. A full run cannot excuse a proven violation.

The [existing specifications](../../Specifications/Where) concern product behavior. These phases preserve release locking, cancellation, retry identity and provider handoffs. Use deterministic failure fixtures for those existing contracts. If a step needs a new ordering guarantee, pause that change and [assess protocol verification](../../.agents/skills/planning/references/develop-plan.md#assess-protocol-verification) before changing it.

The owner selected the five-phase order and inference-first ownership on December 22. Grouping sites helps discovery. Keeping only a central list would repeat the problem when a new site appears. Putting a declaration in every directory would duplicate build metadata. Prefer inferred edges, a small number of additive exceptions and one shared policy that decides how to run checks.

During comparison the existing selector controls dispatch. The [acceptance rule](#what-counts-as-a-correct-selection) governs what must survive its retirement. Every move includes its callers, documentation, tests and rollback. The policy changes separately from mechanical moves. Refresh links in active plans when their targets move and preserve historical evidence with commit links.

On 2026-12-22 the owner expanded the earlier focus on existing worker flags to include the commands inside each job. This replaces the assumption that current job boundaries are fixed. Keep required check identities stable. Compare assignments in 01. During each migration, remove verified repeats while covering the same suites in the same environments. Defer new skips and changes to worker groupings until 05. In 05 place all selected web work for an attempt on one CircleCI Mac, including on full runs. A proven empty web selection uses no web Mac.

### When one site changes another

The table below describes the live rules. [15d](15d-module-inputs.md#what-did-enforcement-buy) tested a stricter contract. Both consumers would use the same shared resource through their build inputs or a package. Direct private access must fail. Historical readers still require coverage.

On December 22 the owner asked for a structural review after merging [#815](https://github.com/kyleve/Stuff/pull/815) and approved correcting selection in [#814](https://github.com/kyleve/Stuff/pull/814). A fourth site exposed a gap in R-17, R-20 and R-21. The web planner followed an import into InstallerKit, but the native selector and cache still assumed that the workspace directory enclosed the renderer. A passing web test could accompany an old snapshot fixture.

Keep the npm registration, one CircleCI web Mac and independent GitHub verification. Use the reader graph to determine which web files can change installer HTML. The native selector and fixture cache must consume that same result. Require positive evidence for private tests. A change that adds uncertainty can expand the required checks but cannot erase an existing one.

| Same edit to a fourth site's stylesheet | Web work | Native installer snapshot | Cached HTML |
| --- | --- | --- | --- |
| Only that site uses it | Fourth site | Skip | Reusable |
| InstallerKit imports it | Both sites | Run | Rebuild |
| Reader discovery fails | All sites | Retain | Invalidate on possible input changes |

The table describes a checkout containing the indicated readers. PR selection also looks for readers on the merge base, PR head, base branch tip and prospective merge. An import added only on main brings the snapshot back into the assignment. Only the web worker tests the prospective merge. The native builder renders and keys the fixture from the PR head.

Independent architecture and correctness review exposed the gap by tracing the same fourth site through each consumer. The [reader graph](../../Tools/CI/Sources/tool_consumers.py) now supplies one [renderer rule](../../Tools/CI/Sources/ci_paths.py) to classification, native selection and cache key generation. A fifth site needs no shared rule. Existing declarations can add test obligations. They cannot prove an input private.

Test and simplicity review caught computed directory reads, CSS embedded in Astro and an overly broad exemption for environment variables. The selector recognizes the generated installer catalog and widens for unknown file reads. A file reaching only an InstallerKit test can still retain snapshots. The graph identifies the workspace, and using only its shortest path could hide a second reader in production.

The local runner now uses the full site assignment when evidence is incomplete. See [site discovery](08-website-conventions.md#execution-record), [mixed local execution](11-suite-selection.md#execution-record) and [provider checks](12-ci-configuration.md#execution-record). Signing, provider authority and the earlier runner measurements stay unchanged.

## Questions and resolutions

### Q-01

**How far should weekly remediation go?** The owner answered on 2026-12-22 that a clear cause should also produce a separate fix PR. This settles R-08 in [phase 05](05-weekly-audit.md#when-to-prepare-a-fix). It supersedes a report-only interpretation. Status is `closed` after integration and review on 2026-12-22. No remaining blocker.

### Q-02

**Which ownership findings should block?** The owner answered on 2026-12-22 that gaps should warn, invalid declarations and unsafe skips should block, and uncertainty must keep full coverage. This settles R-03 and R-04 in [phase 01](01-explain-ownership.md#which-findings-stop-a-pr) and [phase 05](05-weekly-audit.md). Status is `closed` after integration and review on 2026-12-22. No remaining blocker.

### Q-03

**Should we revisit job boundaries, and where does iOS run?** On 2026-12-22 the owner approved mapping tests to jobs and cleaning up job boundaries, with CircleCI required for iOS because of its timely Xcode availability. R-09, R-10 and X-05 apply to the [suite inventory](01-explain-ownership.md#map-suites-to-workers), execution in 02–04 and [adoption in 05](05-weekly-audit.md#retire-one-rule-at-a-time). Status is `closed` after [review](#plan-review) on 2026-12-22. No remaining blocker.

### Q-04

**Where should tool tests live?** The owner answered on 2026-12-22. Status is `closed` after [review](#plan-review) on the same date. Put each group's tests beside its code, including `Tools/Reports/Tests`. Keep shared fixtures in `Tools/Tests`. R-06 requires changing discovery and named imports together before moving the first test. This replaces the provisional flat test layout in [03](03-developer-tools.md#2-change-discovery-before-moving-the-first-test).

### Q-05

**Should the old Where commands remain available?** The owner answered on 2026-12-22. Status is `closed` after [review](#plan-review) on the same date. Update all repository callers and remove the original `Where/` directory. The two relocated commands are the explicit exception to compatibility for old paths in [04](04-apple-and-specifications.md#4-move-the-rest-of-where-together). R-07 keeps their flags and effects. Root launchers stay stable.

### Q-06

**Should both browser suites share a Mac?** On 2026-12-22 the owner initially approved one matched split comparison with modest overhead for a meaningful gain. After [the provider trial](#why-move-the-selected-web-work), the owner accepted a longer combined job and withdrew the second Mac. This supersedes the experiment in the earlier revision. [Phase 05](05-weekly-audit.md#3-run-selected-web-suites-on-one-circleci-mac) uses one web Mac per selected attempt and no benchmark trigger. Status is `closed` for R-10 after [review](#plan-review) on the same date.

### Q-07

**How far should tool selection narrow once owners are proven?** The owner answered on 2026-12-22. Status is `closed` after [review](#plan-review) on the same date. A Reports edit must run Reports tests and every proven downstream consumer under existing required job names. [03](03-developer-tools.md#give-each-tool-suite-a-visible-owner) establishes the groups. [05](05-weekly-audit.md#retire-one-rule-at-a-time) enables verified reductions for R-01, R-08 and R-09.

### Q-08

**Where should BroadwayCatalog and RegionViewer live?** The owner answered on 2026-12-22. Status is `closed` after [review](#plan-review) on the same date. Keep each developer app beside its family. [04](04-apple-and-specifications.md#one-family-after-the-move) keeps BroadwayCatalog under Broadway and RegionViewer under Where for R-07. This resolves the possible exception to grouping by family.

### Q-09

**When should web validation move to CircleCI macOS?** On 2026-12-22 the owner chose phase 05 alongside per-site selection, after 03 and 04. The [measured full runs](#why-move-the-selected-web-work) informed the choice. Replace the assumed GitHub Mac placement in [05](05-weekly-audit.md#3-run-selected-web-suites-on-one-circleci-mac). Skip web for proven unrelated edits, include every affected site and downstream consumer, and keep full coverage for shared or uncertain inputs. Status is `closed` for R-01, R-03, R-09 and R-10 after [review](#plan-review) on the same date. This request changes the plan on #808 only.

### Q-10

**How should we decide which apps to sign?** On December 22 the owner requested the dependency graph and actual changes for automatic archives, replacing the Subway Mosaic exception. Explicit requests, publication gates and the weekly audit retain their existing scope. Integrated in R-11 and [06](06-ci-and-distribution.md). Status is `closed` after [review](#plan-review).

### Q-11

**How should a reviewer request a single install?** On December 22 the owner endorsed `installable:mrreview` alongside the existing broad label. [07](07-app-requests.md#what-happens-as-labels-change) makes each label additive, preserving existing broad requests. This extends Q-10 for explicit PRs and leaves automatic main selection unchanged. Status is `closed` after [review](#plan-review).

### Q-12

**When is one Mac preferable?** Status is `closed` for R-16. On December 22 the owner endorsed a matched comparison. The [07c trial and decision](07c-focused-native.md#outcome) found identical coverage on one Mac in 459.53 seconds versus 524.76 seconds across the builder and workers. Retain the focused route for this workload. Keep unmeasured workloads on the aggregate route. No general size threshold follows from this trial.

### Q-13

**Which parts of the shared tooling can we simplify as we add apps?** Status is `deferred`. On December 22 the owner chose to move on after reviewing [#814](https://github.com/kyleve/Stuff/pull/814). At `715d9e65b`, the PR added 822 net lines outside tests and documentation. This question does not block Phase 07 or its merge.

Revisit when the next app needs a change to shared tooling. Trace one change from [native dependency discovery](07a-app-ownership.md#outcome) through [CI verification](07c-focused-native.md#outcome) and [installer registration](07b-app-registration.md#outcome). Look for rules maintained in multiple places. Use the fourth-app fixture to check that any simplification preserves full coverage on uncertainty, evidence for skipped checks and signing authority on main.

### Q-14

**Where should tool implementations live?** Status is `closed` for R-18 after [review](#plan-review). On December 22 the owner chose consistent `Sources/` directories even for small tools, replacing the initial suggestion to leave implementations in group roots. [09](09-tool-sources.md) preserves public entry points and [10](10-region-generators.md) applies this to product tooling.

### Q-15

**When is an exception simpler?** Status is `closed` for R-01 and R-19 after [review](#plan-review). On December 22 the owner allowed small local declarations when inference is possible but complex. [10](10-region-generators.md) limits them to additional verified consumers. The decision preserves the prohibition on disabling checks.

### Q-16

**Who owns the Flyover manifest example?** Status is `closed` for R-22. On December 22 the owner chose to keep [the example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json) in Swift test fixtures. [Tuist](../../Tests/Project.swift) already includes it in FlyoverTests. Declare the [Python validator test](../../Tools/Flyover/Tests/test_flyover_schema.py) and [TypeScript catalog tests](../../Web/Flyover/tests/catalog.test.ts) as consumers. The stable example lets all three suites check the same export without generating it during a test. See [the boundary check](13-module-boundaries.md#what-is-a-module).

### Q-17

**Who owns the example release catalogs?** Status is `closed` for R-22. A maintainer can see how the install page handles a failed PR build without publishing an app. [Python test helpers](../../Tools/InstallerKit/Website/Fixtures/installer_update_fixtures.py) make nine fictional catalogs. [Local previews](../../Tools/InstallerKit/Website/Sources/installer_site_preview.py), the [website test](../../Web/InstallerKit/tests/site-data.test.ts) and [WebKit snapshots](../../Tools/Tests/Fixtures/installer_update_site_snapshots.py) use the same examples. On December 22 the owner chose to move the builders to InstallerKit and keep one shared set of examples. This keeps the Python-to-website handoff under test and avoids a second copy to refresh. See [the migration](13-module-boundaries.md#steps).

### Q-18

**Who owns installer artwork?** Status is `closed` for R-22. The [app registry](../../.github/installer-apps.json) points directly at Where's light and dark app icons. Mr Review's two PNGs live with InstallerKit so the site can display them without the optional app sources. Throw has no registered icon and gets a monogram. On December 22 the owner chose to keep those locations and use the registry as the authority. Selection and HTML caching must agree when any registered artwork changes. See [step 3](13-module-boundaries.md#steps).

### Q-19

**Which Flyover regressions belong to the website?** Status is `closed` for R-22. The [command regression](../../Apple/Shared/Flyover/Tools/Tests/flyover_test.sh) builds the viewer and exercises export and recovery. The [viewer units](../../Web/Flyover/tests/load-atlas.test.ts) exercise loading and error behavior. The standalone shell command includes those units. On December 22 the owner chose to put the loader test with the website and run the shell check for exporter and viewer production changes and changes to the check itself. A change to a viewer unit test alone can run the web suite. Daily publishing still exercises real captures. See [the four cases](13-module-boundaries.md#how-does-ci-verify-a-conditional-check).

### Q-20

**Who tests Subway Mosaic publication?** Status is `closed` for R-23. A working editor can still break when pages move from `/Stuff/subway-tile/` to `/subway-tile/`. On December 22 the owner proposed a Pages pipeline for additional sites and preferred rebuilding all sites if reuse added material complexity. Based on the [timings and external inputs](#what-gets-published-together), plan one setup, independently built sites and a single complete deployment. Keep PR checks scoped. Record per-site times before considering saved outputs. The proposed design puts the integration suite with Pages because it checks the combined output. This ownership is a planning recommendation. See [the fourth site](13-module-boundaries.md#publishing-a-fourth-site).

### Q-21

**How should RegionKit name its inputs?** Status is `closed` for R-22. A Python converter produces normalized boundaries. The [Ruby generator](../../Apple/Apps/Where/RegionKit/Tools/Sources/region_generator.rb) reads a local North American release to turn them into app resources. Adopting a release replaces the whole directory. A rule stored inside it could disappear and drop the offline check. A [declaration in the parent](../../Apple/Apps/Where/RegionKit/Tools/Boundaries/Inputs/.ciconfig) names the offline check. The [artwork compiler](../../Apple/Apps/Where/RegionKit/Tools/Artwork/sources.json) already lists its Swift sources. On December 22 the owner chose the existing one-line declaration and removal of repeated CI rules. A shared input manifest would require modifying the generator for little benefit while the input locations are stable. See [step 7](13-module-boundaries.md#steps).

### Q-22

**Should a module be an actual package?** Status is `closed` for R-22. On December 22 the owner preferred [a small Python and Ruby trial](13-module-boundaries.md#should-each-tool-become-a-package) before converting all tools. A workspace can expose an undeclared import. Packaging every group could add setup while leaving discovery in place. Test both risks and count removable logic per language. For TLA+ retain one existing manifest per concern. The [result](13-module-boundaries.md#probe-and-reader-trial) informs [14](14-repository-inventory.md#what-should-own-the-facts). Ordinary source imports hid missing package dependencies in both trials. Keep the existing tool layout.

Q-16 through Q-22 blocked the corresponding steps of 13. The owner answered them on December 22. They closed that day after [review](#plan-review) of the integrated decisions, [acceptance checks](13-module-boundaries.md#acceptance-and-verification) and their use in 14–17. Phase 13 subsequently completed the trial on macOS. Linux was unavailable for that comparison.

### Q-23

**Should a local installer build include Subway Mosaic?** Status is `closed` for R-27 after [review](#plan-review). On December 22 the owner chose installer-only output from the existing command. The initial draft preserved the [documented combined output](../../Web/InstallerKit/README.md#production-build). Move the [combined build to Pages](13-module-boundaries.md#who-builds-each-output). Migrate its workflow and document the changed output for anyone calling the old command directly.

### Q-24

**Which export paths should run regression tests?** Status is `closed` for R-27 after [review](#plan-review). On December 22 the owner chose to isolate both local and daily exports. The [command replay](#what-does-a-flyover-capture-actually-run) showed that filtering native tests left host and architecture checks active. [Both exports](13-module-boundaries.md#why-does-capture-use-the-test-runner) retain capture and artifact validation. Ordinary tests keep their existing responsibilities.

### Q-25

**How much compatibility should shape the design?** Status is `closed` for R-27 after [review](#plan-review). On December 22 the owner prioritized [predictable responsibilities](#what-should-a-command-do) over preserving commands and documentation that grew organically. The [package comparison](13-module-boundaries.md#should-each-tool-become-a-package) checks the cost of getting started. [Cutover](17-selection-cutover.md#refinement-trigger) checks whether old entry points are still justified.

### Q-26

**How should a reviewer know which version supplied a dependency?** Status is `closed` for R-02 and R-24 after [review](#plan-review) of [the preview](14-repository-inventory.md#what-will-the-preview-say) and [acceptance](14-repository-inventory.md#acceptance-and-verification). This blocked 14 until the explanation was specified. On December 22 the owner chose a short note for surprising cases and the source of each dependency in preview JSON. The owner asked how this applies to other branches. Automatic PR checks target `main` today. A local comparison accepts another base and also includes the index and working copy. A hypothetical single-path preview only inspects the working copy.

### Q-27

**May another group reach into a group's tests?** Status is `closed` for R-22 and R-25 after [review](#plan-review). This blocked 15 because skipping other groups is unsafe if they read a private test. On December 22 the owner chose a shared directory or module and rejection of other cross-group test access. Use [shared support](15-affected-modules.md#what-can-another-group-use) and [enforce the boundary](15-affected-modules.md#3-reject-private-dependencies). This replaces the proposed Testing-local helper directory. Product-owned shared examples keep their explicit readers under [Q-16](#q-16) and [Q-17](#q-17). Carry unresolved risks into 16 and prohibit narrower selection in 17 until resolved.

### Q-28

**Can several production modules share a test group?** Status is `closed` for R-18, R-22, R-25 and R-28 after [review](#plan-review). This blocked 15b because equating the two made a signing change reach Architecture. On December 23 the owner endorsed [separate identities](#modules-and-test-groups), the [InstallerKit responsibilities](15b-module-boundaries.md#what-belongs-in-installerkit) and the related cleanup, and requested a phase before 16. After reviewing the plan, the owner authorized [implementation](15b-module-boundaries.md#outcome).

### Q-29

**Must the replacement reproduce every old decision?** Status is `closed` for R-25 and R-28–29 after [review](#plan-review) of the shared rule and both downstream outlines. This blocked 15c because one edit can expose both a false match and a real omission. After the [235-path investigation](#what-do-the-235-differences-mean), the owner requested the proposed graph and [revised acceptance criteria](#what-counts-as-a-correct-selection) on December 23. Preserve real readers, justify intentional differences and keep uncertainty covered. This changes the refinement trigger for 16 and the cutover evidence for 17. It leaves 15b's historical results intact.

### Q-30

**Should the old scanner shape the replacement?** Status is `closed` for R-01, R-02, R-22 and R-24–29 after [review](#plan-review). This blocked 15c while the source of dependency information and the treatment of historical readers were changing. On December 23 the owner endorsed [starting from the build targets](#where-should-a-new-dependency-live) and requested a rewrite after [the experiments](#what-can-the-build-tools-already-tell-us). Use the old selector only for live dispatch during migration and comparison evidence. Preserve [Q-29](#q-29) and [version explanations](#q-26). Compare Tuist and Nx with smaller local alternatives under [bounded trials](15c-dependency-graph.md#2-test-how-much-the-build-tools-can-own). Adoption depends on the evidence. The trials have a conservative alternative, so the unknown results do not block planning.

### Q-31

**What would justify another iteration?** Status is `closed` for R-01, R-17, R-22 and R-24–30 after [review](#plan-review). On December 23 the owner authorized architectural changes, requested a plan for 15d after repeated growth and suggested starting over if it fails. This blocked the handoff from 15c. [15d](15d-module-inputs.md#decision) tested whether an enforced boundary can replace source analysis at a net reduction. The owner then shortened the trial to [three hours](15d-module-inputs.md#experiment-design) and requested execution. The [first checkpoint](15d-module-inputs.md#which-test-would-we-have-skipped) rejected the design under R-30. The experiment is complete. The requirement to simplify while preserving coverage remains unmet.

## Plan review

December 23, [shorter 15d trial](15d-module-inputs.md#experiment-design) against `942690520`. The owner requested a few hours. Independent reader `reader15d` confirmed the first-hour checkpoint and three-hour stop. Technical reviewer `tech15d` checked that incomplete verification blocks the handoff. The lead clarified that integration is verified in the disposable checkout before any commits reach the branch. The experiment and evidence requirements remain unchanged.

December 23, Phase 15d on [#814](https://github.com/kyleve/Stuff/pull/814) at `afea01a81`. [Q-31](#q-31) covers the experiment and its effect on 16–17. The lead rechecked the PR and [STU-407](https://linear.app/kve/issue/STU-407) before publication. Neither had new feedback.

- Early architecture reviewer `design15d` traced setup before installation and Astro’s links into the checkout. The trial now starts with actual rendered CSS and attempts to read omitted inputs.
- Independent reader `reader15d` distinguished the comparison from live scheduling, asked how stale HTML could pass and flagged ambiguous historical readers. The reviewer rechecked the revised examples, both outlines and the optional package route.
- Independent technical reviewer `tech15d` found that a full inventory request would invalidate the cold test and a raw import could survive into a strict merge. The reviewer rechecked the narrow command, historical cases, missing declarations, real browser checks and measurement rules. No planning blocker remains.
- The lead checked the [measurements](#what-did-we-pay-for-discovery), compared the four pages with the requirements and rendered the unchanged flow at 375 and 1,040 pixels. The experiment changes no ordering or publication authority. Existing retry rules stand. No prototype or new provider behavior was tested.

December 23, revised 15c on [#814](https://github.com/kyleve/Stuff/pull/814) against `2472d9c43`, including the guidance in `a13d2bf3f`. The owner requested planning and a standing design rule. [Q-30](#q-30) replaces the earlier design before execution.

- Independent reader `read_revised15c` asked what ordinary import discovery can retain, why `install` matched a directory and which older loads and Flyover export mattered. The reviewer rechecked the revised examples, links and native checkout explanation. The existing comparisons distinguish the two consumers and the different revisions.
- Independent technical reviewer `tech_revised15c` found that checking `Package.swift` alone cannot bind a Tuist export to the intended tree. The plan now checks evaluated inputs and glob membership. The review also caught a conflict between separate walks and the old combined graph count. Recheck confirmed the new per-tree limit and continued protection against repeated reads.
- The lead rechecked the saved Tuist export against the native reader, repeated the scanner experiment, verified the links and phase order and previewed the five-file change. The guidance checks passed. The existing pipeline diagram and coordination guarantees are unchanged. The tool trials, implementation tests and hosted comparisons remain future work.

December 23, Phase 15c against `497cf6240` on [#814](https://github.com/kyleve/Stuff/pull/814). The owner requested planning only. The lead repeated the [Mac replay](#what-do-the-235-differences-mean), checked the live `install` preview and reviewed [Q-29](#q-29) through assignment and cutover.

- Independent reader `reader15c` asked which groups depend on the command before fallback and which evidence requires a hosted run. The reviewer rechecked the examples, the 26 paths with differences in both directions and the repaired declaration case.
- Technical reviewers `prework15c` and `tech15c` traced hidden dependencies on the old scanner. The plan now tests an optional read without telling the selector who reads it, exercises unsafe modes and separates native and web discovery from live selection. On recheck `tech15c` confirmed the [19 relationships](#which-readers-must-the-graph-preserve) against source and saved results. The reviewer also confirmed that six private Reports edits select only Reports. No blocking issue remains.
- The lead checked links, identifiers and phase order. This review used existing repository evidence. No change to provider coordination or authority is planned. Implementation tests and hosted comparisons remain future work.

December 23, Phase 15b against `d32940bea` on [#814](https://github.com/kyleve/Stuff/pull/814). The lead reviewed the series order, [Q-28](#q-28), 15b and both affected outlines. The PR had no conversation, review or inline feedback at 05:53 Eastern.

- Independent reader `reader15b` needed the signing path, an example of a passing job with missing results and separate maintenance and coverage baselines. The revised examples and the limit on Pages inference passed rereading.
- Independent technical reviewer `tech15b` reproduced all five [comparison rows](#why-does-signing-reach-architecture). The review caught a preflight flag without a runnable job, identical archive bases, sibling test imports and consumers outside tool discovery. The reviewer rechecked the route, distinct histories, moved policy inputs and explicit cross-language checks. The lead also checked both controller layouts, the archive fixture, the new links and phase dependencies.
- This is a planning review. The replay uses the pinned Phase 15 inventory. No code moved, no product tests ran and there is no new provider evidence. Existing diagrams and coordination protocols are unchanged.

December 22, Phase 15 planning against `b87f84c44`. The lead checked the [reader experiments](#can-we-tell-which-file-a-test-reads) and the [production cycle](#which-products-use-each-other) against the source. This review covered the design. The [execution review](15-affected-modules.md#verification-and-review) records findings and corrections from the implementation.

- Independent reader `reader15` needed to see the missed reader beside the false match. The [opening comparison](15-affected-modules.md#deliverable) now shows both. [14](14-repository-inventory.md#which-version-answers-which-question) identifies the two checkouts and explains stacked PRs. The reader confirmed both revisions and the distinction between routine and migration checks.
- Independent technical reviewer `technical15` traced callers and found a transitive Flyover dependency, the shared model fixture and a risk of deriving expected suites from broad assignments. [The migration](15-affected-modules.md#2-give-shared-code-one-home) includes both helper chains. [The comparison](15-affected-modules.md#5-compare-without-changing-dispatch) separates positive reasons from actual coverage. Recheck also confirmed direct checks, isolation timing and the native manifest fallback. No blocking finding remains.
- The lead rechecked the links and the unchanged Phase 14 diagram at narrow and wide sizes. The table in 15 uses one Reports path throughout. No new provider coordination, publication authority or external tool needs a separate protocol or package trial.

December 22, Phase 14 planning against `07121ca2e`. The independent architecture review by `arch14` traced the same Reports preview through setup. A historical graph can add tests while an execution graph determines installs. The proposal separates these queries over the same data. Repository source, command traces and fixtures suffice for this internal refactor.

- Independent reader `reader14` needed the link between the HTML and the native snapshot and an example of a chain split across versions. The revised [worked example](14-repository-inventory.md#which-version-answers-which-question) explains the cache input and the [preview](14-repository-inventory.md#what-will-the-preview-say) shows both links. The reader confirmed the fixes and baseline link. A second pass clarified that setup is only previewed.
- Independent technical reviewer `tech14` checked the callers, later outlines and both diagram sizes. The web fixture alone could not prove native membership or cache behavior. [Step 1](14-repository-inventory.md#1-replay-the-same-inputs) now uses their own fixtures and exercises staged setup. [Step 2](14-repository-inventory.md#2-read-each-version-safely) starts stability checks before the diff and preserves ordered modes and untracked readers. The recheck found no blockers. The lead verified the different provider arguments, the local controls and all four existing tests. This review covers planning and the starting behavior. The proposed reader and hosted results still require implementation.

December 22 revision of `0c33f7ac7`. Q-23–25 blocked the corresponding command decisions until [13](13-module-boundaries.md), [16](16-suite-assignment.md) and [17](17-selection-cutover.md) were revised and rechecked. They closed on December 22. At review, 13 was ready and 14–17 remained outlines.

- Independent reader `capture_reader` prompted a clearer distinction between separating builds in 13 and changing PR selection in 17. The revised examples show the two outputs, the required result for a mixed edit and the two comparison baselines. Recheck clarified which actions need setup.
- Independent technical reviewer `capture_technical` checked the capture flags, test fixtures and deployment handoff. A retry can run old workflow code against new main. The plan moves the deployment flag to Pages and tests incompatible revisions in both directions. Recheck confirmed the repair. The lead clarified that the workflow adds Flyover after offline assembly.
- The [command replay](#what-does-a-flyover-capture-actually-run) used stand-ins. Both proposed shell examples parse in Bash and Zsh. No real export, release, deployment or trial ran.

On December 22 the lead reviewed the series against `4e74ed8fc`, including [13](13-module-boundaries.md) for execution and 14–17 for scope, dependencies and refinement. That review cleared Phase 13 for execution. The four outlines depend on the preceding results.

- Independent reader `boundary_plan_reader` asked which tree adds a requirement, which runs it and what proves completion. The revised pages trace the same stylesheet through 14–17. The reader rechecked those examples, the package comparison, offline builds and the distinction between an absent reason and permission to skip.
- Independent technical reviewer `boundary_technical13` identified assumptions tying publication to the editor, shell export to every viewer edit and extra suites to generator flags. [Phase 13](13-module-boundaries.md#changing-what-the-verifier-expects) now exercises a declaration the scanner cannot infer, both Pages execution routes and loss of a case before or after discovery. Recheck covered the offline command, browser checks, final artifact budget and release handoff.
- Local checks verified links, identifiers, dependencies, the 35-file baseline and the Mermaid rendering at 360 and 1024 pixels. GitHub rendering was not checked. These are planning checks. The package experiment, hosted comparisons and deployment behavior remain untested for this proposal.

During discovery at `4e74ed8fc`, a separate reader asked why keeping all group relationships still leaves gaps and how packaging affects a bilingual tool. The [examples](#which-dependencies-does-the-scanner-find) now follow the CI job catalog and the [InstallerKit languages](#what-can-standard-packaging-supply). Technical review reproduced the inventory and flagged three migration hazards. The current declaration cannot name web and Python consumers. Moving the loader unchanged would miss the TypeScript test glob. Moving the catalog builders under InstallerKit tests would exclude them from the current cache key. Step 3 restores the builders to the digest after exclusions. Steps 2 and 4 cover the declaration and loader changes.

After #815, independent readability review distinguished the historical Phase 07 checkpoint and the measured runner from the default for new apps. Architecture, simplicity and correctness reviews retraced the fourth site through execution, cache reuse and the local runner. Technical review of the [correction](#when-one-site-changes-another) added an existing site with a fixed route alongside the new workspace. Both must retain native work on the Linux preflight if they feed the renderer. The correction preserves the reviewed requirements and the original revision.

- December 22, 08–12 at `cc19035e3` — Independent reader `reader_812` asked for the InstallerKit test and production comparison, concrete paths and a mixed edit mapped to jobs. The reader rechecked all five plans and the overview after clarification. The RegionKit diagram now reads left to right at 390 and 1,100 pixels.
- Independent technical reviewer `technical_812` checked the same scope against the source. Corrections cover the sparse skip job, the 05 cutover dependency, empty-language evidence, cache invalidation, runner verification and declarations surviving release replacement. The reviewer rechecked the revisions. Local links, anchors and plan dependencies passed. These are planning checks. No implementation or hosted results are claimed for 08–12.

- December 22, 07a–c through `610594682` — Reviewed against `0303266cd`. Fixed missing script and standalone host edges, a mixed host command, and focused assignment verification. The [timing result](07c-focused-native.md#outcome) resolves Q-12. `python3 -m Tools.Testing.tool_tests --group Testing --group CI --group Icons --group Shared` passed 556 Python and 25 Ruby tests. The same runner with `--group InstallerKit --group Where` passed 225 Python and 40 Ruby tests. A final archive check on a built checkout caught ignored SwiftPM repositories in the Git query. The targeted graph and archive rerun passed 20 cases after the fix. All 83 CircleCI helper tests passed. The continuation compiled with a simulated focused selection. The snapshot plan, SwiftFormat, ShellCheck, web and Python lint, formatting and guidance checks passed. The full PR preview selected all 30 bundles. No production credentials were used for signing.
- December 22, 07a–c at `9ecbb93ff` — Independent reader `read7abc` prompted concrete build and registration cases and an explicit separation between the trial and the fourth app. Technical reviewer `tech7abc` verified the four bundles, focused and aggregate schemes on `b54af9877`, the symbol check flag and the optional reader boundary. The revised plans use the actual host and both trusted preflights. Rechecked the comparisons and references. This review preceded the trial.

- Phase 07, December 22 at `8557e1bc2` — Independent reader `reader07` rechecked the label transition example, path changes and experiment boundaries. Technical reviewer `tech07` checked the delivery and outlines against the controller and workflow, then rechecked independent retirement on failure, setup prerequisites and retained pages. Both passes covered the overview. No implementation or live behavior was verified during plan review.

- Phase 06, December 22 at `63f7d273f` — An independent reader asked for concrete before and after cases. A separate technical review identified status-only retirements, dropped queued events, setup evidence and trusted graph inputs. The [phase](06-ci-and-distribution.md) now covers each case.

- Readability, 2026-12-22 at `427dd0db6` — A fresh reader reviewed each of the five pages independently before the overview. They found ambiguity in the blocking rule, executable cutover, project layout and retry accounting. New installer, Where and retry examples and a clearer phase boundary resolved these issues on a second read of all six pages.
- Technical review, 2026-12-22 at `427dd0db6` with #807 at `3df6e794e` — A separate reviewer checked the five-phase dependency chain, scope and execution detail in 01 and 02. A generic full fallback could hide a Mac-only violation. Documentation reuse could overlook an inherited declaration. The editor move missed a publishing dependency. The revised plans specify the required failure paths, both merge trees, publication root and regression checks. The reader and technical reviewer rechecked 01 and 02. Clarified the Node pin and separated scheduled follow-up from pre-merge checks.
- Job assignment revision, 2026-12-22 against `8f1556edb` and the same source revisions — An independent reader found it unclear when duplicate calls would disappear or a browser split could ship. They rechecked all six pages after the Flyover example clarified what changes in 01, 02 and 05, then checked the handling of missing results.
- A separate technical reviewer checked all five phases and the overview. They found that a passing wrapper could hide a missing suite and a full CircleCI run could lose a setup violation. They rechecked the required results and failure cases, and the distinction between projected and measured browser costs. The final source check covered Playwright projects, pinned diffs with local manifests and the reuse callback. No outstanding findings for 01 or 02. Later phases were outlines at that review.
- On 2026-12-22 at `29170c11c`, the independent readability reviewer read 03, 04 and 05 individually before the overview. They found ambiguities around duplicate publication tests, family commands and the timing of live checks. They rechecked all four pages after the named-case, launcher and weekly examples were added and the rollout order clarified. No remaining readability findings.
- A separate technical reviewer checked all six pages against `29170c11c` and main `f1138923d` on 2026-12-22. The first draft tied local runs to GitHub variables, missed the InstallerKit test contract and could collide with CreditKit's host tests. Other findings covered path-sensitive reports, capture receipts, skipped native jobs and Mac-only diagnostics. The reader rechecked the updated explanations. The technical reviewer rechecked those fixes, the web experiment and rollout order. All decisions in Q-04 through Q-08 are integrated.
- The review at `29170c11c` covered sources, links, dependencies, guidance and selection previews. It preceded the separate provider trials. Post-merge checks remain open.

### Web runner revision

On 2026-12-22 at `5dca58946`, an independent reader reviewed 05, the 02 follow-up and this overview. The Flyover example now distinguishes skipped iOS from required web work. The reader rechecked the single Mac decision, fresh execution, reuse and both nightly milestones.

A separate technical reviewer reproduced the recent job counts and found that a retry could mix attempts and a manual control could test a different merge tree. The revised plan requires an explicit empty assignment, one identified pipeline for fresh work, matching trees for cost comparisons and verification of the web result even when iOS skips. The reviewer rechecked those changes. The live provider handoff and nightly remain execution checks.

## Review and delivery

Current proposal **Make module inputs replace discovery code** · `a9ec3783-47d8-4789-9a1a-ddbe4dd735bb` · [planning PR #814](https://github.com/kyleve/Stuff/pull/814) · [phase 15d](15d-module-inputs.md) · [negative result](15d-module-inputs.md#outcome).

The [first 15d revision](https://github.com/kyleve/Stuff/blob/9426905204359f1d127fa9aedf870849676356bc/Plans/2026-12-22-repository-ownership/15d-module-inputs.md) on [#814](https://github.com/kyleve/Stuff/pull/814), `28277523-f2d5-491a-a2f2-5d7e0acb8b98`, was superseded before execution when the owner shortened the trial.

Previous proposal **Select tests from the repository’s own targets** · `b4107b29-fa61-4eff-9a77-33a041ccda98` · [planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) · [phase 15c delivered](15c-dependency-graph.md#outcome). Phases 16–17 remain outlines.

The [first 15c proposal](https://github.com/kyleve/Stuff/blob/2472d9c43fc03f352ff6a7eb1937f9e002a24cf9/Plans/2026-12-22-repository-ownership/15c-dependency-graph.md) on [#814](https://github.com/kyleve/Stuff/pull/814), revision `9bb06b0c-88d2-40a9-af9d-2c027752fe08`, was superseded before execution under [Q-30](#q-30).

Previous proposal **Standardize module boundaries** · `a205e5c1-079e-4d89-b193-901b41cd3415` · [planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) · [phase 15b delivered](15b-module-boundaries.md#outcome). Phases 16–17 remain outlines.

Previous proposal **Select affected modules** · `85ea6377-be9e-4ad9-8978-98138a018534` · [planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) · [phase 15 delivered](15-affected-modules.md#outcome). Phases 16–17 remain outlines.

Previous proposal **Read each repository tree once** · `9dc0cfb5-9cd6-4285-8dee-4cbaf08ec14b` · [planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) · [phase 14 delivered](14-repository-inventory.md#outcome).

Previous proposal **Select modules and assign complete suites** · `537a8524-a7d5-430c-b0ab-f02857a5234e` · [planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) · phases 13–17. [13](13-module-boundaries.md#outcome) delivered.

Previous proposal **Add websites and tools without changing shared CI** · `e18ee4ab-a695-4be5-b671-033b3ab2f093` · [planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) · phases 08–12. The owner approved execution after reviewing the five plans at `b583fb45c`.

Previous proposal **Discover apps and verify focused execution** · `c7599829-926d-461e-b376-f47d582db0b3` · [#814](https://github.com/kyleve/Stuff/pull/814) expands the first Phase 07 proposal for 07a–c.

Previous proposal **Add an app without changing shared CI** · `d006eb4d-2134-451a-87d3-4684e319627e` · phase 07 and its 07a–c outlines. [Planning and implementation PR #814](https://github.com/kyleve/Stuff/pull/814) delivers [the scoped requests](07-app-requests.md#outcome). Follows [#812](https://github.com/kyleve/Stuff/pull/812).

Previous proposal **Simplify CI and distribution** · `094468a9-7141-49c7-9aa7-b15c7eb42d66` · phase 06. [PR #812](https://github.com/kyleve/Stuff/pull/812) owns planning and implementation. The [outcome](06-ci-and-distribution.md#outcome) records local verification and the rollout boundary.

Previous proposal **Select affected sites and run web checks on CircleCI macOS** · `af856041-013f-45b4-9067-2c58c75fd623` · [planning PR #808](https://github.com/kyleve/Stuff/pull/808) · phases 03, 04 and 05. [Implementation PR #808](https://github.com/kyleve/Stuff/pull/808) adopts this revision for 03, 04 and the independent work in 05. The 02 record links the later web decision.

Previous proposal **Move tools and Apple families, then verify narrower selection** · `2a79bf81-2a4d-4b92-92f1-758fa0d3d9c5` · [planning PR #808](https://github.com/kyleve/Stuff/pull/808) · phases 03, 04 and 05. This revision resolved the layout and weekly investigation decisions and proposed the now retired split comparison.

Previous proposal **Map suites to CI jobs** · `6772d972-97c3-4486-8e26-ade02537ca3f` · [planning PR #808](https://github.com/kyleve/Stuff/pull/808) · phases 01–05. This revision adds explicit suite assignment and CircleCI ownership. [Implementation PR #808](https://github.com/kyleve/Stuff/pull/808) adopts this revision for 01 and 02.

Initial proposal **Repository layout and test ownership** · `ea1f0eb1-19a9-4f72-b0c3-49ebce3ae8ec` · phases 01, 02, 03, 04 and 05. [Planning PR #808](https://github.com/kyleve/Stuff/pull/808) contains the [reviewed proposal](https://github.com/kyleve/Stuff/tree/1557ed770c36d0ccd8476fe089d7766f1c7e9f36/Plans/2026-12-22-repository-ownership). Record the implementing PR and adopted revision with each phase. Continue this series in its open PR, linking back after merge.

## Outcome

Phases 01–04 landed in [#808](https://github.com/kyleve/Stuff/pull/808). Use `./Apple/Apps/Where/install` and `./Apple/Apps/Where/archive` in private scripts. [Phase 05](05-weekly-audit.md#outcome) activates tool groups, site selection and the weekly investigation procedure. CircleCI runs hosted iOS and the selected web suites. GitHub verifies the web assignment, including an empty one.

[Phase 06](06-ci-and-distribution.md#outcome) landed in [#812](https://github.com/kyleve/Stuff/pull/812). Its [first main run](https://github.com/kyleve/Stuff/actions/runs/51179403020) published Where. [Phase 07](07-app-requests.md#outcome) adds requests for individual apps.

[Phases 08–12](12-ci-configuration.md#execution-record) make npm workspaces and adjacent tool tests discoverable without changes to shared CI. RegionKit now checks conversion separately from offline reproduction. For a mixed edit, local and hosted runners combine all known readers before choosing workers. Uncertain inputs retain broader coverage.

[Phases 13 through 15b](15b-module-boundaries.md#outcome) separate publishing from testing, reuse one inventory per tree and follow production modules to whole test groups. The comparison retains conservative coverage for unresolved readers. The live selector still determines assignments.

[15c](15c-dependency-graph.md#outcome) computes requirements independently. [15d](15d-module-inputs.md#outcome) rejected replacing web discovery with command restrictions. The live selector and HTML cache still own their decisions.
