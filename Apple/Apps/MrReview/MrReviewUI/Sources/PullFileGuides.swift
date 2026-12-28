import SwiftUI

/// Draw only the visible branches. Beyond the rail's indentation budget,
/// follow the nearest parents while keeping every size bar at the same origin.
struct PullFileGuides: View {
    let row: PullFileTree.Row
    let path: [PullFileTree.Folder]
    let rail: Bool
    let selected: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let layout = style.files[rail: rail]
        Canvas { context, size in
            if selected {
                let shape = Path(
                    roundedRect: CGRect(origin: .zero, size: size),
                    cornerRadius: layout.radius,
                )
                context.fill(shape, with: .color(style.files.highlight))
                if rail || style.sidebar.selectionBorder > 0 {
                    context.clip(to: shape)
                    let edge = CGRect(
                        x: 0,
                        y: 0,
                        width: style.files.rail.selectionWidth,
                        height: size.height,
                    )
                    context.fill(Path(edge), with: .color(style.files.tint))
                }
            }
            ancestors(layout, height: size.height, in: context)
        }
        .flipsForRightToLeftLayoutDirection(true)
        .allowsHitTesting(false)
    }

    private func ancestors(
        _ layout: MrReviewStylesheet.Files.Layout,
        height: CGFloat,
        in context: GraphicsContext,
    ) {
        // The rail reserves one last guide before its bars. In the tree that
        // same space belongs to the file icon once indentation reaches its cap.
        let extra = rail && row.file != nil ? 1 : 0
        let first = max(0, row.depth - layout.depthLimit - extra)
        for level in first ..< row.depth {
            let immediate = level == row.depth - 1
            let last = row.ends.contains(level)
            if last && !immediate {
                continue
            }
            let x = layout.guideOrigin + CGFloat(level - first) * layout.indent
            let active = path.indices.contains(level) && path[level] == row.ancestors[level]
            var branch = Path()
            branch.move(to: CGPoint(x: x, y: 0))
            branch.addLine(to: CGPoint(x: x, y: last ? height / 2 : height))
            if immediate, row.file != nil, rail {
                branch.move(to: CGPoint(x: x, y: height / 2))
                branch.addLine(to: CGPoint(x: layout.barOrigin - layout.gap, y: height / 2))
            }
            stroke(branch, active: active, in: context)
        }
        if row.expanded, let folder = row.folder {
            let x = layout.guideOrigin + CGFloat(min(row.depth, layout.depthLimit)) * layout.indent
            var stem = Path()
            stem.move(to: CGPoint(x: x, y: (height + layout.chevron) / 2))
            stem.addLine(to: CGPoint(x: x, y: height))
            stroke(stem, active: path.contains(folder), in: context)
        }
    }

    private func stroke(_ line: Path, active: Bool, in context: GraphicsContext) {
        let ink = active && rail ? style.files.tint.opacity(style.files.rail.guideOpacity) : style
            .files.guide
        context.stroke(line, with: .color(ink), lineWidth: style.files.guideWidth)
    }
}
