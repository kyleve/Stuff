import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct StorageCategories: View {
    enum Format {
        case summary
        case exact

        func value(_ usage: ClientStorageUsage) -> String {
            switch self {
                case .summary:
                    storageSize(usage.bytes)
                case .exact:
                    "\(usage.count.formatted()) · \(usage.bytes.formatted())"
            }
        }
    }

    let report: ClientStorageReport
    let format: Format

    var body: some View {
        ForEach(ClientStorageReport.Download.allCases, id: \.self) { category in
            StorageCategory(category: category, value: format.value(report[category]))
        }
    }
}

private struct StorageCategory: View {
    let category: ClientStorageReport.Download
    let value: String

    private var title: LocalizedStringKey {
        switch category {
            case .pulls: "Pull requests"
            case .plans: "Plans"
            case .figures: "Plan figures"
            case .discussions: "Plan discussions"
            case .history: "Revision history"
        }
    }

    private var symbol: SFSymbol {
        switch category {
            case .pulls: .arrowTriangleBranch
            case .plans: .docText
            case .figures: .photo
            case .discussions: .bubbleLeftAndBubbleRight
            case .history: .clockArrowCirclepath
        }
    }

    var body: some View {
        LabeledContent {
            Text(verbatim: value).monospacedDigit()
        } label: {
            Label(title, systemSymbol: symbol)
        }
    }
}
