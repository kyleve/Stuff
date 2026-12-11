import MrReviewAPI
import SwiftUI

struct ProtocolSourceLink: View {
    let source: PullViewerSource
    let reader: PullReader?
    var repository: String?
    let open: (PullViewerSource) -> Void

    @Environment(\.reviewStyle) private var style

    private var diffAvailable: Bool {
        guard let reader, let fileID = source.fileID,
              let index = reader.indices[fileID] else { return false }
        let diff = reader.review.diff
        let file = diff.files[index]
        let blob = source.side == .old ? file.old : file.new
        return source.revision == (source.side == .old ? diff.mergeBase : diff.head) && blob?
            .rawPath.elementsEqual(source.path.utf8) == true
    }

    var body: some View {
        NavigationLink {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(verbatim: source.path).font(ReviewFont.headline)
                    Text(verbatim: "Excerpt · " + location).font(ReviewFont.caption)
                    Text(verbatim: source.text).font(style.reader.code)
                        .textSelection(.enabled)
                    if let name = reader?.review.repository.name ?? repository,
                       let url = PullReader.sourceURL(
                           repository: name,
                           revision: source.revision,
                           path: source.path,
                           lines: source.lines,
                       )
                    {
                        Link("Open full file on GitHub", destination: url)
                    }
                    if diffAvailable {
                        Button("Open in diff") { open(source) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding()
            }.navigationTitle("Pinned source")
        } label: {
            VStack(alignment: .leading) {
                Text(verbatim: source.path)
                Text(verbatim: location).font(ReviewFont.caption)
            }
        }
    }

    private var location: String {
        var parts = [source.side == .old ? "Before" : "After", String(source.revision.prefix(8))]
        if let lines = source.lines {
            parts
                .append(lines.lowerBound == lines
                    .upperBound ? "Line \(lines.lowerBound)" :
                    "Lines \(lines.lowerBound)–\(lines.upperBound)")
        }
        return parts.joined(separator: " · ")
    }
}

struct ViewerFallback: View {
    let manifest: PullViewerManifest
    let reader: PullReader?
    var repository: String?
    let open: (PullViewerSource) -> Void

    var body: some View {
        Section {
            ReviewProse(source: manifest.summary, collapsible: false)
        }
        if !manifest.sources.isEmpty {
            Section("Pinned sources") {
                ForEach(manifest.sources) { source in
                    ProtocolSourceLink(
                        source: source,
                        reader: reader,
                        repository: repository,
                        open: open,
                    )
                }
            }
        }
    }
}
