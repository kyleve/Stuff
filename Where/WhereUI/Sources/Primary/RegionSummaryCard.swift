import Foundation
import RegionKit
import SFSafeSymbols
import SwiftUI
import WhereCore
import WherePresentation

/// A themed region-day summary with compact paper cards for Elsewhere.
struct RegionSummaryCard: View {
    /// Why the shared card is being rendered. A theme specimen keeps the real
    /// compact-card surface and hierarchy, but omits the provenance stamp that
    /// cannot remain legible in the narrow half-column preview.
    enum RenderPurpose {
        case content
        case appearancePreview
        case themeSpecimen
    }

    let regionDays: RegionDays
    var caption: String?
    /// An optional reverse-geocoded "where" teaser (e.g. "Paris, France"),
    /// shown beneath the region name. Used on the Elsewhere cards; `nil` on the
    /// Locations cards, which intentionally stay a pure passport stamp.
    var places: String?

    /// The caller selects a presentation; the stylesheet resolves its complete
    /// geometry and surface, including compact primary specimens for galleries.
    var variant: WhereStylesheet.CardStyle.Variant = .regular

    var renderPurpose: RenderPurpose = .content
    var previewInk: RegionInkChange?

    /// When `true`, the card's Liquid Glass reacts to touch with the system's
    /// interactive press (scale + illumination), so a tappable card feels
    /// physical without a custom animation. The Primary cards opt in; the
    /// display-only / link cards leave it `false`.
    var interactive = false

    /// Calendar days in the year being summarized; the ambient bar is drawn as
    /// a fraction of this. Callers pass the selected year's real length
    /// (`YearReportModel.daysInSelectedYear`); the default is only for previews.
    var yearLength = 365

    /// The forecasted total rendered behind recorded progress. Locations cards
    /// supply it when Estimated Time & Planning is visible; other cards omit it.
    var estimatedDays: DayBounds?

    /// The calendar year being summarized, inked onto the entry stamp. Callers
    /// pass `WhereSession.selectedYear`; the default is only for previews.
    var year = WhereModel.currentYear

    /// Drives the card's light sheen. Locations and the region editor pass a
    /// live `TiltProvider`; callers without one use the card's static pose.
    var tilt: TiltProvider?

    /// An explicit style to render instead of resolving the region's look from
    /// `\.regionStyles`. The region-customization screen passes the in-progress
    /// draft appearance. The card designer also supplies its own override.
    var styleOverride: RegionStyle?

    /// Recorded fixes from the card's selected-year projection. Primary and
    /// Elsewhere cards share the same clipping and constellation renderer.
    var recordedPoints: [RegionDayPoint] = []

    /// Whether the card renders `recordedPoints`. Both tabs bind this to the
    /// user's Appearance preference so hiding dots leaves the raw data intact.
    var showsRecordedPoints = true

    /// Identity of the loaded recorded-point snapshot. Callers supply it to
    /// restart projection only when the underlying point content changes.
    var recordedPointsID: RegionCardLocations.ID?

    /// Loaded from the root-owned UI path cache. The large watermark uses
    /// medium fidelity, the stamp uses small, and the repeated border uses
    /// micro. Point-only refreshes retain the previous value until its updated
    /// constellation is ready, so the static artwork never blinks out.
    @State private var artworkModel = RegionArtworkModel<
        RegionArtworkLoadID.StaticArtworkID,
        RegionArtworkPaths
    >()

    private var regionPaths: RegionArtworkPaths? {
        artworkModel.artwork(for: regionArtworkLoadID.staticArtworkID)
    }

    @Environment(\.stylesheet) private var stylesheet

