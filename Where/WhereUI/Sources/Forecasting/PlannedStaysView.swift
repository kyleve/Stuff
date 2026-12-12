import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Independently editable itinerary and the policy for unplanned future days.
struct PlannedStaysView: View {
    @State private var model: PlannedStaysModel
    @Environment(\.dismiss) private var dismiss

    init(report: YearReportModel, initialRegion: Region? = nil) {
        self.init(model: PlannedStaysModel(
            report: report,
            initialRegion: initialRegion,
        ))
    }

    init(model: PlannedStaysModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        @Bindable var model = model
        let overlaps = model.overlaps

        NavigationStack {
            List {
                if let error = model.report.forecasts.loadFailure {
                    PlanningLoadFailureSection(
                        message: error.localizedDescription,
                        retry: { Task { await model.report.forecasts.refresh() } },
                    )
                }

                UpcomingStaysSection(model: model, overlaps: overlaps)

                if model.report.forecasts.hasLoaded {
                    UnplannedDaysSection(model: model)
                }

                if !model.past.isEmpty {
                    PastStaysSection(model: model, overlaps: overlaps)
                }
            }
            .visitedRegionsSheetBackground(model.report)
            .navigationTitle(String(localized: .plannedStaysTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: .commonDone), action: dismiss.callAsFunction)
                }
            }
        }
        .sheet(item: $model.editorRoute) { route in
            PlannedStayEditorDestination(report: model.report, mode: route.mode)
        }
        .task { await model.load() }
        .task(id: model.pendingAddID) { await model.loadRequestedStart() }
    }
}

private struct UpcomingStaysSection: View {
    let model: PlannedStaysModel
    let overlaps: [PlannedStayOverlap]

    var body: some View {
        Section {
            if !model.report.forecasts.hasLoaded,
               model.report.forecasts.loadFailure == nil
            {
                ProgressView()
            } else if model.report.forecasts.hasLoaded, model.upcoming.isEmpty {
                Text(String(localized: .plannedStaysEmpty))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.upcoming) { stay in
                    EditPlannedStayButton(stay: stay, model: model, overlaps: overlaps)
                }
            }
            AddPlannedStayButton(model: model)
        } header: {
            Text(String(localized: .plannedStaysUpcoming))
        } footer: {
            Text(String(localized: .plannedStaysFooter))
        }
    }
}

private struct PastStaysSection: View {
    @Bindable var model: PlannedStaysModel
    let overlaps: [PlannedStayOverlap]

    var body: some View {
        Section {
            DisclosureGroup(
                String(localized: .plannedStaysPast),
                isExpanded: $model.showsPast,
            ) {
                ForEach(model.past) { stay in
                    EditPlannedStayButton(stay: stay, model: model, overlaps: overlaps)
                }
            }
        } footer: {
            Text(String(localized: .plannedStaysPastFooter))
        }
    }
}

private struct UnplannedDaysSection: View {
    let model: PlannedStaysModel

    var body: some View {
        Section {
            PastTravelPatternButton(model: model)
            PlanningHomeRegionLink(report: model.report)
            if case let .failed(error) = model.saveState {
                Label(error.localizedDescription, systemSymbol: .exclamationmarkTriangleFill)
                    .foregroundStyle(.red)
            }
        } header: {
            Text(String(localized: .plannedStaysUnplannedDays))
        } footer: {
            Text(String(localized: model.report.forecasts.planning.homeRegion == nil
                    ? .plannedStaysPastPatternFooter
                    : .plannedStaysHomeRegionFooter))
        }
        .disabled(model.isSaving)
    }
}

private struct AddPlannedStayButton: View {
    let model: PlannedStaysModel

    var body: some View {
        Button(
            String(localized: .plannedStaysAdd),
            systemSymbol: .plus,
            action: model.add,
        )
        .accessibilityValue(model.addStart.title)
        .contextMenu {
            ForEach(PlannedStayStart.allCases, id: \.self) { start in
                PlannedStayStartButton(start: start, model: model)
            }
        }
    }
}

private struct PlannedStayStartButton: View {
    let start: PlannedStayStart
    let model: PlannedStaysModel

    var body: some View {
        Button {
            model.add(starting: start)
        } label: {
            if start == model.addStart {
                Label(start.title, systemSymbol: .checkmark)
            } else {
                Text(start.title)
            }
        }
        .accessibilityAddTraits(start == model.addStart ? [.isSelected] : [])
    }
}

extension PlannedStayStart {
    fileprivate var title: String {
        switch self {
            case .today: String(localized: .plannedStaysAddToday)
            case .endOfLastStay: String(localized: .plannedStaysAddEndOfLastStay)
        }
    }
}

private struct EditPlannedStayButton: View {
    let stay: PlannedStay
    let model: PlannedStaysModel
    let overlaps: [PlannedStayOverlap]

