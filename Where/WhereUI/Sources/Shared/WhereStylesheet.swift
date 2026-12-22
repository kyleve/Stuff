import BroadwayCore
import BroadwayUI
import CoreGraphics
import SwiftUI
import WhereCore
import WherePresentation
import WhereWidgetUI

/// The Where app's design tokens, resolved as a Broadway ``BStylesheet``.
///
/// Most tokens are the fixed geometry migrated from the former `UIConstants`; a
/// slice derives from the ``BContext`` traits handed to `init(context:)` (e.g.
/// larger tap targets at accessibility Dynamic Type sizes, a flatter card under
/// Reduce Transparency). Views read the active tokens from the environment via
/// `@Environment(\.stylesheet)` (seeded by `.broadwayRoot` at the app root);
/// callers off the `View` tree (layout helpers, tests) use ``default``.
struct WhereStylesheet: BStylesheet {
    var theme = WhereTheme.standard
    var spacing = Spacing()
    var size = Size()
    var card = CardStyles.standard
    var locationsBackground = LocationsBackgroundStyle()
    var locationsDetail = LocationsDetailStyle.standard
    var elsewherePanel = ElsewherePanelStyle()
    var locationCardStack = LocationCardStackStyle.standard
    var locationWelcome = LocationWelcomeStyle.standard
    var flightStatus = FlightStatusStyle()
    var flightReviewPoint = FlightReviewPointStyle()
    var calendar = CalendarStyle.standard
    var tooltip: BTooltipStyle
    var appIcon = AppIconStyle.standard
    var timeline = TimelineStyle.standard
    var regionMap = RegionMapStyle.standard
    var regionPicker = RegionPickerStyle.standard
    var evidence = EvidenceStyle.standard
    var locationForecast = LocationForecastStyle.standard
    var plannedStayMotion = PlannedStayMotion.standard
    var palette = Palette.standard
    var motion = Motion.standard
    var launch = LaunchStyle.standard
    var typography = Typography.standard
    var onboarding = OnboardingStyle()
    var themePicker = ThemePickerStyle()
    var yearModePicker = YearModePickerStyle()
    var loggedDay = LoggedDayStyle()
    var contentRoot = ContentRootStyle()
    var adaptivePane = AdaptivePaneStyle()
    var settings = SettingsStyle.standard
    var featureDiscovery = FeatureDiscoveryStyle.standard
    var passportSeal = PassportSealStyle.standard
    var resolutionSeal = ResolutionSealMotion.standard
    var privacyPassportCard = PrivacyPassportCardStyle.standard
    var openSourceStamp = StampBannerStyle.openSource
    var plannedStayWarningStamp = StampBannerStyle.plannedStayWarning
    var developerOverlay = DeveloperOverlayStyle.standard
    var deviceLayoutLab = DeviceLayoutLabStyle()

    private init(tooltip: BTooltipStyle, largeText: Bool, reduceTransparency: Bool) {
        self.tooltip = tooltip
        // Larger month headings need more diffusion behind the close control.
        self.tooltip.surface.fill = .frosted(
            tint: Color(uiColor: .systemBackground),
            opacity: reduceTransparency ? 0.8 : 0.1,
            blurScale: largeText ? 2 / 3 : 1 / 3,
        )
    }

    init(context: SlicingContext) throws {
        try self.init(
            tooltip: context.stylesheets.get(BTooltipStyle.self),
            largeText: context.traits.contentSizeCategory.isAccessibilitySize,
            reduceTransparency: context.traits.accessibility.isReduceTransparencyEnabled,
        )
        // Start from the fixed scale (property defaults), then adjust the slice
        // of tokens that should react to the current traits. Everything else
        // stays constant, so a default/system context reproduces `default`.
        let traits = context.traits
        theme = context.themes[WhereTheme.self]
        adaptivePane.selection.borderTint
            .color = BModeVarying(light: Color.black, dark: .white)[traits.mode]

        if traits.horizontalSizeClass == .regular,
           traits.verticalSizeClass == .regular,
           !traits.contentSizeCategory.isAccessibilitySize
        {
            adaptivePane.panes = .multiple
        }

        let pickerIconSize = BScaledDimension.value(
            regionPicker.icon.size,
            relativeTo: .body,
            category: traits.contentSizeCategory,
        )
        // At accessibility sizes the native toggle reserves a narrow label column.
        regionPicker.icon.size = min(pickerIconSize, 48)

        developerOverlay.launcher.diameter = BScaledDimension.value(
            developerOverlay.launcher.diameter,
            relativeTo: .title2,
            category: traits.contentSizeCategory,
        )

        // Grow day-grid tap targets at accessibility Dynamic Type sizes.
        if traits.contentSizeCategory.isAccessibilitySize {
            onboarding.contentSpacing = 20
            locationWelcome.accessory.copy = .compact
            locationForecast.header.layout = .stacked
            locationForecast.row.layout = .stacked
            locationForecast.controls.layout = .stacked
            privacyPassportCard.headerLayout = .stacked
            privacyPassportCard.disclosure.layout = .stacked
            themePicker.layout = .stacked
            yearModePicker.layout = .stacked
            loggedDay.layout = .stacked
            settings.syncRowLayout = .stacked
            openSourceStamp.layout = .stacked
            plannedStayWarningStamp.layout = .stacked
            featureDiscovery.appIcon.layout = .stacked
            featureDiscovery.regionStyle.layout = .stacked
            featureDiscovery.shareSheet = .accessible
            featureDiscovery.evidenceArchive = .accessible
            calendar.overview.columns = 1
            calendar.overview.dayHeight = 28
            calendar.overview.dayFontSize = 16
            calendar.overview.titleFontSize = 22
            calendar.day.minHeight = 56
            calendar.day.numberFontSize = 24
            calendar.day.numberSize = 36
            calendar.month.weekdayFontSize = 14
            calendar.month.stacksFooter = true
            calendar.inspection.abbreviatesDate = true
            calendar.inspection.minimumDetailsHeight = 56
            // The scaled symbol already fills most of the button at large sizes.
            calendar.inspection.closeTargetOutset = 5
            timeline.overview.pinsToViewport = false
            timeline.row.stacksDayCount = true
            featureDiscovery.siri.bubble.indent = 0
        }

        // Give every region a consistently labeled ribbon band when tint
        // alone is not an acceptable differentiator.
        if traits.accessibility.shouldDifferentiateWithoutColor {
            timeline.overview.pinsToViewport = false
            timeline.ribbon.separatesRegions = true
        }

        // Reduce Transparency flattens the cards: drop the decorative rim-glow
        // layer (the translucent halo) on both card variants.
        if traits.accessibility.isReduceTransparencyEnabled {
            flightStatus.usesOpaquePaper = true
            onboarding.usesOpaqueSurfaces = true
            onboarding.showsArtwork = false
            onboarding.footer.backgroundOpacity = 1
            locationForecast.summary.usesOpaquePaper = true
            locationForecast.summary.shadowOpacity = 0
            locationsBackground.showsInk = false
            card.regular.glow.radius = 0
            card.compact.glow.radius = 0
            card.constellation.haloOpacity = 0
            privacyPassportCard.disclosure.fillOpacity = 0.16
        }

        if traits.accessibility.isDarkerSystemColorsEnabled {
            flightStatus.explanationOpacity = 1
            regionPicker.backgroundDarkening = 0.25
            elsewherePanel.rowOutline = .init(opacity: 0.32, width: 1)
            locationForecast.ink = .increasedContrast
            openSourceStamp.ink = .increasedContrast
            plannedStayWarningStamp.ink = .increasedContrast
        }

        // Reduce Motion stops the cards' day count rolling its digits; it
        // crossfades to the new number instead.
        if traits.accessibility.isReduceMotionEnabled {
            resolutionSeal.usesSpatialMotion = false
            plannedStayMotion.usesSpatialMotion = false
            flightStatus.motion = .reduced
            regionPicker.selectionAnimation = nil
            regionPicker.preview.usesSpatialMotion = false
            calendar.overview.usesSpatialMotion = false
            calendar.inspection.lift = nil
            yearModePicker.motion.usesSpatialMotion = false
            launch.reveal = .crossfade
            launch.revealAnimation = motion.reducedReveal
            onboarding.welcome.reveal = .crossfade
            onboarding.welcome.revealAnimation = motion.reducedReveal
            launch.captionAnimation = nil
            settings.flashAnimation = nil
            card.dayCount = .reducedMotion
            locationCardStack.overtake = .reducedMotion
            locationsDetail = .reducedMotion
            elsewherePanel.recessionScale = nil
            elsewherePanel.animation = motion.reducedReveal
            locationWelcome.motion = .reduced
            timeline.reading.animation = nil
            developerOverlay.menu.motion = .reduced
        }

        // Pale, luminosity-only ink lifts the background security print off
        // dark glass without changing its hue or saturation on touch.
        if traits.mode == .dark {
            calendar.overview.regionBand.opacity = 0.55
            calendar.overview.regionBand.planned.fillOpacity = 0.24
            calendar.overview.regionBand.planned.hatchOpacity = 0.85
            locationForecast.summary.ink = Color(white: 0.78)
            locationForecast.summary.paper = Color(white: 0.16)
            settings.iconForeground = .black
            card.securityPrint = .dark
            card.elsewherePaper = .dark
            featureDiscovery.siri.accent = Color(white: 0.42)
        }

        // Resolve theme finishes after shared traits so they retain their depth cues.
        let overrides = WhereThemeOverrides.resolve(theme: theme, traits: traits, base: self)
        overrides.apply(to: &self)
    }

    /// The fixed token set: the fallback used off the `View` tree (layout
    /// helpers, tests) and when no Broadway root has seeded a context.
    static let `default` = WhereStylesheet(
        tooltip: .default,
        largeText: false,
        reduceTransparency: false,
    )
}

// MARK: - Flight status

extension WhereStylesheet {
    struct FlightStatusStyle: Equatable {
        var padding: CGFloat = 18
        var driftInset: CGFloat = 14
        var explanationOpacity: Double = 0.75
        var spacing: CGFloat = 8
        var cornerRadius: CGFloat = 26
        var titleFont = Font.system(.title3, design: .serif, weight: .bold)
        var bodyFont = Font.subheadline
        var surface = SurfaceTreatment.reflective
        var usesOpaquePaper = false
        var paper = Color(uiColor: .secondarySystemGroupedBackground)
        var ink = Color.primary
        var route = Route()
        var motion = Motion()

        var shape: RoundedRectangle {
            RoundedRectangle(cornerRadius: cornerRadius)
        }

        struct Route: Equatable {
            var font = Font.system(size: 21, weight: .medium)
            var spacing: CGFloat = 4
            var endpointFont = Font.system(.caption, design: .rounded, weight: .bold)
            var endpointWidth: CGFloat = 20
            var endpointHorizontalInset: CGFloat = 7
            var endpointVerticalInset: CGFloat = 4
            var endpointOpacity: Double = 0.22
            var dashSize = CGSize(width: 4, height: 1.5)
            var dashCount = 3
            var dashOpacity: Double = 0.4
        }

        struct Motion: Equatable {
            var usesSpatialMotion = true
            var reveal: Animation = .smooth(duration: 0.38)
            var departure: Animation = .easeIn(duration: 0.4)
            var planeArrival: Animation = .spring(duration: 0.62, bounce: 0.13).delay(0.12)
            var planeDeparture: Animation = .easeInOut(duration: 0.32)
            var hiddenScale: CGFloat = 0.95
            var lift: CGFloat = 12
            var planeTravel: CGFloat = 50
            var planePitch: Double = 15

            func layoutAnimation(showing: Bool) -> Animation? {
                guard usesSpatialMotion else { return nil }
                return showing ? reveal : departure
            }

            static let reduced = Self(
                usesSpatialMotion: false,
                reveal: .easeOut(duration: 0.2),
                departure: .easeOut(duration: 0.2),
                hiddenScale: 1,
                lift: 0,
                planeTravel: 0,
                planePitch: 0,
            )
        }
    }

    struct FlightReviewPointStyle: Equatable {
        var titleFont = Font.headline
        var detailFont = Font.caption
        var minimumActionHeight: CGFloat = 44
        var mapCornerRadius: CGFloat = 12
    }
}

// MARK: - Location welcome

extension WhereStylesheet {
    /// Appearance and motion for the live-region welcome over Locations.
    struct LocationWelcomeStyle: Equatable {
        var surface = SurfaceTreatment.reflective
        var stamp = Stamp()
        var ink = TintAdjustment(color: .primary, fraction: 0.28)
        var titleFont = Font.system(.title, design: .serif, weight: .bold)
        var messageFont = Font.subheadline
        var messageOpacity = 0.72
        var maxWidth: CGFloat
        var cornerRadius: CGFloat
        var padding: CGFloat
        var contentSpacing: CGFloat
        var paperOpacity: Double
        var scrimOpacity: Double
        var glassTintOpacity: Double
        var glow: Shadow
        var lift: Shadow
        var close: Close
        var accessory: Accessory
        var motion: Motion

        struct Shadow: Equatable {
            var opacity: Double
            var radius: CGFloat
            var offsetY: CGFloat = 0
        }

        struct Close: Equatable {
            var surface = SurfaceTreatment.reflective
            var offset: CGSize
            var tintOpacity: Double
            var glow: Shadow
            var lift: Shadow
        }

