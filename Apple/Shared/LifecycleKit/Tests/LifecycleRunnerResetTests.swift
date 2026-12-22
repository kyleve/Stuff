@testable import LifecycleKit
import Testing

private struct ResetError: Error {}

@MainActor
struct LifecycleRunnerResetTests {
    @Test func teardownRunsThenRelaunchesWithItsTypedInput() async {
        var events: [String] = []
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, String>("launch") { _, _ in
                events.append("launch")
                return "session"
            }),
        )
        await runner.run()
        #expect(events == ["launch"])
        #expect(runner.phase.isReady)

        // The teardown plan roots at a real value — the thing being torn down.
        await runner.teardown(
            LaunchPlan(FixtureStep<String, Void>("teardown") { value, _ in
                events.append("teardown-\(value)")
            }),
            input: "session",
        )
        #expect(events == ["launch", "teardown-session", "launch"])
        #expect(runner.phase.isReady)
    }

    @Test func teardownNodesRunInOrder() async {
        var events: [String] = []
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, Void>("noop") { _, _ in }),
        )
        await runner.run()

        await runner.teardown(
            LaunchPlan(FixtureStep<Void, Void>("stop-gps") { _, _ in events.append("stop-gps") })
                .thenKeeping(FixtureStep<Void, Void>("clear-store") { _, _ in
                    events.append("clear-store")
                })
                .thenKeeping(FixtureStep<Void, Void>("clear-widget") { _, _ in
                    events.append("clear-widget")
                }),
            input: (),
        )
        #expect(events == ["stop-gps", "clear-store", "clear-widget"])
    }

    @Test func teardownGateParksAndResumes() async throws {
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, Void>("noop") { _, _ in }),
        )
        await runner.run()

        let task = Task { @MainActor in
            await runner.teardown(
                LaunchPlan(FixtureStep<Void, String>("prepare") { _, _ in "account" })
                    .gate(FixtureGate<String>("signing-out")),
                input: (),
            )
        }
        try await waitUntil { runner.phase.isAwaitingGate("signing-out") }
        #expect(runner.phase.gateHandle?.value as? String == "account")

        runner.phase.gateHandle?.complete()
        await task.value
        #expect(runner.phase.isReady)
    }

    @Test func teardownDetachedChildrenDrainBeforeTheRelaunch() async {
        var events: [String] = []
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, Void>("launch") { _, _ in
                events.append("launch")
            }),
        )
        await runner.run()
        events.removeAll()

        await runner.teardown(
            LaunchPlan(FixtureStep<Void, Void>("erase") { _, _ in events.append("erase") })
                .detached {
                    FixtureStep<Void, Void>("flush") { _, _ in
                        // Yield so the trunk finishes first; the relaunch must
                        // still wait for this child — no torn-down-world work
                        // may overlap the fresh launch.
                        await Task.yield()
                        events.append("flush")
                    }
                },
            input: (),
        )
        #expect(events == ["erase", "flush", "launch"])
        #expect(runner.phase.isReady)
    }

    @Test func onlyTheReplacementTeardownRelaunchesAfterTheFirstChildDrains() async throws {
        var events: [String] = []
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, Void>("launch") { _, _ in events.append("launch") }),
        )
        await runner.run()
        events.removeAll()

        var release: CheckedContinuation<Void, Never>?
        let firstPlan = LaunchPlan(FixtureStep<Void, Void>("first") { _, _ in
            events.append("first")
        })
        .detached {
            FixtureStep<Void, Void>("flush") { _, _ in
                await withCheckedContinuation { release = $0 }
                #expect(Task.isCancelled)
                events.append("drained")
            }
        }
        let first = Task { await runner.teardown(firstPlan, input: ()) }
        try await waitUntil { release != nil }

        let second = Task {
            await runner.teardown(
                LaunchPlan(FixtureStep<Void, Void>("second") { _, _ in events.append("second") }),
                input: (),
            )
        }
        // The replacement publishes .launching before waiting for the first task.
        try await waitUntil { runner.phase.isLaunching }
        release?.resume()
        await first.value
        await second.value

        #expect(events == ["first", "drained", "second", "launch"])
        #expect(runner.phase.isReady)
    }

    @Test func failedTeardownParksInFailedAndSkipsRelaunch() async {
        var relaunched = false
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, Void>("launch") { _, _ in relaunched = true }),
        )
        await runner.run()
        relaunched = false

        await runner.teardown(
            LaunchPlan(FixtureStep<Void, Void>("teardown") { _, _ in throw ResetError() }),
            input: (),
        )
        #expect(runner.phase.failed(at: "teardown"))
        #expect(!relaunched)
    }

    @Test func teardownNodesMayReuseLaunchNodeIDs() async {
        var events: [String] = []
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, Void>("shared-id") { _, _ in
                events.append("launch-side")
            }),
        )
        await runner.run()

        await runner.teardown(
            LaunchPlan(FixtureStep<Void, Void>("shared-id") { _, _ in
                events.append("teardown-side")
            }),
            input: (),
        )
        #expect(events == ["launch-side", "teardown-side", "launch-side"])
        #expect(runner.phase.isReady)
    }

    @Test func promotionDuringEraseCannotReuseItsOutputAsALaunchResult() async throws {
        var launches: [LifecycleReason] = []
        let runner = LifecycleRunner(
            reason: .undetermined,
            plan: LaunchPlan(FixtureStep<Void, String>("shared") { _, context in
                launches.append(context.reason)
                return "launch"
            }),
        )
        await runner.run()

        // This erase can commit even if the runner tries to cancel it.
        var release: CheckedContinuation<Void, Never>?
        var finishedCleanup = false
        let plan = LaunchPlan(FixtureStep<Void, String>("shared") { _, _ in
            await withCheckedContinuation { release = $0 }
            return "teardown"
        })
        .thenKeeping(FixtureStep<String, Void>("cleanup", modes: .background) { value, context in
            #expect(value == "teardown")
            #expect(context.reason == .undetermined)
            finishedCleanup = true
        })
        let reset = Task { await runner.teardown(plan, input: ()) }
        try await waitUntil { release != nil }
        let activation = Task { await runner.enterForeground() }
        try await waitUntil { runner.reason == .userForeground }
        release?.resume()
        await reset.value
        await activation.value

        #expect(finishedCleanup)
        #expect(launches == [.undetermined, .userForeground])
        #expect(runner.phase.readyValue == "launch")
    }

    @Test func promotionKeepsTheTeardownGateVisibleAndResolvable() async throws {
        var launches = 0
        let runner = LifecycleRunner(
            reason: .undetermined,
            plan: LaunchPlan(FixtureStep<Void, Void>("launch") { _, _ in launches += 1 }),
        )
        await runner.run()
        let reset = Task {
            await runner.teardown(
                LaunchPlan(FixtureGate<Void>("confirm", modes: .all)),
                input: (),
            )
        }
        try await waitUntil { runner.phase.isAwaitingGate("confirm") }
        let handle = try #require(runner.phase.gateHandle)
        let activation = Task { await runner.enterForeground() }
        try await waitUntil { runner.reason == .userForeground }
        #expect(runner.phase.gateHandle === handle)
        handle.fail(ResetError())
        await activation.value
        await reset.value

        #expect(runner.phase.failed(at: "confirm"))
        #expect(launches == 1)
    }

    @Test func failedHeadlessTeardownStaysFailedOnPromotion() async {
        var launches = 0
        let runner = LifecycleRunner(
            reason: .undetermined,
            plan: LaunchPlan(FixtureStep<Void, Void>("launch") { _, _ in launches += 1 }),
        )
        await runner.run()
        await runner.teardown(
            LaunchPlan(FixtureStep<Void, Void>("erase") { _, _ in throw ResetError() }),
            input: (),
        )
        await runner.enterForeground()

        #expect(runner.reason == .userForeground)
        #expect(runner.phase.failed(at: "erase"))
        #expect(launches == 1)
    }

    @Test func completedHeadlessTeardownLeavesAPromotableLaunch() async {
        var launches = 0
        var foregroundRuns = 0
        let runner = LifecycleRunner(
            reason: .undetermined,
            plan: LaunchPlan(FixtureStep<Void, Void>("launch") { _, _ in launches += 1 })
                .thenKeeping(FixtureStep<Void, Void>("show", modes: .foreground) { _, _ in
                    foregroundRuns += 1
                }),
        )
        await runner.run()
        await runner.teardown(LaunchPlan(FixtureStep<Void, Void>("stop") { _, _ in }), input: ())
        await runner.enterForeground()

        #expect(launches == 2)
        #expect(foregroundRuns == 1)
        #expect(runner.phase.isReady)
    }

    @Test func teardownCancelsAParkedGateInsteadOfHanging() async throws {
        // Without cooperative cancellation, `teardown()` would await the run
        // drive forever: it is parked on a gate waiting for a tap that never
        // comes.
        var teardownRan = false
        let runner = LifecycleRunner(
            reason: .userForeground,
            plan: LaunchPlan(FixtureStep<Void, String>("root") { _, _ in "session" })
                // After teardown clears the gate, the relaunch skips it and
                // runs to completion.
                .gate(FixtureGate<String>("gate") { _ in !teardownRan }),
        )
        let runTask = Task { @MainActor in await runner.run() }
        try await waitUntil { runner.phase.isAwaitingGate("gate") }

        await runner.teardown(
            LaunchPlan(FixtureStep<Void, Void>("teardown") { _, _ in teardownRan = true }),
            input: (),
        )

        await runTask.value
        #expect(teardownRan)
        // The cancelled gate was treated as a drained drive, not a failure.
        #expect(runner.phase.failure == nil)
        #expect(runner.phase.isReady)
    }
}