    var body: some View {
        Button {
            model.edit(stay)
        } label: {
            PlannedStaySummaryRow(
                stay: stay,
                calendar: model.report.calendar,
                overlaps: overlaps.forStay(stay.id),
            )
        }
        .buttonStyle(.plain)
        .accessibilityHint(String(localized: .plannedStaysEditHint))
        .contextMenu {
            Button(String(localized: .plannedStaysAddNext), systemSymbol: .plus) {
                model.addNext(after: stay)
            }
        }
    }
}

private struct PastTravelPatternButton: View {
    let model: PlannedStaysModel

    var body: some View {
        Button {
            Task { await model.usePastTravelPattern() }
        } label: {
            HStack {
                Label(
                    String(localized: .plannedStaysPastPattern),
                    systemSymbol: .clockArrowTriangleheadCounterclockwiseRotate90,
                )
                .foregroundStyle(.primary)
                Spacer(minLength: 0)
                if model.report.forecasts.planning.homeRegion == nil {
                    Image(systemSymbol: .checkmark)
                        .foregroundStyle(.tint)
                }
            }
        }
        .accessibilityAddTraits(model.report.forecasts.planning
            .homeRegion == nil ? [.isSelected] : [])
    }
}

private struct PlanningHomeRegionLink: View {
    let report: YearReportModel

    var body: some View {
        NavigationLink {
            HomeRegionPickerDestination(report: report)
        } label: {
            LabeledContent {
                HStack {
                    Text(report.forecasts.planning.homeRegion?.localizedName
                        ?? String(localized: .plannedStayEditorChooseRegion))
                    if report.forecasts.planning.homeRegion != nil {
                        Image(systemSymbol: .checkmark).foregroundStyle(.tint)
                    }
                }
            } label: {
                Label(String(localized: .plannedStaysHomeRegion), systemSymbol: .house)
            }
        }
        .accessibilityAddTraits(report.forecasts.planning
            .homeRegion != nil ? [.isSelected] : [])
    }
}

private struct HomeRegionPickerDestination: View {
    let report: YearReportModel

    var body: some View {
        ObservableHostingView {
            PlanningRegionSelectionModel(report: report, purpose: .home)
        } content: { model in
            PlanningRegionPickerView(
                model: model,
                title: String(localized: .plannedStaysHomeRegion),
                selectedRegion: report.forecasts.planning.homeRegion,
            ) { region in
                try await report.forecasts.setHomeRegion(region)
            }
        }
    }
}

#if DEBUG
    extension PlannedStaysView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            regionSheetSnapshot(name: "Empty", configurations: .fullContentPhoneLightDark) {
                PlannedStaysView(report: PreviewSupport.loadedYearReportModel())
            }
            regionSheetSnapshot(
                name: "Itinerary",
                configurations: .fullContentScreenRepresentative,
            ) {
                PlannedStaysView(report: PreviewSupport.itineraryYearReportModel())
            }
            regionSheetSnapshot(
                name: "TravelDay",
                configurations: [.init(device: .iPhoneFullContent)],
            ) {
                PlannedStaysView(report: sharedDayReport())
            }
            regionSheetSnapshot(
                name: "PastTravelPattern",
                configurations: .fullContentPhoneLightDark,
            ) {
                PlannedStaysView(report: PreviewSupport.itineraryYearReportModel(homeRegion: nil))
            }
            regionSheetSnapshot(
                name: "PastExpanded",
                configurations: .fullContentPhoneLightDarkWithAnnotations,
            ) {
                PlannedStaysView(model: expandedPastModel())
            }
        }
    }

    extension PlannedStaysView {
        static func sharedDayReport() -> YearReportModel {
            let report = PreviewSupport.plannedStayYearReportModel()
            guard let stay = report.forecasts.planning.stays.first else {
                preconditionFailure("The planned stay fixture requires a stay")
            }
            let shared = stay.departure.latest
            let next = PreviewSupport.plannedStay(
                region: .california,
                from: shared,
                through: shared.adding(days: 7),
                id: UUID(),
            )
            report.forecasts.setPlanning(PlanningSnapshot(stays: [stay, next], homeRegion: nil))
            return report
        }

        fileprivate static func expandedPastModel() -> PlannedStaysModel {
            let model = PlannedStaysModel(
                report: PreviewSupport.itineraryYearReportModel(),
                initialRegion: nil,
            )
            model.showsPast = true
            return model
        }
    }

    #Preview { PlannedStaysView.snapshotPreviews }

    extension PlannedStaysView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            PlannedStaysView.self,
            title: "Planned Stays",
            navigationContainer: .none,
            routes: [.modal(to: PlannedStayEditor.flyoverID)],
        ) { world in
            PlannedStaysView(report: world.report)
        }
    }
#endif
