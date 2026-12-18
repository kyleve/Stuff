import MrReviewAPI
import SwiftUI

struct ThreadCommands {
    var previous: (@MainActor () -> Void)?
    var next: (@MainActor () -> Void)?
    var reply: (@MainActor () -> Void)?
    var close: (@MainActor () -> Void)?

    @MainActor static func plan(_ reader: DiscussionReader) -> Self {
        let threads = reader.discussion?.threads ?? []
        let index = threads.firstIndex { reader.selected == .thread($0.id) }
        var commands = Self()
        if reader.presented {
            commands.close = { reader.presented = false }
        }
        guard reader.composer == nil else { return commands }
        if reader.presented, let index, !threads[index].resolved,
           reader.viewedVersion(for: threads[index]) != nil
        {
            commands.reply = { reader.reply(to: threads[index]) }
        }
        func jump(_ i: Int) -> (@MainActor () -> Void)? {
            guard threads.indices.contains(i) else { return nil }
            return { reader.open(.thread(threads[i].id), reveal: true) }
        }
        commands.previous = jump((index ?? threads.count) - 1)
        commands.next = jump((index ?? -1) + 1)
        return commands
    }

    @MainActor static func pull(_ reader: PullReader) -> Self? {
        guard let code = reader.code else { return nil }
        // A closed discussion needs only the count to enable the shortcuts.
        // Defer parsing comments until the first keyboard jump or opening the list.
        let count = code.feedback?.threads.count ?? 0
        let threads = code.presented ? code.discussion?.threadOrder ?? [] : []
        let index = threads.firstIndex { code.path.last == .thread($0.id) }
        var commands = Self()
        if code.presented {
            commands.close = { code.presented = false }
        }
        if code.presented, code.path.last != nil, index == nil {
            return commands
        }
        if code.presented, let index {
            let thread = threads[index]
            if let anchor = reader.replyAnchor(for: thread) {
                commands.reply = { code.edit(anchor, thread: thread.id) }
            }
        }
        func jump(_ i: Int) -> (@MainActor () -> Void)? {
            guard (0 ..< count).contains(i) else { return nil }
            return {
                guard let order = code.discussion?.threadOrder,
                      order.indices.contains(i) else { return }
                let thread = order[i]
                if let destination = code.anchor(for: thread)?
                    .destination
                {
                    reader.go(destination)
                }
                code.path = [.thread(thread.id)]
                code.presented = true
            }
        }
        commands.previous = jump((index ?? count) - 1)
        commands.next = jump((index ?? -1) + 1)
        return commands
    }
}

struct ThreadButtons: View {
    let commands: ThreadCommands?
    var shortcuts = false
    var focusReader: (() -> Void)?
    var body: some View {
        Button("Previous Thread") { commands?.previous?() }.disabled(commands?.previous == nil)
            .keyboardShortcut(shortcuts ? KeyboardShortcut("[", modifiers: [.control, .command]) :
                nil)
        Button("Next Thread") { commands?.next?() }.disabled(commands?.next == nil)
            .keyboardShortcut(shortcuts ? KeyboardShortcut("]", modifiers: [.control, .command]) :
                nil)
        Button("Draft Reply") { commands?.reply?() }.disabled(commands?.reply == nil)
            .keyboardShortcut(shortcuts ? KeyboardShortcut("r", modifiers: [.control, .command]) :
                nil)
        Button("Close Discussion") { commands?.close?(); focusReader?() }
            .disabled(commands?.close == nil)
            .keyboardShortcut(shortcuts ? KeyboardShortcut("d", modifiers: [.control, .command]) :
                nil)
    }
}
