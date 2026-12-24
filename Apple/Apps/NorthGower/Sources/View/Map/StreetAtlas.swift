import CoreGraphics
import Foundation
import simd

/// Rasterise the survey once at two line weights. The dashboard can
/// then pan over the same geometry as the destination picker without
/// tracing every sidewalk on the main thread while the car is moving.
struct StreetAtlas {
    let local, overview: CGImage
    let bounds: CGRect

    init(survey: Survey) throws {
        bounds = survey.bounds.mapRect
        local = try Self.draw(survey, in: bounds, scale: 0.75, roadWidth: 12)
        overview = try Self.draw(survey, in: bounds, scale: 0.42, roadWidth: 20)
    }

    private static func draw(
        _ survey: Survey,
        in bounds: CGRect,
        scale: CGFloat,
        roadWidth: CGFloat,
    ) throws -> CGImage {
        let width = Int(ceil(bounds.width * scale))
        let height = Int(ceil(bounds.height * scale))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: space,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue,
              )
        else { throw SceneError.allocation("Street map") }
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: CGFloat(width) / bounds.width, y: -CGFloat(height) / bounds.height)
        ctx.translateBy(x: -bounds.minX, y: -bounds.minY)
        ctx.setFillColor(red: 0.121, green: 0.15, blue: 0.178, alpha: 1)
        ctx.fill(bounds)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for field in survey.fields {
            switch field.code {
                case 240: ctx.setFillColor(red: 0.44, green: 0.57, blue: 0.262, alpha: 0.29)
                case 180: ctx.setFillColor(red: 0.69, green: 0.55, blue: 0.285, alpha: 0.26)
                default: ctx.setFillColor(red: 0.77, green: 0.712, blue: 0.426, alpha: 0.2)
            }
            for ring in field.rings {
                ctx.addLines(between: ring.map(\.mapPoint))
                ctx.closePath()
            }
            ctx.fillPath(using: .evenOdd)
        }
        ctx.setFillColor(red: 0.265, green: 0.621, blue: 0.72, alpha: 1)
        ctx.setStrokeColor(red: 0.265, green: 0.621, blue: 0.72, alpha: 1)
        ctx.setLineWidth(roadWidth * 0.4)
        for stream in survey.waterways {
            for bank in stream.banks {
                ctx.addLines(between: bank.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) })
                ctx.closePath()
            }
            ctx.drawPath(using: .eoFillStroke)
        }
        drawVillage(survey, in: ctx)
        drawRoads(survey, in: ctx, width: roadWidth)
        guard let image = ctx.makeImage() else { throw SceneError.allocation("Street map") }
        return image
    }

    private static func drawVillage(_ survey: Survey, in ctx: CGContext) {
        ctx.setFillColor(red: 0.78, green: 0.83, blue: 0.89, alpha: 0.2)
        for house in survey.buildings {
            ctx.saveGState()
            ctx.translateBy(x: CGFloat(house.center.x), y: CGFloat(house.center.y))
            ctx.rotate(by: -CGFloat(house.yaw))
            let w = CGFloat(house.width)
            let d = CGFloat(house.depth)
            if let radius = house.radius {
                let r = CGFloat(radius)
                ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
            } else {
                ctx.fill(CGRect(x: -w / 2, y: -d / 2, width: w, height: d))
            }
            ctx.restoreGState()
        }
        ctx.setFillColor(red: 0.27, green: 0.55, blue: 0.77, alpha: 1)
        for lot in survey.lots {
            ctx.addLines(between: lot.outline.map(\.mapPoint))
            ctx.closePath()
            for island in lot.islands {
                ctx.addLines(between: island.map(\.mapPoint))
                ctx.closePath()
            }
            ctx.fillPath(using: .evenOdd)
        }
        ctx.setFillColor(red: 0.51, green: 0.81, blue: 0.73, alpha: 0.82)
        for slab in survey.walkways {
            ctx.addLines(between: slab.corners.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.y)) })
            ctx.closePath()
        }
        ctx.fillPath()
    }

    private static func drawRoads(_ survey: Survey, in ctx: CGContext, width: CGFloat) {
        let roads = CGMutablePath()
        for road in survey.roads {
            for segment in road.segments {
                roads.move(to: segment.a.mapPoint)
                roads.addLine(to: segment.b.mapPoint)
            }
        }
        for merge in survey.merges {
            roads.addLines(between: merge.path.map(\.mapPoint))
        }
        for border in [true, false] {
            let gray: CGFloat = border ? 0.06 : 0.9
            ctx.setStrokeColor(red: gray - 0.03, green: gray, blue: gray + 0.035, alpha: 1)
            ctx.setLineWidth(width * (border ? 1.54 : 1))
            ctx.addPath(roads)
            ctx.strokePath()
            ctx.setFillColor(red: gray - 0.03, green: gray, blue: gray + 0.035, alpha: 1)
            for circle in survey.roads.compactMap(\.circle) {
                let r = max(CGFloat(circle.radius), width * 0.72) + (border ? width * 0.27 : 0)
                ctx.fillEllipse(in: CGRect(
                    x: CGFloat(circle.x) - r,
                    y: CGFloat(circle.z) - r,
                    width: r * 2,
                    height: r * 2,
                ))
            }
        }
    }
}

extension Survey.Bounds {
    var mapRect: CGRect {
        CGRect(
            x: CGFloat(west),
            y: CGFloat(north),
            width: CGFloat(east - west),
            height: CGFloat(south - north),
        )
    }
}

extension SIMD2<Float> {
    var mapPoint: CGPoint {
        CGPoint(x: CGFloat(x), y: CGFloat(y))
    }
}

/// Both the displayed car and a finger on the map use the same transform,
/// even in a very short Catalyst window or on a phone in portrait.
struct MapProjection {
    let scale: CGFloat
    let origin: CGPoint

    init(center: CGPoint, size: CGSize, scale: CGFloat) {
        self.scale = scale
        origin = CGPoint(
            x: size.width / 2 - center.x * scale,
            y: size.height / 2 - center.y * scale,
        )
    }

    init(fitting bounds: CGRect, size: CGSize) {
        let scale = min(size.width / bounds.width, size.height / bounds.height)
        self.init(
            center: CGPoint(x: bounds.midX, y: bounds.midY),
            size: size,
            scale: max(0.001, scale),
        )
    }

    func position(_ point: CGPoint) -> CGPoint {
        CGPoint(x: origin.x + point.x * scale, y: origin.y + point.y * scale)
    }

    func roadPoint(_ point: CGPoint) -> SIMD2<Float> {
        SIMD2(Float((point.x - origin.x) / scale), Float((point.y - origin.y) / scale))
    }

    func pin(at pose: Pose) -> CGPoint {
        let point = position(pose.position.mapPoint)
        return CGPoint(x: point.x, y: point.y - 15)
    }

    func destination(at point: CGPoint, map: DrivingMap) -> Survey.Start? {
        func distance(_ start: Survey.Start) -> CGFloat {
            let center = pin(at: start.pose)
            return hypot(center.x - point.x, center.y - point.y)
        }
        let pins = map.survey.starts.filter { $0.pin != nil }
        if let closest = pins.min(by: { distance($0) < distance($1) }), distance(closest) <= 12 {
            return closest
        }
        guard frame(map.survey.bounds.mapRect).contains(point) else { return nil }
        return map.roadStart(near: roadPoint(point), within: Float(15 / scale))
    }

    func frame(_ bounds: CGRect) -> CGRect {
        CGRect(
            origin: position(bounds.origin),
            size: CGSize(width: bounds.width * scale, height: bounds.height * scale),
        )
    }
}