        struct Accessory: Equatable {
            enum Copy: Equatable {
                case full
                case compact
            }

            var copy = Copy.full
            var contentSpacing: CGFloat
            var horizontalPadding: CGFloat
            var verticalPadding: CGFloat
            var minimumActionHeight: CGFloat
            var symbolSize: CGFloat
            var titleFont: Font
        }

        struct Motion: Equatable {
            var stamp = Stamp()
            var border = Sweep(delay: 0.10, travel: 0.80, step: 0.28)
            var flipboard = Sweep(delay: 0.16, travel: 0.66, step: 0.32)
            var watermark = Watermark()
            var arrival: Movement
            var departure: Movement
            var scrimAnimation: Animation
            var usesSpatialMotion: Bool

            struct Movement: Equatable {
                var animation: Animation
                var scale: CGFloat
                var rotationDegrees: Double
                var pitchDegrees = 0.0
                var verticalOffset: CGFloat

                var transition: AnyTransition {
                    .modifier(
                        active: LocationWelcomeTransitionModifier(
                            scale: scale,
                            rotationDegrees: rotationDegrees,
                            pitchDegrees: pitchDegrees,
                            verticalOffset: verticalOffset,
                        ),
                        identity: LocationWelcomeTransitionModifier(
                            scale: 1,
                            rotationDegrees: 0,
                            pitchDegrees: 0,
                            verticalOffset: 0,
                        ),
                    )
                    .combined(with: .opacity)
                }
            }

            var transition: AnyTransition {
                .asymmetric(
                    insertion: (usesSpatialMotion ? arrival.transition : .opacity)
                        .animation(arrival.animation),
                    removal: (usesSpatialMotion ? departure.transition : .opacity)
                        .animation(departure.animation),
                )
            }

            static let standard = Motion(
                arrival: Movement(
                    animation: .spring(duration: 0.42, bounce: 0.24),
                    scale: 0.82,
                    rotationDegrees: -6,
                    pitchDegrees: 24,
                    verticalOffset: 96,
                ),
                departure: Movement(
                    animation: .easeIn(duration: 0.28),
                    scale: 0.72,
                    rotationDegrees: 9,
                    pitchDegrees: -35,
                    verticalOffset: -144,
                ),
                scrimAnimation: .easeOut(duration: 0.16),
                usesSpatialMotion: true,
            )

            static let reduced = Motion(
                arrival: Movement(
                    animation: .easeInOut(duration: 0.16),
                    scale: 1,
                    rotationDegrees: 0,
                    verticalOffset: 0,
                ),
                departure: Movement(
                    animation: .easeInOut(duration: 0.16),
                    scale: 1,
                    rotationDegrees: 0,
                    verticalOffset: 0,
                ),
                scrimAnimation: .easeInOut(duration: 0.16),
                usesSpatialMotion: false,
            )
        }

        static let standard = LocationWelcomeStyle(
            maxWidth: 390,
            cornerRadius: 30,
            padding: 24,
            contentSpacing: 16,
            paperOpacity: 0.92,
            scrimOpacity: 0.28,
            glassTintOpacity: 0.2,
            glow: Shadow(opacity: 0.16, radius: 22),
            lift: Shadow(opacity: 0.18, radius: 12, offsetY: 6),
            close: Close(
                offset: CGSize(width: 8, height: -8),
                tintOpacity: 0.24,
                glow: .init(opacity: 0.28, radius: 8),
                lift: .init(opacity: 0.22, radius: 5, offsetY: 3),
            ),
            accessory: Accessory(
                contentSpacing: 10,
                horizontalPadding: 12,
                verticalPadding: 8,
                minimumActionHeight: 44,
                symbolSize: 16,
                titleFont: .subheadline.weight(.semibold),
            ),
            motion: .standard,
        )
    }
}

// MARK: - Locations detail

extension WhereStylesheet {
    struct ElsewherePanelStyle: Equatable {
        var animation = Animation.smooth(duration: 0.32)
        var recessionScale: CGFloat? = 0.965
        var primaryOpacity = 0.48
        var fadeHeight: CGFloat = 76
        var rowOutline = MatteSurface.Outline(opacity: 0.12, width: 0.5)
        var minimumRowHeight: CGFloat = 48
        var dragThreshold: CGFloat = 56
        var cornerRadius: CGFloat = 22

        func rowSurface(paper: CardStyle.Paper) -> SurfaceTreatment {
            var surface = paper.surface
            surface.outline = rowOutline
            return .matte(surface)
        }

        var transition: AnyTransition {
            recessionScale == nil ? .opacity : .move(edge: .bottom)
        }

        func shouldToggle(translation: CGSize, panelHeight: CGFloat, isExpanded: Bool) -> Bool {
            // The first drag can end before SwiftUI measures the list.
            let threshold = panelHeight > 0 ? min(dragThreshold, panelHeight / 3) : dragThreshold
            let distance = isExpanded ? translation.height : -translation.height
            return distance > max(threshold, abs(translation.width))
        }
    }

    struct LocationsDetailStyle: Equatable {
        var animation: Animation
        var calendarScale: CGFloat?

        static let standard = LocationsDetailStyle(
            animation: .smooth(duration: 0.3),
            calendarScale: 0.86,
        )

        static let reducedMotion = LocationsDetailStyle(
            animation: Motion.standard.reducedReveal,
            calendarScale: nil,
        )
    }
}

// MARK: - Location card stack

extension WhereStylesheet {
    /// Motion owned by the ranked Locations-card container. Card appearance
    /// remains in ``CardStyles``; this style describes how complete cards move
    /// when the same two regions reverse rank while the surface is visible.
    struct LocationCardStackStyle: Equatable {
        var overtake: OvertakeMotion

        /// The winner's lift, passing arc, and rubber-stamp settle. The stored
        /// primitives keep the DEBUG lab directly tunable.
        struct OvertakeMotion: Equatable {
            var duration: Double
            var bounce: Double
            var lateralArc: CGFloat
            var liftScale: CGFloat
            var rotationDegrees: Double
            var settleScale: CGFloat
            var minimumOpacity: Double
            var usesSpatialMotion: Bool

            static let durationRange = 0.3 ... 1.2
            static let bounceRange = 0.0 ... 0.5
            static let lateralArcRange: ClosedRange<CGFloat> = 0 ... 48
            static let liftScaleRange: ClosedRange<CGFloat> = 1 ... 1.08
            static let rotationRange = 0.0 ... 6.0
            static let settleScaleRange: ClosedRange<CGFloat> = 0.92 ... 1

            static let standard = OvertakeMotion(
                duration: 0.72,
                bounce: 0.18,
                lateralArc: 18,
                liftScale: 1.03,
                rotationDegrees: 1.5,
                settleScale: 0.975,
                minimumOpacity: 1,
                usesSpatialMotion: true,
            )

            /// Reduce Motion keeps the delayed data reveal but removes travel,
            /// scale, and rotation. A brief fade still emphasizes the new lead.
            static let reducedMotion = OvertakeMotion(
                duration: 0.2,
                bounce: 0,
                lateralArc: 0,
                liftScale: 1,
                rotationDegrees: 0,
                settleScale: 1,
                minimumOpacity: 0.82,
                usesSpatialMotion: false,
            )
        }

        static let standard = LocationCardStackStyle(overtake: .standard)
    }
}

// MARK: - Location forecast

extension WhereStylesheet {
    /// Passport-visa appearance for the annual estimate shared by Locations,
    /// calendars, and Estimated Time feature discovery.
    struct LocationForecastStyle: Equatable {
        var cornerRadius: CGFloat
        var padding: CGFloat
        var rowSpacing: CGFloat
        var expansionAnimation: Animation
        var surface: Surface
        var header: Header
        var row: Row
        var progress: Progress
        var controls: Controls
        var ink: Ink
        var summary = Summary()

        /// The quiet glass finish used by the collapsible Locations summary.
        struct Summary: Equatable {
            var artwork = Artwork()
            var cornerRadius: CGFloat = 28
            var padding: CGFloat = 22
            var ink = Color(white: 0.36)
            var treatment = SurfaceTreatment.reflective
            var paper = Color(white: 0.94)
            var usesOpaquePaper = false
            var glassTintOpacity: Double = 0.06
            var outlineColor = Color.black.opacity(0.14)
            var outlineWidth: CGFloat = 1
            var shadowOpacity: Double = 0.06
            var shadowRadius: CGFloat = 8
            var shadowOffsetY: CGFloat = 3
            var rosetteOpacity: Double = 0.035
            var rosette = CardStyle.Rosette(
                wobble: 0.04,
                lineWidth: 0.5,
                primaryRingSpacing: 12,
                secondaryRingSpacing: 17,
            )
            var border = CardStyle.RegionShape.SecurityBorder(
                inset: 7,
                glyphSize: 7,
                spacing: 12,
                opacity: 0.18,
            )

            struct Artwork: Equatable {
                var widthFraction: CGFloat = 0.62
                var inset: CGFloat = 16
                var gap: CGFloat = 8
                var leadingOpacity: Double = 0.18
                var silhouette = CardStyle.RegionShape.Artwork(
                    center: CGPoint(x: 0.5, y: 0.5),
                    extent: CGSize(width: 0.9, height: 0.9),
                    scale: 1,
                    fillOpacity: 0.11,
                    stroke: .init(opacity: 0.22, width: 0.7),
                )
            }
        }

        struct Surface: Equatable {
            var outlineWidth: CGFloat
            var inset: CGFloat
            var microprintGlyphSize: CGFloat
            var microprintSpacing: CGFloat
            var rosetteWobble: CGFloat
            var rosetteLineWidth: CGFloat
            var primaryRingSpacing: CGFloat
            var secondaryRingSpacing: CGFloat
            var shadowColor: Color
            var shadowRadius: CGFloat
            var shadowOffsetY: CGFloat
        }

        struct Header: Equatable {
            var layout = ContentLayout.inline
            var contentSpacing: CGFloat
            var textSpacing: CGFloat
            var titleFont: Font
            var elapsedFont: Font
            var minimumHeight: CGFloat
        }

        struct Row: Equatable {
            var layout = ContentLayout.inline
            var cornerRadius: CGFloat
            var padding: CGFloat
            var contentSpacing: CGFloat
            var estimateSpacing: CGFloat
            var regionFont: Font
            var estimateFont: Font
            var detailFont: Font
            var outlineWidth: CGFloat
        }

        struct Progress: Equatable {
            var height: CGFloat
            var hatchSpacing: CGFloat
            var hatchLineWidth: CGFloat
        }

        struct Controls: Equatable {
            var layout = ContentLayout.inline
            var expandsClearAction: Bool {
                layout == .stacked
            }

            var sectionSpacing: CGFloat
            var layoutSpacing: CGFloat
            var cornerRadius: CGFloat
            var horizontalPadding: CGFloat
            var minimumHeight: CGFloat
            var strokeWidth: CGFloat
            var font: Font
        }

        struct Ink: Equatable {
            var surfaceWashOpacity: Double
            var surfaceOutlineOpacity: Double
            var microprintOpacity: Double
            var rosettePrimaryOpacity: Double
            var rosetteSecondaryOpacity: Double
            var sealOpacity: Double
            var rowFillOpacity: Double
            var rowOutlineOpacity: Double
            var progressTrackOpacity: Double
            var progressEstimateFillOpacity: Double
            var progressHatchOpacity: Double
            var controlFillOpacity: Double
            var controlStrokeOpacity: Double

            static let standard = Ink(
                surfaceWashOpacity: 0.035,
                surfaceOutlineOpacity: 0.22,
                microprintOpacity: 0.18,
                rosettePrimaryOpacity: 0.08,
                rosetteSecondaryOpacity: 0.045,
                sealOpacity: 0.72,
                rowFillOpacity: 0.07,
                rowOutlineOpacity: 0.24,
                progressTrackOpacity: 0.1,
                progressEstimateFillOpacity: 0.2,
                progressHatchOpacity: 0.42,
                controlFillOpacity: 0.06,
                controlStrokeOpacity: 0.24,
            )

            static let increasedContrast = Ink(
                surfaceWashOpacity: 0.065,
                surfaceOutlineOpacity: 0.5,
                microprintOpacity: 0.4,
                rosettePrimaryOpacity: 0.14,
                rosetteSecondaryOpacity: 0.09,
                sealOpacity: 1,
                rowFillOpacity: 0.12,
                rowOutlineOpacity: 0.55,
                progressTrackOpacity: 0.2,
                progressEstimateFillOpacity: 0.32,
                progressHatchOpacity: 0.68,
                controlFillOpacity: 0.12,
                controlStrokeOpacity: 0.56,
            )
        }

