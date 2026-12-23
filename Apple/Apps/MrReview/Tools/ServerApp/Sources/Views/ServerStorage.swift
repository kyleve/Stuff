import MrReviewAPI
import SwiftUI

struct ServerStorage: View {
    let model: ServerModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            if let devices = model.devices {
                StorageContent(model: model, devices: devices)
            } else {
                Text("Connect to the server to check storage.")
            }
        }
        .task(id: model.storageRevision) { await model.inspectStorage() }
    }
}

private struct StorageContent: View {
    let model: ServerModel
    let devices: [ServerDevice]

    var body: some View {
        switch model.storage {
            case .loading:
                ProgressView("Measuring storage…")
            case .cleaning:
                ProgressView("Removing unused comparisons…")
            case .failed:
                Label(
                    "Couldn’t measure storage. Refresh to try again.",
                    systemSymbol: .exclamationmarkTriangle,
                )
                .foregroundStyle(Color.serverWarning)
            case let .available(inventory):
                StorageDetails(
                    inventory: inventory,
                    devices: devices,
                    disabled: model.actionsUnavailable,
                ) {
                    model.confirmation = .cleanup($0)
                }
        }
    }
}

struct StorageDetails: View {
    let inventory: ServerStorageInventory
    let devices: [ServerDevice]
    let disabled: Bool
    let requestCleanup: (ServerStorageInventory.Cleanup) -> Void

    var body: some View {
        ServiceUsage(inventory: inventory)
        StorageCleanup(inventory: inventory, disabled: disabled, requestCleanup: requestCleanup)
        RelatedStorage(inventory: inventory)
        DeviceStorage(devices: devices, reports: inventory.reports)
    }
}

private struct StorageCleanup: View {
    let inventory: ServerStorageInventory
    let disabled: Bool
    let requestCleanup: (ServerStorageInventory.Cleanup) -> Void

    var body: some View {
        ServerGroup(title: "Cleanup") {
            if let preview = inventory.cleanup {
                ServerRow(symbol: .trash, title: preview.summary, detail: explanation) {
                    Button("Clean Up…", role: .destructive) {
                        requestCleanup(preview)
                    }
                    .disabled(disabled)
                }
            } else {
                Text(inventory.eligibleCount == 0
                    ? "No eligible comparisons found in the repositories checked."
                    : "Cleanup is unavailable. Refresh to check again.")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if inventory.unavailableCount > 0 {
                SkippedRepositories(count: inventory.unavailableCount)
            }
        }
    }

    private var explanation: String {
        "Only comparisons older than 30 days that were never shared qualify. The estimate excludes Git objects."
    }
}

private struct SkippedRepositories: View {
    let count: Int

    var body: some View {
        Label(message, systemSymbol: .exclamationmarkTriangle)
            .font(.callout)
            .foregroundStyle(Color.serverWarning)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var message: String {
        let skipped = count == 1 ? "1 repository skipped" : "\(count.formatted()) repositories skipped"
        return "\(skipped) because the catalog or comparison data is incomplete."
    }
}

extension ServerStorageInventory.Cleanup {
    var summary: String {
        let title = count == 1 ? "1 unused comparison" : "\(count.formatted()) unused comparisons"
        return "\(title) · \(storageSize(bytes))"
    }
}

private struct RelatedStorage: View {
    let inventory: ServerStorageInventory

    var body: some View {
        ServerGroup(title: "Other files on this Mac") {
            StorageLine(title: "Library checkout", bytes: inventory.checkoutBytes)
            StorageLine(title: "Manual upgrades", bytes: inventory.upgradesBytes)
            StorageLine(title: "Recovery copies", bytes: inventory.recoveryBytes)
            StorageLine(title: "Update files", bytes: inventory.updatesBytes)
            StorageLine(title: backupLabel, bytes: inventory.backupBytes)
                .foregroundStyle(.secondary)
                .padding(.leading, 16)
        }
        Text(
            "The installer keeps three verified backups. Older, unmarked copies stay in place. APFS may share disk blocks, so removing a file can free less space than shown.",
        )
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    private var backupLabel: String {
        guard let count = inventory.backupCount else { return "Includes server backups" }
        return count == 1 ? "Includes 1 server backup" : "Includes \(count.formatted()) server backups"
    }
}

func storageSize(_ bytes: Int?) -> String {
    bytes?.formatted(.byteCount(style: .binary, spellsOutZero: false)) ?? "Unavailable"
}

#if DEBUG
    extension StorageDetails {
        static var example: Self {
            let received = Date(timeIntervalSince1970: 1_797_000_000)
            let device = ServerDevice(
                id: "example",
                deviceName: "Work iPad",
                platform: "ios",
                pairedAt: received,
                lastSeen: received,
            )
            let report = ClientStorageReport(
                appBuild: 51,
                storeBytes: 34_003_421,
                cacheLimitBytes: 33_554_432,
                discussions: .init(bytes: 970_000, count: 35),
                history: .init(bytes: 562_200, count: 18),
                plans: .init(bytes: 2_601_242, count: 24),
                pulls: .init(bytes: 10_430_000, count: 490),
                figures: .init(bytes: 12_898_304, count: 33),
                retained: .init(bytes: 950_000, count: 13),
            )
            let inventory = ServerStorageInventory(
                gitBytes: 2_163_121_798,
                reviewBytes: 914_702_000,
                otherBytes: 194_847_140,
                checkoutBytes: 1_253_856_102,
                upgradesBytes: 0,
                updatesBytes: 11_058_300_000,
                recoveryBytes: 112_463_100,
                backupBytes: 8_503_021_200,
                backupCount: 3,
                comparisonCount: 365,
                eligibleCount: 12,
                eligibleBytes: 39_824_832,
                unavailableCount: 1,
                previewID: "example",
                reports: [.init(
                    id: device.id,
                    receivedAt: received,
                    report: report,
                )],
            )
            return Self(inventory: inventory, devices: [device], disabled: false) { _ in }
        }
    }

    #Preview("Storage") {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) { StorageDetails.example }
                .padding(24)
        }
        .frame(width: 685, height: 620)
    }
#endif
