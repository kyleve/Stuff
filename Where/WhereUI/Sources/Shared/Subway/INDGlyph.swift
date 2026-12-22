import CoreGraphics

/// A Station Type IND capital is fifteen courses tall. Keep its cuts in tile
/// units so the letter and the surrounding field can share one grid.
nonisolated struct INDGlyph {
    let width: CGFloat
    let pieces: [[CGPoint]]

    /// An unsupported letter must let the caller fall back to the full native
    /// name. A space, on the other hand, advances the line without laying tile.
    init?(_ character: Character, seed: UInt32) {
        var cutter = Cutter(seed: seed)
        guard let advance = cutter.draw(character) else { return nil }
        width = advance
        pieces = cutter.pieces
    }
}

/// Port of SubwayMosaic/src/ind.ts. Each cut spans the two edges of a
/// stroke, packed as (x, y, u, v) to interpolate both endpoints together.
private nonisolated struct Cutter {
    var seed: UInt32
    var pieces: [[CGPoint]] = []

    private mutating func block(_ x: Double, _ y: Double, _ width: Int, _ height: Int) {
        for row in 0 ..< height {
            for column in 0 ..< width {
                let left = x + Double(column)
                let top = y + Double(row)
                pieces.append([
                    CGPoint(x: left, y: top),
                    CGPoint(x: left + 1, y: top),
                    CGPoint(x: left + 1, y: top + 1),
                    CGPoint(x: left, y: top + 1),
                ])
            }
        }
    }

    private static func across(_ cut: SIMD4<Double>, _ t: Double) -> CGPoint {
        CGPoint(x: cut.x + (cut.z - cut.x) * t, y: cut.y + (cut.w - cut.y) * t)
    }

    /// Reuse each cut as the start of the next course. This keeps neighboring
    /// edges together even when a bend squeezes one side into wedges.
    private mutating func band(_ count: Int, lanes: Int = 3, cut: (Double) -> SIMD4<Double>) {
        var previous = cut(0)
        for index in 1 ... count {
            var t = 1.0
            if index < count {
                // Match the seeded hand-cut variation in SubwayMosaic/src/geometry.ts.
                seed = seed &* 1_664_525 &+ 1_013_904_223
                let roll = Double(seed) / 4_294_967_296
                t = (Double(index) + (roll - 0.5) * 0.13) / Double(count)
            }
            let next = cut(t)
            for lane in 0 ..< lanes {
                let a = Double(lane) / Double(lanes)
                let b = Double(lane + 1) / Double(lanes)
                pieces.append([
                    Self.across(previous, a),
                    Self.across(next, a),
                    Self.across(next, b),
                    Self.across(previous, b),
                ])
            }
            previous = next
        }
    }

    private mutating func diagonal(_ start: SIMD4<Double>, _ end: SIMD4<Double>, _ lanes: Int = 3) {
        let a = Self.across(start, 0.5)
        let b = Self.across(end, 0.5)
        let dx = Double(b.x - a.x)
        let dy = Double(b.y - a.y)
        let length = hypot(dx, dy)

        // Keep the ends flush with the baseline and cap. Turn intermediate
        // joints toward the normal so they run across the stroke.
        func skew(_ cut: SIMD4<Double>) -> Double {
            ((cut.z - cut.x) * dx + (cut.w - cut.y) * dy) / (2 * length * length)
        }
        let first = skew(start)
        let last = skew(end)
        band(Int(length.rounded()), lanes: lanes) { t in
            let limit = min(t, 1 - t) * 0.65
            let offset = max(-limit, min(limit, first * (1 - t) + last * t))
            let amounts = SIMD4(t + offset, t + offset, t - offset, t - offset)
            return start + (end - start) * amounts
        }
    }

    private mutating func chevron(up: Bool) {
        for side in [-1.0, 1.0] {
            func x(_ offset: Double) -> Double {
                6.5 + side * offset
            }
            func y(_ height: Double) -> Double {
                up ? height : 15 - height
            }
            band(14) { t in
                let outer = t * 15
                let inner = outer + (1 - t) * (2.1 - t)
                return SIMD4(
                    x(0.65 + 0.39 * outer),
                    y(outer),
                    x(max(0, 0.39 * (inner - 6.2))),
                    y(inner),
                )
            }
        }
        pieces.append([
            CGPoint(x: 5.85, y: up ? 0 : 15),
            CGPoint(x: 7.15, y: up ? 0 : 15),
            CGPoint(x: 6.5, y: up ? 2.1 : 12.9),
        ])
    }

    private mutating func arc(
        _ x: Double,
        _ y: Double,
        _ radius: Double,
        _ from: Double,
        _ to: Double,
    ) {
        let radians = Double.pi / 180
        let length = abs(to - from) * radians * (radius - 1.5)
        band(Int(length.rounded())) { t in
            let angle = (from + (to - from) * t) * radians
            let dx = cos(angle)
            let dy = sin(angle)
            return SIMD4(
                x + radius * dx,
                y + radius * dy,
                x + (radius - 3) * dx,
                y + (radius - 3) * dy,
            )
        }
    }

    private mutating func bend(
        _ count: Int,
        _ a: SIMD4<Double>,
        _ b: SIMD4<Double>,
        _ c: SIMD4<Double>,
        _ d: SIMD4<Double>,
    ) {
        band(count) { t in
            let s = 1 - t
            let first = a * (s * s * s) + b * (3 * s * s * t)
            let last = c * (3 * s * t * t) + d * (t * t * t)
            return first + last
        }
    }

    private mutating func bowl(_ top: Double, _ bottom: Double, _ x: Int = 6) {
        let radius = (bottom - top) / 2
        block(3, top, x - 3, 3)
        arc(Double(x), top + radius, radius, -90, 90)
        block(3, bottom - 3, x - 3, 3)
    }

    private mutating func roundLetter() {
        arc(6, 6, 6, 180, 360)
        block(0, 6, 3, 3)
        block(9, 6, 3, 3)
        arc(6, 9, 6, 0, 180)
    }

    mutating func draw(_ character: Character) -> CGFloat? {
        switch character {
            case "A":
                chevron(up: true)
                block(4, 10, 5, 3)
                return 13
            case "B":
                block(0, 0, 3, 15)
                bowl(0, 9, 5)
                bowl(6, 15)
                return 11
            case "C", "G":
                arc(6, 6, 6, 180, 335)
                block(0, 6, 3, 3)
                if character == "C" {
                    arc(6, 9, 6, 25, 180)
                } else {
                    arc(6, 9, 6, 0, 180)
                    block(6, 6, 6, 3)
                }
                return 12
            case "D":
                block(0, 0, 3, 15)
                block(3, 0, 3, 3)
                arc(6, 6, 6, -90, 0)
                block(9, 6, 3, 3)
                arc(6, 9, 6, 0, 90)
                block(3, 12, 3, 3)
                return 12
            case "E", "F":
                block(0, 0, 3, 15)
                block(3, 0, 7, 3)
                block(3, 6, 5, 3)
                if character == "E" {
                    block(3, 12, 7, 3)
                }
                return 10
            case "H":
                block(0, 0, 3, 15)
                block(3, 6, 6, 3)
                block(9, 0, 3, 15)
                return 12
            case "I":
                block(0, 0, 3, 15)
                return 3
            case "J":
                block(7, 0, 3, 10)
                arc(5, 10, 5, 0, 165)
                return 10
            case "K":
                block(0, 0, 3, 15)
                diagonal(.init(8, 0, 12, 0), .init(3, 6, 3, 10.5))
                diagonal(.init(4, 8, 6.6, 6), .init(8.4, 15, 12.3, 15))
                return 12
            case "L":
                block(0, 0, 3, 15)
                block(3, 12, 7, 3)
                return 10
            case "M":
                diagonal(.init(0, 0, 3, 0), .init(7.5, 13, 7.5, 7.3))
                diagonal(.init(15, 0, 12, 0), .init(7.5, 13, 7.5, 7.3))
                block(0, 0, 3, 15)
                block(12, 0, 3, 15)
                return 15
            case "N":
                diagonal(.init(2, 4, 3, 0), .init(9, 15, 10, 11))
                block(0, 0, 3, 15)
                block(9, 0, 3, 15)
                return 12
            case "O", "Q":
                roundLetter()
                if character == "Q" {
                    diagonal(.init(5, 10, 8.6, 10), .init(9, 16, 12.6, 16))
                }
                return 12
            case "P", "R":
                block(0, 0, 3, 15)
                if character == "R" {
                    diagonal(.init(4, 9, 7.5, 9), .init(8, 15, 11.5, 15))
                }
                bowl(0, 10)
                return character == "P" ? 11 : 12
            case "S":
                bend(
                    9,
                    .init(10, 1.6, 8.5, 4.1),
                    .init(5.1, -1.5, 5.9, 2.3),
                    .init(0.5, 0.3, 3.5, 2.8),
                    .init(0.5, 4.2, 3.5, 4.2),
                )
                bend(
                    10,
                    .init(0.5, 4.2, 3.5, 4.2),
                    .init(0.5, 9.2, 3.5, 5.7),
                    .init(8, 9.1, 11, 5.8),
                    .init(8, 10.6, 11, 10.6),
                )
                bend(
                    10,
                    .init(8, 10.6, 11, 10.6),
                    .init(8, 12.2, 11, 14.5),
                    .init(5.9, 12.8, 5.9, 17.1),
                    .init(1.7, 9.8, 0, 12.4),
                )
                return 11
            case "T":
                block(0, 0, 11, 3)
                block(4, 3, 3, 12)
                return 11
            case "U":
                block(0, 0, 3, 9)
                block(9, 0, 3, 9)
                arc(6, 9, 6, 0, 180)
                return 12
            case "V":
                chevron(up: false)
                return 13
            case "W":
                for direction in [-1.0, 1.0] {
                    func x(_ offset: Double) -> Double {
                        8 + direction * offset
                    }
                    diagonal(.init(x(8), 0, x(5.1), 0), .init(x(4.5), 15, x(4), 7.7))
                    diagonal(.init(x(0.5), 0, 8, 7.3), .init(x(4), 7.7, x(3.5), 15))
                    block(x(4) - 0.5, 12, 1, 3)
                    pieces.append([
                        CGPoint(x: x(4.5), y: 12),
                        CGPoint(x: x(3.5), y: 12),
                        CGPoint(x: x(4), y: 7.7),
                    ])
                }
                block(7.5, 0, 1, 3)
                pieces.append([CGPoint(x: 7.5, y: 3), CGPoint(x: 8.5, y: 3), CGPoint(x: 8, y: 7.3)])
                return 16
            case "X":
                diagonal(.init(8.4, 0, 12, 0), .init(0, 15, 3.6, 15))
                diagonal(.init(0, 0, 3.6, 0), .init(8.4, 15, 12, 15))
                return 12
            case "Y":
                diagonal(.init(0, 0, 3.5, 0), .init(5, 9, 8, 9))
                diagonal(.init(13, 0, 9.5, 0), .init(8, 9, 5, 9))
                block(5, 9, 3, 6)
                return 13
            case "Z":
                block(0, 0, 11, 3)
                block(0, 12, 11, 3)
                diagonal(.init(7.3, 3, 11, 3), .init(0, 12, 3.7, 12))
                return 11
            case "0":
                roundLetter()
                return 12
            case "1":
                block(3, 0, 3, 15)
                diagonal(.init(0, 2.4, 1.6, 4.6), .init(3, 0, 3, 3.6))
                return 6
            case "2":
                bend(
                    10,
                    .init(0, 2, 1.9, 4.4),
                    .init(4.8, -1.8, 4.6, 2.1),
                    .init(10, 0.4, 7, 3),
                    .init(10, 4.3, 7, 4.3),
                )
                bend(
                    10,
                    .init(10, 4.3, 7, 4.3),
                    .init(10, 8.8, 7, 6.1),
                    .init(3, 8.9, 0, 6.5),
                    .init(3, 11.5, 0, 11.5),
                )
                block(0, 11, 3, 1)
                block(0, 12, 10, 3)
                return 10
            case "3":
                bend(
                    8,
                    .init(0.7, 1.6, 2.4, 4),
                    .init(4.8, -1.3, 4.4, 2.5),
                    .init(9.5, 0, 6.5, 2.8),
                    .init(9.5, 4.5, 6.5, 4.5),
                )
                arc(5, 4.5, 4.5, 0, 90)
                arc(5, 10.5, 4.5, -90, 0)
                bend(
                    9,
                    .init(9.5, 10.5, 6.5, 10.5),
                    .init(9.5, 15.2, 6.5, 12.4),
                    .init(4.1, 16.6, 4.3, 12.2),
                    .init(0, 13, 1.9, 10.6),
                )
                return 10
            case "4":
                block(8, 0, 3, 9)
                diagonal(.init(8, 0, 8, 4.8), .init(0, 9, 4.2, 9))
                block(0, 9, 13, 3)
                block(8, 12, 3, 3)
                return 13
            case "5":
                block(1, 0, 9, 3)
                block(1, 3, 3, 5)
                block(4, 5, 1, 3)
                arc(5, 10, 5, -90, 90)
                bend(
                    5,
                    .init(5, 15, 5, 12),
                    .init(3, 15, 4, 12),
                    .init(1.3, 14.2, 3, 11.8),
                    .init(0, 13, 2, 10.7),
                )
                return 10
            case "6", "9":
                arc(5.5, 10, 5, -145, 180)
                bend(
                    6,
                    .init(0.5, 10, 3.5, 10),
                    .init(0, 7, 3, 7),
                    .init(0.2, 5, 3, 5.5),
                    .init(1, 3.6, 3.7, 4.9),
                )
                bend(
                    10,
                    .init(1, 3.6, 3.7, 4.9),
                    .init(2.7, -0.3, 4.4, 2.8),
                    .init(7.8, -1.2, 6.2, 2),
                    .init(11, 2.1, 9, 4.4),
                )
                if character == "9" {
                    pieces = pieces.map { polygon in
                        polygon.map { CGPoint(x: 11 - $0.x, y: 15 - $0.y) }
                    }
                }
                return 11
            case "7":
                block(0, 0, 11, 3)
                diagonal(.init(7.6, 3, 11, 3), .init(1.4, 15, 4.8, 15))
                return 11
            case "8":
                arc(5, 4.5, 4.5, 0, 360)
                arc(5, 10, 5, 0, 360)
                return 10
            case "&":
                arc(5.4, 4.1, 4.1, 140, 385)
                bend(
                    7,
                    .init(9.12, 5.83, 6.4, 4.56),
                    .init(8.1, 8, 5.8, 5.9),
                    .init(3, 8.8, 0, 6.4),
                    .init(3, 10.5, 0, 10.5),
                )
                bend(
                    12,
                    .init(3, 10.5, 0, 10.5),
                    .init(3, 13.4, 0, 17),
                    .init(9.3, 12, 11, 16.6),
                    .init(10.3, 7.6, 13.2, 8.3),
                )
                diagonal(.init(2.25, 6.74, 4.56, 4.81), .init(10, 15, 14.1, 15))
                return 14
            case "!":
                block(0, 0, 3, 10)
                block(0, 12, 3, 3)
                return 3
            case "/":
                diagonal(.init(6, 0, 9, 0), .init(0, 15, 3, 15))
                return 9
            case "-":
                block(0, 7, 6, 2)
                return 6
            case "'":
                diagonal(.init(1, 0, 3, 0), .init(0, 4, 2, 4), 2)
                return 3
            case ",":
                diagonal(.init(1, 13, 3, 13), .init(0, 17, 2, 17), 2)
                return 3
            case "·":
                block(0, 7, 2, 2)
                return 2
            case ".":
                block(0, 13, 2, 2)
                return 2
            case " ":
                return 5
            default:
                return nil
        }
    }
}
