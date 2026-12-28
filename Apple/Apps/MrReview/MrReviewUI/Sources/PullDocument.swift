import MrReviewAPI
import SwiftUI

/// Keep scroll state and patch layout inside the document. Moving between
/// lines should not rebuild the file navigator, inspector or toolbar.
struct PullDocument: View {
    let reader: PullReader
    let patch: @MainActor (String, Int) async throws -> PullPatch
    let image: @MainActor (String, PullSide) async throws -> Data
    @State private var barHeight: CGFloat = 0

    var body: some View {
        let pending = reader.jumpPatch
        // A SwiftUI safe-area inset shrinks a wrapped UICollectionView. Give
        // the rows the full height and reserve the glass in its scroll insets.
        PullDocumentRows(
            reader: reader,
            patch: patch,
            image: image,
            barHeight: barHeight,
        )
        .id(ObjectIdentifier(reader))
        .modifier(ReadingKeys(navigation: reader.navigationID))
        .modifier(PullReadingControls(reader: reader, patch: patch))
        .overlay(alignment: .bottom) {
            ReviewBottomBar()
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                    barHeight = $0
                }
        }
        .overlay(alignment: .top) {
            if let pending, let index = reader.indices[pending.file] {
                OpeningPatch(path: reader.review.diff.files[index].path) {
                    reader.leaveLinkedPosition()
                }
            }
        }
        // An accessibility-sized file header can fill the viewport. Start an
        // exact heading request even when its loading row is still offscreen.
        .reviewRead(id: reader.documentJump?.navigation) {
            if let jump = reader.documentJump, jump.navigation == reader.navigationID,
               let section = reader.section(jump.file)
            {
                await reader.readDocument(section)
            }
        }
        .reviewRead(id: pending) {
            if let file = pending?.file, reader.jumpPatch == pending {
                await reader.load(file) { try await patch(file, $0) }
            }
        }
    }
}

private struct OpeningPatch: View {
    let path: String
    let cancel: () -> Void

    var body: some View {
        Button(action: cancel) {
            HStack {
                ProgressView().controlSize(.small)
                Text("Opening " + path).lineLimit(1).truncationMode(.middle)
                Text("Cancel")
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .background(.regularMaterial, in: Capsule())
        .padding()
    }
}
