import Foundation
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

@MainActor
struct ReviewTestWorldTestsStress {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MR_REVIEW_WORLD_STRESS"] == "1"))
    func pairedWorldsReturnToBaseline() async throws {
        let start = ContinuousClock.now
        try await WorldDirectory.run { fixture in
            let parent = fixture.url
            let baseline = try WorldDirectory.Footprint(in: parent)
            try #require(baseline.entries == 0 && baseline.allocatedBytes == 0)
            print("Baseline \(baseline)")

            let sequential = Batch(parent: parent, size: 1)
            for index in 0 ..< 200 {
                try await sequential.exercise(index)
                try #require(try WorldDirectory.Footprint(in: parent) == baseline)
            }
            print(
                "200 sequential paired worlds, sampled peak \(sequential.peakFiles) files, \(sequential.peakBytes) allocated bytes",
            )

            let parallel = Batch(parent: parent, size: 8)
            try await withThrowingTaskGroup(of: Void.self) { tasks in
                for index in 0 ..< parallel.size {
                    tasks.addTask { try await parallel.exercise(index) }
                }
                while try await tasks.next() != nil {}
            }
            print(
                "8 overlapping paired worlds, sampled peak \(parallel.peakFiles) files, \(parallel.peakBytes) allocated bytes",
            )
            #expect(parallel.peakFiles > sequential.peakFiles)
            #expect(parallel.peakBytes > sequential.peakBytes)
            let final = try WorldDirectory.Footprint(in: parent)
            #expect(final == baseline)
            print("Final \(final) after \(start.duration(to: .now))")
        }
    }

    @MainActor
    private final class Batch {
        let parent: URL
        let size: Int
        private(set) var peakFiles = 0
        private(set) var peakBytes: Int64 = 0
        private var waiting: [AsyncStream<Void>.Continuation] = []

        init(parent: URL, size: Int) {
            self.parent = parent
            self.size = size
        }

        func exercise(_ index: Int) async throws {
            weak var mini: MrReviewServiceCore.Library?
            weak var phone: DeviceStore?
            weak var mac: DeviceStore?
            weak var repository: WorldRepository?
            try await ReviewTestWorld.run(parent: parent) { world in
                mini = world.mini
                phone = world.phone.session.store
                mac = world.mac.session.store
                repository = world.repository
                let id = world.planID
                #expect(world.phone.session.outbox(id).sends.isEmpty)
                let post = try await world.post("Offline comment \(index)")
                try await world.offlineSend(post)
                try await self.sampleTogether()
                #expect(world.phone.session.outbox(id).sends.map(\.mutation) == [post])
                #expect(world.mac.session.outbox(id).sends.isEmpty)
                #expect(try world.saved().isEmpty)
            }
            // Also catch an owner that outlived its scope after its files disappeared.
            try #require(phone == nil)
            try #require(mac == nil)
            try #require(mini == nil)
            try #require(repository == nil)
        }

        private func sampleTogether() async throws {
            // Keep each writer alive until the last has persisted its offline send.
            // A failed sibling cancels the task group and releases the waits.
            if waiting.count + 1 < size {
                let gate = AsyncStream<Void>.makeStream()
                waiting.append(gate.continuation)
                for await _ in gate.stream {}
                try Task.checkCancellation()
                return
            }
            defer {
                for gate in waiting {
                    gate.finish()
                }
                waiting.removeAll()
            }
            let sample = try WorldDirectory.Footprint(in: parent)
            try #require(sample.files > 0 && sample.allocatedBytes > 0)
            peakFiles = max(peakFiles, sample.files)
            peakBytes = max(peakBytes, sample.allocatedBytes)
        }
    }
}
