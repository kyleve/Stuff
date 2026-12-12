import BroadwayUI
import MrReviewAPI
import Observation
import SwiftUI
import UIKit

@MainActor
final class PullCollection: NSObject, UICollectionViewDataSource, UICollectionViewDelegate {
    struct Location {
        let row: PullPosition
        let distanceFromTop: CGFloat
    }

    private(set) var document: PullDocumentRows
    private(set) weak var view: PullCollectionView?
    private(set) var groups: [[PullReader.Entry]]
    private(set) var environment = EnvironmentValues()
    private var appearance: PullCellAppearance?
    private var appearanceVersion = 0
    private var sectionVersions: [Int]
    private var dirty = IndexSet()
    private var loadingChanged = IndexSet()
    private var scheduled = false
    private var refreshAppearance = false
    private var displayed = [PullPosition: PullReader.Visibility]()
    private var anchor: Location?
    private var resizeAnchor: Location?
    private var opening = true
    private var firstPatchAtSummary = false
    private var adjusting = false
    private var stopped = false
    private var visibleLoads = [String: PatchLoad]()
    private let reuseID = "Review row"
    private struct PatchLoad {
        let request: UUID?
        let task: Task<Void, Never>
    }

    init(_ document: PullDocumentRows) {
        self.document = document
        groups = document.reader.sections.map(\.entries)
        sectionVersions = Array(repeating: 0, count: groups.count)
    }

    func attach(_ view: PullCollectionView, environment: EnvironmentValues) {
        self.view = view
        self.environment = environment
        appearance = PullCellAppearance(environment)
        view.register(Cell.self, forCellWithReuseIdentifier: reuseID)
        view.dataSource = self
        view.delegate = self
        view.afterLayout = { [weak self] in self?.schedule() }
        view.beforeResize = { [weak self] in self?.resizeAnchor = self?.anchor }
        view.interaction = { [weak self] in self?.userScroll() }
        for index in groups.indices {
            observe(index)
            observeLoading(index)
        }
        schedule()
    }

    private func observe(_ index: Int) {
        // The UIKit data source must keep serving the old row counts until its
        // matching reload. Coalesce synchronous model writes after they finish.
        let section = document.reader.sections[index]
        groups[index] = withObservationTracking { section.entries } onChange: { [weak self] in
            MainActor.assumeIsolated {
                self?.dirty.insert(index)
                self?.schedule()
            }
        }
    }

    private func observeLoading(_ index: Int) {
        // Asking for more context can leave the status row exactly the same
        // size. Start the read even when no new layout pass is due.
        let section = document.reader.sections[index]
        withObservationTracking {
            _ = section.request
            _ = section.issue
        } onChange: { [weak self] in
            MainActor.assumeIsolated {
                self?.loadingChanged.insert(index)
                self?.schedule()
            }
        }
    }

    func update(_ document: PullDocumentRows, environment: EnvironmentValues) {
        self.document = document
        self.environment = environment
        let next = PullCellAppearance(environment)
        if appearance != next {
            appearance = next
            appearanceVersion &+= 1
            refreshAppearance = true
        }
        schedule()
    }

    func stop() {
        stopped = true
        for load in visibleLoads.values {
            load.task.cancel()
        }
        visibleLoads.removeAll()
        for id in displayed.keys {
            document.reader.recordVisibility(.outside, of: id)
        }
        displayed.removeAll()
        view?.delegate = nil
        view?.dataSource = nil
        view?.afterLayout = nil
        view?.beforeResize = nil
        view?.interaction = nil
    }

