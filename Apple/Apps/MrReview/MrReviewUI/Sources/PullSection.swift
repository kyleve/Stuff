import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullSection: View {
    let listing: PullListing
    let query: String
    let open: (LibraryIdentity) -> Void
    @Environment(\.reviewIndex) private var index
    @Environment(\.libraryNavigation) private var navigation

    var body: some View {
        Section {
            ForEach(listing.pulls) { pull in
                if let info = index[.pull(pull.id, listing.repository.registration)],
                   info.matches(query)
                {
                    ListedPull(
                        info: info,
                        number: pull.id.number,
                        selected: navigation?.selection == .pull(pull.id),
                        open: { open(info.id) },
                    )
                }
            }
        } header: {
            LibraryHeading(title: listing.repository.name)
        }
    }
}

private struct ListedPull: View {
    let info: ReviewListInfo
    let number: Int
    let selected: Bool
    let open: () -> Void

    var body: some View {
        ReviewListRow(
            info: info,
            title: info.original,
            source: "#\(number)",
            symbol: .arrowTriangleBranch,
            selected: selected,
            open: open,
            subject: info.subject,
        )
        .listRowBackground(SidebarHighlight(selected: selected))
        .libraryInsets()
    }
}

extension View {
    func libraryInsets() -> some View {
        modifier(LibraryInsets())
    }
}

private struct LibraryInsets: ViewModifier {
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets(
                top: style.sidebar.rowSpacing,
                leading: style.sidebar.rowHorizontal,
                bottom: style.sidebar.rowSpacing,
                trailing: style.sidebar.rowHorizontal,
            ))
            .listRowSeparator(.hidden)
    }
}
