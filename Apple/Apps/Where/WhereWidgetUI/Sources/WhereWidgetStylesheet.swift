import BroadwayCore
import BroadwayUI
import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

/// Widgets share one compact layout across the app's themes.
struct WhereWidgetStylesheet: BStylesheet {
    let xSmall: CGFloat = 4
    let small: CGFloat = 6
    let widgetHeroRegion: Font = .system(.headline, design: .serif).weight(.semibold)
    let widgetTotalNumber: Font = .system(.body, design: .rounded, weight: .bold)

    static let `default` = Self()

    private init() {}
    init(context _: SlicingContext) {}
}

@MainActor
extension EnvironmentValues {
    var widgetStylesheet: WhereWidgetStylesheet {
        bContext.stylesheet(WhereWidgetStylesheet.self, fallback: .default)
    }
}

extension WhereTheme: BTheme {
    public static let defaultValue = WhereTheme.standard
}

extension View {
    /// Seeds a standalone widget with the published theme and region appearances.
    /// The in-app gallery already inherits these values from the app.
    public func whereWidgetRoot(
        theme: WhereTheme,
        appearances: [Region: RegionAppearance] = [:],
    ) -> some View {
        var themes = BThemes()
        themes[WhereTheme.self] = theme
        return broadwayRoot(themes: themes)
            .environment(\.regionStyles, RegionStyleResolver(appearances: appearances))
    }
}
