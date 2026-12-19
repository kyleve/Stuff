import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

private let now = Date(timeIntervalSince1970: 1000)
private let due = Date(timeIntervalSince1970: 1060)
private let repository = PullRepository(
    id: "repo",
    name: "Example/Stuff",
    account: "owner",
    registration: UUID(),
)
private let plan = ReviewSummary(
    id: "plan",
    title: "Downloads",
    series: "downloads",
    digest: "draft",
    issue: nil,
)
private let anchor = DiscussionAnchor(page: "README.md", blockID: "block", digest: "draft")

private func reason(_ version: String, alert: Bool = true) throws -> InboxFact {
    try InboxFact(
        key: ["plan", "thread"],
        version: version,
        section: .owner,
        source: "Plan",
        title: "Downloads",
        reason: "Decision open",
        target: .plan("plan"),
        alert: alert,
    )
}

private func change(_ fact: InboxFact, expected: UUID? = nil, due: Date? = due) -> InboxChange {
    InboxChange(rowID: fact.id, version: fact.version, expected: expected, due: due)
}

@Test func inboxSnoozeSurvivesRestartAndRejectsALateOverwrite() throws {
    let original = try reason("first")
    var choices = InboxChoices()
    let save = change(original)
    try choices.save(save, rows: [original])
    choices = try JSONDecoder().decode(InboxChoices.self, from: JSONEncoder().encode(choices))
    let hidden = try choices.render(original, now: now)
    #expect(hidden.section == .snoozed && hidden.alert?.fire == due)
    let visible = try choices.render(original, now: due)
    #expect(visible.section == .owner && visible.alert?.id == hidden.alert?.id)
    let cancel = change(original, expected: save.id, due: nil)
    try choices.save(cancel, rows: [original])
    try choices.save(save, rows: [original])
    #expect(try choices.render(original, now: now).choice == cancel.id)
    #expect(try choices.render(original, now: now).due == nil)
    #expect(throws: Access.stale) { try choices.save(
        change(original, expected: save.id),
        rows: [original],
    ) }
    let edited = try reason("second")
    #expect(throws: Access.stale) { try choices.save(
        change(original, expected: cancel.id),
        rows: [edited],
    ) }
    let unseen = try choices.render(edited, now: now)
    #expect(unseen.section == .owner && unseen.alert != nil)
    #expect(unseen.alert?.id != hidden.alert?.id)
    #expect(throws: Access.stale) { try choices.save(change(edited, expected: cancel.id), rows: [])
    }
}

@Test func inboxClearedReasonCannotInheritAnOldSnoozeAndQuietWorkOnlyAlertsWhenDue() throws {
    var activity = [String: InboxActivity]()
    var projection = InboxProjection()
    var choices = InboxChoices()
    projection.facts = try [reason("same", alert: false)]
    try projection.ordered(activity: &activity, now: now)
    let first = try #require(projection.facts.first)
    #expect(try choices.render(first, now: now).alert == nil)
    try choices.save(change(first), rows: [first])
    projection.facts = []
    try projection.ordered(activity: &activity, now: due)
    #expect(try projection.page(choices: choices, after: nil, now: due).rows.isEmpty)
    projection.facts = try [reason("same", alert: false)]
    try projection.ordered(activity: &activity, now: due)
    let returned = try choices.render(projection.facts[0], now: due)
    #expect(returned.version != first.version)
    #expect(returned.due == nil && returned.alert == nil && returned.section == .owner)
}

