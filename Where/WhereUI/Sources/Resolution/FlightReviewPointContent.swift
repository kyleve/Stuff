import RegionKit
import SnapshotKit
import SwiftUI
import WhereCore

/// The information shared by actionable and informational GPS point rows.
struct FlightReviewPointContent: View {
    let point: FlightReviewPresentation.Point
    let deviceLabel: String?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading) {
            Text(point.point.sample.timestamp, format: .dateTime.hour().minute().second())
                .font(stylesheet.flightReviewPoint.titleFont)
            if let deviceLabel {
                Text(deviceLabel)
                    .font(stylesheet.flightReviewPoint.detailFont)
            }
            Text(point.point.regions.isEmpty
                ? String(localized: .flightReviewPointExcluded)
                : point.point.regions.map(\.localizedName).sorted().joined(separator: ", "))
            ReviewedPointMap(data: point.map)
            Text(WhereFormat.recordedFlightCoordinate(point.point.sample.coordinate))
                .font(stylesheet.flightReviewPoint.detailFont)
                .foregroundStyle(.secondary)
            Text(point.evidence.explanation)
                .font(stylesheet.flightReviewPoint.detailFont)
                .foregroundStyle(.secondary)
            if let speed = WhereFormat.recordedFlightSpeed(point.point.sample.motion?.speed) {
                Text(speed)
                    .font(stylesheet.flightReviewPoint.detailFont)
                    .foregroundStyle(.secondary)
            }
            if let correction = point.correction {
                PointCorrectionTitle(title: correction.action.title)
            }
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private struct ReviewedPointMap: View {
    @Environment(\.stylesheet) private var stylesheet
    let data: RecordedMapData

    var body: some View {
        RecordedPointsMap(data: data, variant: .pointPreview)
            .clipShape(RoundedRectangle(cornerRadius: stylesheet.flightReviewPoint
                    .mapCornerRadius))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct PointCorrectionTitle: View {
    @Environment(\.stylesheet) private var stylesheet
    let title: String

    var body: some View {
        Text(title)
            .foregroundStyle(.tint)
            .frame(
                maxWidth: .infinity,
                minHeight: stylesheet.flightReviewPoint.minimumActionHeight,
                alignment: .leading,
            )
    }
}

#if DEBUG
    #Preview {
        FlightReviewPointRow.snapshotPreviews
    }
#endif
