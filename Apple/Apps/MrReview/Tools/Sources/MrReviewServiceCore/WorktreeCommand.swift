import Foundation
import MrReviewAPI
import MrReviewDocuments

enum WorktreeCommand: Codable, Sendable {
    case list
    case add(label: String, path: String)
    case retire(UUID, confirmation: String?)

    init(_ args: [String]) throws {
        if args == ["worktree", "list"] {
            self = .list
        } else if args.count == 4, args[1] == "add", args[3].hasPrefix("/") {
            self = .add(label: args[2], path: args[3])
        } else if args.count >= 3, args[1] == "retire", let id = UUID(uuidString: args[2]),
                  args.count == 3 || (args.count == 5 && args[3] == "--confirm")
        {
            self = .retire(id, confirmation: args.count == 5 ? args[4] : nil)
        } else {
            throw Access.invalid
        }
    }
}

private struct WorktreeReport: Encodable {
    struct Review: Encodable {
        let id: String
        let series: String
        let privateDrafts: Int
        let openThreads: Int?
        let pendingRequests: Int?
        let localChanges: String
    }

    let id: UUID
    let label: String
    let path: String
    let issue: String?
    let reviews: [Review]
    var warning: String?
    var confirm: String?
}

extension Library {
    func performWorktree(_ action: WorktreeCommand) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var next = state
        var selections = next.worktrees ?? []
        switch action {
            case .list:
                return try encoder.encode(selections.map { try report($0, retiring: false) })
            case let .add(label, path):
                guard label.wholeMatch(of: /[a-zA-Z0-9][a-zA-Z0-9._-]{0,47}/) != nil,
                      label.lowercased() != "primary", path.hasPrefix("/"),
                      !selections.contains(where: { $0.label.lowercased() == label.lowercased() })
                else {
                    throw HostProblem(
                        "Choose a unique worktree label of up to 48 letters, numbers, dots, underscores or hyphens.",
                    )
                }
                let root = URL(filePath: path).resolvingSymlinksInPath().standardizedFileURL
                let identity = try root.resourceValues(forKeys: [.fileResourceIdentifierKey])
                    .fileResourceIdentifier
                let occupied = [installation.checkout.path] + selections.map(\.path)
                guard let identity, !occupied.contains(where: { path in
                    let other = try? URL(filePath: path)
                        .resourceValues(forKeys: [.fileResourceIdentifierKey])
                        .fileResourceIdentifier
                    return path == root.path || identity.isEqual(other)
                })
                else {
                    throw HostProblem(
                        "This worktree is already registered or cannot be identified.",
                    )
                }
                let library = try PlanLibrary(root: root)
                _ = try library.scan()
                let selection = RegisteredWorktree(
                    id: UUID(),
                    label: label,
                    path: root.path,
                    identity: library.checkoutIdentity,
                )
                selections.append(selection)
                next.worktrees = selections
                try refresh(proposed: next)
                return try encoder.encode(report(selection, retiring: false))
            case let .retire(id, confirmation):
                guard let selection = selections.first(where: { $0.id == id })
                else { throw Access.missing }
                let preview = try report(selection, retiring: true)
                guard let confirmation else { return try encoder.encode(preview) }
                guard preview.confirm == confirmation else {
                    throw HostProblem(
                        "The retirement preview changed. Inspect it again before confirming.",
                    )
                }
                next.worktrees = selections.filter { $0.id != id }
                try refresh(proposed: next)
                return Data(
                    "Worktree retired. Its files and saved private drafts remain on the mini."
                        .utf8,
                )
        }
    }

    private func report(_ selection: RegisteredWorktree, retiring: Bool) throws -> WorktreeReport {
        var reviews = [WorktreeReport.Review]()
        var versions = [selection.id.uuidString]
        let source = try? checkout(selection)
        let changes = try? source.map { try InboxPlanChanges(checkout: $0.installation.checkout) }
        let prefix = selection.id.uuidString + "/"
        for key in state.registrations.keys.sorted() where key.hasPrefix(prefix) {
            guard let id = state.registrations[key]?.id else { continue }
            let series = String(key.dropFirst(prefix.count))
            let inputs = try? source?.documents.inboxInputs(series: series)
            let local: String = if let inputs, let changes {
                changes.differs(inputs, series: series) ? "Live files differ from HEAD" : "Checked live files match HEAD"
            } else {
                "Unknown"
            }
            reviews.append(.init(
                id: id,
                series: series,
                privateDrafts: state.drafts[id]?.drafts.count ?? 0,
                openThreads: inputs?.discussion.threads.filter { !$0.resolved }.count,
                pendingRequests: inputs.map { value in
                    value.discussion.threads.flatMap(\.pending).count +
                        value.discussion.guidance.flatMap(\.pending).count
                },
                localChanges: local,
            ))
            versions += [
                id,
                state.drafts[id]?.fingerprint ?? "",
                inputs?.content.digest ?? "",
                inputs?.discussion.digest ?? "",
                inputs?.discussion.guidanceDigest ?? "",
                local,
            ]
        }
        var report = WorktreeReport(
            id: selection.id,
            label: selection.label,
            path: selection.path,
            issue: worktreeIssues[selection.id],
            reviews: reviews,
        )
        if retiring {
            report.warning = """
            This removes these reviews and invalidates their links on every paired device. Check each device for unsent text. Save private drafts with export-drafts. Check Git for unpublished history, other changes and unpushed commits. The live comparison cannot prove publication. Files and saved drafts stay on disk. Adding this folder again gives it new review IDs.
            """
            report.confirm = try digest(JSONEncoder().encode(versions))
        }
        return report
    }
}