@Test func inboxPagesRejectAChangedSnapshot() throws {
    var projection = InboxProjection()
    projection.facts = try (0 ..< 70).map { index in
        try InboxFact(
            key: [String(index)],
            version: "v",
            section: .ready,
            source: "Plan",
            title: "Plan",
            reason: "Remaining",
            target: .plan(String(index)),
        )
    }
    var activity = [String: InboxActivity]()
    try projection.ordered(activity: &activity, now: now)
    let first = try projection.page(choices: InboxChoices(), after: nil, now: now)
    let next = try #require(first.next)
    let second = try projection.page(choices: InboxChoices(), after: next, now: due)
    #expect(first.rows.count == 64 && second.rows.count == 6 && second.next == nil)
    #expect(Set((first.rows + second.rows).map(\.id)).count == 70)
    projection.refreshing = true
    #expect(throws: Access.stale) {
        try projection.page(choices: InboxChoices(), after: next, now: due)
    }
    projection.refreshing = false
    projection.facts.removeLast()
    #expect(throws: Access.stale) { try projection.page(
        choices: InboxChoices(),
        after: next,
        now: due,
    ) }
}

@Test func inboxAssignmentUsesEvidenceAndPreservesSeparateGuidance() throws {
    func request(_ handler: DiscussionHandler, started: Bool = false) -> DiscussionRequest {
        DiscussionRequest(
            id: "q",
            assignmentID: "assignment",
            openingID: "opening",
            handler: handler,
            started: started,
        )
    }
    func reasons(
        _ pending: [DiscussionRequest],
        copied: Bool = false,
        state: ImmediateAnswerState? = nil,
        resolved: Bool = false,
        proposal: Bool = false,
    ) throws -> [InboxFact] {
        let projection = InboxPlanReasons(
            summary: plan,
            source: "Plan",
            copied: copied ? [.init(reviewID: plan.id, assignment: "assignment")] : [],
        )
        let thread = ReviewThread(
            id: "thread",
            events: [],
            anchor: anchor,
            placement: anchor,
            openingID: "opening",
            resolved: resolved,
            pending: pending,
        )
        let event = DiscussionEvent(
            id: "guide",
            actor: .agent("agent"),
            timestamp: "time",
            action: .guide(
                anchor: nil,
                body: "Use the platform API",
                kind: .requirement,
                scope: .series,
            ),
        )
        let note = GuidanceNote(
            id: "guidance",
            events: [event],
            effective: nil,
            proposal: proposal ? event : nil,
        )
        let jobs = state.map { [ImmediateAnswer(
            threadID: "thread",
            requestID: "q",
            assignmentID: "assignment",
            openingID: "opening",
            state: $0,
            message: "Status",
        )] } ?? []
        return try projection.facts(
            .init(threads: [thread], guidance: [note]),
            answers: .init(available: true, jobs: jobs),
        )
    }
    #expect(try reasons([request(.batch)]).first?.target == .batch(plan.id))
    let copied = try #require(reasons([request(.batch)], copied: true).first)
    #expect(copied.section == .owner && copied.reason.contains("received"))
    #expect(try reasons([request(.batch, started: true)]).first?.section == .agent)
    #expect(try reasons([request(.immediate)], state: .answering).first?.section == .agent)
    #expect(try reasons([request(.immediate)], state: .failed).first?.signal != nil)
    #expect(try reasons([]).first?.section == .owner)
    #expect(try reasons([], resolved: true).isEmpty)
    let note = try #require(reasons([], resolved: true, proposal: true).first)
    guard case let .passage(target) = note.target
    else { Issue.record("Expected a guidance route."); return }
    #expect(target.note == "guidance" && target.thread == nil)
}

private func pull(_ number: Int, baseRef: String? = nil) -> PullSummary {
    PullSummary(
        id: .init(repository: repository.name, number: number),
        title: "PR",
        baseRef: baseRef ?? "branch-\(number - 1)",
        headRef: "branch-\(number)",
        base: "base",
        head: "head",
        draft: true,
        state: "OPEN",
    )
}

