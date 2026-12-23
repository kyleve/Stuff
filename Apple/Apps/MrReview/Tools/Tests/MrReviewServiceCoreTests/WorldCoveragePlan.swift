import Foundation
import MrReviewAPI
@testable import MrReviewCore
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

extension WorldChecks {
    var folder: URL {
        world.repository.checkout.appending(path: "Plans/" + Fixture.series)
    }

    func write(_ content: String, path: String = "README.md") throws {
        try Data(content.utf8).write(to: folder.appending(path: path))
    }

    func figure() throws -> Data {
        let bytes = try #require(Data(
            base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==",
        ))
        try bytes.write(to: folder.appending(path: "figure.png"))
        return bytes
    }

    func access() async throws {
        let offer = try await JSONDecoder().decode(
            PairingOffer.self,
            from: world.mini.perform(.pair(local: true)),
        )
        let grant = try await redeem(offer)
        let original = try await send(.generation, with: grant) { try await $0.recoverGeneration() }
        #expect(original == grant.generation)
        let usage = try await world.phone.session.measureStorage().report
        try await send(.storageReport) { try await $0.sendStorageReport(usage) }
        let reports = await world.mini.state.grants.compactMap { $0.storageReport?.report }
        #expect(reports == [usage])
        let change = ReviewPairing(
            server: grant.server,
            token: grant.token,
            generation: original,
            pendingDevice: UUID(),
        )
        let replaced = try await send(.replacement, with: change) {
            try await $0.recoverGeneration()
        }
        #expect(replaced.device == change.pendingDevice)
        let retired = PairedTransport(grant, connection: WorldConnection(listener: world.listener))
        await #expect(throws: ReviewClientError.replacedStore) { try await retired.versions() }
        try await reject(.eventsHTTP, 400) { try await $0.versions() }
        let versions = try await send(.versions) { try await $0.versions() }
        #expect(versions != nil)

        let bytes = try figure()
        try write("# Review\n\n![Figure](figure.png)\n")
        let documents = try PlanLibrary(root: world.repository.checkout)
        let revision = try documents.record(
            series: Fixture.series,
            request: documents.prepare(series: Fixture.series),
            title: "First",
            author: "Owner",
            explanation: "README.md shows the original figure.png.",
        )
        try write("# Revised\n")
        let scan = try await send(.scan) { try await $0.changes(since: nil) }
        let summary = try #require(scan.reviews.first)
        #expect(summary.id == world.planID)
        let indexed = try await send(.indexed) { try await $0.indexedChanges(since: scan.cursor) }
        #expect(indexed.reviews.isEmpty && indexed.cursor == scan.cursor)
        let live = try await send(.content) {
            try await $0.content(reviewID: summary.id, digest: summary.digest, revision: nil)
        }
        #expect(live.assets.isEmpty)
        let digest = try #require(summary.historyDigest)
        let history = try await send(.history) { try await $0.history(
            reviewID: summary.id,
            digest: digest,
        ) }
        #expect(history.map(\.id) == [revision.id])
        let old = try await send(.revision) {
            try await $0.content(
                reviewID: summary.id,
                digest: revision.digest,
                revision: revision.id,
            )
        }
        #expect(old.digest != live.digest)
        let asset = try #require(old.assets.first)
        let image = try await send(.asset) {
            try await $0.image(
                reviewID: summary.id,
                digest: old.digest,
                assetID: asset.id,
                revision: revision.id,
            )
        }
        #expect(image == bytes)
        let page = try #require(old.pages.first)
        let block = try #require(page.blocks.first { $0.assetID == asset.id })
        let anchor = DiscussionAnchor(
            page: page.path,
            blockID: block.id,
            digest: old.digest,
            revision: revision.id,
            assetDigest: asset.digest,
        )
        let post = DiscussionMutation(action: .post(
            anchor: anchor,
            body: "Check this figure.",
            handler: .batch,
            draftID: UUID().uuidString.lowercased(),
            versionID: UUID().uuidString.lowercased(),
        ))
        let mac = try #require(world.mac.session.grant?.transport)
        let receipt = try await mac.send(reviewID: summary.id, mutation: post)
        #expect(receipt.eventID == post.id)
        let evidence = try await send(.evidence) { try await $0.evidence(
            reviewID: summary.id,
            digest: asset.digest,
        ) }
        #expect(evidence == bytes)
    }

    func progress() async throws {
        let image = try figure()
        try write("# Review\n\n![Figure](figure.png)\n[Extra](extra.md)\n")
        try write("# Extra\n", path: "extra.md")
        let page = try #require(PlanLibrary(root: world.repository.checkout)
            .read(series: Fixture.series).content.pages.first)
        let plan = ProgressReview.plan(.init(reviewID: world.planID, pageID: page.id))
        func read() async throws -> ProgressSnapshot {
            try await pull(.progress(.read(plan)), as: ProgressSnapshot.self)
        }
        func apply(_ action: ProgressAction, to target: ProgressTarget) async throws {
            let write = ProgressWrite(target: target, action: action)
            let receipt = try await pull(.progress(.write(write)), as: ProgressReceipt.self)
            #expect(receipt.id == write.id)
            #expect(receipt.applied)
        }
        let initial = try await read()
        let version = try await pull(.progress(.version), as: UUID.self)
        #expect(version == initial.version)
        let first = try #require(initial.files.first)
        let extra = try #require(initial.files.last)
        #expect(first.id != extra.id)
        try await apply(.bookmark(first.target.review, sequence: 2), to: first.target)
        try await apply(.skip, to: extra.target)
        let skipped = try await read()
        #expect(skipped.bookmarks.first?.sequence == 2)
        #expect(skipped.files.last?.state == .skipped)
        try await apply(.undo, to: #require(skipped.undo))
        let undone = try await read()
        #expect(undone.files.last?.state == .remaining)
        try await apply(.review, to: first.target)
        let marked = try await read()
        #expect(marked.files.first?.state == .reviewed)
        try await apply(.reset, to: #require(marked.files.first?.target))
        let reset = try await read()
        #expect(reset.files.first?.state == .remaining)
        try await apply(.review, to: #require(reset.files.first?.target))
        try await apply(.skip, to: #require(reset.files.last?.target))
        try write("# New\n")
        let changed = try await read()
        let removed = try #require(changed.files.first { $0.withdrawn })
        try await apply(.acknowledge, to: removed.target)
        let target = try #require(changed.files.first { !$0.withdrawn }?.target)
        let difference = try await pull(.progress(.compare(target)), as: ProgressComparison.self)
        let part = try #require(difference.parts.firstIndex { $0.oldImage })
        let prior = try await send(.progressImage) { try await $0.pull(.progress(.image(
            target,
            part: part,
            side: .old,
        ))) }
        #expect(prior == image)
        try await world.checkInterruptedProgressImage(target, part: part)
        let text = try #require(difference.parts.firstIndex { !$0.oldImage })
        let syntax = try await pull(.syntax(.progress(target, part: text)), as: SyntaxPatch.self)
        let visible = Set(difference.parts[text].lines.compactMap(\.old))
        #expect(syntax.old.isEmpty == false)
        #expect(syntax.old.allSatisfy { visible.contains($0.line) })
        try await apply(.opened, to: target)
        let mac = try #require(world.mac.session.grant?.transport)
        let observed = try await JSONDecoder().decode(
            ProgressSnapshot.self,
            from: mac.pull(.progress(.read(plan))),
        )
        #expect(observed.bookmarks.first?.sequence == 2)
        #expect(observed.files.first { $0.withdrawn }?.state == .acknowledged)
        #expect(observed.files.first { !$0.withdrawn }?.state == .remaining)
    }
}
