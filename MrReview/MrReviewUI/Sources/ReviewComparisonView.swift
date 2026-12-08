import MrReviewAPI
import Observation
import SwiftUI

@MainActor @Observable final class ReviewComparisonState {
    var section: String?
    fileprivate var selected: String?
    fileprivate var focused = false
    fileprivate var expanded = Set<Int>()
    fileprivate var position: Int?
    fileprivate var foldedPassage: (gap: Int, original: Int)?
    fileprivate var jump: Int?
    fileprivate var loaded: [String] = []
    fileprivate var comparison: ReviewComparison?

    func revealing(
        _ block: String,
        earlier: Bool,
        in page: String,
        before: ReviewContent,
        after: ReviewContent,
    ) -> ReviewComparisonState? {
        let model = ReviewComparison(before: before, after: after, pageID: page)
        guard let row = model.runs.first(where: { run in
            (earlier ? run.earlier : run.later).contains { $0.block.id == block }
        }) else { return nil }
        let temporary = ReviewComparisonState()
        temporary.focused = focused
        temporary.selected = page
        temporary.comparison = model
        temporary.loaded = [before.digest, after.digest, page, ""]
        temporary.expanded = loaded == temporary.loaded ? expanded : []
        temporary.expanded.insert(row.id)
        temporary.position = row.id
        temporary.jump = row.id
        return temporary
    }
}

struct ReviewComparisonView: View {
    let before: ReviewContent
    let after: ReviewContent
    let pageID: String
    let section: String?
    let loadBefore: FigureLoader
    let loadAfter: FigureLoader
    @Bindable var state: ReviewComparisonState
    var onPage: (String) -> Void = { _ in }

    @Environment(\.reviewStyle) private var style
    @Environment(\.discussionReader) private var discussion
    @State private var laidOut = false
    private var pages: [ReviewDocument] {
        let current = Set(after.pages.map(\.id))
        return after.pages + before.pages.filter { !current.contains($0.id) }
    }

    private var active: String {
        state.selected ?? pageID
    }

    private var selection: Binding<String> {
        Binding(get: { active }, set: { id in
            state.selected = id
            onPage(id)
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("Compare page", selection: selection) {
                    ForEach(pages) { page in
                        let counts = DiscussionIndex.countLabel(items(page.path))
                        Text(counts.isEmpty ? page.path : page.path + " · " + counts).tag(page.id)
                    }
                }
                .pickerStyle(.menu)
                if let comparison = state.comparison {
                    let changes = comparison.runs.filter(\.changed)
                    Menu {
                        ForEach(changes) { run in
                            Button(changeLabel(run)) {
                                state.expanded.insert(run.id)
                                state.jump = run.id
                            }
                        }
                    } label: {
                        Text(changes.count == 1 ? "1 change" : "\(changes.count) changes")
                    }
                    .accessibilityLabel("Jump to Change")
                    .accessibilityValue("\(changes.count) on this page")
                    .disabled(changes.isEmpty)
                }
            }
            if let comparison = state.comparison {
                comparisonBody(comparison)
            } else {
                ProgressView("Comparing revisions")
            }
        }
        .task(id: [before.digest, after.digest, active, section ?? ""]) {
            let key = [before.digest, after.digest, active, section ?? ""]
            guard state.loaded != key else {
                state.jump = state.position
                return
            }
            state.loaded = key
            state.comparison = nil
            state.expanded = []
            let next = ReviewComparison(before: before, after: after, pageID: active)
            let target = active == pageID ? section.flatMap { anchor in
                next.runs.first { $0.contains(anchor) }?.id
            } : nil
            if let target {
                state.expanded.insert(target)
            }
            state.foldedPassage = nil
            state.jump = target
            state.position = target
            state.section = active == pageID ? section : nil
            state.comparison = next
        }
        .onChange(of: pageID) { _, id in state.selected = id }
        .environment(\.openURL, OpenURLAction { _ in .discarded })
    }

    private func items(_ path: String) -> Set<DiscussionItem> {
        guard let discussion else { return [] }
        return discussion.index.items(page: path).union(discussion.earlierIndex.items(page: path))
    }

    private func hiddenItems(_ group: Grouping, _ model: ReviewComparison) -> Set<DiscussionItem> {
        guard let discussion else { return [] }
        var items: Set<DiscussionItem> = []
        for id in group.ids {
            let row = model.runs[id]
            if let page = model.earlier {
                items.formUnion(discussion.earlierIndex.items(
                    page: page.path,
                    blocks: row.earlier.map(\.block.id),
                ))
            }
            if let page = model.later {
                items.formUnion(discussion.index.items(
                    page: page.path,
                    blocks: row.later.map(\.block.id),
                ))
            }
        }
        return items
    }

    private func changeLabel(_ run: ComparisonRun) -> String {
        let action = run.later.isEmpty ? "Removed" : run.earlier.isEmpty ? "Added" : "Changed"
        guard let passage = run.later.first ?? run.earlier.first else { return action }
        let block = passage.block
        let preview = (block.text ?? block.source).prefix(60).replacingOccurrences(
            of: "\n",
            with: " ",
        )
        return "\(action) · Line \(block.line) · \(preview)"
    }

