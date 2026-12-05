import BroadwayCore
import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI

/// Shared searchable, grouped single-region picker for a stay or Home.
struct PlanningRegionPickerView: View {
    @Bindable var model: PlanningRegionSelectionModel
    let title: String
    let selectedRegion: Region?
    let onSelect: @MainActor (Region) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var retryTrigger = EventTrigger()

    var body: some View {
        List {
            if let error = model.pickerLoadFailure {
                PlanningRegionLoadFailure(
                    message: error.localizedDescription,
                    retry: { retryTrigger.fire() },
                )
            }
            if case let .failed(error) = model.selectionState {
                Section {
                    Label(error.localizedDescription, systemSymbol: .exclamationmarkTriangle)
                        .foregroundStyle(.red)
                }
            }
            if model.isSearching {
                let matches = model.filteredRegions
                ForEach(matches, id: \.self, content: regionRow)
                EuropeanBoundaryCredit.listRow(for: matches)
            } else {
                GroupedRegionSections(
                    grouping: model.grouping,
                    suggestedTitle: model.purpose.suggestedTitle,
                    row: regionRow,
                )
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $model.searchText, prompt: String(localized: .regionPickerSearchPrompt))
        .disabled(model.isSaving)
        .overlay {
            if model.isSearching, model.filteredRegions.isEmpty {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
        .task(id: retryTrigger) { await model.observePicker() }
    }

    private func regionRow(_ region: Region) -> PlanningRegionButton {
        PlanningRegionButton(
            region: region,
            selectedRegion: selectedRegion,
            model: model,
            onSelect: onSelect,
            dismiss: dismiss.callAsFunction,
        )
    }
}

private struct PlanningRegionLoadFailure: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        Section {
            Label(message, systemSymbol: .exclamationmarkTriangle)
                .foregroundStyle(.secondary)
            Button(String(localized: .commonRetry)) {
                retry()
            }
        }
    }
}

#if DEBUG
    import WhereCore

    extension PlanningRegionPickerView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            let homeModel = PlanningRegionSelectionModel(
                report: PreviewSupport.loadedYearReportModel(),
                purpose: .home,
            )
            whereSnapshot(
                name: "Home",
                configurations: .fullContentScreenRepresentative,
                onReadyToMeasure: { await homeModel.load() },
            ) {
                NavigationStack {
                    PlanningRegionPickerView(
                        model: homeModel,
                        title: String(localized: .plannedStaysHomeRegion),
                        selectedRegion: .california,
                        onSelect: { _ in },
                    )
                }
            }
            let destination = DestinationPickerFixture()
            whereSnapshot(
                name: "Destination",
                configurations: [.init(device: .iPhoneFullContent)],
                onReadyToMeasure: { await destination.preparation.value },
            ) {
                NavigationStack {
                    PlanningRegionPickerView(
                        model: destination.model,
                        title: String(localized: .plannedStayEditorDestination),
                        selectedRegion: .ontario,
                        onSelect: { _ in },
                    )
                }
                .task { await destination.preparation.value }
            }
            whereSnapshot(name: "Search", configurations: .fullContentPhoneLightDark) {
                NavigationStack {
                    PlanningRegionPickerView(
                        model: searchModel(),
                        title: String(localized: .plannedStayEditorDestination),
                        selectedRegion: .newYork,
                        onSelect: { _ in },
                    )
                }
            }
        }
    }

    extension PlanningRegionPickerView {
        fileprivate static func searchModel() -> PlanningRegionSelectionModel {
            let model = PlanningRegionSelectionModel(
                report: PreviewSupport.loadedYearReportModel(),
                purpose: .destination,
            )
            model.searchText = "New"
            return model
        }
    }

    @MainActor
    private final class DestinationPickerFixture {
        lazy var model = PlanningRegionSelectionModel(
            report: PreviewSupport.plannedStayYearReportModel(plannedRegion: .ontario),
            purpose: .destination,
        )

        lazy var preparation = Task { @MainActor in
            let report = model.report
            do {
                try await report.services.setPrimaryRegions([
                    PrimaryRegion(region: .california, appearance: nil, order: 0),
                ])
                try await report.services.journal.addManualDay(
                    date: PreviewSupport.referenceNow,
                    regions: [.newYork],
                    audit: nil,
                )
                let today = CalendarDay(from: PreviewSupport.referenceNow, in: report.calendar)
                try await report.forecasts.create(stay: PreviewSupport.plannedStay(
                    region: .ontario,
                    from: today.adding(days: 7),
                    through: today.adding(days: 10),
                ))
            } catch {
                preconditionFailure("Could not prepare the destination picker fixture: \(error)")
            }
            await report.refresh()
            await report.forecasts.refresh()
            await model.loadVisitedRegions()
        }
    }

    #Preview { PlanningRegionPickerView.snapshotPreviews }
#endif
