import BroadwayCore
import BroadwayUI
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct ReviewStyleTests {
    @Test func coldSectionLinkScrollsTheActualReaderAfterLayout() throws {
        let blocks = (1 ... 100).map { index in
            ReviewBlock(
                id: "p\(index)",
                kind: .paragraph,
                source: "Passage \(index) about a long review with many sections.",
                line: index,
                endLine: index,
                anchor: "part-\(index)",
            )
        }
        let page = ReviewDocument(id: "page", path: "README.md", title: "Review", blocks: blocks)
        let reader = ReaderState(
            content: .init(digest: "a", pages: [page], focus: [], assets: []),
            page: page,
        )
        reader.open(page: page.id, section: "part-75")
        let host = UIHostingController(rootView: NavigationStack {
            ReaderView(reader: reader) { _ in Data() }
        }.reviewRoot())
        try show(host) { _ in
            @MainActor func visible(_ view: UIView) -> Bool {
                if let text = view as? UITextView, text.text == blocks[74].source,
                   let window = view.window, window.bounds.intersects(view.convert(
                       view.bounds,
                       to: window,
                   ))
                {
                    return true
                }
                return view.subviews.contains(where: { visible($0) })
            }
            try waitFor { visible(host.view) }
        }
    }

    @Test func rootResolvesThemeAndTraitsAcrossModuleBoundary() throws {
        let probe = Probe()
        func content(size: DynamicTypeSize, spacing: CGFloat) -> some View {
            var themes = BThemes()
            themes[ReadingTheme.self] = ReadingTheme(paragraphSpacing: spacing, markInset: 17)
            return ProbeView(probe: probe)
                .bTraitOverrides { _, overrides in
                    overrides.accessibility = BAccessibility(isReduceMotionEnabled: true)
                }
                .reviewRoot(themes: themes)
                .dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(size: .large, spacing: 7))
        try show(host) { _ in
            try waitFor { probe.sheet?.mark.inset == 17 }
            #expect(probe.sheet?.reader.animateNavigation == false)
            host.rootView = content(size: .accessibility3, spacing: 11)
            try waitFor {
                probe.sheet?.mark.inset == 9 && probe.sheet?.reader.paragraphSpacing == 11
            }
        }
    }

    @Test func styledSelectionSurvivesWrappingAndMapsBackThroughMarkdown() throws {
        let source = "A long introduction 🪴 with **two repeated words** and [a link](other.md)."
        let mapping = ProseMapping(source)
        let view = UITextView(frame: CGRect(x: 0, y: 0, width: 100, height: 800))
        let coordinator = SelectableProse.Coordinator()
        coordinator.apply(
            source,
            to: view,
            font: .preferredFont(forTextStyle: .body),
            style: .default,
        )
        let selected = (view.text as NSString).range(of: "repeated words and a link")
        #expect(selected.location != NSNotFound)
        view.selectedRange = selected
        let narrow = view.sizeThatFits(CGSize(width: 100, height: 800))
        var style = MrReviewStylesheet.default
        style.reader.paragraphSpacing = 12
        coordinator.apply(
            source,
            to: view,
            font: .preferredFont(forTextStyle: .title2),
            style: style,
        )
        #expect(view.selectedRange == selected)
        let wide = view.sizeThatFits(CGSize(width: 700, height: 800))
        #expect(narrow.height > wide.height)
        let ranges = try #require(mapping.sourceRanges(for: view.selectedRange))
        #expect(ranges.map { (source as NSString).substring(with: $0) } == [
            "repeated words",
            " and ",
            "a link",
        ])
        let paragraph = try #require(view.attributedText.attribute(
            .paragraphStyle,
            at: 0,
            effectiveRange: nil,
        ) as? NSParagraphStyle)
        #expect(paragraph.lineSpacing == 12)
    }
}

private final class Probe { var sheet: MrReviewStylesheet? }

private struct ProbeView: View {
    let probe: Probe
    @Environment(\.reviewStyle) private var style
    var body: some View {
        Color.clear.onChange(of: style, initial: true) { _, value in
            probe.sheet = value
        }
    }
}
