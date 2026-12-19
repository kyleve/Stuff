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
    private var input = PullScrollInput()
    private var pass = ScrollPass()
    private let syntaxLoads = VisibleSyntax()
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
        view.beforeResize = { [weak self] in
            self?.resizeAnchor = self?.anchor
            self?.resetPass()
        }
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

    private var visible: Bool {
        environment.reviewActive && environment.isEnabled
    }

    func update(_ document: PullDocumentRows, environment: EnvironmentValues) {
        let wasVisible = visible
        self.document = document
        self.environment = environment
        updateBarHeight(document.barHeight)
        guard visible else {
            // Keep any pending row edits and the resize anchor for the first
            // visible layout. A scroll through a file must start over.
            if wasVisible {
                resetPass()
                cancelLoads()
            }
            return
        }
        let next = PullCellAppearance(environment)
        if appearance != next {
            appearance = next
            appearanceVersion &+= 1
            refreshAppearance = true
        }
        schedule()
    }

    private func updateBarHeight(_ height: CGFloat) {
        guard let view, view.contentInset.bottom != height else { return }

        // UIKit can report inset changes as scrolling during an active pan.
        // Don't let a geometry adjustment finish a file on the reader's behalf.
        resetPass()
        let offset = view.contentOffset
        let atEnd = offset.y > -view.adjustedContentInset
            .top && abs(view.bottomOffset - offset.y) <= 1
        view.contentInset.bottom = height
        guard view.bounds.height > 0, !view.isDragging, !view.isDecelerating else { return }

        // Keep the last line clear of the new controls when resting at the end.
        // Elsewhere preserve the reading position up to the new scroll limit.
        let y = atEnd ? view.bottomOffset : min(
            view.bottomOffset,
            max(-view.adjustedContentInset.top, offset.y),
        )
        if y != view.contentOffset.y {
            view.setContentOffset(CGPoint(x: offset.x, y: y), animated: false)
        }
    }

    private func cancelLoads() {
        syntaxLoads.cancel()
        for load in visibleLoads.values {
            load.task.cancel()
        }
        visibleLoads.removeAll()
    }

    func stop() {
        stopped = true
        cancelLoads()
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
        guard visible, !stopped, !scheduled else { return }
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
                .environment(\.reviewSyntax, environment.reviewSyntax)
                .environment(\.dynamicTypeSize, environment.dynamicTypeSize)
                .environment(\.layoutDirection, environment.layoutDirection)
                .environment(\.colorScheme, environment.colorScheme)
                .environment(\.locale, environment.locale)
                .environment(\.localProgress, environment.localProgress)
                .environment(\.progressCommands, environment.progressCommands)
                .environment(\.libraryNavigation, environment.libraryNavigation)
                .environment(\.reviewShelf, environment.reviewShelf)
        }.margins(.all, 0)
    }

    private func resetPass() {
        input = PullScrollInput()
        pass = ScrollPass()
    }

    func scrollViewShouldScrollToTop(_: UIScrollView) -> Bool {
        userScroll()
        resetPass()
        return true
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if !adjusting {
            let pan = scrollView.panGestureRecognizer
            input.moved(
                to: scrollView.contentOffset.y,
                panning: pan.state == .began || pan.state == .changed,
                coasting: scrollView.isDecelerating,
                speed: pan.velocity(in: scrollView).y,
                height: scrollView.bounds.inset(by: scrollView.adjustedContentInset).height,
            )
        }
        schedule()
    }

    private func userScroll() {
        if let view, view.panGestureRecognizer.state == .began {
            // The indicator can be dragged slowly, too. Exclude gestures
            // starting in its edge strip even if UIKit also reports a pan.
            let pan = view.panGestureRecognizer
            let x = pan.location(in: view).x - view.bounds.minX - pan.translation(in: view).x
            let edge = view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? x : view.bounds
                .width - x
            input.begin(nearIndicator: edge < 24)
            // UIKit can deliver the first offset before our pan target.
            // Sample it again now that the gesture's origin is known.
            scrollViewDidScroll(view)
        } else {
            // Keyboard navigation and accessibility paging still move the
            // bookmark, without conferring a file decision.
            resetPass()
        }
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
        guard visible, let view, view.bounds.width > 0, view.bounds.height > 0,
              !adjusting else { return }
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
        if reader.scroll != nil || reader.awaitingLink || reader.only || environment
            .scrollReview == nil
        {
            resetPass()
        } else if let section = pass.section, changed.contains(section - 1) {
            pass = ScrollPass()
        }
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
            if path.section == 0 {
                scrollToSummary(in: view, fraction: request.descriptionFraction)
            } else {
                view.scrollToItem(
                    at: path,
                    at: alignment == .top ? .top : .centeredVertically,
                    animated: false,
                )
                view.layoutIfNeeded()
            }
            moved = request
        }
        let visible = visibleAttributes(in: view)
        publish(visible, in: view)
        if let review = environment.scrollReview, !reader.awaitingLink, reader.scroll == nil,
           !reader.only
        {
            let motion = input.consume(at: view.contentOffset.y)
            let rect = view.bounds.inset(by: view.adjustedContentInset)
            reviewScroll(visible, viewport: rect, motion: motion, review: review, now: .now)
        }
        if let moved {
            reader.scrolled(moved)
        }
        updateLoads(visible)
    }

    private func scrollToSummary(in view: UICollectionView, fraction: Double = 0) {
        // Bring an offscreen summary on screen before measuring its actual height.
        view.setContentOffset(
            CGPoint(x: view.contentOffset.x, y: -view.adjustedContentInset.top),
            animated: false,
        )
        view.layoutIfNeeded()
        guard fraction > 0,
              let frame = view.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))?.frame
        else { return }
        let inset = view.adjustedContentInset
        let y = frame.minY + min(frame.height - 1, fraction * frame.height) - inset.top
        view.setContentOffset(
            CGPoint(x: view.contentOffset.x, y: max(-inset.top, min(y, view.bottomOffset))),
            animated: false,
        )
        view.layoutIfNeeded()
    }

    private func updateLoads(_ visible: [UICollectionViewLayoutAttributes]) {
        let reader = document.reader
        var needed = Set<String>()
        var reading = IndexSet()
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
                        case .line:
                            reading.insert(path.section - 1)
                            continue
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
        syntaxLoads.update(reading, reader: reader, syntax: environment.reviewSyntax)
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
        reader.remainingLeadingHeight = first.map { $0.frame.maxY - top } ?? .infinity
        for id in displayed.keys where next[id] == nil {
            reader.recordVisibility(.outside, of: id)
        }
        for (id, state) in next where state != .leading && displayed[id] != state {
            reader.recordVisibility(state, of: id)
        }
        if let first {
            let id = position(first.indexPath)
            if id.file.isEmpty, reader.map.hasDescription {
                reader.recordDescriptionPosition((top - first.frame.minY) / max(
                    first.frame.height,
                    1,
                ))
            }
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
        guard let row = entries.firstIndex(where: { $0.represents(position) }) else { return nil }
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
            let y = min(view.bottomOffset, max(top, frame.minY - saved.distanceFromTop + top))
            guard abs(y - view.contentOffset.y) > 0.5 else { return }
            view.setContentOffset(CGPoint(x: view.contentOffset.x, y: y), animated: false)
            view.layoutIfNeeded()
        }
    }
}

