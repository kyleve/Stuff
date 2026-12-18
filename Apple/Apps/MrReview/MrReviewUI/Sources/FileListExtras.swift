import SwiftUI

/// The rail gives all its width to file navigation. The full tree keeps the
/// auxiliary destinations and the history controls above the same files.
struct FileListExtras: View {
    let reader: PullReader
    let query: String
    let select: NavigatorSelection
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.files.sectionGap) {
            NavigatorProgress(select: select)
            if !reader.review.plans.isEmpty {
                LibraryHeading(title: "Plans")
                PullPlans(reader: reader) { target in
                    select { navigation?.path.append(.plan(target)) }
                }
            }
            if let browser = reader.viewers {
                ViewerNavigator(browser: browser, query: query, select: select)
            }
            if query.isEmpty, !reader.historyFiles.revisions.isEmpty, !reader.showEverything {
                PullHistoryDisclosure(reader: reader)
            }
        }
        .font(style.files.label)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, style.files.tree.inset)
    }
}
