import MrReviewAPI
import Observation
import SFSafeSymbols
import SwiftUI

@MainActor @Observable final class ReviewComparisonState {
    var section: String?
    fileprivate var focused = false
    fileprivate var expanded = Set<Int>()
    fileprivate var position: Int?
    fileprivate var foldedPassage: (gap: Int, original: Int)?
    fileprivate var jump: Int?
    fileprivate struct Edition: Hashable {
        let before: String
        let after: String
        let page: String
        let section: String?
    }

    fileprivate var loaded: Edition?
    fileprivate var comparison: ReviewComparison?

    private(set) var navigationID = UUID()
    fileprivate var requestedRun: Int?
    fileprivate var headingTarget: HeadingTarget?

    fileprivate struct HeadingTarget: Hashable {
        let page: String
        let run: Int
        let earlier: Bool
        let block: String
    }

    func navigate(
        page: ReviewDocument,
        heading: ReviewBlock?,
        in display: DisplayedReview,
        earlier: Bool? = nil,
    ) {
        navigationID = UUID()
        let anchor = heading?.anchor ?? heading?.id
        if let later = display.reader.content.pages.first(where: { $0.id == page.id }) {
            let liveHeading = anchor.flatMap { key in
                later.blocks.first { $0.anchor == key || $0.id == key }
            }
            display.reader.show(Passage(page: page.id, block: liveHeading?.id))
        }
        display.comparisonPage = page.id
        if let earlier, let heading, let before = display.before,
           let exact = revealing(
               heading.id,
               earlier: earlier,
               in: page.id,
               before: before,
               after: display.reader.content,
           )
        {
            // A heading can move between runs or have the same anchor on both sides.
            // Reveal the block from the revision that supplied the link.
            exact.section = anchor
            display.comparisonStart = nil
            display.comparison = exact
            return
        }
        section = anchor
        if loaded?.page == page.id, let comparison {
            reveal(anchor, page: page.id, model: comparison)
        } else {
            display.comparisonStart = anchor
        }
    }

    func follow(
        _ url: URL,
        from page: ReviewDocument?,
        earlier: Bool,
        in display: DisplayedReview,
    ) -> OpenURLAction.Result {
        guard let page, let content = earlier ? display.before : display.reader.content else {
            return display.reader.follow(.unavailable)
        }
        let target = PlanLinkTarget.resolve(url, from: page, in: content)
        guard case let .page(destination, section) = target else {
            return display.reader.follow(target)
        }
        let heading = section.flatMap { anchor in destination.blocks.first { $0.anchor == anchor } }
        navigate(page: destination, heading: heading, in: display, earlier: earlier)
        if section != nil, heading == nil {
            display.reader.message = "This section is missing. Showing the start of the page."
        }
        return .handled
    }

    fileprivate func reveal(_ anchor: String?, page: String, model: ReviewComparison) {
        headingTarget = nil
        foldedPassage = nil
        let run = anchor.flatMap { key in model.runs.first { $0.contains(key) } }
        section = run == nil ? nil : anchor
        requestedRun = run?.id ?? model.runs.first?.id
        position = requestedRun
        jump = requestedRun
        guard let run, let anchor else { return }
        expanded.insert(run.id)
        // Several changed headings can share one run. Mount the run first,
        // then scroll to the precise heading once its view is in the tree.
        guard run.changed else { return }
        for earlier in [false, true] {
            let side = earlier ? run.earlier : run.later
            if let passage = side
                .first(where: { $0.block.anchor == anchor || $0.block.id == anchor })
            {
                headingTarget = HeadingTarget(
                    page: page,
                    run: run.id,
                    earlier: earlier,
                    block: passage.block.id,
                )
                return
            }
        }
    }

    fileprivate func observed(_ position: Int?, in model: ReviewComparison) {
        guard requestedRun == nil else { return }
        guard let position else { section = nil; return }
        section = model.runs.prefix(position + 1).reversed().lazy.compactMap { run in
            run.later.compactMap(\.block.anchor).first ?? run.earlier.compactMap(\.block.anchor)
                .first
        }.first
    }

    fileprivate func choose(_ run: ComparisonRun, in model: ReviewComparison) {
        navigationID = UUID()
        scrollManually(in: model)
        expanded.insert(run.id)
        observed(run.id, in: model)
        requestedRun = run.id
        jump = run.id
    }

    fileprivate func scrollManually(in model: ReviewComparison) {
        requestedRun = nil
        jump = nil
        headingTarget = nil
        observed(position, in: model)
    }