        static let standard = LocationForecastStyle(
            cornerRadius: 22,
            padding: 16,
            rowSpacing: 12,
            expansionAnimation: .easeInOut(duration: 0.2),
            surface: Surface(
                outlineWidth: 1.25,
                inset: 9,
                microprintGlyphSize: 7,
                microprintSpacing: 10,
                rosetteWobble: 5,
                rosetteLineWidth: 0.75,
                primaryRingSpacing: 10,
                secondaryRingSpacing: 16,
                shadowColor: Color.black.opacity(0.08),
                shadowRadius: 10,
                shadowOffsetY: 3,
            ),
            header: Header(
                contentSpacing: 10,
                textSpacing: 2,
                titleFont: .system(.headline, design: .serif),
                elapsedFont: .footnote,
                minimumHeight: 50,
            ),
            row: Row(
                cornerRadius: 14,
                padding: 10,
                contentSpacing: 6,
                estimateSpacing: 2,
                regionFont: .system(.title3, design: .serif),
                estimateFont: .system(.headline, design: .rounded),
                detailFont: .footnote,
                outlineWidth: 0.75,
            ),
            progress: Progress(
                height: 8,
                hatchSpacing: 6,
                hatchLineWidth: 1,
            ),
            controls: Controls(
                sectionSpacing: 8,
                layoutSpacing: 6,
                cornerRadius: 12,
                horizontalPadding: 10,
                minimumHeight: 44,
                strokeWidth: 1,
                font: .subheadline,
            ),
            ink: .standard,
        )
    }
}

extension WhereStylesheet {
    /// Generic spacing scale, in points.
    struct Spacing: Equatable {
        var xxSmall: CGFloat = 2
        var xSmall: CGFloat = 4
        var small: CGFloat = 6
        var medium: CGFloat = 8
        var regular: CGFloat = 10
        var large: CGFloat = 12
        var xLarge: CGFloat = 14
        var xxLarge: CGFloat = 16
        var xxxLarge: CGFloat = 20
    }

    /// One-off element sizes that aren't part of the spacing scale. Component
    /// geometry (the region card's stamp/shadows, the calendar's day grid/dots,
    /// the app-icon picker) lives on the component style groups instead.
    struct Size: Equatable {
        var statusIconWidth: CGFloat = 28
        var compatibilityIcon: CGFloat = 72
        /// Edge of the selected app icon shown as the hero on the launch splash.
        var launchIcon: CGFloat = 120
        /// Inset from the bottom edge for the launch splash's status caption
        /// (the "updating your data" line shown during a slow store open), kept
        /// clear of the home indicator.
        var launchCaptionBottomInset: CGFloat = 72
    }
}

// MARK: - Developer tools

extension WhereStylesheet {
    /// Illustrative device chrome outside the lab's unchanged synthetic screen bounds.
    struct DeviceLayoutLabStyle: Equatable {
        var screenCornerRadius: CGFloat = 32
        var bezelWidth: CGFloat = 8
        var bezelColor: Color = .black
        var outlineWidth: CGFloat = 1
    }
}

// MARK: - Developer overlay

extension WhereStylesheet {
    /// Appearance and motion for the DEBUG-only developer launcher, accordion,
    /// and selected-tool HUD.
    struct DeveloperOverlayStyle: Equatable {
        var launcher = Launcher()

        struct Launcher: Equatable {
            var diameter: CGFloat = 52
            var glyphRatio: CGFloat = 0.4
            var shadowColor = Color.black.opacity(0.15)
            var shadowRadius: CGFloat = 3
            var shadowOffsetY: CGFloat = 1
        }

        var edgeInset: CGFloat
        var presentationAnimation: Animation
        var floatingWindow: FloatingWindow
        var panel: Panel
        var menu: Menu

        /// Persisted floating-window constraints used by the overlay model's pure
        /// layout functions.
        struct FloatingWindow: Equatable {
            var maxWidth: CGFloat
            var maxHeight: CGFloat
            var heightFraction: CGFloat
            var minSize: CGSize
            var maxContentInsetFraction: CGFloat

            static let standard = FloatingWindow(
                maxWidth: 420,
                maxHeight: 620,
                heightFraction: 0.62,
                minSize: CGSize(width: 260, height: 320),
                maxContentInsetFraction: 0.8,
            )
        }

        /// Chrome around a selected tool.
        struct Panel: Equatable {
            var cornerRadius: CGFloat
            var fullScreenInset: CGFloat
            var shadowOpacity: Double
            var shadowRadius: CGFloat
            var shadowOffsetY: CGFloat
            var controlHorizontalPadding: CGFloat
            var controlVerticalPadding: CGFloat
            var dragHandleSize: CGSize
            var dragHandleMinHeight: CGFloat
            var resizeGripSize: CGFloat
            var resizeIconSize: CGFloat
            var resizeGripClearance: CGFloat
        }

        /// Geometry and staggered reveal for the lightweight route menu.
        struct Menu: Equatable {
            var maxWidth: CGFloat
            var launcherSpacing: CGFloat
            var rowSpacing: CGFloat
            var horizontalPadding: CGFloat
            var verticalPadding: CGFloat
            var minRowHeight: CGFloat
            var cornerRadius: CGFloat
            var subtitleSpacing: CGFloat
            var iconWidth: CGFloat
            var motion: MenuMotion
        }

        /// One resolved menu-motion treatment. Reduce Motion swaps this entire
        /// value so the spatial move/scale and stagger disappear together.
        struct MenuMotion: Equatable {
            var animation: Animation
            var stagger: Double
            var scale: CGFloat
            var usesSpatialMotion: Bool

            func transition(from edge: Edge, index: Int, itemCount: Int) -> AnyTransition {
                let base: AnyTransition = usesSpatialMotion
                    ? .move(edge: edge).combined(with: .scale(scale: scale))
                    .combined(with: .opacity)
                    : .opacity
                let insertion = animation.delay(stagger * Double(index))
                let removalIndex = max(itemCount - index - 1, 0)
                let removal = animation.delay(stagger * Double(removalIndex))
                return .asymmetric(
                    insertion: base.animation(insertion),
                    removal: base.animation(removal),
                )
            }

            static let standard = MenuMotion(
                animation: .spring(duration: 0.42, bounce: 0.2),
                stagger: 0.04,
                scale: 0.86,
                usesSpatialMotion: true,
            )

            static let reduced = MenuMotion(
                animation: .easeInOut(duration: 0.18),
                stagger: 0,
                scale: 1,
                usesSpatialMotion: false,
            )
        }

        static let standard = DeveloperOverlayStyle(
            edgeInset: 16,
            presentationAnimation: .snappy(duration: 0.3),
            floatingWindow: .standard,
            panel: Panel(
                cornerRadius: 22,
                fullScreenInset: 12,
                shadowOpacity: 0.3,
                shadowRadius: 20,
                shadowOffsetY: 6,
                controlHorizontalPadding: 16,
                controlVerticalPadding: 10,
                dragHandleSize: CGSize(width: 40, height: 5),
                dragHandleMinHeight: 28,
                resizeGripSize: 44,
                resizeIconSize: 13,
                resizeGripClearance: 40,
            ),
            menu: Menu(
                maxWidth: 310,
                launcherSpacing: 10,
                rowSpacing: 8,
                horizontalPadding: 14,
                verticalPadding: 10,
                minRowHeight: 44,
                cornerRadius: 18,
                subtitleSpacing: 2,
                iconWidth: 24,
                motion: .standard,
            ),
        )
    }
}

// MARK: - Card

extension WhereStylesheet {
    /// The complete visual spec for a `RegionSummaryCard`. Bundling every value
    /// the card's appearance depends on into one type — regular Locations cards,
    /// compact primary specimens, and Elsewhere paper cards —
    /// lets the view read a single resolved `CardStyle` instead of branching on a
    /// `compact` flag across ~30 tokens. Non-varying generic spacing (the inner
    /// header/number stacks) still comes from ``Spacing``.
    struct CardStyle: Equatable {
        var surface = SurfaceTreatment.reflective
        var contentTint = TintAdjustment.unchanged
        /// Locations uses `.regular`; inline primary specimens use `.compact`.
        /// Elsewhere uses compact geometry with a separate paper treatment.
        enum Variant {
            case regular
            case compact
            case elsewhere
            case column
        }

        var cornerRadius: CGFloat
        var padding: CGFloat
        /// Spacing between the card's stacked rows (header, hero number, bar).
        var contentSpacing: CGFloat
        var progressBarHeight: CGFloat
        var entryStamp: EntryStamp
        var regionNameTypography: Typography
        var regionNameTracking: CGFloat
        var heroNumberTypography: Typography
        var dayUnitTypography: Typography
        /// Point size of the oversized region glyph watermarked behind the card.
        var watermarkFontSize: CGFloat
        /// Offset of that watermark toward the bottom-trailing corner.
        var watermarkOffset: CGSize
        /// RegionKit silhouette artwork shared by both card sizes. `nil` selects
        /// the SF Symbol watermark and stamp glyph in the card designer.
        var regionShape: RegionShape?
        /// Light-sheen strength plus the deterministic pose used until a
        /// live motion sample arrives (and whenever motion must stay static).
        var sheen: Sheen
        var rosette: Rosette
        /// The tight rim glow; its `radius` drops to 0 under Reduce Transparency.
        var glow: Shadow
        /// The broad lift shadow beneath the card.
        var lift: Shadow
        /// Opaque, neutral paper for Elsewhere. Primary cards leave this nil.
        var paper: Paper?

        var showsProgress: Bool {
            paper == nil
        }

        /// Keeps low-count visits distinct from the primary cards.
        /// Only text receives a contrast adjustment; artwork keeps the region color.
        struct Paper: Equatable {
            var surface: MatteSurface
            var contentTint: TintAdjustment

            static let light = Paper(
                surface: .init(
                    fill: .init(base: .white, tintMix: 0),
                    outline: .init(opacity: 0.45, width: 1),
                    shadow: .init(color: .black.opacity(0.08), radius: 6, offsetY: 3),
                    pressedTintOpacity: 0.08,
                ),
                contentTint: .init(color: .black, fraction: 0.4),
            )
            static let dark = Paper(
                surface: .init(
                    fill: .init(base: Color(white: 36.0 / 255), tintMix: 0),
                    outline: .init(opacity: 0.45, width: 1),
                    shadow: .init(color: .black.opacity(0.08), radius: 6, offsetY: 3),
                    pressedTintOpacity: 0.08,
                ),
                contentTint: .init(color: .white, fraction: 0.4),
            )
        }

        /// The concentric "security print" rings printed behind the stamp.
        struct Rosette: Equatable {
            var wobble: CGFloat
            var lineWidth: CGFloat
            var primaryRingSpacing: CGFloat
            var secondaryRingSpacing: CGFloat
        }

        /// A card text treatment kept as structured data so the DEBUG card
        /// designer can round-trip it without trying to inspect an opaque
        /// SwiftUI `Font` value.
        struct Typography: Equatable {
            var size: Size
            var weight: Weight
            var design: Design

            var font: Font {
                switch size {
                    case let .fixed(points):
                        .system(size: points, weight: weight.fontWeight, design: design.fontDesign)
                    case let .semantic(textStyle):
                        .system(textStyle.fontTextStyle, design: design.fontDesign)
                            .weight(weight.fontWeight)
                }
            }

            enum Size: Equatable {
                case fixed(CGFloat)
                case semantic(TextStyle)
            }

            enum TextStyle: String, CaseIterable, Codable {
                case caption2
                case caption
                case footnote
                case subheadline
                case callout
                case body
                case headline
                case title3
                case title2
                case title
                case largeTitle

                var fontTextStyle: Font.TextStyle {
                    switch self {
                        case .caption2: .caption2
                        case .caption: .caption
                        case .footnote: .footnote
                        case .subheadline: .subheadline
                        case .callout: .callout
                        case .body: .body
                        case .headline: .headline
                        case .title3: .title3
                        case .title2: .title2
                        case .title: .title
                        case .largeTitle: .largeTitle
                    }
                }
            }

            enum Weight: String, CaseIterable, Codable {
                case ultraLight
                case thin
                case light
                case regular
                case medium
                case semibold
                case bold
                case heavy
                case black

                var fontWeight: Font.Weight {
                    switch self {
                        case .ultraLight: .ultraLight
                        case .thin: .thin
                        case .light: .light
                        case .regular: .regular
                        case .medium: .medium
                        case .semibold: .semibold
                        case .bold: .bold
                        case .heavy: .heavy
                        case .black: .black
                    }
                }
            }

            enum Design: String, CaseIterable, Codable {
                case `default`
                case serif
                case rounded
                case monospaced

                var fontDesign: Font.Design {
                    switch self {
                        case .default: .default
                        case .serif: .serif
                        case .rounded: .rounded
                        case .monospaced: .monospaced
                    }
                }
            }
        }

        /// Geometry, ink strength, and typography for the circular passport
        /// impression. The compact style omits `arc` where its text cannot read.
        struct EntryStamp: Equatable {
            var size: CGFloat
            var outerRing: Ring
            var innerRing: DashedRing
            var content: Content
            var arc: Arc?
            var rotationDegrees: Double

            struct Ring: Equatable {
                var opacity: Double
                var lineWidthFraction: CGFloat
            }

            struct DashedRing: Equatable {
                var opacity: Double
                var lineWidthFraction: CGFloat
                var dash: Dash
                var insetFraction: CGFloat

                struct Dash: Equatable {
                    var lengthFraction: CGFloat
                    var spacingFraction: CGFloat
                }
            }

            struct Content: Equatable {
                var spacingFraction: CGFloat
                var artworkExtent: CGSize
                var symbolFont: Typography
                var yearFont: Typography
                var opacity: Double
            }

