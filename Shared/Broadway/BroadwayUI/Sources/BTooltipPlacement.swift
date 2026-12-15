import SwiftUI

/// All three inputs use the source view's local coordinates. A point steers
/// the pointer during a drag. The viewport can be smaller than the source.
public struct BTooltipTarget<Selection: Equatable>: Equatable {
    public var selection: Selection
    public var rect: CGRect
    public var viewport: CGRect
    public var point: CGPoint?

    public init(selection: Selection, rect: CGRect, viewport: CGRect, point: CGPoint? = nil) {
        self.selection = selection
        self.rect = rect
        self.viewport = viewport
        self.point = point
    }

    /// Anchor to the entire modified control.
    public init(selection: Selection) {
        self.init(selection: selection, rect: .infinite, viewport: .infinite)
    }
}

struct BTooltipPlacement {
    struct Layout: Equatable {
        let frame: CGRect
        let above: Bool
        let tipX: CGFloat
    }

    let limit: CGSize
    private let area: CGRect
    private let tipX: CGFloat
    private let spaceAbove: CGFloat
    private let spaceBelow: CGFloat
    private let preferAbove: Bool

    /// The host clips the target to its source viewport before choosing the pane.
    init?(target: CGRect, point: CGPoint?, bounds: CGRect, style: BTooltipStyle.Geometry) {
        let visible = target.intersection(bounds)
        let separation = style.tipHeight + style.gap
        guard !visible.isEmpty, style.maximumWidth > 0, bounds.width > 2 * style.margin,
              bounds.height > 2 * style.margin + separation else { return nil }

        let inset = bounds.insetBy(dx: style.margin, dy: style.margin)
        let width = min(inset.width, style.maximumWidth)
        let x = min(max(point?.x ?? visible.midX, visible.minX), visible.maxX)
        let left = min(max(inset.minX, x - width / 2), inset.maxX - width)
        area = CGRect(x: left, y: inset.minY, width: width, height: inset.height)
        // The shape keeps the base clear of the corners while the point
        // can lean into a partially visible cell at either edge.
        tipX = x - left

        spaceAbove = visible.minY - area.minY - separation
        spaceBelow = area.maxY - visible.maxY - separation
        // Scroll long content before covering its target. If neither side
        // has a third of the pane, allow overlap up to the finger.
        let canOverlap = max(spaceAbove, spaceBelow) < area.height / 3
        let y = min(max(point?.y ?? visible.midY, visible.minY), visible.maxY)
        let top = canOverlap ? y - area.minY - separation : spaceAbove
        let bottom = canOverlap ? area.maxY - y - separation : spaceBelow
        preferAbove = top >= bottom
        limit = CGSize(width: width, height: max(top, bottom))
        guard limit.height > 0 else { return nil }
    }

    func layout(for measuredHeight: CGFloat?) -> Layout {
        let height = min(measuredHeight ?? limit.height, limit.height)
        // Prefer above when the card fits. Only overlap if neither side fits.
        let above = spaceAbove >= height || (spaceBelow < height && preferAbove)
        let y = above ? area.minY + max(spaceAbove - height, 0) : area.maxY - max(
            spaceBelow,
            height,
        )
        let frame = CGRect(x: area.minX, y: y, width: area.width, height: height)
        return Layout(frame: frame, above: above, tipX: tipX)
    }
}
