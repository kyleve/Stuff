import SwiftUI
import WhereCore

struct OnboardingPhotoConflicts: View {
    let flow: OnboardingFlowModel
    let conflict: PhotoHistoryConflicts

    var body: some View {
        let photo = flow.photo
        VStack(alignment: .leading) {
            Text(.photoConflictTitle).font(.headline)
            Text(conflict
                .isEmpty ? .photoConflictChanged : .photoConflictDescription)
            ForEach(conflict.affectedDays.sorted(), id: \.self) { day in
                OnboardingPhotoDayConflict(photo: photo, conflict: conflict, day: day)
            }
            if !conflict.primaryRegions.isEmpty {
                OnboardingPhotoPickConflict(flow: flow, conflict: conflict)
            }
        }
    }
}

private struct OnboardingPhotoPickConflict: View {
    let flow: OnboardingFlowModel
    let conflict: PhotoHistoryConflicts

    var body: some View {
        @Bindable var photo = flow.photo
        Toggle(isOn: $photo.useReviewedPicks) { Text(.photoConflictPicks) }
        LabeledContent(
            String(localized: .photoConflictExisting),
            value: conflict.primaryRegions.map(\.region.localizedName)
                .joined(separator: ", "),
        )
        LabeledContent(
            String(localized: .photoConflictReviewed),
            value: flow.selection.selectedRegions.map(\.localizedName)
                .joined(separator: ", "),
        )
    }
}

#if DEBUG
    #Preview { OnboardingView.snapshotPreviews }
#endif
