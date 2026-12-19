import Foundation
import MrReviewAPI
@testable import MrReviewCore
import MrReviewDocuments
@testable import MrReviewServiceCore
import SwiftData
import Testing

/// A scoped, socket-free installation with two real, separately paired readers.
@MainActor
final class ReviewTestWorld {
    private nonisolated static let port = 8787
    private(set) var phone: WorldDevice
    let mac: WorldDevice
    private(set) var mini: MrReviewServiceCore.Library
    private(set) var listener: Listener
    private let identity: Identity
    private let makeMini: () throws -> MrReviewServiceCore.Library
    let planID: String
    let trace: WorldRecording
    let repository: WorldRepository
    private let activity: WorldActivity
    private let catalog: Bool
    private let serviceClock: WorldClock

    static func run(
        _ scenario: WorldRecording.Scenario = .control,
        catalog: Bool = false,
        model: (any AnswerModel)? = nil,
        parent: URL? = nil,
        beforeCheckpoint: @escaping @Sendable () throws -> Void = {},
        _ test: @escaping @MainActor (ReviewTestWorld) async throws -> Void,
    ) async throws {
        let trace = try WorldRecording(scenario)
        try await trace.run {
            try await withResources(
                trace,
                catalog: catalog,
                model: model,
                parent: parent,
                beforeCheckpoint: beforeCheckpoint,
                test,
            )
        }
    }

    /// Controls that deliberately interrupt setup or teardown inspect the raw
    /// result here, without exporting a failure for a passing test.
    static func withResources(
        _ trace: WorldRecording,
        catalog: Bool = false,
        model: (any AnswerModel)? = nil,
        parent: URL? = nil,
        beforeCheckpoint: @escaping @Sendable () throws -> Void = {},
        startupTimeout: Duration = .seconds(60),
        beforeStart: @escaping @MainActor () async throws -> Void = {},
        _ test: @escaping @MainActor (ReviewTestWorld) async throws -> Void,
    ) async throws {
        do {
            try await WorldDirectory.run(parent: parent) { directory in
                let activity = WorldActivity()
                let serviceClock = WorldClock(activity)
                let repository = try WorldRepository(directory: directory, trace: trace)
                defer { repository.github.verify() }
                let installation = Installation(
                    checkout: repository.checkout,
                    parent: directory.url.appending(path: "server"),
                )
                try Installation.secureDirectory(installation.generation)
                let identity = try directory.identity()
                try registerPlan(installation, identity: identity)
                trace.event(.mini, .registered)
                func makeMini() throws -> MrReviewServiceCore.Library {
                    try MrReviewServiceCore.Library(
                        installation: installation,
                        identity: identity,
                        initialPort: port,
                        diagnostics: Diagnostics { event, _ in
                            if event == .hintQueued {
                                activity.begin()
                            }
                        },
                        model: model,
                        discussionClient: repository.discussion,
                        github: GitHubPulls(invoke: repository.query),
                        transfer: repository,
                        catalogTime: serviceClock.now,
                        // Catalog checks stop before speculative diffs. A real Git
                        // writer outside our lease could survive a killed runner.
                        prefetch: { _, _, _ in },
                        persist: { context in
                            try beforeCheckpoint()
                            try context.save()
                            trace.event(.mini, .checkpoint)
                        },
                    )
                }
                let initial = try makeMini()
                var mini = initial
                do {
                    let world = try await monitor(timeout: startupTimeout, onTimeout: {
                        trace.event(.mini, .timedOut)
                        // The startup call itself is still outstanding, in addition
                        // to any queued hints already counted by the service.
                        trace.measure(.mini, .blocked, value: 1 + activity.outstanding)
                    }) {
                        try await beforeStart()
                        try Task.checkCancellation()
                        try await initial.start(port: port)
                        trace.event(.mini, .started)
                        let usePulls = catalog || trace.scenario == .missedUpdate
                        if usePulls {
                            try repository.createPull()
                            try Task.checkCancellation()
                            _ = try await initial.perform(.catalog(.enable(Fixture.repository)))
                            trace.event(.mini, .catalogEnabled, operation: .catalog)
                        }
                        let planID = try #require(await initial.summaries.first?.id)
                        return try ReviewTestWorld(
                            mini: initial,
                            makeMini: makeMini,
                            identity: identity,
                            planID: planID,
                            trace: trace,
                            repository: repository,
                            activity: activity,
                            catalog: usePulls,
                            serviceClock: serviceClock,
                        )
                    }
                    // The test can replace the service. Always drain its current
                    // instance before releasing the temporary checkout.
                    defer { mini = world.mini }
                    try await world.exercise(test)
                } catch {
                    trace.recordThrown()
                    await shutdown(mini)
                    throw error
                }
                await shutdown(mini)
            }
        } catch {
            switch error {
                case WorldDirectory.Failure.cleanup, WorldDirectory.Failure.removal:
                    trace.event(.mini, .cleanupFailed)
                default: trace.event(.mini, .teardown)
            }
            throw error
        }
        trace.event(.mini, .teardown)
    }

