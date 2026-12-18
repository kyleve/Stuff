import SwiftUI
import WhereCore
import WherePresentation

/// A swatch tap supplies both ends, so even a second tap mid-spread starts
/// from the last choice. Loading artwork or restoring a draft emits no tap.
struct RegionInkChange: Equatable {
    let from: RegionColorToken
    let to: RegionColorToken

    init?(from: RegionColorToken, to: RegionColorToken) {
        guard from != to else { return nil }
        self.from = from
        self.to = to
    }

    static func radius(from center: CGPoint, in size: CGSize) -> CGFloat {
        hypot(max(center.x, size.width - center.x), max(center.y, size.height - center.y))
    }
}

struct RegionStampBounds: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? {
        nil
    }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

/// Clip the two prints to complementary areas. The glass, tilt provider and
/// foreground stay live and there is only one artwork task.
struct RegionInkReveal: View {
    let stamp: Anchor<CGRect>
    let change: RegionInkChange?
    let previous: Color?
    let current: Color
    let draw: (Color) -> RegionCardSecurityPrint
    @MotionIsStatic private var isStatic
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        if isStatic || !stylesheet.regionPicker.preview.usesSpatialMotion {
            draw(current)
        } else {
            GeometryReader { proxy in
                let rect = proxy[stamp]
                let center = CGPoint(x: rect.midX, y: rect.midY)
                let radius = RegionInkChange.radius(from: center, in: proxy.size)
                draw(current)
                    .keyframeAnimator(initialValue: CGFloat(1), trigger: change) { ink, progress in
                        if let previous, progress < 1 {
                            let mask = InkCircle(center: center, radius: radius * progress)
                            ink.clipShape(mask)
                                .background {
                                    draw(previous)
                                        .clipShape(mask.inverse, style: FillStyle(eoFill: true))
                                }
                        } else {
                            ink
                        }
                    } keyframes: { _ in
                        MoveKeyframe(0)
                        CubicKeyframe(1, duration: stylesheet.regionPicker.preview.spread)
                    }
            }
        }
    }
}

private struct InkCircle: Shape {
    let center: CGPoint
    let radius: CGFloat
    var outside = false

    var inverse: Self {
        Self(center: center, radius: radius, outside: true)
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if outside {
            path.addRect(rect)
        }
        path.addEllipse(in: CGRect(origin: center, size: .zero).insetBy(dx: -radius, dy: -radius))
        return path
    }
}

#if DEBUG
    #Preview { RegionCustomizeView.snapshotPreviews }
#endif
