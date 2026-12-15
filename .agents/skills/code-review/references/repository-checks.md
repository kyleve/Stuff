# Repository review checks

Use only sections matching the changed behavior or a plausible failure mechanism.
The linked owner defines policy and exceptions; tests identify concrete regression evidence.
Keep history in the audit PR.

## Failure-pattern index

| Pattern | Probe |
| --- | --- |
| Copies of a data struct share mutable state | [Copy isolation](#domain-types-and-state) |
| A mounted view shows an old selection, edits the wrong model, or stops responding | [State ownership and interruption](#mounted-views-and-interrupted-transitions) |
| Old/cancelled work publishes after a newer request | [Completion ordering](#domain-types-and-state) |
| A consumer creates another resource or retains an old session | [Launch and reset](#composition-and-transactions) |
| A write leaves sibling readers stale | [Transaction and reconciliation](#composition-and-transactions) |
| Display values become persisted identities | [Days and wire formats](#dates-and-persisted-data) |
| A fixture bypasses the production path | [Capture and fixtures](#rendering-and-fixtures) |
| Recovery overwrites another owner's files | [Publication boundaries](#tools-and-publication) |
| An isolated green test misses a linking failure | [Full-scheme linkage](#target-graph-and-guards) |

## Ordinary path

- Check [enum decisions](../../../../.agents/references/swift-conventions.md#types-state-and-api-design) by adding a hypothetical case to the input or its nested failure reason. Would the compiler flag the decision? Look for `if case` and `guard case` followed by a fallback result, especially in getters that control error visibility or retry. Distinguish those decisions from extracting the payload of one event.
- When a helper supplies a Where label, follow one app-authored label to its [module string catalog](../../../../Where/Guidance/presentation.md#localization), even if the helper lives in Core. User-entered names and unknown hardware identifiers display verbatim. `./xcstrings --lint` checks catalog serialization.

## Domain types and state

[Swift conventions](../../../../.agents/references/swift-conventions.md) own value semantics, domain identities, coupled state, parameter defaults, and error propagation.
When a data struct gains reference-backed state, trace a write through one copy and verify the original still reads its previous value. See `copyIndependence` in [BTraitsTests](../../../../Shared/Broadway/BroadwayCore/Tests/BTraitsTests.swift).
When two presentations or requests for the same entity can overlap, finish the older one and verify the newer one still has its state.

For completion ordering, release superseded work after the newer request finishes.
For failure state, fail a refresh after a successful result.
[UpdateModelTests](../../../../Shared/InstallerKit/Tests/UpdateModelTests.swift) guards both through `foregroundReentrySupersedesCancelledCheck` and `failedManualCheckKeepsLastResultAndOriginalError`.

## Mounted views and interrupted transitions

Use the [UI ownership rules](../../../../.agents/skills/building-ui/SKILL.md#state-ownership-and-interrupted-transitions) and probe the relevant lifetime boundary.

- **Before mounting**, construct the view, then select or clear an item. Mount it and check that the detail agrees with the current selection in both cases. See [Locations selection ownership](../../../../Where/WhereUI/README.md#locations-composition) and [coupled-state conventions](../../../../.agents/references/swift-conventions.md#modeling-state).
- **While mounted**, replace the input without changing view identity. Check the rendered value and perform the next edit. Verify that only the new owner receives it. [Locations tests](../../../../Where/WhereUI/Tests/LocationsViewTests.swift) cover both cases in `calendarUsesLatestSelectionWhenLocationsMounts` and `mountedCardsSendSelectionToTheCurrentNavigation`.
- **On dismissal**, leave immediately after an edit that should persist. Verify the saved result even if the view never renders again. See the [Devices tests](../../../../Where/WhereUI/Tests/DevicesSettingsModelTests.swift).
- **During a transition**, trace what blocks input and what releases it. Slow the animation or hold the data load open. Check that a fallback cannot finish the transition early. Exercise a real interruption, such as backgrounding or cancelling a gesture, then check accessibility and perform another action. See the [welcome cover tests](../../../../Where/WhereUI/Tests/OnboardingWelcomePresentationTests.swift).
- **For a suspected missing callback**, verify that the production parent can reach the stalled state in the regression test. Check whether the operation ever starts. For example, Your Year waited for January to align beyond the scroll limit, so the zoom animation never started. [`bottomAlignmentCanBeLimitedByTheStartOfTheCalendar`](../../../../Where/WhereUI/Tests/CalendarZoomTransitionStateTests.swift) checks that zoom can start at the reachable edge.
- **When presentations can overlap**, reopen the same item. Deliver the old completion late and verify the new presentation still responds. The [Locations reopening test](../../../../Where/WhereUI/Tests/LocationsViewTests.swift) checks scrolling after a rapid reopen.

## Composition and transactions

Use [launch ownership](../../../../Where/Guidance/launch.md#scopes-and-the-launch), [WhereCore](../../../../Where/WhereCore/AGENTS.md#shape--invariants), and [WhereIntents](../../../../Where/WhereIntents/AGENTS.md#invariants).
Probe pre-install intent access and reset/relaunch: [IntentServicesTests](../../../../Where/WhereIntents/Tests/IntentServicesTests.swift) and [WhereResetTests](../../../../Where/WhereUI/Tests/WhereResetTests.swift), including `loggingOutReleasesTheScopeBeforeTheNextLoginOpensOne`.

For store changes, probe a commit between snapshot acquisition and notification; see `readSnapshotRejectsCommitBeforeNotification` in [SwiftDataStoreTests](../../../../Where/WhereCore/Tests/SwiftDataStoreTests.swift).
Trace post-write reconciliation to widgets, reminders, reports, and intents.
[Data-resolution instructions](../../../../Where/WhereCore/Sources/DataResolution/AGENTS.md) own attribution and scan publication.
Constructor/transaction lint does not establish lifetime or reconciliation coverage.

## Inference and thresholds

Use the [flight inference contract](../../../../Where/WhereCore/Sources/DataResolution/Flights/AGENTS.md).
Challenge an absolute cutoff with a shorter/sparser event retaining independent corroboration, plus a contradictory observation that must keep the result unknown.
See [FlightDisplacementInferenceTests](../../../../Where/WhereCore/Tests/FlightDisplacementInferenceTests.swift) and `shortSparseFlightUsesCalculatedSpeedAndPreservesGroundPoints` in [FlightTrajectoryAnalyzerTests](../../../../Where/WhereCore/Tests/FlightTrajectoryAnalyzerTests.swift).

## Dates and persisted data

Use [Where dates](../../../../Where/Guidance/dates.md#dates), [storage contracts](../../../../Where/WhereCore/AGENTS.md#shape--invariants), and [wire-format conventions](../../../../.agents/references/swift-conventions.md#persistence-and-wire-formats).
Probe timezone changes and non-Gregorian calendars against [CalendarDayTests](../../../../Where/WhereCore/Tests/CalendarDayTests.swift).
Check implicit `.current` arguments as well as `Calendar.current`; the [calendar lint gap](../../../../.bumper/RULES.md#gregorian-calendar) is explicit.
Where's backup transformation and Periscope's historical raw records have different migration contracts.

## UI structure and Broadway

Use [building-ui](../../building-ui/SKILL.md) and the [Where stylesheet owner](../../../../Where/WhereUI/Sources/Shared/AGENTS.md#design-system--wherestylesheet).
[WhereStylesheetTests](../../../../Where/WhereUI/Tests/WhereStylesheetTests.swift) guards trait derivation and root propagation.
For large wrapped rows/Forms, a computed `some View` property does not bound the enclosing generic value like a nominal child view.
[FeatureGuidePageTests](../../../../Where/WhereUI/Tests/FeatureGuidePageTests.swift) and [LocationsViewTests](../../../../Where/WhereUI/Tests/LocationsViewTests.swift) carry local size guards, not universal budgets.

## Target graph and guards

Trace dependencies through [Package.swift](../../../../Package.swift), [Apps/Project.swift](../../../../Apps/Project.swift), and [Tests/Project.swift](../../../../Tests/Project.swift).
Check aggregate test coverage in [Workspace.swift](../../../../Workspace.swift) and enforced boundaries in the [Bumper catalog](../../../../.bumper/RULES.md).
For package links, check [direct dependencies and type identity](../../../../.agents/references/targets.md#direct-dependencies-and-type-identity), including the full-suite stylesheet regression.
Architecture guards live in [WhereArchitectureTests](../../../../.bumper/Tests/WhereArchitectureTests.swift) and [WhereProjectRulesTests](../../../../.bumper/Tests/WhereProjectRulesTests.swift).

## Rendering and fixtures

Use [SnapshotKitTesting](../../../../Shared/SnapshotKitTesting/AGENTS.md) for capture changes.
[assertHTMLSnapshots](../../../../Shared/SnapshotKitTesting/Sources/AssertHTMLSnapshots.swift) is an existing hosted pipeline integration; [its tests](../../../../Shared/SnapshotKitTesting/Tests/AssertHTMLSnapshotsTests.swift) cover constraints and cancellation.
For service-backed preview data, [InstallerPreview](../../../../Shared/InstallerKitUI/Sources/InstallerPreview.swift) demonstrates typed production-path fixtures.
Raw wire fixtures remain appropriate for serialization tests.
[SnapshotKit](../../../../Shared/SnapshotKit/AGENTS.md) owns lazy descriptor construction and readiness.

## Classified logging

Use [PeriscopeCore](../../../../Shared/Periscope/PeriscopeCore/AGENTS.md#invariants) and [macro authoring rules](../../../../.bumper/RULES.md#classified-periscope-events).
Macro lint cannot establish content safety or filtered-sink use.
Check independent grants and restrictive composition against `allRequiredControlsMustBeEnabled` and `personalDataIsNotAWildcard` in [LogExportPolicyTests](../../../../Shared/Periscope/PeriscopeCore/Tests/LogExportPolicyTests.swift).
[LogExportableTests](../../../../Shared/Periscope/PeriscopeCore/Tests/LogExportableTests.swift) and [LogErrorTests](../../../../Shared/Periscope/PeriscopeCore/Tests/LogErrorTests.swift) cover nested policies and structured errors.

## Tools and publication

Use [Tools](../../../../Tools/AGENTS.md) for root commands and [InstallerKit](../../../../Tools/InstallerKit/AGENTS.md) for signing/publication.

- Probe pre-commit, rollback, post-commit cleanup, and competing destinations. Guards: [FileTransaction](../../../../Tools/Tests/file_transaction_test.rb), [Flyover publication](../../../../Tools/Tests/test_flyover_publication.py), and the affected public-command tests.
- For Pages jobs that reuse a completed build, retry deployment and retention after a newer run on the same main SHA. The old attempt must neither publish nor displace newer queued work. Probe the current-run exception and failed identity lookup too; see `test_retry_reuses_only_the_latest_main_build` and `test_retry_preserves_the_newer_publication_waiting_behind_an_active_run` in [retention tests](../../../../Tools/Tests/test_flyover_retention.py), the [Pages workflow](../../../../.github/workflows/installer-pages.yml), and [publication ownership](../../../../Tools/AGENTS.md#flyover-publication).
- For skill-copy migration followed by external updates, fail the second fetch after the first skill changes, then retry. Matching copies must remain usable through the partial update; see `test_partial_update_can_retry_after_matching_copies_are_migrated` in [sync tests](../../../../Tools/Tests/sync_agents_test.rb) and the [migration ordering contract](../../../../.agents/references/agent-maintenance.md#shared-instructions-and-skills).
- For ownership-based deletion, probe inaccessible owners, retargeted checkout symlinks, and parent traversal before normalization. [Worktree cleanup tests](../../../../Tools/Tests/test_worktree_cleanup.py) cover these; preflight does not establish atomicity.
- For shared transport policy, inject failure below the default adapter, not only through an injected mock. Guards: [installer commands](../../../../Tools/Tests/test_circleci_distribution.py) and [shared client/poller](../../../../Tools/Tests/test_circleci_pipeline.py), including discarded-response cleanup.
- For setup/continuation, fail setup before the requested publication workflow exists; the poller must terminate without waiting for the publication deadline.
- When project generation or signing paths change, check the generated PR source with both the deployed controller from `main` and the proposed controller. A build using only the proposed controller can hide a broken archive handoff. Follow [installer controller ownership](../../../../Tools/InstallerKit/AGENTS.md#publication); the [unsigned preflight](../../../../Tools/InstallerKit/signing_preflight.rb) checks targets, workspace, scheme, and signing settings. [Preflight tests](../../../../Tools/Tests/signing_preflight_test.rb) reject an unresolved app project even when the root package project exists; [CI](../../../../.github/workflows/ci.yml) runs both controller/source pairings. This does not establish signed-export or installation success.
- When changing a CloudKit app’s distribution settings, inspect the exported host’s signed iCloud environment. A Development scheme or a profile permitting both environments does not establish which database the export selects. Follow the [installer signing contract](../../../../Tools/InstallerKit/README.md#shared-ios-installer) and the trusted `icloud_environment` setting. [Signing workflow tests](../../../../Tools/Tests/signing_workflow_test.rb) check Gym’s export plist; [archive staging tests](../../../../Tools/Tests/test_circleci_archive.py) reject Production, missing, or unreadable signed entitlements before upload. These checks do not establish two-device sync behavior.
- For signing/controllers, trace trusted code and executable caches separately from selected PR source. Use a synthetic token in transport/argument failures and inspect child diagnostics too. [Signing state tests](../../../../Tools/Tests/signing_state_test.rb) guard redaction and retryable cleanup.
