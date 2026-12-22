import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore
import WherePresentation

/// Home-screen widget content: which region(s) today already counts for.
/// Renders from a `WidgetSnapshot` value, so the widget extension's
/// `TimelineProvider` owns all I/O and this view stays trivially hostable
/// in previews and tests. Deliberately lighter than the app's passport
/// cards — no Canvas, glass, or shadows — to respect the widget render
/// budget.
public struct TodayWidgetView: View {
    private let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    @Environment(\.widgetStylesheet) private var stylesheet

    private var regions: [Region] {
        snapshot.orderedDayRegions
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.small) {
            TodayWidgetHeader(day: snapshot.day)

            Spacer(minLength: 0)

            if let hero = regions.first, regions.count == 1 {
                TodayWidgetHero(region: hero)
            } else if regions.isEmpty {
                HomeWidgetEmptyState(
                    symbol: .locationSlash,
                    title: WherePresenceFormat.todayEmpty,
                )
            } else {
                TodayWidgetRegionList(regions: regions)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetFormat.todayAccessibilityLabel(date: snapshot.day))
        .accessibilityValue(WidgetFormat.todayAccessibilityValue(regions: regions))
    }
}

private struct TodayWidgetHeader: View {
    let day: Date

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            HomeWidgetTitle(title: WherePresenceFormat.todayTitle)
            Spacer(minLength: 0)
            Text(day, format: .dateTime.month(.abbreviated).day())
                .font(.caption2.weight(.medium))
                .foregroundStyle(.tertiary)
        }
    }
}

/// The common case — one region so far today — gets the full passport
/// treatment: big emoji, serif uppercase name in the region's tint.
private struct TodayWidgetHero: View {
    let region: Region

    @Environment(\.widgetStylesheet) private var stylesheet
    @Environment(\.regionStyles) private var regionStyles

    var body: some View {
        let style = regionStyles.style(for: region)
        VStack(alignment: .leading, spacing: stylesheet.xSmall) {
            Text(style.emoji)
                .font(.largeTitle)
                .accessibilityHidden(true)
            Text(region.localizedName)
                .font(stylesheet.widgetHeroRegion)
                .textCase(.uppercase)
                .tracking(1)
                .foregroundStyle(style.tint)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
        }
    }
}

/// A multi-region day (e.g. a CA→NY flight) lists each region compactly.
private struct TodayWidgetRegionList: View {
    let regions: [Region]

    @Environment(\.widgetStylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.xSmall) {
            ForEach(regions, id: \.self) { region in
                TodayWidgetRegionRow(region: region)
            }
        }
    }
}

private struct TodayWidgetRegionRow: View {
    let region: Region

    @Environment(\.widgetStylesheet) private var stylesheet
    @Environment(\.regionStyles) private var regionStyles

    var body: some View {
        let style = regionStyles.style(for: region)
        HStack(spacing: stylesheet.small) {
            Text(style.emoji)
                .font(.caption)
                .accessibilityHidden(true)
            Text(region.localizedName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(style.tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

#if DEBUG
    extension TodayWidgetView: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            SnapshotCase(
                name: "SingleRegion",
                configurations: .componentRepresentative,
                settle: .immediate,
            ) {
                TodayWidgetView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [.california],
                    totals: [.california: 132],
                ))
            }
            SnapshotCase(
                name: "MultiRegion",
                configurations: .componentLightDark,
                settle: .immediate,
            ) {
                TodayWidgetView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [.california, .newYork],
                    totals: [.california: 132, .newYork: 41],
                ))
            }
            SnapshotCase(name: "Empty", configurations: .componentLightDark, settle: .immediate) {
                TodayWidgetView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [],
                    totals: [:],
                ))
            }
        }
    }

    #Preview {
        TodayWidgetView.snapshotPreviews
    }
#endif
