import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct SettingsDestinationView: View {
    let route: SettingsRoute
    let session: ReviewSession
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @Environment(\.reviewIcons) private var icons

    var body: some View {
        switch route {
            case .page(.updates):
                #if targetEnvironment(macCatalyst)
                    Form { ReviewUpdateButton() }.navigationTitle("App Updates")
                #else
                    ReviewUpdatePage()
                #endif
            case .page(.connection), .forget:
                ConnectionSettings(session: session, focus: route, forget: forget)
            case .page(.notifications):
                NotificationSettings(session: session)
            case .page(.appearance), .readingSize:
                AppearanceSettings(focus: route)
            case .icon:
                if let icons, icons.supported {
                    ReviewIconPicker(model: icons)
                } else {
                    ContentUnavailableView("Icon unavailable", systemSymbol: .app)
                }
            case .page(.storage):
                StorageSettings(session: session).id(session.generation)
            case .page(.savedText):
                SavedTextSettings(session: session)
            case .page(.recovery), .reset, .inspect:
                RecoverySettings(inspect: inspect, focus: route)
            #if DEBUG
                case .page(.recordings):
                    TestRecordings()
            #endif
            case .page(.about):
                ReviewAbout()
        }
    }
}

private struct RecoverySettings: View {
    let inspect: (() -> Void)?
    let focus: SettingsRoute

    var body: some View {
        SettingsFocusScope(route: focus) {
            Form {
                SavedTextLink()
                Section {
                    RecoveryActions(inspect: inspect, context: .connection)
                } footer: {
                    Text(
                        "Resetting clears saved reviews and progress on this device. You stay paired with your Mac.",
                    )
                }
            }
        }
        .navigationTitle("Data & Recovery")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SavedTextLink: View {
    var body: some View {
        Section {
            NavigationLink("Saved Text", value: SettingsRoute.page(.savedText))
        } footer: {
            Text(
                "Sync or copy drafts and pending sends you want to keep before removing local data.",
            )
        }
    }
}
