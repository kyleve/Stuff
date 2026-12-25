import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ReaderView: View {
    @Bindable var reader: ReaderState
    let loadFigure: FigureLoader
    @Environment(\.reviewStyle) private var style

    @State private var laidOut = false
    @Environment(\.discussionReader) private var discussion

    private var movement: ReviewMovement? {
        guard let location = reader.planMap.location(reader.position) else { return nil }
        let stops = reader.planMap.map.stops
        func action(_ delta: Int) -> (@MainActor () -> Void)? {
            let index = location.index + delta
            guard stops.indices.contains(index) else { return nil }
            return { reader.show(stops[index].id) }
        }
        return ReviewMovement(previous: action(-1), next: action(1))
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: style.reader.type.blockSpacing) {
                    pageHeader
                    ForEach(reader.rows) { row in
                        ReadingRowView(row: row, reader: reader, loadFigure: loadFigure)
                            .id(row.id)
                    }
                }
                .scrollTargetLayout()
                .frame(maxWidth: style.reader.width, alignment: .leading)
                .padding(style.reader.inset)
                .frame(maxWidth: .infinity)
            }
            .scrollPosition(id: $reader.viewport, anchor: .top)
            .modifier(ReadingScroll())
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    reader.beganScrolling()
                    discussion?.pendingLink = nil
                }
            }
            .modifier(ReadingKeys(navigation: reader.navigationID))
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.containerSize.height > 0 && geometry.contentSize.height > 0
            } action: { _, ready in laidOut = ready }
            .task(id: laidOut ? reader.scrollRequest?.id : nil) {
                guard laidOut, let request = reader.scrollRequest else { return }
                proxy.scrollTo(request.block, anchor: .top)
            }
        }
        .background(style.reader.paper)
        .safeAreaInset(edge: .top, spacing: 0) {
            if let location = reader.planMap.location(reader.position) {
                ReviewStrip(
                    map: reader.planMap.map,
                    index: location.index,
                    fraction: location.fraction,
                ) { passage, _ in reader.show(passage) }
            }
        }
        .environment(\.changeMovement, movement)
        .environment(\.threadCommands, discussion.map { ThreadCommands.plan($0) })
        .reviewSceneValue(\.reviewThreads, discussion.map { ThreadCommands.plan($0) })
        .navigationTitle(reader.page.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ReaderToolbar(reader: reader) }
        .sheet(isPresented: $reader.showingFocus) { FocusList(reader: reader) }
        .modifier(ReaderLinkPresentation(reader: reader))
        .environment(\.openURL, OpenURLAction { reader.follow($0) })
        .modifier(PlanNavigator(reader: reader))
    }

    private var pageHeader: some View {
        VStack(alignment: .leading) {
            PageImprint(path: reader.page.path)
            if reader.focusOnly, !reader.projection.hasTargets {
                Text("No focus areas on this page. Expand a gap to read the surrounding text.")
            }
            if reader.marks.count > reader.placed.count {
                Button("Review unplaced notes") { reader.showingFocus = true }
            }
            if !reader.content.issues.isEmpty {
                DisclosureGroup("Reading issues (\(reader.content.issues.count))") {
                    ForEach(reader.content.issues.indices, id: \.self) {
                        Text(reader.content.issues[$0])
                    }
                }
            }
        }
    }
}

private struct PageImprint: View {
    let path: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.mark.badgeInset) {
            Image(systemSymbol: .textDocument).accessibilityHidden(true)
            Text(verbatim: path).textSelection(.enabled)
        }
        .font(ReviewFont.subheadline)
        .foregroundStyle(style.deck.muted)
    }
}

private struct ReadingRowView: View {
    @Environment(\.discussionReader) private var discussion
    let row: ReadingRow
    let reader: ReaderState
    let loadFigure: FigureLoader
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if !row.omitted.isEmpty {
            let hidden = discussion?.index.items(page: reader.page.path, blocks: row.omitted) ?? []
            Button {
                reader.expand(row.id)
            } label: {
                Label(
                    "Show \(row.omitted.count) hidden \(row.omitted.count == 1 ? "block" : "blocks")",
                    systemSymbol: .chevronDown,
                )
                .font(ReviewFont.callout)
            }
            .diffPill()
            if !hidden.isEmpty {
                Button(DiscussionIndex.countLabel(hidden)) { discussion?.browse(
                    .discussions,
                    only: hidden,
                ) }
            }
        } else if row.marks.isEmpty {
            block
        } else {
            VStack(alignment: .leading, spacing: style.mark.inset) {
                ForEach(row.starts) { mark in
                    VStack(alignment: .leading) {
                        Label("Focus \(mark.number)", systemSymbol: .scope)
                            .font(style.mark.label)
                            .foregroundStyle(style.mark.tint)
                        PlanFocusText(note: mark.item, index: reader.focusNotes) { url, page in
                            reader.follow(PlanLinkTarget.resolve(
                                url,
                                from: page,
                                in: reader.content,
                            ))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, style.mark.inset)
                    .padding(.trailing, style.mark.inset)
                    .background {
                        style.mark.fill.padding(.leading, -style.mark.inset)
                    }
                    .accessibilityElement(children: .contain)
                }
                block
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                Rectangle().fill(style.mark.tint).frame(width: style.mark.ruleWidth)
                    .offset(x: -style.mark.inset)
            }
        }
    }

    private var block: some View {
        DiscussablePassage(pageID: reader.page.id, block: row.block) {
            DocumentBlock(block: row.block, loadFigure: loadFigure)
        }
        .id(BlockIdentity(digest: reader.content.digest, page: reader.page.id, block: row.id))
    }

    private struct BlockIdentity: Hashable {
        let digest: String
        let page: String
        let block: String
    }
}
