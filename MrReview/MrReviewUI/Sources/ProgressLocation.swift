import MrReviewAPI
import MrReviewCore
import SwiftUI

extension PullReader {
    var place: ProgressReview? {
        guard let top, indices[top.file] != nil else { return nil }
        return .pull(destination(top.file, side: top.side, lines: top.line.map { $0 ... $0 }))
    }

    func foldedLines(_ file: String) -> Int? {
        if isHidden(file) {
            return classification(file).flatMap { $0.changedCount > 0 ? $0.changedCount : nil }
        }
        guard let rows = projections[file]?.rows else { return nil }
        return rows.reduce(0) { $0 + $1.foldedSourceLines }
    }

    func resume(_ id: String, _ location: ProgressReview?) {
        if case let .pull(old) = location {
            go(destination(id, side: old.side, lines: old.lines))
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
            association: association,
        ))
    }

    func resume(_ id: String, _ location: ProgressReview?) {
        let section: String? = if case let .plan(previous) = location {
            previous.section
        } else {
            nil
        }
        showingChanges = false
        reader.open(page: id, section: section)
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
            location: reader.place,
            folded: reader.foldedLines,
            jump: reader.resume,
            resume: resume,
            latest: latest,
        )
    }

    static func plan(
        session: ReviewSession,
        display: DisplayedReview,
        id: String,
        association: PullAssociation?,
        resume: UUID?,
        latest: @escaping () -> Void,
    ) -> Self {
        .init(
            session: session,
            source: display.progressSource(id, association: association, root: true),
            navigationID: display.reader.navigationID,
            location: display.progressSource(
                id,
                association: association,
                section: display.section,
            ),
            folded: { page in
                guard display.reader.page.id == page, !display.showingChanges else { return nil }
                return display.reader.rows.reduce(0) { $0 + $1.omitted.count }
            },
            jump: display.resume,
            resume: resume,
            latest: latest,
        )
    }
}
