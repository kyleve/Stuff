#if targetEnvironment(macCatalyst)
    import MrReviewCore
    import SwiftUI

    /// Catalyst has WindowGroup but no Settings scene. One value brings the
    /// same window forward without encoding a search or a destination.
    enum SettingsWindowID: Codable, Hashable {
        case settings
    }

    extension EnvironmentValues {
        @Entry var settingsWindow: SettingsWindowRequest?
    }

    public struct ReviewSettingsScene: Scene {
        private let launch: ReviewLaunch?
        private let inspect: (() -> Void)?
        private let windows: ReviewWindows

        public init(launch: ReviewLaunch?, inspect: (() -> Void)?, windows: ReviewWindows) {
            self.launch = launch
            self.inspect = inspect
            self.windows = windows
        }

        public var isAvailable: Bool {
            launch?.runner.phase.readyValue?.paired == true
        }

        public var body: some Scene {
            let style = MrReviewStylesheet.default.settings
            WindowGroup("Settings", for: SettingsWindowID.self) { id in
                ReviewSceneContent(id, fallback: .settings) { _ in
                    SettingsWindow(launch: launch, inspect: inspect, windows: windows)
                        .modifier(ReviewAboutPresentation())
                }
                .frame(
                    minWidth: style.minimumWindowSize.width,
                    minHeight: style.minimumWindowSize.height,
                )
                .handlesExternalEvents(preferring: [], allowing: [])
            }
            .defaultSize(style.windowSize)
            .windowResizability(.contentMinSize)
            .handlesExternalEvents(matching: [])
            .commandsRemoved()
        }
    }

    private struct SettingsWindow: View {
        let launch: ReviewLaunch?
        let inspect: (() -> Void)?
        let windows: ReviewWindows
        @Environment(\.dismissWindow) private var dismissWindow
        @Environment(\.openWindow) private var openWindow

        var body: some View {
            if let launch, let session = launch.runner.phase.readyValue, session.paired {
                WindowPreferences(
                    launch: launch,
                    session: session,
                    inspect: inspect,
                    windows: windows,
                )
                .id(session.inboxAccess)
                .environment(\.reviewIcons, launch.icons)
                .modifier(ReadingPreferences())
            } else if let launch, !launch.runner.phase.isReady, launch.runner.phase.failure == nil {
                ProgressView("Opening Mr Review")
            } else {
                // A restored window can outlive the pairing or open in Inspector.
                Color.clear.onAppear {
                    if windows.lastReader == nil {
                        openWindow(value: UUID())
                    }
                    // This scene may have appeared before its restored value is set.
                    dismissWindow()
                }
            }
        }
    }

    private struct WindowPreferences: View {
        let launch: ReviewLaunch
        let session: ReviewSession
        let inspect: (() -> Void)?
        let windows: ReviewWindows
        @Environment(\.openWindow) private var openWindow
        @Environment(\.scenePhase) private var activity
        @State private var navigation = SettingsNavigation(open: .appearance)
        @State private var sceneID: String?

        var body: some View {
            let request = windows.settings
            ReviewSettings(navigation: navigation, session: session, inspect: inspect) {
                try await launch.forget(session)
            }
            .background(ReviewSceneID(id: $sceneID).frame(width: 0, height: 0))
            .onChange(of: sceneID) { old, current in
                if current != nil || request.sceneID == old {
                    request.sceneID = current
                }
            }
            .onChange(of: request.savedTextGeneration, initial: true) {
                request.deliver(to: navigation, generation: session.generation)
            }
            .onChange(of: alertForSettings, initial: true) { _, delivery in
                // Leave the delivery pending until the reader becomes key.
                if delivery != nil {
                    openWindow(value: windows.lastReader ?? UUID())
                }
            }
        }

        private var alertForSettings: InboxDelivery? {
            guard activity == .active, let delivery = session.inboxTarget, let id = sceneID,
                  ReviewRecipient.choose(
                      delivery.sceneID,
                      among: ReviewRecipient.connected,
                      settings: id,
                  ) == id
            else { return nil }
            return delivery
        }
    }
#endif
