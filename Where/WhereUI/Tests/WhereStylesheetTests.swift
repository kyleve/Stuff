import BroadwayCore
import BroadwayUI
import CoreGraphics
import SwiftUI
import TestHostSupport
import Testing
import UIKit
import WhereCore
@testable import WhereUI

/// Covers trait derivation, semantic constraints, and stylesheet calculations.
/// Component snapshots own authored appearance.
struct WhereStylesheetTests {
    @MainActor
    @Test func elsewhereRowUsesAQuietOutlineAndHonorsIncreaseContrast() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(WhereStylesheet.self)
        let paper = regular.card.elsewherePaper
        let outline = regular.elsewherePanel.rowOutline
        #expect(outline.opacity < paper.surface.outline.opacity)
        #expect(outline.width < paper.surface.outline.width)
        context.traitOverrides.accessibility = BAccessibility(isDarkerSystemColorsEnabled: true)
        let contrast = try context.stylesheets.get(WhereStylesheet.self).elsewherePanel.rowOutline
        #expect(contrast.opacity > outline.opacity)
        #expect(contrast.width > outline.width)
    }

    @Test func elsewhereDragRequiresDeliberateMovementTowardsTheOtherState() {
        let style = WhereStylesheet.ElsewherePanelStyle()
        let upward = CGSize(width: 0, height: -40)
        #expect(!style.shouldToggle(translation: upward, panelHeight: 0, isExpanded: false))
        #expect(style.shouldToggle(translation: upward, panelHeight: 100, isExpanded: false))
        #expect(!style.shouldToggle(translation: upward, panelHeight: 100, isExpanded: true))
        #expect(!style.shouldToggle(translation: upward, panelHeight: 600, isExpanded: false))
        #expect(!style.shouldToggle(
            translation: .init(width: 100, height: -70),
            panelHeight: 600,
            isExpanded: false,
        ))
        #expect(style.shouldToggle(
            translation: .init(width: 0, height: 70),
            panelHeight: 600,
            isExpanded: true,
        ))
    }

    @MainActor
    @Test(arguments: [false, true])
    func tooltipMaterialRespectsTransparencySeparatelyFromMotion(reducedMotion: Bool) throws {
        var context = BContext(traits: .system)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.large)
        context.traitOverrides.accessibility = BAccessibility(isReduceMotionEnabled: reducedMotion)
        let regular = try context.stylesheets.get(WhereStylesheet.self).tooltip
        context.traitOverrides.accessibility = BAccessibility(
            isReduceMotionEnabled: reducedMotion,
            isReduceTransparencyEnabled: true,
        )
        let reduced = try context.stylesheets.get(WhereStylesheet.self).tooltip
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility5)
        let enlarged = try context.stylesheets.get(WhereStylesheet.self).tooltip
        guard case let .frosted(color, opacity, blur) = regular.surface.fill,
              case let .frosted(other, strengthened, reducedBlur) = reduced.surface.fill,
              case let .frosted(largeColor, largeOpacity, largeBlur) = enlarged.surface.fill
        else {
            Issue.record("Standard should use the material at all sizes and settings")
            return
        }
        #expect(color == other)
        #expect(opacity < strengthened)
        #expect(blur == reducedBlur)
        #expect(largeBlur > reducedBlur)
        #expect(largeColor == other)
        #expect(largeOpacity == strengthened)
        #expect(regular.motion.reduceMotion == reducedMotion)
        #expect(reduced.motion.reduceMotion == reducedMotion)

        var themes = BThemes()
        themes[WhereTheme.self] = .alternate
        var flat = BContext(traits: .system, themes: themes)
        for reducedTransparency in [true, false] {
            flat.traitOverrides.accessibility = BAccessibility(
                isReduceMotionEnabled: reducedMotion,
                isReduceTransparencyEnabled: reducedTransparency,
            )
            let tooltip = try flat.stylesheets.get(WhereStylesheet.self).tooltip
            #expect(tooltip.motion.reduceMotion == reducedMotion)
            guard case .opaque = tooltip.surface.fill else {
                Issue.record("Flat must always use an opaque tooltip")
                return
            }
        }
    }

    @MainActor
    @Test(arguments: DynamicTypeSize.allCases)
    func launcherMatchesSwiftUIScaledMetric(size: DynamicTypeSize) throws {
        let box = ScaledDimensionProbeBox()
        let host = UIHostingController(rootView: ScaledDimensionProbe(box: box)
            .dynamicTypeSize(size))
        try show(host) { _ in
            try waitFor { box.value != nil }
            let measured = try #require(box.value)
            var context = BContext(traits: .system)
            context.traitOverrides.contentSizeCategory = .init(size)
            let sheet = try context.stylesheets.get(WhereStylesheet.self)
            let resolved = sheet.developerOverlay.launcher.diameter
            #expect(abs(measured - resolved) < 0.01)
        }
    }

    private let style = WhereStylesheet.default

    @MainActor
    @Test(
        arguments: [UIUserInterfaceSizeClass.unspecified, .compact, .regular],
        [UIUserInterfaceSizeClass.unspecified, .compact, .regular],
    )
    func historyPanePolicyFollowsSystemSizeClasses(
        horizontal: UIUserInterfaceSizeClass,
        vertical: UIUserInterfaceSizeClass,
    ) throws {
        var context = BContext(traits: .system)
        context.traitOverrides.horizontalSizeClass = BHorizontalSizeClass(horizontal)
        context.traitOverrides.verticalSizeClass = BVerticalSizeClass(vertical)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.large)
        let sheet = try context.stylesheets.get(WhereStylesheet.self)
        let expected: WhereStylesheet.AdaptivePaneStyle.Panes =
            horizontal == .regular && vertical == .regular ? .multiple : .single
        #expect(sheet.adaptivePane.panes == expected)
    }

    @MainActor
    @Test func accessibilityCollapsesHistoryPanesAndUnpinsTheTimelineOverview() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.horizontalSizeClass = .regular
        context.traitOverrides.verticalSizeClass = .regular
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.large)
        let regular = try context.stylesheets.get(WhereStylesheet.self)
        #expect(regular.adaptivePane.panes == .multiple)
        #expect(regular.timeline.overview.pinsToViewport)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility1)
        let accessible = try context.stylesheets.get(WhereStylesheet.self)
        #expect(accessible.adaptivePane.panes == .single)
        #expect(accessible.timeline.overview.pinsToViewport == false)
    }

    @MainActor
    @Test func onlyThePinnedCombinedRibbonTracksReading() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.large)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(WhereStylesheet.self).timeline
        #expect(regular.tracksReading)
        #expect(regular.reading.animation != nil)
        #expect(regular.reading.nodeStrokeWidth > regular.rail.nodeStrokeWidth)

        context.traitOverrides.accessibility = BAccessibility(isReduceMotionEnabled: true)
        let still = try context.stylesheets.get(WhereStylesheet.self).timeline
        #expect(still.tracksReading)
        #expect(still.reading.animation == nil)
        context.traitOverrides.accessibility = BAccessibility(shouldDifferentiateWithoutColor: true)
        let separate = try context.stylesheets.get(WhereStylesheet.self).timeline
        #expect(separate.ribbon.separatesRegions)
        #expect(!separate.tracksReading)
        context.traitOverrides.accessibility = BAccessibility()
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility1)
        let large = try context.stylesheets.get(WhereStylesheet.self).timeline
        #expect(!large.tracksReading)
    }

    @MainActor
    @Test func syncRowsGiveAccessibilityTextTheFullWidth() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.xxxLarge)
        let regular = try context.stylesheets.get(WhereStylesheet.self)
        #expect(regular.settings.syncRowLayout == .inline)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility1)
        let accessible = try context.stylesheets.get(WhereStylesheet.self)
        #expect(accessible.settings.syncRowLayout == .stacked)
    }

    @MainActor
    @Test func pickerSilhouettesRespondToTextSizeAndContrast() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.large)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(WhereStylesheet.self).regionPicker
        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility3)
        context.traitOverrides.accessibility = BAccessibility(isDarkerSystemColorsEnabled: true)
        let accessible = try context.stylesheets.get(WhereStylesheet.self).regionPicker
        #expect(regular.icon == style.settings.icon)
        #expect(regular.backgroundDarkening == 0)
        #expect(accessible.icon.size > regular.icon.size)
        #expect(accessible.backgroundDarkening > regular.backgroundDarkening)

        context.traitOverrides.contentSizeCategory = .init(DynamicTypeSize.accessibility5)
        let largest = try context.stylesheets.get(WhereStylesheet.self).regionPicker
        #expect(largest.icon.size == accessible.icon.size)
    }

    @Test func interactiveTargetsMeetMinimumSize() {
        #expect(style.elsewherePanel.minimumRowHeight >= 44)
        #expect(style.flightReviewPoint.minimumActionHeight >= 44)
        #expect(style.locationWelcome.accessory.minimumActionHeight >= 44)
        #expect(style.calendar.day.minHeight >= 44)
        #expect(style.locationForecast.controls.minimumHeight >= 44)
        #expect(style.regionPicker.colorSwatchMinWidth >= 44)
        #expect(style.regionPicker.glyphTileMinWidth >= 44)
        #expect(style.developerOverlay.panel.resizeGripSize >= 44)
        #expect(style.developerOverlay.menu.minRowHeight >= 44)
    }

    @MainActor
    @Test(arguments: RegionColorToken.allCases, [BMode.light, .dark])
    func elsewherePaperKeepsEveryRegionTextReadable(color: RegionColorToken, mode: BMode) throws {
        var context = BContext(traits: .system)
        context.traitOverrides.mode = mode
        let sheet = try context.stylesheets.get(WhereStylesheet.self)
        let paper = try #require(sheet.card[.elsewhere].paper)

        var environment = EnvironmentValues()
        environment.colorScheme = mode == .dark ? .dark : .light
        func luminance(_ color: Color) -> Double {
            let resolved = color.resolve(in: environment)
            func linear(_ channel: Float) -> Double {
                let value = Double(channel)
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(resolved.red)
                + 0.7152 * linear(resolved.green)
                + 0.0722 * linear(resolved.blue)
        }
        let ink = luminance(paper.contentTint.apply(to: color.color))
        let background = luminance(paper.surface.fill.base)
        let contrast = (max(ink, background) + 0.05) / (min(ink, background) + 0.05)
        #expect(contrast >= 4.5)
    }

    @MainActor
    @Test(arguments: [WhereTheme.standard, .alternate])
    func flightBannerRespectsAccessibilityAcrossThemes(theme: WhereTheme) throws {
        var themes = BThemes()
        themes[WhereTheme.self] = theme
        var context = BContext(traits: .system, themes: themes)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(WhereStylesheet.self).flightStatus
        #expect(regular.surface.usesReflection == (theme == .standard))
        #expect(regular.motion.planeTravel > 0)

        context.traitOverrides.accessibility = BAccessibility(isReduceMotionEnabled: true)
        let still = try context.stylesheets.get(WhereStylesheet.self).flightStatus
        #expect(still.motion.planeTravel == 0)
        #expect(still.motion.planePitch == 0)
        #expect(still.motion.lift == 0)
        #expect(still.motion.hiddenScale == 1)
        #expect(still.motion.layoutAnimation(showing: false) == nil)
        #expect(still.surface == regular.surface)

        context.traitOverrides.accessibility = BAccessibility(isReduceTransparencyEnabled: true)
        let opaque = try context.stylesheets.get(WhereStylesheet.self)
        #expect(opaque.flightStatus.usesOpaquePaper)
        #expect(!opaque.locationsBackground.showsInk)
        #expect(opaque.flightStatus.motion == regular.motion)
    }

    @MainActor
    @Test func movingDatesTakeOverOnlyBetweenTheLiveGridAndRibbon() {
        let sheet = WhereStylesheet.default
        let motion = sheet.yearModePicker.motion
        let ink = sheet.calendar.overview.regionBand.opacity
        #expect(motion.opacity(at: 0, calendarOpacity: ink) == 0)
        #expect(motion.opacity(at: 1, calendarOpacity: ink) == 0)
        #expect(motion.inkOpacity(in: .calendar, at: 1) == 1)
        #expect(motion.inkOpacity(in: .timeline, at: 1) == 1)
        #expect(motion.screenOpacity(at: 1) == 1)
        #expect(motion.screenOpacity(at: 0) == 0)
        var labelsFadedDuringFold = false
        for step in 1 ..< 100 {
            let progress = Double(step) / 100
            let travel = motion.travel(at: progress)
            #expect(motion.screenOpacity(at: progress) * motion
                .screenOpacity(at: 1 - progress) == 0)
            let ribbon = motion.inkOpacity(in: .timeline, at: progress)
            if travel == 1, ribbon < 1 {
                #expect(motion.opacity(at: progress, calendarOpacity: ink) == 1)
            }
            guard travel > 0, travel < 1 else { continue }
            #expect(ribbon == 0)
            let calendar = motion.inkOpacity(in: .calendar, at: 1 - progress)
            if motion.pose(month: 1, at: travel).horizontal > 0 {
                #expect(calendar == 0)
            } else if calendar > 0, calendar < 1 {
                labelsFadedDuringFold = true
            }
            #expect(motion.opacity(at: progress, calendarOpacity: ink) > 0)
        }
        #expect(labelsFadedDuringFold)
    }

    @MainActor
    @Test func monthsFoldInSequenceAndOnlyReboundAfterGathering() throws {
        let motion = WhereStylesheet.default.yearModePicker.motion
        let samples = (0 ... 100).map { motion.travel(at: Double($0) / 100) }
        let january = samples.map { motion.pose(month: 1, at: $0) }
        let december = samples.map { motion.pose(month: 12, at: $0) }
        #expect(zip(january, december).contains { $0.fold > 0 && $1.fold == 0 })
        for poses in [january, december] {
            #expect(poses.contains { $0.fold > 0 && $0.horizontal == 0 && $0.offsetY > 0 })
            #expect(poses
                .contains { $0.fold < 1 && $0.horizontal > 0 && $0.vertical > $0.horizontal })
            let landing = try #require(poses.firstIndex { $0.compression > 0 })
            #expect(poses[landing...].allSatisfy { $0.horizontal == 1 && $0.vertical == 1 })
            #expect(poses[landing...].contains { $0.compression < 0 })
            #expect(poses.last?.compression == 0)
        }
    }

    @MainActor
    @Test func reduceMotionRemovesSpatialTransitions() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(WhereStylesheet.self)
        #expect(regular.card.dayCount.transition(days: 148) == .numericText(value: 148))
        #expect(regular.onboarding.welcome.reveal == .zoom)
        #expect(regular.yearModePicker.motion.selection != nil)

        context.traitOverrides.accessibility = BAccessibility(isReduceMotionEnabled: true)
        let reduced = try context.stylesheets.get(WhereStylesheet.self)
        #expect(reduced.card.dayCount.transition(days: 148) == .opacity)
        #expect(regular.calendar.inspection.lift != nil)
        #expect(reduced.calendar.inspection.lift == nil)
        #expect(reduced.locationsDetail.calendarScale == nil)
        #expect(regular.resolutionSeal.usesSpatialMotion)
        #expect(!reduced.resolutionSeal.usesSpatialMotion)
        #expect(regular.plannedStayMotion.usesSpatialMotion)
        #expect(!reduced.plannedStayMotion.usesSpatialMotion)
        #expect(regular.regionPicker.preview.usesSpatialMotion)
        #expect(!reduced.regionPicker.preview.usesSpatialMotion)
        #expect(regular.elsewherePanel.recessionScale != nil)
        #expect(reduced.elsewherePanel.recessionScale == nil)
        #expect(reduced.elsewherePanel.animation == reduced.motion.reducedReveal)
        #expect(reduced.locationWelcome.motion.usesSpatialMotion == false)
        #expect(reduced.onboarding.welcome.reveal == .crossfade)
        #expect(reduced.yearModePicker.motion.selection == nil)
        #expect(reduced.onboarding.welcome.revealAnimation == reduced.motion.reducedReveal)
    }

    @MainActor
    @Test func reduceTransparencyReplacesOnboardingArtworkWithOpaqueSurfaces() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.accessibility = BAccessibility()
        let regular = try context.stylesheets.get(WhereStylesheet.self).onboarding
        #expect(regular.showsArtwork)
        #expect(!regular.usesOpaqueSurfaces)

        context.traitOverrides.accessibility = BAccessibility(isReduceTransparencyEnabled: true)
        let reduced = try context.stylesheets.get(WhereStylesheet.self).onboarding
        #expect(!reduced.showsArtwork)
        #expect(reduced.usesOpaqueSurfaces)
        #expect(reduced.footer.backgroundOpacity == 1)
    }

    @Test(arguments: [1, 19, 52, 144])
    func welcomeSweepStaggersMarksWithinOneDuration(count: Int) {
        let motion = style.locationWelcome.motion
        for sweep in [motion.flipboard, motion.border] {
            let time = sweep.delay + sweep.step / 2
            let progress = (0 ..< count).map { sweep.progress(at: $0, count: count, elapsed: time) }
            #expect(progress[0] > 0 && progress[0] < 1)
            if count > 1 {
                #expect(progress[0] > progress[1])
                #expect(progress[count - 1] == 0)
            }
            #expect(sweep.progress(at: count - 1, count: count, elapsed: sweep.duration) == 1)
        }
    }

    @Test func welcomePrintBouncesAndSettlesAtItsOriginalSize() {
        let motion = style.locationWelcome.motion
        let samples = (0 ... 100).map { motion.printDuration * Double($0) / 100 }
        let border = samples.map { motion.borderScale(at: 0, count: 100, elapsed: $0) }
        let watermark = samples.map { motion.watermark.scale(at: $0) }
        #expect(border.first == 0)
        #expect(watermark.first == motion.watermark.initialScale)
        #expect(motion.watermark.opacity(at: 0) == 0)
        #expect(motion.watermark.opacity(at: motion.printDuration) == 1)
        for scales in [border, watermark] {
            #expect(scales.contains { $0 > 1 })
            #expect(scales.last == 1)
        }
    }

    @Test func staggeredRevealRespectsMotionAndOrder() {
        let reveal = WhereStylesheet.Motion.StaggeredReveal(
            animation: .linear(duration: 1),
            verticalOffset: 8,
            delay: 0.25,
        )
        let hidden = reveal.presentation(isRevealed: false, motionIsStatic: false, order: 2)
        #expect(hidden.opacity == 0)
        #expect(hidden.verticalOffset == 8)
        #expect(hidden.animation == .linear(duration: 1).delay(0.5))
        #expect(reveal.presentation(isRevealed: false, motionIsStatic: true, order: 2) == .visible)
    }

    @Test func widgetExamplesFitSmallContainersAndConstrainLargeOnes() {
        var widgets = style.featureDiscovery.widgets
        widgets.device.padding = 15
        widgets.device.contentMaxWidth = 600
        widgets.device.regularContentWidth = 300
        #expect(widgets.contentWidth(in: 400) == 370)
        #expect(widgets.contentWidth(in: 800) == 300)
    }

    @MainActor
    @Test func separatesRibbonRegionsWithoutColorDifferentiation() throws {
        var context = BContext(traits: .system)
        context.traitOverrides.accessibility = BAccessibility(
            shouldDifferentiateWithoutColor: true,
        )
        let resolved = try context.stylesheets.get(WhereStylesheet.self)
        #expect(resolved.timeline.overview.pinsToViewport == false)
        #expect(resolved.timeline.ribbon.separatesRegions)
    }
}

