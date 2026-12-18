import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import Testing

@MainActor
struct SyntaxTextTests {
    @Test func onlyValidUTF8SpansColorTheOriginalText() {
        let source = "☕️ let x = 1\r\ncafe\u{301} = 2\n"
        let runs: [SyntaxRun] = [
            .init(line: 40, start: 0, length: 3, kind: .keyword),
            .init(line: 41, start: 1, length: 2, kind: .string),
            .init(line: 41, start: 7, length: 3, kind: .keyword),
            .init(line: 41, start: 8, length: 2, kind: .type),
            .init(line: 41, start: .max, length: 1, kind: .string),
            .init(line: 42, start: 0, length: 4, kind: .function),
            .init(line: 42, start: 9, length: 1, kind: .literal),
            .init(line: 42, start: 9, length: .max, kind: .type),
            .init(line: .max, start: 0, length: 1, kind: .keyword),
        ]
        let styled = SyntaxText.attributed(source, runs: runs, palette: .init(), firstLine: 41)
        #expect(String(styled.characters).utf8.elementsEqual(source.utf8))
        let colored = styled.runs.filter { $0.foregroundColor != nil }
        #expect(colored.map { String(styled[$0.range].characters) } == ["let", "2"])
    }

    @Test(.timeLimit(
        .minutes(1),
    )) func visibleFileLoadsOnceAndIgnoresAnOlderContext() async throws {
        let reader = SyntaxExample.reader()
        let section = try #require(reader.sections.first)
        let loads = VisibleSyntax()
        defer { loads.cancel() }
        let requests = AsyncStream<Int>.makeStream()
        var next = requests.stream.makeAsyncIterator()
        var suspended: CheckedContinuation<Void, Never>?
        let syntax = ReviewSyntax(
            generation: UUID(),
            loadSnippet: { _, _ in nil },
            loadLines: { _, context in
                if context == 3 {
                    // Model a transport that finishes even after cancellation.
                    await withCheckedContinuation { continuation in
                        suspended = continuation
                        requests.continuation.yield(context)
                    }
                    requests.continuation.finish()
                    return SyntaxLines(.init(old: [], new: []))
                }
                requests.continuation.yield(context)
                return SyntaxLines(.init(old: [], new: SyntaxExample.runs))
            },
        )
        for _ in 0 ..< 3 {
            loads.update([0], reader: reader, syntax: syntax)
        }
        #expect(await next.next() == 3)
        section.context = 6
        loads.update([0], reader: reader, syntax: syntax)
        #expect(await next.next() == 6)
        let late = try #require(suspended)
        late.resume()
        #expect(await next.next() == nil)
        #expect(section.syntax?[.new, 1].first?.kind == .keyword)
        #expect(section.patch == SyntaxExample.patch)
    }

    @Test func contextLinesCanHaveDifferentGrammarsOnEachSide() {
        let colors = SyntaxLines(.init(
            old: [.init(line: 3, start: 0, length: 3, kind: .comment)],
            new: [.init(line: 4, start: 0, length: 3, kind: .keyword)],
        ))
        #expect(colors[.old, 3].first?.kind == .comment)
        #expect(colors[.new, 4].first?.kind == .keyword)
        #expect(colors[.new, 3].isEmpty)
        #expect(colors[.old, 4].isEmpty)
    }
}
