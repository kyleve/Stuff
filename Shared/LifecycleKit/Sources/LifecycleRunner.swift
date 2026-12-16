import Observation

/// Drives a `LaunchPlan` to completion, publishing a single observable
/// `phase` the host renders. The engine and every step run on the main actor;
/// heavy work is expected to be delegated to actors from inside a step's body.
///
/// Lifecycle:
/// - The synchronous `initializePrerequisites` runs at `init`, before any
///   async work — use it for the cheap, must-exist-now wiring a background
///   relaunch can't wait for (e.g. installing a `CLLocationManager` delegate).
/// - `run()` walks the plan's trunk in order, threading each node's typed
///   output into the next node's input and skipping nodes whose `modes`
///   don't include the launch reason (only pass-through nodes may gate — see
///   `LaunchPlan`). Detached groups fan out concurrently and never block the
///   trunk. A thrown trunk step parks the runner in `.failed` — a **terminal**
///   state: there is no retry, so the recovery for a failed launch is
///   relaunching the app.
/// - `enterForeground()` promotes a runner that started headless (its
///   `reason` was `.background` or `.undetermined`) once a window actually
///   appears, re-driving the plan so the now-applicable foreground-only
///   nodes (gates, foreground work) run. (Promotion is the *only* reason the
///   memo exists — a fresh launch never re-walks a node.)
///
/// A replacement drive cancels its predecessor and waits for it to drain.
/// Promotion can replace a headless launch. During teardown it only makes the
/// current surface visible and selects the reason for the next launch.
@MainActor
@Observable
public final class LifecycleRunner<Launch: Sendable> {
    /// The single value the host renders. Each case carries exactly what its
    /// surface needs — and `.ready` carries the trunk's final value, so the
    /// app surface cannot be rendered without the proof the launch produced.
    public enum Phase {
        /// Before (or between) trunk nodes — show the splash.
        case launching
        /// A trunk step is running; its context feeds splash caption/progress.
        case running(LifecycleStepContext)
        /// A gate parked the trunk; the UI resolves the handle to continue.
        case awaitingGate(LifecycleGateHandle)
        /// A trunk node threw. Terminal — the host shows an error surface (no
        /// retry); the recovery is relaunching the app.
        case failed(LifecycleFailure)
        /// The trunk finished — hand its output to the app's main UI.
        /// Detached children may still be draining; they can't regress this.
        case ready(Launch)
    }

    /// The single value the host renders.
    public private(set) var phase: Phase = .launching

    /// Failures from detached (fire-and-forget) children. Deliberately *off*
    /// the phase: a detached failure is observable here (and worth logging by
    /// the consumer) but never fails the drive or blocks `.ready`. Reset when
    /// a fresh attempt begins, like the memoized outputs.
    public private(set) var detachedFailures: [LifecycleFailure] = []

    /// A promotion and the headless launch it supersedes share this memo.
    /// A step can finish successfully while the old drive drains, so the
    /// replacement must see those late writes too. Teardown never uses a memo.
    @MainActor
    private final class LaunchMemo {
        var outputs: [AnyHashable: any Sendable] = [:]
    }

    /// Which plan owns the task, including while its detached children drain.
    /// The task stays available after completion so later run() calls can join it.
    private enum Drive {
        case notStarted
        case launch(memo: LaunchMemo, task: Task<Void, Never>)
        case teardown(Task<Void, Never>)

        var task: Task<Void, Never>? {
            switch self {
                case .notStarted: nil
                case let .launch(_, task), let .teardown(task): task
            }
        }
    }

    @ObservationIgnored private var drive: Drive = .notStarted
    @ObservationIgnored private let launchNodes: [LaunchPlanNode]

    /// Scene activation makes the current phase visible even if the plan has
    /// already failed or teardown is still running.
    public private(set) var reason: LifecycleReason

    /// Changes only the observed launch reason, modeling a promotion whose
    /// intermediate drive phases coalesced between SwiftUI renders.
    @_spi(Testing)
    public func promoteReasonToForegroundForTesting() {
        reason = .userForeground
    }