    private func schedule() {
        guard !stopped, !scheduled else { return }
        scheduled = true
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            MainActor.assumeIsolated {
                self?.runScheduled()
            }
        }
    }

    private func runScheduled() {
        guard !stopped else { return }
        scheduled = false
        synchronize()
    }

    func numberOfSections(in _: UICollectionView) -> Int {
        1 + groups.count
    }

    func collectionView(_: UICollectionView, numberOfItemsInSection index: Int) -> Int {
        index == 0 ? 1 : groups[index - 1].count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt path: IndexPath,
    ) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: reuseID, for: path)
        configure(cell, at: path)
        return cell
    }

    struct ContentVersion: Equatable {
        let row: PullPosition
        let file: Int
        let appearance: Int
    }

    final class Cell: UICollectionViewCell {
        fileprivate(set) var version: ContentVersion?
    }

    func collectionView(
        _: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt path: IndexPath,
    ) {
        // UIKit may prepare a cell before it reaches the viewport. Its file
        // can change while the prepared cell is outside the visible reload.
        configure(cell, at: path)
    }

    private func configure(_ cell: UICollectionViewCell, at path: IndexPath) {
        guard let cell = cell as? Cell else { return }
        let version = ContentVersion(
            row: position(path),
            file: path.section == 0 ? 0 : sectionVersions[path.section - 1],
            appearance: appearanceVersion,
        )
        guard cell.version != version else { return }
        cell.version = version
        let entry = path.section == 0 ? nil : groups[path.section - 1][path.item]
        cell.contentConfiguration = UIHostingConfiguration { [document, environment] in
            PullCellContent(reader: document.reader, entry: entry, image: document.image)
                // Each hosting configuration owns its accessibility and
                // presentation tree. Forward the reader's dependencies while
                // leaving the hosting cell's system environment intact.
                .environment(\.bContext, environment.bContext)
                .environment(\.dynamicTypeSize, environment.dynamicTypeSize)
                .environment(\.layoutDirection, environment.layoutDirection)
                .environment(\.colorScheme, environment.colorScheme)
                .environment(\.locale, environment.locale)
                .environment(\.localProgress, environment.localProgress)
                .environment(\.progressCommands, environment.progressCommands)
                .environment(\.libraryNavigation, environment.libraryNavigation)
        }.margins(.all, 0)
    }

    func scrollViewDidScroll(_: UIScrollView) {
        schedule()
    }

    private func userScroll() {
        opening = false
        firstPatchAtSummary = false
        resizeAnchor = nil
        environment.cancelPullMovement?()
        document.reader.changeRequest = nil
        document.reader.leaveLinkedPosition()
        environment.progressCommands?.model.cancelMovement()
        environment.progressCommands?.model.position.moved = true
    }

    func synchronize() {
        guard let view, view.bounds.width > 0, view.bounds.height > 0, !adjusting else { return }
        adjusting = true
        defer { adjusting = false }
        let reader = document.reader
        if reader.scroll != nil || reader.target != nil {
            opening = false
            firstPatchAtSummary = false
        } else if opening, view.window != nil {
            // The collection initially sizes its summary and status rows from
            // estimates. Establish the top before the first patch adds rows.
            opening = false
            firstPatchAtSummary = reader.sections.first?.patch == nil
            view.layoutIfNeeded()
            scrollToSummary(in: view)
        }
        let loading = loadingChanged
        loadingChanged = []
        for index in loading {
            observeLoading(index)
        }
        let changed = dirty
        dirty = []
        let restyle = refreshAppearance
        refreshAppearance = false

        if !changed.isEmpty || restyle {
            let position = location(view)
            let keepSummary = firstPatchAtSummary && changed.contains(0) && reader.sections.first?
                .patch != nil
            if keepSummary {
                firstPatchAtSummary = false
            }
            let atStart = keepSummary || view.contentOffset.y <= -view.adjustedContentInset.top + 1
            var resizedSections = IndexSet()
            for index in changed {
                let count = groups[index].count
                observe(index)
                sectionVersions[index] &+= 1
                if count != groups[index].count {
                    resizedSections.insert(index + 1)
                }
            }
            UIView.performWithoutAnimation {
                if !resizedSections.isEmpty {
                    view.reloadSections(resizedSections)
                }
                let visible = view.indexPathsForVisibleItems.filter { path in
                    !resizedSections
                        .contains(path.section) &&
                        (restyle || (path.section > 0 && changed.contains(path.section - 1)))
                }
                if !visible.isEmpty {
                    view.reconfigureItems(at: visible)
                }
                if reader.scroll == nil {
                    view.layoutIfNeeded()
                    if atStart {
                        scrollToSummary(in: view)
                    } else if let position {
                        restore(position, in: view)
                    }
                }
            }
        }
        if let resizeAnchor {
            self.resizeAnchor = nil
            if reader.scroll == nil {
                restore(resizeAnchor, in: view)
            }
        }
        var moved: PullReader.Scroll?
        if reader.jumpPatch == nil, let request = reader.scroll,
           let path = indexPath(request.position),
           let alignment = reader.nextAlignment(for: request)
        {
            view.scrollToItem(
                at: path,
                at: alignment == .top ? .top : .centeredVertically,
                animated: false,
            )
            view.layoutIfNeeded()
            moved = request
        }
        let visible = visibleAttributes(in: view)
        publish(visible, in: view)
        if let moved {
            reader.scrolled(moved)
        }
        updateLoads(visible)
    }

    private func scrollToSummary(in view: UICollectionView) {
        view.setContentOffset(
            CGPoint(x: view.contentOffset.x, y: -view.adjustedContentInset.top),
            animated: false,
        )
        view.layoutIfNeeded()
    }

    private func updateLoads(_ visible: [UICollectionViewLayoutAttributes]) {
        let reader = document.reader
        var needed = Set<String>()
        if reader.scroll == nil, reader.jumpPatch == nil {
            for item in visible {
                let path = item.indexPath
                let section: PullFileSection
                if path.section == 0 {
                    // A long PR description can fill the screen. Warm the
                    // first text file before its header crosses the viewport.
                    guard let first = reader.sections.first, first.patch == nil else { continue }
                    section = first
                } else {
                    section = reader.sections[path.section - 1]
                    switch groups[path.section - 1][path.item].kind {
                        case .header where section.patch == nil, .status: break
                        default: continue
                    }
                }
                if !section.file.isImage, !reader.isHidden(section.id),
                   !reader.hidesArchive(section.id), !reader.readsDocument(section.id),
                   section.issue == nil,
                   section.patch == nil || section.request != nil
                {
                    needed.insert(section.id)
                }
            }
        }
        // Initial layout can briefly expose several empty file headers. If
        // the first patch alone has more edits than rows on screen, wait for
        // its layout before preparing work the reader may never scroll to.
        if firstPatchAtSummary, let first = reader.sections.first?.file,
           needed.contains(first.id),
           max(first.additions ?? 0, first.deletions ?? 0) > visible.count
        {
            needed = [first.id]
        }
        for (file, load) in visibleLoads
            where !needed.contains(file) || reader.section(file)?.request != load.request
        {
            load.task.cancel()
            visibleLoads[file] = nil
        }
        for file in needed where visibleLoads[file] == nil {
            let token = reader.section(file)?.request
            let patch = document.patch
            let task = Task { [weak self] in
                await reader.load(file) { try await patch(file, $0) }
                guard !Task.isCancelled, let self else { return }
                visibleLoads[file] = nil
                schedule()
            }
            visibleLoads[file] = .init(request: token, task: task)
        }
    }

    private func publish(_ visible: [UICollectionViewLayoutAttributes], in view: UICollectionView) {
        let top = view.contentOffset.y + view.adjustedContentInset.top
        let first = visible.first { $0.frame.maxY > top + 0.5 }
        var next = [PullPosition: PullReader.Visibility]()
        for item in visible {
            next[position(item.indexPath)] = .visible
        }
        if let first {
            next[position(first.indexPath)] = .leading
        }
        let reader = document.reader
        for id in displayed.keys where next[id] == nil {
            reader.recordVisibility(.outside, of: id)
        }
        for (id, state) in next where state != .leading && displayed[id] != state {
            reader.recordVisibility(state, of: id)
        }
        if let first {
            let id = position(first.indexPath)
            if displayed[id] != .leading {
                reader.recordVisibility(.leading, of: id)
            }
            anchor = .init(row: id, distanceFromTop: first.frame.minY - top)
        }
        displayed = next
    }
}

