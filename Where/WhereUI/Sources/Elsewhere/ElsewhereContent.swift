import BroadwayCore
import PeriscopeCore
import RegionKit
import SwiftUI
import WhereCore

/// The caller owns navigation. The panel and its standalone preview resolve the same visits.
struct ElsewhereContent: View {
    enum Presentation {
        case panel
        case standalone

        var maximumHeight: CGFloat? {
            switch self {
                case .panel: nil
                case .standalone: .infinity
            }
        }
    }

    let report: YearReportModel
    let model: ElsewhereModel
    let presentation: Presentation
    @Binding var selection: ElsewhereRegion?

    @State private var retryTrigger = EventTrigger()

    @Environment(\.scenePhase) private var scenePhase

    private struct Request: Hashable {
        let input: ElsewhereInput?
        let isVisible: Bool
        let retryTrigger: EventTrigger
    }

    private var request: Request {
        Request(
            input: report.elsewhereInput,
            isVisible: scenePhase != .background && selection == nil,
            retryTrigger: retryTrigger,
        )
    }

    private var failureMessage: String? {
        if case let .failed(error) = report.loadState {
            return error.message
        }
        return model.failure(for: report.selectedYear)?.localizedDescription
    }

    private var backgroundRegions: [Region] {
        let visited = Set(model.content(for: report.selectedYear)?.report.regions
            .map(\.region) ?? [])
        return Region.allCases.filter { visited.contains($0) }
    }

    var body: some View {
        Group {
            if let content = model.content(for: report.selectedYear) {
                ElsewhereRegionList(
                    presentation: presentation,
                    regions: ElsewhereRegions(
                        content: content,
                        report: report,
                        failureMessage: failureMessage,
                        retry: { retryTrigger.fire() },
                        open: { selection = $0 },
                    ),
                )
            } else if let failureMessage {
                ElsewhereLoadFailure(message: failureMessage) {
                    ElsewhereRetryButton(retry: { retryTrigger.fire() })
                }
            } else {
                ProgressView(String(localized: .secondaryLoading))
                    .padding()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: presentation.maximumHeight)
        .background {
            switch presentation {
                case .panel:
                    EmptyView()
                case .standalone:
                    LocationsBackground(regions: backgroundRegions)
                        .ignoresSafeArea()
            }
        }
        .task(id: request) {
            guard request.isVisible else { return }
            if case .failed = report.loadState {
                await report.refresh()
            }
            guard let input = report.elsewhereInput, !Task.isCancelled else { return }
            await model.refresh(input)
        }
        .debugLogInspectable(WhereLog.session(ElsewhereModelLog.self))
    }
}

#if DEBUG
    #Preview { ElsewhereView.snapshotPreviews }
#endif
