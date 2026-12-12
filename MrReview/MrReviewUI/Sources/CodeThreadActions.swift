import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeThreadActions: View {
    let reader: PullReader
    let code: CodeReader
    let thread: CodeThread
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        if code.anchor(for: thread) == nil {
            Text("No exact placement in this comparison. The original discussion stays on GitHub.")
        }
        HStack {
            if thread.resolved ? thread.canReopen : thread.canResolve {
                ChangeCodeThread(code: code, thread: thread)
            }
            more
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule)
    }

    private var more: some View {
        Menu {
            if let anchor = code.anchor(for: thread) {
                Button("Show in this comparison") {
                    if width == .compact {
                        code.presented = false
                    }
                    reader.go(anchor.destination)
                }
            }
            ShareLink("Share Mr Review thread", item: code.link(thread).url)
            if let url = thread.url {
                Link("Open thread on GitHub", destination: url)
            }
        } label: { Label("Thread actions", systemSymbol: .ellipsis) }
            .labelStyle(.iconOnly)
    }
}

private struct ChangeCodeThread: View {
    let code: CodeReader
    let thread: CodeThread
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
        Button(thread.resolved ? "Reopen…" : "Resolve…") { confirmation.thread = thread }
            .disabled(!code.current || code.busy || code.issue != nil || code.state?.issue != nil)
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
