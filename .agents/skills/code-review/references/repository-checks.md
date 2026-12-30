# Repository review checks

Choose only the examples that could expose a mistake in this diff. Linked owners define the rules and exceptions.

## Ordinary path

- **[Exhaustive decisions](../../../../.agents/references/modeling-state.md#what-happens-when-a-case-is-added).** Add a hypothetical case, including to a nested failure reason. Which check catches an omitted decision, such as whether to show Retry? In [Swift](../../../../.agents/references/swift-conventions.md#types-state-and-api-design), equality checks and `if case` or `guard case` fallbacks can silently exclude new cases. Distinguish these decisions from extracting one event's payload.
- **Where labels.** Follow app-authored text from the helper, even in Core, to its [module catalog](../../../../Apple/Apps/Where/Guidance/presentation.md#localization). User-entered names and unknown hardware identifiers display verbatim. `./xcstrings --lint` checks serialization only.
- **[Tests that fail on call N](../../../../.agents/references/test-design.md#when-setup-overwhelms-the-behavior).** In the [share tests](../../../../Apple/Apps/Where/WhereCore/Tests/SharedEvidenceWriterTests.swift), does access fail before the store opens or after the writer stages an attachment? The second case checks that no staged data survives the failed save.

## Domain types and state

- **[Value semantics](../../../../.agents/references/api-design.md#what-must-the-caller-distinguish).** Mutate a copy with shared storage, such as a nested collection. Does the original still read the old value? See [BTraits copy independence](../../../../Apple/Shared/Broadway/BroadwayCore/Tests/BTraitsTests.swift).
- **[State transitions](../../../../.agents/references/modeling-state.md#who-can-change-the-state).** Can a superseded request replace newer data for the same entity? Can a failed refresh lose the last result or original error? [UpdateModelTests](../../../../Apple/Shared/InstallerKit/Tests/UpdateModelTests.swift) exercises both orderings.

## Mounted views and interrupted transitions

For [UI state ownership](../../../../.agents/skills/building-ui/SKILL.md#state-ownership-and-interrupted-transitions), change the input at the point where the view could lose track of its owner.

- **Before mounting**, construct the view, select or clear an item, then mount. Does the [detail](../../../../Apple/Apps/Where/WhereUI/README.md#locations-composition) show the latest selection?
- **While mounted**, replace the input without changing view identity. Check the rendered value and who receives the next edit.
- **During removal**, reopen the same item, deliver the old completion and try scrolling. [Locations tests](../../../../Apple/Apps/Where/WhereUI/Tests/LocationsViewTests.swift) cover all three timings.
- **On dismissal**, leave immediately after an edit. Check that it persists without another render, as in the [Devices binding test](../../../../Apple/Apps/Where/WhereUI/Tests/DevicesSettingsModelTests.swift).
- **While input is blocked**, can the parent start the animation? [January zoom](../../../../Apple/Apps/Where/WhereUI/Tests/CalendarZoomTransitionStateTests.swift) could wait for alignment beyond the scroll limit. Slow the animation or hold the load open to catch premature completion. After an [interruption](../../../../Apple/Apps/Where/WhereUI/Tests/OnboardingWelcomePresentationTests.swift), check accessibility and perform another action.

## Composition and transactions

- **[Launch and reset](../../../../Apple/Apps/Where/Guidance/launch.md#scopes-and-the-launch).** Request [intent services](../../../../Apple/Apps/Where/WhereIntents/AGENTS.md#invariants) before installation and [cancel a waiting caller](../../../../Apple/Apps/Where/WhereIntents/Tests/IntentServicesTests.swift). After [logout](../../../../Apple/Apps/Where/WhereUI/Tests/WhereResetTests.swift), does the old scope disappear before the next one opens?
- **[Store changes](../../../../Apple/Apps/Where/WhereCore/AGENTS.md#persistence-and-generations).** Commit between snapshot acquisition and notification ([store tests](../../../../Apple/Apps/Where/WhereCore/Tests/SwiftDataStoreTests.swift)). Follow a successful write through widgets, reminders, reports, intents and [scan publication](../../../../Apple/Apps/Where/WhereCore/Sources/DataResolution/AGENTS.md). Transaction lint cannot establish that readers caught up.

## Inference and thresholds

Challenge a [flight cutoff](../../../../Apple/Apps/Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md) with a [shorter, sparser event](../../../../Apple/Apps/Where/WhereCore/Tests/FlightTrajectoryAnalyzerTests.swift) retaining independent evidence, then [contradictory observations](../../../../Apple/Apps/Where/WhereCore/Tests/FlightDisplacementInferenceTests.swift) that should keep the result unknown.

## Dates and persisted data

- Check [logical days](../../../../Apple/Apps/Where/Guidance/dates.md#dates) across [time zones](../../../../Apple/Apps/Where/WhereCore/Tests/CalendarDayTests.swift) and with a non-Gregorian device calendar. [Calendar lint](../../../../.bumper/RULES.md#gregorian-calendar) misses implicit `.current` arguments.
- When a [wire format](../../../../.agents/references/api-design.md#which-readers-depend-on-the-format) changes, who reads old data? [Where transforms backups externally](../../../../Apple/Apps/Where/WhereCore/AGENTS.md#persistence-and-generations). [Periscope keeps historical records raw](../../../../Apple/Shared/Periscope/PeriscopeCore/AGENTS.md#durability-and-recovery).

## UI structure and Broadway

- For a large Form or wrapped row, a computed `some View` helper leaves the enclosing generic value intact. Check [named child views](../../building-ui/SKILL.md#swiftui-view-extraction) and the local size guards in [Feature Guide](../../../../Apple/Apps/Where/WhereUI/Tests/FeatureGuidePageTests.swift) and [Locations](../../../../Apple/Apps/Where/WhereUI/Tests/LocationsViewTests.swift).
- Change a trait at the root and check the [resolved style](../../../../Apple/Apps/Where/WhereUI/Tests/WhereStylesheetTests.swift) against [Where's stylesheet](../../../../Apple/Apps/Where/WhereUI/Sources/Shared/AGENTS.md#design-system--wherestylesheet).

## Target graph and guards

An isolated test can pass with a single copy of an environment key while the full scheme links two. Check [direct imports and type identity](../../../../.agents/references/targets.md#direct-dependencies-and-type-identity) across the [package](../../../../Package.swift), [apps](../../../../Apps/Project.swift), [test hosts](../../../../Tests/Project.swift) and [aggregate schemes](../../../../Workspace.swift).
Compare [Bumper coverage](../../../../.bumper/RULES.md) with the [architecture](../../../../.bumper/Tests/WhereArchitectureTests.swift) and [project](../../../../.bumper/Tests/WhereProjectRulesTests.swift) mutation tests.

## Rendering and fixtures

- For a [Station Type PNG](../../../../Web/SubwayMosaic/README.md#rendering-and-limits), keep a 256 × 128 crop and the shading fixed. Extend only the bottom edge of a rectangular tile from row 128 to 1,024. Do the pixels stay identical while the renderer visits more rows? Clipping writes alone can leave the entire scan in place.
- For [snapshot readiness](../../../../Apple/Shared/SnapshotKit/AGENTS.md), trace a lazy descriptor through [hosted capture](../../../../Apple/Shared/SnapshotKitTesting/AGENTS.md). See [HTML capture](../../../../Apple/Shared/SnapshotKitTesting/Sources/AssertHTMLSnapshots.swift) and its [constraint and cancellation tests](../../../../Apple/Shared/SnapshotKitTesting/Tests/AssertHTMLSnapshotsTests.swift).
- Does a [service-backed preview](../../../../Apple/Shared/InstallerKitUI/Sources/InstallerPreview.swift) exercise the production path? Raw wire fixtures still suit serialization tests.

## Classified logging

[Macro checks](../../../../.bumper/RULES.md#classified-periscope-events) cannot verify actual content or sink filtering. Withhold one required grant and follow [nested values](../../../../Apple/Shared/Periscope/PeriscopeCore/Tests/LogExportableTests.swift) and [errors](../../../../Apple/Shared/Periscope/PeriscopeCore/Tests/LogErrorTests.swift) through [export](../../../../Apple/Shared/Periscope/PeriscopeCore/AGENTS.md#classification-and-export). [Personal data approval](../../../../Apple/Shared/Periscope/PeriscopeCore/Tests/LogExportPolicyTests.swift) is not a wildcard.

## Tools and publication

### File replacement, cleanup and skill installation

- Fail a [replacement](../../../../Tools/Tests/test_file_transaction.py), rollback and post-commit cleanup separately. Introduce a [competing destination](../../../../Tools/Flyover/Tests/test_flyover_publication.py) before recovery. Check the [public command](../../../../Tools/AGENTS.md#mutations) too.
- For [worktree cleanup](../../../../Tools/Environments/Tests/test_worktree_cleanup.py), try an inaccessible owner, a retargeted symlink and `..` before normalization. Preflight cannot guarantee atomic deletion.
- During [skill migration](../../../../.agents/references/agent-maintenance.md#shared-instructions-and-skills), fail the second fetch after the first update. Can a [retry](../../../../Tools/Agents/Tests/test_installation.py) still use matching copies?

### CircleCI and Pages

- Fail transport below the default adapter in the [installer command](../../../../Tools/InstallerKit/Tests/test_circleci_distribution.py). Does the [client](../../../../Tools/Tests/test_circleci_pipeline.py) close discarded responses? Delay workflow discovery, then fail the publication workflow. Does polling recover from the first event and stop promptly on the failure?
- Retry [Pages deployment](../../../../.github/workflows/installer-pages.yml) and [Flyover retention](../../../../Tools/AGENTS.md#flyover-publication) after a newer run on the same main SHA. Can the old run publish or displace newer queued work? Exercise the [attempt and interrupted submission checks](../../../../Tools/CI/Tests/test_pages_deployment.py) and the [per-app retention rules](../../../../Tools/Flyover/Tests/test_flyover_retention.py).

### Installer signing and export

- **Project paths.** Check the [unsigned preflight](../../../../Tools/InstallerKit/signing_project.py) against generated PR source with both the [deployed controller](../../../../Tools/InstallerKit/AGENTS.md#publication) and the proposed one, as [the CircleCI host job](../../../../.circleci/continue.yml) does. A [root package project](../../../../Tools/InstallerKit/Tests/test_signing_project.py) can exist while the app project is missing.
- **CloudKit.** Compare trusted [`icloud_environment`](../../../../Tools/InstallerKit/README.md#shared-ios-installer), [export options](../../../../Tools/InstallerKit/Fastlane/test/signing_workflow_test.rb) and the [exported host’s signed entitlement](../../../../Tools/InstallerKit/Tests/test_circleci_archive.py). A Development scheme or dual-environment profile can still yield Production. Signed entitlement checks do not exercise two-device sync.
- **Credentials.** Trace trusted code and executable caches separately from PR source. Force transport and argument failures with a synthetic token. Check [redaction and cleanup without mise](../../../../Tools/InstallerKit/Tests/test_installer_signing_command.py) and [ownership on retry](../../../../Tools/InstallerKit/Tests/test_signing_state.py).
