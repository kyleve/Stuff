import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Synchronization
import Testing

private let config = ".mrreview/review.toml"

final class RuleFixture {
    struct Snapshot {
        var base: String
        var head: String
        var closure = ""
        var open = true
        var listingUnavailable = false
    }

    let git: GitFixture
    let catalog: CatalogFixture
    final class Current: Sendable {
        let value: Mutex<Snapshot>
        init(_ snapshot: Snapshot) {
            value = Mutex(snapshot)
        }
    }

    let snapshot: Current
    var library: Library {
        catalog.library
    }

    var token: String {
        catalog.token
    }

    init(
        model: (any AnswerModel)? = nil,
        discussionClient: GitHubDiscussion = GitHubDiscussion(),
    ) async throws {
        let git = try GitFixture()
        try FileManager.default.createDirectory(
            at: git.tree.checkout.appending(path: ".mrreview"),
            withIntermediateDirectories: true,
        )
        try git.write(config, "criticality = \"regular\"\n")
        try git.write("reader.txt", "old\n")
        let base = try git.commit("refs/heads/branch-1")
        try git.write("reader.txt", "new\n")
        try git.write(config, "criticality = \"unimportant\"\n")
        let head = try git.commit("refs/pull/2/head")
        let state = Current(Snapshot(base: base, head: head))
        let github = GitHubPulls { args in
            if args.contains("name=Second") {
                return Data(
                    #"{"data":{"viewer":{"login":"owner","id":"user"},"repository":{"id":"another","nameWithOwner":"Example/Second"}}}"#
                        .utf8,
                )
            }
            let current = state.value.withLock { $0 }
            let timeline = ",\"timelineItems\":{\"nodes\":[\(current.closure)]}"
            let item = Fixture.pull(2, extra: timeline)
                .replacingOccurrences(of: String(repeating: "a", count: 40), with: current.base)
                .replacingOccurrences(of: String(repeating: "b", count: 40), with: current.head)
                .replacingOccurrences(of: "OPEN", with: current.open ? "OPEN" : "CLOSED")
            if args.contains(where: { $0.contains("pullRequests(") }) {
                guard !current.listingUnavailable else { throw Access.unavailable }
                return Fixture
                    .response(
                        ",\"pullRequests\":\(Fixture.page(current.open ? item : "", more: false, total: current.open ? 1 : 0))",
                    )
            }
            return Fixture.response(",\"pullRequest\":\(item)")
        }
        catalog = try await CatalogFixture(
            github: github,
            discussionClient: discussionClient,
            model: model,
            transfer: FixtureTransfer(source: git.tree.checkout, media: Data()),
        )
        self.git = git
        snapshot = state
    }

    deinit { try? FileManager.default.removeItem(at: catalog.root) }

    func read(_ path: String = "reader.txt") async throws -> PullRead {
        let review = try await library.pullReview(id: Fixture.id, token: token)
        let file = try #require(review.diff.files.first(where: { $0.path == path }))
        return PullRead(
            id: Fixture.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: file.id,
        )
    }
}

extension PullRead {
    fileprivate var destination: PullDestination {
        PullDestination(
            id: id,
            registration: registration,
            comparison: comparison,
            fileID: fileID,
            side: .new,
            lines: 1 ... 1,
        )
    }
}

