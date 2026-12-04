import AppIntents
import SwiftUI
import WhereCore
import WherePresentation
import WhereUI

/// The interactive snippet behind `DaysInRegionIntent`: a day-count card with a
/// "Log today here" button. Tapping the button runs `LogDayIntent`, after which
/// the system re-runs this intent's `perform()` (a snippet reload), so the count
/// updates in place. `perform()` therefore only *reads* — the mutation lives in
/// the button's `LogDayIntent`.
public struct DaysInRegionSnippetIntent: SnippetIntent {
    public static let title: LocalizedStringResource = "Days in a Region"

    @Parameter(title: "Region")
    public var region: RegionEntity

    @Parameter(title: "Year")
    public var year: Int?

    /// The app-registered services handoff (see `IntentServices`); resolved by
    /// the App Intents dependency container, never a singleton of ours.
    @Dependency private var intentServices: IntentServices

    public init() {}

    public init(region: RegionEntity, year: Int?) {
        self.region = region
        self.year = year
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ShowsSnippetView {
        let context = try await intentServices.currentContext()
        let services = context.services
        let selected = try region.resolvedRegion()
        let resolvedYear = year ?? Calendar.whereIntents.component(.year, from: Date())
        // The span covers both reads the card needs — the count and the region
        // looks — since a reload the user is watching waits on both.
        let snippet = try await measureIntent(.daysInRegionSnippet) {
            let count = try await WhereIntentReader(services: services)
                .dayCount(in: selected, year: resolvedYear)
            let snapshot = DaysInRegionSnapshot(
                region: selected,
                year: resolvedYear,
                dayCount: count,
            )
            // Seed the region look from the user's picks so the snippet renders
            // the chosen color/emoji/icon (the intent process has no app view
            // root).
            let regionStyles = try await RegionStyleResolver(
                primaryRegions: services.primaryRegions(),
            )
            // "Log today here" logs into the *current* year, so it can only
            // change this card's count when the card is showing the current
            // year. Omit it otherwise, rather than offer a button that appears
            // to do nothing.
            return DaysInRegionInteractiveSnippet(
                snapshot: snapshot,
                region: region,
                canLogToday: isCurrentYear(resolvedYear),
                regionStyles: regionStyles,
                theme: context.theme,
            )
        }
        return .result(view: snippet)
    }
}

/// The card the snippet renders: the WhereUI day-count card plus — for the
/// current year — a `Button(intent:)` that logs today for the region. The
/// interactive wrapper lives here (not WhereUI) because it references
/// `LogDayIntent`; the card body stays a plain WhereUI view.
struct DaysInRegionInteractiveSnippet: View {
    let snapshot: DaysInRegionSnapshot
    let region: RegionEntity
    let canLogToday: Bool
    let regionStyles: RegionStyleResolver
    let theme: WhereTheme

    var body: some View {
        Group {
            if canLogToday {
                // The shared card supplies the spacing and padding around the intent action.
                DaysInRegionSnippetCard(snapshot: snapshot) {
                    LogTodayButton(
                        region: region,
                        tint: regionStyles.style(for: snapshot.region).tint,
                    )
                }
            } else {
                DaysInRegionSnippetView(snapshot: snapshot)
            }
        }
        .whereBroadwayRoot(theme: theme, regionStyles: regionStyles)
    }
}

private struct LogTodayButton: View {
    let region: RegionEntity
    let tint: Color

    var body: some View {
        Button(intent: LogDayIntent(regions: [region])) {
            Label {
                Text(IntentStrings.logTodayHere)
            } icon: {
                Image(systemSymbol: .plusCircleFill)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(tint)
    }
}

#if DEBUG
    #Preview("Log today") {
        DaysInRegionInteractiveSnippet(
            snapshot: .init(region: .california, year: 2026, dayCount: 12),
            region: RegionEntity(.california),
            canLogToday: true,
            regionStyles: .default,
            theme: .standard,
        )
    }
#endif