/// Exercises the Where app root across the WhereUI–BroadwayUI boundary.
@MainActor
struct WhereStylesheetEnvironmentTests {
    @Test func fallsBackToDefaultWithoutAContext() {
        #expect(EnvironmentValues().stylesheet == .default)
    }

    /// Duplicate Broadway key identities once made this lookup return the
    /// default even after the root supplied a stylesheet.
    @Test func updatesResolvedStylesWithEnvironmentChanges() throws {
        let box = StylesheetProbeBox()
        func content(size: DynamicTypeSize) -> some View {
            StylesheetProbe(box: box).whereBroadwayRoot().dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: content(size: .large))
        try show(host) { _ in
            try waitFor { box.sheet?.locationForecast.header.layout == .inline }
            host.rootView = content(size: .accessibility3)
            try waitFor { box.sheet?.locationForecast.header.layout == .stacked }
            host.rootView = content(size: .large)
            try waitFor { box.sheet?.locationForecast.header.layout == .inline }
        }
    }

    @Test func scopedTraitsResolveCoordinatedStyles() throws {
        let box = StylesheetProbeBox()
        let host = UIHostingController(rootView: StylesheetProbe(box: box)
            .bContentSizeCategory(.small)
            .bTraitOverrides { _, overrides in
                overrides.accessibility = BAccessibility(isReduceMotionEnabled: true)
            }
            .whereBroadwayRoot()
            .dynamicTypeSize(.accessibility3))
        try show(host) { _ in
            try waitFor { box.sheet != nil }
            let sheet = try #require(box.sheet)
            #expect(sheet.locationForecast.header.layout == .inline)
            #expect(sheet.launch.reveal == .crossfade)
        }
    }
}

private final class StylesheetProbeBox {
    var sheet: WhereStylesheet?
}

private struct StylesheetProbe: View {
    let box: StylesheetProbeBox

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        Color.clear
            .onChange(of: stylesheet, initial: true) { _, value in box.sheet = value }
    }
}

private final class ScaledDimensionProbeBox {
    var value: CGFloat?
}

private struct ScaledDimensionProbe: View {
    let box: ScaledDimensionProbeBox
    @ScaledMetric(relativeTo: .title2)
    private var diameter = WhereStylesheet.default.developerOverlay.launcher.diameter

    var body: some View {
        Color.clear.onChange(of: diameter, initial: true) { _, value in
            box.value = value
        }
    }
}
