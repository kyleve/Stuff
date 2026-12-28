import SwiftUI

extension EnvironmentValues {
    @Entry var openingReview = false
    /// The current keyboard or gesture focus can be Library even when both
    /// cards are on screen. Give the visible reader the sole status area.
    @Entry var toastOwner: ReviewPane?
}

struct ReviewDeck<Library: View, Reader: View, Discussion: View, ThreadCard: View>: View {
    let focus: ReviewPane
    let hasReview: Bool
    let hasDiscussion: Bool
    let hasThread: Bool
    let columns: ReviewColumns
    let motion: PaneMotion
    let visit: (ReviewPane) -> Void
    @ViewBuilder let library: () -> Library
    @ViewBuilder let reader: () -> Reader
    @ViewBuilder let discussion: () -> Discussion
    @ViewBuilder let thread: () -> ThreadCard

    @State private var entry = DeckEntry()
    @Environment(\.reviewStyle) private var style
    #if targetEnvironment(macCatalyst)
        private let toolbarEdge: HorizontalEdge? = nil
    #else
        @Environment(\.toolbarVerticalEdge) private var toolbarEdge
    #endif

    var body: some View {
        // Capture the stacks outside the drag observation. Only closing a card
        // removes it from the tree, so parked editors and scroll views survive.
        let home = library()
        let review = hasReview ? reader() : nil
        // Other open reviews can still own editors when this one has no discussion.
        let panel = hasReview ? discussion() : nil
        let conversation = hasReview ? thread() : nil
        GeometryReader { proxy in
            // A compact window can put its system bar down one side. Native navigation
            // and tab bars use that space only when their card reaches the window edge.
            let sides = ReviewDeckLayout.toolbarInsets(
                edge: style.deck.compact ? toolbarEdge : nil,
                safeArea: proxy.safeAreaInsets,
            )
            let width = proxy.size.width + sides.leading + sides.trailing
            let rest = layout(width: width, focus: focus)
            let reading = rest.reader.isVisible || rest.discussion.isVisible || rest.thread
                .isVisible
            let incoming = reading ? columns : nil
            let metrics = DeckMetrics(
                owner: ObjectIdentifier(columns),
                width: width,
                readerWidth: rest.reader.width,
                compact: style.deck.compact,
                columns: style.columns,
                inspectorWidth: style.discussion.marginWidth,
            )
            let cards = motion.destination.map {
                rest.dragging(
                    toward: layout(width: width, focus: $0),
                    translation: motion.translation,
                )
            } ?? rest
            ZStack(alignment: .leading) {
                home.modifier(DeckFace(card: cards.library))
                if let review {
                    review.modifier(DeckFace(card: cards.reader))
                        .transition(.move(edge: .trailing))
                }
                if let panel {
                    // Discussion uses its own header and editor, outside the native bars.
                    panel
                        .padding(sides)
                        .modifier(DeckFace(card: cards.discussion))
                        .environment(\.revealReview, revealSource(in: rest))
                        .offset(x: hasDiscussion ? 0 : width)
                        .opacity(hasDiscussion ? 1 : 0)
                        .transition(.move(edge: .trailing))
                }
                if let conversation {
                    conversation
                        .padding(sides)
                        .modifier(DeckFace(card: cards.thread))
                        .environment(\.revealReview, revealSource(in: rest))
                        .offset(x: hasThread ? 0 : width)
                        .opacity(hasThread ? 1 : 0)
                        .transition(.move(edge: .trailing))
                }
            }
            .environment(\.toastOwner, rest.reader.isVisible ? .review : focus)
            .environment(\.reviewActive, reading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                if let pane = cards.leading {
                    DeckEdge(pane: pane, visit: visit)
                        .frame(width: cards.edge)
                }
            }
            .overlay(alignment: .trailing) {
                if let pane = cards.trailing {
                    DeckEdge(pane: pane, visit: visit)
                        .frame(width: cards.edge)
                }
            }
            .padding(style.deck.inset)
            .frame(width: width)
            .clipped()
            .modifier(PaneSwipe(
                motion: motion,
                edges: PaneEdges(width: width, leading: rest.leading, trailing: rest.trailing),
                visit: visit,
            ))
            .padding(.leading, -sides.leading)
            .padding(.trailing, -sides.trailing)
            .onAppear {
                // An initial link can mount the window with a reader already in place.
                incoming?.hasEnteredDeck = true
            }
            .onDisappear { entry.cancel() }
            .transaction(value: incoming.map(ObjectIdentifier.init)) { transaction in
                entry.present(incoming, in: &transaction)
            }
            .animation(motion.dragging ? nil : style.deck.settle, value: focus)
            .animation(style.deck.settle, value: hasReview)
            .animation(style.deck.settle, value: hasDiscussion)
            .animation(style.deck.settle, value: hasThread)
            .onChange(of: metrics, initial: true) { metrics.apply(to: columns) }
        }
        .environment(\.reviewColumns, columns)
    }

