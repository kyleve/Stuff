import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionMargin: ViewModifier {
    @Bindable var reader: DiscussionReader
    @Environment(\.reviewStyle) private var style

    private struct Request: Equatable {
        let summary: ReviewSummary?
        let revision: String?
        let digest: String?
        let earlier: String?
        let versionID: UUID
    }

    func body(content: Content) -> some View {
        let display = reader.display
        let request = Request(
            summary: reader.summary,
            revision: display?.revision?.id,
            digest: display?.reader.content.digest,
            earlier: display?.showingChanges == true ? display?.earlier?.id : nil,
            versionID: reader.versionID,
        )
        content
            .environment(\.discussionReader, reader)
            .toolbar {
                Button("Discussion and guidance", systemSymbol: .bubbleLeftAndBubbleRight) {
                    reader.presented.toggle()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .accessibilityValue(counts)
                Button("Review batch", systemSymbol: .tray) { reader.browse(.batch) }
            }
            .safeAreaInset(edge: .bottom) { DiscussionReturnBar(reader: reader) }
            .inspector(isPresented: $reader.presented) {
                DiscussionPanel(reader: reader)
                    .inspectorColumnWidth(ideal: style.discussion.marginWidth)
                    .presentationDetents([.medium, .large])
            }
            .task(id: reader.activityKey) { await reader.refreshActivity() }
            .task(id: request) {
                guard display != nil else { return }
                await reader.reload()
            }
            .onChange(of: reader.summary?.canWrite) { _, allowed in
                if allowed != true {
                    reader.closeEditor()
                    reader.unsaved = []
                }
            }
            .onChange(of: reader.discussion?.threads.flatMap(\.events).filter(\.isReply)
                .map(\.id))
            { old, new in
                guard let old, let new, !Set(new).isSubset(of: old) else { return }
                AccessibilityNotification.Announcement("New reply in plan discussion").post()
            }
    }

    private var counts: String {
        guard let discussion = reader.discussion else { return "Discussion unavailable" }
        return "\(discussion.threads.filter { !$0.resolved }.count) open, \(discussion.guidance.count) guidance notes"
    }
}

private struct DiscussionReturnBar: View {
    let reader: DiscussionReader

    var body: some View {
        if reader.picking {
            HStack {
                Text("Select words or choose a passage to attach here.")
                Button("Cancel") { reader.picking = false; reader.presented = true }
            }.padding().background(.background)
        } else if reader.canReturn {
            Button("Return to reading", systemSymbol: .arrowUturnBackward) {
                reader.returnToReading()
                reader.presented = false
            }
            .buttonStyle(.glass)
        }
    }
}

extension DiscussionEvent {
    fileprivate var isReply: Bool {
        if case .reply = action {
            true
        } else {
            false
        }
    }
}
