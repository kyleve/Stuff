import WhereCore

/// A draft is valid only in the history that supplied its opening values.
/// Two stores can share a generation, and a reopened account can have a new grant.
struct OnboardingRegionDecision {
    let admission: DataCompatibilityAdmission
    let state: OnboardingRegionState

    var hasSavedRows: Bool {
        state.hasSavedRegions
    }
}