    private func revealSource(in layout: ReviewDeckLayout) -> (@MainActor () -> Void)? {
        guard !layout.reader.isVisible else { return nil }
        return { visit(.review) }
    }

    private func layout(width: CGFloat, focus: ReviewPane) -> ReviewDeckLayout {
        ReviewDeckLayout(
            width: width,
            style: style,
            navigatorWidth: columns.navigatorHidden ? 0 : columns.navigatorWidth,
            hasReview: hasReview,
            hasDiscussion: hasDiscussion,
            hasThread: hasThread,
            focus: focus,
        )
    }
}

/// Fetch while sliding, but keep a cached diff or plan from taking over the
/// main thread until the card arrives. A return to Library can interrupt the
/// slide and reopen the same review before its first completion fires.
@MainActor
private final class DeckEntry {
    private var pending: UUID?

    func cancel() {
        pending = nil
    }

    func present(_ columns: ReviewColumns?, in transaction: inout Transaction) {
        cancel()
        guard let columns, !columns.hasEnteredDeck else { return }
        let attempt = UUID()
        pending = attempt
        transaction.addAnimationCompletion(criteria: .logicallyComplete) { [
            weak self,
            weak columns,
        ] in
            guard self?.pending == attempt else { return }
            columns?.hasEnteredDeck = true
        }
    }
}

/// Two open reviews can have identical geometry and independent column preferences.
/// Feed the new owner its measurements even when switching didn't cause a resize.
private struct DeckMetrics: Equatable {
    let owner: ObjectIdentifier
    let width: CGFloat
    let readerWidth: CGFloat
    let compact: Bool
    let columns: MrReviewStylesheet.Columns
    let inspectorWidth: CGFloat

    @MainActor
    func apply(to target: ReviewColumns) {
        target.metrics = columns
        target.inspectorWidth = inspectorWidth
        target.compact = compact
        target.readerWidth = readerWidth
        target.resized(width)
    }
}

private struct DeckFace: ViewModifier {
    let card: ReviewDeckLayout.Card
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        let deck = style.deck
        let shape = RoundedRectangle(cornerRadius: deck.radius, style: .continuous)
        let scale = deck.parkedScale + card.exposure * (1 - deck.parkedScale)
        content
            // The inner frame lays out the native list once at the destination
            // width. Only the outer frame and its rounded clip resize in motion.
            .frame(width: card.width)
            .transaction(value: card.width) { $0.animation = nil }
            .frame(width: card.width, alignment: .leading)
            .frame(maxHeight: .infinity)
            .disabled(!card.isVisible)
            .opacity(card.exposure)
            .clipShape(shape)
            .background {
                shape.fill(deck.surface)
                    .shadow(color: deck.shadow, radius: deck.shadowRadius)
                    .overlay {
                        shape.inset(by: -deck.keyline)
                            .strokeBorder(deck.edgeInk, lineWidth: deck.keyline)
                            .allowsHitTesting(false)
                    }
            }
            .allowsHitTesting(card.isVisible)
            .accessibilityHidden(!card.isVisible)
            .scaleEffect(scale, anchor: .leading)
            .offset(x: card.x)
    }
}

private struct DeckEdge: View {
    let pane: ReviewPane
    let visit: (ReviewPane) -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Button { visit(pane) } label: {
            Capsule()
                .fill(.tertiary)
                .frame(width: style.deck.gripWidth, height: style.deck.gripHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var label: LocalizedStringKey {
        switch pane {
            case .library: "Show library"
            case .review: "Show review"
            case .discussion: "Show discussion"
            case .thread: "Show thread"
        }
    }
}

#if DEBUG
    #Preview("Review cards") { ReviewWindowExample() }
#endif
