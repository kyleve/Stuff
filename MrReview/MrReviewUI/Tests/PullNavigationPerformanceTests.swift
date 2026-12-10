import MrReviewAPI
@testable import MrReviewCore
@testable import MrReviewUI
import SwiftData
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullNavigationPerformanceTests {
    @Test func jumpWhileNeighboringPatchesLoad() throws {
        let fixture = try CachedReview(count: 240)
        let start = ContinuousClock.now
        try navigate(PullReader(fixture.review), fixture: fixture, farFile: 210, start: start)
    }

    @Test func revisitFilesWithTheirPatchesAlreadyDisplayed() throws {
        let fixture = try CachedReview(count: 750)
        let reader = PullReader(fixture.review)
        // Preload only the neighborhoods of the opening, near and far files.
        // This isolates layout and progress updates from inserting nearby patches.
        for index in Array(0 ... 8) + Array(12 ... 28) + Array(702 ... 718) {
            let id = fixture.review.diff.files[index].id
            try reader.display(#require(fixture.patches[id]))
        }
        try navigate(reader, fixture: fixture, farFile: 710, start: .now)
    }

    /// Keep the same wide layout on phone and tablet simulators. Include the
    /// pinned file list and production progress modifier in every sample.
    private func navigate(
        _ reader: PullReader,
        fixture: CachedReview,
        farFile: Int,
        start: ContinuousClock.Instant,
    ) throws {
        let columns = ReviewColumns()
        let size = CGSize(width: 1200, height: 850)
        columns.resized(size.width)
        try #require(columns.pinned)
        let host = UIHostingController(rootView: NavigationStack {
            CachedFeed(reader: reader, fixture: fixture)
                .environment(\.reviewColumns, columns)
        }.reviewRoot())
        host.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.verticalSizeClass = .regular
        try show(host, loadAndPlaceView: false) { host in
            let container = try #require(host.parent?.view)
            host.view.frame = CGRect(origin: .zero, size: size)
            container.addSubview(host.view)
            defer { host.view.removeFromSuperview() }

            let files = fixture.review.diff.files
            try measure("open", from: start, reader: reader) {
                reader.top != nil && reader.patches[files[0].id] != nil
            }
            // Move past the summary, then advance through the first patch.
            // The wide scroll view belongs to the diff. The file list is narrower.
            let scroll = try #require(diffScroll(in: host.view, widerThan: columns.navigatorWidth))
            for step in 1 ... 6 {
                let before = try #require(reader.top)
                let start = ContinuousClock.now
                scroll.setContentOffset(
                    CGPoint(x: 0, y: scroll.contentOffset.y + (step == 1 ? 600 : 180)),
                    animated: false,
                )
                try measure("scroll \(step)", from: start, reader: reader) {
                    guard let top = reader.top else { return false }
                    return top.file == files[0].id && top.line != nil && top != before
                }
            }
            for index in [farFile, 20, farFile] {
                let file = files[index]
                let start = ContinuousClock.now
                reader.go(reader.destination(file.id))
                try measure("jump \(index)", from: start, reader: reader) {
                    reader.scroll == nil && reader.top?.file == file.id && reader
                        .patches[file.id] != nil
                }
            }
        }
    }

    /// Report actual elapsed times for same-machine comparisons. The loose
    /// ceiling catches multi-second hangs without comparing CI frame timings.
    private func measure(
        _ name: String,
        from start: ContinuousClock.Instant,
        reader: PullReader,
        until visible: () -> Bool,
    ) throws {
        let frames = Frames()
        let link = CADisplayLink(target: frames, selector: #selector(Frames.advance))
        link.add(to: .main, forMode: .common)
        defer { link.invalidate() }
        // A distant header can appear briefly and drift away as neighboring
        // patches load. Cross a display refresh before declaring the jump done.
        var ready: Int?
        do {
            try waitFor(timeout: 15) {
                guard visible() else {
                    ready = nil
                    return false
                }
                if let ready {
                    return frames.count > ready
                }
                ready = frames.count
                return false
            }
        } catch {
            throw TestHostError(
                "Failed to finish \(name). Visible \(String(describing: reader.top)), requested \(String(describing: reader.scroll?.position)), loaded \(reader.patches.count) files. \(error)",
            )
        }
        let elapsed = start.duration(to: .now)
        print("MrReview navigation \(reader.review.diff.files.count) files \(name) \(elapsed)")
        #expect(elapsed < .seconds(10), "\(name) stalled for \(elapsed)")
    }

    @MainActor private final class Frames: NSObject {
        private(set) var count = 0
        @objc func advance() {
            count += 1
        }
    }

    private func diffScroll(in view: UIView, widerThan sidebar: CGFloat) -> UIScrollView? {
        if let scroll = view as? UIScrollView, scroll.bounds.width > sidebar,
           scroll.contentSize.height > scroll.bounds.height
        {
            return scroll
        }
        return view.subviews.lazy.compactMap { diffScroll(in: $0, widerThan: sidebar) }.first
    }
}

private struct CachedFeed: View {
    let reader: PullReader
    let fixture: CachedReview

    var body: some View {
        PullFeed(reader: reader, patch: { id, _ in
            try #require(fixture.patches[id])
        }, image: { _, _ in throw TestHostError("Unexpected image") })
            .modifier(ProgressControls.pull(
                session: fixture.session,
                reader: reader,
                resume: nil,
                latest: {},
            ))
    }
}

@MainActor
private struct CachedReview {
    let review: PullReview
    let session: ReviewSession
    let patches: [String: PullPatch]

    init(count: Int) throws {
        let original = PullReaderTests().review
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
                additions: 48,
                deletions: 0,
            )
        }
        review = PullReview(
            repository: original.repository,
            metadata: original.metadata,
            diff: .init(id: "pair", base: "b", mergeBase: "m", head: "h", files: files),
            focus: [],
            plans: [],
        )
        let lines = (1 ... 48).map { (line: Int) in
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
            redeem: { _, _ in throw TestHostError("Unexpected pairing") },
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
        try #require(session.savedProgress(source)?.files.count == count)
    }

    private struct OfflineVault: PairingVault {
        func load() throws -> ReviewPairing? {
            nil
        }

        func replace(with _: ReviewPairing?) throws {
            throw TestHostError("Unexpected pairing")
        }
    }
}
