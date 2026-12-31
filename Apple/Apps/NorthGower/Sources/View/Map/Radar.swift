import SwiftUI

struct Radar: View {
    @Environment(\.gameStyle) private var style
    let atlas: StreetAtlas
    let pose: Pose
    let route: [SIMD2<Float>]
    let diameter: CGFloat

    var body: some View {
        Canvas { context, size in
            let projection = MapProjection(
                center: pose.position.mapPoint,
                size: size,
                scale: size.width / 488,
            )
            context.draw(
                Image(decorative: atlas.local, scale: 1),
                in: projection.frame(atlas.bounds),
            )
            context.track(route, projection: projection, style: style)
            context.marker(
                at: projection.position(pose.position.mapPoint),
                heading: pose.heading,
                size: size.width * 0.157,
                style: style,
            )
        }
        .background(style.map.night)
        .overlay(alignment: .top) {
            Text(.mapNorth)
                .font(.system(size: diameter * 0.085, weight: .bold))
                .padding(.horizontal, 3)
                .background(style.map.night, in: Capsule())
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .opacity(style.map.opacity)
        .overlay(Circle().strokeBorder(.white.opacity(0.87), lineWidth: 1.2))
        .shadow(color: .black.opacity(0.48), radius: 5, y: 2)
        .accessibilityHidden(true)
    }
}

extension GraphicsContext {
    func track(_ route: [SIMD2<Float>], projection: MapProjection, style: GameStyle) {
        guard !route.isEmpty else { return }
        var path = Path()
        path.addLines(route.map { projection.position($0.mapPoint) })
        stroke(
            path,
            with: .color(style.ink),
            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round),
        )
        stroke(
            path,
            with: .color(style.orange),
            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round),
        )
    }

    func marker(at point: CGPoint, heading: Float, size: CGFloat, style: GameStyle) {
        var context = self
        context.translateBy(x: point.x, y: point.y)
        context.rotate(by: .radians(Double(heading)))
        context.scaleBy(x: size / 20, y: size / 20)
        var arrow = Path()
        arrow.move(to: CGPoint(x: 0, y: -13))
        arrow.addLine(to: CGPoint(x: 10, y: 11))
        arrow.addLine(to: CGPoint(x: 0, y: 7))
        arrow.addLine(to: CGPoint(x: -10, y: 11))
        arrow.closeSubpath()
        context.stroke(
            arrow,
            with: .color(style.ink),
            style: StrokeStyle(lineWidth: 5, lineJoin: .round),
        )
        context.stroke(
            arrow,
            with: .color(.white),
            style: StrokeStyle(lineWidth: 2, lineJoin: .round),
        )
        context.fill(arrow, with: .color(style.orange))
    }
}

#if DEBUG
    #Preview {
        Radar(atlas: PreviewDrive.atlas, pose: PreviewDrive.survey.home, route: [], diameter: 160)
            .gameRoot()
    }
#endif