    func adjacent(
        _ direction: Int,
        pages: [ReviewDocument],
        page: String,
    ) -> (ReviewDocument, ReviewBlock?)? {
        guard let index = pages.firstIndex(where: { $0.id == page }) else { return nil }
        let current = pages[index]
        var starts = current.blocks.filter { $0.kind == .heading }.map(Optional.some)
        if current.blocks.first?.kind != .heading {
            starts.insert(nil, at: 0)
        }
        let here = starts.firstIndex { ($0?.anchor ?? $0?.id) == section } ?? 0
        if starts.indices.contains(here + direction) {
            return (current, starts[here + direction])
        }
        guard pages.indices.contains(index + direction) else { return nil }
        let next = pages[index + direction]
        return (next, direction > 0 ? nil : next.blocks.last { $0.kind == .heading })
    }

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
        temporary.comparison = model
        temporary.loaded = Edition(
            before: before.digest,
            after: after.digest,
            page: page,
            section: nil,
        )
        temporary.expanded = loaded == temporary.loaded ? expanded : []
        temporary.expanded.insert(row.id)
        temporary.observed(row.id, in: model)
        if row.changed {
            temporary.headingTarget = HeadingTarget(
                page: page,
                run: row.id,
                earlier: earlier,
                block: block,
            )
            let side = earlier ? row.earlier : row.later
            if let index = side.firstIndex(where: { $0.block.id == block }) {
                temporary.section = side[...index].last { $0.block.anchor != nil }?.block
                    .anchor ?? temporary.section
            }
        }
        temporary.requestedRun = row.id
        temporary.position = row.id
        temporary.jump = row.id
        return temporary
    }
}

struct ReviewComparisonView: View {
    let before: ReviewContent
    let display: DisplayedReview
    let loadBefore: FigureLoader
    let loadAfter: FigureLoader

    private var after: ReviewContent {
        display.reader.content
    }

    private var state: ReviewComparisonState {
        display.comparison
    }

    private var section: String? {
        display.comparisonStart
    }

    @Environment(\.reviewStyle) private var style
    @Environment(\.discussionReader) private var discussion
    @State private var laidOut = false
    private var pages: [ReviewDocument] {
        let current = Set(after.pages.map(\.id))
        return after.pages + before.pages.filter { !current.contains($0.id) }
    }

    private var active: String {
        display.comparisonPage
    }

    private var edition: ReviewComparisonState.Edition {
        .init(before: before.digest, after: after.digest, page: active, section: section)
    }

    private var selection: Binding<String> {
        Binding(get: { active }, set: { id in
            if let page = pages.first(where: { $0.id == id }) {
                state.navigate(page: page, heading: nil, in: display)
            }
        })
    }

    private var movement: ReviewMovement {
        func action(_ direction: Int) -> (@MainActor () -> Void)? {
            guard let (page, heading) = state.adjacent(direction, pages: pages, page: active)
            else { return nil }
            return { state.navigate(page: page, heading: heading, in: display) }
        }
        return ReviewMovement(previous: action(-1), next: action(1))
    }