    @ViewBuilder private func comparisonBody(_ model: ReviewComparison) -> some View {
        let marked = model.runs.contains(where: \.marked)
        let fold = state.focused && marked
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: style.reader.spacing) {
                    if model.earlier == nil, model.later == nil {
                        Text("This page is absent from both versions. Choose another page.")
                    } else if model.earlier == nil {
                        Text("Page added in the later version.").bold()
                    } else if model.later == nil {
                        Text("Page removed in the later version.").bold()
                    } else if !model.runs.contains(where: \.changed) {
                        Text("The passages and figures on this page are unchanged.")
                    }
                    if let section, active == pageID,
                       !model.runs.contains(where: { $0.contains(section) })
                    {
                        Text("The linked section is missing. Showing the page.")
                    }
                    unplaced(before, label: "Earlier")
                    unplaced(after, label: "Later")
                    supplements
                    ForEach(groups(model.runs, fold: fold)) { group in
                        if group.hidden {
                            Button("Show \(group.ids.count) hidden sections") {
                                state.expanded.formUnion(group.ids)
                                let original = state.foldedPassage
                                state.position = original?.gap == group.id ? original?
                                    .original : group.id
                                state.jump = state.position
                                state.foldedPassage = nil
                            }.id(group.id)
                            let hidden = hiddenItems(group, model)
                            if !hidden.isEmpty {
                                Button(DiscussionIndex.countLabel(hidden)) { discussion?.browse(
                                    .discussions,
                                    only: hidden,
                                ) }
                            }
                        } else {
                            let run = model.runs[group.id]
                            VStack {
                                ComparisonRow(
                                    pageID: active,
                                    run: run,
                                    loadBefore: loadBefore,
                                    loadAfter: loadAfter,
                                )
                                .id(Identity(
                                    before: before.digest,
                                    after: after.digest,
                                    page: active,
                                    row: run.id,
                                ))
                            }.id(group.id)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(style.reader.inset)
                .frame(maxWidth: 2 * style.reader.width)
            }
            .scrollPosition(id: $state.position, anchor: .top)
            .modifier(ReadingScroll())
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.containerSize.height > 0 && geometry.contentSize.height > 0
            } action: { _, ready in laidOut = ready }
            .task(id: laidOut ? state.jump : nil) {
                // The initial position observation can arrive before the linked
                // passage has a frame. Keep the navigation request independent.
                guard laidOut, let target = state.jump else { return }
                proxy.scrollTo(target, anchor: .top)
                state.jump = nil
            }
        }
        .onChange(of: state.position) { _, position in
            guard let position else { return }
            state.section = model.runs.prefix(position + 1).reversed().lazy.compactMap { run in
                (run.later + run.earlier).compactMap(\.block.anchor).last
            }.first
        }
        .toolbar {
            Button(fold ? "Show Entire Comparison" : "Focus Only") {
                // Keep the current scroll anchor on the collapsed gap that
                // contains it. Opening the gap restores the same run.
                state.expanded = []
                if !fold, let previous = state.position {
                    if let gap = groups(model.runs, fold: true)
                        .first(where: { $0.ids.contains(previous) && $0.hidden })
                    {
                        state.foldedPassage = (gap.id, previous)
                        state.position = gap.id
                    }
                } else if let saved = state.foldedPassage, saved.gap == state.position {
                    state.position = saved.original
                }
                if fold {
                    state.foldedPassage = nil
                }
                state.focused = !fold
                state.jump = state.position
            }.disabled(!marked)
        }
    }

    private struct Identity: Hashable {
        let before: String
        let after: String
        let page: String
        let row: Int
    }

    private struct Grouping: Identifiable {
        let id: Int
        let hidden: Bool
        var ids: [Int]
    }

    private func groups(_ rows: [ComparisonRun], fold: Bool) -> [Grouping] {
        var groups: [Grouping] = []
        for row in rows {
            let hidden = fold && !row.marked && !state.expanded.contains(row.id)
            if hidden, groups.last?.hidden == true {
                groups[groups.count - 1].ids.append(row.id)
            } else {
                groups.append(.init(id: row.id, hidden: hidden, ids: [row.id]))
            }
        }
        return groups
    }

    private func unplaced(_ content: ReviewContent, label: String) -> some View {
        ForEach(content.focus.filter { $0.issue != nil }) { note in
            VStack(alignment: .leading) {
                Text("\(label) · Unplaced · \(note.reason)")
                if let page = content.pages.first(where: { $0.id == note.sourcePageID }),
                   let line = note.sourceLine
                {
                    Text("\(page.path), line \(line)")
                }
                if let excerpt = note.excerpt {
                    Text(excerpt)
                }
                Text(note.issue ?? "")
            }.font(style.mark.label)
        }
    }

    @ViewBuilder private var supplements: some View {
        let old = extraAssets(before)
        let new = extraAssets(after)
        let paths = Set(old.keys).union(new.keys).filter { old[$0]?.digest != new[$0]?.digest }
            .sorted()
        if !paths.isEmpty {
            DisclosureGroup("Other changed inputs (\(paths.count))") {
                ForEach(paths, id: \.self) { path in
                    Text(path).font(style.reader.subheading)
                    assetSource(old[path], label: "Earlier")
                    assetSource(new[path], label: "Later")
                }
            }
        }
    }

    private func extraAssets(_ content: ReviewContent) -> [String: ReviewAsset] {
        let shown = Set(content.pages.flatMap(\.blocks).compactMap(\.assetID))
        return Dictionary(
            content.assets.filter { !shown.contains($0.id) }.map { ($0.path, $0) },
            uniquingKeysWith: { first, _ in first },
        )
    }
}