            struct Arc: Equatable {
                var radiusFraction: CGFloat
                var font: Typography
                var opacity: Double
                var maximumSweepDegrees: Double
                var sweepDegreesPerCharacter: Double
            }

            struct Typography: Equatable {
                var sizeFraction: CGFloat
                var weight: Font.Weight
                var design: Font.Design

                func font(for size: CGFloat) -> Font {
                    .system(size: size * sizeFraction, weight: weight, design: design)
                }
            }

            static func standard(size: CGFloat, showsArcText: Bool) -> EntryStamp {
                EntryStamp(
                    size: size,
                    outerRing: .init(opacity: 0.7, lineWidthFraction: 0.035),
                    innerRing: .init(
                        opacity: 0.45,
                        lineWidthFraction: 0.012,
                        dash: .init(lengthFraction: 0.05, spacingFraction: 0.035),
                        insetFraction: 0.13,
                    ),
                    content: .init(
                        spacingFraction: 0.02,
                        artworkExtent: CGSize(width: 0.42, height: 0.28),
                        symbolFont: .init(sizeFraction: 0.26, weight: .regular, design: .default),
                        yearFont: .init(sizeFraction: 0.15, weight: .bold, design: .serif),
                        opacity: 0.85,
                    ),
                    arc: showsArcText ? .init(
                        radiusFraction: 0.37,
                        font: .init(sizeFraction: 0.1, weight: .semibold, design: .serif),
                        opacity: 0.7,
                        maximumSweepDegrees: 250,
                        sweepDegreesPerCharacter: 17,
                    ) : nil,
                    rotationDegrees: -8,
                )
            }
        }

        /// Styles for the repeated region silhouette: one large security
        /// watermark, one stamp seal, and a microprinted inset border.
        struct RegionShape: Equatable {
            var watermark: Artwork
            var stamp: Artwork
            var securityBorder: SecurityBorder

            static let standard = RegionShape(
                watermark: .init(
                    center: CGPoint(x: 0.7, y: 0.57),
                    // The Azores put mainland Portugal at the far right of its bounds.
                    // Keep even a width-limited watermark inside the card at this center and scale.
                    extent: CGSize(width: 0.64, height: 0.78),
                    scale: 0.88,
                    fillOpacity: 0.13,
                    stroke: .init(opacity: 0.28, width: 1.5),
                ),
                stamp: .init(
                    center: CGPoint(x: 0.5, y: 0.5),
                    extent: CGSize(width: 0.78, height: 0.78),
                    scale: 0.88,
                    fillOpacity: 0.78,
                    stroke: nil,
                ),
                securityBorder: .init(
                    inset: 9,
                    glyphSize: 8,
                    spacing: 11,
                    opacity: 0.22,
                ),
            )

            /// Projection geometry and ink treatment for one silhouette.
            struct Artwork: Equatable {
                var center: CGPoint
                var extent: CGSize
                var scale: CGFloat
                var fillOpacity: Double
                var stroke: Stroke?

                struct Stroke: Equatable {
                    var opacity: Double
                    var width: CGFloat
                }
            }

            /// The inset ring of tiny tangent-aligned region silhouettes.
            struct SecurityBorder: Equatable {
                var inset: CGFloat
                var glyphSize: CGFloat
                var spacing: CGFloat
                var opacity: Double
            }
        }

        struct Sheen: Equatable {
            var intensity: Double
            /// Strength of only the white glint while the pose is
            /// static; the grayscale wash keeps `intensity` so the card retains
            /// dimensional light without fading toward white.
            var staticGlintIntensity: Double
            var staticPose: Pose

            struct Pose: Equatable {
                var roll: Double
                var pitch: Double
            }
        }

        /// A region-tinted drop shadow: the view supplies the region tint, this
        /// supplies the geometry and how strongly to tint it.
        struct Shadow: Equatable {
            var opacity: Double
            var radius: CGFloat
            var offsetY: CGFloat = 0
        }
    }

    /// The card specs the stylesheet vends; a view picks
    /// one with `stylesheet.card[variant]`.
    struct CardStyles: Equatable {
        var regular: CardStyle
        var compact: CardStyle
        var elsewherePaper = CardStyle.Paper.light
        /// Opacity of the region tint applied to the watermark glyph.
        var watermarkOpacity: Double
        /// Opacity of the region tint mixed into the Liquid Glass surface.
        var glassTintOpacity: Double
        /// Opacity of the region-name header.
        var nameOpacity: Double
        /// Opacity of the estimated progress rendered behind recorded days.
        var estimatedProgressOpacity: Double = 0.3
        /// Visa-style endorsement for an annual estimate on a primary card.
        var estimateSticker = EstimateSticker.standard
        /// Fill opacities of the two security-print rosettes.
        var rosetteFill: RosetteFill
        /// How the region tint is prepared for decorative security printing.
        var securityPrint: SecurityPrint
        /// How the day count changes while the card is on screen; resolves to
        /// ``DayCountStyle/reducedMotion`` under Reduce Motion.
        var dayCount: DayCountStyle
        /// Static GPS pinpricks plotted inside the regular card's region
        /// watermark. Point selection and drawing geometry travel together so
        /// accessibility slicing cannot leave half a glow treatment behind.
        var constellation: Constellation

        struct Constellation: Equatable {
            var gridResolution: Int
            var maximumPointCount: Int
            var coreDiameter: CGFloat
            var coreOpacity: Double
            var coreWhiteMix: Double
            var haloRadius: CGFloat
            var haloOpacity: Double

            static let standard = Constellation(
                gridResolution: 48,
                maximumPointCount: 96,
                coreDiameter: 2.5,
                coreOpacity: 0.92,
                coreWhiteMix: 0.72,
                haloRadius: 6,
                haloOpacity: 0.32,
            )
        }

        struct EstimateSticker: Equatable {
            var labelTypography: CardStyle.Typography
            var valueTypography: CardStyle.Typography
            var contentOpacity: Double
            var scale: CGFloat
            var cornerRadius: CGFloat
            var horizontalPadding: CGFloat
            var verticalPadding: CGFloat
            var rotationDegrees: Double
            var fillOpacity: Double
            var outlineOpacity: Double
            var outlineWidth: CGFloat
            var innerInset: CGFloat
            var innerOutlineWidth: CGFloat
            var innerDash: [CGFloat]

            static let standard = EstimateSticker(
                labelTypography: .init(
                    size: .semantic(.caption),
                    weight: .semibold,
                    design: .default,
                ),
                valueTypography: .init(
                    size: .semantic(.headline),
                    weight: .semibold,
                    design: .default,
                ),
                contentOpacity: 0.92,
                scale: 0.8,
                cornerRadius: 8,
                horizontalPadding: 10,
                verticalPadding: 7,
                rotationDegrees: -2,
                fillOpacity: 0.08,
                outlineOpacity: 0.58,
                outlineWidth: 1,
                innerInset: 3,
                innerOutlineWidth: 1,
                innerDash: [3, 2],
            )
        }

        /// Fill opacity of the bold and faint security-print rosettes.
        struct RosetteFill: Equatable {
            var primary: Double
            var secondary: Double
        }

        /// Keeps security artwork region-tinted on pale glass and mixes it
        /// toward white on dark glass so normal compositing remains legible
        /// while the system energizes the glass on touch.
        struct SecurityPrint: Equatable {
            var whiteMix: Double
            /// Applies to the rosettes, watermark, and microprint only; the
            /// prominent entry stamp always uses normal compositing.
            var backgroundBlendMode: BlendMode

            func tint(_ regionTint: Color) -> Color {
                guard whiteMix > 0 else { return regionTint }
                return regionTint.mix(
                    with: .white,
                    by: whiteMix,
                    in: .perceptual,
                )
            }

            static let standard = SecurityPrint(
                whiteMix: 0,
                backgroundBlendMode: .normal,
            )
            static let dark = SecurityPrint(
                whiteMix: 0.65,
                backgroundBlendMode: .luminosity,
            )
        }

        /// How a card's day count changes when it updates with the card on screen
        /// — a passive sample lands, a manual day commits, a remote import
        /// arrives — and the number showing goes stale.
        ///
        /// The two halves are one token because they only work together: a
        /// `ContentTransition` morphs *only* inside an animation transaction, so
        /// the transition is inert without the animation, and Reduce Motion
        /// changes both (the digits stop rolling, and the curve becomes a plain
        /// fade). The animation also sweeps the ambient bar, which reads the same
        /// count, in the same beat.
        struct DayCountStyle: Equatable {
            /// How long the visible card surface holds its previous count before
            /// the animation and its coordinated haptic begin.
            var revealDelay: Duration
            /// Which way the count changes.
            var morph: Morph
            /// The animation that runs it.
            var animation: Animation

            enum Morph: Equatable {
                /// The digits roll from the old count to the new one.
                case rollingDigits
                /// The old count fades into the new one, with nothing travelling
                /// across the card.
                case crossFade
            }

            /// The count `Text`'s content transition. Takes the count because the
            /// roll reads it for a direction — a day added spins the digits up, a
            /// correction spins them down.
            func transition(days: Int) -> ContentTransition {
                switch morph {
                    case .rollingDigits: .numericText(value: Double(days))
                    case .crossFade: .opacity
                }
            }

            static let standard = DayCountStyle(
                revealDelay: .milliseconds(500),
                morph: .rollingDigits,
                // Long enough for the digits to read as rolling, short enough
                // that a card tapped mid-roll doesn't feel held up.
                animation: .easeOut(duration: 0.3),
            )

            /// The Reduce-Motion pairing.
            static let reducedMotion = DayCountStyle(
                revealDelay: .milliseconds(500),
                morph: .crossFade,
                animation: .easeInOut(duration: 0.2),
            )
        }

        subscript(_ variant: CardStyle.Variant) -> CardStyle {
            switch variant {
                case .regular: return regular
                case .compact: return compact
                case .column: return column
                case .elsewhere:
                    var card = compact
                    card.paper = elsewherePaper
                    card.glow = .init(opacity: 0, radius: 0)
                    card.lift = .init(opacity: 0, radius: 0)
                    card.surface = .matte(elsewherePaper.surface)
                    card.contentTint = elsewherePaper.contentTint
                    return card
            }
        }

        /// Retains the Locations artwork while fitting a browse column.
        private var column: CardStyle {
            var style = regular
            style.padding = compact.padding
            style.contentSpacing = compact.contentSpacing
            style.progressBarHeight = compact.progressBarHeight
            style.entryStamp = compact.entryStamp
            style.regionNameTypography = compact.regionNameTypography
            style.regionNameTracking = compact.regionNameTracking
            style.heroNumberTypography = compact.heroNumberTypography
            style.dayUnitTypography = compact.dayUnitTypography
            return style
        }

        /// The fixed card geometry, migrated from the former split
        /// `Shadow`/`Size` tokens and the card's inline `compact ? … : …` values.
        static let standard = CardStyles(
            regular: CardStyle(
                cornerRadius: 28,
                padding: 22,
                contentSpacing: 16,
                progressBarHeight: 10,
                entryStamp: .standard(size: 88, showsArcText: true),
                // Fixed point size (not a Dynamic Type text style) for precise
                // control against the entry stamp: the longest common headline
                // names ("California" / "New York") fit, and any over-long one
                // tightens then scales via `minimumScaleFactor`.
                regionNameTypography: .init(
                    size: .fixed(38),
                    weight: .semibold,
                    design: .serif,
                ),
                regionNameTracking: -0.5,
                heroNumberTypography: .init(
                    size: .fixed(40),
                    weight: .bold,
                    design: .rounded,
                ),
                dayUnitTypography: .init(
                    size: .semantic(.title3),
                    weight: .medium,
                    design: .default,
                ),
                watermarkFontSize: 150,
                watermarkOffset: CGSize(width: 20, height: 12),
                regionShape: .standard,
                sheen: CardStyle.Sheen(
                    intensity: 1,
                    staticGlintIntensity: 0.25,
                    // A phone held upright: the glint sits near the lower edge
                    // instead of washing out the card's central content.
                    staticPose: .init(roll: 0, pitch: -1),
                ),
                rosette: CardStyle.Rosette(
                    wobble: 2,
                    lineWidth: 1,
                    primaryRingSpacing: 13.5,
                    secondaryRingSpacing: 9.5,
                ),
                glow: CardStyle.Shadow(opacity: 0.75, radius: 12),
                lift: CardStyle.Shadow(opacity: 0.6, radius: 34, offsetY: 18),
            ),
            compact: CardStyle(
                cornerRadius: 22,
                padding: 16,
                contentSpacing: 10,
                progressBarHeight: 6,
                entryStamp: .standard(size: 52, showsArcText: false),
                regionNameTypography: .init(
                    size: .semantic(.title3),
                    weight: .semibold,
                    design: .serif,
                ),
                regionNameTracking: 0,
                heroNumberTypography: .init(
                    size: .semantic(.title),
                    weight: .bold,
                    design: .rounded,
                ),
                dayUnitTypography: .init(
                    size: .semantic(.subheadline),
                    weight: .medium,
                    design: .default,
                ),
                watermarkFontSize: 96,
                watermarkOffset: CGSize(width: 12, height: 10),
                regionShape: .standard,
                sheen: CardStyle.Sheen(
                    intensity: 0.5,
                    staticGlintIntensity: 0.5,
                    // Preserve the compact card's existing neutral treatment.
                    staticPose: .init(roll: 0, pitch: 0),
                ),
                rosette: CardStyle.Rosette(
                    wobble: 2,
                    lineWidth: 1,
                    primaryRingSpacing: 13,
                    secondaryRingSpacing: 11,
                ),
                glow: CardStyle.Shadow(opacity: 0.55, radius: 6),
                lift: CardStyle.Shadow(opacity: 0.4, radius: 17, offsetY: 9),
            ),
            watermarkOpacity: 0.08,
            glassTintOpacity: 0.18,
            nameOpacity: 0.8,
            rosetteFill: RosetteFill(primary: 0.12, secondary: 0.08),
            securityPrint: .standard,
            dayCount: .standard,
            constellation: .standard,
        )
    }
}

