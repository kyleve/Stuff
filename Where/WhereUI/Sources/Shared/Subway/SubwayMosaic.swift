import CoreGraphics

/// The IND field, frame and station wall from SubwayMosaic/src/layout.ts.
/// Core Graphics draws the cuts directly so a card can scale without generating
/// a screen-sized pixel buffer or doing a distance transform during scrolling.
nonisolated struct SubwayMosaic {
    let context: CGContext

    func tablet(
        size: CGSize,
        grid: SubwayGrid,
        field: CGColor,
        letters: CGColor,
    ) {
        guard size.width > 0, size.height > 0 else { return }
        context.saveGState()
        defer { context.restoreGState() }
        let bounds = CGRect(origin: .zero, size: size)
        context.clip(to: bounds)
        context.setFillColor(field)
        context.fill(bounds)
        context.translateBy(x: grid.origin.x, y: grid.origin.y)
        context.scaleBy(x: grid.pitch, y: grid.pitch)
        context.setLineJoin(.round)
        context.setLineWidth(0.085)
        context.setStrokeColor(gray: 0.06, alpha: 0.68)
        var glaze = Glaze(seed: 156)
        let tiles = Courses()
        for row in 0 ..< grid.rows {
            for column in 0 ..< grid.columns {
                let x = CGFloat(column)
                let y = CGFloat(row)
                let path = tiles.path(for: &glaze)
                path.move(to: corner(x, y))
                path.addLine(to: corner(x + 1, y))
                path.addLine(to: corner(x + 1, y + 1))
                path.addLine(to: corner(x, y + 1))
                path.closeSubpath()
            }
        }
        tiles.paint(in: context)

        guard let inscription = grid.inscription else { return }
        let left = ((CGFloat(grid.columns) - inscription.width) / 2).rounded()
        let top = ((grid.titleRows - inscription.height) / 2).rounded()
        cuts(inscription, left: left, top: top, ink: letters)
    }

    func numerals(_ digits: SubwayInscription, in frame: CGRect, grid: SubwayGrid, ink: CGColor) {
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: grid.origin.x, y: grid.origin.y)
        context.scaleBy(x: grid.pitch, y: grid.pitch)
        // Keep the digits next to the localized unit when the title shrinks.
        let trailing = ((frame.maxX - grid.origin.x) / grid.pitch).rounded()
        let baseline = ((frame.maxY - grid.origin.y) / grid.pitch).rounded()
        cuts(digits, left: trailing - digits.width, top: baseline - digits.height, ink: ink)
    }

    private func cuts(_ inscription: SubwayInscription, left: CGFloat, top: CGFloat, ink: CGColor) {
        context.setLineJoin(.round)
        context.setLineWidth(0.085)
        // The diagonal in N overlaps the verticals. Paint each cut in
        // order so opposing windings cannot punch holes in a shared path.
        context.setStrokeColor(gray: 0.12, alpha: 0.52)
        context.setFillColor(ink)
        // Adding rows below the title must not change the glaze on the letters.
        var letterGlaze = Glaze(seed: 7319)
        for letter in inscription.letters {
            for piece in letter.glyph.pieces {
                for (index, point) in piece.enumerated() {
                    let vertex = corner(
                        left + letter.origin.x + point.x,
                        top + letter.origin.y + point.y,
                    )
                    if index == 0 {
                        context.move(to: vertex)
                    } else {
                        context.addLine(to: vertex)
                    }
                }
                context.closePath()
                context.setAlpha(0.9 + 0.1 * letterGlaze.roll())
                context.drawPath(using: .fillStroke)
            }
        }
    }

    /// A single band of larger squares. Fit the horizontal run corner to
    /// corner, then fit the sides between them without partial end pieces.
    func surround(size: CGSize, thickness: CGFloat, color: CGColor) {
        guard thickness > 0, min(size.width, size.height) > 2 * thickness else { return }
        var glaze = Glaze(seed: 156)
        let across = Int((size.width / thickness).rounded())
        let side = size.height - 2 * thickness
        let down = max(1, Int((side / thickness).rounded()))
        let width = size.width / CGFloat(across)
        let height = side / CGFloat(down)
        context.setFillColor(gray: 0.05, alpha: 1)
        context.fill(CGRect(origin: .zero, size: size))
        for y in [0, size.height - thickness] {
            for column in 0 ..< across {
                let rect = CGRect(x: CGFloat(column) * width, y: y, width: width, height: thickness)
                glazedTile(rect, color: color, glaze: &glaze, joint: 0.45)
            }
        }
        for x in [0, size.width - thickness] {
            for row in 0 ..< down {
                let y = thickness + CGFloat(row) * height
                let rect = CGRect(x: x, y: y, width: thickness, height: height)
                glazedTile(rect, color: color, glaze: &glaze, joint: 0.45)
            }
        }
    }

    /// Use the staggered two-to-one wall bond. Seeding by position keeps
    /// each tile's glaze in place when the available width changes.
    func wall(size: CGSize, height: CGFloat, color: CGColor, grout: CGColor) {
        guard size.width > 0, size.height > 0, height > 0 else { return }
        context.setFillColor(grout)
        context.fill(CGRect(origin: .zero, size: size))
        let width = 2 * height
        for row in 0 ..< Int(ceil(size.height / height)) {
            let start = row.isMultiple(of: 2) ? 0 : -height
            for x in stride(from: start, to: size.width, by: width) {
                let y = CGFloat(row) * height
                let rect = CGRect(x: x, y: y, width: width, height: height)
                var glaze = Glaze(seed: UInt32(truncatingIfNeeded: Int(x * 8191 + y * 63533)))
                glazedTile(rect, color: color, glaze: &glaze, joint: 0.95)
            }
        }
    }

    private func glazedTile(_ rect: CGRect, color: CGColor, glaze: inout Glaze, joint: CGFloat) {
        let face = rect.insetBy(dx: joint / 2, dy: joint / 2)
        context.setFillColor(color)
        context.fill(face)
        let shade = (glaze.roll() + glaze.roll() - 1) * 0.095
        context.setFillColor(gray: shade > 0 ? 1 : 0, alpha: abs(shade))
        context.fill(face)
        let glint = face.height * (0.09 + 0.14 * glaze.roll())
        context.setFillColor(gray: 1, alpha: 0.025 + 0.06 * glaze.roll())
        context.fill(CGRect(x: face.minX, y: face.minY, width: face.width, height: glint))
        let bevel = min(rect.width, rect.height) * 0.035
        context.setFillColor(gray: 1, alpha: 0.12 + glaze.roll() * 0.16)
        context.fill(CGRect(x: face.minX, y: face.minY, width: face.width, height: bevel))
        context.fill(CGRect(x: face.minX, y: face.minY, width: bevel, height: face.height))
        context.setFillColor(gray: 0, alpha: 0.14)
        context.fill(CGRect(x: face.minX, y: face.maxY - bevel, width: face.width, height: bevel))
        context.fill(CGRect(x: face.maxX - bevel, y: face.minY, width: bevel, height: face.height))
    }

    /// Displace the shared corner, never an individual edge. A small rotation
    /// of the grid would otherwise open cracks between neighboring tile faces.
    func corner(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(
            x: x + 0.035 * sin(x * 2.73 + y * 1.97),
            y: y + 0.035 * sin(x * 1.43 - y * 2.53),
        )
    }
}

private nonisolated struct Glaze {
    var seed: UInt32

    mutating func roll() -> CGFloat {
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return CGFloat(seed) / 4_294_967_296
    }
}

/// Batch thousands of small pieces by shade. The last bucket catches the
/// occasional bright reflection from the overhead lights.
private nonisolated struct Courses {
    let paths = (0 ... 9).map { _ in CGMutablePath() }

    func path(for glaze: inout Glaze) -> CGMutablePath {
        let shade = Int((glaze.roll() + glaze.roll()) * 4.5)
        return paths[glaze.roll() > 0.98 ? 9 : shade]
    }

    func paint(in context: CGContext) {
        for (index, path) in paths.enumerated() {
            let delta = index == 9 ? 0.22 : CGFloat(index - 4) * 0.024
            context.setFillColor(gray: delta > 0 ? 1 : 0, alpha: abs(delta))
            context.addPath(path)
            context.drawPath(using: .fillStroke)
        }
    }
}