    var body: some View {
        let controls = movement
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
                                state.choose(run, in: comparison)
                                discussion?.pendingLink = nil
                            }
                        }
                    } label: {
                        Text(changes.count == 1 ? "1 change" : "\(changes.count) changes")
                    }
                    .accessibilityLabel("Jump to Change")
                    .accessibilityValue("\(changes.count) on this page")
                    .disabled(changes.isEmpty)
                }
                if controls.previous != nil || controls.next != nil {
                    ComparedSectionButtons(movement: controls)
                }
            }
            if let comparison = state.comparison {
                comparisonBody(comparison)
            } else {
                ProgressView("Comparing revisions")
            }
        }
        .background(style.reader.paper)
        .task(id: edition) {
            guard !Task.isCancelled else { return }
            guard state.loaded != edition else {
                state.jump = state.requestedRun ?? state.position
                return
            }
            state.loaded = edition
            state.comparison = nil
            state.expanded = []
            let next = ReviewComparison(before: before, after: after, pageID: active)
            if let section {
                state.reveal(section, page: active, model: next)
            } else {
                state.scrollManually(in: next)
                state.foldedPassage = nil
                state.position = nil
                state.section = nil
            }
            state.comparison = next
        }
        .environment(\.changeMovement, controls)
        .reviewSceneValue(\.reviewThreads, discussion.map { ThreadCommands.plan($0) })
        .modifier(ReaderLinkPresentation(reader: display.reader))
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
        @Bindable var state = display.comparison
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
                    if let section,
                       !model.runs.contains(where: { $0.contains(section) })
                    {
                        Text("The linked section is missing. Showing the page.")
                    }
                    unplaced(before, earlier: true, index: model.earlierNotes)
                    unplaced(after, earlier: false, index: display.reader.focusNotes)
                    supplements
                    ForEach(groups(model.runs, fold: fold)) { group in
                        if group.hidden {
                            Button("Show \(group.ids.count) hidden sections") {
                                state.scrollManually(in: model)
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
                                    display: display,
                                    earlierNotes: model.earlierNotes,
                                    openEarlier: openURL(from: model.earlier, earlier: true),
                                )
                                .id(Identity(
                                    before: before.digest,
                                    after: after.digest,
                                    page: active,
                                    row: run.id,
                                ))
                            }.id(group.id)
                                .task(id: state.jump == nil ? state.headingTarget : nil) {
                                    guard !Task.isCancelled, state.jump == nil,
                                          let target = state.headingTarget, target.run == group.id,
                                          target.page == active else { return }
                                    proxy.scrollTo(target, anchor: .top)
                                }
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(style.reader.inset)
                .frame(maxWidth: 2 * style.reader.width)
            }
            .environment(\.openURL, openURL(from: model.later, earlier: false))
            .scrollPosition(id: $state.position, anchor: .top)
            .modifier(ReadingScroll())
            .modifier(ReadingKeys(navigation: state.navigationID))
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    state.scrollManually(in: model)
                    discussion?.pendingLink = nil
                }
            }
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
            state.observed(position, in: model)
        }
        .toolbar {
            ReadingSizeMenu()
            Button(fold ? "Show Entire Comparison" : "Focus Only") {
                // Keep the current scroll anchor on the collapsed gap that
                // contains it. Opening the gap restores the same run.
                state.position = state.requestedRun ?? state.position
                state.scrollManually(in: model)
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

    private func openURL(from page: ReviewDocument?, earlier: Bool) -> OpenURLAction {
        OpenURLAction { url in state.follow(url, from: page, earlier: earlier, in: display) }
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

    private func unplaced(
        _ content: ReviewContent,
        earlier: Bool,
        index: PlanFocusIndex,
    ) -> some View {
        ForEach(content.focus.filter { $0.issue != nil }) { note in
            VStack(alignment: .leading) {
                Text(earlier ? "Earlier · Unplaced" : "Later · Unplaced")
                PlanFocusText(note: note, index: index) { url, page in
                    state.follow(url, from: page, earlier: earlier, in: display)
                }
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
            .font(ReviewFont.caption).textSelection(.enabled)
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
    let display: DisplayedReview
    let earlierNotes: PlanFocusIndex
    let openEarlier: OpenURLAction
    @Environment(\.reviewStyle) private var style
    @Environment(\.dynamicTypeSize) private var type
    @State private var width: CGFloat = 0
    @State private var canvas = CGSize.zero
    @State private var showSourceChanges = false

    var body: some View {
        let columns = run.changed && width >= 760 && !type.isAccessibilitySize
        VStack(alignment: .leading, spacing: style.reader.spacing) {
            if run.marked {
                reasons(run.earlierFocus, earlier: true)
                reasons(run.laterFocus, earlier: false)
            }
            if run.changed {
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
                    ).environment(\.openURL, openEarlier)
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
                Text("Unchanged").font(ReviewFont.caption).foregroundStyle(.secondary)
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
        .frame(maxWidth: columns ? .infinity : style.reader.width)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
    }

    private func reasons(_ notes: [ReviewFocus], earlier: Bool) -> some View {
        ForEach(notes) { note in
            VStack(alignment: .leading, spacing: style.mark.badgeInset) {
                Text(earlier ? "Earlier focus" : "Later focus")
                    .font(style.mark.label).foregroundStyle(style.mark.tint)
                PlanFocusText(
                    note: note,
                    index: earlier ? earlierNotes : display.reader.focusNotes,
                ) { url, page in
                    display.comparison.follow(url, from: page, earlier: earlier, in: display)
                }
            }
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
                Text("Line \(passage.block.line)").font(ReviewFont.caption)
                    .id(ReviewComparisonState.HeadingTarget(
                        page: pageID,
                        run: run.id,
                        earlier: earlier,
                        block: passage.block.id,
                    ))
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

private struct ComparedSectionButtons: View {
    let movement: ReviewMovement
    var body: some View {
        Button("Previous section", systemSymbol: .chevronUp) { movement.previous?() }
            .disabled(movement.previous == nil)
            .labelStyle(.iconOnly)
        Button("Next section", systemSymbol: .chevronDown) { movement.next?() }
            .disabled(movement.next == nil)
            .labelStyle(.iconOnly)
    }
}
