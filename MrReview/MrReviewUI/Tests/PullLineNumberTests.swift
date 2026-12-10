import AccessibilitySnapshotParser
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullLineNumberTests {
    @Test func sharedGutterOpensAPrivateDraftOnTheChosenSide() async throws {
        let reader = PullReader(MarkdownPatchExample.review, discussion: CodeExample().service)
        let code = try #require(reader.code)
        let source = "Keep the **original** quote."
        let patch = PullPatch(file: MarkdownPatchExample.file, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@ -9 +9,2 @@"),
            .init(kind: .addition, old: nil, new: 9, text: "New paragraph."),
            .init(kind: .context, old: 9, new: 10, text: source),
        ], issue: nil)
        reader.display(patch)
        let host = UIHostingController(rootView: NavigationStack {
            PullDocument(reader: reader, patch: { _, _ in patch }, image: { _, _ in Data() })
        }.reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            window.layer.speed = 1
            reader.go(reader.destination(patch.file.id, side: .new, lines: 10 ... 10))
            try await activateHostedButton("line number", in: window) { $0 == "After line 10" }
            try await activateHostedButton("original side", in: window) { $0 == "Before line 9" }
            try await waitForHostedState("The selected source is the original file", in: window) {
                window.windowScene?.windows.flatMap { hostedAccessibilityObjects(in: $0) }
                    .contains {
                        $0.accessibilityLabel == "Comment on GitHub · Private draft" && $0
                            .accessibilityValue == "Before line 9"
                    } == true
            }
            try await activateHostedButton("private draft", in: window) {
                $0 == "Comment on GitHub · Private draft"
            }
            try await waitForHostedState("The draft uses the original source", in: window) {
                code.presented
            }
            let anchor = try #require(code.editors.values.first?.anchor)
            #expect(anchor.side == .old)
            #expect(anchor.lines == 9 ... 9)
            #expect(anchor.commit == reader.review.diff.mergeBase)
            #expect(anchor.quote == source)
        }
    }

    @Test(.serialized, arguments: [false, true])
    func summaryCellRoutesToTheSelectedReview(openPlan: Bool) async throws {
        let base = MarkdownPatchExample.review
        let parent = PullSummary(
            id: .init(repository: "sample/Books", number: 23),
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
        let navigation = ReviewNavigation()
        let host = UIHostingController(rootView: NavigationStack {
            PullDocument(
                reader: reader,
                patch: { _, _ in MarkdownPatchExample.patch },
                image: { _, _ in Data() },
            )
        }.environment(\.libraryNavigation, navigation).reviewRoot())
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
            #expect(navigation.path == [openPlan ? .plan(plan) : .pull(parent.id)])
        }
    }
}
