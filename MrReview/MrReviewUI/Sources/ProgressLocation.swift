import MrReviewAPI
import MrReviewCore
import SwiftUI

extension PullReader {
    var place: ProgressReview? {
        // A long jump can briefly expose several unrelated files as SwiftUI
        // estimates row heights. None of them is a visit or a saved position.
        guard scroll == nil, let top, top.reviewFile != nil,
              indices[top.file] != nil else { return nil }
        return .pull(readingDestination)
    }

    func foldedLines(_ file: String) -> Int? {
        if readsDocument(file), !isHidden(file) {
            return nil
        }
        if isHidden(file) {
            if let count = classification(file)?.changedCount, count > 0 {
                return count
            }
            guard let index = indices[file] else { return nil }
            let change = review.diff.files[index]
            guard let added = change.additions, let deleted = change.deletions,
                  added >= 0, deleted >= 0, added <= Int.max - deleted,
                  added + deleted > 0 else { return nil }
            return added + deleted
        }
        guard let rows = section(file)?.projection?.rows else { return nil }
        return rows.reduce(0) { $0 + $1.foldedSourceLines }
    }

    func resume(_ id: String, _ location: ProgressReview?) {
        if case let .pull(old) = location {
            if readsDocument(id), let line = old.lines?.lowerBound,
               old.side == section(id)?.documentSide
            {
                openDocument(id, target: .line(line))
            } else {
                go(destination(id, side: old.side, lines: old.lines))
            }
        } else {
            go(destination(id))
        }
    }
}

extension DisplayedReview {
    func progressSource(
        _ id: String,
        association: PullAssociation?,
        section: String? = nil,
        root: Bool = false,
    ) -> ProgressReview {
        .plan(.init(
            reviewID: id,
            pageID: root ? (reader.content.pages.first?.id ?? pageID) : pageID,
            section: section,
            digest: revision == nil ? reader.content.digest : nil,
            revision: revision?.id,
            // The progress inventory belongs to the revision. A device bookmark
            // also needs the chosen comparison base to reopen the same passage.
            from: !root && showingChanges ? earlier?.id : nil,
            association: association,
        ))
    }

    func capturePlanComparison() -> (() -> Void)? {
        guard showingChanges else { return nil }
        let restoreReader = reader.returnFromDiscussion()
        let state = comparison, page = comparisonPage, start = comparisonStart
        let base = earlier, original = before
        return { [weak self] in
            guard let self else { return }
            restoreReader()
            earlier = base
            before = original
            comparison = state
            comparisonPage = page
            comparisonStart = start
            showingChanges = true
        }
    }

    func resume(_ id: String, _ location: ProgressReview?) {
        let section: String? = if case let .plan(previous) = location {
            previous.section
        } else {
            nil
        }
        showingChanges = false
        reader.open(page: id, section: section)
        if reader.focusOnly, reader.page.id == id, !reader.projection.hasTargets,
           let gap = reader.rows.first(where: { !$0.omitted.isEmpty })
        {
            reader.expand(gap.id)
        }
    }
}

extension ProgressControls {
    static func pull(
        session: ReviewSession,
        reader: PullReader,
        resume: UUID?,
        latest: @escaping () -> Void,
    ) -> Self {
        .init(
            session: session,
            source: .pull(reader.destination()),
            navigationID: reader.navigationID,
            summaryFile: reader.summaryFile,
            currentID: reader.scroll == nil ? reader.topFile
                .flatMap { reader.indices[$0] == nil ? nil : $0 } : nil,
            location: { reader.place },
            folded: reader.foldedLines,
            origin: .init(
                position: {
                    .pull(
                        reader.navigationID,
                        reader.top,
                        reader.code?.editors.mapValues { $0.text } ?? [:],
                        reader.code?.path ?? [],
                        reader.code?.presented == true,
                    )
                },
                draftIssue: {
                    guard let editors = reader.code?.editors.values else { return nil }
                    if editors.contains(where: { $0.failure != nil }) {
                        return "A reply could not be saved. Retry it before moving."
                    }
                    return editors
                        .contains(where: \.saving) ? "Wait for the reply to save, then try again." :
                        nil
                },
                available: { next in
                    guard let index = reader.indices[next.id] else { return false }
                    let review = reader.review
                    let file = review.diff.files[index]
                    if let section = reader.section(next.id), reader.readsDocument(next.id) {
                        if section.document == nil {
                            _ = try await session.pullDocument(
                                review,
                                fileID: next.id,
                                side: section.documentSide,
                            )
                        }
                        return true
                    }
                    let context = reader.section(next.id)?.context ?? 3
                    if let patch = reader.section(next.id)?.patch, patch.issue == nil {
                        return true
                    }
                    if try await session
                        .savedForReading(review, file: file, context: context)
                    {
                        return true
                    }
                    // The last good connection can predate losing the network.
                    // Warm just the missing destination through the normal cache.
                    if file.isImage {
                        for side in [PullSide.old, .new] where file[side]?.imageType != nil {
                            _ = try await session.pullImage(review, fileID: file.id, side: side)
                        }
                        return true
                    }
                    let patch = try await session.pullPatch(
                        review,
                        fileID: file.id,
                        context: context,
                    )
                    return patch.issue == nil
                },
                deferredFiles: {
                    Set(reader.historyFiles.revisions.flatMap(\.fileIDs)
                        .filter(reader.hidesArchive))
                },
            ),
            jump: reader.resume,
            resume: resume,
            latest: latest,
        )
    }

    static func plan(
        session: ReviewSession,
        display: DisplayedReview,
        discussion: DiscussionReader,
        id: String,
        association: PullAssociation?,
        resume: UUID?,
        latest: @escaping () -> Void,
    ) -> Self {
        .init(
            session: session,
            source: display.progressSource(id, association: association, root: true),
            navigationID: display.navigationID,
            summaryFile: nil,
            currentID: display.pageID,
            location: { display.progressSource(
                id,
                association: association,
                section: display.section,
            ) },
            folded: { page in
                guard display.reader.page.id == page, !display.showingChanges else { return nil }
                return display.reader.rows.reduce(0) { $0 + $1.omitted.count }
            },
            origin: .init(
                position: {
                    if display.showingChanges {
                        return .comparison(
                            display.comparison.navigationID,
                            .init(page: display.comparisonPage, block: display.section),
                            discussion.composer?.versionID,
                            discussion.selected,
                            discussion.presented,
                        )
                    }
                    return .plan(
                        display.reader.navigationID,
                        display.reader.position,
                        discussion.composer?.versionID,
                        discussion.selected,
                        discussion.presented,
                    )
                },
                draftIssue: {
                    let editors = discussion.unsaved + [discussion.composer].compactMap(\.self)
                    if editors.contains(where: { $0.failure != nil }) {
                        return "A reply could not be saved. Retry it before moving."
                    }
                    return editors
                        .contains(where: \.saving) ? "Wait for the reply to save, then try again." :
                        nil
                },
                available: { next in display.reader.content.pages.contains { $0.id == next.id } },
                capturePlanComparison: display.capturePlanComparison,
            ),
            jump: display.resume,
            resume: resume,
            latest: latest,
        )
    }
}
