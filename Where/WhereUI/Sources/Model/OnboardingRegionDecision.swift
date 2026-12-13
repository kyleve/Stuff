import WhereCore

/// A draft is valid only in the history that supplied its opening values.
/// Two stores can share a generation, and a reopened account can have a new grant.
struct OnboardingRegionDecision {
    let admission: DataCompatibilityAdmission
    let state: OnboardingRegionState

    var hasSavedRows: Bool {
        state.hasSavedRegions
    }

    func matches(_ current: OnboardingRegionState) -> Bool {
        state.storeID == current.storeID && state.generationID == current.generationID
    }
}

extension WhereModel {
    /// A late row in the same history needs only another read. A reset or
    /// Replace can arrive ahead of its rows, so the previous import can no
    /// longer authorize showing an empty picker for the new history.
    func onboardingRegions(rechecking previous: OnboardingRegionDecision?) async throws
        -> OnboardingRegionDecision?
    {
        let result = try await onboardingRegions()
        guard let previous, let result, result.admission.domain.usesCloudKit,
              case .open = startupState,
              previous.admission != result.admission || !previous.matches(result.state)
        else { return result }

        // Only an unfinished setup can own this scope. Retire it before opening
        // the same file again so discovery can observe the next matching import.
        await endSession()
        try Task.checkCancellation()
        return try await onboardingRegions()
    }

    /// False asks setup to discard its old decision and read the current history.
    /// No selection still needs the access check, but never a region write.
    func finishOnboardingRegions(
        _ decision: OnboardingRegionDecision,
        choices: [PrimaryRegion],
    ) async throws -> Bool {
        try Task.checkCancellation()
        guard let scope = activeScope else { return false }
        func stillAdmitted() -> Bool {
            scope === activeScope && scope.compatibilityEvents.isAdmitted &&
                compatibility.coordinator.state.admission == decision.admission
        }
        guard stillAdmitted() else { return false }
        let current = try await scope.services.onboardingRegionState()
        try Task.checkCancellation()
        guard stillAdmitted(), decision.matches(current) else { return false }
        guard !choices.isEmpty else { return true }
        guard !decision.hasSavedRows, !current.hasSavedRegions else { return false }

        do {
            let result = try await scope.services.saveInitialPrimaryRegions(
                choices,
                expectedDataGenerationID: current.generationID,
            )
            try Task.checkCancellation()
            return result == .saved && stillAdmitted()
        } catch RecordingPersistenceError.dataGenerationChanged {
            return false
        }
    }
}
