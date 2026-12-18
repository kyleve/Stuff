import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullNavigationPerformanceTests {
    @Test func jumpWhileNeighboringPatchesLoad() async throws {
        let fixture = try CachedReview(count: 240)
        let start = ContinuousClock.now
        try await navigate(PullReader(fixture.review), fixture: fixture, farFile: 210, start: start)
    }

    @Test func revisitFilesWithTheirPatchesAlreadyDisplayed() async throws {
        let fixture = try CachedReview(count: 750)
        let reader = PullReader(fixture.review)
        // Preload only the neighborhoods of the opening, near and far files.
        // This isolates layout and progress updates from inserting nearby patches.
        for index in Array(0 ... 8) + Array(12 ... 28) + Array(702 ... 718) {
            let id = fixture.review.diff.files[index].id
            try reader.display(#require(fixture.patches[id]))
        }
        try await navigate(reader, fixture: fixture, farFile: 710, start: .now)
    }

    @Test func resizingBottomControlsKeepsTheCurrentLineOrTheEndInView() async throws {
        let fixture = try CachedReview(count: 2, linesPerFile: 40)
        let reader = PullReader(fixture.review)
        for section in reader.sections {
            try reader.display(#require(fixture.patches[section.id]))
        }
        @MainActor func content(height: CGFloat) -> some View {
            PullDocumentRows(
                reader: reader,
                patch: { _, _ in throw URLError(.badURL) },
                image: { _, _ in Data() },
                barHeight: height,
            ).frame(width: 360, height: 400).reviewRoot()
        }
        let host = UIHostingController(rootView: content(height: 50))
        try await show(host) { host in
            try await waitForAsync { reader.top != nil }
            let view = try #require(diffScroll(in: host.view, widerThan: 0) as? PullCollectionView)
            @MainActor func resize(_ height: CGFloat) async throws {
                host.rootView = content(height: height)
                try await waitForHostedState("Update the same collection's inset", in: host.view) {
                    view.window != nil && view.contentInset.bottom == height
                }
                view.layoutIfNeeded()
            }

            let line = IndexPath(item: 15, section: 1)
            view.scrollToItem(at: line, at: .top, animated: false)
            view.layoutIfNeeded()
            let original = try #require(view.cellForItem(at: line)).frame.minY - view.bounds.minY
            try await resize(104)
            try await resize(50)
            let restored = try #require(view.cellForItem(at: line)).frame.minY - view.bounds.minY
            #expect(abs(original - restored) <= 1)

            let last = IndexPath(item: view.numberOfItems(inSection: 2) - 1, section: 2)
            view.scrollToItem(at: last, at: .bottom, animated: false)
            view.layoutIfNeeded()
            // Jumping to a self-sizing row can land on its estimated height.
            // Start at the actual scroll limit once the last row is measured.
            @MainActor func scrollLimit() -> CGFloat {
                view.contentSize.height - view.bounds.height + view.adjustedContentInset.bottom
            }
            view.setContentOffset(CGPoint(x: 0, y: scrollLimit()), animated: false)
            view.layoutIfNeeded()
            try #require(abs(view.contentOffset.y - scrollLimit()) <= 1)
            for height: CGFloat in [104, 50] {
                try await resize(height)
                let end = try #require(view.cellForItem(at: last)).frame.maxY
                let visibleBottom = view.bounds.maxY - view.adjustedContentInset.bottom
                #expect(end <= visibleBottom + 1)
                #expect(abs(view.contentOffset.y - scrollLimit()) <= 1)
            }
        }
    }

    @Test(arguments: [true, false])
    func passingALoadedFileRequiresAnUninterruptedPan(controlsChanged: Bool) async throws {
        let fixture = try CachedReview(count: 8, linesPerFile: 4)
        let reader = PullReader(fixture.review)
        for section in reader.sections {
            try reader.display(#require(fixture.patches[section.id]))
        }
        let source = ProgressReview.pull(reader.destination())
        let progress = try #require(fixture.session.savedProgress(source))
        let first = progress.files[0].target
        var saved = [ProgressTarget]()
        let review = ScrollReview(
            target: { id in progress.files.first { $0.id == id }?.target },
            save: { saved.append($0) },
        )
        let host = UIHostingController(rootView: NavigationStack {
            PullFeed(
                reader: reader,
                patch: { _, _ in throw URLError(.badURL) },
                image: { _, _ in Data() },
            )
            .environment(\.scrollReview, review)
            .environment(\.reviewBar, .example(page: false, total: progress.files.count))
        }.reviewRoot())
        try await show(host) { host in
            try await waitForAsync { reader.isVisible(.init(file: first.fileID)) }
            let view = try #require(diffScroll(in: host.view, widerThan: 0) as? PullCollectionView)
            let coordinator = try #require(view.delegate as? PullCollection)
            let header = IndexPath(item: 0, section: 1)
            let next = IndexPath(item: 0, section: 2)
            // Real programmatic scrolls and the system's return to the top
            // never authorize a write, even with all the patches cached.
            view.scrollToItem(at: next, at: .top, animated: false)
            coordinator.synchronize()
            #expect(coordinator.scrollViewShouldScrollToTop(view))
            view.scrollToItem(at: header, at: .top, animated: false)
            view.layoutIfNeeded()
            coordinator.synchronize()
            #expect(saved.isEmpty)

            // Replay a slow pan across the actual self-sized cells. Keep
            // gesture classification separate from the layout under test.
            let original = view.contentOffset
            let start = try #require(view.layoutAttributesForItem(at: header)).frame.minY
            let boundary = try #require(view.layoutAttributesForItem(at: next)).frame.minY
            let time = ContinuousClock.now
            for (step, top) in [start, (start + boundary) / 2, boundary - 2, boundary + 1]
                .enumerated()
            {
                var viewport = view.bounds.inset(by: view.adjustedContentInset)
                viewport.origin.y = top
                let cells = try #require(view.collectionViewLayout
                    .layoutAttributesForElements(in: viewport))
                let visible = cells
                    .filter {
                        $0.representedElementCategory == .cell && $0.frame.intersects(viewport)
                    }
                    .sorted { $0.frame.minY < $1.frame.minY }
                #expect(saved.isEmpty)
                // A changed inset can cause another scroll callback before
                // the pan ends. It mustn't complete the preceding file.
                if step == 3 {
                    var rows = coordinator.document
                    if controlsChanged {
                        rows.barHeight += 50
                    }
                    coordinator.update(rows, environment: coordinator.environment)
                }
                coordinator.reviewScroll(
                    visible,
                    viewport: viewport,
                    motion: .reading,
                    review: review,
                    now: time + .milliseconds(step * 250),
                )
            }
            #expect(saved == (controlsChanged ? [] : [first]))
            #expect(view.contentOffset == original)
            #expect(reader.scroll == nil)

            // During a scroll the diff should extend behind the glass. At the
            // end, the last row must be able to rest above the controls.
            let control = try #require(hostedAccessibilityObjects(in: host.view).first {
                $0.accessibilityLabel == "Review progress" || $0.accessibilityLabel == "Review"
            })
            let viewport = UIAccessibility.convertToScreenCoordinates(view.bounds, in: view)
            #expect(viewport.maxY >= control.accessibilityFrame.maxY)
            let section = view.numberOfSections - 1
            let last = IndexPath(item: view.numberOfItems(inSection: section) - 1, section: section)
            view.scrollToItem(at: last, at: .bottom, animated: false)
            view.layoutIfNeeded()
            coordinator.synchronize()
            let cell = try #require(view.cellForItem(at: last))
            let row = UIAccessibility.convertToScreenCoordinates(cell.bounds, in: cell)
            #expect(row.maxY <= control.accessibilityFrame.minY)
            #expect(saved == (controlsChanged ? [] : [first]))
        }
    }

    @Test func lateRulesAndContextKeepThePartlyReadLineAtTheSamePixel() async throws {
        let fixture = try CachedReview(count: 4, linesPerFile: 100)
        let ordinary = PullRuleExample().result(.regular)
        var ready = false
        defer { ready = true }
        let rules = PullRuleService(read: { _ in
            try await waitForAsync { ready }
            return ordinary
        }, write: { _, _, _ in ordinary }, preview: { .init() })
        let reader = PullReader(fixture.review, rules: rules)
        let section = reader.sections[0]
        let patch = try #require(fixture.patches[section.id])
        reader.display(patch)
        let host = UIHostingController(rootView: NavigationStack {
            CachedFeed(reader: reader, fixture: fixture)
        }.reviewRoot())
        try await show(host) { host in
            let frames = Frames()
            let link = CADisplayLink(target: frames, selector: #selector(Frames.advance))
            link.add(to: .main, forMode: .common)
            defer { link.invalidate() }
            @MainActor func settle() async throws {
                let start = frames.count
                try await waitForAsync { frames.count - start >= 6 }
            }

            try await waitForAsync { reader.isVisible(.init(file: section.id)) }
            let view = try #require(diffScroll(in: host.view, widerThan: 0) as? PullCollectionView)
            let line = PullPosition(file: section.id, side: .new, line: 35)
            @MainActor func path() throws -> IndexPath {
                let item = try #require(section.entries.firstIndex(where: { $0.id == line }))
                return IndexPath(item: item, section: 1)
            }
            @MainActor func offset() throws -> CGFloat {
                let frame = try #require(view.layoutAttributesForItem(at: path())?.frame)
                return frame.minY - view.adjustedContentInset.top - view.contentOffset.y
            }
            try view.scrollToItem(at: path(), at: .top, animated: false)
            try await settle()
            let y = try offset() + view.contentOffset.y + 6
            view.setContentOffset(CGPoint(x: 0, y: y), animated: false)
            try await waitForAsync { reader.top == line }
            try await settle()
            let original = try offset()
            try #require(original < 0 && reader.rulesPending(section.id))
            ready = true
            try await waitForAsync { !reader.rulesPending(section.id) }
            try await settle()
            #expect(reader.top == line)
            #expect(try abs(offset() - original) <= 1)

            // Adding preceding context changes both row indices and estimates.
            let prefix = (1 ... 40).map { PullLine(
                kind: .deletion,
                old: $0,
                new: nil,
                text: "before",
            ) }
            reader.display(PullPatch(file: patch.file, lines: prefix + patch.lines, issue: nil))
            try await settle()
            #expect(reader.top == line)
            #expect(try abs(offset() - original) <= 1)
        }
    }

    @Test func tallViewportKeepsShortFilesAndFoldedHeadersReadable() async throws {
        let fixture = try CachedReview(count: 40, linesPerFile: 1)
        let reader = PullReader(fixture.review)
        let files = fixture.review.diff.files
        for (index, file) in files.enumerated() {
            // Seed patches before mounting, so this measures the reader's
            // visible rows independently of response arrival order.
            try reader.display(#require(fixture.patches[file.id]))
            if index.isMultiple(of: 2) {
                reader.toggleFile(file.id)
                try #require(reader.isHidden(file.id))
            }
        }

        let size = CGSize(width: 1200, height: 1800)
        let columns = ReviewColumns()
        columns.resized(size.width)
        let host = UIHostingController(rootView: NavigationStack {
            CachedFeed(reader: reader, fixture: fixture).environment(\.reviewColumns, columns)
        }.reviewRoot())
        host.traitOverrides.horizontalSizeClass = .regular
        host.traitOverrides.verticalSizeClass = .regular
        try await show(host, loadAndPlaceView: false) { host in
            let container = try #require(host.parent?.view)
            host.view.frame = CGRect(origin: .zero, size: size)
            container.addSubview(host.view)
            defer { host.view.removeFromSuperview() }

            let frames = Frames()
            let link = CADisplayLink(target: frames, selector: #selector(Frames.advance))
            link.add(to: .main, forMode: .common)
            defer { link.invalidate() }

            @MainActor func readable(from start: Int) -> Bool {
                // A cached patch or a spacer in the right position does not
                // count. Require six headers and the actual line in each
                // unfolded file to intersect the mounted scroll viewport.
                (start ..< start + 6).allSatisfy { index in
                    let id = files[index].id
                    let line = PullPosition(file: id, side: .new, line: 1)
                    return reader.isVisible(.init(file: id)) &&
                        reader.isVisible(line) == !index.isMultiple(of: 2)
                }
            }
            @MainActor func staysReadable(from start: Int) async throws {
                let beginning = frames.count
                try await waitForAsync {
                    frames.count - beginning >= 8 || !readable(from: start)
                }
                try #require(
                    readable(from: start),
                    "Rows disappeared while the viewport was at rest.",
                )
            }
            try await waitForAsync { readable(from: 0) }
            try await staysReadable(from: 0)

            @MainActor func scroll(to start: Int, direction: CGFloat) async throws {
                let document = try #require(diffScroll(
                    in: host.view,
                    widerThan: columns.navigatorWidth,
                ))
                for _ in 0 ..< 40 {
                    if readable(from: start) {
                        try await staysReadable(from: start)
                        return
                    }
                    let inset = document.adjustedContentInset
                    let end = document.contentSize.height - document.bounds.height + inset.bottom
                    let next = max(-inset.top, min(end, document.contentOffset.y + direction * 160))
                    let began = frames.count
                    document.setContentOffset(
                        .init(x: document.contentOffset.x, y: next),
                        animated: false,
                    )
                    try await waitForAsync { frames.count - began >= 2 }
                }
                throw TestHostError(
                    "Could not scroll into the six files beginning at \(files[start].path).",
                )
            }
            try await scroll(to: 16, direction: 1)
            #expect(!reader.isVisible(.init(file: files[0].id)))
            try await scroll(to: 0, direction: -1)
        }
    }

    /// Keep the same wide layout on phone and tablet simulators. Include the
    /// pinned file list and production progress modifier in every sample.
    private func navigate(
        _ reader: PullReader,
        fixture: CachedReview,
        farFile: Int,
        start: ContinuousClock.Instant,
    ) async throws {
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
        try await show(host, loadAndPlaceView: false) { host in
            let container = try #require(host.parent?.view)
            host.view.frame = CGRect(origin: .zero, size: size)
            container.addSubview(host.view)
            defer { host.view.removeFromSuperview() }

            let files = fixture.review.diff.files
            let openingLine = PullPosition(file: files[0].id, side: .new, line: 1)
            try await measure("open", from: start, reader: reader) {
                reader.top != nil && reader.isVisible(openingLine)
            }
            // Move from the summary through the first patch and into the next file.
            // The wide scroll view belongs to the diff. The file list is narrower.
            let scroll = try #require(diffScroll(in: host.view, widerThan: columns.navigatorWidth))
            for step in 1 ... 6 {
                let before = try #require(reader.top)
                let start = ContinuousClock.now
                scroll.setContentOffset(
                    CGPoint(x: 0, y: scroll.contentOffset.y + (step == 1 ? 600 : 180)),
                    animated: false,
                )
                try await measure("scroll \(step)", from: start, reader: reader) {
                    guard let top = reader.top else { return false }
                    // Compact rows can put the next file header at the top.
                    // Compare source order across that boundary as well.
                    let positions = [PullPosition(file: "")] +
                        reader.sections.prefix(2).flatMap(\.entries).map(\.id)
                    guard let old = positions.firstIndex(of: before),
                          let new = positions.firstIndex(of: top) else { return false }
                    return new > old
                }
            }
            for index in [farFile, 20, farFile] {
                let file = files[index]
                let start = ContinuousClock.now
                reader.go(reader.destination(file.id))
                try await measure("jump \(index)", from: start, reader: reader) {
                    reader.scroll == nil && reader.top?.file == file.id && reader.section(file.id)?
                        .patch != nil
                }
            }
            // A width change should reflow this document in place. Remounting
            // can send a distant jump back to the description at the top.
            let originalWidth = scroll.bounds.width
            for rail in [true, false] {
                columns.fileRail = rail
                try await measure(rail ? "rail" : "tree", from: .now, reader: reader) {
                    let resized = rail ? scroll.bounds.width > originalWidth : scroll.bounds
                        .width == originalWidth
                    return resized && scroll.window != nil && reader.topFile == files[farFile].id
                }
                #expect(diffScroll(in: host.view, widerThan: columns.navigatorWidth) === scroll)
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
    ) async throws {
        let frames = Frames()
        let link = CADisplayLink(target: frames, selector: #selector(Frames.advance))
        link.add(to: .main, forMode: .common)
        defer { link.invalidate() }
        // A distant header can appear briefly and drift away as neighboring
        // patches load. Cross a display refresh before declaring the jump done.
        var ready: Int?
        do {
            try await waitForAsync(timeout: .seconds(15)) {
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
                "Failed to finish \(name). Visible \(String(describing: reader.top)), requested \(String(describing: reader.scroll?.position)), loaded \(reader.sections.count { $0.patch != nil }) files. \(error)",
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
