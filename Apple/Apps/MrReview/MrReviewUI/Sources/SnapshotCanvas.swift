import SwiftUI

struct SnapshotCanvas: View {
    let before: CGImage?
    let after: CGImage?
    let difference: CGImage?
    let mode: SnapshotViewer.Mode
    let old: Bool
    @Binding var split: Double
    @Binding var zoom: CGFloat
    @Binding var offset: CGSize
    @GestureState private var pinch: CGFloat = 1
    @GestureState private var drag = CGSize.zero

    var body: some View {
        GeometryReader { area in
            let pair = mode == .pair && before != nil && after != nil
            let width = pair ? area.size.width / 2 : area.size.width
            let size = CGSize(width: width, height: area.size.height)
            let w = CGFloat(max(before?.width ?? 1, after?.width ?? 1))
            let h = CGFloat(max(before?.height ?? 1, after?.height ?? 1))
            let scale = min(width / w, size.height / h) * limited(zoom * pinch)
            HStack(spacing: 0) {
                if pair {
                    pane(before, "Before", size, w, h, scale)
                    pane(after, "After", size, w, h, scale)
                } else if mode == .wipe {
                    pane(after, "After", size, w, h, scale)
                        .overlay(alignment: .leading) {
                            pane(before, "Before", size, w, h, scale)
                                .mask(alignment: .leading) {
                                    Rectangle().frame(width: width * split)
                                }
                        }
                        .overlay(alignment: .leading) { divider(width) }
                } else if mode == .difference {
                    pane(difference, "Pixel difference", size, w, h, scale)
                } else {
                    let showOld = after == nil || (mode == .flip && old)
                    pane(showOld ? before : after, showOld ? "Before" : "After", size, w, h, scale)
                }
            }
            .coordinateSpace(name: "snapshotDivider")
            .simultaneousGesture(MagnifyGesture().updating($pinch) { value, state, _ in
                state = value.magnification
            }
            .onEnded { value in
                zoom = limited(zoom * value.magnification)
                if zoom == 1 {
                    offset = .zero
                }
            })
        }
    }

    private func limited(_ value: CGFloat) -> CGFloat {
        min(32, max(1, value))
    }

    private func pane(
        _ image: CGImage?,
        _ title: String,
        _ size: CGSize,
        _ w: CGFloat,
        _ h: CGFloat,
        _ scale: CGFloat,
    ) -> some View {
        let maxX = max(0, (w * scale - size.width) / 2)
        let maxY = max(0, (h * scale - size.height) / 2)
        let x = min(maxX, max(-maxX, offset.width + drag.width))
        let y = min(maxY, max(-maxY, offset.height + drag.height))
        return ZStack(alignment: .topLeading) {
            Color(uiColor: .systemBackground)
            if let image {
                Image(image, scale: 1, label: Text(title))
                    .interpolation(.none).resizable()
                    .frame(
                        width: CGFloat(image.width) * scale,
                        height: CGFloat(image.height) * scale,
                    )
                    .offset(
                        x: (size.width - w * scale) / 2 + x,
                        y: (size.height - h * scale) / 2 + y,
                    )
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            DragGesture().updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    offset = CGSize(
                        width: min(maxX, max(-maxX, offset.width + value.translation.width)),
                        height: min(maxY, max(-maxY, offset.height + value.translation.height)),
                    )
                },
            isEnabled: zoom > 1,
        )
    }

    private func divider(_ width: CGFloat) -> some View {
        Rectangle().fill(.tint).frame(width: 3)
            .frame(width: 36).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("snapshotDivider"))
                .onChanged { value in split = min(1, max(0, value.location.x / max(width, 1))) })
            .offset(x: width * split - 18)
    }
}
