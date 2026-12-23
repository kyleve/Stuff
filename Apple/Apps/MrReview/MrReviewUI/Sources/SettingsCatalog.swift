import SFSafeSymbols
import SwiftUI

enum SettingsPage: Hashable {
    case updates
    case connection
    case notifications
    case appearance
    case storage
    case savedText
    case recovery
    #if DEBUG
        case recordings
    #endif
    case about

    var title: String {
        switch self {
            case .updates: "App Updates"
            case .connection: "Connection"
            case .notifications: "Notifications"
            case .appearance: "Appearance"
            case .storage: "Storage"
            case .savedText: "Saved Text"
            case .recovery: "Data & Recovery"
            #if DEBUG
                case .recordings: "Test recordings"
            #endif
            case .about: "About"
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .updates: .arrowDownCircle
            case .connection: .desktopcomputer
            case .notifications: .bellBadge
            case .appearance: .paintbrushFill
            case .storage: .internaldriveFill
            case .savedText: .docTextFill
            case .recovery: .externaldriveFill
            #if DEBUG
                case .recordings: .playRectangleFill
            #endif
            case .about: .info
        }
    }

    var color: Color {
        switch self {
            case .updates, .connection: .blue
            case .notifications: .red
            case .appearance: .purple
            case .storage: .green
            case .savedText: .indigo
            case .recovery: .teal
            #if DEBUG
                case .recordings: .orange
            #endif
            case .about: .brown
        }
    }
}

/// Search results name a control, but selecting a result only navigates.
enum SettingsRoute: Hashable {
    case page(SettingsPage)
    case readingSize
    case icon
    case forget
    case reset
    case inspect

    var page: SettingsPage {
        switch self {
            case let .page(page): page
            case .readingSize, .icon: .appearance
            case .forget: .connection
            case .reset, .inspect: .recovery
        }
    }

    private var keywords: String {
        switch self {
            case .page(.updates): "install download build sparkle installerkit"
            case .page(.connection): "server address owner sync status mac mini pairing tailscale"
            case .page(.notifications): "inbox alerts reminders replies"
            case .page(.appearance): "display"
            case .page(.savedText): "recover recovered unsent pending drafts comments copy github"
            case .page(.storage): "cache downloads clear offline usage limit report disk"
            case .page(.recovery): "erase"
            #if DEBUG
                case .page(.recordings): "developer offline playback timeline sync json failure"
            #endif
            case .page(.about): "version build credits licenses libraries api"
            case .readingSize: "font text smaller larger"
            case .icon: "dapper original editor"
            case .forget: "remove pairing disconnect revoke"
            case .reset: "erase keep pairing"
            case .inspect: "inspector debug"
        }
    }

    func matches(_ query: String, title: String) -> Bool {
        let index = "\(title) \(page.title) \(keywords)"
        return query.split(whereSeparator: \.isWhitespace).allSatisfy {
            index.localizedCaseInsensitiveContains($0)
        }
    }
}

struct SettingsCatalog {
    let updates: Bool
    let iconTitle: String?
    let inspect: Bool

    var sections: [[SettingsPage]] {
        var groups: [[SettingsPage]] = [
            [.connection, .notifications],
            [.appearance],
            [.storage, .savedText, .recovery],
        ]
        #if DEBUG
            groups.append([.recordings])
        #endif
        groups.append([.about])
        if updates {
            groups.insert([.updates], at: 0)
        }
        return groups
    }

    func title(_ route: SettingsRoute) -> String {
        switch route {
            case let .page(page): page.title
            case .readingSize: "Reading Size"
            case .icon: iconTitle ?? "App Icon"
            case .forget: "Forget Mac"
            case .reset: "Reset Review Data"
            case .inspect: "Inspect on Next Launch"
        }
    }

    func results(for query: String) -> [SettingsRoute] {
        guard !query.allSatisfy(\.isWhitespace) else { return [] }
        return sections.joined().flatMap { page -> [SettingsRoute] in
            var routes: [SettingsRoute] = [.page(page)]
            switch page {
                case .appearance:
                    routes.append(.readingSize)
                    if iconTitle != nil {
                        routes.append(.icon)
                    }
                case .connection: routes.append(.forget)
                case .recovery:
                    routes.append(.reset)
                    if inspect {
                        routes.append(.inspect)
                    }
                #if DEBUG
                    case .recordings: break
                #endif
                case .updates, .storage, .savedText, .notifications, .about: break
            }
            return routes.filter { $0.matches(query, title: title($0)) }
        }
    }
}
