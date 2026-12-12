import Foundation
import MrReviewAPI
import MrReviewCore
import SwiftUI

@MainActor
struct PullDocumentService {
    let page: (String, PullSide) async throws -> PullMarkdown
    let asset: (String, PullSide, String) async throws -> Data

    static func live(_ session: ReviewSession, review: PullReview) -> Self {
        Self(
            page: { try await session.pullDocument(review, fileID: $0, side: $1) },
            asset: { try await session.pullDocumentAsset(review, fileID: $0, side: $1, assetID: $2)
            },
        )
    }
}

enum PullReadingMode: CaseIterable {
    case read
    case changes
    case source

    var title: LocalizedStringKey {
        switch self {
            case .read: "Read"
            case .changes: "Changes"
            case .source: "Source"
        }
    }
}

struct PullDocumentJump {
    enum Target {
        case fragment(String)
        case line(Int)
        case fraction(Double)
    }

    let file: String
    let target: Target
    let navigation: UUID
}

extension PullReader {
    func canRead(_ file: PullFile) -> Bool {
        guard documents != nil, review.archives != nil, !file.isImage,
              let blob = file.new ?? file.old, blob.readingFormat == .markdown else { return false }
        return true
    }

    func setInitialMode(_ section: PullFileSection) {
        // A new document has no deleted lines to miss. Existing pages open
        // on their changes so a reviewer sees removals and replacement text.
        if section.file.old == nil, canRead(section.file),
           !hasLineFocus(section.id),
           !section.file.path.hasSuffix(".source") || historyFiles.path(section.id) != nil
        {
            section.mode = .read
        }
    }

    func hasLineFocus(_ file: String) -> Bool {
        focus[file]?.contains { $0.lines != nil && $0.issue == nil } == true
    }

    func readsDocument(_ id: String) -> Bool {
        section(id)?.mode == .read && !(only && hasLineFocus(id) && !expanded.contains(id))
    }

    subscript(modeFor file: String) -> PullReadingMode {
        get { readsDocument(file) ? .read : (section(file)?.source == true ? .source : .changes) }
        set { present(newValue, file: file) }
    }

    func present(_ mode: PullReadingMode, file: String) {
        guard let section = section(file), mode != self[modeFor: file],
              mode != .read || canRead(section.file) else { return }
        let position = top?.file == file ? top : nil
        leaveLinkedPosition()
        section.mode = mode
        if isHidden(file) || (mode == .read && !readsDocument(file)) {
            reveal(file)
        } else {
            rebuild(file)
        }
        if let position {
            restore(position)
        }
    }

    func revealDocumentTarget(_ next: PullDestination) {
        documentJump = nil
        guard let file = next.fileID, let section = section(file) else { return }
        if let owner = historyFiles[file], openedArchives.insert(PullHistory.Key(owner)).inserted {
            for id in owner.fileIDs {
                rebuild(id)
            }
        }
        // GitHub threads refer to the exact old/new side and line number.
        if next.lines != nil || next.threadID != nil || next.side == .old && section.file
            .new != nil,
           section.mode == .read
        {
            section.mode = .changes
            rebuild(file)
        }
    }

    func composeDocument(_ section: PullFileSection, into result: inout [Entry]) -> Bool {
        let file = section.file
        let archived = hidesArchive(file.id)
        if archived {
            result.removeAll()
        }
        if historyFiles.first == file.id, !showEverything {
            result.insert(
                Entry(
                    id: .init(file: file.id, ordinal: PullPosition.history),
                    file: file,
                    kind: .archiveHistory,
                ),
                at: 0,
            )
        }
        if archived {
            return true
        }
        guard readsDocument(file.id) else { return false }
        guard !isHidden(file.id) else { return true }
        if let page = section.document?.page, !page.blocks.isEmpty {
            for block in page.blocks {
                result.append(Entry(
                    id: .init(
                        file: file.id,
                        side: section.documentSide,
                        line: block.line,
                        ordinal: -4,
                        blockID: block.id,
                    ),
                    file: file,
                    kind: .block(block),
                ))
            }
        } else {
            result.append(Entry(
                id: .init(file: file.id, ordinal: -4),
                file: file,
                kind: .documentStatus,
            ))
        }
        return true
    }

