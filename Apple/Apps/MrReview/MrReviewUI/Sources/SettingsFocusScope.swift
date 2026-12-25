import SwiftUI

extension EnvironmentValues {
    @Entry fileprivate var highlightedSetting: SettingsRoute?
}

extension View {
    func settingsRow(_ target: SettingsRoute) -> some View {
        modifier(SettingsRow(target: target))
    }
}

private struct SettingsRow: ViewModifier {
    let target: SettingsRoute
    @Environment(\.highlightedSetting) private var highlighted
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content.id(target)
            .listRowBackground(highlighted == target ? style.settings.highlight : nil)
    }
}

/// A search hit can be below the fold. Wait for the form to lay out, since
/// the requested row itself may only be created after scrolling to it.
struct SettingsFocusScope<Content: View>: View {
    let route: SettingsRoute
    @ViewBuilder let content: () -> Content
    @Environment(\.reviewStyle) private var style
    @State private var ready = false
    @State private var revealed: SettingsRoute?
    @State private var highlighted: SettingsRoute?

    var body: some View {
        let target: SettingsRoute? = ready && route != .page(route.page) ? route : nil
        ScrollViewReader { proxy in
            content()
                .environment(\.highlightedSetting, highlighted)
                .onScrollGeometryChange(for: Bool.self) {
                    $0.containerSize.height > 0 && $0.contentSize.height > 0
                } action: { _, laidOut in ready = laidOut }
                .task(id: target) {
                    guard !Task.isCancelled, ready, revealed != target else { return }
                    revealed = target
                    highlighted = nil
                    guard let target else { return }
                    withAnimation(style.settings.flash) {
                        proxy.scrollTo(target, anchor: .center)
                        highlighted = target
                    }
                    do { try await Task.sleep(for: style.settings.flashDuration) }
                    catch { return }
                    guard !Task.isCancelled else { return }
                    withAnimation(style.settings.flash) { highlighted = nil }
                }
                .onDisappear { highlighted = nil }
        }
    }
}