    /// Force the same public ID in every world. Random identifiers would
    /// conceal a shared draft cache keyed only by review ID.
    private static func registerPlan(_ installation: Installation, identity: Identity) throws {
        let store = try Checkpoints(
            url: installation.store,
            checkout: installation.checkoutIdentity(identity),
            createIfMissing: true,
        )
        let documents = try PlanLibrary(root: installation.checkout)
        var state = store.current
        state.registrations[Fixture.series] = try Registration(
            identity: documents.seriesIdentity(series: Fixture.series),
            id: "34B8ECAF-A1CD-4388-8A83-1A53A01C254F",
        )
        try store.save(state)
    }

    private static func shutdown(_ mini: MrReviewServiceCore.Library) async {
        let inbox = await mini.inboxTask
        await mini.shutdown()
        await inbox?.value
        #expect(await !mini.hasSubscribers)
    }

    private init(
        mini: MrReviewServiceCore.Library,
        makeMini: @escaping () throws -> MrReviewServiceCore.Library,
        identity: Identity,
        planID: String,
        trace: WorldRecording,
        repository: WorldRepository,
        activity: WorldActivity,
        catalog: Bool,
        serviceClock: WorldClock,
    ) throws {
        self.trace = trace
        self.mini = mini
        self.identity = identity
        self.makeMini = makeMini
        self.activity = activity
        self.planID = planID
        self.repository = repository
        self.catalog = catalog
        self.serviceClock = serviceClock
        listener = Listener(library: mini, route: .local(Self.port, identity))
        let root = repository.directory.url.appending(path: "devices")
        phone = try WorldDevice(
            name: .phone,
            root: root,
            listener: listener,
            trace: trace,
            activity: activity,
        )
        mac = try WorldDevice(
            name: .mac,
            root: root,
            listener: listener,
            trace: trace,
            activity: activity,
        )
    }

    /// Relaunch from the same vault and on-disk queues. The other reader
    /// stays subscribed, so it can observe changes during this handoff.
    func relaunchPhone() async throws {
        let vault = phone.vault
        let posts = phone.posts
        await phone.stop()
        phone = try WorldDevice(
            name: .phone,
            root: repository.directory.url.appending(path: "devices"),
            listener: listener,
            trace: trace,
            activity: activity,
            vault: vault,
        )
        phone.posts = posts
        try await phone.session.restore()
        phone.session.setActive(true)
        try await settle()
    }

    func restartMini(reset: Bool = false) async throws {
        try await settle()
        try await phone.goOffline()
        try await mac.goOffline()
        await Self.shutdown(mini)
        if reset {
            let installation = await mini.installation
            let owner = try #require(try installation.lock())
            _ = try Checkpoints.reset(
                at: installation.store,
                checkout: installation.checkoutIdentity(identity),
                confirm: true,
                holding: owner,
            )
        }
        mini = try makeMini()
        try await mini.start(port: Self.port)
        listener = Listener(library: mini, route: .local(Self.port, identity))
        try await phone.switchServer(to: listener)
        try await mac.switchServer(to: listener)
        if reset {
            // A stream with the previous generation cannot subscribe. The
            // normal poll learns about replacement and starts fresh streams.
            try await phone.advance(to: .poll)
            try await mac.advance(to: .poll)
        }
        try await settle()
    }

