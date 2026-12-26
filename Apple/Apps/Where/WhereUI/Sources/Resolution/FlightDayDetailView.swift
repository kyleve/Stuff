import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Shared flight/drift review. Pending evidence leaves manual editing available;
/// Apply submits only the exact reviewed samples to Core's guarded transaction.
struct FlightDayDetailView: View {
    let report: YearReportModel
    @State private var model: FlightReviewModel

    init(review: GPSCorrectionReview, report: YearReportModel) {
        self.report = report
        _model = State(initialValue: FlightReviewModel(review: review, report: report))
    }

    init(review: GPSCorrectionReview, journeys: [FlightJourney], report: YearReportModel) {
        self.report = report
        _model = State(initialValue: FlightReviewModel(
            review: review,
            journeys: journeys,
            report: report,
        ))
    }

    var body: some View {
        Form {
            if let review = model.review {
                ReviewedFlightsSection(review: review, model: model)

                if !model.mapData.pins.isEmpty || !model.mapData.routes.isEmpty {
                    Section {
                        RecordedPointsMap(data: model.mapData)
                            .listRowInsets(EdgeInsets())
                    }
                }

                if !model.journeys.isEmpty {
                    FlightEvidenceSection(flight: model.showsIndividualEvidence ? nil : review
                        .flight)
                }

                if let proposal = review.proposal {
                    FlightChangesSection(proposal: proposal, model: model)
                }

                if !review.flights.isEmpty, !model.recordedPoints.isEmpty {
                    RecordedFlightPointsSection(model: model)
                }
            } else {
                Section {
                    Label(String(localized: .flightReviewUnavailable), systemSymbol: .infoCircle)
                }
            }

            FlightSaveStatus(model: model)

            if let proposal = model.review?.proposal {
                Section {
                    ApplyFlightReviewButton(model: model, proposal: proposal)
                }
            }

            FlightManualEditSection(model: model, report: report)
        }
        .navigationTitle(model.initialDay.displayDate
            .formatted(.dateTime.month(.abbreviated).day().year()))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            String(localized: .flightReviewPointConfirmTitle),
            isPresented: $model.isConfirmingPointCorrection,
            titleVisibility: .visible,
            presenting: model.pointConfirmation,
        ) { correction in
            Button(correction.action.title) {
                Task { await model.applyPointCorrection(correction) }
            }
        } message: { correction in
            Text(correction.action.confirmationMessage)
        }
        .onChange(of: report.dataIssueScanInputs, initial: true) {
            model.receive(report.dataIssueScan)
        }
        .refreshable { await report.rescanForIssues() }
    }
}

private struct ReviewedFlightsSection: View {
    let review: GPSCorrectionReview
    let model: FlightReviewModel
    @Environment(\.stylesheet.flightStatus.motion) private var motion

    var body: some View {
        if model.journeys.isEmpty {
            Section {
                FlightStatusBanner(review: review)
                    .listRowInsets(EdgeInsets())
            }
        } else {
            ForEach(model.journeys) { journey in
                ReviewedJourneySection(review: review, journey: journey, model: model)
                    .transition(FlightBannerTransition(motion: motion))
            }
            .animation(motion.layoutAnimation(showing: false), value: model.journeys.map(\.id))
        }
    }
}

private struct ReviewedJourneySection: View {
    let review: GPSCorrectionReview
    let journey: FlightJourney
    let model: FlightReviewModel
    @Environment(\.stylesheet.spacing) private var spacing

    var body: some View {
        Section {
            FlightStatusBanner(review: review, journey: journey)
                .accessibilityIdentifier("where_flight_journey")
                .padding(.vertical, spacing.xSmall)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets())
            if model.showsIndividualEvidence {
                ForEach(journey.members) { flight in
                    FlightRecordingRow(
                        flight: flight,
                        deviceLabel: model.deviceLabel(for: flight.id.recordingSource),
                    )
                }
            }
        }
    }
}

private struct FlightRecordingRow: View {
    let flight: FlightAssessment
    let deviceLabel: String

