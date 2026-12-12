import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Creates or edits a stay without changing tracked regions.
struct PlannedStayEditorDestination: View {
    private let makeModel: () -> PlannedStayEditorModel

    init(report: YearReportModel, mode: PlannedStayEditorModel.Mode) {
        self.init { PlannedStayEditorModel(report: report, mode: mode) }
    }

    init(makeModel: @escaping () -> PlannedStayEditorModel) {
        self.makeModel = makeModel
    }

    var body: some View {
        ObservableHostingView(makeModel) {
            PlannedStayEditor(model: $0)
        }
    }
}

struct PlannedStayEditor: View {
    @Bindable var model: PlannedStayEditorModel
    @State private var showsManageRegions = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let preview = model.preview
        NavigationStack {
            Form {
                if let error = model.report.forecasts.loadFailure {
                    PlanningLoadFailureSection(
                        message: error.localizedDescription,
                        retry: { Task { await model.report.forecasts.refresh() } },
                    )
                }

                PlannedStayDestinationSection(model: model, manage: { showsManageRegions = true })

                PlannedStayBoundarySection(
                    title: String(localized: .plannedStayEditorArrival),
                    boundary: $model.arrival,
                    adjustment: preview?.edit?.previous.map {
                        String(localized: .plannedStayEditorPreviousDeparture(
                            $0.region.localizedName,
                        ))
                    },
                )
                PlannedStayBoundarySection(
                    title: String(localized: .plannedStayEditorLastDay),
                    boundary: $model.departure,
                    adjustment: preview?.edit?.next.map {
                        String(localized: .plannedStayEditorNextArrival($0.region.localizedName))
                    },
                )

                PlannedStayValidationSection(validationMessage: model.validationMessage)

                if model.hasDefiniteOverlap || model.hasPossibleOverlap {
                    PlannedStayOverlapSection(model: model)
                }
                if case let .failed(error) = model.saveState {
                    Section {
                        Label(
                            error.localizedDescription,
                            systemSymbol: .exclamationmarkTriangleFill,
                        )
                        .foregroundStyle(.red)
                    }
                }
                if model.isEditing {
                    Section {
                        DeletePlannedStayButton(model: model, dismiss: dismiss.callAsFunction)
                    }
                }
            }
            .environment(\.calendar, model.report.calendar)
            .environment(\.timeZone, model.report.calendar.timeZone)
            .disabled(model.isSaving)
            .navigationTitle(String(localized: model.isEditing
                    ? .plannedStayEditorEditTitle
                    : .plannedStayEditorNewTitle))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(model.isSaving)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .commonCancel), action: dismiss.callAsFunction)
                        .disabled(model.isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if model.isSaving {
                        ProgressView()
                            .accessibilityLabel(String(localized: .commonSave))
                    } else {
                        SavePlannedStayButton(
                            model: model,
                            preview: preview,
                            dismiss: dismiss.callAsFunction,
                        )
                    }
                }
            }
        }
        .sheet(isPresented: $showsManageRegions, onDismiss: {
            Task { await model.regionSelection.load() }
        }) {
            RegionsSettingsView(
                report: model.report,
                usedThisYear: Set(model.report.report?.totals.keys.map(\.self) ?? []),
            )
        }
        .task { await model.load() }
    }
}

private struct DeletePlannedStayButton: View {
    let model: PlannedStayEditorModel
    let dismiss: () -> Void

    var body: some View {
        Button(String(localized: .plannedStayEditorDelete), role: .destructive) {
            Task {
                if await model.delete() {
                    dismiss()
                }
            }
        }
    }
}

private struct SavePlannedStayButton: View {
    let model: PlannedStayEditorModel
    let preview: PlannedStayEditorModel.Proposal?
    let dismiss: () -> Void

    var body: some View {
        Button(String(localized: .commonSave)) {
            Task {
                if await model.save(preview) {
                    dismiss()
                }
            }
        }
        .disabled(!model.canSave)
    }
}

private struct PlannedStayOverlapSection: View {
    let model: PlannedStayEditorModel

