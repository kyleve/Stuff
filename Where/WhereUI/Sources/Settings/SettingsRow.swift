import SFSafeSymbols
import SwiftUI
import UIKit

/// Opens the system Settings app, shared by the settings sub-screens that guide
/// the user there (location permission, notification permission).
@MainActor
func openSystemSettings(_ openURL: OpenURLAction) {
    guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
    openURL(url)
}

extension EnvironmentValues {
    /// The setting a search deep-link is currently flashing, injected by
    /// ``SettingsFocusScope`` and read by ``SettingsRowModifier`` so the matching
    /// row tints briefly. `nil` when nothing is highlighted.
    @Entry var settingsHighlight: SettingsFocus?
}

extension View {
    /// Tags a settings row with its ``SettingsItem`` so a search deep-link can
    /// scroll to it and flash it. Applies `.id(SettingsFocus(item))` (the scroll
    /// address) and a flash background driven by `\.settingsHighlight`. Taking
    /// `some SettingsItem` means a row can't be tagged with a non-item value.
    func settingsRow(
        _ item: some SettingsItem,
        restingBackground: SettingsRowRestingBackground = .grouped,
    ) -> some View {
        modifier(SettingsRowModifier(
            focus: SettingsFocus(item),
            restingBackground: restingBackground,
        ))
    }

    /// Tags this row only when it is the canonical search result for a setting.
    /// Repeated device sections render the same labels, but search must have one
    /// stable scroll destination rather than several views sharing one id.
    @ViewBuilder
    func settingsRow(_ item: some SettingsItem, when isSearchTarget: Bool) -> some View {
        if isSearchTarget {
            settingsRow(item)
        } else {
            self
        }
    }
}

enum SettingsRowRestingBackground: Equatable {
    case grouped
    case clear

    var color: Color {
        switch self {
            case .grouped: Color(.secondarySystemGroupedBackground)
            case .clear: .clear
        }
    }
}

/// Applies the scroll id + flash background for a tagged settings row. The flash
/// tint (accent) and the restored grouped-row background (a system role) stay
/// inline here, not in the stylesheet, per the "no adaptive/accent colors in the
/// sheet" rule.
struct SettingsRowModifier: ViewModifier {
    let focus: SettingsFocus
    let restingBackground: SettingsRowRestingBackground

    @Environment(\.settingsHighlight) private var highlight

    private var isHighlighted: Bool {
        highlight == focus
    }

    func body(content: Content) -> some View {
        content
            .id(focus)
            .listRowBackground(background)
            .overlay {
                if restingBackground == .clear {
                    Color.accentColor
                        .opacity(isHighlighted ? 0.25 : 0)
                        .allowsHitTesting(false)
                }
            }
    }

    private var background: some View {
        // Ordinary settings rows keep the system grouped fill; marketing rows
        // opt into clear so their page background can show through.
        isHighlighted ? Color.accentColor.opacity(0.25) : restingBackground.color
    }
}

/// Wraps a settings sub-screen's scrollable content so a search deep-link can
/// scroll a focused row into view and flash it. Owns the highlight state, injects
/// it into the environment for ``SettingsRowModifier``, and honors Reduce Motion
/// (no fade — still scrolls and shows a brief static highlight).
struct SettingsFocusScope<Content: View>: View {
    let focus: SettingsFocus?
    let isReady: Bool
    let content: Content

    private struct Reveal {
        let focus: SettingsFocus
        var isHighlighted = true

        func highlight(for target: SettingsFocus?) -> SettingsFocus? {
            isHighlighted && focus == target ? focus : nil
        }
    }

    @State private var reveal: Reveal?
    @State private var hasScrollLayout = false
    @Environment(\.stylesheet) private var stylesheet

    init(
        focus: SettingsFocus?,
        revealWhen isReady: Bool = true,
        @ViewBuilder content: () -> Content,
    ) {
        self.focus = focus
        self.isReady = isReady
        self.content = content()
    }

    var body: some View {
        let target = isReady && hasScrollLayout ? focus : nil
        ScrollViewReader { proxy in
            content
                .environment(\.settingsHighlight, reveal?.highlight(for: target))
                // An offscreen row may only mount after we scroll to it. Wait for the
                // form to lay out its content instead of waiting for that row to appear.
                .onScrollGeometryChange(for: Bool.self) {
                    $0.containerSize.height > 0 && $0.contentSize.height > 0
                } action: { _, ready in
                    hasScrollLayout = ready
                }
                // A split detail can stay mounted when search selects another row on
                // the same page. Returning from a push should leave the same row alone.
                .task(id: target) {
                    guard !Task.isCancelled, reveal?.focus != target else { return }
                    reveal = nil
                    guard let target else { return }
                    await highlight(target, using: proxy)
                }
                .onDisappear { reveal?.isHighlighted = false }
        }
    }

    private func highlight(_ focus: SettingsFocus, using proxy: ScrollViewProxy) async {
        let settings = stylesheet.settings
        let animation = settings.flashAnimation
        withAnimation(animation) {
            proxy.scrollTo(focus, anchor: .center)
            reveal = Reveal(focus: focus)
        }

        do {
            try await Task.sleep(for: settings.flashDuration)
        } catch {
            return
        }
        guard !Task.isCancelled else { return }
        withAnimation(animation) { reveal?.isHighlighted = false }
    }
}

#if DEBUG
    #Preview {
        SettingsFocusScope(
            focus: SettingsFocus(DevicesSettingsView.Item.automaticRecording),
        ) {
            List {
                Label(
                    String(localized: .settingsDevicesAutomaticRecording),
                    systemSymbol: .locationFill,
                )
                .settingsRow(DevicesSettingsView.Item.automaticRecording)
            }
        }
        .whereBroadwayRoot()
    }
#endif