// MARK: - Calendar

extension WhereStylesheet {
    /// Style for the year calendar (`CalendarContentView`): `month` covers one month
    /// section, and the remaining properties cover the day cells shared across
    /// every month. Grouping the component's appearance here (rather than reading
    /// scattered generic tokens) keeps its full spec in one place and gives a
    /// future theme a single surface to reskin.
    struct CalendarStyle: Equatable {
        var overview = Overview()
        var inspection = Inspection()

        struct Inspection: Equatable {
            struct Lift: Equatable {
                var inset: CGFloat = 1.5
                var press: TimeInterval = 0.07
                var settle: TimeInterval = 0.15
            }

            var lift: Lift? = Lift()
            var abbreviatesDate = false
            var minimumDetailsHeight: CGFloat = 44
            var closeTargetSize: CGFloat = 44
            /// Align the 22-point glyph with the text inset and extend the hit area into the
            /// padding.
            var closeTargetOutset: CGFloat = 11
        }

        struct Overview: Equatable {
            var columns = 3
            var spacing: CGFloat = 8
            var padding: CGFloat = 6
            var cornerRadius: CGFloat = 12
            var dayHeight: CGFloat = 12
            var dayFontSize: CGFloat = 8
            var titleFontSize: CGFloat = 13
            var sectionSpacing: CGFloat = 4
            var borderWidth: CGFloat = 0.5
            var currentBorderWidth: CGFloat = 1
            var unavailableForeground: Color = .secondary
            /// Compact bands need stronger ink and distinct stripe gaps to
            /// remain legible at a fraction of the detailed calendar's size.
            var regionBand = RegionBand(
                opacity: 0.4,
                cornerRadius: 3,
                continuationRadius: 1,
                verticalInset: 0,
                planned: .init(
                    fillOpacity: 0.16,
                    hatchOpacity: 0.7,
                    hatchSpacing: 4,
                    hatchLineWidth: 1,
                ),
            )
            var usesSpatialMotion = true
            var duration: Double = 0.25
            var zoomDuration: Double = 0.4
            var zoomBackground = Color(.systemBackground)
            var shakeDistance: CGFloat = 4

            var animation: Animation {
                usesSpatialMotion ? .smooth(duration: zoomDuration) : .easeInOut(duration: duration)
            }

            var transition: AnyTransition {
                usesSpatialMotion ? .identity : .opacity
            }
        }

        /// Compact geometry uses the same day and stay-band renderer as month detail.
        var compact: Self {
            var result = self
            result.month.sectionSpacing = overview.sectionSpacing
            result.month.gridSpacing = 1
            result.month.weekdayFontSize = overview.dayFontSize
            result.month.padding = overview.padding
            result.month.cornerRadius = overview.cornerRadius
            result.month.plain.borderWidth = overview.borderWidth
            result.month.current.borderWidth = overview.currentBorderWidth
            result.day.minHeight = overview.dayHeight
            result.day.numberSize = overview.dayHeight - 2
            result.day.numberFontSize = overview.dayFontSize
            result.day.numberDotSpacing = 0
            result.day.dotSize = 2
            result.day.dotOverlap = 1
            result.day.dotStrokeWidth = 0.75
            result.day.contentSpacing = 0
            result.regionBand = overview.regionBand
            return result
        }

        /// Vertical spacing between month sections in the scroll.
        var monthSpacing: CGFloat
        var month: MonthStyle
        /// Diameter of a region-presence dot in the month footer tally.
        var dotSize: CGFloat
        /// The subtle "stay" pill drawn behind contiguous same-region days.
        var regionBand: RegionBand
        /// Geometry and colors of a single day cell (the number chip, its region
        /// dots, the today/unresolved markers, and the attachment/flight badge).
        var day: DayStyle

        /// Style for one month section: the header/grid/footer stack, its
        /// current-month highlight, and the tally footer.
        struct MonthStyle: Equatable {
            /// Spacing between the month header, day grid, and footer.
            var sectionSpacing: CGFloat
            /// Spacing between day cells in the grid (both axes).
            var gridSpacing: CGFloat
            /// Compact weekday glyphs stay on one line in the seven-column grid.
            var weekdayFontSize: CGFloat
            var padding: CGFloat
            var cornerRadius: CGFloat
            /// Card treatment for a past month — a quiet outline.
            var plain: Card
            /// Card treatment for the current month — accent text and a
            /// heavier accent border so it stands out from the plain months.
            var current: Card
            /// Extra space below the footer's divider, so the tally rows don't
            /// butt right up against it.
            var footerDividerSpacing: CGFloat
            /// Spacing between footer rows.
            var footerSpacing: CGFloat
            /// Spacing within a footer row (dot ↔ label).
            var footerRowSpacing: CGFloat
            /// Accessibility Dynamic Type places the count below its full label.
            var stacksFooter: Bool
            /// Opacity of an unfocused footer row while a region is focused.
            var unfocusedRowOpacity: Double

            /// One month card's fill + border, so the same treatment can be
            /// applied by state: `plain` for past months, `current` for
            /// the current one. The grid picks a `Card` and reads both from it,
            /// rather than ternary-ing each property against `isCurrentMonth`.
            struct Card: Equatable {
                /// Clear by default so the enclosing screen shows through.
                var fill: Color
                /// Border around the month card.
                var border: Color
                var borderWidth: CGFloat
                /// Base foreground inherited by the month's neutral primary and
                /// secondary text. Explicit semantic colors (today, unresolved,
                /// and region tints) still override it.
                var foreground: Color
            }
        }

        /// Geometry and colors of a single day cell: the number chip, its region
        /// dots beneath the number, the today/unresolved markers behind the
        /// number, and the attachment/flight badge in the corner.
        struct DayStyle: Equatable {
            /// Min height (tap target) of a day cell — grows at accessibility
            /// Dynamic Type sizes.
            var minHeight: CGFloat
            /// Edge of the rounded day-number chip.
            var numberSize: CGFloat
            /// Date glyph size grows with its fixed chip at accessibility sizes.
            var numberFontSize: CGFloat
            /// Vertical gap between the day number and its dots — small so the
            /// dots tuck up close beneath the date.
            var numberDotSpacing: CGFloat
            /// Diameter of a region-presence dot under a day number (a touch
            /// larger than the footer dots so days scan easily).
            var dotSize: CGFloat
            /// How far adjacent day dots overlap on a multi-region day, so
            /// several regions read as an overlapping cluster.
            var dotOverlap: CGFloat
            /// Background-colored rim on each dot of an overlapping cluster, so
            /// the overlap reads as distinct coins rather than a merged blob.
            var dotStrokeWidth: CGFloat
            /// Spacing between region dots on a single-region day (unused for the
            /// overlapping multi-region cluster).
            var contentSpacing: CGFloat
            /// Fill behind today's day number, and the color of that number.
            var todayMarker: Color
            var todayNumberColor: Color
            /// Fill behind a day that needs attention (unresolved), and its
            /// number.
            var unresolvedMarker: Color
            var unresolvedNumberColor: Color
            /// The shared badge marking attachments and flights on a day.
            var badge: DayBadge
        }

        /// The subtle region-tinted pill drawn behind a run of contiguous days
        /// sharing the same region(s), so a "stay" reads as one connected shape.
        /// The run's true ends get `cornerRadius`; where a run spills onto the
        /// next (or from the previous) week row, that edge gets the smaller
        /// `continuationRadius` to imply it carries on.
        struct RegionBand: Equatable {
            /// Opacity of the region tint — kept low so it sits behind the dots.
            var opacity: Double
            /// Radius at a run's true start/end.
            var cornerRadius: CGFloat
            /// Radius at a week-boundary edge where the run continues.
            var continuationRadius: CGFloat
            /// Padding between the day content (number + dots) and the pill's
            /// top/bottom edges, so the pill doesn't butt against the dots.
            var verticalInset: CGFloat
            /// Lower-opacity fill plus a diagonal pattern for future days the
            /// user has planned but not yet recorded.
            var planned: Planned

            struct Planned: Equatable {
                var fillOpacity: Double
                var hatchOpacity: Double
                var hatchSpacing: CGFloat
                var hatchLineWidth: CGFloat
            }
        }

        /// The attachment and flight badge in a day cell's top-trailing corner.
        /// Its tint and backing capsule follow the accent and system background
        /// roles, so only geometry lives here.
        struct DayBadge: Equatable {
            /// Point size and square frame of each glyph.
            var iconSize: CGFloat
            /// Space between glyphs when both indicators are present.
            var iconSpacing: CGFloat
            /// Padding around the glyphs inside the backing capsule.
            var padding: CGFloat
            /// Offset nudging the badge past the day-number chip's corner.
            var offset: CGSize
        }

        /// The fixed calendar geometry, migrated from the former generic
        /// spacing/size tokens and inline colors in `CalendarContentView`.
        static let standard = CalendarStyle(
            monthSpacing: 16,
            month: MonthStyle(
                sectionSpacing: 8,
                gridSpacing: 6,
                weekdayFontSize: 11,
                padding: 16,
                cornerRadius: 28,
                plain: MonthStyle.Card(
                    fill: .clear,
                    border: Color.primary.opacity(0.12),
                    borderWidth: 2,
                    foreground: .primary,
                ),
                current: MonthStyle.Card(
                    fill: .clear,
                    border: Color.accentColor.opacity(0.7),
                    borderWidth: 3,
                    foreground: Color.primary.mix(
                        with: .accentColor,
                        by: 0.25,
                        in: .perceptual,
                    ),
                ),
                footerDividerSpacing: 8,
                footerSpacing: 4,
                footerRowSpacing: 6,
                stacksFooter: false,
                unfocusedRowOpacity: 0.55,
            ),
            dotSize: 6,
            regionBand: RegionBand(
                opacity: 0.16,
                cornerRadius: 14,
                continuationRadius: 3,
                verticalInset: 4,
                planned: RegionBand.Planned(
                    fillOpacity: 0.07,
                    hatchOpacity: 0.32,
                    hatchSpacing: 6,
                    hatchLineWidth: 1,
                ),
            ),
            day: DayStyle(
                minHeight: 44,
                numberSize: 26,
                numberFontSize: 17,
                numberDotSpacing: 0,
                dotSize: 8,
                dotOverlap: 2,
                dotStrokeWidth: 1.5,
                contentSpacing: 2,
                todayMarker: .accentColor,
                todayNumberColor: .white,
                unresolvedMarker: Color.red.opacity(0.15),
                unresolvedNumberColor: .red,
                badge: DayBadge(
                    iconSize: 8,
                    iconSpacing: 2,
                    padding: 2,
                    offset: CGSize(width: 3, height: -2),
                ),
            ),
        )
    }
}

// MARK: - App Icon

extension WhereStylesheet {
    /// Style for the app-icon picker (`AppIconView` + `AppIconLayout`): the grid,
    /// its cells, and the slide-up preview panel (`panel`).
    struct AppIconStyle: Equatable {
        /// Upper bound for a grid thumbnail edge — the size flexes with width.
        var gridMax: CGFloat
        /// Upper bound for the large preview icon edge.
        var previewMax: CGFloat
        /// Spacing between grid rows.
        var gridSpacing: CGFloat
        /// Gap between grid columns (also used to lay the columns out).
        var columnSpacing: CGFloat
        /// Padding around the grid.
        var gridPadding: CGFloat
        /// Spacing inside a cell (icon over its label).
        var cellSpacing: CGFloat
        /// Spacing within a cell's label (checkmark ↔ name).
        var cellLabelSpacing: CGFloat
        /// Opacity of a cell's icon while its own preview panel is up.
        var backgroundedCellOpacity: Double
        /// The dimming scrim behind the preview panel.
        var scrim: Color
        var panel: PanelStyle

        /// The slide-up preview panel.
        struct PanelStyle: Equatable {
            /// Spacing between the panel's stacked elements.
            var spacing: CGFloat
            /// Spacing within the name/hint text stack.
            var textSpacing: CGFloat
            var horizontalPadding: CGFloat
            var bottomPadding: CGFloat
            var cornerRadius: CGFloat
            var background: Color
            var shadowColor: Color
            var shadowRadius: CGFloat
            var shadowOffsetY: CGFloat
            /// The drag-handle grabber's size, opacity, and top inset.
            var grabberSize: CGSize
            var grabberOpacity: Double
            var grabberTopPadding: CGFloat
        }

