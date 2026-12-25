import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeThreadActions: View {
    let reader: PullReader
    let code: CodeReader
    let thread: CodeThread
    @Environment(\.revealReview) private var revealReview

    @State private var confirmation = Confirmation()

    private struct Confirmation {
        var thread: CodeThread?
        var presented: Bool {
            get { thread != nil }
            set {
                if !newValue {
                    thread = nil
                }
            }
        }
    }

    var body: some View {
        Menu {
            if let anchor = code.anchor(for: thread) {
                Button("Show in this comparison") {
                    revealReview?()
                    reader.go(anchor.destination)
                }
            }
            ShareLink("Share Mr Review thread", item: code.link(thread).url)
            if let url = thread.url {
                Link("Open thread on GitHub", destination: url)
            }
            if thread.resolved ? thread.canReopen : thread.canResolve {
                Button(thread.resolved ? "Reopen…" : "Resolve…") { confirmation.thread = thread }
                    .disabled(!code.current || code.busy || code.issue != nil || code.state?
                        .issue != nil)
            }
        } label: { Label("Thread actions", systemSymbol: .ellipsis) }
            .menuIndicator(.hidden)
            .confirmationDialog(
                "Change this GitHub thread?",
                isPresented: $confirmation.presented,
                presenting: confirmation.thread,
            ) { captured in
                Button(captured.resolved ? "Reopen on GitHub" : "Resolve on GitHub") {
                    code.perform(.thread(UUID(), captured, resolve: !captured.resolved))
                }
            } message: { captured in
                Text("\(captured.path) · \(captured.status). This changes only the GitHub thread.")
            }
    }
}
