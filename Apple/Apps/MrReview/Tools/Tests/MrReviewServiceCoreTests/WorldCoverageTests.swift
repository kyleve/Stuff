import Foundation
import MrReviewAPI
@testable import MrReviewCore
import MrReviewDocuments
@testable import MrReviewServiceCore
import Synchronization
import Testing

/// Use the same comparison for the live router, exercise log and negative controls.
private struct InventoryGaps<Item: Hashable> {
    let missing: Set<Item>
    let stale: Set<Item>

    init(expected: Set<Item>, actual: Set<Item>) {
        missing = expected.subtracting(actual)
        stale = actual.subtracting(expected)
    }

    func check() {
        #expect(missing.isEmpty)
        #expect(stale.isEmpty)
    }
}

@MainActor
struct ReviewTestWorldTestsCoverage {
    @Test func exchanges() async throws {
        var denied = Set<WorldAction>()
        var recovered = Set<WorldAction>()
        for fixture in WorldAction.Fixture.allCases {
            let observations = try await exercise(fixture)
            denied.formUnion(observations.denied)
            recovered.formUnion(observations.recovered)
        }
        let actions = Set(WorldAction.allCases)
        InventoryGaps(expected: actions, actual: denied).check()
        InventoryGaps(expected: actions.subtracting(WorldChecks.refusalOnly), actual: recovered)
            .check()
    }

    private typealias Observations = (denied: Set<WorldAction>, recovered: Set<WorldAction>)

    private func exercise(_ fixture: WorldAction.Fixture) async throws -> Observations {
        var denied = Set<WorldAction>()
        var recovered = Set<WorldAction>()
        let agent = WorldCoverageAgent()
        let provider = fixture == .agent || fixture == .comparison ? agent : nil
        let catalog = [.comparison, .delivery, .discard].contains(fixture)
        try await ReviewTestWorld.run(catalog: catalog, model: provider) { world in
            let checks = WorldChecks(world)
            let registered = world.listener.router().routes.map { WorldRoute(
                $0.method,
                $0.path.description,
            ) }
            let declared = Set(WorldAction.allCases.map(\.contract.route))
            InventoryGaps(expected: Set(registered), actual: declared).check()
            #expect(registered.count == declared.count)
            let mark = world.trace.mark()
            switch fixture {
                case .agent: try await checks.agent(agent)
                case .access: try await checks.access()
                case .discussion: try await checks.discussion()
                case .progress: try await checks.progress()
                case .comparison: try await checks.comparison()
                case .delivery: try await checks.delivery()
                case .discard: try await checks.discard()
            }
            try await world.settle()
            agent.verify(fixture)
            let writes = switch fixture {
                case .delivery: 5
                case .discard: 2
                default: 0
            }
            #expect(world.trace.since(mark).githubWrites == writes)
            let actions = Set(WorldAction.allCases.filter { $0.contract.test == fixture })
            // Before enabling scripted writes, reject stale or unknown commands
            // for each of the six GitHub operations in a separate fresh world.
            let stale = fixture == .comparison ? WorldChecks.staleCommands : []
            InventoryGaps(expected: actions.union(stale), actual: checks.denied).check()
            let rejected = actions.intersection(WorldChecks.refusalOnly).union(stale)
            InventoryGaps(expected: rejected, actual: checks.refused).check()
            InventoryGaps(
                expected: actions.subtracting(WorldChecks.refusalOnly),
                actual: checks.recovered,
            ).check()
            denied = checks.denied
            recovered = checks.recovered
        }
        return (denied, recovered)
    }

    @Test func inventoryDetectsMissingStaleAndUnexecutedRows() async throws {
        try await ReviewTestWorld.run { world in
            let registered = Set(world.listener.router().routes.map { WorldRoute(
                $0.method,
                $0.path.description,
            ) })
            let rows = Set(WorldAction.allCases)
            let shared = Set(1 ... 39).subtracting([23, 24, 33, 34, 37])
            #expect(Set(rows.flatMap(\.contract.requirements)) == shared)
            let missing = Set(rows.subtracting([.pair]).map(\.contract.route))
            let dropped = InventoryGaps(expected: registered, actual: missing)
            #expect(dropped.missing == [WorldRoute(.post, "/api/pair")])
            let stale = WorldRoute(.get, "/api/pair")
            let added = InventoryGaps(
                expected: registered,
                actual: Set(rows.map(\.contract.route)).union([stale]),
            )
            #expect(added.stale == [stale])
            // Even a complete set of routes cannot detect a missing nested command.
            let observed = rows.subtracting([.reopenCode])
            #expect(observed.contains(.resolveCode))
            #expect(Set(observed.map(\.contract.route)) == registered)
            let skipped = InventoryGaps(expected: rows, actual: observed)
            #expect(skipped.missing == [.reopenCode])
            let empty = InventoryGaps(expected: rows, actual: [])
            #expect(empty.missing == rows)
        }
    }
}

@MainActor
final class WorldChecks {
    /// Allowed gaps only. Do not count a failed authenticated request as a
    /// successful round trip. A new gap or a retired exception fails the suite.
    static let refusalOnly: Set<WorldAction> = [
        .eventsHTTP, // HTTP requires an upgrade, covered separately in command_test.rb.
        .agentReply,
        .startEdit,
        .agentEvidence, // Agent-only operations.
        .longInbox, // A 4 KiB cursor cannot be issued by this inbox.
    ]