extension PullCollection {
    private func position(_ path: IndexPath) -> PullPosition {
        path.section == 0 ? PullPosition(file: "") : groups[path.section - 1][path.item].id
    }

    private func indexPath(_ position: PullPosition) -> IndexPath? {
        if position.file.isEmpty {
            return IndexPath(item: 0, section: 0)
        }
        guard let section = document.reader.indices[position.file] else { return nil }
        let entries = groups[section]
        // Loaded changes end with the projected rows. A link deep inside a
        // large patch should cost the same as jumping to the first edit.
        if let projection = document.reader.sections[section].projection,
           let row = projection.byID[position]
        {
            let index = entries.count - projection.rows.count + row
            if entries.indices.contains(index), entries[index].id == position {
                return IndexPath(item: index, section: section + 1)
            }
        }
        guard let row = entries.firstIndex(where: { $0.id == position }) else { return nil }
        return IndexPath(item: row, section: section + 1)
    }

    private func visibleAttributes(in view: UICollectionView)
        -> [UICollectionViewLayoutAttributes]
    {
        let rect = view.bounds.inset(by: view.adjustedContentInset)
        return (view.collectionViewLayout.layoutAttributesForElements(in: rect) ?? []).filter {
            $0.representedElementCategory == .cell && $0.frame.height > 0 && $0.frame
                .intersects(rect)
        }.sorted { $0.frame.minY < $1.frame.minY }
    }

    private func location(_ view: UICollectionView) -> Location? {
        guard let first = visibleAttributes(in: view).first else { return nil }
        return Location(
            row: position(first.indexPath),
            distanceFromTop: first.frame.minY - view.contentOffset.y - view.adjustedContentInset
                .top,
        )
    }

    private func restore(_ saved: Location, in view: UICollectionView) {
        let path = indexPath(saved.row) ?? indexPath(.init(file: saved.row.file))
        guard let path else { return }
        // Replacing a long section above the viewport first yields estimated
        // positions. Moving to the estimate measures the new cells. Recheck
        // within this same layout transaction, never after another gesture.
        for _ in 0 ..< 3 {
            guard let frame = view.collectionViewLayout.layoutAttributesForItem(at: path)?.frame
            else { return }
            let top = -view.adjustedContentInset.top
            let bottom = max(
                top,
                view.contentSize.height - view.bounds.height + view.adjustedContentInset.bottom,
            )
            let y = min(bottom, max(top, frame.minY - saved.distanceFromTop + top))
            guard abs(y - view.contentOffset.y) > 0.5 else { return }
            view.setContentOffset(CGPoint(x: view.contentOffset.x, y: y), animated: false)
            view.layoutIfNeeded()
        }
    }
}
