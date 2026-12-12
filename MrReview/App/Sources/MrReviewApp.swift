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
        private let updates = MacUpdates()
    #endif

    init() {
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
        runtime = RegularRuntime(inspect: inspect)
    }

    var body: some Scene {
        WindowGroup(for: UUID.self) { id in
            runtime.root(window: id.wrappedValue, windows: windows)
                .modifier(ReviewAboutPresentation())
            #if targetEnvironment(macCatalyst)
                .environment(\.checkForReviewUpdates, updates?.checkAction)
            #endif
        } defaultValue: { UUID() }
            // Aggregate activity here so one background window cannot stop another's refresh.
            .onChange(of: activity, initial: true) { _, value in
                runtime.setActive(value == .active)
            }
        #if targetEnvironment(macCatalyst)
            .commands {
                ReviewCommands(updates: MacUpdates.MenuItem(updates: updates))
            }
        #endif
    }
}

@MainActor
protocol ApplicationRuntime: AnyObject {
    func root(window: UUID, windows: ReviewWindows) -> AnyView
    func setActive(_ active: Bool)
}

@MainActor
private final class RegularRuntime: ApplicationRuntime {
    let launch = ReviewLaunch()
    let inspect: (() -> Void)?
    #if !targetEnvironment(macCatalyst)
        private let updates = PhoneUpdates(
            info: Bundle.main.infoDictionary ?? [:],
            defaults: .standard,
        )
    #endif

    init(inspect: (() -> Void)?) {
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

    func setActive(_ active: Bool) {
        launch.setActive(active)
    }
}