    @Environment(\.regionStyles) private var regionStyles
    #if DEBUG
        // The live designer draft is a runtime override, outside the cached base slice.
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.cardDesignerConfiguration) private var cardDesignerConfiguration
    #endif

    private var cardStyles: WhereStylesheet.CardStyles {
        #if DEBUG
            if let cardDesignerConfiguration {
                return cardDesignerConfiguration.resolve(
                    over: stylesheet.card,
                    colorScheme: colorScheme,
                )
            }
        #endif
        return stylesheet.card
    }

    /// The resolved spec for this card's variant, read once so the rest of the
    /// view is a straight-line render with no `compact` branching.
    private var card: WhereStylesheet.CardStyle {
        cardStyles[variant]
    }

    private var style: RegionStyle {
        styleOverride ?? regionStyles.style(for: regionDays.region)
    }

    /// Paper artwork uses the original region color. Dark glass uses a pale
    /// derivative while interactive Liquid Glass illuminates nearby surfaces.
    private var securityPrintTint: Color {
        printTint(style.tint)
    }

    private func printTint(_ color: Color) -> Color {
        card.paper == nil ? cardStyles.securityPrint.tint(color) : color
    }

    private var contentTint: Color {
        card.contentTint.apply(to: style.tint)
    }

    private var foregroundPrintTint: Color {
        card.paper == nil ? card.contentTint.apply(to: securityPrintTint) : style.tint
    }

    private var regionArtworkLoadID: RegionArtworkLoadID {
        RegionArtworkLoadID(
            region: regionDays.region,
            variant: variant,
            isEnabled: card.regionShape != nil,
            showsRecordedPoints: showsRecordedPoints,
            recordedPointsID: recordedPointsID,
        )
    }

    /// How a count change plays out while the card is on screen. Reduce Motion is
    /// already resolved into it by the stylesheet.
    private var dayCount: WhereStylesheet.CardStyles.DayCountStyle {
        cardStyles.dayCount
    }

    private var accessibilityLabel: String {
        guard let estimatedDays else {
            return WhereFormat.regionDaysAccessibility(
                region: regionDays.region.localizedName,
                days: regionDays.days,
            )
        }
        return WhereFormat.regionDaysEstimatedAccessibility(
            region: regionDays.region.localizedName,
            recordedDays: regionDays.days,
            estimatedDays: estimatedDays,
        )
    }

    private func loadRegionOutlines(_ regionOutlinePathCache: RegionOutlinePathCache) async
        -> RegionArtworkPaths?
    {
        guard card.regionShape != nil else { return nil }
        async let watermark = regionOutlinePathCache.watermark(
            for: regionDays.region,
            points: showsRecordedPoints ? recordedPoints : [],
        )
        async let stamp = regionOutlinePathCache.path(
            for: regionDays.region,
            resolution: .small,
        )
        async let microprint = regionOutlinePathCache.path(
            for: regionDays.region,
            resolution: .micro,
        )
        let (background, stampPath, microprintPath) = await (watermark, stamp, microprint)
        guard Task.isCancelled == false else { return nil }
        let constellation = cardStyles.constellation
        return RegionArtworkPaths(
            watermark: background.path,
            stamp: stampPath,
            microprint: microprintPath,
            constellation: RegionLocationConstellationLayout.selectedPoints(
                from: background.points,
                inside: background.path,
                gridResolution: constellation.gridResolution,
                maximumCount: constellation.maximumPointCount,
            ),
        )
    }

    private func securityPrint(_ tint: Color) -> RegionCardSecurityPrint {
        RegionCardSecurityPrint(
            card: card,
            cardStyles: cardStyles,
            tint: tint,
            symbol: style.symbol,
            regionPaths: regionPaths,
            showsRecordedPoints: showsRecordedPoints,
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: card.contentSpacing) {
            HStack(alignment: .top, spacing: stylesheet.spacing.large) {
                RegionCardLabels(
                    name: regionDays.region.localizedName,
                    caption: caption,
                    places: places,
                    card: card,
                    contentTint: contentTint,
                    nameOpacity: cardStyles.nameOpacity,
                )

                Spacer(minLength: 0)

                if renderPurpose != .themeSpecimen {
                    EntryStamp(
                        title: regionDays.region.localizedName.uppercased(),
                        year: year,
                        symbol: style.symbol,
                        tint: foregroundPrintTint,
                        style: card.entryStamp,
                        regionPath: regionPaths?.stamp ?? Path(),
                        regionShape: card.regionShape,
                    )
                    .anchorPreference(key: RegionStampBounds.self, value: .bounds) { anchor in
                        renderPurpose == .appearancePreview ? anchor : nil
                    }
                }
            }

            if let estimatedDays {
                LocationCardEstimateSticker(
                    recordedDays: regionDays.days,
                    estimatedDays: estimatedDays,
                    regionTint: contentTint,
                    securityPrintTint: foregroundPrintTint,
                    card: card,
                    style: cardStyles.estimateSticker,
                    transition: dayCount,
                )
            } else {
                LocationCardDayCount(
                    days: regionDays.days,
                    tint: contentTint,
                    card: card,
                    transition: dayCount.transition(days: regionDays.days),
                )
            }

            if card.showsProgress {
                RegionCardProgress(
                    recordedDays: regionDays.days,
                    estimatedDays: estimatedDays,
                    yearLength: yearLength,
                    barHeight: card.progressBarHeight,
                    contentTint: contentTint,
                    securityPrintTint: securityPrintTint,
                    estimatedProgressOpacity: cardStyles.estimatedProgressOpacity,
                )
            }
        }
        // What makes the count's `.contentTransition` run at all — one morphs
        // only inside an animation transaction — and it sweeps the ambient bar,
        // which reads the same count, in the same beat.
        .animation(dayCount.animation, value: regionDays.days)
        .animation(dayCount.animation, value: estimatedDays)
        .padding(card.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .backgroundPreferenceValue(RegionStampBounds.self) { stamp in
            if renderPurpose == .appearancePreview, let stamp,
               let regionPaths, !regionPaths.stamp.isEmpty, !regionPaths.watermark.isEmpty
            {
                RegionInkReveal(
                    stamp: stamp,
                    change: previewInk,
                    previous: previewInk.map { printTint($0.from.color) },
                    current: securityPrintTint,
                    draw: securityPrint,
                )
            } else {
                securityPrint(securityPrintTint)
            }
        }
        .modifier(RegionCardSurface(
            card: card,
            glassTintOpacity: cardStyles.glassTintOpacity,
            tint: style.tint,
            interactive: interactive,
            tilt: tilt,
        ))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(places ?? "")
        .regionArtworkTask(
            id: regionArtworkLoadID,
            displayKey: regionArtworkLoadID.staticArtworkID,
            model: artworkModel,
            load: loadRegionOutlines,
        )
    }
}

