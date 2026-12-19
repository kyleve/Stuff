import AccessibilitySnapshotParser
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullLineNumberTests {
    enum SourceLine: CaseIterable {
        case markdownContext
        case codeContext
        case addition
        case deletion
    }

    @Test(.serialized, arguments: SourceLine.allCases)
    func sharedGutterOpensAPrivateDraftOnTheChosenSide(target: SourceLine) async throws {
        let review = target == .markdownContext ? MarkdownPatchExample.review : PullRuleExample()
            .review
        let file = try #require(review.diff.files.first)
        let reader = PullReader(review, discussion: CodeExample().service)
        let code = try #require(reader.code)
        let context = "Keep the **original** quote."
        let patch = PullPatch(file: file, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@ -8,2 +8,3 @@"),
            .init(kind: .deletion, old: 8, new: nil, text: "Original text"),
            .init(kind: .addition, old: nil, new: 8, text: "Replacement text"),
            .init(kind: .addition, old: nil, new: 9, text: "Inserted text"),
            .init(kind: .context, old: 9, new: 10, text: context),
        ], issue: nil)
        reader.display(patch)
        let host = UIHostingController(rootView: NavigationStack {
            PullDocument(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
        }.reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            window.layer.speed = 1
            let side: PullSide
            let line: Int
            let source: String
            switch target {
                case .markdownContext, .codeContext:
                    reader.go(reader.destination(file.id, side: .new, lines: 10 ... 10))
                    try await activateHostedButton("shared line number", in: window) {
                        $0 == "After line 10"
                    }
                    try await activateHostedButton("original side", in: window) {
                        $0 == "Before line 9"
                    }
                    side = .old
                    line = 9
                    source = context
                case .addition, .deletion:
                    side = target == .addition ? .new : .old
                    line = 8
                    source = target == .addition ? "Replacement text" : "Original text"
                    reader.go(reader.destination(file.id, side: side, lines: line ... line))
                    try await waitForHostedState("VoiceOver identifies the change", in: window) {
                        hostedAccessibilityObjects(in: window).contains {
                            $0.accessibilityLabel == source &&
                                $0.accessibilityValue == (target == .addition ? "Added" : "Removed")
                        }
                    }
                    try await activateHostedButton("changed line number", in: window) {
                        $0 == (target == .addition ? "After line 8" : "Before line 8")
                    }
            }
            let version = side == .old ? "Before" : "After"
            try await waitForHostedState("The selected source is actionable", in: window) {
                window.windowScene?.windows.flatMap { hostedAccessibilityObjects(in: $0) }
                    .contains {
                        $0.accessibilityLabel == "Comment on GitHub · Private draft" &&
                            $0.accessibilityValue == "\(version) line \(line)"
                    } == true
            }
            try await activateHostedButton("private draft", in: window) {
                $0 == "Comment on GitHub · Private draft"
            }
            try await waitForHostedState("The draft uses the chosen source", in: window) {
                code.presented
            }
            let anchor = try #require(code.editors.values.first?.anchor)
            #expect(anchor.side == side)
            #expect(anchor.lines == line ... line)
            #expect(anchor.commit == (side == .old ? review.diff.mergeBase : review.diff.head))
            #expect(anchor.quote == source)
        }
    }

    @Test func aWrappedParagraphCanStartADraftOnItsSecondSourceLine() async throws {
        let patch = MarkdownPatchExample.patch
        let reader = PullReader(MarkdownPatchExample.review, discussion: CodeExample().service)
        let code = try #require(reader.code)
        reader.display(patch)
        let host = UIHostingController(rootView: NavigationStack {
            PullDocument(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
        }.reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            window.layer.speed = 1
            try await activateHostedButton("paragraph range", in: window) {
                $0 == "After lines 3 through 4"
            }
            try await activateHostedButton("second source line", in: window) {
                $0.contains(patch.lines[5].text)
            }
            try await waitForHostedState("Draft targets the second line", in: window) {
                window.windowScene?.windows.flatMap { hostedAccessibilityObjects(in: $0) }
                    .contains { $0.accessibilityValue == "After line 4" } == true
            }
            try await activateHostedButton("private draft", in: window) {
                $0 == "Comment on GitHub · Private draft"
            }
            try await waitForHostedState("The draft opens", in: window) { code.presented }
            let anchor = try #require(code.editors.values.first?.anchor)
            #expect(anchor.lines == 4 ... 4)
            #expect(anchor.quote == patch.lines[5].text)
        }
    }

    @Test func longLineNumbersAlignTheFileAsDynamicTypeGrows() throws {
        let example = PullRuleExample()
        let reader = PullReader(example.review)
        let patch = PullPatch(file: example.file, lines: [
            .init(kind: .addition, old: nil, new: 1, text: "Short coordinate"),
            .init(kind: .deletion, old: 1_234_567, new: nil, text: "Long coordinate"),
        ], issue: nil)
        reader.display(patch)
        let rows = PullRow.aligned(patch, split: false)
        func content(_ size: DynamicTypeSize) -> some View {
            VStack {
                ForEach(rows) { row in PullCodeRow(reader: reader, row: row) }
            }
            .reviewRoot()
            .dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(.large))
        try show(host) { _ in
            @MainActor func gutterWidths() -> [CGFloat] {
                hostedAccessibilityObjects(in: host.view).filter {
                    $0.accessibilityTraits.contains(.button) && $0.accessibilityHint == "Show line actions"
                }.map(\.accessibilityFrame.width)
            }
            try waitFor { gutterWidths().count == 2 }
            let original = try #require(gutterWidths().first)
            #expect(gutterWidths().allSatisfy { abs($0 - original) < 1 })
            host.rootView = content(.accessibility3)
            try waitFor { gutterWidths().count == 2 && gutterWidths().allSatisfy { $0 > original } }
            let enlarged = try #require(gutterWidths().first)
            #expect(gutterWidths().allSatisfy { abs($0 - enlarged) < 1 })
        }
    }

    @Test(.serialized, arguments: [false, true])
    func summaryCellRoutesToTheSelectedReview(openPlan: Bool) async throws {
        let base = MarkdownPatchExample.review
        let parent = PullSummary(
            id: .init(repository: base.metadata.summary.id.repository, number: 23),
            title: "Download storage",
            baseRef: "main",
            headRef: "storage",
            base: "old",
            head: "base",
            draft: false,
            state: "Open",
        )
        let plan = ReviewDestination(reviewID: "offline", pageID: "design", section: "retry")
        let review = PullReview(
            repository: base.repository,
            metadata: .init(
                summary: base.metadata.summary,
                body: nil,
                stack: [parent],
                issue: nil,
            ),
            diff: base.diff,
            focus: [],
            plans: [
                .init(
                    series: "Offline reading",
                    phase: "Retry a download",
                    destination: plan,
                    issue: nil,
                ),
            ],
        )
        let reader = PullReader(review)
        let shelf = ReviewShelf()
        let navigation = ReviewNavigation()
        navigation.selection = .pull(base.metadata.summary.id)
        navigation.inboxRegistration = base.repository.registration
        navigation.visit(.review)
        shelf.show(navigation, exact: false)
        let host = UIHostingController(rootView: NavigationStack {
            PullDocument(
                reader: reader,
                patch: { _, _ in MarkdownPatchExample.patch },
                image: { _, _ in Data() },
            )
        }
        .environment(\.libraryNavigation, navigation)
        .environment(\.reviewShelf, shelf)
        .reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            window.layer.speed = 1
            let disclosure = openPlan ? "Plans (1)" : "Stack (1)"
            let title = openPlan ? "Offline reading · Retry a download" : "#23 · Download storage"
            // Opening the first patch can resize every visible row. The
            // summary must stay onscreen and expose its controls afterwards.
            try await waitForHostedState("Open with the PR summary visible", in: window) {
                reader.section(MarkdownPatchExample.file.id)?.patch != nil &&
                    reader.isVisible(.init(file: ""))
            }
            try await activateHostedButton("summary disclosure", in: window) {
                $0.contains(disclosure)
            }
            try await activateHostedButton("summary destination", in: window) { $0 == title }
            if openPlan {
                #expect(shelf.active === navigation)
                guard case let .plan(target, _) = navigation.path.last else {
                    Issue.record("Expected the linked plan on the source PR")
                    return
                }
                #expect(target == plan)
            } else {
                #expect(navigation.path.isEmpty)
                #expect(shelf.active !== navigation)
                #expect(shelf.active.selection == .pull(parent.id))
            }
        }
    }
}