    func readDocument(_ section: PullFileSection) async {
        let id = section.file.id
        guard let documents, readsDocument(id), section.document == nil,
              section.documentIssue == nil else { return }
        let request = section.documentRequest
        do {
            let document = try await documents.page(id, section.documentSide)
            guard !Task.isCancelled, section.document == nil, request == section.documentRequest,
                  readsDocument(id) else { return }
            section.document = document
            rebuild(id)
            followDocumentJump(section)
        } catch {
            guard !Task.isCancelled, section.document == nil, readsDocument(id),
                  request == section.documentRequest else { return }
            section.documentIssue = explanation(error)
            if documentJump?.file == id {
                documentJump = nil
                moveFailure = section.documentIssue
            }
        }
    }

    func openDocument(_ file: String, fragment: String?) {
        let target = fragment.flatMap { $0.isEmpty ? nil : PullDocumentJump.Target.fragment($0) }
        openDocument(file, target: target)
    }

    func openDocument(_ file: String, target: PullDocumentJump.Target?) {
        guard let section = section(file) else { return }
        go(destination(file))
        if canRead(section.file), section.mode != .read {
            section.mode = .read
            rebuild(file)
        }
        guard let target else { return }
        guard section.documentIssue == nil else {
            moveFailure = section.documentIssue
            return
        }
        documentJump = .init(file: file, target: target, navigation: navigationID)
        followDocumentJump(section)
    }

    private func followDocumentJump(_ section: PullFileSection) {
        guard let jump = documentJump, jump.navigation == navigationID,
              jump.file == section.file.id,
              let document = section.document else { return }
        documentJump = nil
        let line: Int
        let blockID: String?
        switch jump.target {
            case let .line(requested):
                guard let block = document.page.blocks.last(where: { $0.line <= requested })
                else { return }
                line = block.line
                blockID = block.id
            case let .fragment(fragment):
                guard let block = document.page.blocks.first(where: {
                    $0.anchor == fragment || $0.id == fragment
                }) else {
                    moveFailure = "This heading isn’t in the selected revision."
                    return
                }
                line = block.line
                blockID = block.id
            case let .fraction(fraction):
                guard let stop = section.documentPositions?.stops.change(at: fraction)
                else { return }
                line = stop.line
                blockID = stop.blockID
        }
        scroll = Scroll(position: .init(
            file: jump.file,
            side: section.documentSide,
            line: line,
            ordinal: -4,
            blockID: blockID,
        ))
    }

    func follow(_ url: URL, from section: PullFileSection) -> OpenURLAction.Result {
        if MarkdownTarget.isWeb(url) {
            return .systemAction
        }
        guard let document = section.document, let parts = URLComponents(
                  url: url,
                  resolvingAgainstBaseURL: false,
              ),
              let path = MarkdownTarget.path(parts, from: document.page.path, allowRoot: true)
        else { return .discarded }
        let file = section.file.id
        let linked = path == document.page.path ? file : document.links[path]
        if parts.query == nil, let linked, let target = self.section(linked),
           target.documentSide == section.documentSide, canRead(target.file)
        {
            openDocument(linked, fragment: parts.fragment)
        } else if !section.file.path.hasSuffix(".source"), let link = MarkdownTarget.repositoryURL(
            url,
            repository: review.repository.name,
            revision: section.documentSide == .old ? review.diff.mergeBase : review.diff.head,
            from: document.page.path,
        ) {
            return .systemAction(link)
        } else {
            moveFailure = "This link is unavailable in the saved plan revision."
        }
        return .handled
    }
}