@Test func rulePreviewUsesThePinnedTreesAndLeavesOverridesAlone() async throws {
    let host = try await RuleFixture()
    let target = try await host.read()
    let settings = try await host.read(config)
    let library = host.library
    let token = host.token
    let base = host.snapshot.value.withLock { $0.base }
    let initial = try await library.pullRules(target, preview: false, token: token)
    #expect(initial.tree == base)
    #expect(initial.classification.level == .regular)
    let first = try await library.ruleVersion(token: token)
    let edited = try await library.overrideRules(
        target,
        level: .critical,
        version: initial.version,
        token: token,
    )
    #expect(edited.version != initial.version)
    let second = try await library.ruleVersion(token: token)
    #expect(second != first)
    let preview = try await library.pullRules(target, preview: true, token: token)
    #expect(preview.tree == host.snapshot.value.withLock { $0.head })
    #expect(preview.classification.level == .unimportant)
    #expect(preview.override == nil)
    let configuration = try await library.pullRules(settings, preview: true, token: token)
    #expect(configuration.classification.settings)
    #expect(configuration.classification.level >= .regular)
    let activeSettings = try await library.pullRules(settings, preview: false, token: token)
    await #expect(throws: Access.invalid) {
        try await library.overrideRules(
            settings,
            level: .unimportant,
            version: activeSettings.version,
            token: token,
        )
    }
    let summary = try await library.previewRules(target.destination, token: token)
    #expect(summary.fileCount == 2)
    let example = try #require(summary.matches.first(where: { $0.path == "reader.txt" }))
    #expect(example.base == .regular)
    #expect(example.proposed == .unimportant)
    let candidate = try JSONSerialization.data(withJSONObject: [[
        "path": config,
        "content": "criticality = \"unimportant\"\n",
    ]])
    let output = try await library.perform(.catalog(.rules(.preview(
        target.destination,
        base: base,
        candidate: candidate,
    ))))
    struct Output: Decodable { let preview: PullRulePreview }
    #expect(try JSONDecoder().decode(Output.self, from: output).preview == summary)
    let explain = try PullRuleCommand(["rules", "explain", target.destination.url.absoluteString])
    let info = try await library.perform(.catalog(.rules(explain)))
    struct Explanation: Decodable { let result: PullRuleResult }
    #expect(try JSONDecoder().decode(Explanation.self, from: info).result == edited)
    #expect(try await library.ruleVersion(token: token) == second)
    await #expect(throws: Access.stale) {
        try await library.perform(.catalog(.rules(.preview(
            target.destination,
            base: String(repeating: "f", count: 40),
            candidate: candidate,
        ))))
    }
    let reset = try await library.overrideRules(
        target,
        level: nil,
        version: edited.version,
        token: token,
    )
    #expect(reset.override == nil && reset.classification.level == .regular)
    #expect(try await library.ruleVersion(token: token) != second)
    await #expect(throws: Access.stale) {
        try await library.overrideRules(target, level: .skim, version: edited.version, token: token)
    }
    await library.shutdown()
}

@Test(arguments: [
    true,
    false,
]) func ruleOverrideSuspendsOnChangedFileOrNewCriticalBase(changeFile: Bool) async throws {
    let host = try await RuleFixture()
    let target = try await host.read()
    let library = host.library
    let token = host.token
    let original = try await library.pullRules(target, preview: false, token: token)
    let edited = try await library.overrideRules(
        target,
        level: .unimportant,
        version: original.version,
        token: token,
    )
    if changeFile {
        try host.git.write("reader.txt", "another edit\n")
        let head = try host.git.commit("refs/pull/2/head")
        host.snapshot.value.withLock { $0.head = head }
    } else {
        _ = try host.git.tree.git(
            "checkout",
            "-q",
            "--detach",
            host.snapshot.value.withLock { $0.base },
        )
        try host.git.write(config, "criticality = \"critical\"\n")
        let base = try host.git.commit("refs/heads/branch-1")
        host.snapshot.value.withLock { $0.base = base }
    }
    await library.observePulls(now: .now.advanced(by: .seconds(120)))
    let next = try await host.read()
    let suspended = try await library.pullRules(next, preview: false, token: token)
    #expect(suspended.suspended != nil)
    #expect(suspended.version != edited.version)
    #expect(suspended.classification.level == (changeFile ? .regular : .critical))
    await #expect(throws: Access.stale) {
        try await library.overrideRules(target, level: .skim, version: edited.version, token: token)
    }
    let reapplied = try await library.overrideRules(
        next,
        level: .skim,
        version: suspended.version,
        token: token,
    )
    #expect(reapplied.suspended == nil)
    #expect(reapplied.classification.level == .skim)
    await library.shutdown()
}

@Test(arguments: [
    true,
    false,
]) func closureExpiresOverridesEvenBetweenPolls(observeClose: Bool) async throws {
    let host = try await RuleFixture()
    let target = try await host.read()
    let library = host.library
    let token = host.token
    let original = try await library.pullRules(target, preview: false, token: token)
    let edited = try await library.overrideRules(
        target,
        level: .skim,
        version: original.version,
        token: token,
    )
    host.snapshot.value.withLock { $0.closure = #"{"id":"close-event"}"#; $0.open = !observeClose }
    if observeClose {
        await library.observePulls(now: .now.advanced(by: .seconds(120)))
        let rows = try await library.pullCatalog(token: token)
        #expect(rows.first?.pulls.isEmpty == true)
        host.snapshot.value.withLock { $0.open = true }
    }
    await #expect(throws: Access.stale) {
        try await library.overrideRules(
            target,
            level: .unimportant,
            version: edited.version,
            token: token,
        )
    }
    let reopened = try await library.pullRules(target, preview: false, token: token)
    #expect(reopened.override == nil)
    #expect(reopened.version != edited.version)
    await library.shutdown()
}

