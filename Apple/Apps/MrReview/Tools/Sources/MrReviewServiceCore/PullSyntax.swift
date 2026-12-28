import Foundation
import MrReviewAPI

private struct SyntaxInput: Sendable {
    let bytes: Data
    let language: String

    init?(_ blob: PullBlob?, git: PullGit) throws {
        guard let blob, blob.mode == "100644" || blob.mode == "100755",
              blob.rawPath.elementsEqual(blob.path.utf8),
              let language = SyntaxLanguage.file(blob.path) else { return nil }
        let data = try git.bytes(blob.oid, limit: PullGit.maxTextBytes)
        guard data.count <= SyntaxCache.fileLimit else { return nil }
        self.language = language
        bytes = data
    }
}

private struct PatchInputs: Sendable {
    let old: SyntaxInput?
    let new: SyntaxInput?
    let lines: [PullLine]
}

extension Library {
    /// Only an explicit display read asks for color. A cold grammar must not
    /// block the patch, Git queue, review rules or progress calculations.
    func pullSyntax(_ target: PullRead, context: Int, token: String) async throws -> SyntaxPatch {
        let source = try pullSource(id: target.id, token: token)
        guard source.registration == target.registration else { throw Access.stale }
        let input = try await checkedPull(target.id, source, token) { files in
            let pin = try files.read(target.comparison, id: target.id)
            let patch = try files.patch(pin, target: target, context: context)
            guard patch.issue == nil else { throw Access.unsupported }
            return try PatchInputs(
                old: SyntaxInput(patch.file.old, git: files.git),
                new: SyntaxInput(patch.file.new, git: files.git),
                lines: patch.lines,
            )
        }
        async let old = syntax.spans(input.old)
        async let new = syntax.spans(input.new)
        let result = try await SyntaxPatch(old: old, new: new).displayed(in: input.lines)
        guard try await verifyPullAccess(id: target.id, token: token) == source
        else { throw Access.stale }
        try Task.checkCancellation()
        return result
    }

    /// Fenced code is already visible on the paired device. It has no authority
    /// to look up files, install grammars, run commands or choose a Git target.
    func snippetSyntax(_ hint: String, source: String, token: String) async throws -> [SyntaxRun] {
        let grant = try authorize(token)
        guard source.utf8.count <= 64 * 1024, let language = SyntaxLanguage.grammar(hint)
        else { throw Access.unsupported }
        let spans = try await syntax.highlight(Data(source.utf8), language: language)
        guard try authorize(token).id == grant.id else { throw Access.stale }
        try Task.checkCancellation()
        return spans
    }
}

extension SyntaxCache {
    fileprivate func spans(_ input: SyntaxInput?) async throws -> [SyntaxRun] {
        guard let input else { return [] }
        return try await highlight(input.bytes, language: input.language)
    }
}