        static let standard = AppIconStyle(
            gridMax: 180,
            previewMax: 280,
            gridSpacing: 20,
            columnSpacing: 16,
            gridPadding: 16,
            cellSpacing: 12,
            cellLabelSpacing: 6,
            backgroundedCellOpacity: 0.5,
            scrim: Color.black.opacity(0.25),
            panel: PanelStyle(
                spacing: 14,
                textSpacing: 4,
                horizontalPadding: 20,
                bottomPadding: 16,
                cornerRadius: 28,
                background: Color(.systemBackground),
                shadowColor: Color.black.opacity(0.18),
                shadowRadius: 18,
                shadowOffsetY: -4,
                grabberSize: CGSize(width: 40, height: 5),
                grabberOpacity: 0.5,
                grabberTopPadding: 8,
            ),
        )
    }
}

// MARK: - Region Map

extension WhereStylesheet {
    /// Viewports and GPS overlays for overview maps and individual point previews.
    struct RegionMapStyle: Equatable {
        enum Variant: Equatable {
            case overview
            case pointPreview
        }

        struct Viewport: Equatable {
            var height: CGFloat
            var minimumSpanMeters: Double
        }

        var overview = Viewport(height: 220, minimumSpanMeters: 0)
        var pointPreview = Viewport(height: 140, minimumSpanMeters: 50000)
        /// Fill opacity of a pin's uncertainty circle (over the region tint).
        var uncertaintyFillOpacity: Double
        /// Stroke opacity and width of that circle.
        var uncertaintyStrokeOpacity: Double
        var uncertaintyStrokeWidth: CGFloat
        var routeLineWidth: CGFloat = 2
        var capturePointDiameter: CGFloat = 8
        var captureInset: CGFloat = 16

        subscript(_ variant: Variant) -> Viewport {
            switch variant {
                case .overview: overview
                case .pointPreview: pointPreview
            }
        }

        static let standard = RegionMapStyle(
            uncertaintyFillOpacity: 0.15,
            uncertaintyStrokeOpacity: 0.6,
            uncertaintyStrokeWidth: 1,
        )
    }
}

// MARK: - Region picker / customization

extension WhereStylesheet {
    /// Selection motion for the primary-region picker, plus the swatches
    /// and glyph tiles in the appearance editor.
    struct RegionPickerStyle: Equatable {
        var icon = RowIconStyle()
        var backgroundDarkening: Double = 0
        var silhouette = CardStyle.RegionShape.Artwork(
            center: CGPoint(x: 0.5, y: 0.5),
            extent: CGSize(width: 1, height: 1),
            scale: 0.72,
            fillOpacity: 1,
            stroke: .init(opacity: 1, width: 0.5),
        )

        /// Appearance editor tiles stay fixed at every text size.
        struct Preview: Equatable {
            var usesSpatialMotion = true
            var sealDiameter: CGFloat = 68
            var liftedScale: CGFloat = 1.24
            var pressedScale: CGFloat = 0.88
            var press: TimeInterval = 0.09
            var settle: TimeInterval = 0.18
            var spread: TimeInterval = 0.33
        }

        var preview = Preview()
        var emojiFontSize: CGFloat = 22
        var symbolFontSize: CGFloat = 20
        var selectionAnimation: Animation? = .smooth(duration: 0.4)
        /// Diameter of a color swatch and the width of its selection ring.
        var colorSwatchSize: CGFloat
        var colorSwatchSelectionRing: CGFloat
        /// Minimum grid cell width for the color swatches.
        var colorSwatchMinWidth: CGFloat
        /// Edge of an emoji/symbol tile and its minimum grid cell width.
        var glyphTileSize: CGFloat
        var glyphTileMinWidth: CGFloat
        /// Corner radius and selection stroke width of a glyph tile.
        var glyphCornerRadius: CGFloat
        var glyphSelectionStrokeWidth: CGFloat
        /// Background tint opacity of a selected glyph tile.
        var glyphSelectedBackgroundOpacity: Double

        static let standard = RegionPickerStyle(
            colorSwatchSize: 40,
            colorSwatchSelectionRing: 3,
            colorSwatchMinWidth: 44,
            glyphTileSize: 48,
            glyphTileMinWidth: 52,
            glyphCornerRadius: 6,
            glyphSelectionStrokeWidth: 2,
            glyphSelectedBackgroundOpacity: 0.2,
        )
    }
}

// MARK: - Evidence

extension WhereStylesheet {
    /// Style for the evidence viewer (`EvidenceDetailView` + `EvidenceBlobPreview`):
    /// the rounded attachment-preview surface and the heights the inline PDF and
    /// the still-loading attachment reserve. Generic spacing (the detail header
    /// and list-row stacks) still comes from ``Spacing``.
    struct EvidenceStyle: Equatable {
        /// Corner radius of an attachment preview surface (PDF, image).
        var previewCornerRadius: CGFloat
        /// Minimum height of the inline PDF preview.
        var pdfPreviewMinHeight: CGFloat
        /// Minimum height reserved for the attachment area while its bytes load.
        var loadingMinHeight: CGFloat

        static let standard = EvidenceStyle(
            previewCornerRadius: 22,
            pdfPreviewMinHeight: 420,
            loadingMinHeight: 200,
        )
    }
}

// MARK: - Timeline

extension WhereStylesheet {
    /// Style for the presence timeline's calendar-proportional overview ribbon
    /// and the connected journey rows below it.
    struct TimelineStyle: Equatable {
        var flight = Flight()
        var reading = Reading()

        var tracksReading: Bool {
            overview.pinsToViewport && !ribbon.separatesRegions
        }

        struct Reading: Equatable {
            var animation: Animation? = .easeOut(duration: 0.14)
            var nodeStrokeWidth: CGFloat = 4
            var bracketThickness: CGFloat = 1.5
            var bracketLength: CGFloat = 5
            var bracketHeight: CGFloat = 3.5
            var bracketGap: CGFloat = 1
        }

        struct Flight: Equatable {
            var iconFont: Font = .system(size: 16, weight: .semibold)
            var verticalPadding: CGFloat = 12
            var labelSpacing: CGFloat = 2
            var tint: Color = .accentColor
        }

        var overview: Overview
        var ribbon: Ribbon
        var rail: Rail
        var row: Row
        var planned: Planned

        struct Overview: Equatable {
            var spacing: CGFloat
            var padding: CGFloat
            var cornerRadius: CGFloat
            var background: Color
            var border: Color
            var borderWidth: CGFloat
            var yearFont: Font
            /// Keep the compact overview visible while the journey scrolls.
            var pinsToViewport: Bool
        }

        struct Ribbon: Equatable {
            var monthLabelSpacing: CGFloat
            var height: CGFloat
            var track: Color
            var border: Color
            var borderWidth: CGFloat
            var regionSpacing: CGFloat
            var regionLabelSpacing: CGFloat
            /// Split the overview into labeled region bands instead of
            /// relying on tint to distinguish a combined track.
            var separatesRegions: Bool
        }

        /// The route, marker, and space between the marker and row card.
        struct Rail: Equatable {
            var lineWidth: CGFloat
            var toCardSpacing: CGFloat
            var nodeSize: CGFloat
            var nodeEmojiFont: Font
            var nodeFillOpacity: Double
            var nodeStrokeWidth: CGFloat
        }

        /// Spacing and surface treatment within each journey row.
        struct Row: Equatable {
            struct Sizing: Equatable {
                var baseHeight: CGFloat
                var verticalPadding: CGFloat
            }

            /// Single-day stops use their content height and less vertical padding.
            var singleDay = Sizing(baseHeight: 0, verticalPadding: 8)
            var spacing: CGFloat
            var labelSpacing: CGFloat
            var gap: CGFloat
            /// Every row reserves room for its content, then adds this full-year
            /// scale multiplied by `stintDays / daysInYear`.
            var baseHeight: CGFloat
            var yearScaleHeight: CGFloat
            var horizontalPadding: CGFloat
            var verticalPadding: CGFloat
            var cornerRadius: CGFloat
            var fillOpacity: Double
            var borderOpacity: Double
            var borderWidth: CGFloat
            var countHorizontalPadding: CGFloat
            var countVerticalPadding: CGFloat
            var countFillOpacity: Double
            /// Accessibility Dynamic Type stacks the count beneath the labels.
            var stacksDayCount: Bool

            func sizing(for dayCount: Int) -> Sizing {
                dayCount == 1 ? singleDay : Sizing(
                    baseHeight: baseHeight,
                    verticalPadding: verticalPadding,
                )
            }
        }

        /// The future planned-stay treatment appended after recorded journey
        /// rows. Its lighter fill and hatch distinguish intent from history.
        struct Planned: Equatable {
            var fillOpacity: Double
            var borderOpacity: Double
            var hatchOpacity: Double
            var hatchSpacing: CGFloat
            var hatchLineWidth: CGFloat
            var labelOpacity: Double
            var transitionHeight: CGFloat
            var joinedBaseHeight: CGFloat
            var joinedVerticalPadding: CGFloat
            var joinedLabelSpacing: CGFloat
            var joinedCountHorizontalPadding: CGFloat
            var joinedCountVerticalPadding: CGFloat
        }

        static let standard = TimelineStyle(
            overview: Overview(
                spacing: 12,
                padding: 16,
                cornerRadius: 24,
                background: Color.primary.opacity(0.035),
                border: Color.primary.opacity(0.1),
                borderWidth: 1,
                yearFont: .system(.title2, design: .serif).bold(),
                pinsToViewport: true,
            ),
            ribbon: Ribbon(
                monthLabelSpacing: 6,
                height: 18,
                track: Color.primary.opacity(0.07),
                border: Color.primary.opacity(0.12),
                borderWidth: 1,
                regionSpacing: 8,
                regionLabelSpacing: 4,
                separatesRegions: false,
            ),
            rail: Rail(
                lineWidth: 4,
                toCardSpacing: 10,
                nodeSize: 42,
                nodeEmojiFont: .system(size: 20),
                nodeFillOpacity: 0.18,
                nodeStrokeWidth: 2,
            ),
            row: Row(
                spacing: 12,
                labelSpacing: 3,
                gap: 8,
                baseHeight: 64,
                yearScaleHeight: 320,
                horizontalPadding: 14,
                verticalPadding: 12,
                cornerRadius: 18,
                fillOpacity: 0.09,
                borderOpacity: 0.24,
                borderWidth: 1,
                countHorizontalPadding: 10,
                countVerticalPadding: 6,
                countFillOpacity: 0.16,
                stacksDayCount: false,
            ),
            planned: Planned(
                fillOpacity: 0.035,
                borderOpacity: 0.14,
                hatchOpacity: 0.16,
                hatchSpacing: 8,
                hatchLineWidth: 1,
                labelOpacity: 0.7,
                transitionHeight: 16,
                joinedBaseHeight: 32,
                joinedVerticalPadding: 8,
                joinedLabelSpacing: 5,
                joinedCountHorizontalPadding: 8,
                joinedCountVerticalPadding: 4,
            ),
        )
    }
}

// MARK: - Typography

extension WhereStylesheet {
    /// The app's bespoke display faces — the few fonts that aren't one of Apple's
    /// semantic Dynamic Type text styles. Everyday text keeps using the semantic
    /// styles directly (they already scale and adapt); this is where a future
    /// typography theme would reskin the distinctive faces. (The region card's
    /// custom fonts live on ``CardStyle``; `EntryStamp`'s size-relative fonts stay
    /// intrinsic to it.)
    struct Typography: Equatable {
        /// The oversized SF Symbol at the top of each onboarding page.
        var onboardingIcon: Font

        static let standard = Typography(
            onboardingIcon: .system(size: 72),
        )
    }
}

// MARK: - Motion

extension WhereStylesheet {
    /// Shared animation values. Component slices select their resolved motion;
    /// views decide when to apply it.
    struct Motion: Equatable {
        /// The launch splash → app reveal.
        var reveal: Animation
        /// The Reduce-Motion fallback for the reveal.
        var reducedReveal: Animation
        /// One-shot fade for incidental appearance (e.g. the launch caption).
        var captionFade: Animation
        /// The reusable staged entrance used by marketing-style screens.
        var staggeredReveal: StaggeredReveal

        struct StaggeredReveal: Equatable {
            var animation: Animation
            var verticalOffset: CGFloat
            var delay: TimeInterval

            func presentation(
                isRevealed: Bool,
                motionIsStatic: Bool,
                order: Int,
            ) -> Presentation {
                guard !motionIsStatic else { return .visible }
                return Presentation(
                    opacity: isRevealed ? 1 : 0,
                    verticalOffset: isRevealed ? 0 : verticalOffset,
                    animation: animation.delay(Double(max(0, order)) * delay),
                )
            }

            struct Presentation: Equatable {
                var opacity: Double
                var verticalOffset: CGFloat
                var animation: Animation?

                static let visible = Presentation(
                    opacity: 1,
                    verticalOffset: 0,
                    animation: nil,
                )
            }
        }

        static let standard = Motion(
            reveal: .easeIn(duration: 0.16),
            reducedReveal: .easeInOut(duration: 0.2),
            captionFade: .easeOut(duration: 0.3),
            staggeredReveal: StaggeredReveal(
                animation: .easeOut(duration: 0.35),
                verticalOffset: 16,
                delay: 0.08,
            ),
        )
    }
}

// MARK: - Launch