    public init(
        reason: LifecycleReason,
        initializePrerequisites: @MainActor () -> Void = {},
        plan: LaunchPlan<some Hashable & Sendable, Void, Launch>,
    ) {
        self.reason = reason
        launchNodes = plan.nodes
        initializePrerequisites()
    }

    /// Walk the plan once. Safe to call repeatedly; only the first call
    /// drives the nodes, and later callers await that drive instead of
    /// starting a second one. Returns once the trunk *and* its detached
    /// children have drained (`.ready` is published as soon as the trunk
    /// finishes, before the children do).
    public func run() async {
        if let task = drive.task {
            await task.value
        } else {
            await launch(memo: LaunchMemo())
        }
    }

    /// Call only when a scene becomes active. A headless launch resumes with
    /// its completed outputs and runs any newly applicable foreground nodes.
    /// A terminal failure becomes visible without retrying the failed node.
    public func enterForeground() async {
        guard reason.buildsNoViewTree else { return }
        reason = .userForeground
        switch phase {
            case .failed: return
            case .launching, .running, .awaitingGate, .ready: break
        }

        switch drive {
            case .notStarted:
                await run()
            case let .launch(memo, _):
                await launch(memo: memo)
            case let .teardown(task):
                // The original teardown may still need a visible gate or a
                // final cleanup step. Its relaunch will see the new reason.
                await task.value
        }
    }

    /// Run a teardown `plan` rooted at `input` (logout / erase), then
    /// relaunch from the top so the app returns to its initial state — e.g.
    /// first-run onboarding shows again once the teardown clears the "has
    /// onboarded" flag.
    ///
    /// If a teardown node throws, the runner parks in the terminal `.failed`
    /// and does not relaunch — the erase leaves prior state intact (a thrown
    /// erase never reaches the session drop), so relaunching the app returns
    /// to the working app rather than a half-erased one. The teardown's
    /// detached children (if any) are drained *before* the relaunch begins,
    /// so no torn-down-world work overlaps the fresh launch.
    public func teardown<Input: Sendable>(
        _ plan: LaunchPlan<some Hashable & Sendable, Input, some Sendable>,
        input: Input,
    ) async {
        await teardownErased(nodes: plan.nodes, input: input)
    }

    /// `teardown(_:input:)` after erasure — the `LifecycleDriving` seam the
    /// UI proxy forwards through (see `LifecycleDriving`). Cancels any
    /// in-flight drive, drains it, walks the teardown once, then relaunches
    /// from the top — landing in `.ready` only if both complete.
    package func teardownErased(nodes: [LaunchPlanNode], input: any Sendable) async {
        let previous = drive.task
        previous?.cancel()
        let teardownReason = reason
        phase = .launching
        let task = Task { [weak self] in
            guard let self else { return }
            await previous?.value
            let outcome = await withDiscardingTaskGroup { group in
                await self.walk(
                    nodes,
                    input: input,
                    reason: teardownReason,
                    memo: nil,
                    group: &group,
                )
            }
            // A newer teardown may have superseded this one while its
            // detached children drained. Only the owner may start a launch.
            guard case .completed = outcome, !Task.isCancelled,
                  case let .teardown(owner) = drive else { return }
            let memo = LaunchMemo()
            drive = .launch(memo: memo, task: owner)
            detachedFailures.removeAll()
            await runLaunchPlan(memo: memo)
        }
        drive = .teardown(task)
        await task.value
    }

    private func launch(memo: LaunchMemo) async {
        let previous = drive.task
        previous?.cancel()
        phase = .launching
        let task = Task { [weak self] in
            guard let self else { return }
            await previous?.value
            await runLaunchPlan(memo: memo)
        }
        drive = .launch(memo: memo, task: task)
        await task.value
    }

