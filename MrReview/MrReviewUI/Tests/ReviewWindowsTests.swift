import Foundation
import MrReviewAPI
import MrReviewCore
@testable import MrReviewUI
import Testing

@MainActor
struct ReviewWindowsTests {
    private let id = PullID(repository: "owner/project", number: 42)
    private let source = UUID()
    private let epoch = UUID()

    private func pull(
        _ comparison: String,
        file: String? = nil,
        side: PullSide? = nil,
        lines: ClosedRange<Int>? = nil,
        thread: String? = nil,
        registration: UUID? = nil,
    ) -> ReviewLink {
        .pull(id, .init(
            id: id,
            registration: registration ?? source,
            comparison: comparison,
            fileID: file,
            side: side,
            lines: lines,
            threadID: thread,
        ))
    }

    private func showing(_ link: ReviewLink) -> ReviewNavigation {
        let navigation = ReviewNavigation()
        navigation.open(link)
        navigation.location.reader = .init(token: UUID(), generation: epoch) { link }
        return navigation
    }

    @Test func phoneBackKeepsTheOriginalComparison() throws {
        let shelf = ReviewShelf()
        let phone = shelf.active
        let target = pull("one", file: "a")
        phone.open(target)
        let original = phone.opening
        let plan = ReviewDestination(reviewID: "p", pageID: "q", revision: "r")
        shelf.follow(plan.url)
        let linked = shelf.active
        #expect(linked.request?.target == plan)
        try shelf.follow(#require(URL(string: "mrreview://pr/owner/project/42?delete=1")))
        #expect(linked.message != nil)
        #expect(shelf.active === linked)
        shelf.back(from: linked, pageID: linked.topID)
        #expect(shelf.active === phone && shelf.open == [phone])
        #expect(phone.opening == original)
        #expect(phone.pinned?.comparison == "one")
        #expect(phone.pinned?.fileID == "a")
    }

    @Test func matchingUsesTheOpenReplyAndRetiresItWhenTheDiscussionCloses() throws {
        let fixture = DiscussionFixture()
        let discussion = fixture.reader()
        let display = try #require(discussion.display)
        let request = ReviewLink.plan(.init(
            reviewID: discussion.reviewID,
            pageID: display.pageID,
            digest: display.reader.content.digest,
            thread: "thread",
        ))
        #expect(request.matches(display.windowLink(discussion)))
        try discussion.reply(to: #require(fixture.value.threads.first))
        #expect(request.matches(display.windowLink(discussion)))
        discussion.presented = false
        #expect(!request.matches(display.windowLink(discussion)))
    }

    @Test func changingPositionWhilePlanDiscussionLoadsCancelsTheReveal() async throws {
        let fixture = DiscussionFixture()
        let discussion = fixture.reader()
        let display = try #require(discussion.display)
        discussion.presented = false
        discussion.pendingLink = .thread("thread")
        fixture.load = {
            display.reader.show(Passage(page: display.pageID, block: "title"))
            return fixture.value
        }
        await discussion.reload()
        #expect(!discussion.presented)
        #expect(discussion.pendingLink == nil)
        #expect(display.reader.top == "title")
    }

    @Test func coldURLConsumesOneSceneButAnOrdinaryHomeWindowStaysHome() async {
        for cold in [false, true] {
            let windows = ReviewWindows()
            let navigation = ReviewNavigation()
            let link = pull("one")
            let action = await windows.route(
                link,
                sender: navigation,
                freshScene: cold,
                generation: { nil },
                verify: { $0 },
                authorized: { _ in false },
            )
            if cold {
                #expect(action == .none)
                #expect(navigation.pinned?.comparison == "one")
            } else {
                guard case let .activate(id) = action else {
                    Issue.record("Expected an independent destination")
                    return
                }
                #expect(navigation.selection == nil)
                let destination = ReviewNavigation()
                windows.attach(id, navigation: destination, generation: nil)
                #expect(destination.pinned?.comparison == "one")
            }
        }
    }

    @Test func generalLinkChecksCurrentComparisonAndChoosesLastUsedWithoutRenavigating() async {
        let windows = ReviewWindows()
        let first = showing(pull("head", file: "a"))
        let second = showing(pull("head", file: "b"))
        let a = UUID(), b = UUID(), original = first.opening
        windows.attach(a, navigation: first, generation: epoch)
        windows.attach(b, navigation: second, generation: epoch)
        windows.becameKey(a)
        first.visit(.library)
        let action = await windows.route(
            .pull(id, nil),
            sender: second,
            freshScene: false,
            generation: { epoch },
            verify: { _ in pull("head") },
            authorized: { _ in true },
        )
        #expect(action == .activate(a))
        #expect(first.focus == .review)
        #expect(first.opening == original)
        #expect(first.pinned?.fileID == "a")
        #expect(second.pinned?.fileID == "b")
    }

    @Test func exactThreadLinkRevealsTheParkedCardInTheMatchingWindow() async throws {
        let windows = ReviewWindows()
        let example = CodeExample()
        let reader = PullReader(example.review, discussion: example.service)
        let code = try #require(reader.code)
        code.state = example.state([])
        code.open(.thread(example.thread.id))
        let link = ReviewLink.pull(example.scope.id, code.link(example.thread))
        let window = showing(link)
        window.columns.appeared(UUID(), panel: .code(reader, code))
        let key = UUID()
        windows.attach(key, navigation: window, generation: epoch)
        window.visit(.discussion)
        let action = await windows.route(
            link,
            sender: window,
            freshScene: false,
            generation: { epoch },
            verify: { $0 },
            authorized: { _ in true },
        )
        #expect(action == .activate(key))
        #expect(window.focus == .thread)
    }

    @Test func unknownCurrentOrReplacedSourceCannotTakeOverAnOldWindow() async {
        for mode in ["offline", "new", "unauthorized", "replaced"] {
            let windows = ReviewWindows()
            let navigation = showing(pull("old"))
            let original = UUID()
            windows.attach(original, navigation: navigation, generation: epoch)
            let result = await windows.route(
                .pull(id, nil),
                sender: navigation,
                freshScene: false,
                generation: { epoch },
                verify: { _ in
                    if mode == "offline" {
                        throw URLError(.notConnectedToInternet)
                    }
                    return pull(
                        mode == "new" ? "new" : "old",
                        registration: mode == "replaced" ? UUID() : source,
                    )
                },
                authorized: { _ in mode != "unauthorized" },
            )
            guard case let .activate(destination) = result else {
                Issue.record("Expected a separate window for \(mode)")
                return
            }
            #expect(destination != original)
            #expect(navigation.pinned?.comparison == "old")
        }
    }

    @Test func repeatedOpenCoalescesDuringVerificationAndWindowCreation() async {
        let windows = ReviewWindows()
        let navigation = showing(pull("one", file: "a"))
        let old = UUID()
        windows.attach(old, navigation: navigation, generation: epoch)
        let target = pull("one", file: "a")
        let result = await windows.route(
            target,
            sender: navigation,
            freshScene: false,
            generation: { epoch },
            verify: { requested in
                let repeated = await windows.route(
                    target,
                    sender: navigation,
                    freshScene: false,
                    generation: { epoch },
                    verify: { $0 },
                    authorized: { _ in true },
                )
                #expect(repeated == .none)
                // The reader moved while the mini was replying.
                navigation.location.reader = .init(token: UUID(), generation: epoch) { pull(
                    "one",
                    file: "b",
                ) }
                return requested
            },
            authorized: { _ in true },
        )
        guard case let .activate(destination) = result else {
            Issue.record("Expected a separate window")
            return
        }
        #expect(destination != old)
        for attached in [false, true] {
            let newWindow = ReviewNavigation()
            if attached {
                windows.attach(destination, navigation: newWindow, generation: epoch)
            }
            let duplicate = await windows.route(
                target,
                sender: navigation,
                freshScene: false,
                generation: { epoch },
                verify: { $0 },
                authorized: { _ in true },
            )
            #expect(duplicate == result)
            if attached {
                #expect(newWindow.pinned?.fileID == "a")
            }
        }
    }

    @Test func startupTicketContainsOnlyTheUnverifiedURL() async {
        let windows = ReviewWindows()
        let link = pull("one")
        let result = await windows.route(
            link,
            sender: ReviewNavigation(),
            freshScene: false,
            generation: { nil },
            verify: { _ in throw ReviewClientError.unavailable },
            authorized: { _ in false },
        )
        guard case let .activate(id) = result else {
            Issue.record("Expected an independent window")
            return
        }
        let restored = ReviewNavigation()
        windows.attach(id, navigation: restored, generation: epoch)
        #expect(restored.location.pending == link)
        #expect(restored.pinned?.comparison == "one")
        #expect(restored.message == nil)
    }

    @Test func anOlderConnectionDoesNotSwallowANewOpen() async {
        let windows = ReviewWindows()
        let link = pull("one")
        let sender = showing(link)
        windows.attach(UUID(), navigation: sender, generation: epoch)
        var generation = epoch
        let result = await windows.route(
            link,
            sender: sender,
            freshScene: false,
            generation: { generation },
            verify: { target in
                generation = UUID()
                let retry = await windows.route(
                    target,
                    sender: sender,
                    freshScene: false,
                    generation: { generation },
                    verify: { $0 },
                    authorized: { _ in true },
                )
                #expect(retry != .none)
                return target
            },
            authorized: { _ in true },
        )
        #expect(result == .none)
    }

    @Test func changedPairingInvalidatesAResolutionInFlight() async {
        let windows = ReviewWindows()
        let navigation = showing(pull("old"))
        windows.attach(UUID(), navigation: navigation, generation: epoch)
        var generation = epoch
        let result = await windows.route(
            .pull(id, nil),
            sender: navigation,
            freshScene: false,
            generation: { generation },
            verify: { _ in generation = UUID(); return pull("old") },
            authorized: { _ in true },
        )
        #expect(result == .none)
    }

    @Test func exactTargetsIncludeSideRangeVisibleThreadAndPlanBase() {
        let linked = pull("one", file: "a", side: .old, lines: 3 ... 5, thread: "t")
        #expect(linked.matches(linked))
        #expect(!linked.matches(pull("one", file: "a", side: .new, lines: 3 ... 5, thread: "t")))
        #expect(!linked.matches(pull("one", file: "a", side: .old, lines: 3 ... 3, thread: "t")))
        #expect(!linked.matches(pull("one", file: "a", side: .old, lines: 3 ... 5)))
        let plan = ReviewLink.plan(.init(
            reviewID: "p",
            pageID: "q",
            revision: "r",
            from: "b",
            thread: "t",
        ))
        #expect(plan.matches(plan))
        #expect(!plan.matches(.plan(.init(reviewID: "p", pageID: "q", revision: "r", thread: "t"))))
        #expect(!plan.matches(.plan(.init(reviewID: "p", pageID: "q", revision: "r", from: "b"))))
        let latest = ReviewLink.plan(.init(reviewID: "p", pageID: "q"))
        #expect(!latest.matches(latest))
    }
}