    var body: some View {
        Section {
            if model.hasDefiniteOverlap {
                Label(
                    String(localized: .plannedStaysDefiniteOverlap),
                    systemSymbol: .rectangleOnRectangle,
                )
            }
            if model.hasPossibleOverlap {
                Label(
                    String(localized: .plannedStaysPossibleOverlap),
                    systemSymbol: .rectangleDashed,
                )
            }
        } footer: {
            Text(String(localized: .plannedStaysOverlapFooter))
        }
    }
}

private struct PlannedStayValidationSection: View {
    let validationMessage: String?

    var body: some View {
        Section {
            if let message = validationMessage {
                Label(message, systemSymbol: .exclamationmarkCircle)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text(String(localized: .plannedStayEditorDatesFooter))
        }
    }
}

#if DEBUG
    extension PlannedStayEditor: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            whereSnapshot(
                name: "NewStay",
                configurations: .fullContentScreenRepresentative,
            ) {
                PlannedStayEditorDestination(
                    report: PreviewSupport.loadedYearReportModel(),
                    mode: .new(initialRegion: nil),
                )
            }
            whereSnapshot(name: "AnyRegion", configurations: .fullContentPhoneLightDark) {
                PlannedStayEditorDestination(
                    report: PreviewSupport.loadedYearReportModel(),
                    mode: .new(initialRegion: PrimaryRegionDraft.supportedRegions.first {
                        $0 != .newYork && $0 != .california
                    }),
                )
            }
            whereSnapshot(
                name: "FlexibleStay",
                configurations: .fullContentScreenRepresentative,
            ) {
                let report = PreviewSupport.itineraryYearReportModel()
                PlannedStayEditor(model: flexibleEditorModel(report: report))
            }
            whereSnapshot(name: "DefiniteOverlap", configurations: .fullContentPhoneLightDark) {
                PlannedStayEditor(model: definiteOverlapEditorModel())
            }
            whereSnapshot(name: "SharedDay", configurations: [.init(device: .iPhoneFullContent)]) {
                PlannedStayEditor(model: sharedDayEditorModel())
            }
            let staleModel = flexibleEditorModel(report: PreviewSupport.itineraryYearReportModel())
            whereSnapshot(
                name: "DeletedWhileEditing",
                configurations: .fullContentPhoneLightDarkWithAnnotations,
                onReadyToMeasure: {
                    // The preview mirrors an itinerary over an empty store.
                    // Await the real rejection before measuring its error row.
                    let saved = await staleModel.save(staleModel.preview)
                    precondition(!saved, "The stale editor fixture must expose the save failure")
                },
            ) {
                PlannedStayEditor(model: staleModel)
            }
        }

        private static func sharedDayEditorModel() -> PlannedStayEditorModel {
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
            let editor = PlannedStayEditorModel(report: report, mode: .edit(stay))
            editor.departure.earliest = shared.adding(days: 2).startOfDay(in: report.calendar)
            return editor
        }

        private static func definiteOverlapEditorModel() -> PlannedStayEditorModel {
            let report = PreviewSupport.itineraryYearReportModel()
            let model = flexibleEditorModel(report: report)
            guard let other = report.forecasts.planning.stays
                .first(where: { $0.region == .california })
            else {
                preconditionFailure(
                    "The itinerary fixture requires the overlapping California stay",
                )
            }
            model.departure.earliest = other.arrival.earliest.startOfDay(in: report.calendar)
            return model
        }

        private static func flexibleEditorModel(report: YearReportModel) -> PlannedStayEditorModel {
            guard let stay = report.forecasts.planning.stays.first(where: {
                !$0.arrival.isExact || !$0.departure.isExact
            }) else {
                preconditionFailure("The itinerary fixture requires a flexible stay")
            }
            return PlannedStayEditorModel(report: report, mode: .edit(stay))
        }
    }

    #Preview { PlannedStayEditor.snapshotPreviews }

    extension PlannedStayEditor: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            PlannedStayEditor.self,
            title: "Planned Stay Editor",
            navigationContainer: .none,
        ) { world in
            PlannedStayEditorDestination(report: world.report, mode: .new(initialRegion: nil))
        }
    }
#endif