@Test func inboxRetainsVerifiedStackOrderAndDropsAStaleGrouping() throws {
    let members = (1 ... 5).map { pull($0) }
    let details = [5: InboxDetail(summary: members.last, stack: members)]
    let groups = try InboxStack.groups(repository: repository, open: members, details: details)
    #expect(groups[4]?.id == groups[5]?.id)
    var projection = InboxProjection()
    projection.facts = try [5, 4].map { number in
        try InboxFact(
            key: [String(number)],
            version: "v",
            section: .ready,
            source: "#\(number)",
            title: "Title",
            reason: "Remaining",
            target: .pull(pull(number).id, registration: repository.registration),
            remaining: number == 4 ? 1 : nil,
            stackID: groups[number]?.id,
            position: groups[number]?.position,
        )
    }
    var activity = [String: InboxActivity]()
    try projection.ordered(activity: &activity, now: now)
    #expect(projection.facts.map(\.position) == [3, 4])
    #expect(projection.facts.map(\.remaining) == [1, nil])
    #expect(try InboxStack.groups(
        repository: repository,
        open: Array(members.dropFirst()),
        details: details,
    ).isEmpty)
    var split = details
    split[4] = InboxDetail(summary: members[3], membershipChecked: now, stack: [])
    #expect(try InboxStack.groups(repository: repository, open: members, details: split).isEmpty)
    let retargeted = Array(members.dropLast()) + [pull(5, baseRef: "other")]
    #expect(try InboxStack.groups(repository: repository, open: retargeted, details: details)
        .isEmpty)
}

@Test func inboxPrivateAnswersAndEditedGitHubRepliesHaveDistinctEffects() throws {
    let id = pull(4).id
    let read = PullRead(
        id: id,
        registration: repository.registration,
        comparison: "pin",
        fileID: "file",
    )
    let code = CodeAnchor(
        target: read,
        commit: "head",
        path: "File",
        side: nil,
        lines: nil,
        quote: "",
    )
    let question = CodeQuestion(
        id: UUID(),
        anchor: code,
        origin: .init(id: "origin", label: "Agent"),
        previous: nil,
        text: "Question",
    )
    let answer = CodeExchange(question: question, answer: "Done", issue: nil)
    let scope = CodeScope(
        repository: repository,
        viewerID: "viewer",
        id: id,
        pullNodeID: "node",
        baseRef: "main",
        base: "base",
        head: "head",
        state: "OPEN",
        changedFiles: 1,
    )
    func facts(
        updated: String,
        lines: ClosedRange<Int>? = 18 ... 18,
        opening: String = "Keep the\nreceipt?",
        outdated: Bool = false,
        resolved: Bool = false,
        stale: Bool = false,
    ) throws -> [InboxFact] {
        let mine = CodeMessage(
            id: "one",
            author: "owner",
            mine: true,
            body: opening,
            url: id.url,
            updated: "then",
            reviewID: nil,
            replyTo: nil,
            state: "SUBMITTED",
        )
        let reply = CodeMessage(
            id: "two",
            author: "other",
            mine: false,
            body: "Done",
            url: id.url,
            updated: updated,
            reviewID: nil,
            replyTo: "one",
            state: "SUBMITTED",
        )
        let pending = CodeMessage(
            id: "pending",
            author: "owner",
            mine: true,
            body: "Unpublished draft",
            url: id.url,
            updated: "then",
            reviewID: nil,
            replyTo: nil,
            state: "PENDING",
        )
        let thread = CodeThread(
            id: "thread",
            path: "Sources/Store.swift",
            side: .new,
            startSide: nil,
            lines: lines,
            originalLines: 8 ... 10,
            originalCommit: "head",
            quote: "",
            resolved: resolved,
            outdated: outdated,
            canReply: true,
            canResolve: true,
            canReopen: true,
            messages: [pending, mine, reply],
        )
        var journal = CodeJournal()
        journal.questions = [answer]
        journal.feedback = .init(
            scope: scope,
            threads: [thread],
            reviews: [],
            conversation: [],
            refreshed: now,
        )
        return try InboxCodeReasons(repository: repository, id: id, title: "Title", stale: stale)
            .facts(journal, active: nil, includeThreads: true)
    }
    let original = try facts(updated: "first")
    #expect(original.map(\.section) == [.activity, .owner])
    #expect(original.allSatisfy { $0.signal != nil })
    let edited = try facts(updated: "second")
    #expect(original[1].signal != edited[1].signal)
    #expect(original[1]
        .reason == "Decision open on a GitHub thread · Sources/Store.swift:18 · Keep the receipt?")
    let moved = try facts(updated: "first", lines: nil, outdated: true)[1]
    #expect(moved
        .reason ==
        "Decision open on an outdated GitHub thread · Sources/Store.swift:8–10 (original) · Keep the receipt?")
    #expect(moved.signal == original[1].signal)
    var choices = InboxChoices()
    try choices.save(change(original[1]), rows: original)
    let snoozed = try choices.render(moved, now: now)
    #expect(snoozed.section == .snoozed)
    #expect(try snoozed.alert == (choices.render(original[1], now: now)).alert)
    #expect(snoozed.target == original[1].target)
    let long = try facts(updated: "first", opening: String(repeating: "x", count: 500))[1]
    #expect(long.reason.hasSuffix("…") && long.reason.count < 200)
    #expect(try facts(updated: "first", resolved: true)[1].section == .activity)
    let stale = try facts(updated: "first", stale: true)
    let candidate = try InboxChoices().render(stale[1], now: now)
    #expect(candidate.stale)
    #expect(try candidate.alert == InboxChoices().render(original[1], now: now).alert)
    #expect(try InboxChoices().render(stale[0], now: now).alert != nil)
}

