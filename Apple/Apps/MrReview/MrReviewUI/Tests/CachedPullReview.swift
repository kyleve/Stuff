import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewUI
import SwiftData
import SwiftUI

/// The native Catalyst probe and hosted simulator tests exercise the same
/// production feed, file list and progress controls without a paired device.
struct CachedFeed: View {
    let reader: PullReader
    let fixture: CachedReview

    var body: some View {
        PullFeed(reader: reader, patch: { id, _ in
            guard let patch = fixture.patches[id] else { throw NavigationFixtureError.missingPatch }
            return patch
        }, image: { _, _ in throw NavigationFixtureError.unexpectedImage })
            .modifier(ProgressControls.pull(
                session: fixture.session,
                reader: reader,
                resume: nil,
                latest: { _ in },
            ))
    }
}

@MainActor
struct CachedReview {
    let review: PullReview
    let session: ReviewSession
    let patches: [String: PullPatch]

    init(count: Int, linesPerFile: Int = 48) throws {
        let summary = PullSummary(
            id: .init(repository: "local/fixture", number: 42),
            title: "Review fixture",
            baseRef: "main",
            headRef: "feature",
            base: "b",
            head: "h",
            draft: true,
            state: "OPEN",
        )
        let files = (0 ..< count).map { index in
            PullFile(
                id: "file-\(index)",
                status: "A",
                old: nil,
                new: .init(
                    path: "Sources/Item\(index).swift",
                    mode: "100644",
                    oid: "blob-\(index)",
                ),
                additions: linesPerFile,
                deletions: 0,
            )
        }
        review = PullReview(
            repository: .init(
                id: "repo",
                name: summary.id.repository,
                account: "local",
                registration: UUID(),
            ),
            metadata: .init(summary: summary, body: nil, stack: [], issue: nil),
            diff: .init(id: "pair", base: "b", mergeBase: "m", head: "h", files: files),
            focus: [],
            plans: [],
        )
        let lines = (1 ... linesPerFile).map { (line: Int) in
            PullLine(kind: .addition, old: nil, new: line, text: "let value\(line) = \(line)")
        }
        patches = Dictionary(uniqueKeysWithValues: files.map {
            ($0.id, PullPatch(file: $0, lines: lines, issue: nil))
        })

        let schema = Schema(ReviewStorage.modelTypes)
        let container = try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true),
        ])
        session = ReviewSession(
            store: DeviceStore(modelContainer: container),
            vault: OfflineVault(),
            redeem: { _, _ in throw NavigationFixtureError.unexpectedPairing },
            connect: { _ in preconditionFailure("Unexpected connection") },
        )
        let source = ProgressReview.pull(PullReader(review).destination())
        session.pullRegistrations = [review.repository.registration]
        session.progressSnapshots[source] = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: files.map { file in
                ProgressFile(
                    path: file.path,
                    target: .init(
                        review: source,
                        fileID: file.id,
                        fingerprint: file.id,
                        generation: UUID(),
                    ),
                    state: .remaining,
                )
            },
        )
        guard session.savedProgress(source)?.files.count == count
        else { throw NavigationFixtureError.missingProgress }
    }

    private struct OfflineVault: PairingVault {
        func load() throws -> ReviewPairing? {
            nil
        }

        func replace(with _: ReviewPairing?) throws {
            throw NavigationFixtureError.unexpectedPairing
        }
    }
}

private enum NavigationFixtureError: Error {
    case missingPatch
    case missingProgress
    case unexpectedImage
    case unexpectedPairing
}
