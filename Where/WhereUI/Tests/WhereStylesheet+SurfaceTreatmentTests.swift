import BroadwayCore
import SwiftUI
import Testing
import WhereCore
@testable import WhereUI

@MainActor
struct WhereStylesheetSurfaceTreatmentTests {
    @Test(arguments: [BMode.light, .dark])
    func estimateSummaryUsesPaperWithReducedTransparency(mode: BMode) throws {
        var context = BContext(traits: .system)
        context.traitOverrides.mode = mode
        context.traitOverrides.accessibility = BAccessibility(isReduceTransparencyEnabled: true)
        let sheet = try context.stylesheets.get(WhereStylesheet.self)
        let summary = sheet.locationForecast.summary
        #expect(summary.usesOpaquePaper)
        var environment = EnvironmentValues()
        environment.colorScheme = mode == .dark ? .dark : .light
        #expect(summary.paper.resolve(in: environment).opacity == 1)
    }

    @Test(arguments: [BMode.light, .dark], RegionColorToken.allCases)
    func matteContentInkContrastsWithEveryRegionFill(mode: BMode, color: RegionColorToken) throws {
        for theme in [WhereTheme.alternate, .subway] {
            try checkContrast(theme: theme, mode: mode, color: color)
        }
    }

    private func checkContrast(theme: WhereTheme, mode: BMode, color: RegionColorToken) throws {
        var themes = BThemes()
        themes[WhereTheme.self] = theme
        var context = BContext(traits: .system, themes: themes)
        context.traitOverrides.mode = mode
        let sheet = try context.stylesheets.get(WhereStylesheet.self)
        guard case let .matte(surface) = sheet.card.regular.surface else {
            Issue.record("Expected a matte card")
            return
        }
        var environment = EnvironmentValues()
        environment.colorScheme = mode == .dark ? .dark : .light
        let fill = surface.fill.color(tint: color.color).resolve(in: environment)
        #expect(fill.opacity == 1)
        let ink = sheet.card.regular.contentTint.apply(to: color.color).resolve(in: environment)
        let fillLuminance = luminance(fill)
        let inkLuminance = luminance(ink)
        let contrast = (max(fillLuminance, inkLuminance) + 0.05)
            / (min(fillLuminance, inkLuminance) + 0.05)
        #expect(contrast >= 4.5)
    }

    private func luminance(_ color: Color.Resolved) -> Double {
        func linear(_ channel: Float) -> Double {
            let value = Double(channel)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 *
            linear(color.blue)
    }
}