    /// Walk the launch trunk inside a task group (the group owns any detached
    /// children it spawns), publishing `.ready` with the trunk's output as
    /// soon as the trunk completes — *before* the children drain, which
    /// happens on scope exit. A superseded (cancelled) walk publishes nothing.
    private func runLaunchPlan(memo: LaunchMemo) async {
        await withDiscardingTaskGroup { group in
            let outcome = await self.walk(
                self.launchNodes,
                input: (),
                reason: self.reason,
                memo: memo,
                group: &group,
            )
            guard case let .completed(value) = outcome, !Task.isCancelled else { return }
            self.phase = .ready(value as! Launch)
        }
    }

    /// The outcome of walking a trunk.
    private enum WalkOutcome {
        /// Every applicable node finished; carries the trunk value after the
        /// last one.
        case completed(any Sendable)
        /// A node threw a non-cancellation error; `phase` is now `.failed`
        /// (terminally).
        case failed
        /// The drive was superseded (cancelled); `phase` is left for the
        /// drive that cancelled it to set.
        case cancelled
    }

    /// Walk `nodes` in order, threading the trunk value through steps and
    /// gates, spawning detached children into `group`, and honoring the
    /// memoized run-once set.
    private func walk(
        _ nodes: [LaunchPlanNode],
        input: any Sendable,
        reason: LifecycleReason,
        memo: LaunchMemo?,
        group: inout DiscardingTaskGroup,
    ) async -> WalkOutcome {
        var value = input
        var index = 0
        while index < nodes.count {
            if Task.isCancelled {
                return .cancelled
            }

            switch nodes[index] {
                case let .step(node):
                    // Already finished this attempt (e.g. before an
                    // `enterForeground()` promotion re-drove from the top) —
                    // don't run it again; adopt its recorded output.
                    if let memoized = memo?.outputs[node.id] {
                        value = memoized
                        break
                    }
                    // Only pass-through steps can carry a narrowed mode set
                    // (LaunchPlan preconditions the rest), so skipping here
                    // never leaves a hole in the data flow.
                    guard node.modes.contains(reason.modeSet) else { break }
                    let context = LifecycleStepContext(stepID: node.id, reason: reason)
                    phase = .running(context)
                    do {
                        let output = try await node.run(value, context)
                        memo?.outputs[node.id] = output
                        value = output
                    } catch {
                        // A dependency can throw CancellationError while this drive
                        // is still current. Only a cancelled drive can leave phase
                        // publication to its replacement.
                        guard !Task.isCancelled else { return .cancelled }
                        phase = .failed(LifecycleFailure(stepID: node.id, error: error))
                        return .failed
                    }

                case let .gate(node):
                    if memo?.outputs[node.id] != nil {
                        break
                    }
                    guard node.modes.contains(reason.modeSet) else { break }
                    // A skipped gate is *not* memoized: `isNeeded` re-evaluates
                    // on the promotion re-drive, so a gate skipped headless
                    // still shows once the launch is user-visible.
                    guard await node.isNeeded(value) else { break }
                    if Task.isCancelled {
                        return .cancelled
                    }
                    let handle = LifecycleGateHandle(node: node, reason: reason, value: value)
                    phase = .awaitingGate(handle)
                    do {
                        try await handle.waitForResolution()
                        memo?.outputs[node.id] = value
                    } catch {
                        guard !Task.isCancelled else { return .cancelled }
                        phase = .failed(LifecycleFailure(stepID: node.id, error: error))
                        return .failed
                    }

                case let .detached(children):
                    // Fan out and keep walking: children never block the trunk.
                    for child in children {
                        guard memo?.outputs[child.id] == nil,
                              child.modes.contains(reason.modeSet) else { continue }
                        spawnDetached(
                            child,
                            value: value,
                            reason: reason,
                            memo: memo,
                            group: &group,
                        )
                    }
            }
            index += 1
        }
        return .completed(value)
    }

