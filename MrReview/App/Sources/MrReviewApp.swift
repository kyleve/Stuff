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

    init() {
        #if DEBUG
            let controller = InspectorModeController(applicationIdentifier: Bundle.main
                .bundleIdentifier ?? "com.stuff.mrreview")
            if !controller.completePendingStoreErasures(fileManager: .default) || controller
                .nextLaunch == .inspector
            {
                runtime = InspectionRuntime(controller: controller)
                return
            }
            let inspect: (() -> Void)? = controller.enterInspectorOnNextLaunch
        #else
            let inspect: (() -> Void)? = nil
        #endif
        runtime = RegularRuntime(inspect: inspect)
    }

    var body: some Scene {
        WindowGroup { runtime.root() }
            // Aggregate activity here so one background window cannot stop another's refresh.
            .onChange(of: activity, initial: true) { _, value in
                runtime.setActive(value == .active)
            }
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
        launch.start()
    }

    func root() -> AnyView {
        AnyView(ReviewWindow(launch: launch, inspect: inspect))
    }

    func setActive(_ active: Bool) {
        launch.setActive(active)
    }
}
