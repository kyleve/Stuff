import MrReviewAPI
import SwiftUI

struct PullSourceActions: View {
    let reader: PullReader
    let file: String
    let side: PullSide
    let line: Int
    let choose: (@escaping () -> Void) -> Void

    var body: some View {
        if let code = reader.code, let index = reader.indices[file] {
            let source = reader.review.diff.files[index]
            let anchor = reader.codeAnchor(source, side: side, lines: line ... line)
            if let anchor {
                Button("Comment on GitHub · Private draft") { choose { code.edit(anchor) } }
                    .accessibilityValue(side == .old ? "Before line \(line)" : "After line \(line)")
                Button("Ask privately") { choose { code.open(.question(anchor, nil)) } }
                if let start = code.rangeStart, start.target.fileID == file, start.side == side {
                    Button("Draft GitHub comment through here") {
                        choose {
                            reader.finishRange(file: source, side: side, line: line, ask: false)
                        }
                    }
                    Button("Ask privately through here") {
                        choose {
                            reader.finishRange(file: source, side: side, line: line, ask: true)
                        }
                    }
                }
                Button("Start range here") { choose { code.rangeStart = anchor } }
            }
        }
        if reader.classification(file) != nil {
            Button("Why this rule?") {
                choose { reader.explaining = .init(file: file, side: side, line: line) }
            }
        }
        ShareLink(
            "Share this line",
            item: reader.destination(file, side: side, lines: line ... line).url,
        )
    }
}
