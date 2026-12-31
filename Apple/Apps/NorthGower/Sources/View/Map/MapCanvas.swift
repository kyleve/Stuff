import SwiftUI

struct MapCanvas: View {
    @Environment(\.gameStyle) private var style
    @State private var hovered: Survey.Start?
    let atlas: StreetAtlas
    let session: DriveSession

    var body: some View {
        GeometryReader { view in
            let projection = MapProjection(fitting: atlas.bounds, size: view.size)
            let pose = session.instruments.pose
            let route = session.instruments.route
            Canvas { graphics, _ in
                graphics.draw(
                    Image(decorative: atlas.overview, scale: 1),
                    in: projection.frame(atlas.bounds),
                )
                graphics.track(route, projection: projection, style: style)
                drawLabels(in: graphics, projection: projection)
                graphics.marker(
                    at: projection.position(pose.position.mapPoint),
                    heading: pose.heading,
                    size: 18,
                    style: style,
                )
                drawPins(in: graphics, projection: projection)
                if let hovered {
                    let center = projection.position(hovered.pose.position.mapPoint)
                    let ring = CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)
                    graphics.fill(Path(ellipseIn: ring), with: .color(style.orange))
                    graphics.stroke(Path(ellipseIn: ring), with: .color(.white), lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { point in
                if let start = projection.destination(at: point, map: session.drive.map) {
                    session.start(at: start.pose)
                }
            }
            .onContinuousHover { phase in
                switch phase {
                    case let .active(point):
                        hovered = projection.destination(at: point, map: session.drive.map)
                    case .ended:
                        hovered = nil
                }
            }
            .overlay(alignment: .bottom) {
                if let hovered {
                    Text(verbatim: hovered.name)
                        .font(style.hud.readout)
                        .padding(.horizontal, 12).padding(.vertical, 5)
                        .background(style.ink, in: Capsule())
                        .allowsHitTesting(false)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func drawPins(in graphics: GraphicsContext, projection: MapProjection) {
        for start in session.survey.starts {
            guard let pin = start.pin else { continue }
            let p = projection.pin(at: start.pose)
            var path = Path()
            path.move(to: CGPoint(x: p.x - 6, y: p.y + 6))
            path.addLine(to: CGPoint(x: p.x, y: p.y + 15))
            path.addLine(to: CGPoint(x: p.x + 6, y: p.y + 6))
            path.addArc(
                center: p,
                radius: 9.5,
                startAngle: .degrees(45),
                endAngle: .degrees(135),
                clockwise: true,
            )
            path.closeSubpath()
            graphics.stroke(
                path,
                with: .color(.white),
                style: StrokeStyle(lineWidth: 2.8, lineJoin: .round),
            )
            graphics.fill(
                path,
                with: .color(pin == .creek ? style.map.streamPin : style.map.placePin),
            )
            let text = Text(verbatim: pin.rawValue).font(.system(size: 12, weight: .heavy))
                .foregroundStyle(.white)
            graphics.draw(text, at: p)
        }
    }

    private func drawLabels(in graphics: GraphicsContext, projection: MapProjection) {
        guard projection.scale > 0.067 else { return }
        for label in session.survey.labels {
            var copy = graphics
            let pos = projection.position(label.center.mapPoint)
            copy.translateBy(x: pos.x, y: pos.y)
            copy.rotate(by: .radians(label.angle))
            let font = Font.system(size: projection.scale > 0.14 ? 12 : 9, weight: .bold)
            let name = label.name.replacingOccurrences(of: "Drive", with: "Dr")
                .replacingOccurrences(of: "Road", with: "Rd")
            let text = Text(verbatim: name).font(font).foregroundStyle(.white)
            copy.addFilter(.shadow(color: .black, radius: 1.6))
            copy.draw(text, at: CGPoint(x: 0, y: -9))
        }
    }
}

#if DEBUG
    #Preview { MapCanvas(atlas: PreviewDrive.atlas, session: PreviewDrive.session()).gameRoot() }
#endif
