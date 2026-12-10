import Foundation
import MrReviewAPI
import Observation

@MainActor @Observable
final class PullReader {
    private(set) var navigationID = UUID()
    private(set) var review: PullReview
    let rules: PullRuleService?
    let code: CodeReader?
    var linkedThread: PullDestination?
    var rulesEnabled = true
    var lastRuleRefresh: UUID?
    var showEverything = false
    var returnPosition: PullPosition?
    var decisions = [String: PullRuleResult]()
    var ruleFailures = [String: String]()
    @ObservationIgnored var reads = [String: UUID]()
    var saving = Set<String>()
    var overrideFailure: String?
    var explaining: PullRuleTarget?
    var previewing = false
    let map: ReviewMap<String>
    let indices: [String: Int]
    private(set) var focus: [String: [PullFocus]]
    struct Entry: Identifiable {
        enum Kind {
            case header
            case checking
            case image
            case status
            case line(PullRow)
        }

        let id: PullPosition
        let file: PullFile
        let kind: Kind
    }

    private(set) var entries: [Entry] = []
    private(set) var prose = [String: PullProse]()
    private var sourceFiles = Set<String>()

    func showsProse(_ file: String) -> Bool {
        prose[file] != nil && !sourceFiles.contains(file)
    }

    func toggleSource(_ file: String) {
        if !sourceFiles.insert(file).inserted {
            sourceFiles.remove(file)
        }
    }

    private(set) var patches: [String: PullPatch] = [:]
    private(set) var projections: [String: PullProjection] = [:]
    private(set) var errors: [String: String] = [:]
    private(set) var contexts: [String: Int] = [:]
    private(set) var requests: [String: UUID] = [:]
    private(set) var expanded: Set<String> = []
    private var collapsed = Set<String>()
    private var revealed = [String: Set<PullPosition>]()
    private(set) var only = false
    private(set) var split = false
    private(set) var target: PullDestination?
    private var waiting = false

    var awaitingLink: Bool {
        (linkedThread != nil || waiting || scroll != nil) && warning == nil && !missedPosition
    }

    /// Loading a distant patch or thread may finish after a manual scroll.
    /// Keep its highlight but retire the automatic jump.
    func leaveLinkedPosition() {
        linkedThread = nil
        waiting = false
        scroll = nil
        requestedJump = nil
        top = leadingRow ?? top
    }

    // A split row can pair an addition with a deletion. Remember which
    // coordinate entered it until the reader actually moves elsewhere.
    private var splitOrigin: PullPosition?
    private var pairedRow: PullPosition?

    // Links and bookmarks need the exact line. The file list and progress
    // controls only need an update when the reader crosses a file boundary.
    private(set) var topFile: String?
    var top: PullPosition? {
        didSet {
            if oldValue?.file != top?.file {
                topFile = top?.file
            }
        }
    }

    private enum ScrollState {
        case idle
        case moving(Scroll)
        case missed
    }

    private var scrollState = ScrollState.idle
    var scroll: Scroll? {
        get {
            guard case let .moving(request) = scrollState else { return nil }
            return request
        }
        set {
            if newValue != nil {
                requestedJump = nil
                patchNavigation = nil
            }
            scrollState = newValue.map(ScrollState.moving) ?? .idle
        }
    }

    struct PatchRequest: Equatable {
        let file: String
        let request: UUID?
    }

    var jumpPatch: PatchRequest? {
        // A line outside the first patch needs a second read with more context.
        // Its status row may be offscreen until that very line is available.
        let destination = waiting ? target?.fileID : scroll?.position.file
        guard let file = destination, let index = indices[file],
              !review.diff.files[index].isImage, !isHidden(file),
              patches[file] == nil || requests[file] != nil, errors[file] == nil else { return nil }
        return PatchRequest(file: file, request: requests[file])
    }

    var missedPosition: Bool {
        if case .missed = scrollState {
            true
        } else {
            false
        }
    }

    // A failed move leaves the previous target selected. Only a warning about
    // that target can offer its exact GitHub source as a fallback.
    var moveFailure: String?
    var warning: String?

    // The last file may be too short to put a requested line at the leading
    // edge. Keep that line as the reading position only while it is visible.
    // Publish just the effective position, never every row crossing the viewport.
    @ObservationIgnored private var requestedJump: Scroll?
    @ObservationIgnored private var patchNavigation: UUID?
    @ObservationIgnored private var leadingRow: PullPosition?
    @ObservationIgnored private var visibleRows = Set<PullPosition>()

