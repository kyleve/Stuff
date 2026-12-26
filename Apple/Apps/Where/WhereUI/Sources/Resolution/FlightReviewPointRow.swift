import RegionKit
import SnapshotKit
import SwiftUI
import WhereCore

/// One recorded GPS point, its flight evidence, and its available reversible decision.
struct FlightReviewPointRow: View {
    let point: FlightReviewPresentation.Point
    var deviceLabel: String?
    let select: (FlightPointCorrection) -> Void

    var body: some View {
        if let correction = point.correction {
            FlightReviewPointButton(
                point: point,
                deviceLabel: deviceLabel,
                correction: correction,
                select: select,
            )
        } else {
            FlightReviewPointContent(point: point, deviceLabel: deviceLabel)
                .accessibilityElement(children: .combine)
        }
    }
}

private struct FlightReviewPointButton: View {
    let point: FlightReviewPresentation.Point
    let deviceLabel: String?
    let correction: FlightPointCorrection
    let select: (FlightPointCorrection) -> Void

    private var inputLabel: LocalizedStringResource {
        let time = point.point.sample.timestamp.formatted(.dateTime.hour().minute().second())
        if let deviceLabel {
            return .flightReviewPointActionAtSource(correction.action.title, time, deviceLabel)
        }
        return .flightReviewPointActionAt(correction.action.title, time)
    }

    var body: some View {
        Button { select(correction) } label: {
            FlightReviewPointContent(point: point, deviceLabel: deviceLabel)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityInputLabels([
            Text(inputLabel),
            Text(correction.action.title),
        ])
    }
}

extension FlightPointCorrection.Action {
    var title: String {
        switch self {
            case .includeInFlight: String(localized: .flightReviewPointInclude)
            case .restoreGPS: String(localized: .flightReviewPointRestore)
        }
    }

    var confirmationMessage: String {
        switch self {
            case .includeInFlight: String(localized: .flightReviewPointConfirmInclude)
            case .restoreGPS: String(localized: .flightReviewPointConfirmRestore)
        }
    }
}

#if DEBUG
    @_spi(Testing) import WhereCore

    extension FlightReviewPointRow: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            // Point content is supplied synchronously and the map has a fixed height.
            // Keep final settling for the hosted Form and map surface.
            let review = PreviewSupport.flightReview(state: .ready)
            let point = review.points[1]
            let include = FlightPointCorrection(
                sampleID: point.sample.id,
                action: .includeInFlight,
                day: review.day.day,
                resultingRegions: [.california, .newYork],
            )
            whereSnapshot(
                name: "Gap",
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations + [
                    SnapshotConfiguration(contrast: .increased, device: .iPhoneFullContent),
                    SnapshotConfiguration(device: .iPadFullContent),
                ],
                measurementReadiness: .immediate,
            ) {
                Form {
                    FlightReviewPointRow(point: .init(
                        point: point,
                        evidence: .inferred(.recordingGap(
                            duration: 4 * 3600,
                            averageSpeedKMH: 740,
                        )),
                        correction: include,
                    ), select: { _ in })
                }
            }
            whereSnapshot(
                name: "Restore",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
            ) {
                Form {
                    FlightReviewPointRow(point: .init(
                        point: SampleCorrectionPoint(sample: point.sample, regions: []),
                        evidence: .uncertain,
                        correction: FlightPointCorrection(
                            sampleID: point.sample.id,
                            action: .restoreGPS,
                            day: review.day.day,
                            resultingRegions: [.california, .newYork, .other],
                        ),
                    ), select: { _ in })
                }
            }
            whereSnapshot(
                name: "Ground",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
            ) {
                Form {
                    FlightReviewPointRow(point: .init(
                        point: review.points[0],
                        evidence: .ground,
                        correction: nil,
                    ), select: { _ in })
                }
            }
            whereSnapshot(
                name: "SameSecond",
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations,
                measurementReadiness: .immediate,
            ) {
                let report = PreviewSupport.pairedFlightReport(ready: true)
                let model = FlightReviewModel(review: report.correctionReviews[0], report: report)
                Form {
                    ForEach(model.recordedPoints.dropFirst(2).prefix(2)) { point in
                        FlightReviewPointRow(
                            point: point,
                            deviceLabel: model.deviceLabel(for: point.point),
                            select: model.selectPointCorrection,
                        )
                    }
                }
            }
        }
    }

    #Preview {
        FlightReviewPointRow.snapshotPreviews
    }
#endif
