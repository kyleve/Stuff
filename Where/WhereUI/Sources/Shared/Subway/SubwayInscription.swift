import Foundation

/// Station Type's IND typesetting in tile units. Keep the original name for
/// native text when even one character has no cut, including accented letters.
nonisolated struct SubwayInscription {
    static let capHeight: CGFloat = 15
    let letters: [Letter]
    let width: CGFloat
    let height: CGFloat

    /// Six tiles of breathing room at each end, as in the IND station tablets.
    var tabletWidth: CGFloat {
        width + 12
    }

    /// Reserve five courses above and below the name at the nominal tile size.
    func titleHeight(at pitch: CGFloat) -> CGFloat {
        (height + 10) * pitch
    }

    struct Letter {
        let origin: CGPoint
        let glyph: INDGlyph
    }

    private init(letters: [Letter], width: CGFloat, height: CGFloat) {
        self.letters = letters
        self.width = width
        self.height = height
    }

    init?(_ name: String) {
        let text = name.uppercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "–", with: "-")
        guard !text.isEmpty else { return nil }
        var line: [Letter] = []
        var advance: CGFloat = 0
        for (index, character) in text.enumerated() {
            let seed = 7319 + 1337 * index + Int(character.utf16.first!)
            guard let glyph = INDGlyph(character, seed: UInt32(truncatingIfNeeded: seed)) else {
                return nil
            }
            if index > 0 {
                advance += 2
            }
            line.append(Letter(origin: CGPoint(x: advance, y: 0), glyph: glyph))
            advance += glyph.width
        }
        self.init(letters: line, width: advance, height: Self.capHeight)
    }

    /// As in SubwayMosaic/src/lines.ts, split at the space nearest the visual
    /// midpoint. Measuring the cuts accounts for narrow I's and wide W's.
    func balanced() -> Self? {
        func distance(_ index: Int) -> CGFloat {
            let letter = letters[index]
            return abs(letter.origin.x + letter.glyph.width / 2 - width / 2)
        }
        let spaces = letters.indices.dropFirst().dropLast()
            .filter { letters[$0].glyph.pieces.isEmpty }
        guard let split = spaces.min(by: { distance($0) < distance($1) }) else { return nil }
        let firstEnd = letters[split - 1].origin.x + letters[split - 1].glyph.width
        let start = letters[split + 1].origin.x
        let secondWidth = width - start
        let longest = max(firstEnd, secondWidth)
        let baseline = Self.capHeight + 4
        var lines: [Letter] = []
        for (index, letter) in letters.enumerated() where index != split {
            let first = index < split
            let indent = ((longest - (first ? firstEnd : secondWidth)) / 2).rounded()
            let x = letter.origin.x - (first ? 0 : start) + indent
            lines.append(Letter(
                origin: CGPoint(x: x, y: first ? 0 : baseline),
                glyph: letter.glyph,
            ))
        }
        return Self(letters: lines, width: longest, height: baseline + Self.capHeight)
    }
}
