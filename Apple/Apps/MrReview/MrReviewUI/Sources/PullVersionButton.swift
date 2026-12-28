import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullVersionButton: View {
    let reader: PullReader
    let latest: PullReview
    let changes: PullVersionChanges
    let loading: Bool
    let open: () -> Void
    @State private var presenting = false

    var body: some View {
        Button { presenting = true } label: {
            VersionLabel()
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .accessibilityLabel("New version")
        .accessibilityHint("Preview changes without leaving your place.")
        .help("See what changed in the new version")
        .disabled(loading)
        .popover(isPresented: $presenting) {
            PullVersionPreview(
                reader: reader,
                latest: latest,
                changes: changes,
                loading: loading,
                open: open,
            )
            .presentationCompactAdaptation(.popover)
        }
    }
}

private struct VersionLabel: View {
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: style.version.labelGap) {
                Image(systemSymbol: .clockArrowCirclepath)
                Text("New version")
                Image(systemSymbol: .chevronDown).imageScale(.small)
            }
            Text("New version")
            Image(systemSymbol: .clockArrowCirclepath)
        }
        .lineLimit(1)
        .font(ReviewFont.callout.weight(.semibold))
        .foregroundStyle(.tint)
    }
}
