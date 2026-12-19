import SwiftUI
import UIKit

extension FocusedValues {
    @Entry var focusReader: (() -> Void)?
    @Entry var reviewNavigator: (() -> Void)?
    @Entry var reviewMovement: ReviewMovement?
    @Entry var reviewThreads: ThreadCommands?
}

extension EnvironmentValues {
    @Entry var changeMovement: ReviewMovement?
    @Entry var threadCommands: ThreadCommands?
}

struct ReviewMovement {
    let previous: (@MainActor () -> Void)?
    let next: (@MainActor () -> Void)?

    static func direction(_ key: KeyEquivalent, modifiers: EventModifiers) -> Int? {
        switch (key, modifiers) {
            case ("j", []), (.downArrow, [.command, .shift]): 1
            case ("k", []), (.upArrow, [.command, .shift]): -1
            default: nil
        }
    }
}

/// A selectable UIKit passage can own the insertion point while SwiftUI still
/// reports focus on its enclosing scroll view. Ask the actual responder before
/// handling a key. This also covers marked text during input composition.
@MainActor final class ReadingResponder: NSObject {
    private(set) var acceptsText = false

    static var editing: Bool {
        let probe = ReadingResponder()
        UIApplication.shared.sendAction(
            #selector(UIResponder.identifyReviewInput(_:)),
            to: nil,
            from: probe,
            for: nil,
        )
        return probe.acceptsText
    }

    func identify(_ responder: UIResponder) {
        acceptsText = responder is any UIKeyInput || responder is any UITextInput
    }
}

extension UIResponder {
    @objc fileprivate func identifyReviewInput(_ probe: ReadingResponder) {
        probe.identify(self)
    }
}

extension View {
    func reviewSceneValue<Value>(
        _ path: WritableKeyPath<FocusedValues, Value?>,
        _ value: Value?,
    ) -> some View {
        background { ReviewCommand(path: path, value: value) }
    }
}

/// A parked stack is still part of the window. Publish commands only from
/// the visible reader without changing the identity of its scrolling view.
private struct ReviewCommand<Value>: View {
    let path: WritableKeyPath<FocusedValues, Value?>
    let value: Value?
    @Environment(\.reviewActive) private var active
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        if active, enabled, let value {
            Color.clear.frame(width: 0, height: 0).focusedSceneValue(path, value)
        }
    }
}

/// Attach only to the scrolling surface. Search fields, selectable text,
/// inspectors and sheets own their own focus and native editing commands.
struct ReadingKeys: ViewModifier {
    let navigation: UUID
    @Environment(\.changeMovement) private var movement
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.reviewActive) private var active
    @Environment(\.isEnabled) private var enabled
    @FocusState private var focused: Bool

    private var canMove: Bool {
        active && enabled && !voiceOver
    }

    func body(content: Content) -> some View {
        content
            .focusable()
            .focused($focused)
            .focusedValue(\.reviewMovement, focused && canMove ? movement : nil)
            .reviewSceneValue(\.focusReader) { focused = true }
            .onChange(of: canMove) {
                if !canMove {
                    focused = false
                }
            }
            .onChange(of: navigation) { _, _ in
                if canMove, !ReadingResponder.editing {
                    focused = true
                }
            }
            .onKeyPress(keys: ["j", "k", .upArrow, .downArrow], phases: [.down, .repeat]) { press in
                guard focused, canMove, !ReadingResponder.editing,
                      let direction = ReviewMovement.direction(
                          press.key,
                          modifiers: press.modifiers,
                      ),
                      let run = direction > 0 ? movement?.next : movement?.previous
                else { return .ignored }
                run()
                return .handled
            }
    }
}

public struct ReviewCommands<Updates: View>: Commands {
    private let updates: Updates
    private let settingsAvailable: Bool
    @Environment(\.openWindow) private var openWindow
    @FocusedValue(\.focusReader) private var focusReader
    @FocusedValue(\.showReviewAbout) private var about
    @FocusedValue(\.reviewMovement) private var movement
    @FocusedValue(\.reviewNavigator) private var navigator
    @FocusedValue(\.reviewDecisions) private var decisions
    @FocusedValue(\.reviewThreads) private var threads

    public init(updates: Updates, settingsAvailable: Bool = false) {
        self.updates = updates
        self.settingsAvailable = settingsAvailable
    }

    public var body: some Commands {
        // Catalyst drops commands inserted after appInfo when we replace that
        // group for the custom About window. Keep both entries in the replacement.
        CommandGroup(replacing: .appInfo) {
            Button("About Mr Review") { about?() }.disabled(about == nil)
            updates
        }
        #if targetEnvironment(macCatalyst)
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { openWindow(value: SettingsWindowID.settings) }
                    .keyboardShortcut(",")
                    .disabled(!settingsAvailable)
            }
        #endif
        CommandMenu("Review") {
            Button("Files or Pages") { navigator?() }.disabled(navigator == nil)
                .keyboardShortcut("j")
            Button("Focus Reader") { focusReader?() }.disabled(focusReader == nil)
                .keyboardShortcut("l", modifiers: [.control, .command])
            // Keep arrow equivalents in the focused key handler. A global
            // shortcut can consume text selection before its action runs.
            if let movement {
                Button("Previous Change (K or ⇧⌘↑)") { movement.previous?() }
                    .disabled(movement.previous == nil)
                Button("Next Change (J or ⇧⌘↓)") { movement.next?() }
                    .disabled(movement.next == nil)
            } else {
                Button("Focus the reader to move with J and K") {}.disabled(true)
            }
            Divider()
            ThreadButtons(commands: threads, shortcuts: true, focusReader: focusReader)
            Divider()
            decision("Mark Reviewed", decisions?.mark, "m")
            decision("Skip", decisions?.skip, "s")
            decision("Next Remaining", decisions?.next, "n")
            decision("Undo Review Decision", decisions?.undo, "z")
        }
    }

    private func decision(
        _ fallback: String,
        _ command: ReviewDecisionCommand?,
        _ key: KeyEquivalent,
    ) -> some View {
        Button(command?.title ?? fallback) { command?.perform() }
            .disabled(command == nil)
            .keyboardShortcut(key, modifiers: [.control, .command])
    }
}
