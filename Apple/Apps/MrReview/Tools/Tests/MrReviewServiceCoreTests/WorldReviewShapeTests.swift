import Foundation
import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewServiceCore
import Testing

@MainActor
struct ReviewTestWorldTestsShapes {
    @Test(arguments: [WorldReviewShape.Name.busy, .stack, .plan])
    func pairedReadersOpenSharedReview(_ name: WorldReviewShape.Name) async throws {
        let shape = try WorldReviewShape.load(name)
        try await ReviewTestWorld.run { world in
            let review = try await open(shape, in: world)
            switch name {
                case .busy: try await checkDiscussion(shape, review: review, world: world)
                case .stack: try await checkStack(review: review, world: world)
                case .plan: try await checkPlan(shape, review: review, world: world)
                case .large: Issue.record("The large comparison belongs in the stress suite")
            }
            try await world.settle()
            #expect(world.repository.github.attempts == 0)
        }
    }

    func open(_ shape: WorldReviewShape, in world: ReviewTestWorld) async throws -> PullReview {
        try world.repository.createPull(shape)
        _ = try await world.mini.perform(.catalog(.enable(Fixture.repository)))
        try await world.settle()
        for device in [world.phone, world.mac] {
            let listings = try await device.session.pullListings()
            let row = try #require(listings.first)
            let numbers = shape.stack.isEmpty ? [Fixture.id.number] : shape.stack
            #expect(row.pulls.map(\.id.number) == numbers)
            #expect(row.details?[Fixture.id.number]?.stack == shape.stack)
        }
        try await world.settle()

        let phone = world.phone.session
        let start = ContinuousClock.now
        let mark = world.trace.mark()
        let review = try await phone.pullReview(Fixture.id)
        let coldTime = start.duration(to: .now)
        let cold = world.trace.since(mark)
        #expect(review.metadata.summary.title == shape.title)
        #expect(review.metadata.stack.map(\.id.number) == shape.stack)
        let files = review.diff.files
        #expect(files.map(\.path) == shape.lines.indices.map(WorldReviewShape.path))
        #expect(files.compactMap(\.additions) == shape.lines)
        #expect(files.allSatisfy { $0.status == "A" && $0.deletions == 0 })
        try #require(files.count == shape.lines.count)
        // The API caps a manifest page at 256 files. All synthetic paths fit
        // in the byte budget, so any extra page here is redundant work.
        let pages = (files.count + 255) / 256
        #expect(cold.phone.requests == pages)
        #expect(cold.phone.responseBodyBytes > 0)
        #expect(cold.githubWrites == 0)

        let switchMark = world.trace.mark()
        let switchStart = ContinuousClock.now
        let first = try await phone.pullPatch(review, fileID: files[0].id)
        let last = try #require(files.last)
        let next = try await phone.pullPatch(review, fileID: last.id)
        let switchTime = switchStart.duration(to: .now)
        let patches = world.trace.since(switchMark)
        #expect(first.file == files[0])
        #expect(next.file == last)
        #expect(next.lines.last?.new == shape.lines.last)
        #expect(next.issue == nil)
        #expect(first.lines.compactMap(\.new) == Array(1 ... shape.lines[0]))
        #expect(first.lines.first(where: { $0.new == 1 })?.text == "let value1 = 1")
        #expect(patches.phone.requests == 2)
        #expect(patches.githubWrites == 0)

        try await world.settle()
        let warmMark = world.trace.mark()
        let warmStart = ContinuousClock.now
        let reopened = try await phone.pullReview(Fixture.id)
        let cached = try await phone.pullPatch(reopened, fileID: files[0].id)
        let warmTime = warmStart.duration(to: .now)
        let warm = world.trace.since(warmMark)
        #expect(cached == first)
        #expect(reopened.diff == review.diff)
        #expect(warm.phone.requests == pages)
        #expect(warm.phone.responseBodyBytes == 0)
        #expect(warm.githubReads == 0)
        #expect(warm.githubWrites == 0)
        #expect(warm.saves == 0)
        print("""
        \(shape.name.rawValue) v1, \(files.count) files. Phone requests / response bytes / duration
        cold \(cold.phone.requests) / \(cold.phone.responseBodyBytes) / \(coldTime)
        two patches \(patches.phone.requests) / \(patches.phone.responseBodyBytes) / \(switchTime)
        warm \(warm.phone.requests) / \(warm.phone.responseBodyBytes) / \(warmTime)
        """)
        let other = try await world.mac.session.pullReview(Fixture.id)
        #expect(other == review)
        return review
    }

