import MrReviewCore
import MrReviewUI
import SwiftUI
#if DEBUG
    import Inspector
#endif

@main
struct MrReviewApp: App {
    @Environment(\.scenePhase) private var activity
    @UIApplicationDelegateAdaptor(ReviewWindows.self) private var windows
    private let runtime: any ApplicationRuntime
    #if targetEnvironment(macCatalyst)
        private let updates: MacUpdates?
    #endif

    init() {
        #if targetEnvironment(macCatalyst)
            let bridge = MacPlugin()
            updates = MacUpdates(bridge: bridge)
        #endif
        #if DEBUG
            let controller = InspectorModeController(applicationIdentifier: Bundle.main
                .bundleIdentifier ?? "com.stuff.mrreview")
            // Older builds could schedule recovery of the live reader. Finish
            // confirmed erasures before either runtime opens it or handles reset.
            let recovered = controller.completePendingStoreErasures(fileManager: .default)
            if !recovered || controller.nextLaunch == .inspector {
                let canInspect = recovered && (try? ReviewStorage.finishPendingReset()) != nil
                runtime = InspectionRuntime(controller: controller, canInspect: canInspect)
                return
            }
            let inspect: (() -> Void)? = controller.enterInspectorOnNextLaunch
        #else
            let inspect: (() -> Void)? = nil
        #endif
        #if targetEnvironment(macCatalyst)
            let launch = ReviewLaunch(icons: { bridge.icons })
        #else
            let launch = ReviewLaunch()
        #endif
        runtime = RegularRuntime(launch: launch, inspect: inspect)
    }

    var body: some Scene {
        Group {
            #if targetEnvironment(macCatalyst)
                let settings = runtime.settings(windows: windows)
                readers
                    .handlesExternalEvents(matching: ["*"])
                    .commands {
                        ReviewCommands(
                            updates: MacUpdates.MenuItem(updates: updates),
                            settingsAvailable: settings.isAvailable,
                        )
                    }
                settings
            #else
                readers
            #endif
        }
        // Aggregate activity here so one background window cannot stop another's refresh.
        .onChange(of: activity, initial: true) { _, value in
            runtime.setActive(value == .active)
        }
        #if targetEnvironment(macCatalyst)
        .environment(\.checkForReviewUpdates, updates?.checkAction)
        #endif
    }

    private var readers: some Scene {
        WindowGroup(for: UUID.self) { id in
            ReviewSceneContent(id, fallback: UUID()) { window in
                runtime.root(window: window, windows: windows)
                    .modifier(ReviewAboutPresentation())
            }
        }
    }
}

@MainActor
protocol ApplicationRuntime: AnyObject {
    func root(window: UUID, windows: ReviewWindows) -> AnyView
    #if targetEnvironment(macCatalyst)
        func settings(windows: ReviewWindows) -> ReviewSettingsScene
    #endif
    func setActive(_ active: Bool)
}

@MainActor
private final class RegularRuntime: ApplicationRuntime {
    let launch: ReviewLaunch
    let inspect: (() -> Void)?
    #if !targetEnvironment(macCatalyst)
        private let updates = PhoneUpdates(
            info: Bundle.main.infoDictionary ?? [:],
            defaults: .standard,
        )
    #endif

    init(launch: ReviewLaunch, inspect: (() -> Void)?) {
        self.launch = launch
        self.inspect = inspect
        ReviewSession.installAlertDelivery()
        launch.start()
    }

    func root(window: UUID, windows: ReviewWindows) -> AnyView {
        let root = ReviewWindow(launch: launch, inspect: inspect, window: window, windows: windows)
        #if targetEnvironment(macCatalyst)
            return AnyView(root)
        #else
            return AnyView(root.environment(\.reviewUpdatePage, updates?.page))
        #endif
    }

    #if targetEnvironment(macCatalyst)
        func settings(windows: ReviewWindows) -> ReviewSettingsScene {
            ReviewSettingsScene(launch: launch, inspect: inspect, windows: windows)
        }
    #endif

    func setActive(_ active: Bool) {
        launch.setActive(active)
    }
}