extension WhereStylesheet {
    /// Timings for the launch splash (`LaunchSplashView`) and how long it lingers
    /// before the app reveals. Kept as tokens so the durations aren't hardcoded
    /// across the splash view and the `LifecycleContainer` seam.
    struct LaunchStyle: Equatable {
        var reveal = Reveal.zoom
        var revealAnimation = Motion.standard.reveal
        var captionAnimation: Animation? = Motion.standard.captionFade

        /// A slice selects the policy; SwiftUI constructs the transition at rendering time.
        enum Reveal: Equatable {
            case zoom
            case crossfade

            var transition: AnyTransition {
                switch self {
                    case .zoom:
                        .asymmetric(
                            insertion: .identity,
                            removal: .scale(scale: 16).combined(with: .opacity),
                        )
                    case .crossfade:
                        .opacity
                }
            }
        }

        /// The least time the splash stays up before the app reveals, passed to
        /// `LifecycleContainer`. Optimized launches finish near-instantly, so
        /// without this the splash (and its reveal) would flash past unseen.
        var minimumSplashDuration: Duration
        /// How long the splash lingers before the "getting things ready" caption
        /// fades in, so a normal fast launch never flashes it.
        var captionDelay: Duration

        static let standard = LaunchStyle(
            minimumSplashDuration: .milliseconds(800),
            captionDelay: .milliseconds(1200),
        )
    }
}

// MARK: - List icons and Settings

extension WhereStylesheet {
    struct RowIconStyle: Equatable {
        private static let standardSize: CGFloat = 29
        var size = standardSize

        var shape: RoundedRectangle {
            RoundedRectangle(cornerRadius: size * 7 / Self.standardSize, style: .continuous)
        }
    }

    /// Appearance and resolved motion for the Settings list. Per-section icon
    /// colors live on `SettingsDestination`; semantic system roles stay inline.
    struct SettingsStyle: Equatable {
        var syncRowLayout = ContentLayout.inline
        var iconForeground = Color.white
        var icon = RowIconStyle()
        /// Point size of the SF Symbol glyph inside the chip.
        var iconSymbolSize: CGFloat
        /// The animation used for both the scroll and the flash fade.
        var flashAnimation: Animation?
        /// How long the row stays highlighted before it fades back.
        var flashDuration: Duration

        static let standard = SettingsStyle(
            iconSymbolSize: 15,
            flashAnimation: .easeInOut(duration: 0.4),
            flashDuration: .seconds(1),
        )
    }
}

// MARK: - Feature discovery

extension WhereStylesheet {
    /// Appearance for the Siri conversation cards and the miniature widget
    /// surfaces in Settings' feature explorer.
    struct FeatureDiscoveryStyle: Equatable {
        var appIcon = AppIconPreview()
        var regionStyle = RegionStylePreview()
        var shareSheet = ShareSheetPreview.standard
        var evidenceArchive = EvidenceArchivePreview.standard

        struct AppIconPreview: Equatable {
            var layout = ContentLayout.inline
            var spacing: CGFloat = 8
        }

        struct RegionStylePreview: Equatable {
            var layout = ContentLayout.inline
            var spacing: CGFloat = 6
        }

        struct ShareSheetPreview: Equatable {
            var sourcesLayout: ContentLayout
            var sourceLayout: ContentLayout
            var sourcesSpacing: CGFloat
            var titleAlignment: TextAlignment

            static let standard = Self(
                sourcesLayout: .inline,
                sourceLayout: .stacked,
                sourcesSpacing: 12,
                titleAlignment: .center,
            )
            static let accessible = Self(
                sourcesLayout: .stacked,
                sourceLayout: .inline,
                sourcesSpacing: 8,
                titleAlignment: .leading,
            )
        }

        struct EvidenceArchivePreview: Equatable {
            var layout: ContentLayout
            var spacing: CGFloat

            static let standard = Self(layout: .inline, spacing: 8)
            static let accessible = Self(layout: .stacked, spacing: 6)
        }

        var marketingHeader: MarketingHeader
        var marketingPanel: MarketingPanel
        var backgroundPattern: BackgroundPattern
        var estimatedTime: EstimatedTime
        var siri: Siri
        var widgets: Widgets

        struct MarketingHeader: Equatable {
            var badgeSize: CGFloat
            var symbolPointSize: CGFloat
            var badgeTintOpacity: Double
            var contentMaxWidth: CGFloat
            var spacing: CGFloat
            var verticalPadding: CGFloat
        }

        struct MarketingPanel: Equatable {
            var cornerRadius: CGFloat
            var maxWidth: CGFloat
            var padding: CGFloat
            var contentSpacing: CGFloat
            var rowVerticalInset: CGFloat
        }

        struct BackgroundPattern: Equatable {
            var contourSpacing: CGFloat
            var primaryDistortion: CGFloat
            var secondaryDistortion: CGFloat
            var horizontalScale: CGFloat
            var centerXRatio: CGFloat
            var centerYRatio: CGFloat
            var phaseStep: CGFloat
            var lineWidth: CGFloat
            var opacity: Double
        }

        struct EstimatedTime: Equatable {
            var timelineHeight: CGFloat
            var timelineSpacing: CGFloat
            var calculationSpacing: CGFloat
            var segmentCornerRadius: CGFloat
            var legendDotSize: CGFloat
        }

        struct Siri: Equatable {
            var card: Card
            var bubble: Bubble
            var speakerIcon: SpeakerIcon
            var accent: Color

            struct Card: Equatable {
                var cornerRadius: CGFloat
                var maxWidth: CGFloat
                var padding: CGFloat
                var spacing: CGFloat
                var rowVerticalInset: CGFloat
            }

            struct Bubble: Equatable {
                var cornerRadius: CGFloat
                var horizontalPadding: CGFloat
                var verticalPadding: CGFloat
                var indent: CGFloat
            }

            struct SpeakerIcon: Equatable {
                var containerSize: CGFloat
                var symbolPointSize: CGFloat
            }
        }

        struct Widgets: Equatable {
            var device: Device
            var frame: Frame
            var wallpapers: Wallpapers
            var lockWidgetHeight: CGFloat

            struct Device: Equatable {
                var cornerRadius: CGFloat
                var contentMaxWidth: CGFloat
                var regularContentWidth: CGFloat
                var dynamicTypeLimit: DynamicTypeSize
                var padding: CGFloat
                var spacing: CGFloat
            }

            struct Frame: Equatable {
                var cornerRadius: CGFloat
                var padding: CGFloat
            }

            struct Wallpapers: Equatable {
                var home: Gradient
                var lock: Gradient

                struct Gradient: Equatable {
                    var top: Color
                    var bottom: Color
                }
            }

            func contentWidth(in containerWidth: CGFloat) -> CGFloat {
                let availableWidth = max(0, containerWidth - device.padding * 2)
                if availableWidth > device.contentMaxWidth {
                    return device.regularContentWidth
                }
                return min(availableWidth, device.contentMaxWidth)
            }
        }

        static let standard = FeatureDiscoveryStyle(
            marketingHeader: MarketingHeader(
                badgeSize: 76,
                symbolPointSize: 34,
                badgeTintOpacity: 0.14,
                contentMaxWidth: 560,
                spacing: 14,
                verticalPadding: 24,
            ),
            marketingPanel: MarketingPanel(
                cornerRadius: 20,
                maxWidth: 680,
                padding: 16,
                contentSpacing: 12,
                rowVerticalInset: 6,
            ),
            backgroundPattern: BackgroundPattern(
                contourSpacing: 30,
                primaryDistortion: 13,
                secondaryDistortion: 6,
                horizontalScale: 1.22,
                centerXRatio: 0.18,
                centerYRatio: 0.46,
                phaseStep: 0.31,
                lineWidth: 0.9,
                opacity: 0.12,
            ),
            estimatedTime: EstimatedTime(
                timelineHeight: 18,
                timelineSpacing: 3,
                calculationSpacing: 8,
                segmentCornerRadius: 5,
                legendDotSize: 10,
            ),
            siri: Siri(
                card: Siri.Card(
                    cornerRadius: 20,
                    maxWidth: 680,
                    padding: 16,
                    spacing: 12,
                    rowVerticalInset: 6,
                ),
                bubble: Siri.Bubble(
                    cornerRadius: 16,
                    horizontalPadding: 12,
                    verticalPadding: 10,
                    indent: 34,
                ),
                speakerIcon: Siri.SpeakerIcon(
                    containerSize: 28,
                    symbolPointSize: 12,
                ),
                accent: Color(white: 0.28),
            ),
            widgets: Widgets(
                device: Widgets.Device(
                    cornerRadius: 28,
                    contentMaxWidth: 560,
                    regularContentWidth: 320,
                    dynamicTypeLimit: .xLarge,
                    padding: 14,
                    spacing: 12,
                ),
                frame: Widgets.Frame(
                    cornerRadius: 18,
                    padding: 12,
                ),
                wallpapers: Widgets.Wallpapers(
                    home: Widgets.Wallpapers.Gradient(top: .indigo, bottom: .cyan),
                    lock: Widgets.Wallpapers.Gradient(top: .purple, bottom: .blue),
                ),
                lockWidgetHeight: 76,
            ),
        )
    }
}

// MARK: - Settings passport artwork

extension WhereStylesheet {
    /// Geometry shared only by the repeated passport seal artwork.
    struct PassportSealStyle: Equatable {
        var size: CGFloat
        var rotationDegrees: Double
        var outerLineWidth: CGFloat
        var innerLineWidth: CGFloat
        var innerInset: CGFloat
        var dashLength: CGFloat
        var dashSpacing: CGFloat
        var symbolFont: Font

        static let standard = PassportSealStyle(
            size: 52,
            rotationDegrees: -8,
            outerLineWidth: 2,
            innerLineWidth: 1,
            innerInset: 7,
            dashLength: 3,
            dashSpacing: 3,
            symbolFont: .title3,
        )
    }

    /// Appearance for the passport-style privacy statement in Settings.
    struct PrivacyPassportCardStyle: Equatable {
        var surface = SurfaceTreatment.reflective
        var headerLayout = ContentLayout.inline
        var cornerRadius: CGFloat
        var padding: CGFloat
        var sectionSpacing: CGFloat
        var headerSpacing: CGFloat
        var titleFont: Font
        var detailFont: Font
        var rosette: Rosette
        var reflectiveSurface: ReflectiveSurface
        var disclosure: Disclosure
        var outlineOpacity: Double
        var outlineWidth: CGFloat

        struct Rosette: Equatable {
            var wobble: CGFloat
            var lineWidth: CGFloat
            var primaryRingSpacing: CGFloat
            var secondaryRingSpacing: CGFloat
            var primaryOpacity: Double
            var secondaryOpacity: Double
        }

        struct ReflectiveSurface: Equatable {
            var backgroundTop: Color
            var backgroundBottom: Color
            var accent: Color
            var intensity: Double
            var staticGlintIntensity: Double
            var staticPose: Pose

            struct Pose: Equatable {
                var roll: Double
                var pitch: Double
            }
        }

        struct Disclosure: Equatable {
            var layout = ContentLayout.inline
            var rowSpacing: CGFloat
            var cornerRadius: CGFloat
            var padding: CGFloat
            var contentSpacing: CGFloat
            var textSpacing: CGFloat
            var iconSize: CGFloat
            var symbolFont: Font
            var titleFont: Font
            var detailFont: Font
            var statusFont: Font
            var statusHorizontalPadding: CGFloat
            var statusVerticalPadding: CGFloat
            var fillOpacity: Double
            var strokeOpacity: Double
            var strokeWidth: CGFloat
            var statusFillOpacity: Double
        }

        static let standard = PrivacyPassportCardStyle(
            cornerRadius: 20,
            padding: 16,
            sectionSpacing: 12,
            headerSpacing: 12,
            titleFont: .headline,
            detailFont: .subheadline,
            rosette: Rosette(
                wobble: 5,
                lineWidth: 0.75,
                primaryRingSpacing: 10,
                secondaryRingSpacing: 16,
                primaryOpacity: 0.1,
                secondaryOpacity: 0.06,
            ),
            reflectiveSurface: ReflectiveSurface(
                backgroundTop: Color(red: 0.08, green: 0.18, blue: 0.34),
                backgroundBottom: Color(red: 0.02, green: 0.07, blue: 0.16),
                accent: Color(red: 0.88, green: 0.72, blue: 0.32),
                intensity: 0.28,
                staticGlintIntensity: 0.28,
                staticPose: .init(roll: 0.3, pitch: -0.15),
            ),
            disclosure: Disclosure(
                rowSpacing: 8,
                cornerRadius: 12,
                padding: 10,
                contentSpacing: 10,
                textSpacing: 3,
                iconSize: 32,
                symbolFont: .subheadline,
                titleFont: .subheadline,
                detailFont: .footnote,
                statusFont: .footnote,
                statusHorizontalPadding: 8,
                statusVerticalPadding: 4,
                fillOpacity: 0.08,
                strokeOpacity: 0.18,
                strokeWidth: 0.75,
                statusFillOpacity: 0.14,
            ),
            outlineOpacity: 0.32,
            outlineWidth: 1,
        )
    }

    /// Appearance for a flat, single-ink stamp banner.
    struct StampBannerStyle: Equatable {
        var layout = ContentLayout.inline
        var tint: Color
        var padding: CGFloat
        var contentSpacing: CGFloat
        var titleFont: Font
        var detailFont: Font
        var outlineWidth: CGFloat
        var rosette: Rosette
        var ink: Ink

