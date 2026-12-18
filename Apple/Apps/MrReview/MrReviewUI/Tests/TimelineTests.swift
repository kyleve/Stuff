import Foundation
import MrReviewAPI
import MrReviewCore
@testable import MrReviewUI
import Testing

@MainActor
struct TimelineTests {
    private func revision(
        _ id: String,
        parents: [String] = [],
        base: String? = nil,
    ) -> ReviewRevision {
        .init(
            id: id,
            title: id,
            author: "Reviewer",
            explanation: "Why \(id)",
            digest: id,
            created: .distantPast,
            parents: parents,
            base: base,
            order: [],
        )
    }

    private func content(_ id: String, page: String = "plan") -> ReviewContent {
        .init(digest: id, pages: [.init(id: page, path: "\(page).md", title: page, blocks: [
            .init(
                id: "heading",
                kind: .heading,
                source: "## Decision",
                line: 1,
                endLine: 1,
                level: 2,
                anchor: "decision",
            ),
        ])], focus: [], assets: [])
    }

    @Test func reconciliationUsesItsChosenParentAndDraftRequiresASingleTip() throws {
        var list = ReviewTimeline(revisions: [
            revision("root"),
            revision("left", parents: ["root"]),
            revision("right", parents: ["root"]),
        ])
        #expect(list.preferredBase(for: nil) == nil)
        #expect(list.forked)
        #expect(list.neighbor(of: "root", direction: 1) == nil)
        #expect(list.neighbor(of: "left", direction: 1) == nil)
        #expect(list.neighbor(of: "right", direction: -1) == 0)
        #expect(list.neighbor(of: nil, direction: -1) == nil)
        #expect(try list.comparison("right", before: "left")?.id == "right")
        #expect(try list.comparison("left", before: "right")?.id == "left")
        list.revisions.append(revision("merge", parents: ["left", "right"], base: "left"))
        #expect(list.preferredBase(for: "merge") == "left")
        #expect(list.preferredBase(for: nil) == "merge")
        #expect(!list.forked)
        #expect(list.neighbor(of: "left", direction: 1) == 2)
        #expect(list.siblings(of: list.revisions[2]).map(\.id) == ["left"])
        #expect(list.stepTitle(from: list.revisions[1], to: 2, fallback: "Next")
            .contains("Sibling"))
        #expect(try list.comparison("right", before: "left")?.id == "right")
        #expect(list.index(nil) == 4)
        #expect(try list.comparison("root", before: "merge")?.id == "root")
        #expect(throws: ReviewClientError.unavailable) {
            try list.comparison("merge", before: "root")
        }
    }

    @Test func damagedHistoryRetainsExplicitIntactLinksWithoutInferringANextVersion() async throws {
        let model = ReviewDetailModel()
        await model.refreshHistory(incomplete: true) {
            [revision("one"), revision("two", parents: ["one"])]
        }
        #expect(model.timeline.neighbor(of: "two", direction: 1) == nil)
        #expect(model.timeline.preferredBase(for: nil) == nil)
        let link = ReviewDestination(
            reviewID: "review",
            pageID: "plan",
            revision: "two",
            from: "one",
        )
        await model.load(.init(revision: "two", base: "one", link: link)) { revision, _ in
            try content(#require(revision?.digest))
        }
        let display = try #require(model.displayed)
        #expect(display.showingChanges)
        #expect(ReviewDestination(url: display.link("review")) == link)
    }

    @Test func reconnectRetriesOnlyMissingHistoryAndLeavesFailedNavigationAlone() async throws {
        let model = ReviewDetailModel()
        let initial = ReviewDetailModel.Selection(revision: nil, base: nil)
        model.requested = initial
        await model.load(initial) { _, _ in content("draft") }
        let display = try #require(model.displayed)
        let first = model.retryID
        await model.refreshHistory(incomplete: false) { throw URLError(.notConnectedToInternet) }
        #expect(model.historyOffline)
        model.retryOfflineHistory()
        #expect(model.retryID != first)
        #expect(model.displayed === display)

        let retry = model.retryID
        await model.refreshHistory(incomplete: false) { throw ReviewClientError.invalidResponse }
        #expect(!model.historyOffline)
        #expect(model.historyProblem != nil)
        model.retryOfflineHistory()
        #expect(model.retryID == retry)

        await model.refreshHistory(incomplete: false) { throw URLError(.timedOut) }
        model.choose("one")
        let pending = try #require(model.pending)
        await model.load(pending) { _, _ in
            Issue.record("Missing history cannot authorize a version")
            return content("one")
        }
        model.retryOfflineHistory()
        #expect(model.retryID == retry)
        #expect(model.problem != nil)
        #expect(model.displayed === display)
        #expect(model.pending?.nonce == pending.nonce)
        await model.refreshHistory(incomplete: false) { [revision("one")] }
        #expect(model.historyProblem == nil)
        await model.load(pending) { _, _ in content("one") }
        #expect(model.displayed?.revision?.id == "one")
    }

    @Test func linkedComparisonKeepsRemovedPageAndPinnedInputsAcrossHistoryCatchUp() async throws {
        let model = ReviewDetailModel()
        model.timeline = ReviewTimeline(revisions: [
            revision("one"),
            revision("two", parents: ["one"]),
        ])
        let link = ReviewDestination(
            reviewID: "review",
            pageID: "removed",
            section: "decision",
            revision: "two",
            from: "one",
        )
        await model.load(.init(revision: "two", base: "one", link: link)) { version, _ in
            version?.id == "one" ? content("one", page: "removed") : content("two")
        }
        let display = try #require(model.displayed)
        #expect(display.showingChanges)
        #expect(ReviewDestination(url: display.link("review")) == link)
        let state = display.comparison
        model.toggleChanges()
        #expect(!display.showingChanges)
        model.timeline.revisions.append(revision("three", parents: ["two"]))
        model.toggleChanges()
        #expect(display.comparison === state)
        #expect(display.before?.digest == "one")
        #expect(display.reader.content.digest == "two")
        #expect(display.showingChanges)
    }

    @Test func missingBaseAndChangedDraftRequireAnExplicitChoice() async throws {
        let model = ReviewDetailModel()
        await model.load(.init(revision: nil, base: "missing")) { _, _ in
            Issue.record("An unknown base must fail before reading either side")
            return content("draft")
        }
        #expect(model.problem != nil)
        #expect(model.displayed == nil)
        let link = ReviewDestination(
            reviewID: "review",
            pageID: "plan",
            section: "decision",
            digest: "older",
        )
        await model.load(.init(revision: nil, base: nil, link: link)) { _, _ in content("draft") }
        #expect(model.displayed == nil)
        #expect(model.problem != nil)
        await model.load(.init(revision: nil, base: nil, link: link)) { _, _ in content("older") }
        let current = try #require(model.displayed)
        #expect(ReviewDestination(url: current.link("review"))?.digest == "older")
    }

    @Test func choosingTheOpenVersionRetiresAFailedLinkBeforeTheNextCatchUp() async {
        let model = ReviewDetailModel()
        let draft = ReviewDetailModel.Selection(revision: nil, base: nil)
        model.requested = draft
        await model.load(draft) { _, _ in content("draft") }
        #expect(model.pending == nil)
        let missing = ReviewDetailModel.Selection(revision: "missing", base: nil)
        model.requested = missing
        await model.load(missing) { _, _ in throw ReviewClientError.unavailable }
        #expect(model.pending?.nonce == missing.nonce)
        model.choose(nil)
        model.retry()
        #expect(model.pending == nil)
        #expect(model.problem == nil)
        #expect(model.displayed?.reader.content.digest == "draft")
    }

    @Test func includedSupplementDisplaysItsCapturedText() throws {
        let page = try #require(content("one").pages.first)
        let asset = ReviewAsset(
            id: "data",
            path: "chart data.csv",
            digest: "csv",
            mediaType: "text/csv",
            byteCount: 4,
            source: "1,2\n",
        )
        let reader = ReaderState(
            content: .init(digest: "one", pages: [page], focus: [], assets: [asset]),
            page: page,
        )
        try reader.follow(#require(URL(string: "chart%20data.csv")))
        #expect(reader.supplement == asset)
        #expect(reader.message == nil)
    }

    @Test func lateComparisonCannotReplaceANewerPage() async {
        let model = ReviewDetailModel()
        model.timeline = ReviewTimeline(revisions: [revision("one")])
        await model.load(.init(revision: nil, base: "one")) { version, _ in
            if version != nil {
                await model.load(.init(revision: nil, base: nil)) { _, _ in content("newer") }
                return content("one")
            }
            return content("original")
        }
        #expect(model.displayed?.reader.content.digest == "newer")
        #expect(model.displayed?.showingChanges == false)
    }
}
