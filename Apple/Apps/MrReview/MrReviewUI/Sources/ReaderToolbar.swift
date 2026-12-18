import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ReaderToolbar: ToolbarContent {
    @Bindable var reader: ReaderState
    @Environment(\.reviewStyle) private var style

    @Environment(\.horizontalSizeClass) private var width

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            if reader.canReturn {
                Button("Previous Passage", systemSymbol: .arrowUturnBackward) { reader.back() }
                    .keyboardShortcut("[")
            }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            ReadingSizeMenu()
            if !reader.placed.isEmpty {
                Button(
                    reader.focusOnly ? "Show Full Plan" : "Focus Only",
                    systemSymbol: reader
                        .focusOnly ? .line3HorizontalDecreaseCircleFill :
                        .line3HorizontalDecreaseCircle,
                ) {
                    reader.toggleFocus()
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
            if !reader.marks.isEmpty {
                Button("Focus Areas", systemSymbol: .scope) { reader.showingFocus = true }
                    .keyboardShortcut("j", modifiers: [.command, .shift])
            }
        }
        if reader.placed.count > 1 {
            ToolbarItemGroup(placement: width == .compact ? .bottomBar : .primaryAction) {
                Button("Previous Focus Area", systemSymbol: .chevronUp) { step(-1) }
                    .keyboardShortcut(.upArrow, modifiers: [.option, .command])
                Button("Next Focus Area", systemSymbol: .chevronDown) { step(1) }
                    .keyboardShortcut(.downArrow, modifiers: [.option, .command])
            }
        }
    }

    private func step(_ direction: Int) {
        withAnimation(style.reader.animateNavigation ? .default : nil) { reader.step(direction) }
    }
}

struct FocusList: View {
    @Bindable var reader: ReaderState
    @Environment(\.reviewStyle) private var style
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(reader.marks) { mark in
                if let target = mark.target {
                    Button { reader.jump(mark) } label: {
                        VStack(alignment: .leading) {
                            Text("Focus \(mark.number)").font(style.mark.label)
                                .foregroundStyle(style.mark.tint)
                            PlanFocusText(note: mark.item, index: reader.focusNotes)
                                .foregroundStyle(.primary)
                            if let page = reader.content.pages
                                .first(where: { $0.id == target.page })
                            {
                                Text(page.path).font(ReviewFont.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading) {
                        Text("Unplaced · \(mark.number)").font(style.mark.label)
                        PlanFocusText(note: mark.item, index: reader.focusNotes)
                        if let excerpt = mark.item.excerpt {
                            Text(verbatim: excerpt).italic()
                        }
                        Text(mark.item.issue ?? "This note has no matching passage.")
                            .font(ReviewFont.caption)
                        if let page = reader.content.pages
                            .first(where: { $0.id == mark.item.sourcePageID })
                        {
                            Text(page.path + (mark.item.sourceLine.map { " · line \($0)" } ?? ""))
                                .font(ReviewFont.caption.monospaced()).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .conversationList()
            .navigationTitle("Focus Areas")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