        struct Rosette: Equatable {
            var wobble: CGFloat
            var lineWidth: CGFloat
            var primaryRingSpacing: CGFloat
            var secondaryRingSpacing: CGFloat
        }

        struct Ink: Equatable {
            var outlineOpacity: Double
            var primaryRosetteOpacity: Double
            var secondaryRosetteOpacity: Double
            var sealOpacity: Double
            var titleOpacity: Double
            var detailOpacity: Double
            var accessoryOpacity: Double

            static let standard = Ink(
                outlineOpacity: 0.72,
                primaryRosetteOpacity: 0.1,
                secondaryRosetteOpacity: 0.06,
                sealOpacity: 0.9,
                titleOpacity: 1,
                detailOpacity: 0.68,
                accessoryOpacity: 0.86,
            )

            static let increasedContrast = Ink(
                outlineOpacity: 1,
                primaryRosetteOpacity: 0.16,
                secondaryRosetteOpacity: 0.1,
                sealOpacity: 1,
                titleOpacity: 1,
                detailOpacity: 0.9,
                accessoryOpacity: 1,
            )
        }

        static let openSource = StampBannerStyle(
            tint: .accentColor,
            padding: 16,
            contentSpacing: 12,
            titleFont: .headline,
            detailFont: .subheadline,
            outlineWidth: 1.5,
            rosette: Rosette(
                wobble: 5,
                lineWidth: 0.75,
                primaryRingSpacing: 10,
                secondaryRingSpacing: 16,
            ),
            ink: .standard,
        )

        static let plannedStayWarning = StampBannerStyle(
            tint: .orange,
            padding: 16,
            contentSpacing: 12,
            titleFont: .headline,
            detailFont: .subheadline,
            outlineWidth: 1.5,
            rosette: Rosette(
                wobble: 5,
                lineWidth: 0.75,
                primaryRingSpacing: 10,
                secondaryRingSpacing: 16,
            ),
            ink: .standard,
        )
    }
}

// MARK: - Palette

extension WhereStylesheet {
    /// App-level colors that aren't owned by a single component — chiefly the
    /// screen backdrops. This is the primary surface a future app-wide or
    /// seasonal theme reskins. (Per-region tints stay in `RegionStyle`; adaptive
    /// system roles like `.secondary` stay inline; `.accentColor` follows the
    /// app's tint.)
    struct Palette: Equatable {
        var primary: Primary
        var splash: Splash
        var onboarding: Onboarding

        /// The Primary tab's deep "passport cover" backdrop (top → bottom).
        struct Primary: Equatable {
            var backgroundTop: Color
            var backgroundBottom: Color
        }

        /// The launch splash: an adaptive backdrop (follows light/dark) with a
        /// subtle radial vignette and a brand-tinted icon glow / radar. The
        /// reassurance caption uses inline adaptive roles (`.primary` /
        /// `.secondary`), per the "adaptive system roles stay inline" rule.
        struct Splash: Equatable {
            var background: Color
            var vignetteCenter: Color
            var vignetteEdge: Color
            var iconGlow: Color
        }

        /// The onboarding backdrop (top → bottom).
        struct Onboarding: Equatable {
            var backgroundTop: Color
            var backgroundBottom: Color
        }

        static let standard = Palette(
            primary: Primary(
                backgroundTop: Color(red: 0.07, green: 0.08, blue: 0.13),
                backgroundBottom: Color(red: 0.02, green: 0.02, blue: 0.05),
            ),
            splash: Splash(
                // Adaptive so the splash follows the app's light/dark mode. The
                // vignette runs from a slightly-elevated center to the base
                // background, giving a soft "spotlight" in dark and a near-flat
                // clean backdrop in light (the two are close there).
                background: Color(.systemBackground),
                vignetteCenter: Color(.secondarySystemBackground),
                vignetteEdge: Color(.systemBackground),
                iconGlow: .accentColor,
            ),
            onboarding: Onboarding(
                backgroundTop: Color(.systemBackground),
                backgroundBottom: Color.accentColor.opacity(0.12),
            ),
        )
    }
}

// MARK: - Themes

/// The Where app's Broadway themes, seeded at the root by `whereBroadwayRoot()`.
/// Carries the selected presentation identity independently from system traits.
/// Standard uses reflective surfaces; the stable Alternate identity renders Flat.
enum WhereThemes {
    static func current(theme: WhereTheme) -> BThemes {
        var themes = BThemes()
        themes[WhereTheme.self] = theme
        return themes
    }
}

// MARK: - Root

extension View {
    /// Seeds the Where app's Broadway context — live system traits plus
    /// ``WhereThemes`` — so descendants resolve `@Environment(\.stylesheet)`
    /// against real traits rather than ``WhereStylesheet/default``.
    ///
    /// Also seeds `\.regionStyles` for the app's region cards, calendar, widget
    /// gallery, and intent snippets. Apps pass the live resolver from their
    /// session. Standalone previews can use the default region appearances.
    ///
    /// The root reuses an injected region-outline `Path` cache, or owns one
    /// when none is supplied. Nested roots share render artifacts with their
    /// parent without a process-global UI singleton.
    public func whereBroadwayRoot(
        theme: WhereTheme = .standard,
        regionStyles: RegionStyleResolver = .default,
    ) -> some View {
        modifier(WhereBroadwayRootModifier(theme: theme, regionStyles: regionStyles))
    }
}

/// Reuses inherited render resources, with a root-owned fallback, and injects
/// them alongside the Broadway/design context.
private struct WhereBroadwayRootModifier: ViewModifier {
    let theme: WhereTheme
    let regionStyles: RegionStyleResolver
    @Environment(\.regionOutlinePathCache) private var inheritedOutlinePathCache
    @State private var regionOutlinePathCache = RegionOutlinePathCache()

    func body(content: Content) -> some View {
        content
            .broadwayRoot(themes: WhereThemes.current(theme: theme))
            .environment(\.regionStyles, regionStyles)
            .environment(
                \.regionOutlinePathCache,
                inheritedOutlinePathCache ?? regionOutlinePathCache,
            )
    }
}

// MARK: - Environment

@MainActor
extension EnvironmentValues {
    /// The active Where design tokens, resolved from the Broadway `BContext`
    /// seeded by `whereBroadwayRoot()`. With no root present (e.g. isolated
    /// previews) the default empty context yields ``WhereStylesheet/default``.
    /// A resolution failure is a programmer error (the initializer never throws),
    /// so it traps in debug and falls back to `default` in release.
    var stylesheet: WhereStylesheet {
        bContext.stylesheet(WhereStylesheet.self, fallback: .default)
    }
}

// MARK: - Locations background

extension WhereStylesheet {
    /// Stationary security print behind the selected year's screens and sheets.
    struct LocationsBackgroundStyle: Equatable {
        enum Paper {
            case standard
            case grouped
        }

        func color(for paper: Paper) -> Color {
            switch paper {
                case .standard: Color(uiColor: .systemBackground)
                case .grouped: Color(uiColor: .systemGroupedBackground)
            }
        }

        var ink = Color.primary
        var showsInk = true
        var preferredCellSize: CGFloat = 54
        var artwork = CardStyle.RegionShape.Artwork(
            center: CGPoint(x: 0.5, y: 0.5),
            extent: CGSize(width: 0.545, height: 0.545),
            scale: 1,
            fillOpacity: 0,
            stroke: .init(opacity: 0.043, width: 1.1),
        )
        var maximumAspectScale: CGFloat = 1.25
        var rosette = CardStyle.Rosette(
            wobble: 0.04,
            lineWidth: 0.5,
            primaryRingSpacing: 18,
            secondaryRingSpacing: 25,
        )
        var rosetteOpacity: Double = 0.015
    }
}

extension WhereStylesheet {
    /// A resolved arrangement, independent of the trait that selected it.
    enum ContentLayout: Equatable {
        case inline
        case stacked
    }

    /// Layout for the Calendar/Timeline selector at the bottom of Your Year.
    struct YearModePickerStyle: Equatable {
        var layout = ContentLayout.inline
        var motion = Motion()

        struct Motion: Equatable {
            let crossfade = Animation.easeInOut(duration: 0.4)
            private let duration = 0.56
            var usesSpatialMotion = true

            /// Use elapsed time in both directions. Each month applies its own easing.
            var exchange: Animation {
                .linear(duration: duration)
            }

            var selection: Animation? {
                usesSpatialMotion ? .snappy(duration: 0.28) : nil
            }

            // Give Timeline time to lay out its ribbon while the labels start
            // fading. Otherwise the first measured frame can miss most of the fold.
            private let calendarHandoff = 0.14
            private let ribbonHandoff = 0.05
            private var travelSpan: Double {
                1 - calendarHandoff - ribbonHandoff
            }

            func travel(at progress: Double) -> Double {
                if progress >= 1 - ribbonHandoff {
                    return 1
                }
                return unit((progress - calendarHandoff) / travelSpan)
            }

            private func unit(_ value: Double) -> Double {
                min(1, max(0, value))
            }

            private func ease(_ value: Double) -> Double {
                let t = unit(value)
                return t * t * (3 - 2 * t)
            }

            func foldedBand(in grid: CGRect) -> CGRect {
                let width = grid.width * 0.84
                let height: CGFloat = 9
                return CGRect(
                    x: grid.midX - width / 2,
                    y: grid.minY + grid.height * 0.43 - height / 2,
                    width: width,
                    height: height,
                )
            }

            struct MonthPose {
                let fold: CGFloat
                let horizontal: CGFloat
                let vertical: CGFloat
                let offsetY: CGFloat
                let compression: CGFloat
            }

            func pose(month: Int, at travel: Double) -> MonthPose {
                // January leads December by 54 ms even if some months have no visits.
                let lag = 0.054 / (duration * travelSpan)
                let start = lag * Double(month - 1) / 11
                let local = unit((travel - start) / (1 - lag))

                // Start pulling upward before the weeks have finished folding.
                let fold = ease(local / 0.37)
                let gatherStart = 0.235
                let landing = 0.825
                let gather = unit((local - gatherStart) / (landing - gatherStart))
                let horizontal = ease(gather)
                let lift = gather * (1 - gather)
                let vertical = horizontal + 1.7 * lift * lift
                let press = 3.4 * sin(.pi * fold) * (1 - horizontal)
                let arc = 4 * sin(.pi * horizontal)

                // Once the dates line up, only the thickness of the band rebounds.
                let settle = unit((local - landing) / (1 - landing))
                let compression = settle == 1 ? 0 : 2.4 * 1.6 * exp(-3.35 * settle) *
                    sin(3 * .pi * settle)
                return MonthPose(
                    fold: fold,
                    horizontal: horizontal,
                    vertical: vertical,
                    offsetY: press - arc,
                    compression: compression,
                )
            }

            func inkOpacity(in mode: YearMode, at visibility: Double) -> Double {
                switch mode {
                    // Let the calendar labels fade as the first weeks start to fold.
                    case .calendar: 1 - ease((1 - visibility - 0.07) / 0.23)
                    case .timeline: unit(2 * (1 - (1 - visibility) / ribbonHandoff))
                }
            }

            func opacity(at progress: Double, calendarOpacity: Double) -> Double {
                let pickup = 1 - inkOpacity(in: .calendar, at: 1 - progress)
                // Two half-transparent copies only give 75% coverage. Let the
                // band regain full color before releasing the drawing above it.
                let release = min(1, 2 * (1 - progress) / ribbonHandoff)
                let intensity = ease(travel(at: progress) / 0.55)
                return pickup * release * (calendarOpacity + (1 - calendarOpacity) * intensity)
            }

            /// Fade the old forecast away before the same card appears at a
            /// different height. The shared dates stay visible across the switch.
            func screenOpacity(at visibility: Double) -> Double {
                ease(2 * visibility - 1)
            }
        }
    }

    struct LoggedDayStyle: Equatable {
        var layout = ContentLayout.inline
    }

    struct ThemePickerStyle: Equatable {
        var layout = ContentLayout.inline
        var spacing: CGFloat = 12
        /// Two 176-point specimens plus their gap keep counts readable in a narrow pane.
        var minimumInlineWidth: CGFloat = 364
    }
}

extension WhereStylesheet {
    /// Shared first-run framing; illustrations reuse the production card renderers.
    struct OnboardingStyle: Equatable {
        var backgroundColor = Color(uiColor: .systemGroupedBackground)
        var controlBackgroundColor = Color(uiColor: .secondarySystemGroupedBackground)
        var footer = Footer()
        var welcome = Welcome()

        struct Welcome: Equatable {
            var minimumDuration: Duration = .milliseconds(1500)
            var reveal = LaunchStyle.Reveal.zoom
            var revealAnimation: Animation = .easeInOut(duration: 0.6)
        }

        struct Footer: Equatable {
            var backgroundOpacity: Double = 0.96
        }

        var pageIndicatorClearance: CGFloat = 44
        var restoreProgressWidth: CGFloat = 224
        var padding: CGFloat = 24
        var contentSpacing: CGFloat = 28
        var cornerRadius: CGFloat = 28
        var usesOpaqueSurfaces = false
        var showsArtwork = true
    }
}