    private var status: LocalizedStringResource {
        switch flight.progress {
            case .flightLikely: .flightStatusLikelyTitle
            case .awaitingArrival: .flightReviewRecordingWaiting
            case let .completed(arrival):
                arrival
                    .isTimingUncertain ? .flightStatusUncertainTitle :
                    .flightReviewRecordingConfirmed
        }
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text(deviceLabel)
                .font(.subheadline.weight(.medium))
            Text(status)
            FlightPeakSpeed(flight: flight)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct FlightPeakSpeed: View {
    let flight: FlightAssessment

    var body: some View {
        LabeledContent(String(localized: .flightReviewPeakSpeed)) {
            Text(
                Measurement(value: flight.peakSpeedKMH, unit: UnitSpeed.kilometersPerHour),
                format: .measurement(width: .abbreviated, usage: .asProvided),
            )
        }
    }
}

private struct FlightEvidenceSection: View {
    let flight: FlightAssessment?

    var body: some View {
        Section(String(localized: .flightReviewEvidenceTitle)) {
            if let flight {
                FlightPeakSpeed(flight: flight)
            }
            Text(String(localized: .flightReviewEvidenceDescription))
                .foregroundStyle(.secondary)
        }
    }
}

private struct FlightChangesSection: View {
    let proposal: SampleCorrectionProposal
    let model: FlightReviewModel

    var body: some View {
        Section(String(localized: .flightReviewChangesTitle)) {
            LabeledContent(String(localized: .flightReviewResultingRegions)) {
                Text(proposal.resultingRegions.isEmpty
                    ? String(localized: .flightReviewNoPresence)
                    : proposal.resultingRegions.map(\.localizedName).sorted()
                    .joined(separator: ", "))
            }
            DisclosureGroup(String(localized: .flightReviewChangeCount(proposal.edits
                    .count)))
            {
                ForEach(model.editedPoints, id: \.sample.id) { point in
                    EditedFlightPoint(point: point, model: model)
                }
            }
            Text(String(localized: .flightReviewChangesDescription))
                .foregroundStyle(.secondary)
        }
    }
}

private struct RecordedFlightPointsSection: View {
    let model: FlightReviewModel

    var body: some View {
        Section {
            let count = model.recordedPoints.count
            DisclosureGroup(String(localized: .flightReviewPointsCount(count))) {
                ForEach(model.recordedPoints) { point in
                    FlightReviewPointRow(
                        point: point,
                        deviceLabel: model.deviceLabel(for: point.point),
                        select: model.selectPointCorrection,
                    )
                    .disabled(!model.canEditPoints)
                }
            }
        } header: {
            Text(String(localized: .flightReviewPointsTitle))
        } footer: {
            Text(String(localized: .flightReviewPointsDescription))
        }
    }
}

private struct ApplyFlightReviewButton: View {
    @Environment(\.dismiss) private var dismiss
    let model: FlightReviewModel
    let proposal: SampleCorrectionProposal

    var body: some View {
        Button {
            Task {
                guard model.review?.proposal == proposal else { return }
                await model.apply()
                if model.saveState == .applied {
                    dismiss()
                }
            }
        } label: {
            FlightApplyLabel(model: model)
        }
        .disabled(!model.canApply)
        .accessibilityIdentifier("where_flight_apply")
    }
}

private struct FlightApplyLabel: View {
    let model: FlightReviewModel

    var body: some View {
        VStack(alignment: .leading) {
            Text(String(localized: .flightReviewApply))
            ForEach(model.editedSources, id: \.self) { source in
                Text(model.deviceLabel(for: source))
                    .font(.subheadline)
            }
        }
    }
}

private struct FlightManualEditSection: View {
    let model: FlightReviewModel
    let report: YearReportModel

    var body: some View {
        Section {
            NavigationLink {
                DayRelabelView(day: model.review?.day ?? model.initialDay, report: report)
            } label: {
                Text(String(localized: .flightReviewManualEdit))
            }
            .disabled(model.saveState == .applying)
        } footer: {
            Text(String(localized: .resolutionFlightManualFixFooter))
        }
    }
}

#if DEBUG
    extension FlightDayDetailView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            for state in FlightReviewPreviewState.allCases {
                whereSnapshot(
                    name: state == .ready ? "Default" : state.rawValue,
                    configurations: configurations(for: state),
                    // The review is seeded; the fixture report has no later scan to publish.
                    measurementReadiness: .immediate,
                    prepareForCapture: PreviewSupport.prepareFlightArtwork,
                ) {
                    NavigationStack {
                        FlightDayDetailView(
                            review: PreviewSupport.flightReview(state: state),
                            report: PreviewSupport.loadedYearReportModel(),
                        )
                    }
                }
            }
            let mixed = PreviewSupport.mixedFlightReview()
            for review in [mixed, mixed.dismissingProposal()].compactMap(\.self) {
                whereSnapshot(
                    name: review.proposal == nil ? "MixedFlightsDismissed" : "MixedFlights",
                    // The multi-flight evidence/actions layout is a second representative.
                    configurations: review
                        .proposal == nil ? .fullContentPhoneLightDark :
                        .fullContentScreenRepresentative,
                    measurementReadiness: .immediate,
                    prepareForCapture: PreviewSupport.prepareFlightArtwork,
                ) {
                    NavigationStack {
                        FlightDayDetailView(
                            review: review,
                            report: PreviewSupport.loadedYearReportModel(),
                        )
                    }
                }
            }
            // Hold the observations constant across the grouped and separate
            // summaries. The proposal also needs room for its source at AX5.
            pairedSnapshot(name: "SharedArrival", matched: true, ready: true)
            pairedSnapshot(name: "SharedArrivalNoEdits", matched: true, ready: false)
            pairedSnapshot(name: "SeparateRecordings", matched: false, ready: false)
        }

        private static func pairedSnapshot(
            name: String,
            matched: Bool,
            ready: Bool,
        ) -> SnapshotCase {
            whereSnapshot(
                name: name,
                configurations: ready ? .fullContentPhoneLightDarkWithAX5AndAnnotations :
                    .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                prepareForCapture: PreviewSupport.prepareFlightArtwork,
            ) {
                let report = PreviewSupport.pairedFlightReport(matched: matched, ready: ready)
                NavigationStack {
                    FlightDayDetailView(review: report.correctionReviews[0], report: report)
                }
            }
        }

        private static func configurations(for state: FlightReviewPreviewState)
            -> [SnapshotConfiguration]
        {
            switch state {
                case .ready: .fullContentScreenRepresentative
                case .uncertainArrival:
                    .fullContentPhoneLightDarkWithAX5AndAnnotations
                case .flightLikely, .waiting, .stale, .noPresence,
                     .completed: .fullContentPhoneLightDark
            }
        }
    }

    #Preview {
        FlightDayDetailView.snapshotPreviews
    }
#endif

#if DEBUG
    extension FlightDayDetailView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.snapshots(
            FlightDayDetailView.self,
            title: "Flight Day",
            routes: [.push(to: DayRelabelView.flyoverID)],
        )
    }
#endif
