import MrReviewAPI
import SwiftUI

extension MrReviewStylesheet {
    /// Reserve red and green for diff backgrounds. Only change foreground
    /// colors so a late response cannot move the reader or its gutter.
    struct Syntax: Equatable {
        private let keyword: UIColor
        private let type: UIColor
        private let function: UIColor
        private let literal: UIColor
        private let string: UIColor
        private let comment: UIColor
        private let attribute: UIColor

        init(dark: Bool = false) {
            func ink(_ light: Int, _ night: Int) -> UIColor {
                let value = dark ? night : light
                return UIColor(
                    red: CGFloat(value >> 16 & 255) / 255,
                    green: CGFloat(value >> 8 & 255) / 255,
                    blue: CGFloat(value & 255) / 255,
                    alpha: 1,
                )
            }
            keyword = ink(0x81257E, 0xF1ADF3)
            type = ink(0x046267, 0x7CDFDD)
            function = ink(0x6241A2, 0xC6B5FF)
            literal = ink(0x164F9D, 0x97CFFF)
            string = ink(0x805000, 0xF3C991)
            comment = ink(0x505D6B, 0xB3C2CE)
            attribute = ink(0x64531A, 0xE3D099)
        }

        func color(_ kind: SyntaxKind) -> UIColor {
            switch kind {
                case .keyword: keyword
                case .type: type
                case .function: function
                case .literal: literal
                case .string: string
                case .comment: comment
                case .attribute: attribute
            }
        }
    }
}

/// Always draw the original source. Invalid offsets, including ones inside
/// a composed character, never become selectable or replacement text.
struct SyntaxText: View {
    let source: String
    let runs: [SyntaxRun]
    var firstLine = 1
    @Environment(\.reviewStyle) private var style

    var body: Text {
        guard !runs.isEmpty else { return Text(verbatim: source) }
        return Text(Self.attributed(
            source,
            runs: runs,
            palette: style.syntax,
            firstLine: firstLine,
        ))
    }

    struct Span {
        let range: Range<String.Index>
        let kind: SyntaxKind
    }

    nonisolated static func ranges(
        _ source: String,
        runs: [SyntaxRun],
        firstLine: Int = 1,
    ) -> [Span] {
        guard !runs.isEmpty else { return [] }
        var result = [Span]()
        let bytes = source.utf8
        var number = firstLine
        var start = bytes.startIndex
        var end = bytes.firstIndex(of: 10) ?? bytes.endIndex
        var cursor = start
        for run in runs {
            guard run.line >= number, run.start >= 0, run.length > 0 else { continue }
            while number < run.line {
                guard end < bytes.endIndex else { return result }
                start = bytes.index(after: end)
                end = bytes[start...].firstIndex(of: 10) ?? bytes.endIndex
                number += 1
            }
            let size = bytes.distance(from: start, to: end)
            guard run.start <= size, run.length <= size - run.start else { continue }
            let lower = bytes.index(start, offsetBy: run.start)
            let upper = bytes.index(lower, offsetBy: run.length)
            guard lower >= cursor,
                  let from = String.Index(lower, within: source),
                  let to = String.Index(upper, within: source) else { continue }
            result.append(.init(range: from ..< to, kind: run.kind))
            cursor = upper
        }
        return result
    }

    nonisolated static func attributed(
        _ source: String,
        runs: [SyntaxRun],
        palette: MrReviewStylesheet.Syntax,
        firstLine: Int = 1,
    ) -> AttributedString {
        var text = AttributedString(source)
        for span in ranges(source, runs: runs, firstLine: firstLine) {
            guard let range = Range(span.range, in: text) else { continue }
            text[range].foregroundColor = Color(uiColor: palette.color(span.kind))
        }
        return text
    }
}
