import MrReviewAPI
import SwiftUI

struct PlanNavigator: ViewModifier {
    let reader: ReaderState
    var comparison: DisplayedReview?

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ReviewBottomBar()
            }
            .modifier(ReviewNavigator(
                title: "Pages and Sections",
                prompt: "Find a page or heading",
            ) { query, _, select in
                PlanDestinations(
                    reader: reader,
                    comparison: comparison,
                    query: query,
                    select: select,
                )
            })
    }
}

private struct PlanDestinations: View {
    let reader: ReaderState
    let comparison: DisplayedReview?
    let query: String
    let select: NavigatorSelection
    @Environment(\.discussionReader) private var discussion

    private var pages: [ReviewDocument] {
        let pages = reader.content.pages
        guard let before = comparison?.before else { return pages }
        let current = Set(pages.map(\.id))
        return pages + before.pages.filter { !current.contains($0.id) }
    }

    private var current: String {
        comparison?.comparisonPage ?? reader.page.id
    }

    private func go(_ page: ReviewDocument, heading: ReviewBlock? = nil) {
        select {
            if let comparison {
                comparison.comparison.navigate(page: page, heading: heading, in: comparison)
            } else {
                reader.show(Passage(page: page.id, block: heading?.id))
            }
        }
    }

    var body: some View {
        let titles = Dictionary(grouping: pages, by: \.title)
        ScrollViewReader { proxy in
            List {
                NavigatorProgress(select: select)
                ForEach(pages) { page in
                    let headings = Self.matchingHeadings(page, query: query, current: current)
                    if query.isEmpty || page.title.localizedCaseInsensitiveContains(query)
                        || page.path.localizedCaseInsensitiveContains(query) || !headings.isEmpty
                    {
                        Button { go(page) } label: {
                            NavigatorDestination(
                                title: page.title,
                                id: page.id,
                                selected: page.id == current,
                            ) {
                                if titles[page.title]?.count != 1 {
                                    Text(verbatim: page.path)
                                }
                                let counts = DiscussionIndex
                                    .countLabel(discussion?.index.items(page: page.path) ?? [])
                                if !counts.isEmpty {
                                    Text(verbatim: counts)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .help(page.path)
                        .listRowBackground(SidebarHighlight(selected: page.id == current))
                        .listRowSeparator(.hidden)
                        .id(page.id)
                        PlanHeadings(
                            reader: reader,
                            comparison: comparison,
                            page: page,
                            headings: headings,
                        ) {
                            go(page, heading: $0)
                        }
                    }
                }
            }
            .modifier(CardListSurface())
            .onChange(of: current, initial: true) { proxy.scrollTo(current) }
        }
    }

    private static func matchingHeadings(
        _ page: ReviewDocument,
        query: String,
        current: String,
    ) -> [ReviewBlock] {
        guard !query.isEmpty || current == page.id else { return [] }
        let first = page.blocks.first
        return page.blocks.filter {
            // The page row already jumps to a matching first title. Keep the
            // explicit heading in searches for precise jumps.
            if query.isEmpty, $0.id == first?.id, $0.level == 1,
               $0.text == page.title
            {
                return false
            }
            return $0.kind == .heading &&
                (query.isEmpty || ($0.text ?? $0.source).localizedCaseInsensitiveContains(query))
        }
    }
}

private struct PlanHeadings: View {
    let reader: ReaderState
    let comparison: DisplayedReview?
    let page: ReviewDocument
    let headings: [ReviewBlock]
    let go: (ReviewBlock) -> Void

    private var selected: String? {
        if let comparison {
            guard comparison.comparisonPage == page.id,
                  let section = comparison.section else { return nil }
            return headings.first { $0.anchor == section || $0.id == section }?.id
        }
        guard reader.page.id == page.id,
              let location = reader.planMap.location(reader.position) else { return nil }
        return reader.planMap.map.stops[location.index].id.block
    }

    var body: some View {
        let selected = selected
        ForEach(headings) { heading in
            Button { go(heading) } label: {
                NavigatorDestination(
                    title: heading.text ?? heading.source,
                    id: nil,
                    selected: selected == heading.id,
                ) {
                    EmptyView()
                }
                .padding(.leading)
            }
            .buttonStyle(.plain)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
    }
}