/// Restarts cached artwork loading when a designer changes the outline treatment
/// or the user changes GPS-dot visibility without changing the card's region.
struct RegionArtworkLoadID: Equatable {
    struct StaticArtworkID: Equatable {
        let region: Region
        let variant: WhereStylesheet.CardStyle.Variant
        let isEnabled: Bool
    }

    let region: Region
    let variant: WhereStylesheet.CardStyle.Variant
    let isEnabled: Bool
    let showsRecordedPoints: Bool
    let recordedPointsID: RegionCardLocations.ID?

    var staticArtworkID: StaticArtworkID {
        StaticArtworkID(
            region: region,
            variant: variant,
            isEnabled: isEnabled,
        )
    }
}

/// The cached render artifacts both card sizes consume together.
struct RegionArtworkPaths {
    let watermark: Path
    let stamp: Path
    let microprint: Path
    let constellation: [RegionLocationConstellationLayout.Point]
}

#if DEBUG
    #Preview {
        VStack {
            RegionSummaryCard(
                regionDays: RegionDays(region: .california, days: 148),
                caption: "Home base",
                year: 2026,
            )
            RegionSummaryCard(
                regionDays: RegionDays(region: .france, days: 22),
                variant: .elsewhere,
                year: 2026,
            )
        }
        .padding()
        .whereBroadwayRoot()
    }

    #Preview("Changing count") {
        ChangingCountPreview()
            .whereBroadwayRoot()
    }

    /// Stands in for the count changing under the user, which is otherwise only
    /// reachable by waiting for a sample to land: stepping the count plays the
    /// same morph the live card does.
    private struct ChangingCountPreview: View {
        @State private var days = 148

        var body: some View {
            VStack {
                RegionSummaryCard(
                    regionDays: RegionDays(region: .california, days: days),
                    caption: "Home base",
                    year: 2026,
                )
                Stepper(value: $days, in: 0 ... 365) {
                    Text(verbatim: "Days: \(days)")
                }
            }
            .padding()
        }
    }
