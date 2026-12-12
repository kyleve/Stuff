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
