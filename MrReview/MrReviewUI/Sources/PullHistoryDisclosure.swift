import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullHistoryDisclosure: View {
    let reader: PullReader

    var body: some View {
        DisclosureGroup {
            ForEach(reader.historyFiles.revisions, id: \.fileIDs) { archive in
                PullRevisionButton(reader: reader, archive: archive)
            }
        } label: {
            Label {
                VStack(alignment: .leading) {
                    Text("Plan history").font(ReviewFont.headline)
                    let count = reader.historyFiles.revisions.count
                    Text(count == 1
                        ? "1 revision · \(reader.historyFiles.count) files"
                        : "\(count) revisions · \(reader.historyFiles.count) files")
                        .font(ReviewFont.subheadline).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemSymbol: .clockArrowCirclepath)
            }
        }
    }
}

private struct PullRevisionButton: View {
    let reader: PullReader
    let archive: PullArchive

    var body: some View {
        let open = reader.openedArchives.contains(PullHistory.Key(archive))
        Button { reader.toggleArchive(archive) } label: {
            Label {
                VStack(alignment: .leading) {
                    Text(verbatim: archive.title).multilineTextAlignment(.leading)
                    Text(archive.created, style: .date).foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemSymbol: open ? .chevronDown : .chevronForward)
            }
        }
        .buttonStyle(.plain)
        .accessibilityValue(open ? "Expanded" : "Collapsed")
    }
}
