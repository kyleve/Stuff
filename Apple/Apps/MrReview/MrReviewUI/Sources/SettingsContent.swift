import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct SettingsSummary {
    let connection: ReviewSession.Connection
    let notifications: Bool
    let recovered: Int

    func value(for page: SettingsPage) -> String? {
        switch page {
            case .connection:
                switch connection {
                    case .unpaired: "Not paired"
                    case .checking: "Checking…"
                    case .current: "Connected"
                    case .interrupted: "Interrupted"
                }
            case .notifications: notifications ? "On" : "Off"
            case .savedText: recovered == 0 ? nil : "\(recovered) recovered"
            #if DEBUG
                case .recordings: nil
            #endif
            case .updates, .appearance, .storage, .recovery, .about: nil
        }
    }
}

struct SettingsContent: View {
    let catalog: SettingsCatalog
    let summary: SettingsSummary
    @Bindable var navigation: SettingsNavigation
    let done: () -> Void

    var body: some View {
        let query = navigation.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let results = catalog.results(for: query)
        List(selection: $navigation.selection) {
            if query.isEmpty {
                ForEach(catalog.sections, id: \.self) { pages in
                    SettingsGroup(pages: pages, summary: summary)
                }
            } else {
                ForEach(results, id: \.self) { route in
                    NavigationLink(value: route) {
                        SettingsResultLabel(route: route, title: catalog.title(route))
                    }
                }
            }
        }
        #if targetEnvironment(macCatalyst)
        .listStyle(.sidebar)
        #else
        .listStyle(.insetGrouped)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done", action: done)
            }
        }
        #endif
        .navigationTitle("Settings")
        .searchable(
            text: $navigation.searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search settings",
        )
        .overlay {
            if !query.isEmpty, results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }
}

private struct SettingsGroup: View {
    let pages: [SettingsPage]
    let summary: SettingsSummary

    var body: some View {
        Section {
            ForEach(pages, id: \.self) { page in
                NavigationLink(value: SettingsRoute.page(page)) {
                    LabeledContent {
                        if let value = summary.value(for: page) {
                            Text(value).foregroundStyle(.secondary)
                        }
                    } label: {
                        Label { Text(page.title) } icon: { SettingsIcon(page: page) }
                    }
                }
            }
        }
    }
}

private struct SettingsResultLabel: View {
    let route: SettingsRoute
    let title: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: style.settings.subtitleSpacing) {
                Text(title)
                if title != route.page.title {
                    Text(route.page.title).font(.caption).foregroundStyle(.secondary)
                }
            }
        } icon: { SettingsIcon(page: route.page) }
    }
}

private struct SettingsIcon: View {
    let page: SettingsPage
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let icon = style.settings
        Image(systemSymbol: page.symbol)
            .font(.system(size: icon.symbolSize, weight: .semibold))
            .foregroundStyle(icon.foreground)
            .frame(width: icon.size, height: icon.size)
            .background(
                page.color,
                in: RoundedRectangle(cornerRadius: icon.radius, style: .continuous),
            )
            .accessibilityHidden(true)
    }
}

#if DEBUG
    import SnapshotKit

    enum SettingsSnapshots: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            SnapshotCase(
                name: "Library",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    colorSchemes: [.dark],
                    dynamicTypes: [.accessibility3],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { SettingsExample() }
            SnapshotCase(
                name: "Search",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) { SettingsExample(query: "appearance") }
            SnapshotCase(
                name: "Appearance",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                NavigationStack { AppearanceSettings(focus: .page(.appearance)) }
                    .environment(\.reviewIcons, ReviewIconSelection(PreviewIcons()))
                    .font(.body)
                    .reviewRoot()
            }
        }
    }

    private struct SettingsExample: View {
        @State private var navigation: SettingsNavigation

        init(query: String = "") {
            let navigation = SettingsNavigation()
            navigation.searchText = query
            _navigation = State(initialValue: navigation)
        }

        var body: some View {
            NavigationStack {
                SettingsContent(
                    catalog: SettingsCatalog(updates: true, iconTitle: "App Icon", inspect: true),
                    summary: SettingsSummary(
                        connection: .current(.init()),
                        notifications: true,
                        recovered: 2,
                    ),
                    navigation: navigation,
                    done: {},
                )
            }.font(.body).reviewRoot()
        }
    }

    #Preview("Settings") { SettingsSnapshots.snapshotPreviews }
#endif
