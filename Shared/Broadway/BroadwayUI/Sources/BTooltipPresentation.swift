import SwiftUI

extension EnvironmentValues {
    /// Focus actions should wait for the measured content to be accessible.
    @Entry public var isTooltipPresented = true
}

struct BTooltipPresentation: View {
    let placement: BTooltipPlacement
    let style: BTooltipStyle
    let content: AnyView
    @State private var height: CGFloat?
    @State private var isReadyForDisplay = false

    var body: some View {
        let layout = placement.layout(for: height)
        let frame = layout.frame
        let extensionY = style.geometry.tipHeight / frame.height
        let tip = UnitPoint(
            x: layout.tipX / frame.width,
            y: layout.above ? 1 + extensionY : -extensionY,
        )
        let shape = BTooltipShape(style: style, above: layout.above, tipX: layout.tipX)
        BTooltipSize(limit: placement.limit) {
            content.environment(\.isTooltipPresented, isReadyForDisplay)
        }
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height = $0 > 0 ? $0 : nil }
        // Resolve the first side and position before scaling in. Otherwise a
        // short card can fly across its source from the measurement side.
        .onChange(of: height) { _, measured in
            isReadyForDisplay = measured != nil
        }
        .contentShape(shape)
        .background { BTooltipSurface(shape: shape) }
        .opacity(isReadyForDisplay ? 1 : 0)
        .scaleEffect(isReadyForDisplay ? 1 : style.motion.hiddenScale, anchor: tip)
        .allowsHitTesting(isReadyForDisplay)
        .accessibilityHidden(!isReadyForDisplay)
        .transition(BTooltipExit(anchor: tip, hiddenScale: style.motion.hiddenScale))
        .position(x: frame.midX, y: frame.midY)
        .animation(
            style.motion.reduceMotion || !isReadyForDisplay ? nil : style.motion.slide,
            value: layout,
        )
        .animation(style.motion.transition, value: isReadyForDisplay)
    }
}

/// SwiftUI retains the outgoing layer for the transition. It must yield
/// all touches and focus as soon as dismissal starts, even on rapid reopen.
private struct BTooltipExit: Transition {
    let anchor: UnitPoint
    let hiddenScale: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        let leaving = switch phase {
            case .willAppear, .identity: false
            case .didDisappear: true
        }
        content
            .allowsHitTesting(!leaving)
            .accessibilityHidden(leaving)
            .opacity(leaving ? 0 : 1)
            .scaleEffect(leaving ? hiddenScale : 1, anchor: anchor)
    }
}

/// A flexible frame can occupy all the space on one side of the anchor,
/// even for a one-line label. Ask for the card's ideal height at its final
/// width, then propose the available height to its scrolling fallback.
private struct BTooltipSize: Layout {
    let limit: CGSize

    func sizeThatFits(
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout (),
    ) -> CGSize {
        guard let card = subviews.first else { return .zero }
        let ideal = card.sizeThatFits(ProposedViewSize(width: limit.width, height: nil))
        return CGSize(width: limit.width, height: min(limit.height, ideal.height))
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout (),
    ) {
        subviews.first?.place(
            at: CGPoint(x: bounds.midX, y: bounds.midY),
            anchor: .center,
            proposal: ProposedViewSize(bounds.size),
        )
    }
}

/// One path keeps the material, edge and shadow continuous at the pointer.
private struct BTooltipShape: Shape {
    let style: BTooltipStyle
    let above: Bool
    var tipX: CGFloat

    var animatableData: CGFloat {
        get { tipX }
        set { tipX = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let style = style.geometry
        let width = rect.width
        let height = rect.height
        let radius = min(style.cornerRadius, width / 2, height / 2)
        let half = min(style.tipHalfWidth, max(0, width / 2 - radius))
        let base = min(max(tipX, radius + half), width - radius - half)
        var path = Path()
        path.move(to: CGPoint(x: radius, y: 0))
        path.addLine(to: CGPoint(x: width - radius, y: 0))
        path.addQuadCurve(to: CGPoint(x: width, y: radius), control: CGPoint(x: width, y: 0))
        path.addLine(to: CGPoint(x: width, y: height - radius))
        path.addQuadCurve(
            to: CGPoint(x: width - radius, y: height),
            control: CGPoint(x: width, y: height),
        )
        path.addLine(to: CGPoint(x: base + half, y: height))
        path.addLine(to: CGPoint(x: tipX, y: height + style.tipHeight))
        path.addLine(to: CGPoint(x: base - half, y: height))
        path.addLine(to: CGPoint(x: radius, y: height))
        path.addQuadCurve(to: CGPoint(x: 0, y: height - radius), control: CGPoint(x: 0, y: height))
        path.addLine(to: CGPoint(x: 0, y: radius))
        path.addQuadCurve(to: CGPoint(x: radius, y: 0), control: .zero)
        path.closeSubpath()
        return path.applying(.init(
            a: 1,
            b: 0,
            c: 0,
            d: above ? 1 : -1,
            tx: rect.minX,
            ty: above ? rect.minY : rect.maxY,
        ))
    }
}

private nonisolated struct BTooltipSurface: View, Animatable {
    var shape: BTooltipShape
    var animatableData: CGFloat {
        get { shape.tipX }
        set { shape.tipX = newValue }
    }

    var body: some View {
        ZStack {
            switch shape.style.surface.fill {
                case let .opaque(color):
                    shape.fill(color)
                case let .frosted(tint, opacity, blurScale):
                    // Scale just the material. Reducing its opacity would let
                    // sharp text through. Expand the path first so the scaled
                    // backdrop still covers the entire body and pointer.
                    let scale = min(blurScale, 1)
                    if scale > 0 {
                        shape.scale(1 / scale).fill(.ultraThinMaterial).scaleEffect(scale)
                    }
                    shape.fill(tint.opacity(opacity))
            }
            BTooltipOutline(shape: shape)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct BTooltipOutline: View {
    let shape: BTooltipShape

    var body: some View {
        let style = shape.style.surface
        let pad = shape.style.geometry.tipHeight + max(
            style.ambient.radius + abs(style.ambient.offset),
            style.contact.radius + abs(style.contact.offset),
        ) * 3
        Canvas { context, size in
            let path = shape.path(in: CGRect(origin: .zero, size: size).insetBy(dx: pad, dy: pad))
            for shadow in [style.ambient, style.contact] {
                context.drawLayer { layer in
                    layer.addFilter(.shadow(
                        color: shadow.color,
                        radius: shadow.radius,
                        y: shadow.offset,
                        options: .shadowOnly,
                    ))
                    layer.fill(path, with: .color(.black))
                }
            }
            context.stroke(path, with: .color(style.outline), lineWidth: style.outlineWidth * 2)
            // Cut out both shadows and the inner half of the stroke. An opaque
            // silhouette here would block the material behind the whole card.
            context.blendMode = .destinationOut
            context.fill(path, with: .color(.black))
        }
        .padding(-pad)
    }
}
