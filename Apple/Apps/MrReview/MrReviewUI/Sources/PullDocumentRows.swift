import MrReviewAPI
import SwiftUI
import UIKit

/// The collection gives each file a stable section and reuses cells for the
/// visible lines. A link can address a distant row without measuring the
/// text, menus and selectable views for the lines before it.
struct PullDocumentRows: UIViewRepresentable {
    let reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
    let image: @MainActor (String, PullSide) async throws -> Data

    var barHeight: CGFloat = 0

    func makeCoordinator() -> PullCollection {
        PullCollection(self)
    }

    func makeUIView(context: Context) -> PullCollectionView {
        let view = PullCollectionView()
        context.coordinator.attach(view, environment: context.environment)
        return view
    }

    func updateUIView(_: PullCollectionView, context: Context) {
        // Observing the request starts a pass even when a jump targets a
        // cached patch and the collection itself has no changes to lay out.
        _ = reader.scroll
        _ = reader.jumpPatch
        context.coordinator.update(self, environment: context.environment)
    }

    static func dismantleUIView(_: PullCollectionView, coordinator: PullCollection) {
        coordinator.stop()
    }
}

final class PullCollectionView: UICollectionView {
    var afterLayout: (() -> Void)?
    var beforeResize: (() -> Void)?
    var interaction: (() -> Void)?
    private var width: CGFloat = 0

    init() {
        // Self-sizing cells measure actual Markdown, images and code in the
        // available width. The estimate is only used until a cell is measured.
        let size = NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1),
            heightDimension: .estimated(36),
        )
        let item = NSCollectionLayoutItem(layoutSize: size)
        let group = NSCollectionLayoutGroup.vertical(layoutSize: size, subitems: [item])
        let layout =
            UICollectionViewCompositionalLayout(section: NSCollectionLayoutSection(group: group))
        super.init(frame: .zero, collectionViewLayout: layout)
        backgroundColor = .clear
        allowsSelection = false
        alwaysBounceVertical = true
        // Catalyst reports both wheel ticks and continuous trackpad scrolls
        // to the native pan recognizer. Programmatic jumps do not begin it.
        panGestureRecognizer.allowedScrollTypesMask = .all
        panGestureRecognizer.addTarget(self, action: #selector(panStarted))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("Use init()")
    }

    override func layoutSubviews() {
        if bounds.width != width {
            if width > 0 {
                beforeResize?()
            }
            width = bounds.width
        }
        super.layoutSubviews()
        afterLayout?()
    }

    @objc private func panStarted() {
        if panGestureRecognizer.state == .began {
            interaction?()
        }
    }

    override func accessibilityScroll(_ direction: UIAccessibilityScrollDirection) -> Bool {
        interaction?()
        return super.accessibilityScroll(direction)
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.contains(where: { press in
            guard let key = press.key?.keyCode else { return false }
            return [
                .keyboardPageUp,
                .keyboardPageDown,
                .keyboardHome,
                .keyboardEnd,
                .keyboardUpArrow,
                .keyboardDownArrow,
            ].contains(key)
        }) {
            interaction?()
        }
        super.pressesBegan(presses, with: event)
    }
}