    let sidebarNames: SidebarFileNames
    @ObservationIgnored private var publicationPending = false
    private var firstHeaderVisible = false

    var summaryFile: String? {
        guard topFile == "", firstHeaderVisible, linkedThread == nil, !waiting,
              scroll == nil else { return nil }
        return review.diff.files.first?.id
    }

    enum Visibility {
        case outside
        case visible
        case leading
    }

    /// Catalyst can report hundreds of intermediate rows during one layout.
    /// Changing the selected file inside that callback lays out the list and
    /// reader again before the main thread can handle another event. Accumulate
    /// geometry privately and publish just the final viewport after layout.
    func recordVisibility(_ visibility: Visibility, of row: PullPosition) {
        if visibility == .outside {
            visibleRows.remove(row)
        } else {
            visibleRows.insert(row)
        }
        if visibility == .leading {
            leadingRow = row
        } else if leadingRow == row {
            leadingRow = nil
        }
        guard !publicationPending else { return }
        publicationPending = true
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            MainActor.assumeIsolated { self?.publishViewport() }
        }
    }

    func publishViewport() {
        guard publicationPending else { return }
        publicationPending = false
        if let first = review.diff.files.first {
            firstHeaderVisible = visibleRows.contains(PullPosition(file: first.id))
        }
        updatePosition()
    }

    /// Page Up and accessibility can move the viewport without a drag.
    /// A layout pass alone cannot tell us that movement was intentional.
    func userPositionedViewport() {
        patchNavigation = nil
        if scroll == nil {
            requestedJump = nil
        }
    }

    func shows(_ anchor: CodeAnchor) -> Bool {
        let file = anchor.target.fileID
        guard !isHidden(file) else { return false }
        guard let first = anchor.lines?.lowerBound else {
            return visibleRows.contains { $0.file == file }
        }
        guard let projection = projections[file] else { return false }
        return visibleRows.contains { position in
            guard let index = projection.byID[position] else { return false }
            let row = projection.rows[index]
            return row.omitted == 0 && row.intersects(anchor.side, first ... first)
        }
    }

    func nextAlignment(for request: Scroll) -> Scroll.Alignment? {
        guard scroll === request else { return nil }
        // A distant lazy jump can miss while SwiftUI measures nearby rows.
        // Give the estimate a few corrections, then stop layout changes from
        // driving an endless series of jumps to an unreachable row.
        let maximumAttempts = 6
        guard request.attempts < maximumAttempts else {
            // Only this layout request failed. A pending thread or patch
            // can still supply a more precise destination.
            scrollState = .missed
            requestedJump = nil
            top = leadingRow ?? top
            return nil
        }
        request.attempts += 1
        return request.attempts == 1 || request.position.line == nil ? .top : .center
    }

    func scrolled(_ request: Scroll) {
        guard scroll?.id == request.id else { return }
        requestedJump = request
        if !publicationPending {
            updatePosition()
        }
    }

    private func updatePosition() {
        let visibleTarget = requestedJump
            .flatMap { visibleRows.contains($0.position) ? $0.position : nil }
        // A scroll request can precede layout of a newly loaded patch. Only
        // retire it when that row reaches the viewport, even at the bottom.
        if let requestedJump, visibleTarget != nil, scroll === requestedJump {
            scroll = nil
        } else if scroll == nil, visibleTarget == nil, let requestedJump,
                  patchNavigation == navigationID, let leadingRow,
                  let destination = indices[requestedJump.position.file],
                  (indices[leadingRow.file] ?? -1) < destination,
                  entries.contains(where: { $0.id == requestedJump.position })
        {
            // A neighboring patch can expand above a header after it first
            // arrives. Reuse the same bounded request if layout pushed us
            // into an earlier file. Manual scrolling releases the request.
            scroll = requestedJump
        }
        let next = visibleTarget ?? leadingRow
        if top != next {
            top = next
        }
    }

    var changeRequest: UUID?
    var focusOpen = false
    var splitPreferred = false

    @MainActor final class Scroll: Identifiable {
        enum Alignment {
            case top
            case center
        }

        let id = UUID()
        let position: PullPosition
        fileprivate var attempts = 0

        init(position: PullPosition) {
            self.position = position
        }
    }

    private struct Return {
        let position: PullPosition?
        let only: Bool
        let collapsed: Set<String>
        let expanded: Set<String>
        let revealed: [String: Set<PullPosition>]
        let target: PullDestination?
    }

    private var history: [Return] = []
    var canGoBack: Bool {
        !history.isEmpty
    }

    init(
        _ review: PullReview,
        pinned: PullDestination? = nil,
        rules: PullRuleService? = nil,
        discussion: CodeService? = nil,
    ) {
        linkedThread = pinned?.threadID == nil ? nil : pinned
        code = discussion.map { CodeReader(review, service: $0) }
        self.rules = rules
        self.review = review
        let files = review.diff.files
        sidebarNames = SidebarFileNames(paths: files.map(\.path))
        indices = Dictionary(uniqueKeysWithValues: files.enumerated().map { (
            $0.element.id,
            $0.offset,
        ) })
        focus = Dictionary(grouping: review.focus.filter { $0.fileID != nil }, by: { $0.fileID! })
        map = ReviewMap(files.map { file in
            .init(
                id: file.id,
                title: file.path,
                group: file.id,
                weight: min(file.additions ?? 0, Int.max / 2) + min(
                    file.deletions ?? 0,
                    Int.max / 2,
                ),
            )
        })
        compose()
        if let pinned, pinned.fileID != nil {
            go(pinned, remember: false)
        }
    }

    /// The service closures address an immutable comparison. Refresh mutable
    /// metadata in place so an editor, selection or pending jump survives.
    func update(_ next: PullReview) -> Bool {
        guard next.repository == review.repository,
              next.metadata.summary.id == review.metadata.summary.id,
              next.diff == review.diff else { return false }
        let changed = next.focus != review.focus
        review = next
        code?.review = next
        if changed {
            focus = Dictionary(grouping: next.focus.filter { $0.fileID != nil }, by: { $0.fileID! })
            rebuildRules()
        }
        return true
    }

    var nextPatch: String? {
        // A jump can cross hundreds of files. Wait for the visible text
        // before speculating and never request full images in the background.
        let files = review.diff.files
        guard scroll == nil, files.indices.contains(current + 1),
              patches[files[current].id] != nil || files[current]
                  .isImage || isHidden(files[current].id)
        else { return nil }
        let next = files[current + 1]
        guard !next.isImage, !isHidden(next.id), patches[next.id] == nil else { return nil }
        return next.id
    }

    var current: Int {
        topFile.flatMap { indices[$0] } ?? 0
    }

    var currentRow: PullRow? {
        guard let top, let projection = projections[top.file],
              let i = projection.byID[top] else { return nil }
        return projection.rows[i]
    }

    var fraction: Double {
        guard let row = currentRow, let projection = projections[row.file] else { return 0 }
        // A split row can represent two positions in the original patch.
        // Preserve the addition when that side brought the reader here.
        if row.id == pairedRow, splitOrigin?.side == .new, splitOrigin?.line == row.after?.new,
           let pairedIndex = row.pairedIndex
        {
            return Double(pairedIndex) / Double(projection.total)
        }
        return Double(row.patchIndex) / Double(projection.total)
    }

    func changeLabel(_ index: Int, fraction: Double?) -> String? {
        guard map.stops.indices.contains(index),
              let projection = projections[map.stops[index].id] else { return nil }
        let hunk: Int? = if let fraction {
            projection.changes.change(at: fraction)?.hunk
        } else {
            current == index ? currentRow?.hunk : nil
        }
        guard let hunk, hunk > 0 else { return nil }
        return "Change \(hunk)/\(projection.hunks)"
    }

    func changeTicks(_ index: Int) -> [Double] {
        guard map.stops.indices.contains(index),
              let projection = projections[map.stops[index].id] else { return [] }
        return projection.changes.dropFirst().map(\.start)
    }

    func source(_ file: PullFile, side: PullSide, lines: ClosedRange<Int>? = nil) -> URL? {
        guard let blob = file[side], Data(blob.path.utf8) == blob.rawPath,
              !blob.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "github.com"
        let commit = side == .old ? review.diff.mergeBase : review.diff.head
        parts.path = "/\(review.repository.name)/blob/\(commit)/\(blob.path)"
        if let lines {
            parts.fragment = "L\(lines.lowerBound)-L\(lines.upperBound)"
        }
        return parts.url
    }

    func destination(
        _ file: String? = nil,
        side: PullSide? = nil,
        lines: ClosedRange<Int>? = nil,
    ) -> PullDestination {
        .init(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: file,
            side: side,
            lines: lines,
        )
    }

    func go(_ next: PullDestination, remember: Bool = true) {
        guard let file = next.fileID, indices[file] != nil else {
            moveFailure = "This file is missing from the selected comparison."
            return
        }
        navigationID = UUID()
        if remember {
            linkedThread = nil
            history.append(Return(
                position: top,
                only: only,
                collapsed: collapsed,
                expanded: expanded,
                revealed: revealed,
                target: target,
            ))
        }
        let wasHidden = isHidden(file)
        let wasExpanded = expanded.contains(file)
        if collapsed.contains(file) {
            collapsed.remove(file)
        }
        let previous = target
        focusOpen = false
        moveFailure = nil
        warning = nil
        target = next
        waiting = next.lines != nil
        if next.lines == nil, !wasExpanded, only || classification(file)?.level == .unimportant {
            expanded.insert(file)
        }
        scroll = Scroll(position: .init(file: file))
        // Following a file header normally changes only the reading position.
        // Replacing every entry makes SwiftUI reconcile the whole diff. Rebuild
        // only when a line highlight or a fold can change the displayed rows.
        guard previous?.lines != nil || next.lines != nil || wasHidden ||
            wasExpanded != expanded.contains(file) || previous?.fileID.map(isHidden) == true
        else { return }
        if let previous = previous?.fileID, previous != file {
            project(previous)
        }
        project(file)
        compose()
    }

    func back() {
        guard let saved = history.popLast() else { return }
        navigationID = UUID()
        linkedThread = nil
        moveFailure = nil
        warning = nil
        target = saved.target
        waiting = false
        only = saved.only
        collapsed = saved.collapsed
        expanded = saved.expanded
        revealed = saved.revealed
        rebuild()
        restore(saved.position ?? .init(file: ""))
    }

    /// Even with rules turned off, Focus only must keep configuration changes
    /// visible. Check both paths so moving a file cannot hide its old settings.
    func isSettings(_ file: String) -> Bool {
        guard let index = indices[file] else { return false }
        let change = review.diff.files[index]
        return [change.old, change.new]
            .contains { $0?.path.split(separator: "/").contains(".mrreview") == true }
    }

    func canFold(_ file: String) -> Bool {
        let result = classification(file)
        return !showEverything && !isSettings(file) && result?.settings != true &&
            result?.warnings.isEmpty != false && ruleFailures[file] == nil
    }

    func isHidden(_ file: String) -> Bool {
        guard canFold(file) else { return false }
        if collapsed.contains(file) {
            return true
        }
        guard !expanded.contains(file), target?.fileID != file,
              !(focus[file]?.contains { $0.issue == nil } ?? false) else { return false }
        return only || classification(file)?.level == .unimportant
    }

    func reveal(_ row: PullRow) {
        revealed[row.file, default: []].formUnion(row.reveals)
        refreshDisclosure(row.file)
    }

    func fold(_ row: PullRow) {
        revealed[row.file]?.subtract(row.reveals)
        refreshDisclosure(row.file)
    }

    func reveal(_ file: String) {
        collapsed.remove(file)
        expanded.insert(file)
        refreshDisclosure(file)
    }

    func toggleFile(_ file: String) {
        guard canFold(file) else { return }
        if isHidden(file) {
            collapsed.remove(file)
            // Reopening a manually collapsed file keeps its inline folds.
            // A file hidden by a rule needs an explicit override to open.
            if isHidden(file) {
                expanded.insert(file)
            }
        } else {
            collapsed.insert(file)
        }
        refreshDisclosure(file)
    }

    private func refreshDisclosure(_ file: String) {
        // A decision may still be loading the next file. Keep the saved mark,
        // but cancel its jump so it cannot reopen what the reviewer just folded.
        navigationID = UUID()
        changeRequest = nil
        if waiting || scroll != nil {
            leaveLinkedPosition()
        }
        project(file)
        compose()
    }

    func toggleFocus() {
        only.toggle()
        rebuild()
        restore(scroll?.position ?? top)
    }

    func setSplit(_ enabled: Bool) {
        guard split != enabled else { return }
        let position = scroll?.position ?? top
        let old = !enabled && position == pairedRow ? splitOrigin ?? position : position
        split = enabled
        rebuild()
        restore(old)
        splitOrigin = enabled ? old : nil
        pairedRow = enabled ? scroll?.position : nil
    }

    func restore(_ position: PullPosition?) {
        guard let position else { return }
        var restored = entries
            .contains { $0.id == position } ? position : PullPosition(file: position.file)
        if !isHidden(position.file), let number = position.line,
           let rows = projections[position.file]?.rows,
           let match = rows.first(where: { $0.intersects(position.side, number ... number) })
        {
            restored = match.id
        }
        scroll = Scroll(position: restored)
    }

    func retry(_ file: String, more: Bool = false) {
        if more {
            contexts[file] = min(100_000, max(100, (contexts[file] ?? 3) * 5))
        }
        errors[file] = nil
        requests[file] = UUID()
    }

    func load(_ file: String, using fetch: (Int) async throws -> PullPatch) async {
        guard !isHidden(file), errors[file] == nil,
              patches[file] == nil || requests[file] != nil else { return }
        let request = requests[file]
        do {
            let patch = try await fetch(contexts[file] ?? 3)
            guard !Task.isCancelled, requests[file] == request else { return }
            guard let index = indices[file], review.diff.files[index] == patch.file else {
                let issue = "The patch does not match this comparison."
                errors[file] = issue
                if waiting, target?.fileID == file {
                    warning = issue
                }
                return
            }
            display(patch)
        } catch {
            if !Task.isCancelled,
               requests[file] == request
            {
                errors[file] = error.localizedDescription
                if waiting, target?.fileID == file {
                    warning = error.localizedDescription
                }
            }
        }
    }

    func display(_ patch: PullPatch) {
        let file = patch.file.id
        guard let index = indices[file], review.diff.files[index] == patch.file else { return }
        if let issue = patch.issue, patches[file]?.lines.isEmpty == false {
            // Keep the original comparison if a larger context exceeds a limit.
            errors[file] = issue
            if waiting, target?.fileID == file {
                warning = issue
            }
            requests[file] = nil
            return
        }
        if let requestedJump, let destination = indices[requestedJump.position.file],
           index < destination, visibleRows.contains(requestedJump.position),
           patches[file] != patch
        {
            patchNavigation = navigationID
        }
        patches[file] = patch
        prose[file] = PullProse(patch)
        requests[file] = nil
        project(file)
        compose()
    }

    func rulesChanged(_ file: String) {
        let position = top
        if target?.fileID == file, target?.lines == nil,
           classification(file)?.level == .unimportant
        {
            expanded.insert(file)
        }
        project(file)
        compose()
        if scroll == nil, position?.file == file {
            restore(position)
        }
    }

    func rebuildRules() {
        rebuild()
        restore(scroll?.position ?? top)
    }

    private func rebuild() {
        for file in patches.keys {
            project(file)
        }
        compose()
    }

    /// Every scroll target must be a direct child. A nested, variable-size
    /// group can make SwiftUI construct preceding files to reach a deep link.
    private func compose() {
        var result: [Entry] = []
        for file in review.diff.files {
            result.append(Entry(id: .init(file: file.id), file: file, kind: .header))
            let status = PullPosition(file: file.id, ordinal: -2)
            // Text stays readable without folds while mutable rules load.
            // Wait before requesting expensive images that may stay hidden.
            if rulesPending(file.id) {
                result.append(Entry(
                    id: .init(file: file.id, ordinal: -3),
                    file: file,
                    kind: .checking,
                ))
                if file.isImage {
                    continue
                }
            }
            if isHidden(file.id) {
                continue
            }
            if file.isImage {
                result.append(Entry(id: status, file: file, kind: .image))
            } else {
                result.append(Entry(id: status, file: file, kind: .status))
                for row in projections[file.id]?.rows ?? [] {
                    result.append(Entry(id: row.id, file: file, kind: .line(row)))
                }
            }
        }
        entries = result
    }

    private func project(_ file: String) {
        guard let patch = patches[file] else { return }
        let value = PullProjection(
            patch: patch,
            split: split,
            focus: focus[file] ?? [],
            only: only && !expanded.contains(file),
            target: target?.fileID == file ? target : nil,
            rules: classification(file),
            expanded: expanded
                .contains(file) || showEverything || isSettings(file) || ruleFailures[file] != nil,
            revealed: revealed[file] ?? [],
        )
        projections[file] = value
        guard waiting, target?.fileID == file else { return }
        if let jump = value.jump {
            waiting = false
            warning = nil
            if split {
                splitOrigin = PullPosition(
                    file: file,
                    side: target?.side,
                    line: target?.lines?.lowerBound,
                )
                pairedRow = jump
            }
            scroll = Scroll(position: jump)
        } else if (contexts[file] ?? 3) < 100_000, patch.issue == nil {
            contexts[file] = 100_000
            retry(file)
            warning = "Looking for that range beyond the changed lines…"
        } else {
            warning = "That range isn’t in the available context. Inspect the exact source revision on GitHub."
        }
    }
}
