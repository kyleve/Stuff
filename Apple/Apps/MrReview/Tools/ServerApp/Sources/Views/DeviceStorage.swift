import MrReviewAPI
import SwiftUI

struct DeviceStorage: View {
    let devices: [ServerDevice]
    let reports: [ServerStorageInventory.Receipt]

    var body: some View {
        ServerGroup(title: "Paired devices") {
            if devices.isEmpty {
                Text("No paired devices.")
            }
            ForEach(devices) { device in
                if let receipt = reports.first(where: { $0.id == device.id }) {
                    DeviceUsage(device: device, receipt: receipt)
                } else {
                    ServerRow(
                        symbol: device.symbol,
                        title: device.name,
                        detail: "No storage report received",
                    ) {
                        EmptyView()
                    }
                }
            }
        }
        Text(
            "Each device reports its own storage. The server keeps its latest report until you revoke access. Cleanup on this Mac leaves those devices unchanged.",
        )
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}

private struct DeviceUsage: View {
    let device: ServerDevice
    let receipt: ServerStorageInventory.Receipt

    var body: some View {
        DisclosureGroup {
            DeviceCategories(report: receipt.report)
        } label: {
            ServerRow(symbol: device.symbol, title: device.name, detail: detail) {
                Text(storageSize(receipt.report.storeBytes)).monospacedDigit()
            }
        }
    }

    private var detail: String {
        let date = receipt.receivedAt.formatted(date: .abbreviated, time: .shortened)
        return "Received \(date) · Build \(receipt.report.appBuild)"
    }
}
