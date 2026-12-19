import Foundation
import MrReviewAPI
import Observation

@MainActor @Observable
final class PullReader {
    private(set) var navigationID = UUID()
    private(set) var review: PullReview
    private(set) var viewers: PullViewerBrowser?
    private(set) var documents: PullDocumentService?
    private let connect: ((PullReview) -> PullConnections)?
    var pendingMetadata: PullReview?
    let descriptionState: ReviewProseState
    var historyFiles: PullHistory
    var openedArchives = Set<PullHistory.Key>()
    var documentJump: PullDocumentJump?
    private(set) var rules: PullRuleService?
    let code: CodeReader?
    var linkedThread: PullDestination?
    var rulesEnabled = true
    var lastRuleRefresh: UUID?
    var showEverything = false
    var returnPosition: PullPosition?
    @ObservationIgnored var reads = [String: UUID]()
    var saving = Set<String>()
    var overrideFailure: String?
    var explaining: PullRuleTarget?
    var previewing = false
    private(set) var map: ReviewMap<String>
    let indices: [String: Int]
    private(set) var focus: [String: [PullFocus]]
    struct Entry: Identifiable {
        enum Kind {
            case header
            case archiveHistory
            case documentStatus
            case block(ReviewBlock)
            case image
            case status
            case line(PullRow)
        }

        let id: PullPosition
        let file: PullFile
        let kind: Kind

        /// A layout or rule change can fold the previous leading line into
        /// a paragraph. Keep the viewport on that passage when cells reload.
        func represents(_ position: PullPosition) -> Bool {
            if id == position {
                return true
            }
            guard position.file == file.id, position.blockID == nil,
                  let side = position.side, let number = position.line,
                  case let .line(row) = kind, !row.continuation.isEmpty else { return false }
            return row.intersects(side, number ... number)
        }
    }

    /// Each section lives as long as this immutable comparison. Other files' views
    /// do not observe its patch, layout, or retry state.
    let sections: [PullFileSection]

    func section(_ file: String) -> PullFileSection? {
        indices[file].map { sections[$0] }
    }

    func showsProse(_ file: String) -> Bool {
        guard let section = section(file) else { return false }
        return section.prose != nil && !section.source
    }

    func toggleSource(_ file: String) {
        guard let section = section(file) else { return }
        present(section.source ? .changes : .source, file: file)
    }

    private(set) var expanded: Set<String> = []
    private var collapsed = Set<String>()
    private var revealed = [String: Set<PullPosition>]()
    private(set) var only = false
    private(set) var split = false
    private(set) var target: PullDestination?
    private var waiting = false

    var awaitingLink: Bool {
        (viewers?
            .pending != nil || linkedThread != nil || documentJump != nil || waiting || scroll !=
            nil) && warning ==
            nil && !missedPosition
    }

