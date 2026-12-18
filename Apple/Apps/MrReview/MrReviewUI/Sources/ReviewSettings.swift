import MrReviewCore
import SFSafeSymbols
import SwiftUI

/// The Mac window owns its search and detail history independently of the reader.
/// On mobile the library owns the sheet so a link can close it at any depth.
@MainActor @Observable
final class SettingsNavigation: Identifiable {
    var searchText = ""
    var compactColumn = NavigationSplitViewColumn.sidebar
    var path = [SettingsRoute]()
    var selection: SettingsRoute? {
        didSet {
            guard oldValue != selection else { return }
            path = []
            if selection != nil {
                compactColumn = .detail
            }
        }
    }

    init(open page: SettingsPage? = nil) {
        selection = page.map(SettingsRoute.page)
        if page != nil {
            compactColumn = .detail
        }
    }
}

/// The recovered-text shortcut can arrive before a window is mounted.
/// Only hand it to the Settings window for the requesting pairing.
@MainActor @Observable
final class SettingsWindowRequest {
    var sceneID: String?
    var savedTextGeneration: UUID?

    func deliver(to navigation: SettingsNavigation, generation: UUID) {
        guard let request = savedTextGeneration else { return }
        savedTextGeneration = nil
        guard request == generation else { return }
        navigation.searchText = ""
        navigation.path = []
        navigation.selection = .page(.savedText)
        navigation.compactColumn = .detail
    }
}

struct ReviewSettings: View {
    @Bindable var navigation: SettingsNavigation
    let session: ReviewSession
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @Environment(\.reviewIcons) private var icons
    @Environment(\.dismiss) private var dismiss
    @Environment(\.reviewStyle) private var style
    #if !targetEnvironment(macCatalyst)
        @Environment(\.reviewUpdatePage) private var updatePage
    #endif

    private var updatesAvailable: Bool {
        #if targetEnvironment(macCatalyst)
            Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil
        #else
            updatePage != nil
        #endif
    }

    var body: some View {
        let catalog = SettingsCatalog(
            updates: updatesAvailable,
            iconTitle: icons?.supported == true ? icons?.title : nil,
            inspect: inspect != nil,
        )
        NavigationSplitView(
            columnVisibility: .constant(.all),
            preferredCompactColumn: $navigation.compactColumn,
        ) {
            SettingsContent(
                catalog: catalog,
                summary: SettingsSummary(
                    connection: session.connection,
                    notifications: session.notificationsEnabled,
                    recovered: session.recoveredText.count,
                ),
                navigation: navigation,
                done: { dismiss() },
            )
            .navigationSplitViewColumnWidth(
                min: style.settings.minimumListWidth,
                ideal: style.settings.detailWidth,
            )
        } detail: {
            SettingsDetail(
                navigation: navigation,
                session: session,
                inspect: inspect,
                forget: {
                    try await forget()
                    #if !targetEnvironment(macCatalyst)
                        dismiss()
                    #endif
                },
            )
            .navigationSplitViewColumnWidth(
                min: style.settings.detailWidth,
                ideal: style.settings.detailWidth,
            )
        }
        .navigationSplitViewStyle(.balanced)
        .font(.body)
        #if !targetEnvironment(macCatalyst)
            .presentationSizing(.page)
        #endif
    }
}

private struct SettingsDetail: View {
    @Bindable var navigation: SettingsNavigation
    let session: ReviewSession
    let inspect: (() -> Void)?
    let forget: () async throws -> Void

    var body: some View {
        NavigationStack(path: $navigation.path) {
            Group {
                if let selection = navigation.selection {
                    destination(for: selection)
                } else {
                    ContentUnavailableView("Settings", systemSymbol: .gearshape)
                }
            }
            .navigationDestination(for: SettingsRoute.self, destination: destination(for:))
        }
    }

    private func destination(for route: SettingsRoute) -> SettingsDestinationView {
        SettingsDestinationView(route: route, session: session, inspect: inspect, forget: forget)
    }
}
