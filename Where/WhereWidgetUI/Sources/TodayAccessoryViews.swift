import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore
import WherePresentation
import WidgetKit

/// Lock-screen inline accessory (the single line above the clock): today's
/// region name(s) behind the first region's symbol. The slot renders
/// monochrome and truncates aggressively, so this stays a bare `Label`.
public struct TodayInlineAccessoryView: View {
    private let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    @Environment(\.regionStyles) private var regionStyles

    private var regions: [Region] {
        snapshot.orderedDayRegions
    }

    public var body: some View {
        Group {
            if let first = regions.first {
                Label(
                    regions.map(\.localizedName).joined(separator: " · "),
                    systemSymbol: regionStyles.style(for: first).symbol,
                )
            } else {
                Label(WherePresenceFormat.todayEmpty, systemSymbol: .locationSlash)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetFormat.todayAccessibilityLabel(date: snapshot.day))
        .accessibilityValue(WidgetFormat.todayAccessibilityValue(regions: regions))
    }
}

/// Lock-screen circular accessory: the symbol of today's region, with a
/// "+n" beneath it when the day spans several regions. Glyph-only because
/// region names can't fit a circle.
public struct TodayCircularAccessoryView: View {
    private let snapshot: WidgetSnapshot

    public init(snapshot: WidgetSnapshot) {
        self.snapshot = snapshot
    }

    private var regions: [Region] {
        snapshot.orderedDayRegions
    }

    public var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            TodayCircularAccessoryGlyph(regions: regions)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetFormat.todayAccessibilityLabel(date: snapshot.day))
        .accessibilityValue(WidgetFormat.todayAccessibilityValue(regions: regions))
    }
}

private struct TodayCircularAccessoryGlyph: View {
    let regions: [Region]

    @Environment(\.regionStyles) private var regionStyles

    var body: some View {
        VStack(spacing: 0) {
            Image(systemSymbol: regions.first
                .map { regionStyles.style(for: $0).symbol } ?? .locationSlash)
                .font(.title3)
            if regions.count > 1 {
                Text(verbatim: "+\(regions.count - 1)")
                    .font(.caption2.weight(.semibold))
            }
        }
    }
}

#if DEBUG
    extension TodayInlineAccessoryView: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            SnapshotCase(
                name: "Regions",
                configurations: .componentLightDarkWithAnnotations,
                settle: .immediate,
            ) {
                TodayInlineAccessoryView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [.california, .newYork],
                    totals: [.california: 132, .newYork: 41],
                ))
            }
            SnapshotCase(name: "Empty", configurations: .componentLightDark, settle: .immediate) {
                TodayInlineAccessoryView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [],
                    totals: [:],
                ))
            }
        }
    }

    extension TodayCircularAccessoryView: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            SnapshotCase(
                name: "Regions",
                configurations: .componentLightDarkWithAnnotations,
                settle: .immediate,
            ) {
                TodayCircularAccessoryView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [.california, .newYork],
                    totals: [.california: 132, .newYork: 41],
                ))
            }
            SnapshotCase(name: "Empty", configurations: .componentLightDark, settle: .immediate) {
                TodayCircularAccessoryView(snapshot: WidgetPreviewData.snapshot(
                    dayRegions: [],
                    totals: [:],
                ))
            }
        }
    }

    #Preview("Inline") {
        TodayInlineAccessoryView.snapshotPreviews
    }

    #Preview("Circular") {
        TodayCircularAccessoryView.snapshotPreviews
    }
#endif
