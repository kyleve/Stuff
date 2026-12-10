import Foundation
import MrReviewAPI
import Observation

struct Passage: Hashable {
    let page: String
    let block: String?
}

struct FocusMark: Identifiable {
    let number: Int
    let item: ReviewFocus
    var id: String {
        item.id
    }

    var target: Passage? {
        guard item.issue == nil, let page = item.pageID,
              let block = item.blockIDs.first else { return nil }
        return Passage(page: page, block: block)
    }
}

/// Use the first block as the gap's scroll identity. Expanding it keeps the
/// same destination, including when a pasted link lands inside the gap.
struct ReadingRow: Identifiable {
    let block: ReviewBlock
    let marks: [FocusMark]
    let starts: [FocusMark]
    var omitted: [String] = []
    var id: String {
        block.id
    }
}

struct PageProjection {
    let page: ReviewDocument
    let full: [ReadingRow]
    let collapsed: [ReadingRow]
    let hasTargets: Bool

    init(page: ReviewDocument, marks: [FocusMark]) {
        self.page = page
        var byBlock: [String: [FocusMark]] = [:]
        for mark in marks where mark.target?.page == page.id {
            for id in mark.item.blockIDs {
                byBlock[id, default: []].append(mark)
            }
        }
        hasTargets = !byBlock.isEmpty
        var headings: [ReviewBlock] = []
        var visible = Set(byBlock.keys)
        for block in page.blocks {
            if block.kind == .heading {
                while let last = headings.last, last.level >= block.level {
                    headings.removeLast()
                }
                headings.append(block)
                if block.level == 1 {
                    visible.insert(block.id)
                }
            }
            if byBlock[block.id] != nil {
                visible.formUnion(headings.map(\.id))
            }
        }
        full = page.blocks.map { block in
            let matches = byBlock[block.id] ?? []
            return ReadingRow(
                block: block,
                marks: matches,
                starts: matches.filter { $0.target?.block == block.id },
            )
        }
        var rows: [ReadingRow] = []
        for row in full {
            if visible.contains(row.id) {
                rows.append(row)
            } else {
                if rows.last?.omitted.isEmpty != false {
                    rows.append(row)
                }
                rows[rows.count - 1].omitted.append(row.id)
            }
        }
        collapsed = rows
    }

    func rows(expanding expanded: Set<String>) -> [ReadingRow] {
        let index = Dictionary(uniqueKeysWithValues: full.map { ($0.id, $0) })
        return collapsed.flatMap { row in
            if !row.omitted.isEmpty,
               expanded.contains(row.id)
            {
                return row.omitted.compactMap { index[$0] }
            }
            return [row]
        }
    }

    func gap(containing block: String) -> String? {
        collapsed.first { $0.omitted.contains(block) }?
            .id
    }
}

@MainActor @Observable
final class ReaderState {
    private(set) var navigationID = UUID()
    let planMap: PlanMap
    let content: ReviewContent
    let marks: [FocusMark]
    let placed: [FocusMark]
    private(set) var projection: PageProjection
    var page: ReviewDocument {
        projection.page
    }

    struct ScrollRequest: Equatable {
        let block: String
        let id = UUID()
    }

    /// SwiftUI publishes visible IDs while the first layout is still measuring.
    /// Keep a requested destination independent of that observation until the
    /// scroll container has real bounds, including on a cold link launch.
    private(set) var scrollRequest: ScrollRequest?
    // A short last section may never reach the top edge. Keep the requested
    // passage for stepping, Back and links until the reviewer scrolls.
    var viewport: String?
    private var requestedBlock: String?
    var top: String? {
        get { requestedBlock ?? viewport }
        set {
            requestedBlock = newValue
            viewport = newValue
        }
    }

    func beganScrolling() {
        requestedBlock = nil
        scrollRequest = nil
    }

    private func requestScroll() {
        scrollRequest = top.map { ScrollRequest(block: $0) }
    }

    var message: String?
    var supplement: ReviewAsset?
    var showingFocus = false
    var selectedMark: String?
    private(set) var focusOnly = false
    private var expanded: [String: Set<String>] = [:]
    private struct ReturnPoint {
        let position: Passage
        let expanded: [String: Set<String>]
        let focusOnly: Bool
    }

    private var previous: [ReturnPoint] = []
    var canReturn: Bool {
        !previous.isEmpty
    }

    var position: Passage {
        Passage(page: page.id, block: top)
    }

    var rows: [ReadingRow] {
        focusOnly ? projection.rows(expanding: expanded[page.id] ?? []) : projection.full
    }

    init(content: ReviewContent, page: ReviewDocument) {
        planMap = PlanMap(content.pages)
        self.content = content
        let marks = content.focus.enumerated().map { FocusMark(
            number: $0.offset + 1,
            item: $0.element,
        ) }
        self.marks = marks
        placed = marks.filter { $0.target != nil }
        projection = PageProjection(page: page, marks: marks)
    }

    /// Folding can replace the top passage with the first block of a long
    /// gap. Restore the original only while the reader remains on that gap.
    private var folded: (gap: Passage, original: String)?

