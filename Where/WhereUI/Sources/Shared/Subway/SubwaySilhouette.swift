import SwiftUI

extension SubwayMosaic {
    /// Sample the same projection as the GPS overlay at one pixel per tile.
    /// A single raster pass retains little islands and narrow coastlines
    /// without testing every square against every segment of the outline.
    func silhouette(
        path: CGPath,
        in rect: CGRect,
        pitch: CGFloat,
        origin: CGPoint,
        ink: CGColor,
        style: WhereStylesheet.CardStyle.RegionShape.Artwork,
    ) {
        guard pitch > 0, !rect.isEmpty,
              let transform = RegionArtworkTransform(
                  path: Path(path),
                  size: rect.size,
                  style: style,
              )
        else { return }

        let frame = CGRect(
            x: (rect.minX - origin.x) / pitch,
            y: (rect.minY - origin.y) / pitch,
            width: rect.width / pitch,
            height: rect.height / pitch,
        )
        let tiles = frame.integral
        let columns = Int(tiles.width)
        let rows = Int(tiles.height)
        guard let mask = CGContext(
            data: nil,
            width: columns,
            height: rows,
            bitsPerComponent: 8,
            bytesPerRow: columns,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue,
        ) else { return }

        // Bitmap rows start at the top. Keep the fractional offset between
        // the map's frame and its first tile so the overlay still lines up.
        mask.setShouldAntialias(false)
        mask.translateBy(x: frame.minX - tiles.minX, y: tiles.maxY - frame.minY)
        mask.scaleBy(x: transform.scale / pitch, y: -transform.scale / pitch)
        mask.translateBy(x: transform.translation.x, y: transform.translation.y)
        mask.addPath(path)
        mask.setFillColor(gray: style.fillOpacity, alpha: 1)
        if let stroke = style.stroke {
            mask.setStrokeColor(gray: stroke.opacity, alpha: 1)
            mask.setLineWidth(max(pitch, stroke.width) / transform.scale)
            mask.setLineJoin(.round)
            mask.drawPath(using: .fillStroke)
        } else {
            mask.fillPath()
        }
        guard let pixels = mask.makeImage()?.dataProvider?.data as Data? else { return }

        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: origin.x, y: origin.y)
        context.scaleBy(x: pitch, y: pitch)
        context.setFillColor(ink)
        context.setStrokeColor(gray: 0.12, alpha: 0.52)
        context.setLineWidth(0.085)
        context.setLineJoin(.round)
        for row in 0 ..< rows {
            for column in 0 ..< columns {
                let opacity = pixels[row * columns + column]
                guard opacity > 0 else { continue }
                let x = tiles.minX + CGFloat(column)
                let y = tiles.minY + CGFloat(row)
                context.move(to: corner(x, y))
                context.addLine(to: corner(x + 1, y))
                context.addLine(to: corner(x + 1, y + 1))
                context.addLine(to: corner(x, y + 1))
                context.closePath()
                context.setAlpha(CGFloat(opacity) / 255)
                context.drawPath(using: .fillStroke)
            }
        }
    }
}
