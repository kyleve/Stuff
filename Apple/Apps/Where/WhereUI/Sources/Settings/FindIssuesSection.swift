import SFSafeSymbols
import SwiftUI
import WhereCore

struct FindIssuesSection: View {
    struct Scope: Equatable {
        let year: Int
        let threshold: DriftThreshold
    }

    let report: YearReportModel
    let scope: Scope
    @State private var scan: Scan?

    private struct Scan {
        let id = UUID()
        let scope: Scope
        var phase: Phase = .scanning
    }

    private enum Phase: Equatable {
        case scanning
        case result(Int)
        case failed(String)
    }

    private var phase: Phase? {
        guard let scan, scan.scope == scope else { return nil }
        return scan.phase
    }

    var body: some View {
        Section {
            FindIssuesButton(isScanning: phase == .scanning, scan: findIssues)
            switch phase {
                case let .result(count): FindIssuesResult(count: count)
                case let .failed(message): Text(message).foregroundStyle(.secondary)
                case nil, .scanning: EmptyView()
            }
        } header: {
            Text(String(localized: .settingsFindIssuesHeader))
        } footer: {
            Text(String(localized: .settingsFindIssuesFooter))
        }
        .animation(.default, value: phase == .scanning)
        .onChange(of: scope) { scan = nil }
    }

    /// A requested scan refreshes the shared badge even if the user leaves Settings.
    private func findIssues() {
        guard phase != .scanning else { return }
        let request = Scan(scope: scope)
        scan = request
        Task {
            await report.rescanForIssues()
            guard scan?.id == request.id else { return }
            if let message = report.dataIssueScanError {
                scan?.phase = .failed(message)
            } else {
                scan?.phase = .result(report.dataIssueCount)
            }
        }
    }
}

private struct FindIssuesButton: View {
    let isScanning: Bool
    let scan: () -> Void

    var body: some View {
        Button(action: scan) {
            if isScanning {
                SavingStatusRow(text: String(localized: .settingsFindIssuesScanning))
            } else {
                Label(String(localized: .settingsFindIssues), systemSymbol: .magnifyingglass)
            }
        }
        .disabled(isScanning)
        .settingsRow(DataResolutionSettingsView.Item.findIssues)
    }
}

private struct FindIssuesResult: View {
    let count: Int

    var body: some View {
        Label {
            Text(WhereFormat.settingsFindIssuesResult(count: count))
        } icon: {
            Image(systemSymbol: count == 0 ? .checkmarkCircle : .checklist)
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

#if DEBUG
    #Preview { DataResolutionSettingsView.snapshotPreviews }
#endif
