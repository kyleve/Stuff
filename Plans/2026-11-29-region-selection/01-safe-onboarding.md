# 01. Preserve saved region choices during setup

**Status** `outline` · **Depends on** [00 · Persist and upgrade the setup decision](00-verify-setup-decision.md) · [High priority · STU-356](https://linear.app/kve/issue/STU-356)

## Intended outcome

When a second phone finds the account’s saved choices, it skips both the region picker and customization. Its remaining setup still confirms the installation’s own recording choice. For first setup, the owner starts on the designated source phone A. Only A can turn its explicit unchosen state into a first selection. When the account decision is unknown, setup waits and offers Retry.

| [Story and requirement](README.md#stories-and-requirements) | Outcome |
| --- | --- |
| US-01 · R-01 | Distinguish a saved decision, an explicit unchosen state naming this installation, and an unknown result in the admitted account and current data generation. |
| US-01 · R-02 | An existing choice skips both pages and sends no region write. Timeout or unavailable evidence keeps the user at the check. |
| US-01 · R-03 | A can confirm its first selection once. B waits for the chosen marker and contributes no draft rows, preserving order, appearance and author. |

[X-01–03](README.md#stories-and-requirements) apply. Settings deselection belongs to [02](02-retain-deselected-regions.md). This onboarding fix can ship independently.

## Routing and ownership

Today a fresh real setup advances from theme to an empty draft. Finishing commits the entire list by omission, even with recording Off. Route the real flow through a decision before either region page. Keep the decision in the flow model and the data read in the bootstrap/store boundary. Discovering before recording confirmation requires a narrow update to the launch contract. Retain the one prepared store across discovery and scope construction. Keep services, intents, GPS activation and durable logging behind their existing boundaries. [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Bootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) · [Launch contract](../../Where/Guidance/launch.md)

```mermaid
flowchart TD
    Start["Fresh setup chooses the real account"] --> Admission{"Store admission"}
    Admission -->|Recorder eligibility needed| Confirm["Confirm local recording choice"] --> Admission
    Admission -->|Other lockout| Lock["Existing compatibility recovery"]
    Admission -->|Allowed| Check{"Scoped region evidence"}
    Check -->|Already chosen| Next["Continue remaining setup"]
    Check -->|Unknown| Wait["Wait and offer Retry"] --> Check
    Check -->|Explicitly unchosen on designated A| Draft["Pick regions and customize"]
    Draft --> Guard["Recheck and conditionally initialize"]
    Guard -->|Saved or a prior choice won| Next
    Guard -->|Unknown| Wait
```

```swift
// Proposed UI routing. Plan 00 owns generation-scoped SwiftData state.
switch decision {
case .alreadyChosen: advancePastRegionPages()
case .unchosen(let initializer) where initializer == thisInstallation: presentRegionPicker()
case .unchosen, .unknown: presentRegionCheckWithRetry()
}
```

- Require valid compatibility admission before opening the store. For an unconfirmed first recorder, the existing `.recordingDeviceRequired` exception permits local confirmation while history stays closed. Refresh eligibility after confirmation and return to the region check if admitted. An unknown region decision still waits. A different compatibility block retains its own recovery. [Compatibility model](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift)
- Follow the sole owner’s **A first, B second** cutover. For existing history, upgrade a copy of A’s archive with the repository script, verify its decision and restore it on A. For a genuinely new account, initialize A from a known pristine local source (for example, a fresh local-only Development installation before enabling sync). The explicit unchosen state names A’s installation as initializer. Use the admitted current generation when A confirms its draft; re-read the marker before saving the choice and its rows together. An already chosen result leaves the existing rows alone.
- Allow B to proceed on the synced chosen marker even if it arrives before the list, including when zero regions are active. An unchosen marker naming A or a missing marker keeps B waiting with Retry. A new cloud installation starting with no metadata cannot designate itself as initializer. Recheck after A completes its independent source setup and publishes. An incomplete old archive belongs in the offline upgrade flow in 00.
- Bind each discovery and retry to the admission domain and epoch, store instance and data generation. Reject stale completions after an account change, reset, retirement or cancellation. If using an initial-import signal, retain the result for that opening, filter foreign imports, and keep timeout distinct from an empty result. A successful import cannot establish that a different phone has finished exporting. [STU-183](https://linear.app/kve/issue/STU-183)
- Preserve Restore’s existing skip, Merge/Replace and interrupted-import recovery. A returning installation needing only local recording confirmation, including rejoin, takes its existing route and sends no region draft. Demo, developer preview and a parked headless launch retain their existing isolation. [Onboarding gate](../../Where/WhereUI/Sources/Launch/WhereLaunchSteps.swift)
- On [stack #574](https://github.com/kyleve/Stuff/pull/577), preserve the original picker authors. Its displayed list can filter unfamiliar IDs. Read the explicit marker when routing and preserve those rows. If [photo onboarding #579](https://github.com/kyleve/Stuff/pull/579) lands, route both photo Skip and review completion through the decision. Carry preservation into the atomic photo save so approved photo days/points and its receipt can commit without a region-list write or conflict prompt for skipped choices.

## Evidence required for acceptance

| Case | Expected observation |
| --- | --- |
| A stored two customized regions. B joins with recording Off. Repeat with saved choices equal to defaults, unfamiliar IDs, or an affirmative marker arriving before any rows or with zero active rows. | B skips both region pages. Neither phone changes any region record, including order, appearance or available author. |
| Known pristine source A; B starts with zero local rows | A alone can open the picker under explicit unchosen authority and confirm once. B stays at Retry on missing state or unchosen(A), then skips on chosen. For an established source, demonstrate that A’s upgraded archive preserves its chosen decision before enabling B. |
| B is offline, receives a foreign import, times out or changes account during Retry | Unknown remains visible with Retry. A late result from the old scope cannot advance setup. Correctly scoped saved choices subsequently allow progress. |
| An already-chosen marker arrives while A’s draft is open; restart A after a committed save; change the generation or account during a suspended save | Rechecking preserves the existing choice or rejects stale authority. Relaunch/retry cannot commit the draft again. On both phones verify raw region IDs, order, appearances and authors once the rows arrive. |
| A confirms recording, then the initial region/marker save fails, or its success is reported late | Preserve A’s draft, show a recoverable error with Retry, and leave onboarding incomplete. Retry rechecks the same-generation marker and commits at most once. Do not repeat permission prompts or consent changes. This replaces the current log-and-complete path for a failed selection commit. |
| Restore/recovery, demo, rejoin and recording-only setup | Existing launch tests keep one admitted store and independent consent. Only the explicitly selected restore can write restored regions. If A intentionally restores an unchosen archive, Restore still finishes; an explicit Settings save on A later records chosen and lets B continue. Verify this after relaunch. |

Extend [OnboardingFlowModelTests](../../Where/WhereUI/Tests/OnboardingFlowModelTests.swift), [WhereLaunchTests](../../Where/WhereUI/Tests/WhereLaunchTests.swift) and [compatibility tests](../../Where/WhereUI/Tests/WhereCompatibilityModelTests.swift). Exercise the writes with isolated stores, including the first/new and second/joining roles. Verify actual CloudKit delivery on a disposable account using two matched Development builds before the personal rollout.

## Refinement trigger and resume point

November 29, 2026. The owner chose Retry for unknown state, proposed a durable marker and confirmed a single-user cutover through the existing backup upgrader. Refine this outline after 00 delivers the marker, tested archive upgrade and restore, and authority for A’s serial first setup. Use its actual APIs and backup fixtures for the routing tests. Recheck the integrated versions of #574 and #579 before implementation. Implementation has not started.
