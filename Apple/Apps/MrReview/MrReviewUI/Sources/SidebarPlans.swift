import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct SidebarPlans: View {
    let reviews: [ReviewSummary]
    let query: String
    let checked: Bool
    let open: (LibraryIdentity) -> Void

    var body: some View {
        Section {
            ForEach(reviews) { review in
                ListedPlan(review: review, open: open)
            }
            if reviews.isEmpty, checked {
                Text(query.isEmpty ? "No plans found." : "No matching plans.")
            }
        } header: {
            LibraryHeading(title: "Plans")
        }
    }
}

private struct ListedPlan: View {
    let review: ReviewSummary
    let open: (LibraryIdentity) -> Void
    @Environment(\.libraryNavigation) private var navigation

    var body: some View {
        let selected = navigation?.selection == .plan(review.id)
        let info = ReviewListInfo(review)
        ReviewListRow(
            info: info,
            title: review.title,
            source: review.series,
            symbol: .docText,
            selected: selected,
            open: { open(.plan(review.id)) },
            status: [info.planStatus, review.issue, review.historyIssue]
                .compactMap(\.self).joined(separator: " · "),
        )
        .libraryInsets()
        .listRowBackground(SidebarHighlight(selected: selected))
    }
}
