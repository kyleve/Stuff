import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

struct SyntaxRendererTests {
    @Test func warmWorkerKeepsSeparateGrammarStateAndByteCoordinates() async throws {
        let renderer = SyntaxRenderer()
        let old = try #require(await renderer.highlight("/*\nlet x = 0", language: "swift"))
        #expect(old.last == SyntaxRun(line: 2, start: 0, length: 9, kind: .comment))
        let new = try #require(await renderer.highlight(
            "let text = \"🌟\" // café",
            language: "swift",
        ))
        #expect(new == [
            SyntaxRun(line: 1, start: 0, length: 3, kind: .keyword),
            SyntaxRun(line: 1, start: 11, length: 6, kind: .string),
            SyntaxRun(line: 1, start: 18, length: 8, kind: .comment),
        ])
        #expect(await renderer.highlight("name", language: "swift") == [])
    }

    @Test func oneReplyCanSpanSeveralPipeReads() async throws {
        let renderer = SyntaxRenderer()
        let source = String(repeating: "let n = 42\r\n", count: 1000)
        let runs = try #require(await renderer.highlight(source, language: "swift"))
        #expect(runs.count == 2000)
        #expect(runs.last == SyntaxRun(line: 1000, start: 8, length: 2, kind: .literal))
    }

    @Test func aSkippedOrCancelledRequestDoesNotPoisonTheNextFile() async {
        let renderer = SyntaxRenderer()
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await renderer.highlight("let x = 3", language: "swift")
        }
        #expect(await cancelled.value == nil)
        #expect(await renderer.highlight("value", language: "../swift") == nil)
        #expect(await renderer
            .highlight(String(repeating: "a", count: 262_145), language: "swift") == nil)
        #expect(await renderer
            .highlight(String(repeating: "a", count: 8193), language: "swift") == nil)
        #expect(await renderer.highlight("true", language: "json") == [
            SyntaxRun(line: 1, start: 0, length: 4, kind: .literal),
        ])
    }
}