    static let staleCommands: Set<WorldAction> = [
        .previewCode,
        .submit,
        .reconcileCode,
        .confirmDiscard,
        .resolveCode,
        .reopenCode,
    ]

    let world: ReviewTestWorld
    private(set) var denied = Set<WorldAction>()
    private(set) var recovered = Set<WorldAction>()
    private(set) var refused = Set<WorldAction>()

    init(_ world: ReviewTestWorld) {
        self.world = world
    }

    /// Use a fresh connection so cache hits, setup traffic and the other
    /// reader's polling cannot supply a missing observation. Capture only the
    /// action and status, even when checking a credential-bearing exchange.
    private func exercise<Value: Sendable>(
        _ action: WorldAction,
        expected: Int,
        _ call: (WorldConnection) async throws -> Value,
    ) async throws -> Value {
        let statuses = Mutex<[Int]>([])
        func connection(denied: Bool) -> WorldConnection {
            WorldConnection(listener: world.listener, prepare: { request in
                var outgoing = request
                if action == .eventsHTTP {
                    outgoing.url = request.url?.deletingLastPathComponent()
                        .appending(path: "events")
                }
                if denied {
                    let field = action == .pair ? "X-Mr-Review-Build" : "Authorization"
                    outgoing.setValue(nil, forHTTPHeaderField: field)
                }
                return outgoing
            }, deliver: { request, response, bytes in
                try action.verify(request)
                statuses.withLock { $0.append(response.statusCode) }
                if denied, action != .pair {
                    let failure = try JSONDecoder().decode(ReviewFailure.self, from: bytes)
                    let safe = failure.message == explanation(Access.unauthorized)
                    #expect(safe)
                    #expect(response.value(forHTTPHeaderField: "X-Mr-Review-Revoked") == nil)
                }
                return (response, bytes)
            })
        }
        let status = action == .pair ? 426 : 401
        let documents = try PlanLibrary(root: world.repository.checkout)
        let checksDiscussion = action.contract.effect == .checkout || action.contract
            .effect == .agent
        let discussion = checksDiscussion ? try documents.discussion(series: Fixture.series) : nil
        let before = await world.mini.state
        do {
            _ = try await call(connection(denied: true))
            Issue.record("Unauthenticated \(action) succeeded")
        } catch let error as ReviewClientError {
            try #require(error == .server(status))
        }
        try #require(statuses.withLock { $0 } == [status])
        let after = await world.mini.state
        let unchanged = before.drafts == after.drafts && before.answers == after.answers &&
            before.progress == after.progress && before.code == after.code &&
            before.ruleOverrides == after.ruleOverrides && before.inbox?.choices == after.inbox?
            .choices
        #expect(before.grants.map(\.storageReport) == after.grants.map(\.storageReport))
        try #require(unchanged, "Denied \(action) changed private work")
        if let discussion {
            let preserved = try documents.discussion(series: Fixture.series) == discussion
            try #require(preserved, "Denied \(action) changed the checkout")
        }
        denied.insert(action)
        do {
            let value = try await call(connection(denied: false))
            try #require(
                statuses.withLock { $0 } == [status, 200],
                "\(action) expected \(action.contract.result)",
            )
            recovered.insert(action)
            return value
        } catch {
            try #require(
                statuses.withLock { $0 } == [status, expected],
                "\(action) expected \(action.contract.result)",
            )
            if expected != 200 {
                refused.insert(action)
            }
            throw error
        }
    }

    func send<Value: Sendable>(
        _ action: WorldAction,
        with pairing: ReviewPairing? = nil,
        _ call: (PairedTransport) async throws -> Value,
    ) async throws -> Value {
        let owner = try #require(pairing ?? world.phone.session.grant?.pairing)
        return try await exercise(action, expected: 200) { connection in
            try await call(PairedTransport(owner, connection: connection))
        }
    }

    func reject(
        _ action: WorldAction,
        _ status: Int,
        _ call: (PairedTransport) async throws -> some Sendable,
    ) async throws {
        let owner = try #require(world.phone.session.grant?.pairing)
        do {
            _ = try await exercise(action, expected: status) { connection in
                try await call(PairedTransport(owner, connection: connection))
            }
            Issue.record("Unexpected success for \(action)")
        } catch DiscussionError.conflict {
            #expect(status == 409 || status == 422 || status == 400)
        } catch let error as ReviewClientError {
            let expected: ReviewClientError = switch status {
                case 404: .unavailable
                case 409: .changed
                default: .server(status)
            }
            #expect(error == expected)
        }
    }

    func pull<Value: Decodable & Sendable>(
        _ query: PullQuery,
        as _: Value.Type,
    ) async throws -> Value {
        try await send(.observed(query)) { client in
            try await JSONDecoder().decode(Value.self, from: client.pull(query))
        }
    }

    func reject(_ query: PullQuery, _ status: Int) async throws {
        try await reject(.observed(query), status) { try await $0.pull(query) }
    }

    func redeem(_ offer: PairingOffer) async throws -> ReviewPairing {
        try await exercise(.pair, expected: 200) { connection in
            try await PairedTransport.redeem(
                server: ReviewServer(address: offer.address),
                request: ReviewPairRequest(code: offer.code, deviceName: "Spare"),
                connection: connection,
            )
        }
    }
}
