import BroadwayCore
import SwiftUI
import Testing
import WhereCore
@testable import WhereUI

@MainActor
struct WhereFlatThemeTests {
    @Test(arguments: [BMode.light, .dark])
    func increasedContrastStrengthensTheCardOutline(mode: BMode) {
        var traits = BTraits.system
        traits.mode = mode
        traits.accessibility = BAccessibility()
        let regular = WhereFlatTheme.overrides(traits: traits, base: .default)
        traits.accessibility = BAccessibility(isDarkerSystemColorsEnabled: true)
        let increased = WhereFlatTheme.overrides(traits: traits, base: .default)
        guard case let .matte(regularCard)? = regular.card.regular.surface,
              case let .matte(increasedCard)? = increased.card.regular.surface
        else {
            Issue.record("Flat requires matte card surfaces")
            return
        }
        #expect(increasedCard.outline.opacity > regularCard.outline.opacity)
    }

    @Test func inheritsPaperAndPrivacyOutlineFromSuppliedBase() throws {
        var base = WhereStylesheet.default
        base.card.elsewherePaper.surface.fill.base = .purple
        base.privacyPassportCard.outlineOpacity = 0.83
        base.privacyPassportCard.outlineWidth = 2.25
        var traits = BTraits.system
        traits.accessibility = BAccessibility()
        let overrides = WhereFlatTheme.overrides(traits: traits, base: base)
        let elsewhere = try #require(overrides.elsewhere.surface)
        let privacy = try #require(overrides.privacy.surface)
        guard case let .matte(passport) = privacy else {
            Issue.record("Flat requires matte paper and passport surfaces")
            return
        }
        #expect(elsewhere.fill.base == .purple)
        #expect(passport.outline.opacity == 0.83)
        #expect(passport.outline.width == 2.25)
    }

    @Test(arguments: [BMode.light, .dark], [false, true])
    func themeAssemblyPreservesSharedTraitResults(mode: BMode, reduceTransparency: Bool) throws {
        var traits = BTraits.system
        traits.mode = mode
        traits.contentSizeCategory = .accessibilityExtraExtraExtraLarge
        traits.accessibility = BAccessibility(
            isReduceMotionEnabled: true,
            isReduceTransparencyEnabled: reduceTransparency,
        )
        let standardContext = BContext(
            traits: traits,
            themes: WhereThemes.current(theme: .standard),
        )
        let flatContext = BContext(traits: traits, themes: WhereThemes.current(theme: .alternate))
        let base = try standardContext.stylesheets.get(WhereStylesheet.self)
        let flat = try flatContext.stylesheets.get(WhereStylesheet.self)
        #expect(flat.locationForecast.header.layout == base.locationForecast.header.layout)
        #expect(flat.locationWelcome.motion == base.locationWelcome.motion)
        #expect(flat.locationsBackground == base.locationsBackground)
        #expect(flat.card.regular.padding == base.card.regular.padding)
        #expect(flat.calendar == base.calendar)
        guard case let .matte(paper) = flat.card[.elsewhere].surface else {
            Issue.record("Flat must resolve after shared traits")
            return
        }
        #expect(paper.fill.base == base.card.elsewherePaper.surface.fill.base)
        #expect(flat.card[.elsewhere].glow.opacity == 0)
        #expect(flat.card[.elsewhere].lift.opacity == 0)
        #expect(flat.card[.elsewhere].contentTint == base.card[.elsewhere].contentTint)
        #expect(flat.card[.elsewhere].showsProgress == false)
    }
}
