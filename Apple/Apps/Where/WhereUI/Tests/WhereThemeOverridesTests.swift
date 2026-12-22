import Testing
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
}
