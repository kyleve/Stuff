import SwiftUI

extension MrReviewStylesheet.PaneHeader {
    var minimumStatusHeight: CGFloat {
        target + 2 * statusClearance
    }

    /// Budget for the deepest path and both actions even in the library. A push
    /// should never move the cards down to make room for an extra breadcrumb.
    private var minimumWidth: CGFloat {
        let panes = CGFloat(ReviewPane.allCases.count)
        return leading + (panes + 2) * target + panes * gap + trailing
    }

    func insets(width: CGFloat, top: CGFloat, occlusions: [CGRect]) -> EdgeInsets {
        let below = EdgeInsets(top: top, leading: 0, bottom: 0, trailing: 0)
        guard top >= minimumStatusHeight else { return below }
        let band = CGRect(x: 0, y: 0, width: width, height: top)
        // SwiftUI mirrors the regions with layout direction. A centered camera
        // or an additional obstruction must not end up under a button.
        let blocked = occlusions.reduce(CGRect.null) { $0.union($1.intersection(band)) }
        guard blocked.height == top, blocked.minX == 0 || blocked.maxX == width,
              width - blocked.width - cornerInset >= minimumWidth else { return below }
        return EdgeInsets(
            top: top - target - statusClearance,
            leading: blocked.minX == 0 ? blocked.width : cornerInset,
            bottom: statusClearance,
            trailing: blocked.maxX == width ? blocked.width : cornerInset,
        )
    }
}

/// Measure the cards once for a given window and set of open panes. During a drag
/// only the transforms change. A diff must not wrap again under the user's finger.
struct ReviewDeckLayout {
    struct Card {
        let width: CGFloat
        let x: CGFloat
        let exposure: CGFloat

        var isVisible: Bool {
            exposure == 1
        }

        func toward(_ other: Self, by progress: CGFloat) -> Self {
            Self(
                width: width,
                x: x + (other.x - x) * progress,
                exposure: exposure + (other.exposure - exposure) * progress,
            )
        }
    }

    let library: Card
    let reader: Card
    let discussion: Card
    private(set) var thread = Card(width: 0, x: 0, exposure: 0)
    let leading: ReviewPane?
    let trailing: ReviewPane?
    let edge: CGFloat

    /// Expand only into the edge iOS chose for its vertical toolbar. A landscape
    /// phone can have side insets for the camera without a vertical toolbar.
    static func toolbarInsets(edge: HorizontalEdge?, safeArea: EdgeInsets) -> EdgeInsets {
        EdgeInsets(
            top: 0,
            leading: edge == .leading ? safeArea.leading : 0,
            bottom: 0,
            trailing: edge == .trailing ? safeArea.trailing : 0,
        )
    }