extension PullCollection {
    /// Use the same settled layout as the blue position marker. Each sample
    /// inspects just the leading file and the cells already in the viewport.
    func reviewScroll(
        _ visible: [UICollectionViewLayoutAttributes],
        viewport: CGRect,
        motion: PullScrollInput.Motion,
        review: ScrollReview,
        now: ContinuousClock.Instant,
    ) {
        guard let first = visible.first(where: {
            $0.indexPath.section > 0 && $0.frame.maxY > viewport.minY + 0.5
        }) else {
            pass = ScrollPass()
            return
        }
        let path = first.indexPath
        let index = path.section - 1
        let section = document.reader.sections[index]
        let entries = groups[index]
        let start: Bool = switch entries[path.item].kind {
            case .header, .status: true
            case let .line(row): row.ordinal == 0 && first.frame.minY >= viewport.minY - 0.5
            case let .block(block):
                section.document?.page.blocks.first?.id == block.id && first.frame.minY >= viewport
                    .minY - 0.5
            case .image: first.frame.minY >= viewport.minY - 0.5
            case .archiveHistory, .documentStatus: false
        }
        let candidate: ScrollPass.File? = if document.reader.canReviewByScrolling(section),
                                             let target = review.target(section.id)
        {
            .init(section: path.section, version: sectionVersions[index], target: target)
        } else {
            nil
        }
        let ready = !document.reader.readsDocument(section.id) || section.pendingFigures.isEmpty
        let end = ready ? visible.last {
            $0.indexPath.section == path.section && $0.indexPath.item == entries.count - 1
        }?.frame.maxY : nil
        if let target = pass.update(
            file: candidate,
            leadingSection: path.section,
            atStart: start,
            visibleEnd: end,
            top: viewport.minY,
            height: viewport.height,
            motion: motion,
            now: now,
        ), review.target(target.fileID) == target {
            review.save(target)
        }
    }
}

extension UICollectionView {
    fileprivate var bottomOffset: CGFloat {
        max(
            -adjustedContentInset.top,
            contentSize.height - bounds.height + adjustedContentInset.bottom,
        )
    }
}