@Test func inboxPairedChoicesPersistAcrossRestartAndRevocationRemovesAccess() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let checkout = root.appending(path: "checkout")
    let page = checkout.appending(path: "Plans/2026-01-01-example/README.md")
    try FileManager.default.createDirectory(
        at: page.deletingLastPathComponent(),
        withIntermediateDirectories: true,
    )
    let bytes = Data("# Example\n".utf8)
    try bytes.write(to: page)
    let git = Process()
    git.executableURL = URL(filePath: "/usr/bin/git")
    git.arguments = ["init", "-q", checkout.path]
    try git.run()
    git.waitUntilExit()
    guard git.terminationStatus == 0 else { throw Access.unavailable }
    let installation = Installation(checkout: checkout, parent: root.appending(path: "private"))
    let lock = try #require(try installation.lock())
    let identity = try installation.open(holding: lock, register: true)
    func pair(_ library: Library, _ name: String) async throws -> String {
        let bytes = try await library.perform(.pair(local: true))
        let offer = try JSONDecoder().decode(PairingOffer.self, from: bytes)
        return try await library.redeem(.init(code: offer.code, deviceName: name), on: .local).token
    }
    let first = try Library(installation: installation, identity: identity, initialPort: 8787)
    try await first.start(port: 8787)
    let phone = try await pair(first, "Phone")
    let laptop = try await pair(first, "Laptop")
    let original = try await first.inbox(.read(after: nil), token: phone)
    #expect(original.rows.contains { $0.section == .saved })
    let item = try #require(original.rows.first { $0.section == .ready })
    let save = InboxChange(
        rowID: item.id,
        version: item.version,
        expected: nil,
        due: .distantFuture,
    )
    let hidden = try await first.inbox(.save(save), token: phone)
    #expect(hidden.rows.contains { $0.id == item.id && $0.section == .snoozed })
    await first.shutdown()
    let restored = try Library(installation: installation, identity: identity, initialPort: 8787)
    try await restored.start(port: 8787)
    let replayed = try await restored.inbox(.save(save), token: laptop)
    #expect(replayed.rows.contains { $0.id == item.id && $0.choice == save.id })
    let grant = try await restored.authorize(phone)
    _ = try await restored.perform(.revoke(grant.id))
    await #expect(throws: Access.revoked) {
        try await restored.inbox(.read(after: nil), token: phone)
    }
    #expect(try Data(contentsOf: page) == bytes)
    await restored.shutdown()
}
