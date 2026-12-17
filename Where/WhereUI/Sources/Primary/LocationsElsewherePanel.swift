import SwiftUI

/// The list grows upward until it runs out of room in the browse pane.
/// Keep the row outside the moving layer so its hit target stays put.
struct LocationsElsewherePanel: ViewModifier {
    let report: YearReportModel
    let navigation: LocationsView.Navigation
    @Environment(\.stylesheet) private var stylesheet
    @GestureState(resetTransaction: .init(animation: .snappy)) private var drag: CGFloat = 0
    @State private var panelHeight: CGFloat = 0

    private var style: WhereStylesheet.ElsewherePanelStyle {
        stylesheet.elsewherePanel
    }

    private var isExpanded: Bool {
        report.hasElsewhere && navigation.isElsewhereExpanded
    }

    private var progress: CGFloat {
        let start: CGFloat = isExpanded ? 1 : 0
        guard panelHeight > 0 else { return start }
        return min(1, max(0, start - drag / panelHeight))
    }

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            content
                .scaleEffect(1 - (1 - (style.recessionScale ?? 1)) * progress)
                .opacity(1 - (1 - style.primaryOpacity) * progress)
                .overlay(alignment: .bottom) {
                    // An offscreen blend layer can leave an empty accessibility element
                    // over the tab bar. Mount the fade only while revealing the cards.
                    if isExpanded || drag < 0 {
                        ElsewhereFade(progress: progress, panelHeight: panelHeight)
                            .transition(.opacity)
                    }
                }
                .compositingGroup()
                .allowsHitTesting(!isExpanded)
                .accessibilityHidden(isExpanded)
                .overlay(alignment: .bottom) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: dismiss)
                        .allowsHitTesting(isExpanded)
                        .accessibilityHidden(true)
                        .overlay(alignment: .bottom) {
                            if isExpanded || drag < 0 {
                                ElsewherePanelSurface(
                                    report: report,
                                    navigation: navigation,
                                )
                                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                                    panelHeight = $0
                                }
                                .offset(y: panelHeight * (1 - progress))
                                .opacity(isExpanded || panelHeight > 0 ? 1 : 0)
                                .allowsHitTesting(isExpanded)
                                .accessibilityHidden(!isExpanded)
                                .accessibilityAction(.escape, dismiss)
                                .transition(style.transition)
                            }
                        }
                        .clipped()
                }
            if report.hasElsewhere {
                ElsewhereButton(
                    days: report.elsewhereDayCount,
                    isExpanded: isExpanded,
                    progress: progress,
                    toggle: toggle,
                )
                .highPriorityGesture(dragRow, isEnabled: style.recessionScale != nil)
                .padding(.horizontal)
                .padding(.vertical, stylesheet.spacing.medium)
                .whereContentRoot()
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: isExpanded) { _, expanded in expanded }
    }

    private var dragRow: some Gesture {
        DragGesture()
            .updating($drag) { value, offset, _ in
                let movement = value.translation
                offset = abs(movement.height) > abs(movement.width) ? movement.height : 0
            }
            .onEnded { value in
                if style.shouldToggle(
                    translation: value.translation,
                    panelHeight: panelHeight,
                    isExpanded: isExpanded,
                ) {
                    toggle()
                }
            }
    }

    private func toggle() {
        if isExpanded {
            dismiss()
        } else {
            withAnimation(style.animation) { navigation.isElsewhereExpanded = true }
        }
    }

    private func dismiss() {
        withAnimation(style.animation) { navigation.closeElsewhere() }
    }
}

/// Fade the primary cards into the shared Locations paper before the first Elsewhere
/// card. Erase only the covered area so shadows and scrolling content can still
/// extend beyond the browse pane when the panel is closed.
private struct ElsewhereFade: View {
    let progress: CGFloat
    let panelHeight: CGFloat
    @Environment(\.stylesheet.elsewherePanel) private var style

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: style.fadeHeight)
            Color.black.frame(height: panelHeight)
        }
        .offset(y: style
            .recessionScale == nil ? 0 : (style.fadeHeight + panelHeight) * (1 - progress))
        .opacity(progress)
        .blendMode(.destinationOut)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ElsewherePanelSurface: View {
    let report: YearReportModel
    @Bindable var navigation: LocationsView.Navigation
    @Environment(\.stylesheet.elsewherePanel) private var style

    var body: some View {
        ElsewhereContent(
            report: report,
            model: report.elsewhere,
            presentation: .panel,
            selection: $navigation.elsewhereRegion,
        )
        .animation(
            style.animation,
            value: report.elsewhere.content(for: report.selectedYear) != nil,
        )
    }
}

#if DEBUG
    #Preview { LocationsView.snapshotPreviews }
#endif