    private func checkDiscussion(
        _ shape: WorldReviewShape,
        review: PullReview,
        world: ReviewTestWorld,
    ) async throws {
        for session in [world.phone.session, world.mac.session] {
            let value = try await session.codeWorkspace(review)
            let threads = try #require(value.feedback?.threads)
            #expect(threads.map(\.outdated) == shape.threads.map(\.outdated))
            #expect(threads.map { $0.messages.map(\.body) } == shape.threads.map(\.messages))
            let all = threads.flatMap(\.messages)
            #expect(Set(all.map(\.id)).count == 8)
            #expect(all.count(where: { $0.body == "Use SwiftData" }) == 3)
            for (index, thread) in threads.enumerated() {
                #expect(thread.path == WorldReviewShape.path(index))
                #expect(thread.messages.dropFirst()
                    .allSatisfy { $0.replyTo == thread.messages.first?.id })
            }
        }
    }

    private func checkStack(review: PullReview, world: ReviewTestWorld) async throws {
        let phone = world.phone.session
        let mac = world.mac.session
        let progress = try await phone.progress(.pull(review.codeDestination))
        try #require(progress.files.count == 6)
        for file in progress.files.prefix(2) {
            let receipt = try await phone.mark(.init(target: file.target, action: .review))
            #expect(receipt?.applied == true)
        }
        try await world.settle()
        var neighbors = [PullID: ProgressFile]()
        for member in review.metadata.stack {
            let open = try await mac.pullReview(member.id)
            let state = try await mac.progress(.pull(open.codeDestination))
            try #require(!state.files.isEmpty)
            if member.id == Fixture.id {
                #expect(state.files.prefix(2).allSatisfy { $0.state == .reviewed })
                #expect(state.files.dropFirst(2).allSatisfy { $0.state == .remaining })
            } else {
                #expect(open.diff.id != review.diff.id)
                try #require(state.files.count == 1)
                let file = state.files[0]
                #expect(file.state == .remaining)
                let action: ProgressAction = member.id.number == 1 ? .skip : .review
                let receipt = try await mac.mark(.init(target: file.target, action: action))
                #expect(receipt?.applied == true)
                let marked = try await mac.progress(.pull(open.codeDestination))
                try #require(marked.files.count == 1)
                #expect(marked.files[0].state == (member.id.number == 1 ? .skipped : .reviewed))
                neighbors[member.id] = marked.files[0]
            }
        }
        try #require(neighbors.count == 2)
        try await world.settle()

        let head = try await world.push()
        try await world.settle()
        #expect(head != review.diff.head)
        for session in [mac, phone] {
            let updated = try await session.pullReview(Fixture.id)
            #expect(updated.diff.head == head)
            #expect(updated.metadata.summary.title == review.metadata.summary.title)
            #expect(updated.metadata.stack.map(\.id) == review.metadata.stack.map(\.id))
            #expect(updated.diff.files.map(\.path) == review.diff.files.map(\.path))
            let state = try await session.progress(.pull(updated.codeDestination))
            try #require(state.files.map(\.path) == progress.files.map(\.path))
            #expect(state.files.filter(\.changed).map(\.path) == [progress.files[0].path])
            #expect(state.files.filter { $0.state == .reviewed }
                .map(\.path) == [progress.files[1].path])
            #expect(state.files[0].state == .remaining)
            for member in review.metadata.stack where member.id != Fixture.id {
                let neighbor = try await session.pullReview(member.id)
                #expect(neighbor.metadata.summary == member)
                let unchanged = try await session.progress(.pull(neighbor.codeDestination))
                try #require(unchanged.files.count == 1)
                // The comparison ID includes refreshed stack metadata. The
                // neighbor's own file, content and review mark must survive.
                let before = try #require(neighbors[member.id])
                let file = unchanged.files[0]
                #expect(file.id == before.id)
                #expect(file.target.fingerprint == before.target.fingerprint)
                #expect(file.target.generation == before.target.generation)
                #expect(file.state == before.state)
                #expect(!file.changed)
            }
        }
    }

    private func checkPlan(
        _ shape: WorldReviewShape,
        review: PullReview,
        world: ReviewTestWorld,
    ) async throws {
        let post = try await world.post(#require(shape.planComment))
        let body = try #require(shape.codeDraft)
        let file = try #require(review.diff.files.first)
        let anchor = CodeAnchor(
            target: review.target(file.id),
            commit: review.diff.head,
            path: file.path,
            side: .new,
            lines: 1 ... 1,
            quote: "let value1 = 1",
        )
        let draft = CodeDraft(
            id: UUID(),
            version: UUID(),
            parent: nil,
            anchor: anchor,
            threadID: nil,
            body: body,
            includesAgentText: false,
        )
        let phone = world.phone.session
        _ = try await phone.changeCode(review, .save(draft))
        try await phone.submit(post, reviewID: world.planID)
        try await world.settle()
        #expect(try await phone.unsentCodeText().isEmpty)
        let saved = try world.saved()
        #expect(saved.map(\.action) == [post.action])
        #expect(world.mac.discussion?.threads.first?.events == saved)
        let received = try await world.mac.session.codeWorkspace(review)
        #expect(received.drafts == [draft])
        #expect(received.feedback?.threads.isEmpty == true)
        #expect(received.submissions.isEmpty)

        // Reuse the same public IDs and fixture while the first world is live.
        // A shared journal or device store would leak either of the two writes.
        try await ReviewTestWorld.run { copy in
            try copy.repository.createPull(shape)
            _ = try await copy.mini.perform(.catalog(.enable(Fixture.repository)))
            try await copy.settle()
            let independent = try await copy.mac.session.pullReview(Fixture.id)
            #expect(independent.repository.registration != review.repository.registration)
            #expect(independent.diff.head != review.diff.head)
            #expect(independent.diff.files.map(\.path) == review.diff.files.map(\.path))
            #expect(try copy.saved().isEmpty)
            #expect(try await copy.mac.session.codeWorkspace(independent).drafts.isEmpty)
            try await copy.settle()
        }
        #expect(try world.saved() == saved)
        #expect(try await phone.codeWorkspace(review).drafts == [draft])
    }
}

extension ReviewTestWorldTestsStress {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MR_REVIEW_WORLD_STRESS"] == "1"))
    func largeSharedReviewWorkBudget() async throws {
        let shape = try WorldReviewShape.load(.large)
        try await WorldDirectory.run { directory in
            let baseline = try WorldDirectory.Footprint(in: directory.url)
            try await ReviewTestWorld.run(parent: directory.url) { world in
                let review = try await ReviewTestWorldTestsShapes().open(shape, in: world)
                #expect(review.diff.files.count == 539)
                #expect(review.diff.files.compactMap(\.additions).reduce(0, +) == 96288)
                try await world.settle()
                try print(
                    "Large comparison disk sample \(WorldDirectory.Footprint(in: directory.url))",
                )
            }
            #expect(try WorldDirectory.Footprint(in: directory.url) == baseline)
        }
    }
}
