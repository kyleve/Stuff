import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullVersionPreview: View {
    let reader: PullReader
    let latest: PullReview
    let changes: PullVersionChanges
    let loading: Bool
    let open: () -> Void
    @Environment(\.reviewStyle) private var style
    @Environment(\.localProgress) private var local
    @State private var contentHeight: CGFloat?

    var body: some View {
        let metrics = style.version
        let height = min(contentHeight ?? metrics.listHeight, metrics.listHeight)
        VStack(spacing: metrics.sectionGap) {
            ScrollView {
                VersionDetails(reader: reader, latest: latest, changes: changes, local: local)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: {
                        contentHeight = $0
                    }
            }
            .frame(idealHeight: height, maxHeight: height)
            .scrollBounceBehavior(.basedOnSize)
            VersionActions(loading: loading, open: open)
        }
        .padding(metrics.inset)
        .frame(idealWidth: metrics.width, maxWidth: metrics.width)
        .background(style.deck.surface)
    }
}

private struct VersionDetails: View {
    let reader: PullReader
    let latest: PullReview
    let changes: PullVersionChanges
    let local: LocalProgress?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let reviewed = reviewedIDs
        VStack(alignment: .leading, spacing: style.version.sectionGap) {
            VersionHeading(count: changes.files.count, reviewed: reviewed.count)
            VersionCommits(previous: reader.review, latest: latest)
            if !changes.files.isEmpty {
                VersionFiles(files: changes.files, current: reader.topFile, reviewed: reviewed)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var reviewedIDs: Set<PullFile.ID> {
        guard let local else { return [] }
        // A queued decision can direct navigation before the mini confirms it.
        // A refreshed historical row can already be back in Remaining. The
        // server only offers a comparison if it has a previous review mark.
        let source = ProgressReview.pull(reader.destination())
        return Set(changes.files.compactMap { file in
            guard let id = file.previousID, let row = local.file(id),
                  row.target.review == source, row.state == .reviewed || row.canCompare,
                  !row.withdrawn,
                  !local.waiting(id), !local.needsAttention(id) else { return nil }
            return id
        })
    }
}

private struct VersionHeading: View {
    let count: Int
    let reviewed: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.version.labelGap) {
            Text(verbatim: title)
                .font(ReviewFont.sectionTitle)
                .accessibilityAddTraits(.isHeader)
            if reviewed > 0 {
                Text(verbatim: count == 1 ? "You reviewed this file." :
                    "You reviewed \(reviewed.formatted()) of these files.")
                    .font(ReviewFont.subheadline)
                    .foregroundStyle(style.deck.muted)
            }
        }
    }

    private var title: String {
        switch count {
            case 0: "Files unchanged"
            case 1: "1 file changed"
            default: "\(count.formatted()) files changed"
        }
    }
}

private struct VersionCommits: View {
    let previous: PullReview
    let latest: PullReview

    var body: some View {
        let before = previous.diff
        let after = latest.diff
        if before.head != after.head {
            VersionRange(from: before.head, to: after.head)
        } else if before.base != after.base {
            VersionRange(label: "Base", from: before.base, to: after.base)
        } else if before.mergeBase != after.mergeBase {
            VersionRange(label: "Merge base", from: before.mergeBase, to: after.mergeBase)
        } else if previous.metadata.summary.baseRef != latest.metadata.summary.baseRef {
            // Two target branches can point to the same commit.
            VersionRange(
                label: "Base",
                from: previous.metadata.summary.baseRef,
                to: latest.metadata.summary.baseRef,
                abbreviate: false,
            )
        }
    }
}

private struct VersionRange: View {
    var label: String?
    let from: String
    let to: String
    var abbreviate = true
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let width = max(8, from.commonPrefix(with: to).count + 1)
        let old = abbreviate ? String(from.prefix(width)) : from
        let new = abbreviate ? String(to.prefix(width)) : to
        HStack(spacing: style.version.rowGap) {
            if let label {
                Text(verbatim: label)
            }
            Text(verbatim: old)
            Image(systemSymbol: .arrowRight)
            Text(verbatim: new).fontWeight(.semibold).foregroundStyle(style.deck.ink)
        }
        .font(ReviewFont.subheadline.monospaced())
        .foregroundStyle(style.deck.muted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(label ?? "Commit") changed from \(old) to \(new)"))
    }
}

private struct VersionFiles: View {
    let files: [PullVersionChanges.File]
    let current: PullFile.ID?
    let reviewed: Set<PullFile.ID>

    var body: some View {
        let counts = files.reduce(into: [String: Int]()) { counts, file in
            counts[SidebarFileNames.name(file.path), default: 0] += 1
        }
        LazyVStack(spacing: 0) {
            ForEach(files.indices, id: \.self) { index in
                let file = files[index]
                let name = SidebarFileNames.name(file.path)
                VersionFileRow(
                    title: counts[name] == 1 ? name : file.path,
                    path: file.path,
                    reading: file.previousID != nil && file.previousID == current,
                    reviewed: file.previousID.map(reviewed.contains) == true,
                )
                Divider()
            }
        }
    }
}

private struct VersionFileRow: View {
    let title: String
    let path: String
    let reading: Bool
    let reviewed: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: style.version.rowGap) {
            Image(systemSymbol: .docText).foregroundStyle(style.deck.muted)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: style.version.rowGap) {
                    Text(verbatim: title).frame(maxWidth: .infinity, alignment: .leading)
                    badge
                }
                VStack(alignment: .leading, spacing: style.version.labelGap) {
                    Text(verbatim: title)
                    badge
                }
            }
        }
        .font(ReviewFont.callout)
        .padding(.vertical, style.version.labelGap)
        .frame(maxWidth: .infinity, minHeight: style.version.rowHeight, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: path))
        .accessibilityValue(Text(verbatim: status))
    }

    private var status: String {
        [reading ? "Reading now" : nil, reviewed ? "Reviewed" : nil].compactMap(\.self)
            .joined(separator: " · ")
    }

    @ViewBuilder private var badge: some View {
        if !status.isEmpty {
            Text(verbatim: status).font(ReviewFont.caption.weight(.semibold)).foregroundStyle(.tint)
        }
    }
}

private struct VersionActions: View {
    let loading: Bool
    let open: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: style.version.sectionGap) { buttons }
            VStack(spacing: style.version.rowGap) { buttons }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .font(ReviewFont.headline)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }

    private var buttons: VersionButtons {
        VersionButtons(loading: loading, open: open)
    }
}

private struct VersionButtons: View {
    let loading: Bool
    let open: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button("Keep reading", role: .cancel) { dismiss() }
            .buttonStyle(.borderless)
            .tint(.secondary)
            .keyboardShortcut(.cancelAction)
        Button("Open latest") {
            dismiss()
            open()
        }
        .buttonStyle(.borderedProminent)
        .disabled(loading)
    }
}