@MainActor @ViewBuilder private func assetSource(
    _ asset: ReviewAsset?,
    label: String,
) -> some View {
    if let asset {
        Text("\(label) · \(asset.byteCount) bytes · \(asset.digest.prefix(12))")
            .font(.caption).textSelection(.enabled)
        if let source = asset.source {
            DisclosureGroup("\(label) source") { CodeBlock(text: source) }
        }
    } else {
        Text("\(label) · Absent")
    }
}

private struct ComparisonRow: View {
    let pageID: String
    let run: ComparisonRun
    let loadBefore: FigureLoader
    let loadAfter: FigureLoader
    @Environment(\.reviewStyle) private var style
    @Environment(\.dynamicTypeSize) private var type
    @State private var width: CGFloat = 0
    @State private var canvas = CGSize.zero
    @State private var showSourceChanges = false

    var body: some View {
        VStack(alignment: .leading, spacing: style.reader.spacing) {
            if run.marked {
                reasons(run.earlierFocus, label: "Earlier")
                reasons(run.laterFocus, label: "Later")
            }
            if run.changed {
                let columns = width >= 760 && !type.isAccessibilitySize
                let layout = columns ? AnyLayout(HStackLayout(
                    alignment: .top,
                    spacing: style.reader.spacing,
                )) : AnyLayout(VStackLayout(alignment: .leading, spacing: style.reader.spacing))
                layout {
                    side(
                        run.earlier,
                        label: "− Removed",
                        absent: "Earlier · Absent",
                        color: .red,
                        earlier: true,
                        load: loadBefore,
                    )
                    side(
                        run.later,
                        label: "+ Added",
                        absent: "Later · Absent",
                        color: .green,
                        earlier: false,
                        load: loadAfter,
                    )
                }
                if run.earlier.count == 1, run.later.count == 1,
                   let old = run.earlier.first, let new = run.later.first
                {
                    let a = old.asset?.source ?? old.block.source
                    let b = new.asset?.source ?? new.block.source
                    if a.contains("\n") || b.contains("\n"), !a.utf8.elementsEqual(b.utf8) {
                        DisclosureGroup("Changed source lines", isExpanded: $showSourceChanges) {
                            if showSourceChanges {
                                CodeBlock(text: ReviewComparison.sourceChanges(
                                    earlier: a,
                                    later: b,
                                ))
                            }
                        }
                    }
                }
            } else if let passage = run.later.first {
                Text("Unchanged").font(.caption).foregroundStyle(.secondary)
                DiscussablePassage(
                    pageID: pageID,
                    block: passage.block,
                    sharedEarlierBlock: run.earlier.first?.block.id,
                ) {
                    DocumentBlock(block: passage.block, loadFigure: loadAfter)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
    }

    private func reasons(_ notes: [ReviewFocus], label: String) -> some View {
        ForEach(notes) { note in
            Text(verbatim: "\(label) focus · \(note.reason)")
                .font(style.mark.label)
                .padding(style.mark.inset)
                .background(
                    style.mark.fill,
                    in: RoundedRectangle(cornerRadius: style.reader.radius),
                )
        }
    }

    private func side(
        _ passages: [ComparisonRun.Passage],
        label: String,
        absent: String,
        color: Color,
        earlier: Bool,
        load: @escaping FigureLoader,
    ) -> some View {
        VStack(alignment: .leading, spacing: style.reader.spacing) {
            Text(passages.isEmpty ? absent : label).font(style.reader.subheading)
            ForEach(passages, id: \.block.id) { passage in
                Text("Line \(passage.block.line)").font(.caption)
                DiscussablePassage(pageID: pageID, block: passage.block, earlierSide: earlier) {
                    if passage.block.assetID != nil {
                        ReviewFigure(block: passage.block, load: load, canvas: canvas) { size in
                            canvas = CGSize(
                                width: max(canvas.width, size.width),
                                height: max(canvas.height, size.height),
                            )
                        }
                    } else {
                        DocumentBlock(block: passage.block, loadFigure: load)
                    }
                }
                if let asset = passage.asset {
                    assetSource(asset, label: asset.path)
                }
                DisclosureGroup("Markdown source") { CodeBlock(text: passage.block.source) }
            }
        }
        .padding(.leading, style.mark.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { Rectangle().fill(color).frame(width: style.mark.ruleWidth) }
    }
}
