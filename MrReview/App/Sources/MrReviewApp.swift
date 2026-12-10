import MrReviewCore
import MrReviewUI
import SwiftUI
#if DEBUG
    import Inspector
#endif

@main
struct MrReviewApp: App {
    @Environment(\.scenePhase) private var activity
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
        WindowGroup {
            runtime.root()
            #if targetEnvironment(macCatalyst)
                .environment(\.checkForReviewUpdates, updates?.checkAction)
            #endif
        }
        // Aggregate activity here so one background window cannot stop another's refresh.
        .onChange(of: activity, initial: true) { _, value in
            runtime.setActive(value == .active)
        }
        #if targetEnvironment(macCatalyst)
        .commands {
            CommandGroup(after: .appInfo) { MacUpdates.MenuItem(updates: updates) }
        }
        #endif
    }
}

@MainActor
protocol ApplicationRuntime: AnyObject {
    func root() -> AnyView
    func setActive(_ active: Bool)
}

@MainActor
private final class RegularRuntime: ApplicationRuntime {
    let launch = ReviewLaunch()
    let inspect: (() -> Void)?

    init(inspect: (() -> Void)?) {
        self.inspect = inspect
        ReviewSession.installAlertDelivery()
        launch.start()
    }

    func root() -> AnyView {
        AnyView(ReviewWindow(launch: launch, inspect: inspect))
    }

    func setActive(_ active: Bool) {
        launch.setActive(active)
    }
}
