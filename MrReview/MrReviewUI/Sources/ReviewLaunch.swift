import LifecycleKit
import LifecycleKitUI
import MrReviewCore
import SwiftUI

private enum LaunchStep {
    case reset
    case restore
    case retire
}

private struct FinishReset: LifecycleStep {
    let id = LaunchStep.reset
    func run(_: Void, _: LifecycleStepContext) async throws {
        try ReviewStorage.finishPendingReset()
    }
}

private struct Restore: LifecycleStep {
    let id = LaunchStep.restore
    func run(_: Void, _: LifecycleStepContext) async throws -> ReviewSession {
        try await ReviewSession.open()
    }
}

private struct Retire: LifecycleStep {
    let id = LaunchStep.retire
    func run(_ session: ReviewSession, _: LifecycleStepContext) async throws {
        await session.shutdown()
    }
}

/// One runner per process. A scene can become active before, during or after the
/// local store opens. Apply the latest activity to the session that actually won.
@MainActor public final class ReviewLaunch {
    let runner = LifecycleRunner(
        reason: .undetermined,
        plan: LaunchPlan(FinishReset()).then(Restore()),
    )
    private var active = false

    public init() {}

    public func start() {
        Task {
            await runner.run()
            applyActivity()
        }
    }

    public func setActive(_ active: Bool) {
        self.active = active
        applyActivity()
        guard active else { return }
        Task {
            await runner.run()
            guard self.active else { return }
            await runner.enterForeground()
            applyActivity()
        }
    }

    private func applyActivity() {
        if case let .ready(session) = runner.phase {
            session.setActive(active)
        }
    }

    func forget(_ session: ReviewSession) async throws {
        guard case let .ready(current) = runner.phase, current === session else { return }
        try await session.disconnect()
        await runner.teardown(LaunchPlan(Retire()), input: session)
        applyActivity()
    }
}

public struct ReviewWindow: View {
    @Environment(\.scenePhase) private var activity
    @State private var navigation = ReviewNavigation()
    private let launch: ReviewLaunch
    private let inspect: (() -> Void)?

    private let window: UUID
    private let windows: ReviewWindows

    public init(
        launch: ReviewLaunch,
        inspect: (() -> Void)?,
        window: UUID,
        windows: ReviewWindows,
    ) {
        self.window = window
        self.windows = windows
        self.launch = launch
        self.inspect = inspect
    }

    public var body: some View {
        LifecycleContainer(launch.runner, isPresentationVisible: activity == .active) { _ in
            ProgressView("Opening Mr Review")
        } failure: { failure in
            #if targetEnvironment(macCatalyst)
                LaunchFailure(error: failure.error, inspect: inspect)
            #else
                NavigationStack { LaunchFailure(error: failure.error, inspect: inspect) }
            #endif
        } content: { session in
            LibraryWindow(session: session, navigation: navigation, inspect: inspect) {
                try await launch.forget(session)
            }
            .id(session.generation)
        }
        .modifier(ReviewLinkRouting(
            launch: launch,
            window: window,
            windows: windows,
            navigation: navigation,
        ))
        .modifier(ReadingPreferences())
    }
}
