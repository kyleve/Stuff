# 04 — Name the publishing device and retire the control zone

- Status: outline
- Depends on: [02 — Protocol evidence](02-protocol-evidence.md) and [03a — Production launch and handoff](03a-production-handoff.md)
- [Overview and options](README.md#who-raised-the-requirement) · [STU-379](https://linear.app/kve/issue/STU-379)

## Intended outcome

A phone that needs an update can explain why while offline. If the evidence shows that the user's iPad introduced the requirement, name it. If the only evidence is a newer row, still show the update action without guessing which device caused it.

On December 18, the owner chose a one-time coordinated upgrade of every installation to change how Where publishes and reads the account minimum. Today a separate private CloudKit zone holds the one control record that tells all devices the account minimum. After the switch, the separate CloudKit control zone is no longer an authority or a startup dependency. There is no indefinite period of reading and writing both protocols.

## Which device raised the minimum?

Once every client understands the new protocol, installing a newer viewer must never force other devices to upgrade. Consider the same iPad in three situations. Installing a newer app as a viewer leaves the account at v6. If the iPad later becomes an authorized recorder and publishes a v7 requirement, readers must honor v7. If the iPad's name is later cleared, those readers still require v7 and explain the update without a name.

[Today](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift#L238-L283) a recorder with local consent and Always permission can advance the version. Keep that eligibility and the removal check. The candidate is a durable publication by that installation containing its identifier, the required version and the reason for the change. Read the highest valid requirement across publications, including evidence from retired installations. A stored maximum can only increase. A profile rename, offline downgrade, check-in, restore or reset cannot publish or lower it.

[Device check-ins](../../Where/WhereCore/Sources/Devices/RecordingDeviceCheckIn.swift) can disappear. The [profile](../../Where/WhereCore/Sources/Devices/RecordingDeviceProfile.swift) can supply a permitted display label, subject to registration, renames and clearing. [02's automated results](02-protocol-evidence.md#automated-findings) reject a mutable profile field as the sole authority. A delayed rename can lower that field and a reset can remove the only check-in. Continue investigating immutable publications per installation and version. A fresh reader needs a proven complete view or an authoritative first read. An observed maximum alone admitted v6 with a v7 publication still in flight. Keep evidence readable by all supported builds before ordinary history access, even when the requirement itself is too new. Do not hide the active minimum behind the record guard it is meant to enforce.

Bind publisher evidence to the exact account and version. Distinguish a device that observed a version, one that published it and the original author of a restored record. Preserve the matching reason and any safe attribution for an offline relaunch. Never use a stale nickname after sign-out or reset. Suppress names when attribution is missing, conflicting, tied or no longer permitted. The [existing update screen](../../Where/WhereUI/Sources/Compatibility/DataCompatibilityView.swift) should preserve its localized fallback and audience-specific update action. Do not open blocked history for a better label.

The permission tests also allowed a previously sampled authorization to outlive revocation. Establish which instant authorizes a publication and how retirement stops an outstanding request. Before cutover, demonstrate that a concurrent deletion cannot destroy a higher-version revision, and require version evidence inseparable from each changed payload or global effect. Conditional writes or immutable revisions remain candidates. Neither has passed live validation.

## Hard cutover

This is a proposed runbook to refine after [Q-03](README.md#q-03) and [Q-04](README.md#q-04). The planning request authorizes no deployment.

1. Inventory every writer and reader per environment, including paired devices, delayed offline writers, older install links, extensions and background wakes. Rehearse with synthetic history. Verify a recoverable export, settle outstanding work, quiesce old writers and require the replacement build on every installation. A timeout or missing check-in cannot prove an obsolete writer is gone.
2. Capture the final trusted account minimum and reason, preserving every higher known requirement. Carry that evidence once to the new account-bound representation without inventing a device for a historical upgrade. Establish a verifiable initial baseline for new installations. Rehearse [first recorder enrollment](02-protocol-evidence.md#how-does-the-first-recorder-start) with an empty account and with delayed prior data. Handle duplicates and process death idempotently. Keep previously signed-out and never-initialized installations distinct.
3. Check readback, attribution, eligibility and minimum from each upgraded client and a fresh install. Require the protections in 01, 03 and 03a and successful [offline conflict tests](02-protocol-evidence.md#what-if-both-phones-edit-the-same-row) before accepting incompatible writes. Stop if a device is unaccounted for, evidence is incomplete or an old installation can still mutate data. A revived obsolete binary is a failed cutover.
4. Switch once. Retire the [legacy transport](../../Where/WhereCore/Sources/Compatibility/CloudKitDataCompatibilityTransport.swift), registration, subscription handling and polling. Preserve identity observation separately. Update [composition rules](../../Where/Where/AGENTS.md), [architecture enforcement](../../.bumper/RULES.md), models, tests and [distribution guidance](../../Where/Where/README.md#cloudkit-rollout-and-device-validation). Physical deletion is outside scope.
5. Before activation, abort to the prior verified state only if no incompatible change escaped. After activation, recover forward from durable evidence with a compatible build. Never lower a requirement, revive obsolete writers or discard unsynced changes to recover.

## Refinement trigger and acceptance evidence

[Q-02](README.md#q-02) settles the rollout direction. Use 02's publication traces and 03a's actual access boundary to choose the representation. Require evidence that a first sync cannot miss an existing higher requirement, including when data arrives first or a global change has no surviving ordinary row. If the candidate cannot cover that case, pause cutover and return the failing example for a design decision.

Require two-device and fresh-install evidence for both arrival orders, concurrent publishers, removal, rejoin, reset, interrupted cutover, stale writer, offline relaunch, downgrade and wrong-account recovery. Verify named and anonymous explanations with localization, accessibility, light and dark screenshots and `./test --snapshots --only WhereUISnapshotTests/DataCompatibilityViewSnapshotTests`. Prove normal operation without the old zone. Rerun the revised publication model, architecture and integration suites from root.

## Scope and resume point

[US-02–04](README.md#user-stories) · [R-06–08](README.md#requirements) · [X-01–04](README.md#not-required-and-explicitly-avoided). No new permission to record, partial-report UX or destructive zone cleanup.

No implementation yet. Refine the handoff from old evidence to new publications, including first sync, with the results of 02 and 03a. Record explicit stop and recovery criteria for each environment before execution.
