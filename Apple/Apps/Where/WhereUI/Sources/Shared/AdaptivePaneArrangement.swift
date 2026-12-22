import CoreGraphics

/// Chooses a layout from available space and active reserved regions, without device or angle
/// checks.
enum AdaptivePaneArrangement: Equatable {
    case compact
    case columns(browseWidth: CGFloat, spacing: CGFloat)

    static func resolve(
        geometry: AdaptivePaneGeometry,
        style: WhereStylesheet.AdaptivePaneStyle,
    ) -> Self {
        guard style.panes == .multiple else { return .compact }
        let content = geometry.contentBounds
        guard content.width >= style.minimumDetailWidth,
              content.height >= style.minimumPaneHeight
        else { return .compact }

        let divisions = geometry.regions.filter {
            $0.isActive && $0.kind == .division && $0.frame.intersects(content)
        }
        guard divisions.count <= 1 else { return .compact }
        if let division = divisions.first, division.frame.height >= division.frame.width {
            let gap = division.frame.intersection(content)
            let leftWidth = gap.minX - content.minX
            let rightWidth = content.maxX - gap.maxX
            let browseWidth = geometry.layoutDirection == .leftToRight ? leftWidth : rightWidth
            let detailWidth = geometry.layoutDirection == .leftToRight ? rightWidth : leftWidth
            guard browseWidth >= style.minimumControlsWidth, detailWidth >= style.minimumDetailWidth
            else { return .compact }
            return .columns(browseWidth: browseWidth, spacing: gap.width)
        }

        let maximumBrowseWidth = content.width - style.minimumDetailWidth
        guard maximumBrowseWidth >= style.minimumControlsWidth else { return .compact }
        let preferredWidth = divisions.isEmpty ? style.minimumControlsWidth : content.width / 2
        let browseWidth = min(maximumBrowseWidth, max(style.minimumControlsWidth, preferredWidth))
        return .columns(browseWidth: browseWidth, spacing: 0)
    }
}
