import RegionKit
import SwiftUI
import WhereCore

struct OnboardingPhotoDayConflict: View {
    @Bindable var photo: OnboardingPhotoHistory
    let conflict: PhotoHistoryConflicts
    let day: CalendarDay

    var body: some View {
        Toggle(isOn: $photo[useReviewed: day]) {
            Text(day.iso8601)
            let old = conflict.manualDays.first { $0.day == day }?
                .regions ?? []
            if !old.isEmpty {
                LabeledContent(
                    String(localized: .photoConflictExisting),
                    value: Region.inCanonicalOrder(old).map(\.localizedName)
                        .joined(separator: ", "),
                )
            }
            ForEach(conflict.priorPoints[day, default: []]) { point in
                if case let .photo(previous) = point.source {
                    LabeledContent(
                        String(localized: .photoConflictExisting),
                        value: "\(previous.region.localizedName), \(previous.day.iso8601)",
                    )
                }
            }
            let proposed = photo.review?.draft.report.days
                .first { $0.day == day }?.regions ?? []
            LabeledContent(
                String(localized: .photoConflictReviewed),
                value: Region.inCanonicalOrder(proposed)
                    .map(\.localizedName).joined(separator: ", "),
            )
        }
    }
}

#if DEBUG
    #Preview { OnboardingView.snapshotPreviews }
#endif
