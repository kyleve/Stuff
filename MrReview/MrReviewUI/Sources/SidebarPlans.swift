import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct SidebarPlans: View {
    let reviews: [ReviewSummary]
    let query: String
    let checked: Bool

    var body: some View {
        Section("Plans") {
            ForEach(reviews) { review in
                NavigationLink(value: LibrarySelection.plan(review.id)) {
                    Label {
                        VStack(alignment: .leading) {
                            Text(review.title).font(ReviewFont.body.weight(.medium))
                            Text(review.series).font(ReviewFont.caption)
                                .foregroundStyle(.secondary)
                            if let issue = review.issue {
                                Label(issue, systemSymbol: .exclamationmarkTriangle)
                                    .font(ReviewFont.caption)
                            }
                            if let issue = review.historyIssue {
                                Label(issue, systemSymbol: .exclamationmarkTriangle)
                                    .font(ReviewFont.caption)
                            }
                        }
                    } icon: { Image(systemSymbol: .docText) }
                }
            }
            if reviews.isEmpty, checked {
                Text(query.isEmpty ? "No plans found." : "No matching plans.")
            }
        }
    }
}
