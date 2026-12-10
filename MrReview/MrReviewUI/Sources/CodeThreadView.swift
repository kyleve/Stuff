import MrReviewAPI
import SwiftUI

struct CodeThreadView: View {
    @Environment(\.horizontalSizeClass) private var width
    let reader: PullReader
    let code: CodeReader
    let id: String
    @State private var confirming: CodeThread?

    var body: some View {
        ScrollViewReader { proxy in
            List {
                if let thread = code.feedback?.threads.first(where: { $0.id == id }) {
                    Section(thread.status) {
                        Text(verbatim: thread.path)
                        if let commit = thread.originalCommit {
                            Text("Original commit \(commit)").textSelection(.enabled)
                        }
                        if let lines = thread.originalLines {
                            Text("Original lines \(lines.lowerBound)–\(lines.upperBound)")
                        }
                        if !thread.quote.isEmpty {
                            Text(verbatim: thread.quote).font(.callout.monospaced())
                                .textSelection(.enabled)
                        }
                        if let anchor = code.anchor(for: thread) {
                            Button("Show in this comparison") {
                                if width == .compact {
                                    code.presented = false
                                }
                                reader.go(anchor.destination)
                            }
                        } else {
                            Text(
                                "No exact placement in this comparison. The original discussion stays on GitHub.",
                            )
                        }
                        ShareLink("Share Mr Review thread", item: code.link(thread).url)
                        if let url = thread.url {
                            Link("Open thread on GitHub", destination: url)
                        }
                    }
                    ForEach(thread.messages) { CodeMessageView(message: $0).id($0.id) }
                    Section {
                        if thread.canReply, let file = code.file(for: thread),
                           let anchor = code.anchor(for: thread) ?? reader.codeAnchor(file),
                           anchor.path.utf8.elementsEqual(thread.path.utf8)
                        {
                            Button("Draft GitHub reply") { code.edit(anchor, thread: id) }
                        }
                        if thread.resolved ? thread.canReopen : thread.canResolve {
                            Button(thread.resolved ? "Reopen on GitHub" : "Resolve on GitHub") {
                                confirming = thread
                            }
                            .disabled(!code.current || code.busy || code.issue != nil || code.state?
                                .issue != nil)
                        }
                    }
                } else {
                    Text("This thread is unavailable. Refresh to check GitHub.")
                }
            }
            .onAppear {
                if let message = code
                    .messageFocus
                {
                    proxy.scrollTo(message, anchor: .top); code.messageFocus = nil
                }
            }
        }
        .navigationTitle("GitHub thread")
        .confirmationDialog("Change this GitHub thread?", isPresented: Binding(
            get: { confirming != nil },
            set: {
                if !$0 {
                    confirming = nil
                }
            },
        ), presenting: confirming) { thread in
            Button(thread.resolved ? "Reopen on GitHub" : "Resolve on GitHub") {
                code.perform(.thread(UUID(), thread, resolve:!thread.resolved))
            }
        } message: { thread in
            Text("\(thread.path) · \(thread.status). This changes only the GitHub thread.")
        }
    }
}
