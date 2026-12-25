# Repository boundaries and test coverage

**Run everything while we simplify the dependencies.** A signed build can exist on GitHub after a PR loses its `installable` label. [04](04-tools-and-delivery.md#review-and-verification) gives the release catalog one owner for deciding what to offer. It is complete on [#820](https://github.com/kyleve/Stuff/pull/820). [04a](04a-signing-and-publication.md) remains an outline for separating the signer from the code that verifies and publishes the binary.

Changing one Flyover color broke a [temporary installer reader on the target branch](https://github.com/kyleve/Stuff/blob/234062e862f356d2603dbcf98a566bffca14488d/Plans/2026-12-22-repository-ownership/15d-module-inputs.md#which-test-would-we-have-skipped). Changing a real Swift fixture broke a Flyover website test. [Turbo missed both](experiments.md#can-a-workspace-tool-see-a-real-cross-language-dependency) until we provided the missing inputs. A skipped test cannot tell us what it was about to read.

- [01 · Run every test](01-run-every-test.md) describes validation on the stack base.
- [02 · Test module boundaries](02-boundary-trials.md) links the [inventory](inventory.md), [reproduction steps](experiments.md) and [tool comparison](research.md).
- [02a · Normalize the layout](02a-normalize-layout.md) delivers the agreed subset of [#818](https://github.com/kyleve/Stuff/pull/818) in [#820](https://github.com/kyleve/Stuff/pull/820). [03 · Installer handoff](03-installer-handoff.md) is complete in the same PR.
- [03a · Flyover trial](03a-flyover-trial.md) reused one Where export in two Linux viewers. The [results](03a-flyover-trial.md#what-to-keep) support a dedicated capture scheme and the existing Python modules.

## Planning checkpoint

December 23, 2026. [#819](https://github.com/kyleve/Stuff/pull/819) at `6abeb1217` is the unmerged stack base. [01](01-run-every-test.md#hosted-verification) and [02](02-boundary-trials.md#progress-and-execution-record) are complete. This series follows [STU-407](https://linear.app/kve/issue/STU-407), [the earlier ownership plan](../2026-12-22-repository-ownership/README.md) and [#814](https://github.com/kyleve/Stuff/pull/814).

After the [layout trial](#research-and-evidence), the owner requested a separate stack step above #819. [02a](02a-normalize-layout.md#resume-point) is complete in [#820](https://github.com/kyleve/Stuff/pull/820). Both PRs remain open.

December 23, 2026. The owner requested a plan revision and consistency review after the InstallerKit and Pages trials. The [review](#installerkit-and-pages) closed the caller question and integrated the decisions on independent products and one deployment queue. The [remaining questions](#questions-and-resolutions) affect later outlines.

December 23. [03](03-installer-handoff.md#progress-and-execution-record) is complete in [#820](https://github.com/kyleve/Stuff/pull/820). The [reassessment](03-installer-handoff.md#decision-after-the-trial) weighs the extra tooling against the failures it caught. Signing authority, Pages deployment and the run-all policy are unchanged.

December 23. The owner authorized only [03a](03a-flyover-trial.md#progress-and-resume-point) after the InstallerKit handoff. [#820](https://github.com/kyleve/Stuff/pull/820) now contains the [reviewed evidence](https://github.com/kyleve/Stuff/commit/a579023da3e66eec7a8d894ed86b1cd266ce8b73). The prototype is gone.

December 25. The owner requested the [dependency rule](#does-this-dependency-need-to-exist) and a narrow proposal after 03a. [Review](#removing-unnecessary-dependencies) closed [Q-23](#questions-and-resolutions).

December 25. The owner asked to reconsider [04 and 04a](#why-start-with-the-catalog) before implementation. [Review and offline trials](#reviewing-the-receipt) closed Q-24.

December 25. The owner authorized [04 only](04-tools-and-delivery.md#progress-and-execution-record) under [the reviewed plan](https://github.com/kyleve/Stuff/commit/d8e56953f7b2b3ec195ae0a2a1eab7af7e59c735). The [verified implementation](https://github.com/kyleve/Stuff/commit/b7fa565cf8e9b563823e9d26036cd0013294b6ed) is on [#820](https://github.com/kyleve/Stuff/pull/820) above the unchanged #819. Both PRs remain open. [The next handoff](04-tools-and-delivery.md#resume-point) awaits owner direction.

## User stories

| ID | Who needs what |
| --- | --- |
| US-01 | A contributor can use a small explicit local scope, then rely on complete coverage when a PR reaches the bottom of a stack. |
| US-02 | An app or site maintainer can identify the producer, consumers, tests and release path of an output before changing it. |
| US-03 | A tools maintainer can add a package and prove its dependencies with its real runner, without teaching a classifier another language. |
| US-04 | A maintainer can release one website without waiting for an unrelated broken build or losing another product's successful release. |

## Requirements

| ID | Required result | Story | Delivery |
| --- | --- | --- | --- |
| R-01 | Delete automatic test selection, reuse and skipped-work evidence. Validate every ordinary bottom PR and main push including documentation. Keep basic upper checks and the explicit PR opt-out. | US-01 | [01](01-run-every-test.md) |
| R-02 | Plain `./test` checks every model and runs host, architecture, unit and snapshot tests. Retain explicit scopes and artifact execution. | US-01 | [01](01-run-every-test.md) |
| R-03 | Keep signed publication separate. Plan an archive for every eligible app on main. Keep the existing validation providers in this step. | US-02 | [01](01-run-every-test.md), preserved by [04](04-tools-and-delivery.md) and [04a](04a-signing-and-publication.md) |
| R-04 | Inventory languages, products and responsibilities, including generators, checks, shared data, tools and publication. Compare real repositories and build tools. | US-02, US-03 | [02](02-boundary-trials.md) |
| R-05 | Try local Python and Ruby packages and reproduce the missing stylesheet reader. Explain what simpler structure can prevent and where full coverage must remain. | US-03 | [02](02-boundary-trials.md) |
| R-06 | Design explicit boundaries for developer tooling, InstallerKit, Flyover and RegionKit. Plan moving the remaining Mac jobs to CircleCI and eventual test selection. | US-01–03 | [02](02-boundary-trials.md), [03a trial](03a-flyover-trial.md), [03–08](#execution-order-and-planning-horizon) |
| R-07 | Design for a small pinned bootstrap, an installer handoff first, then whole bundles, workspaces and package suites with uncertain consumers kept together. | US-01–03 | [03](03-installer-handoff.md), [03a](03a-flyover-trial.md), [04](04-tools-and-delivery.md), [04a](04a-signing-and-publication.md), [08](08-affected-checks.md) |
| R-08 | Make the app host and each private test helper easy to find without changing what builds, runs or ships. | US-01–03 | [02a](02a-normalize-layout.md) |
| R-09 | Keep the native updater scoped to its host and the web library open to all registered apps. Validate retained history, publish the feed, exact manifests and rendered pages together, and preserve existing URLs. | US-02, US-03 | [03](03-installer-handoff.md), [04](04-tools-and-delivery.md), [04a](04a-signing-and-publication.md), [05](05-flyover-and-pages.md), [05a](05a-pages-deployment.md), [08](08-affected-checks.md) |
| R-10 | Build and check three independent products. Verify a complete Pages tree offline. In production reuse the verified deployed versions of unchanged products. | US-04 | [05](05-flyover-and-pages.md), [05a](05a-pages-deployment.md), [08](08-affected-checks.md) |
| R-11 | Keep candidates and rollback copies private. Queue the complete publication step. Preserve unrelated releases, detect late work and recover interrupted deployments. | US-04 | [05a](05a-pages-deployment.md), [08](08-affected-checks.md) |
| R-12 | For each dependency we remove, run the real consumer without it. Show that breaking a required input or restoring a forbidden dependency still fails. | US-01–04 | [04 through 08, including 04a and 05a](#execution-order-and-planning-horizon) |
| R-13 | Keep binary publication and catalog changes independently testable. Choose release notes from accepted builds of the same app and channel. Progress and retirement need no binary. | US-02, US-03 | [04](04-tools-and-delivery.md), [04a](04a-signing-and-publication.md) |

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

## Shared decisions

**Consistent responsibilities across languages, with idiomatic structure within each language.** Give the shipping host a distinct `App/` directory alongside the product's modules. Keep a private test helper with its tests. Retain Swift's `Sources/` and the websites' `src/` and `tests/`. When a tool becomes a package, go directly to Python's `src/<package>/` or Ruby's `lib/`. The owner chose this sequence after comparing [the two layouts](#research-and-evidence) on December 23.

### Does this dependency need to exist?

**Whenever we find ourselves adding a special case to represent a dependency, we should first investigate whether that dependency needs to exist.**

Trace an ordinary command from setup to the result someone uses. Ask what information its consumer actually needs. A Where capture needs a simulator. It built an unrelated installer fixture because a test scheme prepared both targets. Filtering the tests came too late. By contrast, Swift, Python and the viewer all check the [same manifest example](../../Apple/Shared/Flyover/Tests/Fixtures/manifest-v1.json). Changing that example really does concern all three.

- **Remove the unnecessary work at its source.** Use ordinary one-way imports within one tool. Pass verified files when producers can run independently. Require installation when it protects a real consumer. [03 and 03a](03a-flyover-trial.md#what-to-keep) justify keeping InstallerKit's installed package and using Flyover's existing modules.
- **Prove the difference.** Deny the unwanted input from setup through the real command. Break an input it still needs or restore the unwanted read and require a visible failure. Keep the smallest useful regression check with the owner. A successful isolated helper says little about its caller.
- **Keep the remaining dependencies visible.** Source imports and actual build inputs are distinct. A shared runner can schedule independent checks together. Permission to publish is a separate decision. Let the existing build or producer declare a real input. When readers cannot be bounded, run them together and explain why. Avoid a second list of paths for a selector.

### Which responsibilities belong together?

| Responsibility | Proposed owner and allowed direction |
| --- | --- |
| Values and formats | Pure libraries define identifiers, file formats and validation. No checkout search, deployment calls, secrets or test imports. |
| Products and producers | Swift targets, sites and private tool packages depend on those definitions. A producer accepts named inputs and emits a complete output. Runtime code consumes data without importing its generator. |
| Integration | Thin app hosts, command entry points and provider adapters compose libraries, supply files and own effects. Shared transport does not import product policy. |
| Checks | Unit suites import their owner. Integration checks consume real outputs. A consumer owns its tests and local fixtures. Put deliberately shared examples with the versioned contract. |
| Operations | CI chooses machines and assembles results. Trusted controllers independently decide eligibility, publish, recover or retire. No dependency from policy back into CI. |

Keep [SwiftPM](../../Package.swift), [Tuist](../../Workspace.swift) and [npm workspaces](../../package.json) as build owners. The [language trials](experiments.md#will-a-package-catch-a-missing-import-dependency) support local Python distributions and Ruby gems with consumer-specific checks. Prefer Python for new tool policy, Ruby where it has a real advantage and shell for bootstrap. Keep public commands, tested behavior and narrow privileges.

When another consumer needs the isolation, migrate one command with its tests. Examples include shared CircleCI transport and a local Ruby gem for file transactions used by agents, icons and regions. Keep transport free of product policy, reporting independent of publication and private helpers beside their tests. Neither migration is required for InstallerKit.

### Who owns an installer release?

The app and the website answer different questions about the same release history. The app knows what is installed. The website shows the latest build of each active channel. The catalog records which releases are available, including when a replacement fails or a PR retires.

| Responsibility | Inputs and result |
| --- | --- |
| [Distribution policy](../../Tools/InstallerKit/distribution_policy.py) | Event, app registration and observed branch or PR state → request a build, retire a PR or do nothing. Trusted commands fetch facts and act on the result. |
| Builder and signer | Approved app, revision, channel and run identity → stamped, signed IPA on [CircleCI](../../Tools/InstallerKit/circleci_archive.py). |
| Binary publisher | Verified IPA and fresh permission → verified [GitHub Release](../../Tools/InstallerKit/github_releases.py) on Stuff and a receipt identifying that build. |
| [Git history](../../Tools/InstallerKit/git_history.py) | Source revision and optional previous revision in a repository → commit IDs, subjects and evidence of incomplete or rewritten history. |
| [Catalog manager](../../Tools/InstallerKit/catalog_manager.py) | Current catalog and one authorized change → next catalog or stop. It selects the previous release for this app and channel. |
| [Catalog writer](../../Tools/InstallerKit/catalog_writer.py) | Load one revision, recheck live facts, apply the edit, save if changed and request Pages when needed. Recompute after a conflict. |
| Installation files | [03's producer](03-installer-handoff.md#one-catalog-two-outputs) validates retained history and emits public `updates.json` and an exact `.plist` manifest for every retained release on an active channel. |
| Website | The same catalog, registration and artwork → private `site.json` and images → [Astro](../../Web/InstallerKit/README.md) library, app and channel pages. Join the pages and installation files from one catalog revision. |
| Embedded updater | [InstallerKit](../../Apple/Shared/InstallerKit/README.md) reads the public feed. [InstallerKitUI](../../Apple/Shared/InstallerKitUI/README.md) shows builds of the host app. The host owns identity, branding and navigation. |
| Pages publisher | [05](05-flyover-and-pages.md) prepares independent products. [05a](05a-pages-deployment.md) queues each change with verified deployed companions from private storage. Stuff keeps the public site. Today an editor failure can still delay an installer deployment. |

These are responsibilities. Several can share an ordinary module or run in the same CI job. Keep each rule in one place, give its callers only the inputs they need and test each handoff with a real producer output. Reusing deployed products never authorizes skipping validation.

### Why start with the catalog?

Use the existing **publication receipt** as the boundary. It records which binary reached GitHub. It cannot decide what users can install. A retirement needs no receipt from a new build. A replacement whose upload succeeded can still fail its final PR check.

[04](04-tools-and-delivery.md#review-and-verification) proved the receiving side first. In a replay, the writer accepted the receipt while the label was present. It skipped the same receipt after the label disappeared. [04a](04a-signing-and-publication.md) can change how the binary reaches GitHub and verify its output against this consumer.

The [earlier proposal](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/04-tools-and-delivery.md) would have removed seven imports but left catalog edits and retries together in a storage module. Changing both sides at once would also put the signing checks in play while the catalog rules move. Keep the import tests as regression checks and leave the signing changes for a separate review.

### What remains for InstallerKit?

[03](03-installer-handoff.md) separated the website inputs from the installation files. The [comparison](03a-flyover-trial.md#what-to-keep) settled the package question. The table tracks completed work and the remaining handoffs.

| Follow-up | Where it belongs | How to tell it helped |
| --- | --- | --- |
| Package cost reviewed | [03a · Flyover trial](03a-flyover-trial.md#what-to-keep) | Keep the installed catalog and pre-mise adapters. Passing the workspace directly preserved all 144 files with registered artwork. |
| Release catalog verified | [04 · Catalog changes](04-tools-and-delivery.md#review-and-verification) | A conflict forced a fresh comparison and approval. Retirement worked in memory. Each command ran with the other blocked. |
| Produce and publish the IPA | [04a · Signed builds](04a-signing-and-publication.md) | Verify the same build at staging, download and publication. Keep the signer free of repository write access. |
| Separate website builds | [05 · Website products](05-flyover-and-pages.md#which-output-does-each-product-own) | The installer builds when Station Type is broken. Flyover can build without an installer directory. [05a](05a-pages-deployment.md) owns releasing those products independently. |

## Research and evidence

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

**Why test a real Flyover export?** At `ec256132d`, [a synthetic Where atlas](../../Tools/Flyover/Tests/Support/flyover_bundle_support.py) passed bundle validation. [Dev mode’s copy step](../../Tools/Flyover/flyover_site.py) kept two of six allowed files, the manifest and a PNG. Removing only the old stylesheet still failed validation before the copy. That small example exposed a dependency on a file the viewer would replace. [03a](03a-flyover-trial.md#did-both-viewers-reuse-the-capture) tested a real export with two viewers. Older releases still need their own checks.

**Why two installer outputs?** In [the follow-up trials](experiments.md#installerkit-follow-up-on-the-normalized-layout), removing installation files from Astro's inputs preserved all 144 assembled files. A synthetic error in an older release broke two Swift readers without changing the displayed website data. Replacing the installer preserved all 24 sibling files. A [fresh Python environment still reused stale code](experiments.md#will-a-new-environment-pick-up-edited-source) until we bypassed uv's cache. These experiments used local files. [The queue example](05a-pages-deployment.md#which-work-waits) illustrates the proposed ordering.

**Which moves help the next change?** We replayed the layout from #818 (`56df6b148`) over #819 (`6abeb1217`) in disposable checkouts. The adapted replay touched 295 files. The host and four private helpers alone touched 68 before documentation updates. Both preserved all 115 original production Python import pairs after matching moved files. The full version added nine Python launchers and rewrote six imports of `prepare_site` that [03](03-installer-handoff.md) would need to revisit. Both starting layouts produced identical package sources and 12 identical offline pages in the [installer trial](experiments.md#can-the-installer-site-consume-an-artifact).

In both layouts, a deliberately failing test in `Presentation/tests` left the InstallerKit Python inventory at 188. Direct discovery failed as expected. Moving that test into the group's `Tests/` raised the count to 189. The [required tool job](../../.github/workflows/ci.yml) now runs the installed package tests explicitly. Separately, a five-file Ruby extraction reproduced the RegionKit cycle removal, passing 17 tests and reproducing 385 geometry files and 79 catalog nodes. Evaluate it in [06](06-region-release.md). We discarded all prototypes.

[The tool comparison](research.md) covers the practices of Dropbox, Meta, Tinder, Shopify and Uber and the cost of taking over their prerequisites. Borrow graph extraction from the real build and evaluate each revision separately. Start without another task registry. Keep selection off until the command performing the work actually uses the declared inputs.

[The evaluated Apple graph](inventory.md#how-far-does-a-native-edit-travel) distinguishes 24 logical unit bundles from 13 full-scheme targets. A Flyover edit reaches four unit bundles. Treating the group as indivisible would run 15. A target count cannot predict Mac savings. [The historical baseline](../../CI_COST.md#what-a-full-run-costs) attributed 62.6% of native credits to snapshots.

## Execution order and planning horizon

[01](01-run-every-test.md), [02](02-boundary-trials.md), [02a](02a-normalize-layout.md), [03](03-installer-handoff.md), [03a](03a-flyover-trial.md) and [04](04-tools-and-delivery.md) are complete. [04a](04a-signing-and-publication.md#refinement-trigger-and-resume-point) and later phases remain outlines.

| Proposed order | Stopping point |
| --- | --- |
| [02a · App and test layout](02a-normalize-layout.md) | Where host and private test helpers with their callers. Keep existing package roots and commands. |
| [03 · Installer handoff](03-installer-handoff.md) | One installed Python project, separate install and web outputs, and an unchanged WebKit fixture contract. |
| [03a · Flyover trial](03a-flyover-trial.md) | Test capture and viewer independence in both directions. Compare the tooling needed with 03 and discard the prototype. |
| [04 · Release catalog](04-tools-and-delivery.md) | Handle a receipt, progress, cleanup and retirement through one writer. Verify the resulting catalog and site request. |
| [04a · Signed builds](04a-signing-and-publication.md) | Verify and publish one signed build through the existing receipt. Exercise 04’s real consumer. |
| [05 · Website products](05-flyover-and-pages.md) | Separate capture from the viewer. Build three verified products and check their combined tree offline. |
| [05a · Queued Pages publication](05a-pages-deployment.md) | Use private release assets and a scoped GitHub App. Serialize read, assembly, deployment and recording of the live versions. |
| [06 · RegionKit](06-region-release.md) | Keep offline generation reproducible and adoption explicit. Independent of the web work. |
| [07 · Mac validation](07-circleci-macos.md) | Equivalent required checks on CircleCI before retiring GitHub Mac jobs. Independent of packaging. |
| [08 · Affected checks](08-affected-checks.md) | First measure what could be saved. If worthwhile, compare predictions with forced results for one family. Keep all required checks running. |

[04](04-tools-and-delivery.md) needs 03. Only [04a](04a-signing-and-publication.md) depends on 04. [05](05-flyover-and-pages.md) needs 03 and 03a. Only 05a waits for 05. RegionKit and Mac validation can proceed independently. The first comparison in 08 needs neither live deployments nor completion of 04–07. Include each new consumer once it exists.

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
| Q-10 | closed | Previously deferred. The December 23 [caller trace](03-installer-handoff.md#which-callers-must-keep-working) identified pre-mise and main-checkout callers. Preserve all deployed commands through 03. Rechecked both command names on main and the stack on December 25. | R-03, R-07. [Trial](experiments.md#can-the-controller-still-start). Reopen before removing an interface in [04](04-tools-and-delivery.md) or [04a](04a-signing-and-publication.md). |
| Q-11 | deferred | What older atlas and viewer combinations must be served? | R-06. The one pair in 03a cannot settle this. Replay retained releases [before choosing the production split](05-flyover-and-pages.md#refinement-trigger-and-resume-point). |
| Q-12 | deferred | Can a smaller generator remove a language crossing and still reproduce the release? | R-06. Compare offline output and recovery in [06](06-region-release.md) before replacing code. |
| Q-13 | deferred | Which trigger and required check names work across real stack events? | R-06. [#820’s upper checks](02a-normalize-layout.md#hosted-verification) give one observation. Verify all triggers and provider identities before the settings change in [07](07-circleci-macos.md). |
| Q-14 | deferred | How much time and spend can a safe installer-only decision actually save? | R-06, R-07. Collect paired runs in [08](08-affected-checks.md) before enabling any skip. |
| Q-15 | closed | Owner, December 23. After the trial, extend Q-01 to implement the focused layout from Q-05 above #819. | R-08. [02a](02a-normalize-layout.md) covers the host and private helpers. [03](03-installer-handoff.md) still owns packaging. |
| Q-16 | closed | Owner, December 23. Keep the per-app updater and the cross-app website. | R-09. [Ownership](#who-owns-an-installer-release), [03](03-installer-handoff.md) and [04](04-tools-and-delivery.md). |
| Q-17 | closed | Owner, December 23. Release products independently on one site, reusing verified outputs. | R-10. [05](05-flyover-and-pages.md) and [05a](05a-pages-deployment.md). |
| Q-18 | closed | Owner, December 23. Use a separate private repository, Release assets and a dedicated GitHub App. Keep public IPA downloads and URLs. | R-09–11. [Storage and authority](05a-pages-deployment.md#who-stores-and-publishes-what). No provisioning in this revision. |
| Q-19 | closed | Owner, December 23. Build in parallel and queue deployments through GitHub Actions. | R-11. [05a](05a-pages-deployment.md#which-work-waits) reads deployed versions inside the queue. |
| Q-20 | deferred | How will the publisher prove the last successful set after interruption and order same-product requests, including rollback? | R-11. Before [05a](05a-pages-deployment.md#refinement-trigger-and-resume-point) is ready, rehearse recovery, initial seeding, old workflow retries, cutover and retention against 05's actual artifacts. No effect on 03. |
| Q-21 | closed | Owner, December 23. Plan the Flyover comparison next. Keep the three [InstallerKit follow-ups](#what-remains-for-installerkit) visible. | R-06–07, R-09–10. [03a](03a-flyover-trial.md) was a disposable experiment. 04 and 05 stayed outlines during the trial. |
| Q-22 | closed | Which parts of 03 help separate Flyover capture from the viewer, and what can we simplify in InstallerKit? | R-06–07. [03a’s measurements](03a-flyover-trial.md#what-to-keep) support verified files, existing Flyover modules and a direct workspace argument in [05](05-flyover-and-pages.md#can-the-viewer-run-without-capture). Keep InstallerKit’s installed consumer. |
| Q-23 | closed | Owner, December 25. Investigate removing dependencies before adding special cases. Apply the [rule](#does-this-dependency-need-to-exist) to the remaining work. | R-03, R-06–07, R-09–12. Detail only [04](04-tools-and-delivery.md). Keep wider release changes in [04a](04a-signing-and-publication.md). [Reviewed](#removing-unnecessary-dependencies) for planning only. |
| Q-24 | closed | Owner, December 25. Organize InstallerKit around [who owns each decision](#who-owns-an-installer-release) and reconsider 04 and 04a before implementation. | R-03, R-06–07, R-09, R-12–13. [Receipt trials and review](#reviewing-the-receipt) support the catalog first in 04 and the binary producer in 04a. No blocker for 04. |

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
- A separate technical review traced [05](05-flyover-and-pages.md#can-the-viewer-run-without-capture) through the full export, host scripts and `StuffTestHost`. Clarified where the first build stopped and which wrapper calls still need Astro. Rechecked those paths and the simulated interruption. Closed Q-22. [Older release support](05-flyover-and-pages.md#refinement-trigger-and-resume-point) stays deferred under Q-11.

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

## Review and delivery

Revision `6f1f72e0-a81f-455c-9fd7-27ae8f5392a9` began in [the reviewed plan](https://github.com/kyleve/Stuff/commit/fcc478d6ba4799ba765a4ef4c7d57801a4627b0d). [PR #819](https://github.com/kyleve/Stuff/pull/819) delivers 01 and 02. The [first verified head](https://github.com/kyleve/Stuff/tree/95005b342c42ccafa4a69abc844c18e290f707e8) contains the reset and proposal. The PR stays open as a base for further work. [STU-407](https://linear.app/kve/issue/STU-407) remains In Review because selective execution is still an open problem.

Revision `068ba988-f427-4ee0-bed4-0502a0a0b41d` adds [02a](02a-normalize-layout.md) on top of #819 in [the reviewed proposal](https://github.com/kyleve/Stuff/commit/2b99efc5c6d4ad511a63736a95182fb01132ffcf). [PR #820](https://github.com/kyleve/Stuff/pull/820) delivers [the reviewed implementation](https://github.com/kyleve/Stuff/tree/214c1fb613802c67cdd76bbc47540eff93fe2b23). The earlier deliveries keep their original revision.

Revision `91b25f5f-ec67-43e4-8e02-01dbd131d36d` in [#820](https://github.com/kyleve/Stuff/pull/820) covers [the reviewed plans](https://github.com/kyleve/Stuff/commit/effb34f1eaaaebeb8376b087f0f5de57bf42112a) for 03, 04, 05, 05a and 08. The [phase 03 implementation](https://github.com/kyleve/Stuff/tree/be397441a2638875ad6f6d8280a0e6a7e6234022) follows that revision. The host and helper changes above retain their reviewed 02a revision.

Revision `a1785af2-c03a-4138-8b89-9900edff6b36` in [#820](https://github.com/kyleve/Stuff/pull/820) introduced [the 03a comparison](https://github.com/kyleve/Stuff/commit/2d19971e902b8eae0b5442a60576caa1b6d4ef35). The [verified trial](https://github.com/kyleve/Stuff/tree/a579023da3e66eec7a8d894ed86b1cd266ce8b73) informs [05’s packaging choice](05-flyover-and-pages.md#can-the-viewer-run-without-capture). The delivered 03 work retains its original revision.

Revision `edee73b7-868d-4773-8c77-1058ad6f0133` in [#820](https://github.com/kyleve/Stuff/pull/820) applies the [dependency decision](#does-this-dependency-need-to-exist) to [the original 04 proposal](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/04-tools-and-delivery.md) and the [04a through 08 outlines](https://github.com/kyleve/Stuff/blob/88141d4a5a834e6e50d9c7adeeb475c6f36ec0b3/Plans/2026-12-23-repository-boundaries/README.md#execution-order-and-planning-horizon). Work through 03a retains its original revisions.

Revision `eae07cfa-0c71-406a-8ca8-e2f4b21b1bc5` in [#820](https://github.com/kyleve/Stuff/pull/820) revises [04](04-tools-and-delivery.md) and the [04a outline](04a-signing-and-publication.md) around [the publication receipt](#why-start-with-the-catalog). The same PR delivers [04](04-tools-and-delivery.md#final-checks). The other phases retain their earlier revisions.
