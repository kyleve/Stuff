import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct SettingsTests {
    @Test func browseAndSearchUseTheSameAvailableSettings() {
        let phone = SettingsCatalog(updates: true, iconTitle: "App Icon", inspect: false)
        #expect(phone.sections.first == [.updates])
        #expect(phone.sections.last == [.about])
        #expect(phone.results(for: "  ReAding  SIZE ") == [.readingSize])
        #expect(phone.results(for: "app icon") == [.icon])
        #expect(phone.results(for: "Inspector").isEmpty)
        #expect(phone.results(for: "pending drafts") == [.page(.savedText)])
        #expect(phone.results(for: "forget mac") == [.forget])
        #expect(phone.results(for: "reset") == [.reset])
        #expect(phone.results(for: "clear cache") == [.page(.storage)])
        #expect(phone.results(for: "storage report") == [.page(.storage)])
        #expect(phone.results(for: "  ").isEmpty)
        let local = SettingsCatalog(updates: false, iconTitle: nil, inspect: true)
        #expect(!local.sections.joined().contains(.updates))
        #expect(local.results(for: "updates").isEmpty)
        #expect(local.results(for: "icon").isEmpty)
        #expect(local.results(for: "debug") == [.inspect])
        let mac = SettingsCatalog(updates: true, iconTitle: "Dock Icon", inspect: true)
        #expect(mac.results(for: "dock icon") == [.icon])
        #expect(mac.title(.icon) == "Dock Icon")
    }

    @Test func aNewSelectionReplacesOnlyThisWindowsDetailPath() {
        let navigation = SettingsNavigation(open: .connection)
        let other = SettingsNavigation(open: .notifications)
        navigation.path = [.page(.savedText)]
        navigation.selection = .page(.connection)
        #expect(navigation.path == [.page(.savedText)])
        navigation.selection = .readingSize
        #expect(navigation.path.isEmpty)
        #expect(navigation.compactColumn == .detail)
        #expect(other.selection == .page(.notifications))
    }

    @Test func recoveredTextShortcutReplacesOnlyTheCurrentPairingsSettingsHistory() {
        let request = SettingsWindowRequest()
        let generation = UUID()
        request.savedTextGeneration = generation
        let navigation = SettingsNavigation(open: .appearance)
        navigation.searchText = "reading"
        navigation.path = [.icon]
        request.deliver(to: navigation, generation: generation)
        #expect(navigation.selection == .page(.savedText))
        #expect(navigation.path.isEmpty)
        #expect(navigation.searchText.isEmpty)

        // Bringing the existing window forward must preserve subsequent edits.
        navigation.selection = .page(.connection)
        request.deliver(to: navigation, generation: generation)
        #expect(navigation.selection == .page(.connection))

        request.savedTextGeneration = generation
        request.deliver(to: navigation, generation: UUID())
        #expect(navigation.selection == .page(.connection))
        #expect(request.savedTextGeneration == nil)
    }

    @Test func notificationsFollowTheReaderActivatedFromSettings() {
        let settings = ReviewRecipient(id: "a", active: true, key: true)
        let reader = ReviewRecipient(id: "b", active: true, key: false)
        let front = ReviewRecipient(id: "b", active: true, key: true)
        let opening = ReviewRecipient(id: "c", active: false, key: false)
        // Until the scene identifies itself as Settings, keep a targeted tap
        // for that scene. Once identified, the already-key reader can take it.
        let restoring = ReviewRecipient(id: settings.id, active: true, key: false)
        let connected = [restoring, front]
        #expect(ReviewRecipient.choose(settings.id, among: connected) == settings.id)
        #expect(ReviewRecipient
            .choose(settings.id, among: connected, settings: settings.id) == front.id)

        for preferred in [nil, settings.id] {
            #expect(ReviewRecipient.choose(
                preferred,
                among: [settings, reader],
                settings: settings.id,
            ) == settings.id)
            #expect(ReviewRecipient.choose(
                preferred,
                among: [settings, front],
                settings: settings.id,
            ) == front.id)
        }
        #expect(ReviewRecipient.choose(
            opening.id,
            among: [settings, opening],
            settings: settings.id,
        ) == nil)
    }

    @Test func settingsSheetSearchOpensAControlWithoutPerformingIt() async throws {
        let session = try await pairedSession()
        let model = SettingsFixture()
        let host = UIHostingController(rootView: SettingsHost(model: model, session: session)
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let window = try #require(host.view.window)
            try await activateHostedButton("Settings", in: window) { $0 == "Settings" }
            try await waitForHostedState("Open the library settings sheet", in: window) {
                model.window.settings != nil && host.presentedViewController?.view.window != nil
            }
            let navigation = try #require(model.window.settings)
            // UIKit can mount the sheet's toolbar outside the presented view.
            // Match the Settings field explicitly so Library search cannot satisfy the check.
            let scene = try #require(window.windowScene)
            @MainActor func visibleElements() -> [NSObject] {
                scene.windows.filter { !$0.isHidden && $0.alpha > 0 }
                    .flatMap { hostedAccessibilityObjects(in: $0) }
            }
            try await waitForHostedState("Settings search", in: window) {
                visibleElements().contains {
                    $0 is UISearchTextField && $0.accessibilityLabel == "Search settings"
                }
            }
            navigation.searchText = "forget"
            try await activateHostedButton("Forget Mac search result", in: window) {
                $0.contains("Forget Mac")
            }
            try await waitForHostedState("Show Connection", in: window) {
                navigation.selection == .forget && visibleElements()
                    .contains { $0.accessibilityLabel == "Forget Mac…" }
            }
            #expect(!model.forgot)
            try await activateHostedButton("Saved Text", in: window) { $0 == "Saved Text" }
            try await waitForHostedState("Read the offline copy list", in: window) {
                visibleElements()
                    .contains { $0.accessibilityLabel?.contains("No saved text") == true }
            }
            model.window.retireInbox(plans: [], registrations: [])
            try await waitForAsync { host.presentedViewController == nil }
            #expect(!model.forgot)
        }
    }

    @Test func aWideSettingsWindowReplacesNestedIconHistoryWhenChangingGroups() async throws {
        let session = try CachedReview(count: 1).session
        let navigation = SettingsNavigation()
        let host = UIHostingController(rootView: ReviewSettings(
            navigation: navigation,
            session: session,
            inspect: nil,
            forget: { Issue.record("Unexpected disconnect") },
        )
        .environment(\.reviewIcons, ReviewIconSelection(PreviewIcons()))
        .reviewRoot())
        host.traitOverrides.userInterfaceIdiom = .pad
        host.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.verticalSizeClass = .regular
        try await show(host, loadAndPlaceView: false) { _ in
            let container = try #require(host.parent?.view)
            host.view.frame = CGRect(x: 0, y: 0, width: 1080, height: 820)
            container.addSubview(host.view)
            defer { host.view.removeFromSuperview() }
            try await activateHostedButton("Appearance", in: host.view) { $0 == "Appearance" }
            try await activateHostedButton("App Icon", in: host.view) { $0.hasPrefix("App Icon") }
            try await waitForHostedState("Open the icon picker", in: host.view) {
                navigation.path == [.icon]
            }
            try await activateHostedButton("Notifications", in: host.view) {
                $0.hasPrefix("Notifications")
            }
            try await waitForHostedState("Replace the whole detail stack", in: host.view) {
                navigation.path.isEmpty && hostedAccessibilityObjects(in: host.view)
                    .contains { $0.accessibilityLabel == "Notifications on this device" }
            }
            #expect(navigation.selection == .page(.notifications))
        }
    }

    @Test func gearOpensNotificationGuidanceWithoutRequestingPermission() async throws {
        let session = try await pairedSession()
        let guidance = "Allow notifications for Mr Review in Settings, then turn them on here."
        session.notificationIssue = guidance
        let model = SettingsFixture()
        let host = UIHostingController(rootView: SettingsHost(model: model, session: session)
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let window = try #require(host.view.window)
            try await activateHostedButton("Settings", in: window) { $0 == "Settings" }
            try await activateHostedButton("Notifications", in: window) {
                $0.hasPrefix("Notifications")
            }
            try await waitForHostedState("Show notification guidance", in: window) {
                guard let sheet = host.presentedViewController else { return false }
                return hostedAccessibilityObjects(in: sheet.view).contains {
                    $0.accessibilityLabel == guidance
                }
            }
            #expect(model.window.settings?.selection == .page(.notifications))
            #expect(!session.notificationsEnabled)
            model.window.settings = nil
            try await waitForAsync { host.presentedViewController == nil }
        }
    }

    @Test func recordingsOpenFromSettingsWithOnlyASavedPairing() async throws {
        let session = try await pairedSession()
        let model = SettingsFixture()
        let host = UIHostingController(rootView: SettingsHost(model: model, session: session)
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let window = try #require(host.view.window)
            try await activateHostedButton("Settings", in: window) { $0 == "Settings" }
            try await waitForHostedState("Settings library", in: window) {
                model.window.settings != nil && host.presentedViewController?.view.window != nil
            }
            let navigation = try #require(model.window.settings)
            navigation.searchText = "offline json"
            try await activateHostedButton("Test recordings", in: window) {
                $0.contains("Test recordings")
            }
            try await waitForHostedState("Offer a local file", in: window) {
                navigation.selection == .page(.recordings) && hostedAccessibilityObjects(in: window)
                    .contains { $0.accessibilityLabel == "Open recording…" }
            }
            model.window.settings = nil
            try await waitForAsync { host.presentedViewController == nil }
            #expect(session.paired)
            #expect(!model.forgot)
        }
    }

    @Test func bannerOpensRecoveredCopiesDirectly() async throws {
        let session = try await pairedSession()
        let id = UUID()
        session.recoveredText = [id: "My private note"]
        let model = SettingsFixture()
        let host = UIHostingController(rootView: SettingsHost(model: model, session: session)
            .reviewRoot())
        host.traitOverrides.horizontalSizeClass = .compact
        try await show(host) { _ in
            let window = try #require(host.view.window)
            try await activateHostedButton("Check recovered text", in: window) {
                $0 == "Check recovered text"
            }
            try await activateHostedButton("Recovered copy", in: window) {
                $0.contains("Unsent text")
            }
            try await waitForHostedState("Read recovered text", in: window) {
                hostedAccessibilityObjects(in: window).contains {
                    $0.accessibilityLabel == "My private note"
                }
            }
            #expect(session.recoveredText[id] == "My private note")
            model.window.settings = nil
            try await waitForAsync { host.presentedViewController == nil }
        }
    }
}

@MainActor
private func pairedSession() async throws -> ReviewSession {
    let session = try ReviewSession(
        store: CachedReview(count: 1).session.store,
        vault: SettingsVault(),
        redeem: { _, _ in throw CancellationError() },
        connect: { PairedTransport($0) },
    )
    try await session.restore()
    // Hold the library before its first inventory so it never requests live PRs.
    session.pullRegistrations = nil
    return session
}

private struct SettingsVault: PairingVault {
    func load() throws -> ReviewPairing? {
        try ReviewPairing(
            server: ReviewServer(address: "mini.example.ts.net"),
            token: String(repeating: "b", count: 64),
            generation: .init(service: UUID(), device: UUID()),
        )
    }

    func replace(with _: ReviewPairing?) throws {
        throw CancellationError()
    }
}

@MainActor @Observable
private final class SettingsFixture {
    let shelf = ReviewShelf()
    var window: ReviewNavigation {
        shelf.active
    }

    var forgot = false
}

private struct SettingsHost: View {
    let model: SettingsFixture
    let session: ReviewSession

    var body: some View {
        LibraryWindow(session: session, shelf: model.shelf, inspect: nil) {
            model.forgot = true
        }
    }
}
