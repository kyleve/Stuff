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
        .focusedSceneValue(\.reviewThreads, discussion.map { ThreadCommands.plan($0) })
        .navigationTitle(reader.page.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ReaderToolbar(reader: reader) }
        .sheet(item: $reader.supplement) { asset in
            NavigationStack {
                ScrollView { CodeBlock(text: asset.source ?? "").padding(style.reader.inset) }
                    .navigationTitle(asset.path)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { reader.supplement = nil } }
            }
        }
        .sheet(isPresented: $reader.showingFocus) { FocusList(reader: reader) }
        .alert(
            "Passage unavailable",
            isPresented: Binding(
                get: { reader.message != nil },
                set: {
                    if !$0 {
                        reader.message = nil
                    }
                },
            ),
        ) {
            Button("OK") {}
        } message: { Text(reader.message ?? "") }
        .environment(\.openURL, OpenURLAction { url in reader.follow(url); return .handled })
        .modifier(PlanNavigator(reader: reader))
    }

    private var pageHeader: some View {
        VStack(alignment: .leading) {
            Text(reader.page.path).font(ReviewFont.subheadline).foregroundStyle(.secondary)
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
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(.secondary)
            .controlSize(.small)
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
                        Text(verbatim: mark.item.reason)
                            .font(ReviewFont.serifCallout)
                    }
                    .accessibilityElement(children: .combine)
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
