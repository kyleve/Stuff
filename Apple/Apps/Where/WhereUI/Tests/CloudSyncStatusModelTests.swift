import AccessibilitySnapshotParser
import SwiftUI
import TestHostSupport
import Testing
@_spi(Testing) import WhereCore
@testable import WhereUI

@MainActor
struct CloudSyncStatusModelTests {
    private struct LookupError: Error {}

    private struct Account: CloudAccountStatusReading {
        let read: @Sendable () async throws -> CloudAccountStatus

        func accountStatus() async throws -> CloudAccountStatus {
            try await read()
        }
    }

    @Test func localBuildSkipsAccountLookup() async {
        let model = CloudSyncStatusModel(reader: nil)
        await model.refresh()
        guard case .notConfigured = model.account else {
            Issue.record("Local storage should not imply a signed-out account")
            return
        }
    }

    @Test func failedLookupRetainsTheError() async {
        let model = CloudSyncStatusModel(reader: Account { throw LookupError() })
        await model.refresh()
        guard case let .failed(error) = model.account else {
            Issue.record("A failed lookup must not imply that the user signed out")
            return
        }
        #expect(error is LookupError)
    }

    @Test func foregroundCheckReplacesAnOlderCheck() async throws {
        let hold = CompatibilityWorkHold()
        let account = Account {
            if await hold.isWaiting {
                return .available
            }
            await hold.wait()
            throw LookupError()
        }
        let model = CloudSyncStatusModel(reader: account)
        let initial = Task { await model.refresh() }
        try await waitForAsync { hold.isWaiting }
        await model.refresh()
        hold.release()
        await initial.value
        guard case .checked(.available) = model.account else {
            Issue.record("The old lookup replaced the foreground result")
            return
        }
    }

    @Test func retiredPageIgnoresThePendingAccount() async throws {
        let hold = CompatibilityWorkHold()
        let model = CloudSyncStatusModel(reader: Account {
            await hold.wait()
            return .available
        })
        let lookup = Task { await model.refresh() }
        try await waitForAsync { hold.isWaiting }
        lookup.cancel()
        hold.release()
        await lookup.value
        guard case .checking = model.account else {
            Issue.record("A cancelled lookup published to the old page")
            return
        }
    }

    @Test func sessionRetiresMonitoringEvenWhenThePageNeverOpens() async throws {
        let store = try SwiftDataStore.inMemory()
        let observation = CloudKitImportReadiness()
        observation.start()
        try observation.bind(to: store)
        let reader = Account {
            Issue.record("Session assembly must not request account status for Settings")
            return .unknown
        }
        let preferences = WherePreferences(store: InMemoryKeyValueStore())
        let session = WhereSession(
            services: .forTesting(
                store: store,
                cloudSync: CloudSyncStatus(account: reader, observation: observation),
                locationSource: ScriptedLocationSource(),
                preferences: preferences,
            ),
            preferences: preferences,
        )
        #expect(session.services.cloudSync?.activity != nil)
        await session.shutdown()
        #expect(observation.activity == nil)
    }

    @Test func accountChangeHidesAStoreWhileItsLookupIsInFlight() async throws {
        let hold = CompatibilityWorkHold()
        let reader = Account {
            await hold.wait()
            return .available
        }
        let transport = LaunchCompatibilityTransport(version: 2)
        let coordinator = DataCompatibilityCoordinator(
            transport: transport,
            receipts: LaunchCompatibilityReceipt(),
            version: .init(rawValue: 2),
        )
        await coordinator.refresh { .disabled }
        let store = try SwiftDataStore.inMemory()
        let observation = CloudKitImportReadiness()
        observation.start()
        try observation.bind(to: store)
        let preferences = makePreferences()
        let services = WhereServices.forTesting(
            store: store,
            cloudSync: .init(account: reader, observation: observation),
            locationSource: ScriptedLocationSource(),
            preferences: preferences,
        )
        let scope = try await WhereScope.real(
            bootstrap: ScriptedBootstrap(services: services),
            installationContextStore: makeInstallationRecordingContextStore(),
            compatibility: coordinator,
            preferences: preferences,
            logSystem: PreviewSupport.logSystem,
            onLogStoreStateChange: { _, _ in },
        )
        let session = WhereSession(scope: scope)
        let page = CloudSyncStatusDestination(session: session, focus: nil)
            .whereBroadwayRoot()
            .environment(\.scenePhase, .active)
        let account = CloudSyncStatusView.Item.account.title
        try await show(UIHostingController(rootView: page)) { host in
            defer { hold.release() }
            try await waitForHostedState("Start the account check", in: host.view) {
                hold.isWaiting && HostedAccessibility.isVisible(account, in: host.view)
            }
            await transport.changeDomain(.local)
            try await waitForHostedState("Hide the retired account", in: host.view) {
                !scope.compatibilityEvents.isAdmitted && !HostedAccessibility.isVisible(
                    account,
                    in: host.view,
                )
            }
        }
        await session.shutdown()
        #expect(observation.activity == nil)
    }

    @Test func eachDirectionReadsAsOneAccessibleResult() async throws {
        let date = PreviewSupport.referenceNow
        let view = CloudSyncStatusView(
            account: .checked(.available),
            storage: .cloud(.init(download: .completed(date), upload: nil)),
        )
        .whereBroadwayRoot()
        try await show(UIHostingController(rootView: view)) { host in
            let completed =
                String(localized: .settingsSyncActivityCompleted(WhereFormat.syncTime(date)))
            let empty = String(localized: .settingsSyncActivityNone)
            try await waitForHostedState(
                "VoiceOver has the outcome for each direction",
                in: host.view,
            ) {
                let elements = HostedAccessibility.objects(in: host.view)
                return elements.contains {
                    $0.accessibilityLabel == CloudSyncStatusView.Item.download.title && $0
                        .accessibilityValue == completed
                } && elements.contains {
                    $0.accessibilityLabel == CloudSyncStatusView.Item.upload.title && $0
                        .accessibilityValue == empty
                }
            }
        }
    }
}