    /// Run one detached child in `group`. Success is memoized (a re-drive
    /// doesn't repeat it); a real failure is recorded on `detachedFailures`
    /// — observable, never fatal; a failed child is *not* memoized, so the
    /// next re-drive retries it. A cancelled child (its drive was superseded)
    /// records nothing, mirroring the trunk's cancelled-is-not-failed rule.
    private func spawnDetached(
        _ child: DetachedNode,
        value: any Sendable,
        reason: LifecycleReason,
        memo: LaunchMemo?,
        group: inout DiscardingTaskGroup,
    ) {
        // Formed as a main-actor `@Sendable` closure so it may capture the
        // (non-`Sendable`, main-actor-confined) node; the group task then
        // captures only this closure, which crosses safely.
        let operation: @Sendable @MainActor () async -> Void = { [weak self] in
            let context = LifecycleStepContext(stepID: child.id, reason: reason)
            do {
                try await child.run(value, context)
                memo?.outputs[child.id] = ()
            } catch {
                guard !Task.isCancelled, let self else { return }
                detachedFailures.append(LifecycleFailure(stepID: child.id, error: error))
            }
        }
        group.addTask {
            await operation()
        }
    }
}

// MARK: - Phase inspection

@MainActor
extension LifecycleRunner.Phase {
    public var isLaunching: Bool {
        switch self {
            case .launching: true
            case .running, .awaitingGate, .failed, .ready: false
        }
    }

    public var isReady: Bool {
        switch self {
            case .ready: true
            case .launching, .running, .awaitingGate, .failed: false
        }
    }

    /// The trunk's output, once the launch finished.
    public var readyValue: Launch? {
        switch self {
            case let .ready(value): value
            case .launching, .running, .awaitingGate, .failed: nil
        }
    }

    /// The context of the currently running trunk step, if any.
    public var runningContext: LifecycleStepContext? {
        switch self {
            case let .running(context): context
            case .launching, .awaitingGate, .failed, .ready: nil
        }
    }

    /// The id of the currently running trunk step, if any.
    public var runningStepID: AnyHashable? {
        runningContext?.stepID
    }

    /// The handle of the gate the trunk is parked at, if any.
    public var gateHandle: LifecycleGateHandle? {
        switch self {
            case let .awaitingGate(handle): handle
            case .launching, .running, .failed, .ready: nil
        }
    }

    /// The failure, if the launch failed.
    public var failure: LifecycleFailure? {
        switch self {
            case let .failed(failure): failure
            case .launching, .running, .awaitingGate, .ready: nil
        }
    }

    /// Whether the step with `id` is the one currently running. Handy in
    /// tests that drive the runner until a particular step is active, and
    /// reads better than comparing the `AnyHashable` `runningStepID` to a
    /// raw token.
    public func isRunning(_ id: AnyHashable) -> Bool {
        runningStepID == id
    }

    /// Whether the trunk is parked at the gate with `id`.
    public func isAwaitingGate(_ id: AnyHashable) -> Bool {
        gateHandle?.id == id
    }

    /// Whether the launch failed in the node with `id`.
    public func failed(at id: AnyHashable) -> Bool {
        failure?.stepID == id
    }
}

@MainActor
extension LifecycleRunner.Phase {
    /// A value identity for the *surface* the container renders, so it can
    /// animate transitions between surfaces with `.animation(_:value:)` (the
    /// phase itself isn't `Equatable`).
    ///
    /// `launching` and `running` collapse to `.splash`: a step advancing
    /// keeps showing the splash, so it must not retrigger a top-level
    /// transition and flash it. Reaching a gate, `.failed`, or `.ready` is a
    /// real surface change and animates.
    package enum SurfaceIdentity: Hashable {
        case splash
        case gate(AnyHashable)
        case failed(AnyHashable)
        case ready
    }

    package var surfaceIdentity: SurfaceIdentity {
        switch self {
            case .launching, .running: .splash
            case let .awaitingGate(handle): .gate(handle.id)
            case let .failed(failure): .failed(failure.stepID)
            case .ready: .ready
        }
    }
}