    private func exercise(_ test: @escaping @MainActor (ReviewTestWorld) async throws
        -> Void) async throws
    {
        do {
            try await monitored {
                try await self.phone.pair(with: self.mini)
                self.trace.event(.phone, .paired)
                try await self.mac.pair(with: self.mini)
                self.trace.event(.mac, .paired)
                try await self.settle()
                self.trace.event(.mini, .ready)
                try await test(self)
            }
        } catch {
            trace.recordThrown()
            phone.recordWaits()
            mac.recordWaits()
            trace.measure(.mini, .blocked, value: activity.outstanding)
            await stop()
            throw error
        }
        await stop()
    }

    /// Bound reads, callbacks and the scenario itself, even outside settle().
    /// Always join the task before releasing the directory's writer lease.
    func monitored(
        timeout: Duration = .seconds(60),
        _ body: @escaping @MainActor () async throws -> Void,
    ) async throws {
        try await Self.monitor(timeout: timeout, onTimeout: {
            self.trace.event(.mini, .timedOut)
            self.phone.releaseBlockedDraft()
            self.mac.releaseBlockedDraft()
            self.phone.releaseHeldRead()
            self.mac.releaseHeldRead()
        }, body)
    }

    private static func monitor<Value: Sendable>(
        timeout: Duration,
        onTimeout: @escaping @MainActor () -> Void,
        _ body: @escaping @MainActor () async throws -> Value,
    ) async throws -> Value {
        let work = Task { try await body() }
        let watchdog = Task {
            try await Task.sleep(for: timeout)
            onTimeout()
            work.cancel()
        }
        let result = await withTaskCancellationHandler {
            await work.result
        } onCancel: {
            work.cancel()
        }
        watchdog.cancel()
        if case .success = await watchdog.result {
            throw WorldActivity.Failure.stalled
        }
        try Task.checkCancellation()
        return try result.get()
    }

    private func stop() async {
        await phone.stop()
        await mac.stop()
        #expect(activity.idle)
        activity.changes.continuation.finish()
    }

    /// The poll parks only after reconciliation. Hints count from enqueue
    /// through the end of the read. Window projections can wake more work.
    func settle() async throws {
        for _ in 0 ..< 20 {
            try Task.checkCancellation()
            try await activity.until { self.phone.idle && self.mac.idle && self.activity.idle }
            await mini.inboxTask?.value
            await mini.preparation.worker?.value
            guard activity.idle else { continue }
            try await phone.follow(planID, catalog: catalog)
            try await mac.follow(planID, catalog: catalog)
            if activity.idle {
                return
            }
        }
        throw WorldActivity.Failure.stepLimit
    }

    func post(_ text: String) async throws -> DiscussionMutation {
        let content = try await phone.session.read(planID, allowOlderCopy: false)
        let page = try #require(content.pages.first)
        let block = try #require(page.blocks.last)
        return DiscussionMutation(action: .post(
            anchor: DiscussionAnchor(page: page.path, blockID: block.id, digest: content.digest),
            body: text,
            handler: .batch,
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
        ))
    }

    func offlineSend(_ send: DiscussionMutation) async throws {
        try await phone.goOffline()
        try await phone.session.submit(send, reviewID: planID)
        try await waitForOfflineAttempt()
    }

    func waitForOfflineAttempt() async throws {
        try await settle()
        guard case .interrupted = phone.session.connection, phone.offlineAttempts > 0 else {
            throw WorldActivity.Failure.unexpectedWork
        }
    }

    func saved() throws -> [DiscussionEvent] {
        let documents = try PlanLibrary(root: repository.checkout)
        return try documents.discussion(series: Fixture.series).threads.flatMap(\.events)
    }

    func push() async throws -> String {
        try trace.decide(.github, .push, operation: .catalog)
        let next = try repository.push()
        serviceClock.advance(by: .seconds(31))
        try trace.decide(.mini, .check, operation: .catalog, tick: serviceClock.tick)
        let mark = trace.mark()
        await mini.observePulls(now: serviceClock.now())
        #expect(trace.since(mark).githubReads > 0)
        return next
    }
}
