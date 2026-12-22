import BroadwayUI
import SwiftUI

/// Shares physical container geometry with pane layout, the welcome overlay, and developer
/// overlays.
struct AdaptivePaneGeometryReader<Content: View>: View {
    @ViewBuilder var content: (AdaptivePaneGeometry) -> Content
    private var resolver = AdaptivePaneGeometryResolver()

    init(@ViewBuilder content: @escaping (AdaptivePaneGeometry) -> Content) {
        self.content = content
    }

    var body: some View {
        GeometryReader { proxy in
            content(resolver.geometry(in: proxy))
        }
    }
}

private struct AdaptivePaneGeometryResolver: DynamicProperty {
    // Physical reserved-region coordinates require the live direction at this container.
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.adaptivePaneRegions) private var injectedRegions
    func geometry(in proxy: GeometryProxy) -> AdaptivePaneGeometry {
        var geometry = AdaptivePaneGeometry(proxy: proxy, layoutDirection: layoutDirection)
        if let injectedRegions {
            let origin = proxy.frame(in: .named(injectedRegions.coordinateSpace)).origin
            geometry.regions = injectedRegions.regions.map { region in
                AdaptivePaneGeometry.Region(
                    kind: region.kind,
                    frame: region.frame.offsetBy(dx: -origin.x, dy: -origin.y),
                    isActive: region.isActive,
                )
            }
        }
        return geometry
    }
}

private struct WhereTooltipContainer: ViewModifier {
    @Environment(\.stylesheet) private var stylesheet
    private var resolver = AdaptivePaneGeometryResolver()

    func body(content: Content) -> some View {
        content.tooltipContainer(style: stylesheet.tooltip) { proxy, point in
            resolver.geometry(in: proxy).unobstructedBounds(near: point)
        }
    }
}

extension View {
    func whereTooltipContainer() -> some View {
        modifier(WhereTooltipContainer())
    }
}

private struct AdaptivePaneRegions {
    let regions: [AdaptivePaneGeometry.Region]
    let coordinateSpace: Namespace.ID
}

extension EnvironmentValues {
    @Entry fileprivate var adaptivePaneRegions: AdaptivePaneRegions?
}

#if DEBUG
    /// Synthetic reserved regions for the adaptive lab and hosted rendering tests.
    /// Bounds, safe areas, and traits still come from the mounted container.
    @_spi(Testing) public struct AdaptivePaneReservedRegion {
        public enum Kind {
            case division
            case occlusion
        }

        let kind: Kind
        let frame: CGRect
        let isActive: Bool

        public init(kind: Kind, frame: CGRect, isActive: Bool) {
            self.kind = kind
            self.frame = frame
            self.isActive = isActive
        }
    }

    private struct AdaptivePaneRegionsModifier: ViewModifier {
        let regions: [AdaptivePaneReservedRegion]
        @Namespace private var coordinateSpace

        func body(content: Content) -> some View {
            content
                .environment(\.adaptivePaneRegions, AdaptivePaneRegions(
                    regions: regions.map { region in
                        AdaptivePaneGeometry.Region(
                            kind: region.kind == .division ? .division : .occlusion,
                            frame: region.frame,
                            isActive: region.isActive,
                        )
                    },
                    coordinateSpace: coordinateSpace,
                ))
                .coordinateSpace(name: coordinateSpace)
        }
    }

    extension View {
        /// Regions use coordinates local to the modified root. This only replaces system
        /// region delivery; production layout policy, container bounds, and traits are shared.
        @_spi(Testing) public func adaptivePaneReservedRegions(
            _ regions: [AdaptivePaneReservedRegion],
        ) -> some View {
            modifier(AdaptivePaneRegionsModifier(regions: regions))
        }
    }
#endif

#if DEBUG
    #Preview {
        AdaptivePaneContainer { arrangement in
            switch arrangement {
                case .compact: Color.blue
                case .columns: HStack { Color.blue; Color.green }
            }
        }
        .whereBroadwayRoot()
    }
#endif
