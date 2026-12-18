import MrReviewAPI
import MrReviewCore
import SwiftUI

extension EnvironmentValues {
    @Entry var reviewSyntax: ReviewSyntax?
}

/// Keep the two sides independent. An unchanged line can be inside a
/// multiline string on just one side, and renames can change the language.
struct SyntaxLines: Sendable {
    private let old: [Int: [SyntaxRun]]
    private let new: [Int: [SyntaxRun]]

    init(_ patch: SyntaxPatch) {
        old = Dictionary(grouping: patch.old, by: \.line)
        new = Dictionary(grouping: patch.new, by: \.line)
    }

    subscript(_ side: PullSide, _ number: Int) -> [SyntaxRun] {
        (side == .old ? old[number] : new[number]) ?? []
    }

    @concurrent static func prepare(_ patch: SyntaxPatch) async -> Self {
        Self(patch)
    }
}

struct ReviewSyntax: Sendable {
    let generation: UUID
    let loadSnippet: @MainActor @Sendable (String, String) async -> [SyntaxRun]?
    let loadLines: @MainActor @Sendable (PullRead, Int) async -> SyntaxLines?

    @MainActor func snippet(_ source: String, language: String) async -> [SyntaxRun]? {
        await loadSnippet(source, language)
    }

    @MainActor func lines(_ read: PullRead, context: Int) async -> SyntaxLines? {
        await loadLines(read, context)
    }
}

@MainActor
extension ReviewSyntax {
    init(_ session: ReviewSession) {
        let epoch = session.generation
        self.init(generation: epoch, loadSnippet: { source, language in
            try? await session.snippetSyntax(source, language: language, generation: epoch)
        }, loadLines: { read, context in
            guard epoch == session.generation,
                  let patch = try? await session.pullSyntax(read, context: context),
                  !Task.isCancelled else { return nil }
            let lines = await SyntaxLines.prepare(patch)
            guard epoch == session.generation, !Task.isCancelled else { return nil }
            return lines
        })
    }
}

extension PullFile {
    var supportsSyntax: Bool {
        [old, new].contains { blob in
            guard let blob, blob.mode == "100644" || blob.mode == "100755" else { return false }
            return SyntaxLanguage.file(blob.path) != nil
        }
    }
}
