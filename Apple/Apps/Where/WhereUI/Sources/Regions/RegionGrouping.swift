import RegionKit

/// Groups regions in the manual-day and planning pickers. The user's tracked
/// regions keep their saved order. Suggested regions and remaining choices keep catalog
/// order. The catch-all `.other` always stays with the remaining choices.
struct RegionGrouping: Equatable {
    /// The reference set (your regions / picks), filtered to `available`.
    let primary: [Region]
    /// Suggested non-primary regions offered by this picker.
    let suggested: [Region]
    /// Everything else (includes `.other`).
    let other: [Region]

    init(available: [Region], primary: [Region], suggested: Set<Region>) {
        let offered = Set(available)
        let primarySet = Set(primary)
        self.primary = primary.filter { offered.contains($0) }
        let suggestions = suggested.subtracting(primarySet).subtracting([.other])
        self.suggested = available.filter(suggestions.contains)
        other = available.filter { !primarySet.contains($0) && !suggestions.contains($0) }
    }

    /// True when both groups above "everything else" are empty, so a caller can
    /// open the collapsed "more" group up front rather than showing it empty.
    var hasNoGroupsBeforeOther: Bool {
        primary.isEmpty && suggested.isEmpty
    }
}