    /// Loading a distant patch or thread may finish after a manual scroll.
    /// Keep its highlight but retire the automatic jump.
    func leaveLinkedPosition() {
        documentJump = nil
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
    private var stripFile: String?
    var top: PullPosition? {
        didSet {
            if oldValue?.file != top?.file {
                stripFile = top?.file
            }
            if oldValue?.reviewFile != top?.reviewFile {
                topFile = top?.reviewFile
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
        guard let file = destination, let section = section(file), !section.file.isImage,
              !isHidden(file), !readsDocument(file), !hidesArchive(file),
              section.patch == nil || section.request != nil,
              section.issue == nil else { return nil }
        return PatchRequest(file: file, request: section.request)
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
    // An expanded conversation can be taller than the screen. Its collection
    // row remains visible for progress, but an exact link needs the code itself.
    @ObservationIgnored var inlineHeights = [PullPosition: CGFloat]()
    @ObservationIgnored var remainingLeadingHeight = CGFloat.infinity

    func sourceInView(_ row: PullPosition) -> Bool {
        // A visible paragraph can extend past either edge of the viewport.
        // An exact line link needs the individual source row revealed first.
        if row.line != nil, let projection = section(row.file)?.projection,
           let index = projection.byID[row], !projection.rows[index].continuation.isEmpty
        {
            return false
        }
        guard row == leadingRow, let replies = inlineHeights[row] else { return true }
        return remainingLeadingHeight > replies
    }

    let fileTree: PullFileTree
    var fileMarkers: [String: ReviewTrackMarker] {
        fileTree.markers
    }

    @ObservationIgnored private var publicationPending = false
    private var firstHeaderVisible = false
    @ObservationIgnored private var pendingDescriptionFraction = 0.0
    private var descriptionFraction = 0.0

    /// The entire description is one self-sizing row. Coalesce its movement
    /// with row changes so the strip switches files and fractions together.
    func recordDescriptionPosition(_ fraction: Double) {
        let next = min(1, max(0, fraction))
        guard next != pendingDescriptionFraction else { return }
        pendingDescriptionFraction = next
        scheduleViewportUpdate()
    }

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

    /// The collection can replace several visible cells during one layout.
    /// Accumulate their positions before updating progress and file selection.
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
        scheduleViewportUpdate()
    }

    private func scheduleViewportUpdate() {
        guard !publicationPending else { return }
        publicationPending = true
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            MainActor.assumeIsolated { self?.publishViewport() }
        }
    }

    func publishViewport() {
        guard publicationPending else { return }
        publicationPending = false
        if descriptionFraction != pendingDescriptionFraction {
            descriptionFraction = pendingDescriptionFraction
        }
        if let first = review.diff.files.first {
            firstHeaderVisible = isVisible(PullPosition(file: first.id))
        }
        updatePosition()
    }

    /// Page Up and accessibility can move the viewport without a drag.
    /// A layout pass alone cannot tell us that movement was intentional.
    func userPositionedViewport() {
        documentJump = nil
        patchNavigation = nil
        if scroll == nil {
            requestedJump = nil
        }
    }

    func isVisible(_ row: PullPosition) -> Bool {
        visibleRows.contains(row)
    }

    func shows(_ anchor: CodeAnchor) -> Bool {
        let file = anchor.target.fileID
        guard !isHidden(file) else { return false }
        guard let first = anchor.lines?.lowerBound else {
            return visibleRows.contains { $0.reviewFile == file }
        }
        guard let projection = section(file)?.projection else { return false }
        return visibleRows.contains { position in
            guard sourceInView(position),
                  let index = projection.byID[position] else { return false }
            let row = projection.rows[index]
            return row.omitted == 0 && row.intersects(anchor.side, first ... first)
        }
    }

    func nextAlignment(for request: Scroll) -> Scroll.Alignment? {
        guard scroll === request else { return nil }
        // Newly measured cells can displace the destination after a jump.
        // Allow a few corrections, then stop layout changes from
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
                  contains(requestedJump.position)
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
        let descriptionFraction: Double
        fileprivate var attempts = 0

        init(position: PullPosition, descriptionFraction: Double = 0) {
            self.position = position
            self.descriptionFraction = descriptionFraction
        }
    }

    private struct Return {
        let position: PullPosition?
        let descriptionFraction: Double
        let mode: PullReadingMode?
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
        viewerService: PullViewerService? = nil,
        documents: PullDocumentService? = nil,
        descriptionState: ReviewProseState = .init(),
        connect: ((PullReview) -> PullConnections)? = nil,
    ) {
        linkedThread = pinned?.threadID == nil ? nil : pinned
        self.connect = connect
        let services = connect?(review)
        code = (services?.discussion ?? discussion).map { CodeReader(review, service: $0) }
        viewers = (services?.viewers ?? viewerService).map { PullViewerBrowser(
            $0,
            initial: pinned?.viewer,
        ) }
        self.rules = services?.rules ?? rules
        self.documents = services?.documents ?? documents
        self.descriptionState = descriptionState
        historyFiles = PullHistory(review)
        self.review = review
        let files = review.diff.files
        sections = files.map { PullFileSection(file: $0) }
        fileTree = PullFileTree(files: files)
        indices = Dictionary(uniqueKeysWithValues: files.enumerated().map { (
            $0.element.id,
            $0.offset,
        ) })
        focus = Dictionary(grouping: review.focus.filter { $0.fileID != nil }, by: { $0.fileID! })
        map = Self.makeMap(review)
        fileTree.refresh(self)
        for section in sections {
            setInitialMode(section)
            compose(section)
        }
        if let pinned, pinned.fileID != nil {
            go(pinned, remember: false)
        }
    }

    private static func makeMap(_ review: PullReview) -> ReviewMap<String> {
        // The collection uses the empty file ID for its leading summary row.
        // Keep it out of file indices, bookmarks and review decisions.
        var description: ReviewMap<String>.Stop?
        if let body = review.metadata.body, !body.isEmpty {
            let lines = 1 + body.utf8.count { $0 == 10 }
            description = .init(id: "", title: "PR description", group: "", weight: lines)
        }
        return ReviewMap(review.diff.files.map { file in
            .init(
                id: file.id,
                title: file.path,
                group: file.id,
                weight: min(file.additions ?? 0, Int.max / 2) + min(
                    file.deletions ?? 0,
                    Int.max / 2,
                ),
            )
        }, description: description)
    }

    func sameFiles(as next: PullReview) -> Bool {
        next.repository == review.repository &&
            next.metadata.summary.id == review.metadata.summary.id &&
            next.metadata.summary.baseRef == review.metadata.summary.baseRef &&
            next.diff.head == review.diff.head && next.diff.base == review.diff.base &&
            next.diff.mergeBase == review.diff.mergeBase && next.diff.files == review.diff.files
    }

    /// Reuse the mounted sections only when all Git inputs and file handles
    /// match. Even a title edit changes the mini's pin. New comments, viewer
    /// requests and progress must all target the same verified description.
    func update(_ next: PullReview) -> Bool {
        guard sameFiles(as: next) else { return false }
        if next.diff.id != review.diff.id {
            guard !holdsComparison else { return false }
            if let connections = connect?(next) {
                rules = connections.rules
                documents = connections.documents
                if let discussion = connections.discussion {
                    code?.reconnect(discussion)
                }
                viewers = connections.viewers.map { PullViewerBrowser($0, initial: nil) }
            }
        }
        guard next != review else { return true }
        if review.metadata.body != next.metadata.body {
            map = Self.makeMap(next)
        }
        let refreshedHistory = next.archives != review.archives
        let changed = next.focus != review.focus || refreshedHistory
        if changed {
            focus = Dictionary(grouping: next.focus.filter { $0.fileID != nil }, by: { $0.fileID! })
        }
        if refreshedHistory {
            historyFiles = PullHistory(next)
        }
        review = next
        code?.review = next
        if refreshedHistory {
            for section in sections where section.patch == nil && section.file.id != topFile {
                setInitialMode(section)
            }
            if let file = target?.fileID ?? topFile {
                revealDocumentTarget(target ?? destination(file))
            }
        }
        if changed {
            fileTree.refresh(self)
            rebuild()
            // The collection preserves the pixel offset of a surviving row.
            // Only pick a new anchor when a focus edit folded that row away.
            if scroll == nil, let top, !top.file.isEmpty, !contains(top) {
                restore(top)
            }
        }
        return true
    }

    var nextPatch: String? {
        // A jump can cross hundreds of files. Wait for the visible text
        // before speculating and never request full images in the background.
        let files = review.diff.files
        guard scroll == nil, files.indices.contains(current + 1),
              sections[current].patch != nil || files[current]
                  .isImage || isHidden(files[current].id)
        else { return nil }
        let next = files[current + 1]
        guard !next.isImage, !isHidden(next.id), !hidesArchive(next.id), !readsDocument(next.id),
              section(next.id)?.patch == nil else { return nil }
        return next.id
    }

    var current: Int {
        stripFile.flatMap { indices[$0] } ?? 0
    }

    var mapIndex: Int {
        if map.hasDescription, stripFile?.isEmpty != false {
            return 0
        }
        return current + map.fileOffset
    }

    var currentRow: PullRow? {
        guard let top, let projection = section(top.file)?.projection,
              let i = projection.byID[top] else { return nil }
        return projection.rows[i]
    }

    var fraction: Double {
        if mapIndex < map.fileOffset {
            return descriptionFraction
        }
        if let top, readsDocument(top.file) {
            return section(top.file)?.documentPositions?.location(top)?.fraction ?? 0
        }
        guard let row = currentRow, let projection = section(row.file)?.projection else { return 0 }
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
        guard sections.indices.contains(index) else { return nil }
        if readsDocument(sections[index].id) {
            guard let positions = sections[index].documentPositions else { return nil }
            let number: Int? = if let fraction {
                positions.stops.change(at: fraction)?.hunk
            } else {
                current == index ? positions.location(top)?.section : nil
            }
            guard let number else { return nil }
            return "Section \(number)/\(positions.stops.count)"
        }
        guard let projection = sections[index].projection else { return nil }
        let hunk: Int? = if let fraction {
            projection.changes.change(at: fraction)?.hunk
        } else {
            current == index ? currentRow?.hunk : nil
        }
        guard let hunk, hunk > 0 else { return nil }
        return "Change \(hunk)/\(projection.hunks)"
    }

    func changeTicks(_ index: Int) -> [Double] {
        guard sections.indices.contains(index) else { return [] }
        let section = sections[index]
        return readsDocument(section.id) ? section.documentPositions?.ticks ?? [] : section
            .projection?.changeTicks ?? []
    }

    func source(_ file: PullFile, side: PullSide, lines: ClosedRange<Int>? = nil) -> URL? {
        guard let blob = file[side], Data(blob.path.utf8) == blob.rawPath else { return nil }
        return Self.sourceURL(
            repository: review.repository.name,
            revision: side == .old ? review.diff.mergeBase : review.diff.head,
            path: blob.path,
            lines: lines,
        )
    }

    nonisolated static func sourceURL(
        repository: String,
        revision: String,
        path: String,
        lines: ClosedRange<Int>?,
    ) -> URL? {
        guard !path.isEmpty, !path.hasPrefix("/"),
              !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }),
              !revision.contains("/"), !revision.isEmpty
        else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "github.com"
        parts.path = "/\(repository)/blob/\(revision)/\(path)"
        if let lines {
            parts.fragment = "L\(lines.lowerBound)-L\(lines.upperBound)"
        }
        return parts.url
    }

