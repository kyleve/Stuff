#if DEBUG
    import SnapshotKit
    import SwiftUI
    import WhereWidgetUI

    extension TodayInlineAccessoryView: WhereFlyoverProviding {
        static let flyoverData = widgetFlyoverData(
            TodayInlineAccessoryView.self,
            title: "Today Inline",
            viewport: CGSize(width: 338, height: 60),
        )
    }

    extension TodayCircularAccessoryView: WhereFlyoverProviding {
        static let flyoverData = widgetFlyoverData(
            TodayCircularAccessoryView.self,
            title: "Today Circular",
            viewport: CGSize(width: 76, height: 76),
        )
    }

    extension TodayWidgetView: WhereFlyoverProviding {
        static let flyoverData = widgetFlyoverData(
            TodayWidgetView.self,
            title: "Today Widget",
            viewport: CGSize(width: 338, height: 158),
        )
    }

    extension WidgetCompatibilityView: WhereFlyoverProviding {
        static let flyoverData = widgetFlyoverData(
            Self.self,
            title: "Widget Compatibility",
            viewport: CGSize(width: 180, height: 180),
        )
    }

    extension YearTotalsRectangularAccessoryView: WhereFlyoverProviding {
        static let flyoverData = widgetFlyoverData(
            YearTotalsRectangularAccessoryView.self,
            title: "Year Totals Rectangular",
            viewport: CGSize(width: 338, height: 76),
        )
    }

    extension YearTotalsWidgetView: WhereFlyoverProviding {
        static let flyoverData = widgetFlyoverData(
            YearTotalsWidgetView.self,
            title: "Year Totals Widget",
            viewport: CGSize(width: 338, height: 158),
        )
    }

    @MainActor
    private func widgetFlyoverData(
        _ screenType: (some View & SnapshotProviding).Type,
        title: String,
        viewport: CGSize,
    ) -> WhereFlyoverData {
        // The published atlas already has links to these module-qualified IDs.
        let id = WhereFlyoverScreenID(
            screenType,
            exportIdentifier: "WhereUI.\(String(describing: screenType))",
        )
        return .snapshots(
            screenType,
            id: id,
            title: title,
            viewport: .fixed(viewport),
            navigationContainer: .none,
        )
    }
#endif
