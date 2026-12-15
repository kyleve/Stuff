import BroadwayCore
import SwiftUI

extension View {
    /// Render the nearest descendant's active tooltip at this layer. Put
    /// this outside any clipping containers that the card should cross.
    public func tooltipContainer(
        style: BTooltipStyle? = nil,
        bounds: (@MainActor (GeometryProxy, CGPoint) -> CGRect)? = nil,
    ) -> some View {
        modifier(BTooltipContainer(style: style, bounds: bounds))
    }

    /// Keep the selection at the source. The content runs at the nearest
    /// container, so pass any environment values local to this subtree explicitly.
    public func tooltip<Selection: Equatable>(
        target: Binding<BTooltipTarget<Selection>?>,
        @ViewBuilder content: @escaping @MainActor (Selection) -> some View,
    ) -> some View {
        modifier(BTooltipSource(target: target, card: content))
    }
}

private struct BTooltipRequest {
    let id: Namespace.ID
    let anchor: Anchor<CGRect>
    let rect: CGRect
    let viewport: CGRect
    let point: CGPoint?
    let dismiss: () -> Void
    let draw: @MainActor () -> AnyView
}

private struct BTooltipKey: PreferenceKey {
    static var defaultValue: [BTooltipRequest] {
        []
    }

    static func reduce(value: inout [BTooltipRequest], nextValue: () -> [BTooltipRequest]) {
        value.append(contentsOf: nextValue())
    }
}

@MainActor
@Observable
private final class BTooltipScope {
    var active: Namespace.ID?

    func remove(_ id: Namespace.ID) {
        guard active == id else { return }
        active = nil
    }
}

extension EnvironmentValues {
    @Entry fileprivate var tooltipScope: BTooltipScope?
}

private struct BTooltipSource<Selection: Equatable, Card: View>: ViewModifier {
    @Binding var target: BTooltipTarget<Selection>?
    let card: @MainActor (Selection) -> Card
    @Namespace private var id
    @Environment(\.tooltipScope) private var scope

    private struct State: Equatable {
        let active: Namespace.ID?
        let target: BTooltipTarget<Selection>?
    }

    private var state: State {
        State(active: scope?.active, target: target)
    }

    /// Geometry preferences can arrive before onChange. Clipping must dismiss
    /// that geometry's own request, while a simultaneous outside tap must leave
    /// a newly selected cell alone. Only capture the binding, never the host.
    private func dismissal(for current: BTooltipTarget<Selection>) -> () -> Void {
        let binding = $target
        return {
            if binding.wrappedValue == current {
                binding.wrappedValue = nil
            }
        }
    }

    func body(content: Content) -> some View {
        content
            .anchorPreference(key: BTooltipKey.self, value: .bounds) { anchor in
                guard let target else { return [] }
                return [BTooltipRequest(
                    id: id,
                    anchor: anchor,
                    rect: target.rect,
                    viewport: target.viewport,
                    point: target.point,
                    dismiss: dismissal(for: target),
                    draw: { AnyView(card(target.selection)) },
                )]
            }
            .onChange(of: state, initial: true) { previous, current in
                guard current.target != nil else {
                    scope?.remove(id)
                    return
                }
                guard current.active != id else { return }
                // Two siblings can select in the same update. The losing source
                // may never observe itself as active. When another source wins,
                // clear the current binding unless its target also changed.
                if previous.active != current.active, previous.target == current.target {
                    target = nil
                } else {
                    scope?.active = id
                }
            }
            .onDisappear {
                guard let scope, scope.active == id else { return }
                scope.remove(id)
                target = nil
            }
    }
}

private struct BTooltipContainer: ViewModifier {
    let style: BTooltipStyle?
    let bounds: (@MainActor (GeometryProxy, CGPoint) -> CGRect)?
    @State private var scope = BTooltipScope()
    @Environment(\.bContext) private var context
    /// A shared host can also run outside a Broadway root.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let source = scope.active
        var appearance = style ?? context.stylesheet(BTooltipStyle.self, fallback: .default)
        if reduceMotion {
            appearance.motion.reduceMotion = true
        }
        return content
            .environment(\.tooltipScope, scope)
            .simultaneousGesture(
                SpatialTapGesture().onEnded {
                    _ in if let source {
                        scope.remove(source)
                    }
                },
                isEnabled: source != nil,
            )
            .overlayPreferenceValue(BTooltipKey.self) { requests in
                let request = requests.last(where: { $0.id == source })
                GeometryReader { proxy in
                    if let request {
                        layer(request, proxy: proxy, style: appearance)
                    }
                }
                .animation(
                    request == nil ? appearance.motion.transition : nil,
                    value: request?.id,
                )
            }
            // Nested hosts consume their own presentations.
            .transformPreference(BTooltipKey.self) { $0.removeAll() }
    }

    @ViewBuilder
    private func layer(
        _ request: BTooltipRequest,
        proxy: GeometryProxy,
        style: BTooltipStyle,
    ) -> some View {
        let origin = proxy[request.anchor]
        let rect = request.rect.isInfinite ? origin : request.rect.offsetBy(
            dx: origin.minX,
            dy: origin.minY,
        )
        let viewport = request.viewport.isInfinite ? origin : request.viewport.offsetBy(
            dx: origin.minX,
            dy: origin.minY,
        )
        let point = request.point.map { CGPoint(x: origin.minX + $0.x, y: origin.minY + $0.y) }
        let visible = rect.intersection(viewport)
        let near = point ?? (visible.isEmpty ? .zero : CGPoint(x: visible.midX, y: visible.midY))
        let area = CGRect(origin: .zero, size: proxy.size)
        let safe = area.intersection(bounds?(proxy, near) ?? area)
        let placement = BTooltipPlacement(
            target: visible,
            point: point,
            bounds: safe,
            style: style.geometry,
        )
        Group {
            if let placement {
                BTooltipPresentation(
                    placement: placement,
                    style: style,
                    content: request.draw(),
                )
                .accessibilityAction(.escape, request.dismiss)
                .id(request.id)
            } else {
                Color.clear.allowsHitTesting(false).onAppear(perform: request.dismiss)
            }
        }
        .animation(
            placement == nil ? style.motion.transition : nil,
            value: placement == nil,
        )
    }
}

#if DEBUG
    #Preview("Tooltip") {
        @Previewable @State var target: BTooltipTarget<Int>?
        Button("Inspect") { target = .init(selection: 1) }
            .tooltip(target: $target) { _ in
                Button("Close") { target = nil }.padding()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tooltipContainer()
    }
#endif
