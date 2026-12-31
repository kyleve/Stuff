import SwiftUI

struct TrackDiagram: View {
    @Environment(\.gameStyle) private var style
    let destination: TrackSign.Destination

    /// The lit path is heavier and continuous over the other branches.
    /// Left and right stay relative to the direction of travel.
    var body: some View {
        let orange = style.orange
        return Canvas { context, size in
            context.scaleBy(x: size.width / 48, y: size.height / 42)
            func stroke(_ path: Path, active: Bool) {
                context.stroke(
                    path,
                    with: .color(active ? orange : .white.opacity(0.46)),
                    style: StrokeStyle(
                        lineWidth: active ? 4.5 : 3,
                        lineCap: .round,
                        lineJoin: .round,
                    ),
                )
            }
            switch destination {
                case .end:
                    var stop = Path()
                    stop.move(to: CGPoint(x: 24, y: 38))
                    stop.addLine(to: CGPoint(x: 24, y: 9))
                    stop.move(to: CGPoint(x: 10, y: 9))
                    stop.addLine(to: CGPoint(x: 38, y: 9))
                    stroke(stop, active: true)
                case let .junction(_, chosen, arms):
                    for arm in arms where arm != chosen {
                        stroke(arrow(arm), active: false)
                    }
                    stroke(arrow(chosen), active: true)
            }
        }
    }

    private func arrow(_ direction: TrackSign.Direction) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 24, y: 38))
        if direction == .straight {
            path.addLine(to: CGPoint(x: 24, y: 5))
            path.move(to: CGPoint(x: 17, y: 12))
            path.addLine(to: CGPoint(x: 24, y: 5))
            path.addLine(to: CGPoint(x: 31, y: 12))
            return path
        }
        path.addLine(to: CGPoint(x: 24, y: 31))
        path.addCurve(
            to: CGPoint(x: 6, y: 8),
            control1: CGPoint(x: 24, y: 21),
            control2: CGPoint(x: 12, y: 22),
        )
        path.move(to: CGPoint(x: 4, y: 17))
        path.addLine(to: CGPoint(x: 6, y: 8))
        path.addLine(to: CGPoint(x: 15, y: 10))
        let mirror = CGAffineTransform(translationX: 48, y: 0).scaledBy(x: -1, y: 1)
        return direction == .left ? path : path.applying(mirror)
    }
}

#if DEBUG
    #Preview {
        TrackDiagram(destination: .junction(
            street: "Fourth Line Road",
            chosen: .straight,
            arms: [.left, .straight, .right],
        ))
        .frame(width: 60, height: 52)
        .gameRoot()
    }
#endif
