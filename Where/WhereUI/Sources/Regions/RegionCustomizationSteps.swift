import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

struct RegionCustomizationActions {
    let nextTitle: LocalizedStringResource
    let back: () -> Void
    let next: () -> Void
}

/// Owns the position in the draft. Each host supplies the editor and navigation controls.
struct RegionCustomizationSteps<Editor: View, Controls: ViewModifier>: View {
    @Bindable var draft: PrimaryRegionDraft
    let onBack: () -> Void
    let onFinish: () -> Void
    @ViewBuilder let editor: (Region, Binding<RegionAppearance>) -> Editor
    let controls: (RegionCustomizationActions) -> Controls

    @State private var index = 0
    @Environment(\.stylesheet) private var stylesheet

    private var regions: [Region] {
        draft.selectedRegions
    }

    var body: some View {
        Group {
            if let region = currentRegion {
                editor(region, $draft[appearanceFor: region])
                    .id(region)
                    .transition(.opacity)
            } else {
                ContentUnavailableView(
                    String(localized: .regionPickerTitle),
                    systemSymbol: .map,
                    description: Text(String(localized: .regionPickerSubtitle)),
                )
            }
        }
        .animation(stylesheet.motion.captionFade, value: index)
        .navigationTitle(currentRegion?.localizedName ?? String(localized: .regionCustomizeTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                RegionStepLabel(current: effectiveIndex + 1, total: regions.count)
            }
        }
        .modifier(controls(RegionCustomizationActions(
            nextTitle: isLast ? .commonDone : .onboardingNext,
            back: goBack,
            next: goNext,
        )))
    }

    /// `index` clamped into range, so a stale/out-of-range value can never
    /// strand the user — the empty state (`currentRegion == nil`) is reserved for
    /// a genuinely empty selection, which the current flow never reaches.
    private var effectiveIndex: Int {
        guard !regions.isEmpty else { return 0 }
        return min(max(index, 0), regions.count - 1)
    }

    private var currentRegion: Region? {
        regions.isEmpty ? nil : regions[effectiveIndex]
    }

    private var isLast: Bool {
        effectiveIndex >= regions.count - 1
    }

    private func goBack() {
        if effectiveIndex == 0 {
            onBack()
        } else {
            index = effectiveIndex - 1
        }
    }

    private func goNext() {
        if isLast {
            onFinish()
        } else {
            index = effectiveIndex + 1
        }
    }
}

private struct RegionStepLabel: View {
    let current: Int
    let total: Int

    var body: some View {
        Text(WhereFormat.regionCustomizeStep(
            current: current,
            total: total,
        ))
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.secondary)
    }
}

#if DEBUG
    #Preview { RegionCustomizeView.snapshotPreviews }
#endif