#endif

#if DEBUG
    import SnapshotKit

    extension RegionSummaryCard: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            let portugal = Region(rawValue: "pt")
            let islands = ["pt", "es", "gb"].compactMap(Region.init(rawValue:))
            let visits = [
                Coordinate(latitude: 38.72, longitude: -9.14),
                Coordinate(latitude: 37.78, longitude: -25.5),
            ].map { RegionDayPoint(coordinate: $0, horizontalAccuracy: 10) }
            let cache = PreviewSupport.snapshotArtworkCache
            whereSnapshot(
                name: "EuropeanIslands",
                configurations: .componentLightDark,
                measurementReadiness: .immediate,
                prepareForCapture: {
                    await PreviewSupport.loadCardArtwork(for: islands, cache: cache)
                    if let portugal {
                        _ = await cache.watermark(for: portugal, points: visits)
                    }
                },
            ) {
                VStack {
                    if let portugal {
                        RegionSummaryCard(
                            regionDays: RegionDays(region: portugal, days: 12),
                            caption: "Lisbon",
                            year: 2026,
                            recordedPoints: Array(visits.prefix(1)),
                        )
                        RegionSummaryCard(
                            regionDays: RegionDays(region: portugal, days: 12),
                            caption: "Lisbon and the Azores",
                            year: 2026,
                            recordedPoints: visits,
                        )
                    }
                    ForEach(islands.filter { $0 != portugal }, id: \.self) { region in
                        RegionSummaryCard(
                            regionDays: RegionDays(region: region, days: 12),
                            year: 2026,
                        )
                    }
                }
                .padding()
                .background(.background)
                .environment(\.regionOutlinePathCache, cache)
            }
            for variant in [
                WhereStylesheet.CardStyle.Variant.regular,
                .compact,
                .column,
                .elsewhere,
            ] {
                themedSnapshot(variant: variant, reduceTransparency: false)
                themedSnapshot(variant: variant, reduceTransparency: true)
            }
        }

        private static func themedSnapshot(
            variant: WhereStylesheet.CardStyle.Variant,
            reduceTransparency: Bool,
        ) -> SnapshotCase {
            let cache = PreviewSupport.snapshotArtworkCache
            let name = switch variant {
                case .regular: "Regular"
                case .compact: "Compact"
                case .column: "Column"
                case .elsewhere: "Elsewhere"
            }
            return whereThemeSnapshot(
                name: name + (reduceTransparency ? "ReduceTransparency" : ""),
                configurations: reduceTransparency ? .componentLightDark : .componentRepresentative,
                // Artwork changes only the fixed stamp and backgrounds, never card height.
                measurementReadiness: .immediate,
                prepareForCapture: {
                    _ = await cache.path(for: .california, resolution: .medium)
                    _ = await cache.path(for: .california, resolution: .small)
                    _ = await cache.path(for: .california, resolution: .micro)
                },
            ) {
                RegionSummaryCard(
                    regionDays: RegionDays(
                        region: .california,
                        days: variant == .elsewhere ? 2 : 148,
                    ),
                    places: variant == .elsewhere ? "San Francisco, United States" : nil,
                    variant: variant,
                    estimatedDays: variant == .elsewhere ? nil : DayBounds(lower: 180, upper: 220),
                    year: 2026,
                )
                .padding(24)
                .background(.background)
                .environment(\.regionOutlinePathCache, cache)
                .bTraitOverrides { traits, overrides in
                    var accessibility = traits.accessibility
                    accessibility.isReduceTransparencyEnabled = reduceTransparency
                    overrides.accessibility = accessibility
                }
            }
        }
    }

    #Preview("Themes") {
        RegionSummaryCard.snapshotPreviews
    }
#endif