@Test func ruleCandidatesRejectEscapesAndNeverTraverseSymlinks() throws {
    for input in [
        #"[{"path":"../.mrreview/review.toml","remove":true}]"#,
        #"[{"path":"other.toml","remove":true}]"#,
        #"[{"path":".mrreview/review.toml","remove":1}]"#,
        #"[{"path":".mrreview/review.toml","content":"broken"}]"#,
        #"[{"path":".mrreview/review.toml","remove":true},{"path":".mrreview/review.toml","remove":true}]"#,
    ] {
        #expect(throws: (any Error).self) { try CandidateRule.decode(Data(input.utf8)) }
    }
    let git = try GitFixture()
    try git.write("other", "criticality = \"unimportant\"\n")
    try FileManager.default.createSymbolicLink(
        atPath: git.tree.checkout.appending(path: ".mrreview").path,
        withDestinationPath: "other",
    )
    let base = try git.commit("refs/heads/branch-1")
    try git.write("reader", "text")
    let head = try git.commit("refs/pull/2/head")
    let store = git.store()
    _ = try store.pin(number: 2, baseRef: "branch-1", base: base, head: head)
    var settings = RuleTree(git: store, commit: base)
    #expect(throws: (any Error).self) { try settings.read(config) }
}

@Test func candidateAndHeadPreviewsAgreeOnFourSnapshotVariants() async throws {
    let host = try await RuleFixture()
    let folder = "__Snapshots__"
    try FileManager.default.createDirectory(
        at: host.git.tree.checkout.appending(path: folder),
        withIntermediateDirectories: true,
    )
    let suffixes = ["", "_dark", "_ax5", "_dark_ax3_contrast"]
    for suffix in suffixes {
        try host.git.write("\(folder)/Example_iPhone\(suffix).png", "snapshot")
    }
    let proposed = #"""
    [[rules]]
    name = "Other snapshot variants"
    path = '(^|/)__Snapshots__/.*\.png$'
    criticality = "unimportant"

    [[rules]]
    name = "Inspect the standard pair"
    path = '(^|/)__Snapshots__/.*_(iPhone|iPad)(_(phone-compact-regular|tablet-regular-regular))?(_dark)?\.png$'
    criticality = "regular"
    """#
    try host.git.write(config, proposed)
    let head = try host.git.commit("refs/pull/2/head")
    let base = host.snapshot.value.withLock { $0.head = head; return $0.base }
    let target = try await host.read(folder + "/Example_iPhone.png")
    let library = host.library
    let token = host.token
    let original = try await library.pullRules(target, preview: false, token: token)
    let edited = try await library.overrideRules(
        target,
        level: .unimportant,
        version: original.version,
        token: token,
    )
    let app = try await library.previewRules(target.destination, token: token)
    #expect(app.incompleteFiles == 0)
    #expect(app.changedFiles == 2)
    #expect(Set(app.matches.map(\.path)) == [
        "__Snapshots__/Example_iPhone_ax5.png",
        "__Snapshots__/Example_iPhone_dark_ax3_contrast.png",
    ])
    let misses = Set(app.misses.map(\.path))
    #expect(misses.contains("__Snapshots__/Example_iPhone.png"))
    #expect(misses.contains("__Snapshots__/Example_iPhone_dark.png"))
    let bytes = try JSONSerialization.data(withJSONObject: [["path": config, "content": proposed]])
    let path = host.catalog.root.appending(path: "candidate.json")
    try bytes.write(to: path)
    let input = try FileHandle(forReadingFrom: path)
    defer { try? input.close() }
    let link = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: target.fileID,
        side: nil,
        lines: nil,
    )
    let command = try PullRuleCommand(
        ["rules", "preview", link.url.absoluteString, "--base", base],
        input: input,
    )
    let output = try await library.perform(.catalog(.rules(command)))
    struct Report: Decodable { let preview: PullRulePreview }
    #expect(try JSONDecoder().decode(Report.self, from: output).preview == app)
    let removal = Data(#"[{"path":".mrreview/review.toml","remove":true}]"#.utf8)
    let cleared = try await library.perform(.catalog(.rules(.preview(
        link,
        base: base,
        candidate: removal,
    ))))
    #expect(try JSONDecoder().decode(Report.self, from: cleared).preview.changedFiles == 0)
    #expect(try await library.pullRules(target, preview: false, token: token) == edited)
    await library.shutdown()
}

@Test func cancelledPreviewLeavesThePinnedPatchReadable() async throws {
    let host = try await RuleFixture()
    let target = try await host.read()
    let library = host.library
    let token = host.token
    let destination = PullDestination(
        id: target.id,
        registration: target.registration,
        comparison: target.comparison,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    let preview = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try await library.previewRules(destination, token: token)
    }
    let patch = try await library.pullPatch(target, context: 3, token: token)
    #expect(patch.file.id == target.fileID)
    await #expect(throws: CancellationError.self) { try await preview.value }
    await library.shutdown()
}
