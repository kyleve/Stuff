import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct StoragePanel: View {
    let report: ClientStorageReport
    let destination: URL
    let apply: (DownloadChange) -> Void
    let send: () -> Void

    var body: some View {
        Section {
            LabeledContent(
                "Reader files",
                value: report.storeBytes.map(storageSize) ?? "Unavailable",
            )
            LabeledContent("Kept data", value: storageSize(report.retained.bytes))
        } header: {
            Text("On this device")
        } footer: {
            Text(
                "Kept data includes drafts, progress and library information. Reader files also include downloads and database space that can be reused after clearing.",
            )
        }
        Section {
            StorageGauge(report: report)
            StorageCategories(report: report, format: .summary)
            DownloadMenu(limit: report.cacheLimitBytes, apply: apply)
            ClearDownloads(disabled: report.cacheBytes == 0, apply: apply)
        } header: {
            Text("Downloads")
        } footer: {
            Text(
                "When downloads exceed the limit, Mr Review removes the least recently used copies first. Lowering the limit takes effect immediately.",
            )
        }
        StorageReportButton(report: report, destination: destination, send: send)
    }
}

func storageSize(_ bytes: Int) -> String {
    bytes.formatted(.byteCount(style: .binary))
}

private struct StorageGauge: View {
    let report: ClientStorageReport
    var body: some View {
        let used = storageSize(report.cacheBytes)
        let limit = storageSize(report.cacheLimitBytes)
        VStack(alignment: .leading) {
            Text("\(used) of \(limit)").font(.headline).monospacedDigit()
            ProgressView(value: Double(report.cacheBytes), total: Double(report.cacheLimitBytes))
                .accessibilityHidden(true)
        }
    }
}

private struct DownloadMenu: View {
    let limit: Int
    let apply: (DownloadChange) -> Void

    var body: some View {
        LabeledContent("Download limit") {
            Menu(storageSize(limit)) {
                ForEach(DownloadLimit.allCases, id: \.self) { option in
                    Button {
                        apply(.limit(option))
                    } label: {
                        if option.bytes == limit {
                            Label(storageSize(option.bytes), systemSymbol: .checkmark)
                        } else {
                            Text(storageSize(option.bytes))
                        }
                    }
                }
            }
        }
    }
}

private struct ClearDownloads: View {
    let disabled: Bool
    let apply: (DownloadChange) -> Void
    @State private var confirming = false

    var body: some View {
        Button("Clear Downloads…", role: .destructive) { confirming = true }
            .disabled(disabled)
            .confirmationDialog(
                "Clear downloads on this device?",
                isPresented: $confirming,
                titleVisibility: .visible,
            ) {
                Button("Clear Downloads", role: .destructive) { apply(.clear) }
            } message: {
                Text(
                    "Unsent drafts, pending sends, saved text, progress and pairing stay on this device. Reconnect to your Mac to download reviews and synced drafts again.",
                )
            }
    }
}

#if DEBUG
    import SnapshotKit

    enum StorageSnapshots: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            SnapshotCase(
                name: "Downloads",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    colorSchemes: [.dark],
                    dynamicTypes: [.accessibility3],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                NavigationStack {
                    Form {
                        StoragePanel(
                            report: example,
                            destination: URL(string: "https://mini.example.ts.net")!,
                            apply: { _ in },
                            send: {},
                        )
                    }.navigationTitle("Storage").navigationBarTitleDisplayMode(.inline)
                }.font(.body).reviewRoot()
            }
        }

        private static var example: ClientStorageReport {
            ClientStorageReport(
                appBuild: 37,
                storeBytes: 108_126_208,
                cacheLimitBytes: DownloadLimit.standard.bytes,
                discussions: .init(bytes: 980_214, count: 8),
                history: .init(bytes: 28410, count: 4),
                plans: .init(bytes: 16_300_001, count: 21),
                pulls: .init(bytes: 53_380_240, count: 160),
                figures: .init(bytes: 12_288_431, count: 39),
                retained: .init(bytes: 2_310_094, count: 20),
            )
        }
    }

    #Preview("Storage") { StorageSnapshots.snapshotPreviews }
#endif
