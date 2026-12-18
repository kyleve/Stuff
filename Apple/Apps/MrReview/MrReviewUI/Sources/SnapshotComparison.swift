import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct SnapshotComparison: View {
    let reader: PullReader
    let file: PullFile
    @Environment(\.reviewStyle) private var style
    @State private var reserved: CGFloat?
    let load: @MainActor (PullSide) async throws -> Data
    @State private var before: SnapshotImage?
    @State private var after: SnapshotImage?
    @State private var oldFailure: String?
    @State private var newFailure: String?
    @State private var attempt = UUID()

    private var loaded: Bool {
        (file.old == nil || before != nil) && (file.new == nil || after != nil)
    }

    var body: some View {
        VStack(alignment: .leading) {
            if before != nil || after != nil {
                SnapshotViewer(
                    before: before,
                    after: after,
                    compact: reader.classification(file.id)?.level == .skim && !reader.expanded
                        .contains(file.id) && !reader.showEverything && reader.focus[file.id]?
                        .isEmpty != false,
                )
                .id(attempt)
            }
            if file.old != nil, before == nil {
                status(.old, oldFailure)
            }
            if file.new != nil, after == nil {
                status(.new, newFailure)
            }
            if oldFailure != nil || newFailure != nil {
                Button("Retry image", systemSymbol: .arrowClockwise) { attempt = UUID() }
            }
        }
        .frame(minHeight: before == nil && after == nil ? reserved ?? style.diff.imageHeight : nil)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            if before != nil || after != nil {
                reserved = height
            }
        }
        .onChange(of: loaded, initial: true) {
            reader.section(file.id)?.snapshotReady = loaded
        }
        // Lazy stacks can retain row state far beyond the viewport. Keep its
        // last height for scrolling, but release both decoded images and mask.
        .onDisappear {
            reader.section(file.id)?.snapshotReady = false
            before = nil
            after = nil
        }
        .task(id: attempt) {
            let request = attempt
            if file.old != nil, before == nil {
                await fetch(.old, request: request)
            }
            if !Task.isCancelled, file.new != nil, after == nil {
                await fetch(.new, request: request)
            }
        }
    }

    @ViewBuilder private func status(_ side: PullSide, _ error: String?) -> some View {
        let label = side == .old ? "Before" : "After"
        if let error {
            Text("\(label) unavailable. \(error)")
            if let url = reader.source(file, side: side) {
                Link("\(label) on GitHub", destination: url)
            }
        } else {
            ProgressView("Loading \(label)")
        }
    }

    private func fetch(_ side: PullSide, request: UUID) async {
        do {
            if side == .old {
                oldFailure = nil
            } else {
                newFailure = nil
            }
            let data = try await load(side)
            try Task.checkCancellation()
            let result = try await SnapshotImage.decode(data)
            guard attempt == request, !Task.isCancelled else { return }
            if side == .old {
                before = result
            } else {
                after = result
            }
        } catch {
            guard attempt == request, !Task.isCancelled else { return }
            if side == .old {
                oldFailure = error.localizedDescription
            } else {
                newFailure = error.localizedDescription
            }
        }
    }
}

struct SnapshotImage: Sendable {
    let pixels: SnapshotPixels
    let image: CGImage

    @concurrent static func decode(_ bytes: Data) async throws -> Self {
        let pixels = try SnapshotPixels(bytes)
        return try Self(pixels: pixels, image: pixels.image())
    }

    @concurrent func compare(_ old: Self) async throws -> SnapshotPixels.Difference {
        try pixels.difference(from: old.pixels)
    }
}
