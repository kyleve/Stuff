import Foundation
import MrReviewAPI

/// TextKit selects UTF-16 in the rendered paragraph. Markdown positions refer to
/// the line-normalized input, while Git evidence addresses the original bytes.
struct ProseMapping {
    let source: String
    let text: AttributedString
    private let normalized: String
    private let removedReturns: [Int]

    init(_ source: String) {
        self.source = source
        normalized = source.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        text = inlineMarkdown(normalized)
        var returns: [Int] = []
        if source.utf16.count != normalized.utf16.count {
            var previous: UInt16?
            for (index, unit) in source.utf16.enumerated() {
                if previous == 13, unit == 10 {
                    returns.append(index - 1)
                }
                previous = unit
            }
        }
        removedReturns = returns
    }

    /// A soft wrap and a space occupy one UTF-16 unit each. Keep the parsed
    /// runs and the saved quote on their original bytes, even across CRLF.
    var displayText: String {
        guard normalized.contains("\n") else { return String(text.characters) }
        let lines = text.characters.split(separator: "\n", omittingEmptySubsequences: false)
        var result = ""
        for (index, line) in lines.enumerated() {
            result.append(contentsOf: line)
            guard index + 1 < lines.count else { break }
            // The inline parser consumes the backslash of an explicit break
            // and tags the LF. It leaves two trailing spaces in the text.
            let intent = text.runs[line.endIndex].inlinePresentationIntent
            let hard = intent?.contains(.lineBreak) == true || line.suffix(2).elementsEqual("  ")
            let blank = line.allSatisfy(\.isWhitespace) || lines[index + 1]
                .allSatisfy(\.isWhitespace)
            result.append(hard || blank ? "\n" : " ")
        }
        return result
    }

    private func originalOffset(_ offset: Int) -> Int {
        var result = offset
        for index in removedReturns {
            if index >= result {
                break
            }
            result += 1
        }
        return result
    }

    private func normalizedOffset(_ offset: Int) -> Int {
        offset - removedReturns.prefix { $0 < offset }.count
    }

    private struct Run {
        let display: NSRange
        let markdown: NSRange?
    }

    private var runs: [Run] {
        text.runs.map { run in
            let display = NSRange(run.range, in: text)
            // Foundation can report only the first scalar. Verify the whole
            // run byte for byte before treating a partial range as exact.
            if let position = run.markdownSourcePosition,
               let start = NSRange(position, in: normalized)?.location
            {
                let original = NSRange(location: start, length: display.length)
                if let range = Range(original, in: normalized),
                   normalized[range].utf8.elementsEqual(String(text[run.range].characters).utf8)
                {
                    return Run(display: display, markdown: original)
                }
            }
            return Run(display: display, markdown: nil)
        }
    }

    /// Foundation can round an invalid UTF-16 boundary into a nearby scalar.
    /// Never save words the reviewer did not actually select.
    private func completeCharacters(
        _ range: NSRange,
        in displayed: String,
    ) -> Range<String.Index>? {
        let value = displayed as NSString
        guard range.location >= 0, range.length > 0, range.location <= value.length,
              range.length <= value.length - range.location,
              value.rangeOfComposedCharacterSequences(for: range) == range else { return nil }
        return Range(range, in: displayed)
    }

    func sourceRanges(for selection: NSRange) -> [NSRange]? {
        guard completeCharacters(selection, in: String(text.characters)) != nil else { return nil }
        var result: [NSRange] = []
        var mapped = 0
        for run in runs {
            let overlap = NSIntersectionRange(run.display, selection)
            guard overlap.length > 0 else { continue }
            guard let original = run.markdown else { return nil }
            let offset = original.location + overlap.location - run.display.location
            let lower = originalOffset(offset)
            let upper = originalOffset(offset + overlap.length)
            guard lower >= (result.last?.upperBound ?? 0) else { return nil }
            result.append(NSRange(lower ..< upper))
            mapped += overlap.length
        }
        return mapped == selection.length ? result : nil
    }

    func selection(_ range: NSRange) -> ProseSelection? {
        let displayed = String(text.characters)
        guard let selected = completeCharacters(range, in: displayed) else { return nil }
        let quote = String(displayed[selected])
        let paragraph = ProseSelection(quote: quote, spans: [])
        guard let originals = sourceRanges(for: range) else { return paragraph }
        var spans: [SourceSpan] = []
        for original in originals {
            guard let slice = Range(original, in: source) else { return paragraph }
            let start = source.utf8.distance(from: source.startIndex, to: slice.lowerBound)
            spans.append(SourceSpan(start: start, end: start + source[slice].utf8.count))
        }
        return ProseSelection(quote: quote, spans: spans)
    }

    /// Locate saved words only when rendering can reproduce their exact
    /// spans. A repeated quote or a paragraph attachment cannot identify them.
    func displayedRange(for saved: ProseSelection) -> NSRange? {
        guard let first = saved.spans.first, first.start >= 0,
              let index = source.utf8.index(
                  source.startIndex,
                  offsetBy: first.start,
                  limitedBy: source.endIndex,
              ),
              let boundary = index.samePosition(in: source) else { return nil }
        let start = normalizedOffset(boundary.utf16Offset(in: source))
        guard let run = runs.first(where: { $0.markdown?.contains(start) == true }),
              let original = run.markdown else { return nil }
        let result = NSRange(
            location: run.display.location + start - original.location,
            length: saved.quote.utf16.count,
        )
        guard let mapped = selection(result), mapped.spans == saved.spans,
              mapped.quote.utf8.elementsEqual(saved.quote.utf8) else { return nil }
        return result
    }
}

struct ProseSelection: Hashable {
    let quote: String
    /// Empty spans require an explicit paragraph choice.
    let spans: [SourceSpan]
}
