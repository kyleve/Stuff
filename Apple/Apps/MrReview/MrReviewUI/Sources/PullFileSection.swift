import Foundation
import MrReviewAPI
import Observation

/// File-local state for one immutable comparison. Loading context for this file
/// must not rebuild another file or invalidate its line controls.
@MainActor @Observable
final class PullFileSection: Identifiable {
    let file: PullFile
    nonisolated var id: String {
        file.id
    }

    var entries: [PullReader.Entry] = []
    private(set) var patch: PullPatch?
    private(set) var lineNumberSample = "1"
    var projection: PullProjection?
    var syntax: SyntaxLines?
    private(set) var prose: PullProse?
    // An image placeholder can scroll away before the image is decoded.
    // Only the collection reads these flags, when sampling the leading row.
    @ObservationIgnored var snapshotReady = false
    @ObservationIgnored var pendingFigures = Set<String>()
    var document: PullMarkdown? {
        didSet {
            pendingFigures = Set(document?.page.blocks.compactMap {
                $0.kind == .figure || $0.kind == .diagram ? $0.id : nil
            } ?? [])
            documentPositions = document.map { DocumentPositions($0.page, side: documentSide) }
        }
    }

    private(set) var documentPositions: DocumentPositions?
    var documentIssue: String?
    var documentRequest = UUID()
    var documentSide: PullSide {
        file.new == nil ? .old : .new
    }

    var mode = PullReadingMode.changes
    var source: Bool {
        get { mode == .source }
        set { mode = newValue ? .source : .changes }
    }

    var decision: PullRuleResult?
    var ruleFailure: String?
    var issue: String?
    var context = 3
    var request: UUID?

    init(file: PullFile) {
        self.file = file
    }

    func display(_ patch: PullPatch, prose: PullProse?) {
        syntax = nil
        self.patch = patch
        self.prose = prose
        // Every row measures the same monospaced digits, including lines hidden by folds.
        lineNumberSample = String(patch.lines.reduce(1) { max($0, $1.old ?? 0, $1.new ?? 0) })
    }
}

extension PullReader {
    func canReviewByScrolling(_ section: PullFileSection) -> Bool {
        let file = section.id
        guard !only, !isHidden(file), !hidesArchive(file), !rulesPending(file),
              section.ruleFailure == nil, section.request == nil,
              section.issue == nil else { return false }
        if section.file.isImage {
            return section.snapshotReady
        }
        if readsDocument(file) {
            // Figures farther down the page load lazily. Start tracking now
            // and require their decoded images when the last block passes.
            return section.document?.page.blocks.isEmpty == false && section.documentIssue == nil
        }
        return section.patch?.issue == nil && section.projection?.rows.isEmpty == false &&
            section.projection?.hasFolds == false
    }
}
