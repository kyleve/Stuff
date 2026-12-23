import SFSafeSymbols
import SwiftUI

enum ServerPage: CaseIterable {
    case overview
    case library
    case devices
    case storage
    case activity
    case settings

    var title: String {
        switch self {
            case .overview: "Overview"
            case .library: "Library"
            case .devices: "Devices"
            case .storage: "Storage"
            case .activity: "Activity"
            case .settings: "Settings"
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .overview: .display
            case .library: .booksVertical
            case .devices: .iphone
            case .storage: .internaldrive
            case .activity: .waveformPathEcg
            case .settings: .gearshape
        }
    }
}

struct ServerWindow: View {
    @Bindable var model: ServerModel

    var body: some View {
        NavigationSplitView {
            List(
                ServerPage.allCases.filter { $0 != .settings },
                id: \.self,
                selection: $model.selectedPage,
            ) { page in
                Label(page.title, systemSymbol: page.symbol)
                    .padding(.vertical, 4)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 160, ideal: 185, max: 240)
            .safeAreaInset(edge: .bottom, alignment: .leading) {
                SidebarFooter(model: model)
            }
        } detail: {
            Group {
                if model.isChecking {
                    ProgressView("Checking server…")
                } else {
                    ServerDetail(model: model)
                }
            }
            .frame(minWidth: 445)
            .navigationTitle(model.page.title)
            .toolbar { ServerToolbar(model: model) }
        }
        .frame(minWidth: 650, minHeight: 430)
        .sheet(item: $model.pairing) { pairing in
            PairDeviceSheet(pairing: pairing)
        }
        .modifier(ConfirmServerAction(model: model))
    }
}

extension ServerModel {
    /// A click in the sidebar's empty space must leave the current page selected.
    fileprivate var selectedPage: ServerPage? {
        get { page == .settings ? nil : page }
        set {
            if let newValue {
                page = newValue
            }
        }
    }
}

private struct SidebarFooter: View {
    let model: ServerModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ServerSettingsButton(model: model)
            Divider().padding(.horizontal, 14)
            VStack(alignment: .leading, spacing: 3) {
                Text("Mr Review Server")
                    .fontWeight(.semibold)
                Text("API \(model.apiVersion) · This Mac")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}

private struct ServerToolbar: ToolbarContent {
    let model: ServerModel

    var body: some ToolbarContent {
        ToolbarItem {
            Button("Refresh", systemSymbol: .arrowClockwise, action: model.refresh)
                .keyboardShortcut("r")
                .disabled(model.actionsUnavailable)
                .help("Refresh server status")
        }
        ToolbarItem(placement: .primaryAction) {
            Button("Pair Device", systemSymbol: .plus, action: model.pair)
                .labelStyle(.titleAndIcon)
                .buttonStyle(.borderedProminent)
                .disabled(model.actionsUnavailable || !model.canPair)
        }
    }
}