    func destination(
        _ file: String? = nil,
        side: PullSide? = nil,
        lines: ClosedRange<Int>? = nil,
        viewer: ViewerSelection? = nil,
    ) -> PullDestination {
        .init(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: file,
            side: side,
            lines: lines,
            viewer: viewer,
        )
    }

    private func rememberPosition() {
        linkedThread = nil
        history.append(Return(
            position: top,
            descriptionFraction: descriptionFraction,
            mode: top.flatMap { section($0.file)?.mode },
            only: only,
            collapsed: collapsed,
            expanded: expanded,
            revealed: revealed,
            target: target,
        ))
    }

    func goToDescription(fraction: Double?) {
        guard map.hasDescription else { return }
        rememberPosition()
        navigationID = UUID()
        focusOpen = false
        moveFailure = nil
        warning = nil
        documentJump = nil
        waiting = false
        let previous = target
        target = nil
        scroll = Scroll(position: .init(file: ""), descriptionFraction: fraction ?? 0)
        if let file = previous?.fileID, previous?.lines != nil || isHidden(file) {
            rebuild(file)
        }
    }

    func go(_ next: PullDestination, remember: Bool = true) {
        guard let file = next.fileID, let section = section(file) else {
            moveFailure = "This file is missing from the selected comparison."
            return
        }
        navigationID = UUID()
        if remember {
            rememberPosition()
        }
        revealDocumentTarget(next)
        let wasHidden = isHidden(file)
        let wasExpanded = expanded.contains(file)
        if collapsed.contains(file) {
            collapsed.remove(file)
        }
        let previous = target
        focusOpen = false
        moveFailure = nil
        let imageRange = section.file.isImage && next.lines != nil
        warning = imageRange ? "Images don’t have line numbers. Showing the image instead." : nil
        target = next
        waiting = next.lines != nil && !imageRange
        if next.lines == nil, !wasExpanded, only || classification(file)?.level == .unimportant {
            expanded.insert(file)
        }
        scroll = Scroll(position: .init(file: file))
        // Following a file header normally changes only the reading position.
        // Refresh affected sections when a highlight or fold changes their rows.
        guard previous?.lines != nil || next.lines != nil || wasHidden ||
            wasExpanded != expanded.contains(file) || previous?.fileID.map(isHidden) == true
        else { return }
        if let previous = previous?.fileID, previous != file {
            rebuild(previous)
        }
        rebuild(file)
    }

