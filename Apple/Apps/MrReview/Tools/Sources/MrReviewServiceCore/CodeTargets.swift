import Foundation
import MrReviewAPI

extension GitHubDiscussion {
    func preview(
        source: EnabledRepository,
        review: PullReview,
        feedback: CodeFeedback,
        drafts: [CodeDraft],
    ) throws -> CodePreview {
        guard feedback.pending.isEmpty else {
            throw HostProblem("Finish the pending review on GitHub, then inspect a new preview.")
        }
        let ids = Set(drafts.compactMap(\.threadID))
        let replies = feedback.threads.filter { ids.contains($0.id) }
        guard replies.count == ids.count, replies.allSatisfy(\.canReply) else { throw Access.stale }
        let value = CodePreview(
            scope: feedback.scope,
            comparison: review.diff.id,
            mergeBase: review.diff.mergeBase,
            drafts: drafts,
            replies: replies,
        )
        try verifyTargets(source: source, review: review, preview: value)
        return value
    }

    func verifyTargets(source: EnabledRepository, review: PullReview, preview: CodePreview) throws {
        let scope = preview.scope
        let drafts = preview.drafts
        guard scope.repository == source.source, scope.viewerID == source.viewerID,
              scope.repository == review.repository, scope.id == review.metadata.summary.id,
              scope.id.repository == source.source.name, PullID.validRepository(
                  scope.id.repository,
              ),
              scope.id.number > 0,
              scope.state == "OPEN", scope.baseRef == review.metadata.summary.baseRef,
              scope.base == review.diff.base, scope.head == review.diff.head,
              preview.mergeBase == review.diff.mergeBase,
              preview.comparison == review.diff.id,
              [scope.base, scope.head, preview.mergeBase]
                  .allSatisfy({ PullGit.isHex($0, length: 40) }),
              !drafts.isEmpty, Set(drafts.map(\.id)).count == drafts.count,
              Set(drafts.map(\.version)).count == drafts.count
        else { throw Access.stale }

        func get<T: Decodable>(_ endpoint: String) throws -> T {
            let bytes = try rest([
                "gh",
                "api",
                "--hostname",
                "github.com",
                "--method",
                "GET",
                "repos/\(scope.id.repository)/\(endpoint)",
            ])
            return try JSONDecoder().decode(T.self, from: bytes)
        }
        let compare: RemoteComparison = try get("compare/\(scope.base)...\(scope.head)?per_page=1")
        guard compare.merge_base_commit.sha == preview.mergeBase else { throw Access.stale }
        guard scope.changedFiles > 0, scope.changedFiles <= 3000 else {
            throw HostProblem(
                "GitHub cannot verify the complete file list for this review. Keep the drafts private.",
            )
        }
        var files = [Data: RemoteFile]()
        for page in 1 ... ((scope.changedFiles + 99) / 100) {
            let entries: [RemoteFile] =
                try get("pulls/\(scope.id.number)/files?per_page=100&page=\(page)")
            for entry in entries {
                guard files.updateValue(entry, forKey: Data(entry.filename.utf8)) == nil
                else { throw Access.stale }
            }
        }
        guard files.count == scope.changedFiles else { throw Access.stale }
        for draft in drafts {
            let anchor = draft.anchor
            guard !draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  draft.publicationBody.utf8.count <= 65536,
                  anchor.target.id == scope.id,
                  anchor.target.registration == source.source.registration,
                  anchor.target.comparison == preview.comparison,
                  let file = review.diff.files.first(where: { $0.id == anchor.target.fileID }),
                  let blob = (anchor.side == .old ? file.old : file
                      .new ?? (anchor.side == nil ? file.old : nil)),
                  blob.rawPath.elementsEqual(anchor.path.utf8),
                  anchor.commit == (anchor.side == .old ? preview.mergeBase : scope.head),
                  let remote = files[Data(anchor.path.utf8)]
            else { throw Access.stale }
            if let threadID = draft.threadID {
                guard let thread = preview.replies.first(where: { $0.id == threadID }),
                      thread.canReply, thread.path.utf8.elementsEqual(anchor.path.utf8)
                else { throw Access.stale }
            } else if let side = anchor.side {
                guard let lines = anchor.lines, try remote.contains(
                    lines: lines,
                    side: side,
                    quote: anchor.quote,
                ) else {
                    throw HostProblem(
                        "GitHub cannot verify this exact range and quote. Select it again or keep the draft.",
                    )
                }
            } else if anchor.lines != nil {
                throw Access.invalid
            }
        }
    }
}

private struct RemoteComparison: Decodable {
    struct Commit: Decodable { let sha: String }
    let merge_base_commit: Commit
}

private struct RemoteFile: Decodable {
    let filename: String
    let additions: Int
    let deletions: Int
    let patch: String?

    /// Check the actual GitHub patch. The service's expanded context can
    /// contain valid source lines that GitHub cannot accept as review targets.
    func contains(lines: ClosedRange<Int>, side: PullSide, quote: String) throws -> Bool {
        guard lines.lowerBound > 0, lines.upperBound <= Int(Int32.max),
              let patch else { return false }
        var old = 0, new = 0, added = 0, removed = 0, hunk = 0
        var selected: Int?
        var captured = [Data]()
        for raw in patch.utf8.split(separator: 10) {
            // GitHub patches may include CRLF in both headers and source.
            let row = raw.last == 13 ? raw.dropLast() : raw[...]
            if row.starts(with: "@@ ".utf8) {
                let words = row.split(separator: 32)
                func position(_ word: String, prefix: Character) throws -> Int {
                    guard word.first == prefix,
                          let value = Int(word.dropFirst().prefix(while: { $0 != "," })),
                          value >= 0, value <= Int(Int32.max) else { throw Access.invalid }
                    return value
                }
                guard words.count >= 4,
                      words[3].elementsEqual("@@".utf8) else { throw Access.invalid }
                old = try position(String(decoding: words[1], as: UTF8.self), prefix: "-")
                new = try position(String(decoding: words[2], as: UTF8.self), prefix: "+")
                hunk += 1
                continue
            }
            guard hunk > 0 else { throw Access.invalid }
            let position: Int?
            switch row.first {
                case 32:
                    position = side == .old ? old : new
                    old += 1
                    new += 1
                case 43:
                    position = side == .new ? new : nil
                    added += 1
                    new += 1
                case 45:
                    position = side == .old ? old : nil
                    removed += 1
                    old += 1
                case 92: continue
                default: throw Access.invalid
            }
            if let position, lines.contains(position) {
                guard selected == nil || selected == hunk,
                      position == lines.lowerBound + captured.count else { return false }
                selected = hunk
                captured.append(Data(row.dropFirst()))
            }
        }
        return added == additions && removed == deletions && captured.count == lines.count &&
            captured.joined(separator: [10]).elementsEqual(quote.utf8)
    }
}
