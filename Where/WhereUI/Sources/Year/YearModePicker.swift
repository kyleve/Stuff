import SFSafeSymbols
import SwiftUI

/// A floating Liquid Glass pill (Photos-style) switching the Your Year view
/// between calendar and timeline, with the selection sliding between segments.
struct YearModePicker: View {
    let mode: YearMode
    let select: (YearMode) -> Void

    @Namespace private var selection
    @MotionIsStatic private var isStatic
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let layout = stylesheet.yearModePicker.layout == .stacked
            ? AnyLayout(VStackLayout(spacing: stylesheet.spacing.xxSmall))
            : AnyLayout(HStackLayout(spacing: stylesheet.spacing.xxSmall))

        layout {
            ForEach(YearMode.allCases, id: \.self) { candidate in
                YearModeButton(
                    candidate: candidate,
                    mode: mode,
                    select: select,
                    selection: selection,
                )
            }
        }
        .padding(stylesheet.spacing.small)
        // A single selection capsule that follows the selected segment's frame,
        // so changing selection slides it across (rather than a per-segment
        // capsule fading in/out). Real black in light mode / white in dark — it
        // sits *above* the glass layer (below) so the glass doesn't frost it grey.
        .background {
            Capsule()
                .fill(Color.primary)
                .matchedGeometryEffect(id: mode, in: selection, isSource: false)
        }
        .background {
            Color.clear.glassEffect(.regular, in: .capsule)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: .yearSegmentPicker))
        .animation(isStatic ? nil : stylesheet.yearModePicker.motion.selection, value: mode)
    }
}

private struct YearModeButton: View {
    let candidate: YearMode
    let mode: YearMode
    let select: (YearMode) -> Void
    let selection: Namespace.ID

    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let isSelected = candidate == mode
        Button(action: { select(candidate) }) {
            Label(candidate.title, systemSymbol: candidate.systemSymbol)
                .labelStyle(.titleAndIcon)
                .imageScale(.large)
                .font(.subheadline.weight(.medium))
                // Keep the label at its intrinsic width so it never truncates
                // while the segment's frame animates.
                .fixedSize()
                .padding(.horizontal, stylesheet.spacing.medium)
                .padding(.vertical, stylesheet.spacing.small)
                // Contrast against the black/white selection capsule.
                .foregroundStyle(isSelected ? Color(.systemBackground) : Color.primary)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .matchedGeometryEffect(id: candidate, in: selection, isSource: true)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

#if DEBUG
    #Preview("Year view selector") {
        YearModePicker(mode: .calendar, select: { _ in })
            .padding()
            .whereBroadwayRoot()
    }
#endif
