import MrReviewAPI
import SwiftUI

struct DeviceCategories: View {
    let report: ClientStorageReport

    private func title(for category: ClientStorageReport.Download) -> String {
        switch category {
            case .pulls: "Pull requests"
            case .plans: "Plans"
            case .figures: "Plan figures"
            case .discussions: "Plan discussions"
            case .history: "Revision history"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Read cache")
                Spacer()
                Text("\(storageSize(report.cacheBytes)) of \(storageSize(report.cacheLimitBytes))")
            }
            .accessibilityElement(children: .combine)
            .fontWeight(.semibold)
            ForEach(ClientStorageReport.Download.allCases, id: \.self) { category in
                UsageCategory(title: title(for: category), usage: report[category])
            }
            Divider()
            UsageCategory(title: "Outside the cache limit", usage: report.retained)
            Text(
                "The device total includes database files and overhead. Category sizes count saved content only.",
            )
            .foregroundStyle(.secondary)
        }
        .font(.callout)
        .padding(.top, 10)
    }
}

private struct UsageCategory: View {
    let title: String
    let usage: ClientStorageUsage

    var body: some View {
        StorageLine(title: "\(title) (\(usage.count.formatted()))", bytes: usage.bytes)
    }
}
