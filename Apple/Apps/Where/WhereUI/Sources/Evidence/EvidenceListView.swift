import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Lists every piece of evidence captured in the selected year, newest first,
/// with a "+" to compose a new one in-app. Tapping a row pushes its detail
/// (metadata + attachment preview). A drill-in from the Settings "Data" section
/// (the Attachments row), so it renders inside that `NavigationStack` and owns
/// only its title and toolbar.
///
/// The list reloads whenever the year's evidence day-keys change (any committed
/// write, including a share-extension add synced back) and again each time the
/// compose sheet closes — so a second attachment on an already-marked day still
/// appears immediately.
struct EvidenceListView: View {
    let report: YearReportModel

    @State private var model: EvidenceListModel
    @State private var showingAdd = false

    init(report: YearReportModel) {
        self.report = report
        _model = State(initialValue: EvidenceListModel(services: report.services))
    }

    #if DEBUG
        /// Preview seam: inject a model already in a chosen state.
        init(report: YearReportModel, model: EvidenceListModel) {
            self.report = report
            _model = State(initialValue: model)
        }
    #endif

    /// Inputs that should trigger a reload of the list.
    private struct LoadID: Equatable {
        let year: Int
        let evidenceDayKeys: Set<CalendarDay>
    }

    var body: some View {
        EvidenceListContent(
            state: model.loadState,
            calendar: report.services.evidence.calendar,
            add: { showingAdd = true },
        )
        .navigationTitle(WhereFormat.evidenceListTitle(year: report.selectedYear))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                AddEvidenceButton(add: { showingAdd = true })
            }
        }
        .navigationDestination(for: Evidence.self) { evidence in
            EvidenceDetailView(evidence: evidence, report: report)
        }
        .task(id: loadID) { await model.load(for: report.selectedYear) }
        .sheet(isPresented: $showingAdd, onDismiss: reloadAfterCompose) {
            AddEvidenceView(report: report)
        }
    }

    private var loadID: LoadID {
        LoadID(year: report.selectedYear, evidenceDayKeys: report.evidenceDayKeys)
    }

    /// A new attachment on a day that already had evidence leaves the day-keys
    /// (and thus `loadID`) unchanged, so reload explicitly when compose closes.
    private func reloadAfterCompose() {
        Task { await model.load(for: report.selectedYear) }
    }
}

private struct EvidenceListContent: View {
    let state: EvidenceListModel.LoadState
    let calendar: Calendar
    let add: () -> Void

    var body: some View {
        switch state {
            case .idle, .loading:
                AppIconLoadingView(caption: String(localized: .primaryLoading))
            case let .loaded(items):
                EvidenceItemsList(items: items, calendar: calendar)
            case .empty:
                EmptyEvidenceList(add: add)
            case let .failed(message):
                EvidenceLoadFailure(message: message)
        }
    }
}

private struct AddEvidenceButton: View {
    let add: () -> Void

    var body: some View {
        Button {
            add()
        } label: {
            Label(String(localized: .evidenceAdd), systemSymbol: .plus)
        }
        .accessibilityIdentifier("where_add_evidence_button")
    }
}

private struct EvidenceItemsList: View {
    let items: [Evidence]
    let calendar: Calendar

    var body: some View {
        List {
            // Newest first reads best for a growing archive; the store returns
            // ascending by `capturedAt`.
            ForEach(items.reversed()) { evidence in
                NavigationLink(value: evidence) {
                    EvidenceRow(evidence: evidence, calendar: calendar)
                }
            }
        }
        .listStyle(.plain)
    }
}

private struct EmptyEvidenceList: View {
    let add: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(String(localized: .evidenceEmptyTitle), systemSymbol: .paperclip)
        } description: {
            Text(String(localized: .evidenceEmptyDescription))
        } actions: {
            Button(String(localized: .evidenceAdd)) { add() }
        }
    }
}

extension EvidenceListView: SettingsSection {
    static var destination: SettingsDestination {
        .attachments
    }

    enum Item: SettingsItem {
        case attachments

        var title: String {
            switch self {
                case .attachments: String(localized: .settingsAttachmentsRow)
            }
        }

        var keywords: [String] {
            switch self {
                case .attachments: splitKeywords(String(localized: .settingsKeywordsAttachments))
            }
        }
    }
}

#if DEBUG
    extension EvidenceListView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            let report = PreviewSupport.loadedYearReportModel()
            let model = EvidenceListModel(services: report.services)
            let samples = PreviewSupport.sampleEvidence()
            whereSnapshot(
                name: "Loaded",
                configurations: [
                    SnapshotConfiguration(device: .iPhoneFullContent, snapshotType: .accessibility),
                ],
                onReadyToMeasure: {
                    for evidence in samples {
                        try! await report.services.journal.addEvidence(evidence)
                    }
                    await model.load(for: report.selectedYear)
                },
            ) {
                NavigationStack { EvidenceListView(report: report, model: model) }
            }
        }
    }

    #Preview("Loaded") {
        NavigationStack {
            EvidenceListView(
                report: PreviewSupport.loadedYearReportModel(),
                model: PreviewSupport
                    .evidenceListModel(state: .loaded(PreviewSupport.sampleEvidence())),
            )
        }
    }

    #Preview("Empty") {
        NavigationStack {
            EvidenceListView(
                report: PreviewSupport.loadedYearReportModel(),
                model: PreviewSupport.evidenceListModel(state: .empty),
            )
        }
    }

    #Preview("Failed") {
        NavigationStack {
            EvidenceListView(
                report: PreviewSupport.loadedYearReportModel(),
                model: PreviewSupport.evidenceListModel(state: .failed("iCloud is unavailable.")),
            )
        }
    }
#endif

#if DEBUG
    extension EvidenceListView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData(
            EvidenceListView.self,
            routes: [
                .push(to: EvidenceDetailView.flyoverID),
                .modal(to: AddEvidenceView.flyoverID),
            ],
        ) { id, world in
            .init(
                id: id,
                title: "Evidence",
                variants: [
                    WhereFlyoverData.hostedVariant(
                        id: "loaded",
                        title: "Loaded",
                        world: world,
                    ) {
                        EvidenceListView(
                            report: world.report,
                            model: PreviewSupport.evidenceListModel(
                                state: .loaded(PreviewSupport.sampleEvidence()),
                            ),
                        )
                    },
                    WhereFlyoverData.hostedVariant(
                        id: "empty",
                        title: "Empty",
                        world: world,
                    ) {
                        EvidenceListView(
                            report: world.report,
                            model: PreviewSupport.evidenceListModel(state: .empty),
                        )
                    },
                    WhereFlyoverData.hostedVariant(
                        id: "failed",
                        title: "Failed",
                        world: world,
                    ) {
                        EvidenceListView(
                            report: world.report,
                            model: PreviewSupport.evidenceListModel(
                                state: .failed("The attachment index is unavailable."),
                            ),
                        )
                    },
                ],
            )
        }
    }
#endif
