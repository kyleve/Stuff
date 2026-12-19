import Foundation
import MrReviewAPI
import MrReviewDocuments
import Testing

@Test func onlyExplicitPlanListsAssociateARevision() throws {
    let revision = UUID().uuidString.lowercased()
    let list = """
    - Plan: Plans/example
    - Phase: 04a, 04aa, 05
    - Revision: \(revision)
    - Planning PR: #17
    """
    let body = PullDescription("""
    ~~~md
    ## Plan
    \(list)
    ~~~
    <!--
    ## Plan
    \(list)
    -->
    ## Plan
    \(list)

    Another proposal

    \(list.replacingOccurrences(of: "#17", with: "wrong"))

    Mixed valid and invalid phases

    \(list.replacingOccurrences(of: "04aa", with: "04A"))
    ## Testing
    \(list)
    """)
    #expect(body.references.count == 1)
    let reference = try #require(body.references.first)
    #expect(reference.phases == ["04a", "04aa", "05"])
    #expect(reference.revision == revision)
    #expect(reference.proposal == 17)
    #expect(body.invalidPlanLists)
}

@Test func focusPreservesBothSidesAndReportsUnplaceableReasons() {
    let before = String(repeating: "a", count: 40)
    let after = String(repeating: "b", count: 40)
    let file = PullFile(
        id: "file",
        status: "R",
        old: PullBlob(path: "old.md", mode: "100644", oid: before),
        new: PullBlob(path: "new.md", mode: "100644", oid: after),
        additions: 1,
        deletions: 1,
    )
    let diff = PullDiff(id: "diff", base: "base", mergeBase: before, head: after, files: [file])
    let root = "https://github.com/owner/Repo/blob"
    let description = PullDescription("""
    ## Review focus

    - Compare [before](\(root)/\(before)/old.md#L2) and [after](\(root)/\(after)/new.md?plain=1#read-me).
    - Inspect `new.md`
    - [Stale](\(root)/other/new.md#L2)
    - [Outside](\(root)/\(after)/new.md#L99)
    - [No edits](\(root)/\(after)/new.md#unchanged)
    - Explain the reason

    ## Testing
    - Ignored
    """)
    let results = description.focus(repository: "owner/Repo", diff: diff) { _, _ in
        Data("# Read me\nchanged\n# Unchanged\nsame".utf8)
    } patch: { file in
        PullPatch(
            file: file,
            lines: [PullLine(kind: .addition, old: nil, new: 2, text: "changed")],
            issue: nil,
        )
    }
    let last = PullDescription("## Review focus\n\n[Last](\(root)/\(after)/new.md#read-me)")
    let final = last
        .focus(repository: "owner/Repo", diff: diff) { _, _ in
            Data("# Read me\nchanged\n".utf8)
        } patch: { file in
            PullPatch(
                file: file,
                lines: [PullLine(kind: .addition, old: nil, new: 2, text: "changed")],
                issue: nil,
            )
        }
    #expect(final.first?.lines == 1 ... 2)
    #expect(results.count == 7)
    #expect(results[0].side == .old && results[0].lines == 2 ... 2)
    #expect(results[1].side == .new && results[1].lines == 1 ... 2)
    #expect(results[2].fileID == file.id && results[2].lines == nil)
    #expect(results.dropFirst(3).allSatisfy { $0.fileID == nil && $0.issue != nil })

    let wholeFiles = PullDescription("""
    ## Review focus

    - [Before](\(root)/\(before)/old.md) and [after](\(root)/\(after)/new.md?plain=1)
    - [Wrong side](\(root)/\(after)/old.md)
    - [Empty fragment](\(root)/\(after)/new.md#)
    - [Wrong repository](https://github.com/other/Repo/blob/\(after)/new.md)
    """).focus(repository: "owner/Repo", diff: diff) { _, _ in
        Issue.record("A file link should resolve without reading text.")
        return Data()
    } patch: { _ in throw CancellationError() }
    #expect(wholeFiles.count == 5)
    #expect(wholeFiles.compactMap(\.side) == [.old, .new])
    #expect(wholeFiles.prefix(2).allSatisfy { $0.fileID == file.id && $0.lines == nil })
    #expect(wholeFiles.dropFirst(2).allSatisfy { $0.fileID == nil && $0.issue != nil })
}

@Test func focusDeduplicatesOnlyByteIdenticalPaths() {
    let names = ["café.md", "cafe\u{301}.md"]
    let files = names.enumerated().map { index, path in
        PullFile(
            id: "file-\(index)",
            status: "A",
            old: nil,
            new: PullBlob(path: path, mode: "100644", oid: "blob"),
            additions: 1,
            deletions: 0,
        )
    }
    let diff = PullDiff(id: "diff", base: "base", mergeBase: "base", head: "head", files: files)
    let focus = PullDescription("""
    ## Review focus

    - Compare `\(names[0])`, `\(names[1])` and `\(names[0])`
    """).focus(repository: "owner/Repo", diff: diff) { _, _ in Data() }
        patch: { _ in throw CancellationError() }
    #expect(focus.compactMap(\.fileID) == files.map(\.id))
}

@Test func untrustedFocusCannotMultiplyTheDescriptionOrUnboundedGitReads() throws {
    let diff = PullDiff(id: "pin", base: "base", mergeBase: "base", head: "head", files: [])
    let body = "## Review focus\n\n" + String(repeating: "a/b ", count: 12000) + "\n\n" +
        (0 ..< 150).map { "dir/\($0)" }.joined(separator: " ")
    let focus = PullDescription(body).focus(
        repository: "a/b",
        diff: diff,
        contents: { _, _ in Data() },
        patch: { _ in throw CancellationError() },
    )
    #expect(focus.count == 65)
    #expect(focus.last?.issue?.contains("full description") == true)
    #expect(try JSONEncoder().encode(focus).count < 160_000)
}