    func toggleFocus() {
        guard !placed.isEmpty else { return }
        let old = top
        focusOnly.toggle()
        if !focusOnly {
            if let folded, position == folded.gap {
                top = folded.original
            }
            folded = nil
        }
        if focusOnly, let old, let gap = projection.gap(containing: old),
           expanded[page.id]?.contains(gap) != true
        {
            top = gap
            folded = (position, old)
        }
        requestScroll()
    }

    func expand(_ gap: String) {
        expanded[page.id, default: []].insert(gap)
        if let folded, folded.gap == position, gap == top {
            top = folded.original
            self.folded = nil
        }
        requestScroll()
    }

    func show(_ target: Passage, remembering: Bool = true) {
        guard let document = content.pages.first(where: { $0.id == target.page }),
              target.block.map({ id in document.blocks.contains { $0.id == id } }) ?? true
        else {
            message = "This passage is missing from the displayed version."
            return
        }
        navigationID = UUID()
        folded = nil
        if remembering, position != target {
            previous.append(ReturnPoint(
                position: position,
                expanded: expanded,
                focusOnly: focusOnly,
            ))
        }
        if document.id != page.id {
            projection = PageProjection(page: document, marks: marks)
        }
        if let block = target.block, let gap = projection.gap(containing: block),
           focusOnly
        {
            expand(gap)
        }
        top = target.block ?? document.blocks.first?.id
        requestScroll()
        selectedMark = nil
    }

    /// A temporary discussion jump can cross pages and unfold a hidden gap.
    /// Restore its scroll identity directly so returning to a gap never opens it.
    func returnFromDiscussion() -> () -> Void {
        let projection = projection, top = top, expanded = expanded, folded = folded
        let focusOnly = focusOnly, previous = previous, selectedMark = selectedMark
        return { [weak self] in
            guard let self else { return }
            navigationID = UUID()
            self.projection = projection
            self.expanded = expanded
            self.focusOnly = focusOnly
            self.folded = folded
            self.previous = previous
            self.selectedMark = selectedMark
            self.top = top
            requestScroll()
        }
    }

    func back() {
        if let last = previous.popLast() {
            show(last.position, remembering: false)
            expanded = last.expanded
            focusOnly = last.focusOnly
            top = last.position.block
            requestScroll()
        }
    }

    func jump(_ mark: FocusMark) {
        guard let target = mark.target else { return }
        show(target)
        selectedMark = mark.id
        showingFocus = false
    }

    func step(_ direction: Int) {
        guard !placed.isEmpty else { return }
        let current = placed.firstIndex { $0.id == selectedMark } ?? (direction > 0 ? -1 : 0)
        jump(placed[(current + direction + placed.count) % placed.count])
    }

    func open(page id: String, section: String?) {
        guard let document = content.pages.first(where: { $0.id == id }) else {
            message = "This page is missing from the displayed version."
            return
        }
        let block = section.flatMap { anchor in document.blocks.first { $0.anchor == anchor }?.id }
        show(Passage(page: id, block: block))
        if section != nil,
           block == nil
        {
            message = "This section is missing. Showing the start of the page."
        }
    }

    /// Match an included logical page after URL resolution. No path from the
    /// document is passed to a filesystem, network loader or external app.
    func follow(_ link: URL) {
        guard let parts = URLComponents(url: link, resolvingAgainstBaseURL: false),
              parts.scheme == nil, parts.host == nil, parts.query == nil,
              !parts.path.hasPrefix("/"), !parts.path.contains("\\")
        else { message = outside; return }
        var components = page.path.split(separator: "/").map(String.init)
        if !parts.path.isEmpty {
            components.removeLast()
            for part in parts.path.split(separator: "/") {
                switch part {
                    case ".": continue
                    case "..":
                        guard !components.isEmpty else { message = outside; return }
                        components.removeLast()
                    default: components.append(String(part))
                }
            }
        }
        let path = components.joined(separator: "/")
        if let asset = content.assets.first(where: { $0.path == path }) {
            if asset.source != nil {
                supplement = asset; return
            }
            message = "This file is included in the review. Open \(asset.path) in the plan’s Git directory to read the original."
            return
        }
        guard let document = content.pages.first(where: { $0.path == path })
        else { message = outside; return }
        open(page: document.id, section: parts.fragment)
    }

    private var outside: String {
        "This link is outside the included pages. Open the original Markdown to follow it."
    }

    func restore(_ previous: ReaderState) {
        if content.digest == previous.content.digest {
            show(previous.position, remembering: false)
            return
        }
        guard let page = content.pages.first(where: { $0.id == previous.page.id }) else {
            message = "The previous page is missing from this draft."
            return
        }
        guard let id = previous.top,
              let old = previous.page.blocks.first(where: { $0.id == id })
        else {
            show(Passage(page: page.id, block: nil), remembering: false)
            return
        }
        let matches = page.blocks.filter { $0.kind == old.kind && $0.source == old.source }
        let same = matches.count == 1 ? matches.first : nil
        show(Passage(page: page.id, block: same?.id), remembering: false)
        if same ==
            nil
        {
            message = "The previous passage changed or moved. Showing the start of the page."
        }
    }
}
