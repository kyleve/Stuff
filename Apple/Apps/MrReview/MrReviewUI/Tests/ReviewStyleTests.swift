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
                .environment(\.reviewBar, .example(page: true))
        }.reviewRoot())
        try show(host) { _ in
            @MainActor func passage(_ source: String, in view: UIView) -> UITextView? {
                if let text = view as? UITextView, text.text == source,
                   let window = view.window, window.bounds.intersects(view.convert(
                       view.bounds,
                       to: window,
                   ))
                {
                    return text
                }
                return view.subviews.lazy.compactMap { passage(source, in: $0) }.first
            }
            try waitFor { passage(blocks[74].source, in: host.view) != nil }
            let control = try #require(hostedAccessibilityObjects(in: host.view).first {
                $0.accessibilityLabel == "Review progress" || $0.accessibilityLabel == "Review"
            })
            reader.open(page: page.id, section: "part-100")
            try waitFor {
                guard let last = passage(blocks[99].source, in: host.view) else { return false }
                let row = UIAccessibility.convertToScreenCoordinates(last.bounds, in: last)
                return row.maxY <= control.accessibilityFrame.minY
            }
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
            #expect(probe.sheet?.strip.selectionAnimation == nil)
            #expect(probe.sheet?.breakdown.stacksRows == false)
            let base = try #require(probe.sheet?.reader.type)
            host.rootView = content(size: .accessibility3, spacing: 11)
            try waitFor {
                probe.sheet?.mark.inset == 9 && probe.sheet?.reader.paragraphSpacing == 11
            }
            #expect(probe.sheet?.breakdown.stacksRows == true)
            let enlarged = try #require(probe.sheet?.reader.type)
            #expect(enlarged.pointSize > base.pointSize)
            #expect(enlarged.lineSpacing > base.lineSpacing)
        }
    }

    @Test func pullDescriptionsNestTheirTopHeadingWithoutShrinkingOrdinarySections() throws {
        let host = UIHostingController(rootView: VStack(alignment: .leading) {
            ReviewProse(source: "# Document")
            ReviewProse(source: "# Summary", disclosure: .init())
            ReviewProse(source: "## Changes", disclosure: .init())
        }.reviewRoot().dynamicTypeSize(.large))
        try show(host) { _ in
            @MainActor func height(_ label: String) -> CGFloat {
                hostedAccessibilityObjects(in: host.view).first { $0.accessibilityLabel == label }?
                    .accessibilityFrame.height ?? 0
            }
            try waitFor { height("Document") > 0 && height("Summary") > 0 && height("Changes") > 0 }
            #expect(height("Summary") < height("Document"))
            #expect(abs(height("Summary") - height("Changes")) < 1)
        }
    }

    @Test func fileHeadingsFollowReadingSizeAndLibrarySectionsFollowDynamicType() throws {
        let name = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let probe = Probe()
        func content(_ size: DynamicTypeSize) -> some View {
            VStack(alignment: .leading) {
                LibraryHeading(title: "New reviews")
                FilePathLabel(path: "Retry.swift")
            }
            .background(ProbeView(probe: probe))
            .modifier(ReadingPreferences())
            .defaultAppStorage(store)
            .dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(.large))
        try show(host) { _ in
            @MainActor func height(_ label: String) -> CGFloat {
                hostedAccessibilityObjects(in: host.view).first { $0.accessibilityLabel == label }?
                    .accessibilityFrame.height ?? 0
            }
            try waitFor {
                probe.size != nil && height("New reviews") > 0 && height("Retry.swift") > 0
            }
            let section = height("New reviews")
            let file = height("Retry.swift")
            let size = try #require(probe.size)
            size.wrappedValue = .largest
            try waitFor { height("Retry.swift") > file }
            #expect(height("New reviews") == section)
            let enlargedFile = height("Retry.swift")
            host.rootView = content(.accessibility1)
            try waitFor { height("New reviews") > section && height("Retry.swift") > enlargedFile }
        }
    }

    @Test func readerPreferenceReflowsSelectableProseAndSurvivesReopening() throws {
        let name = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let probe = Probe()
        func content(_ window: Int) -> some View {
            SelectableProse(source: "Keep **this** and `retry()`.")
                .background(ProbeView(probe: probe))
                .modifier(ReadingPreferences())
                .defaultAppStorage(store)
                .dynamicTypeSize(.large)
                .id(window)
        }
        @MainActor func passage(in view: UIView) -> UITextView? {
            if let text = view as? UITextView {
                return text
            }
            for child in view.subviews {
                if let result = passage(in: child) {
                    return result
                }
            }
            return nil
        }
        @MainActor func face(_ text: UITextView, _ word: String) -> UIFont? {
            let offset = (text.text as NSString).range(of: word).location
            guard offset != NSNotFound else { return nil }
            return text.attributedText.attribute(.font, at: offset, effectiveRange: nil) as? UIFont
        }
        let host = UIHostingController(rootView: content(1))
        try show(host) { _ in
            try waitFor { probe.size != nil && passage(in: host.view) != nil }
            let text = try #require(passage(in: host.view))
            let base = try #require(face(text, "Keep"))
            let serif = try #require(UIFont.systemFont(ofSize: base.pointSize).fontDescriptor
                .withDesign(.serif))
            #expect(base.familyName == UIFont(descriptor: serif, size: base.pointSize).familyName)
            #expect(face(text, "this")?.fontDescriptor.symbolicTraits.contains(.traitBold) == true)
            #expect(face(text, "retry")?.fontDescriptor.symbolicTraits
                .contains(.traitMonoSpace) == true)
            let selected = (text.text as NSString).range(of: "this")
            text.selectedRange = selected
            let size = try #require(probe.size)
            size.wrappedValue = .larger
            try waitFor { (face(text, "Keep")?.pointSize ?? 0) > base.pointSize }
            #expect(text.selectedRange == selected)
            let larger = try #require(face(text, "Keep"))
            host.rootView = content(2)
            try waitFor {
                guard let reopened = passage(in: host.view), reopened !== text else { return false }
                return face(reopened, "Keep")?.pointSize == larger.pointSize
            }
        }
    }

    @Test func readingSizeAndDynamicTypeReflowMountedDiffCode() throws {
        let name = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        let example = PullRuleExample()
        let source = #""dependencies": ["MrReviewAPI", "MrReviewCore", "BroadwayCore", "BroadwayUI"]"#
        let patch = PullPatch(file: example.file, lines: [
            .init(kind: .addition, old: nil, new: 9, text: source),
        ], issue: nil)
        let reader = PullReader(example.review)
        reader.display(patch)
        let probe = Probe()
        func content(_ size: DynamicTypeSize) -> some View {
            PullDocumentRows(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
                .frame(width: 320)
                .background(ProbeView(probe: probe))
                .modifier(ReadingPreferences())
                .defaultAppStorage(store)
                .dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(.large))
        try show(host) { _ in
            reader.go(reader.destination(example.file.id, side: .new, lines: 9 ... 9))
            let position = PullPosition(file: example.file.id, side: .new, line: 9)
            @MainActor func codeHeight() -> CGFloat {
                let cell = hostedAccessibilityObjects(in: host.view)
                    .compactMap { $0 as? PullCollection.Cell }
                    .first { $0.version?.row == position }
                guard let cell else { return 0 }
                return hostedAccessibilityObjects(in: cell)
                    .first { $0.accessibilityLabel == source }?.accessibilityFrame.height ?? 0
            }
            try waitFor { probe.size != nil && codeHeight() > 0 }
            let standard = codeHeight()
            let size = try #require(probe.size)
            size.wrappedValue = .smaller
            try waitFor {
                let smaller = codeHeight()
                return smaller > 0 && smaller < standard
            }
            size.wrappedValue = .largest
            try waitFor { codeHeight() > standard }
            let largest = codeHeight()
            host.rootView = content(.xxxLarge)
            try waitFor { codeHeight() > largest }
            #expect(reader.codeAnchor(example.file, side: .new, lines: 9 ... 9)?.quote == source)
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
            style: .default,
        )
        let selected = (view.text as NSString).range(of: "repeated words and a link")
        #expect(selected.location != NSNotFound)
        view.selectedRange = selected
        let narrow = view.sizeThatFits(CGSize(width: 100, height: 800))
        var style = MrReviewStylesheet.default
        style.reader.type = .init(size: .larger)
        coordinator.apply(
            source,
            to: view,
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
        #expect(paragraph.lineSpacing == style.reader.lineSpacing)
    }
}

private final class Probe {
    var sheet: MrReviewStylesheet?
    var size: Binding<ReadingSize>?
}

private struct ProbeView: View {
    let probe: Probe
    @Environment(\.reviewStyle) private var style
    @Environment(\.readingSize) private var size
    var body: some View {
        Color.clear.onChange(of: style, initial: true) { _, value in
            probe.sheet = value
            probe.size = size
        }
    }
}
