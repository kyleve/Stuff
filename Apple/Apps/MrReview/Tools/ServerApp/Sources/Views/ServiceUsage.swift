import Charts
import MrReviewAPI
import SwiftUI

struct ServiceUsage: View {
    let inventory: ServerStorageInventory

    var body: some View {
        ServerGroup(title: "Private server data") {
            VStack(alignment: .leading, spacing: 12) {
                Text(storageSize(inventory.serviceBytes)).font(.largeTitle.weight(.semibold))
                if inventory.serviceBytes > 0 {
                    ServiceUsageBar(inventory: inventory)
                }
            }
            StorageLine(color: .blue, title: "Git objects", bytes: inventory.gitBytes)
            StorageLine(color: .orange, title: comparisons, bytes: inventory.reviewBytes)
            StorageLine(color: .teal, title: "Other server data", bytes: inventory.otherBytes)
        }
    }

    private var comparisons: String {
        let count = inventory.comparisonCount
        return count == 1 ? "1 saved comparison" : "\(count.formatted()) saved comparisons"
    }
}

private struct ServiceUsageBar: View {
    let inventory: ServerStorageInventory

    var body: some View {
        Chart {
            BarMark(x: .value("Bytes", inventory.gitBytes)).foregroundStyle(.blue)
            BarMark(x: .value("Bytes", inventory.reviewBytes)).foregroundStyle(.orange)
            BarMark(x: .value("Bytes", inventory.otherBytes)).foregroundStyle(.teal)
        }
        .chartXScale(domain: 0 ... max(1, inventory.serviceBytes))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 14)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}

struct StorageLine: View {
    var color: Color?
    let title: String
    let bytes: Int?

    var body: some View {
        HStack {
            if let color {
                Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
            }
            Text(title)
            Spacer()
            Text(storageSize(bytes)).monospacedDigit().fixedSize()
        }
        .accessibilityElement(children: .combine)
    }
}