    func back() {
        guard let saved = history.popLast() else { return }
        navigationID = UUID()
        linkedThread = nil
        moveFailure = nil
        warning = nil
        if let position = saved.position, let mode = saved.mode {
            revealDocumentTarget(destination(position.file))
            section(position.file)?.mode = mode
        }
        target = saved.target
        waiting = false
        only = saved.only
        collapsed = saved.collapsed
        expanded = saved.expanded
        revealed = saved.revealed
        rebuild()
        restore(saved.position ?? .init(file: ""), descriptionFraction: saved.descriptionFraction)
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
            result?.warnings.isEmpty != false && section(file)?.ruleFailure == nil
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
        rebuild(file)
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

    func restore(_ position: PullPosition?, descriptionFraction: Double? = nil) {
        guard let position else { return }
        if position.file.isEmpty {
            // A split or a rule refresh can rebuild rows before the collection
            // consumes a scrub. Keep its destination unless Back supplies another.
            if descriptionFraction == nil, scroll?.position == position {
                return
            }
            scroll = Scroll(
                position: position,
                descriptionFraction: descriptionFraction ?? self.descriptionFraction,
            )
            return
        }
        // Removing a critical override can hide the entire archived file,
        // including its header. Only the shared history disclosure survives.
        if hidesArchive(position.file), let first = historyFiles.first {
            scroll = Scroll(position: .init(file: first, ordinal: PullPosition.history))
            return
        }
        var restored = contains(position) ? position : PullPosition(file: position.file)
        if !isHidden(position.file), !readsDocument(position.file), let number = position.line,
           let rows = section(position.file)?.projection?.rows,
           let match = rows.first(where: { $0.intersects(position.side, number ... number) })
        {
            restored = match.id
        }
        scroll = Scroll(position: restored)
    }

    func retry(_ file: String, more: Bool = false) {
        guard let section = section(file) else { return }
        if more {
            section.context = min(100_000, max(100, section.context * 5))
        }
        section.issue = nil
        section.request = UUID()
    }

    func load(_ file: String, using fetch: (Int) async throws -> PullPatch) async {
        guard let section = section(file), !isHidden(file), !hidesArchive(file),
              !readsDocument(file), section.issue == nil,
              section.patch == nil || section.request != nil else { return }
        let request = section.request
        do {
            let patch = try await fetch(section.context)
            guard !Task.isCancelled, section.request == request else { return }
            guard section.file == patch.file else {
                let issue = "The patch does not match this comparison."
                section.issue = issue
                if waiting, target?.fileID == file {
                    warning = issue
                }
                return
            }
            let prepared = await prepare(patch)
            guard !Task.isCancelled, section.request == request else { return }
            display(patch, prepared: prepared)
        } catch {
            if !Task.isCancelled,
               section.request == request
            {
                section.issue = error.localizedDescription
                if waiting, target?.fileID == file {
                    warning = error.localizedDescription
                }
            }
        }
    }

    func prepare(_ patch: PullPatch) async -> PullPreparation {
        await projectionInputs(patch.file.id).prepare(
            patch,
            documents: canRead(patch.file) ? documents : nil,
            repository: review.repository.name,
            mergeBase: review.diff.mergeBase,
            head: review.diff.head,
        )
    }

    func display(_ patch: PullPatch, prepared: PullPreparation? = nil) {
        let file = patch.file.id
        guard let index = indices[file], let section = section(file),
              section.file == patch.file else { return }
        if let issue = patch.issue, section.patch?.lines.isEmpty == false {
            // Keep the original comparison if a larger context exceeds a limit.
            section.issue = issue
            if waiting, target?.fileID == file {
                warning = issue
            }
            section.request = nil
            return
        }
        guard section.patch != patch else {
            // A larger-context retry can return the same text. Complete its link
            // lookup and clear its request without replacing any rows.
            if section.request != nil {
                section.request = nil
                if let projection = section.projection {
                    resolveLink(in: section, projection: projection, patch: patch)
                }
            }
            return
        }
        if let requestedJump, let destination = indices[requestedJump.position.file],
           index < destination, visibleRows.contains(requestedJump.position)
        {
            patchNavigation = navigationID
        }
        let inputs = projectionInputs(file)
        let value = prepared ?? PullPreparation(
            patch,
            inputs: inputs,
            repository: review.repository.name,
            mergeBase: review.diff.mergeBase,
            head: review.diff.head,
        )
        // Source for an SVG must also show literal deletions on a rename from Markdown.
        section.display(
            patch,
            prose: value.prose != nil && previewsSVG(section.file) ? nil : value.prose,
        )
        section.request = nil
        // A new focus, link or fold can arrive while parsing Markdown. Reuse
        // its text, but only install rows for the current presentation.
        let rows = inputs == value.inputs ? value.projection : inputs.project(
            patch,
            prose: section.prose,
        )
        section.projection = rows
        resolveLink(in: section, projection: rows, patch: patch)
        compose(section)
    }

    func rulesChanged(_ file: String, preserveReading: Bool = true) {
        let here = preserveReading && top?.file == file && top?.line != nil ? top : nil
        if classification(file)?.level == .unimportant,
           (target?.fileID == file && target?.lines == nil) || here != nil
        {
            expanded.insert(file)
        }
        // The collection preserves the leading row and its exact pixel offset.
        // Reissuing a navigation request here would recenter a partially read line.
        if let here, let section = section(file), let patch = section.patch,
           let i = section.projection?.byID[here], section.projection?.rows[i].omitted == 0
        {
            let value = projectionInputs(file).project(patch, prose: section.prose)
            if let fold = value.rows.first(where: { $0.omitted > 0 && $0.reveals.contains(here) }) {
                revealed[file, default: []].formUnion(fold.reveals)
                rebuild(file)
            } else {
                section.projection = value
                resolveLink(in: section, projection: value, patch: patch)
                compose(section)
            }
        } else {
            rebuild(file)
        }
    }

    func rebuildRules() {
        fileTree.refresh(self)
        rebuild()
        restore(scroll?.position ?? top)
    }

    private func contains(_ position: PullPosition) -> Bool {
        section(position.file)?.entries.contains { $0.id == position } == true
    }

    private func rebuild() {
        for section in sections {
            rebuild(section.file.id)
        }
    }

    func rebuild(_ file: String) {
        guard let section = section(file) else { return }
        if let patch = section.patch {
            project(section, patch: patch)
        }
        compose(section)
    }

    private func compose(_ section: PullFileSection) {
        let file = section.file
        var result = [Entry(id: .init(file: file.id), file: file, kind: .header)]
        defer { section.entries = result }
        if composeDocument(section, into: &result) {
            return
        }
        let status = PullPosition(file: file.id, ordinal: -2)
        // Text stays readable without folds while mutable rules load. Wait
        // before requesting expensive images that may stay hidden.
        if file.isImage, rulesPending(file.id) {
            return
        }
        guard !isHidden(file.id) else { return }
        if file.isImage {
            result.append(Entry(id: status, file: file, kind: .image))
        } else {
            result.append(Entry(id: status, file: file, kind: .status))
            for row in section.projection?.rows ?? [] {
                result.append(Entry(id: row.id, file: file, kind: .line(row)))
            }
        }
    }

    private func project(_ section: PullFileSection, patch: PullPatch) {
        let value = projectionInputs(section.file.id).project(patch, prose: section.prose)
        section.projection = value
        resolveLink(in: section, projection: value, patch: patch)
    }

    private func projectionInputs(_ file: String) -> PullProjectionInputs {
        PullProjectionInputs(
            split: split,
            focus: focus[file] ?? [],
            only: only && !expanded.contains(file),
            target: target?.fileID == file ? target : nil,
            rules: classification(file)?.rowRules,
            expanded: expanded
                .contains(file) || showEverything || isSettings(file) || section(file)?
                .ruleFailure != nil,
            revealed: revealed[file] ?? [],
            flowsMarkdown: section(file).map { !$0.source && !previewsSVG($0.file) } == true,
        )
    }

    private func resolveLink(
        in section: PullFileSection,
        projection value: PullProjection,
        patch: PullPatch,
    ) {
        let file = section.file.id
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
        } else if section.context < 100_000, patch.issue == nil {
            section.context = 100_000
            retry(file)
            warning = "Looking for that range beyond the changed lines…"
        } else {
            warning = "That range isn’t in the available context. Inspect the exact source revision on GitHub."
        }
    }
}