    init(
        width: CGFloat,
        style: MrReviewStylesheet,
        navigatorWidth: CGFloat,
        hasReview: Bool,
        hasDiscussion: Bool,
        hasThread: Bool = false,
        focus: ReviewPane,
    ) {
        let deck = style.deck
        let available = max(0, width - 2 * deck.inset)
        let gap = deck.gap
        let peek = min(deck.edge, available / 3)
        edge = peek

        let inbox = style.columns.inbox
        let inspector = style.discussion.marginWidth
        let minimum = style.columns.minimumReader
        let fullWidth = minimum + navigatorWidth + inbox + gap +
            (hasDiscussion ? inspector + gap : 0)
        // A library shown on its own keeps each title near its change count.
        // With a reader beside it, the column measurements below take over.
        func centeredLibrary(in space: CGFloat, shift: CGFloat = 0, visible: Bool = true) -> Card {
            let width = min(space, deck.maximumLibraryWidth)
            return Card(width: width, x: (space - width) / 2 + shift, exposure: visible ? 1 : 0)
        }

        let wide = !deck.compact
        if !hasReview {
            library = centeredLibrary(in: available)
            reader = Card(width: 0, x: available, exposure: 0)
            discussion = Card(width: 0, x: available, exposure: 0)
            leading = nil
            trailing = nil
        } else if wide, hasThread, available >= fullWidth + inspector + gap {
            library = Card(width: inbox, x: 0, exposure: 1)
            reader = Card(
                width: available - inbox - 2 * inspector - 3 * gap,
                x: inbox + gap,
                exposure: 1,
            )
            discussion = Card(width: inspector, x: available - 2 * inspector - gap, exposure: 1)
            thread = Card(width: inspector, x: available - inspector, exposure: 1)
            leading = nil
            trailing = nil
        } else if wide, hasThread, available >= minimum + 2 * (deck.minimumSide + gap) + peek {
            // Keep the source beside both the index and its selected conversation.
            let side = min(inspector, (available - minimum - peek) / 2 - gap)
            let left = focus == .library
            let start = left ? side + gap : peek
            let source = available - 2 * (side + gap) - peek
            library = Card(width: side, x: left ? 0 : -side * deck.parallax, exposure: left ? 1 : 0)
            reader = Card(width: source, x: start, exposure: 1)
            discussion = Card(width: side, x: start + source + gap, exposure: 1)
            thread = Card(width: side, x: available - (left ? peek : side), exposure: left ? 0 : 1)
            leading = left ? nil : .library
            trailing = left ? .thread : nil
        } else if wide, hasThread, available >= minimum + deck.minimumSide + gap + peek {
            // Preserve the same side column as a two-card reader. Only the
            // middle pair has to reserve both edges for parked neighbors.
            let side = min(inspector, available - minimum - gap - peek)
            let source = available - side - gap - peek
            let left = focus == .library
            let right = focus == .thread
            library = Card(
                width: side + peek,
                x: left ? 0 : -side * deck.parallax,
                exposure: left ? 1 : 0,
            )
            reader = Card(
                width: source - peek,
                x: left ? side + peek + gap : right ? 0 : peek,
                exposure: right ? 0 : 1,
            )
            discussion = Card(
                width: side,
                x: left ? available - peek : right ? peek : available - side - peek,
                exposure: left ? 0 : 1,
            )
            thread = Card(
                width: source,
                x: right ? peek + side + gap : left ? available + gap : available - peek,
                exposure: right ? 1 : 0,
            )
            leading = left ? nil : right ? .review : .library
            trailing = left ? .discussion : right ? nil : .thread
        } else if wide, !hasThread, available >= fullWidth {
            // Leave the navigator mounted before spending space on the inbox.
            let remaining = available - inbox - gap - (hasDiscussion ? inspector + gap : 0)
            library = Card(width: inbox, x: 0, exposure: 1)
            reader = Card(width: remaining, x: inbox + gap, exposure: 1)
            discussion = Card(
                width: inspector,
                x: available - inspector,
                exposure: hasDiscussion ? 1 : 0,
            )
            leading = nil
            trailing = nil
        } else if wide, !hasThread, hasDiscussion,
                  available >= minimum + deck.minimumSide + gap + peek
        {
            // A portrait tablet has room for the source and a narrower discussion.
            let inspector = min(inspector, available - minimum - gap - peek)
            // Both sides use the same width so changing sides preserves the reader.
            let showDiscussion = focus == .discussion
            let shift = showDiscussion ? -inspector * deck.parallax : 0
            library = Card(width: inspector, x: shift, exposure: showDiscussion ? 0 : 1)
            reader = Card(
                width: available - inspector - gap - peek,
                x: showDiscussion ? peek : inspector + gap,
                exposure: 1,
            )
            discussion = Card(
                width: inspector,
                x: available - (showDiscussion ? inspector : peek),
                exposure: showDiscussion ? 1 : 0,
            )
            leading = showDiscussion ? .library : nil
            trailing = showDiscussion ? nil : .discussion
        } else {
            let side = available - peek
            let shift = -side * deck.parallax * CGFloat(focus.rawValue)
            library = centeredLibrary(in: side, shift: shift, visible: focus == .library)
            let readerX: CGFloat = switch focus {
                case .library: side
                case .review: peek
                case .discussion, .thread: 0
            }
            reader = Card(
                width: side - (hasDiscussion ? peek : 0),
                x: readerX,
                exposure: focus == .review ? 1 : 0,
            )
            let discussionX: CGFloat = switch focus {
                case .library: available + gap
                case .review: side
                case .discussion: peek
                case .thread: 0
            }
            discussion = Card(
                width: side - (hasThread ? peek : 0),
                x: discussionX,
                exposure: focus == .discussion ? 1 : 0,
            )
            if hasThread {
                let x: CGFloat = switch focus {
                    case .library, .review: available + gap
                    case .discussion: side
                    case .thread: peek
                }
                thread = Card(width: side, x: x, exposure: focus == .thread ? 1 : 0)
            }
            switch focus {
                case .library:
                    leading = nil
                    trailing = .review
                case .review:
                    leading = .library
                    trailing = hasDiscussion ? .discussion : nil
                case .discussion:
                    leading = .review
                    trailing = hasThread ? .thread : nil
                case .thread:
                    leading = .discussion
                    trailing = nil
            }
        }
    }

    private init(start: Self, end: Self, progress: CGFloat) {
        library = start.library.toward(end.library, by: progress)
        reader = start.reader.toward(end.reader, by: progress)
        discussion = start.discussion.toward(end.discussion, by: progress)
        thread = start.thread.toward(end.thread, by: progress)
        leading = start.leading
        trailing = start.trailing
        edge = start.edge
    }

    func dragging(toward end: Self, translation: CGFloat) -> Self {
        let distance = max(
            abs(reader.x - end.reader.x),
            abs(discussion.x - end.discussion.x),
            abs(thread.x - end.thread.x),
        )
        guard distance > 0 else { return self }
        return Self(start: self, end: end, progress: min(1, abs(translation) / distance))
    }
}
