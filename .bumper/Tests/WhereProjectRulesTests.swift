import BumperBowlingCore
import BumperBowlingTestSupport
import Testing

struct WhereProjectRulesTests {
    @Test
    func `compatibility transport belongs to the regular runtime`() throws {
        let source = "func assemble() { _ = CloudKitDataCompatibilityTransport(containerIdentifier: \"test\") }"
        let allowed = try evaluate(
            path: "Apple/Apps/Where/Where/Sources/RegularApplicationRuntime.swift",
            component: .app,
            source: source,
        )
        let rejected = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Model/CompetingCompatibilityOwner.swift",
            component: .whereUI,
            source: source,
        )
        #expect(allowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.compatibility_transport_ownership")
        #expect(violation.rule.severity == .error)
    }

    @Test
    func `system reserved regions use one geometry adapter`() throws {
        let source = "let regions = proxy.reservedRegions(kind: .division, options: .includeInactive, layoutDirectionBehavior: .fixed)"
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Shared/AdaptivePaneGeometry.swift",
            component: .whereUI,
            source: source,
        )
        let rejected = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Primary/LocationsView.swift",
            component: .whereUI,
            source: source,
        )
        #expect(allowed.violations.isEmpty)
        #expect(rejected.violations.map(\.rule.id) == ["where.reserved_region_layout_ownership"])
    }

    @Test
    func `production store opens at process composition roots`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift",
            component: .whereUI,
            source: "func open() throws { _ = try SwiftDataStore.make() }",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereUI/Sources/Model/CompetingStoreOwner.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereUI,
            source: "func open() throws { _ = try SwiftDataStore.make() }",
        )

        #expect(allowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.production_store_opening")
        #expect(violation.path == rejectedPath)
        #expect(violation.location != nil)
        #expect(
            violation.evidence == ViolationEvidence(
                observed: "SwiftDataStore.make in \(rejectedPath.rawValue)",
                expectation: "open the production store in WhereLaunch or ShareEvidenceModel",
            ),
        )
    }

    @Test
    func `unsafe isolation stays in documented lifecycle owners`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Model/WhereSession.swift",
            component: .whereUI,
            source: "final class Session { nonisolated(unsafe) var task: Task<Void, Never>? }",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereUI/Sources/Model/CompetingSession.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereUI,
            source: "final class Session { nonisolated(unsafe) var task: Task<Void, Never>? }",
        )

        #expect(allowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.checked_concurrency_boundaries")
        #expect(violation.path == rejectedPath)
        #expect(violation.location != nil)
    }

    @Test
    func `preconcurrency is not a production escape hatch`() throws {
        let path: RelativeFilePath =
            "Apple/Apps/Where/WhereCore/Sources/LegacyDependency.swift"
        let report = try evaluate(
            path: path,
            component: .whereCore,
            source: "@preconcurrency import Foundation",
        )

        let violation = try #require(report.violations.first)
        #expect(report.violations.count == 1)
        #expect(violation.rule.id == "where.checked_concurrency_boundaries")
        #expect(violation.path == path)
        #expect(violation.location != nil)
    }

    @Test(arguments: [
        "WhereServices(store: store, locationSource: source)",
        "WhereServices.forTesting(store: store, locationSource: source)",
        "WhereCore.WhereServices.forTesting(store: store, locationSource: source)",
        ".forTesting(store: store, locationSource: source, now: clock)",
        "installServices(.forTesting(store: store, locationSource: source))",
    ])
    func `WhereServices assembly stays in Core and preview support`(_ expression: String) throws {
        let source = "func assemble() -> WhereServices { \(expression) }"
        let core = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/WhereServices.swift",
            component: .whereCore,
            source: source,
        )
        let preview = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Preview/PreviewSupport.swift",
            component: .whereUI,
            source: source,
        )
        let test = try evaluate(
            path: "Apple/Apps/Where/WhereIntents/Tests/IntentFixture.swift",
            component: .loggingTests,
            source: source,
        )
        let shared = try evaluate(
            path: "Apple/Shared/InstallerKit/Sources/Fixture.swift",
            component: .installerKit,
            source: source,
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereIntents/Sources/CompetingServices.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereIntents,
            source: source,
        )

        #expect(core.violations.isEmpty)
        #expect(preview.violations.isEmpty)
        #expect(test.violations.isEmpty)
        #expect(shared.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.services_composition_ownership")
        #expect(violation.rule.severity == .error)
        #expect(violation.message == "WhereServices is constructed outside its allowed owners.")
        #expect(violation.path == rejectedPath)
        #expect(violation.location != nil)
    }

    @Test(arguments: [
        ".forTesting(store: store, locationSource: source)",
        "Self.forTesting(store: store, locationSource: source)",
    ])
    func `Self factories belong to their enclosing extension`(_ expression: String) throws {
        let path: RelativeFilePath = "Apple/Apps/Where/WhereIntents/Sources/CompetingServices.swift"
        let method = "static func assemble(store: Store, source: Source) -> Self { \(expression) }"
        for owner in ["WhereServices", "WhereCore.WhereServices"] {
            let report = try evaluate(
                path: path,
                component: .whereIntents,
                source: "extension \(owner) { \(method) }",
            )
            let violation = try #require(report.violations.first)
            #expect(report.violations.count == 1)
            #expect(violation.rule.id == "where.services_composition_ownership")
            #expect(violation.rule.severity == .error)
            #expect(violation.path == path)
        }
        let allowed = try evaluate(
            path: path,
            component: .whereIntents,
            source: """
            extension OtherServices { \(method) }
            extension WhereServices { struct OtherServices { \(method) } }
            """,
        )
        #expect(allowed.violations.isEmpty)
    }

    @Test
    func `injection and unrelated factories are outside the services ownership rule`() throws {
        let report = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Model/InjectedServices.swift",
            component: .whereUI,
            source: """
            func use(_ services: WhereServices) {
                install(services)
                _ = WhereServices.forIntents(sharingStoreOf: services)
                _ = WhereServices.make(store: store, locationSource: source)
                _ = OtherServices.forTesting(store: store, locationSource: source)
                let other: OtherServices = .forTesting(store: store, locationSource: source)
                _ = forTesting(store: store, locationSource: source)
                install(.forTesting(preferences: preferences, installationContextStore: context))
            }
            func makeOther() -> OtherServices {
                return .forTesting(store: store, locationSource: source)
            }
            """,
        )
        #expect(report.violations.isEmpty)
    }

    @Test
    func `only InstallationLocation constructs the live location source`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Launch/InstallationLocation.swift",
            component: .whereUI,
            source: "func assemble() { _ = InstallationLocation(makeSource: { CoreLocationSource() }) }",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereIntents/Sources/CompetingLocationSource.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereIntents,
            source: "func assemble() { _ = CoreLocationSource() }",
        )

        let formerOwner = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Launch/WhereLaunch.swift",
            component: .whereUI,
            source: "func assemble() { _ = InstallationLocation(makeSource: { CoreLocationSource() }) }",
        )
        #expect(formerOwner.violations.count == 1)
        #expect(formerOwner.violations.first?.rule.id == "where.live_location_source_ownership")
        #expect(allowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.live_location_source_ownership")
        #expect(violation.path == rejectedPath)
        #expect(violation.rule.severity == .error)
    }

    @Test
    func `Log event types stay in logging directories`() throws {
        let appAllowed = try evaluate(
            path: "Apple/Apps/Where/Where/Sources/Logging/WhereAppLog.swift",
            component: .app,
            source: "enum WhereAppLog {}",
        )
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/Logging/ScreenLog.swift",
            component: .whereUI,
            source: "enum ScreenLog {}",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereUI/Sources/Model/ScreenLog.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereUI,
            source: "enum ScreenLog {}",
        )

        #expect(appAllowed.violations.isEmpty)
        #expect(allowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.logging_type_ownership")
        #expect(violation.path == rejectedPath)
    }

    @Test
    func `Where uses explicit Gregorian calendars`() throws {
        let intentsAllowed = try evaluate(
            path: "Apple/Apps/Where/WhereIntents/Sources/CalendarUse.swift",
            component: .whereIntents,
            source: "let calendar = Calendar.whereIntents",
        )
        let uiAllowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/CalendarUse.swift",
            component: .whereUI,
            source: "let calendar = Calendar(identifier: .gregorian)",
        )
        let intentsRejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereIntents/Sources/DriftingCalendar.swift"
        let intentsRejected = try evaluate(
            path: intentsRejectedPath,
            component: .whereIntents,
            source: "let calendar = Calendar.current",
        )
        let uiRejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereUI/Sources/DriftingCalendar.swift"
        let uiRejected = try evaluate(
            path: uiRejectedPath,
            component: .whereUI,
            source: "let calendar = Calendar.current",
        )

        #expect(intentsAllowed.violations.isEmpty)
        #expect(uiAllowed.violations.isEmpty)
        let intentsViolation = try #require(intentsRejected.violations.first)
        #expect(intentsRejected.violations.count == 1)
        #expect(intentsViolation.rule.id == "where.gregorian_calendar")
        #expect(intentsViolation.path == intentsRejectedPath)
        #expect(
            intentsViolation.evidence == ViolationEvidence(
                observed: "Calendar.current",
                expectation: "an injected Gregorian calendar or Calendar.whereIntents",
            ),
        )
        let uiViolation = try #require(uiRejected.violations.first)
        #expect(uiRejected.violations.count == 1)
        #expect(uiViolation.rule.id == "where.gregorian_calendar")
        #expect(uiViolation.path == uiRejectedPath)
    }

    @Test
    func `WhereStore mutations stay inside perform transactions`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/Journal.swift",
            component: .whereCore,
            source: "func save() async throws { try await store.perform { try await store.add(sample: sample) } }",
        )
        let currentGenerationAllowed = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/CurrentGenerationJournal.swift",
            component: .whereCore,
            source: "func save() async throws { try await store.performInCurrentGeneration { try await store.add(sample: sample) } }",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereCore/Sources/CompetingWriter.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereCore,
            source: "func save() async throws { try await store.add(sample: sample) }",
        )

        #expect(allowed.violations.isEmpty)
        #expect(currentGenerationAllowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.store_transaction_boundary")
        #expect(violation.path == rejectedPath)
    }

    @Test
    func `sample attribution revisions require a guarded transaction`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/Corrections.swift",
            component: .whereCore,
            source: "func apply() async throws { try await store.perform(expectedDataGenerationID: generation) { try await store.addSampleAttributionRevision(revision) } }",
        )
        let rejected = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/UnguardedCorrections.swift",
            component: .whereCore,
            source: "func apply() async throws { try await store.addSampleAttributionRevision(revision) }",
        )
        #expect(allowed.violations.isEmpty)
        #expect(rejected.violations.map(\.rule.id) == ["where.store_transaction_boundary"])
    }

    @Test
    func `AppShortcutsProvider stays in the app target`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/Where/Sources/WhereShortcuts.swift",
            component: .app,
            source: "struct WhereShortcuts: AppShortcutsProvider {}",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereIntents/Sources/WhereShortcuts.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: .whereIntents,
            source: "struct WhereShortcuts: AppShortcutsProvider {}",
        )

        #expect(allowed.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.app_shortcuts_provider_ownership")
        #expect(violation.path == rejectedPath)
    }

    @Test
    func `production logging uses typed facades`() throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/Worker.swift",
            component: .whereCore,
            source: "func run() { WhereLog.root(WorkerLog.self) { .completed } }",
        )
        let printRejected = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/PrintingWorker.swift",
            component: .whereCore,
            source: "func run() { print(\"done\") }",
        )
        let osLogRejected = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/LoggingScreen.swift",
            component: .whereUI,
            source: "import OSLog\nstruct LoggingScreen {}",
        )

        #expect(allowed.violations.isEmpty)
        #expect(printRejected.violations.map(\.rule.id) == ["where.logging_facade"])
        #expect(osLogRejected.violations.map(\.rule.id) == ["where.logging_facade"])
    }

    @Test(arguments: [WhereComponent.whereUI, .whereWidgetUI, .widgets])
    func `previewable components include an in-file preview`(component: WhereComponent) throws {
        let allowed = try evaluate(
            path: "Apple/Apps/Where/WhereUI/Sources/PreviewedView.swift",
            component: component,
            source: "struct PreviewedView: View {}\n#Preview { PreviewedView() }",
        )
        let rejectedPath: RelativeFilePath =
            "Apple/Apps/Where/WhereUI/Sources/UnpreviewedView.swift"
        let rejected = try evaluate(
            path: rejectedPath,
            component: component,
            source: "struct UnpreviewedView: View {}",
        )
        let coreView = try evaluate(
            path: "Apple/Apps/Where/WhereCore/Sources/DomainView.swift",
            component: .whereCore,
            source: "struct DomainView: View {}",
        )

        #expect(allowed.violations.isEmpty)
        #expect(coreView.violations.isEmpty)
        let violation = try #require(rejected.violations.first)
        #expect(rejected.violations.count == 1)
        #expect(violation.rule.id == "where.preview_coverage")
        #expect(violation.path == rejectedPath)
    }

    private func evaluate(
        path: RelativeFilePath,
        component: WhereComponent,
        source: String,
    ) throws -> RuleReport {
        try RuleTestHarness(whereProjectRules).evaluate(
            VirtualRepository {
                VirtualSourceFile.swift(path, component: component, source: source)
            },
        )
    }
}
