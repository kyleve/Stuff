import BroadwayCore
import SwiftUI
import Testing
import WhereCore
@testable import WhereUI

@MainActor
struct WhereThemeOverridesTests {
    @Test func explicitZeroChangesOnlyTheSpecifiedField() {
        var sheet = WhereStylesheet.default
        sheet.locationWelcome.glow.opacity = 0.43
        sheet.locationWelcome.lift.opacity = 0.71
        var expected = sheet
        expected.locationWelcome.glow.opacity = 0

        var overrides = WhereThemeOverrides()
        overrides.welcome.glowOpacity = 0
        overrides.apply(to: &sheet)
        #expect(sheet == expected)
    }

    @Test func onboardingSurfaceOverridePreservesResolvedArtworkAndSpacing() {
        var sheet = WhereStylesheet.default
        sheet.onboarding.showsArtwork = false
        sheet.onboarding.contentSpacing = 37
        var expected = sheet
        expected.onboarding.usesOpaqueSurfaces = true

        var overrides = WhereThemeOverrides()
        overrides.onboarding.usesOpaqueSurfaces = true
        overrides.apply(to: &sheet)
        #expect(sheet == expected)
    }

    @Test func subwayTileworkIsScopedToLocationsAndPrimaryCards() throws {
        var context = BContext(traits: .system, themes: WhereThemes.current(theme: .subway))
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.xxxLarge)
        let sheet = try context.stylesheets.get(WhereStylesheet.self)
        #expect(sheet.locationsBackground.wall(for: .locations) != nil)
        #expect(sheet.locationsBackground.wall(for: .standard) == nil)
        #expect(sheet.locationsBackground.wall(for: .grouped) == nil)
        #expect(sheet.card[.elsewhere].mosaic == nil)
        #expect(sheet.card[.elsewhere].paper != nil)

        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility1)
        let accessible = try context.stylesheets.get(WhereStylesheet.self)
        for variant in [WhereStylesheet.CardStyle.Variant.regular, .column, .compact] {
            #expect(sheet.card[variant].mosaic?.usesNativeText == false)
            #expect(accessible.card[variant].mosaic?.usesNativeText == true)
            #expect(!sheet.card[variant].surface.usesReflection)
        }
    }
}
