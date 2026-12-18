# 03 — Open compatible history without waiting for iCloud

- Status: outline
- Depends on: [01 — Record access](01-record-access.md) and [02 — Protocol evidence](02-protocol-evidence.md)
- [Overview and access decision](README.md#what-must-be-known-locally) · [STU-379](https://linear.app/kve/issue/STU-379)

## Intended outcome

A verified phone can open Where underground, edit a day and relaunch with that change intact. A location wake can record even if the app has no scene. No new recording permission is implied. An installation that never verified this history, has evidence of a switch or restriction, or finds incompatible data cannot use this path.

## What the first experiments rule out

[02's local experiments](02-protocol-evidence.md#automated-findings) rule out enabling a mirror from a cached account marker, sharing an outbox or recovery marker across accounts, and trusting a stale receipt after withdrawal. Bind all pending work to the verified account and physical store. Verify that an already queued transfer cannot be redirected through commit. A check immediately before dispatch leaves an interval for a switch.

A second SwiftData container committed a newer record inside the first container's save. The older delete still won. Require an atomic conflict check or a representation that preserves concurrent revisions before allowing uncontrolled writers. A notification or another history read cannot repair the lost row. Test withdrawal across process death and failed writes before granting access to another process. Keep this phase on hold while [Q-04](README.md#q-04) remains open.

## Which decision does each launch need?

| Situation | Required behavior |
| --- | --- |
| Known installation, compatible data, ID unavailable and no sign of a switch | View and edit without expiry, including after restart, and continue authorized recording. Keep sync isolated. Extension access needs its own valid grant. |
| Current account matches the saved binding | Revalidate the active store, generation, minimum and authority before enabling transfers. Preserve edits once. |
| Confirmed switch, restriction or contradictory ownership | Immediately revoke old access, stop GPS and invalidate stale work. Keep pending edits bound to the previous account. Establish new authority before starting again. |
| Confirmed sign-out | Withdraw the cloud grant. On verified local storage, allow local history, edits and authorized recording under the existing minimum. Keep pending cloud edits bound to their original account. A lookup error never counts as sign-out. |
| First run, restored store or invalid binding | Resolve identity and establish a trustworthy baseline before discovery, restore or recording. Keep recovery distinct from an update requirement. |
| An already enrolled viewer installs a compatible newer build | The old minimum is still supported. Permit ordinary local use after validation. Do not publish a higher account version or enable changes requiring it. |
| Unsupported active data or account-wide change | Use the existing whole-session update screen. Do not return misleading totals or silently write a partial change. |

[Q-01](README.md#q-01) records the owner's explicit choice on December 18. An unobserved account switch can leave previous local history available on this installation until detected. Keep permission for local use separate from permission to transfer.

## Known design and assumptions

- The [existing contract](../../Where/Guidance/launch.md) decides access before any production opening. Replace it deliberately. The process-owned [coordinator](../../Where/WhereCore/Sources/Compatibility/DataCompatibilityCoordinator.swift) should validate installation evidence before isolated inspection. [WhereBootstrap](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) owns one opening. No domain reads, automatic mirror, intents or GPS during inspection. Only admit a session against the reviewed opening, account, generation and invalidation epoch. Recheck after suspension. How isolation works depends on 02.
- Inspect minimum requirements locally on cold launch and each import, including termination before delivery of a notification. Start with a full local check. If needed, persist a verified history token scoped to the store, environment, account and version. Advance only through the inspected snapshot, catch up across suspension, and rescan locally on a gap. [Authors currently vary by opening](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift#L641-L650). Never infer compatibility from the absence of a push or from the current author's name.
- Replace unconditional network verification in [runtime activation](../../Where/Where/Sources/RegularApplicationRuntime.swift), launch steps and [foreground polling](../../Where/WhereUI/Sources/Compatibility/WhereCompatibilityModel.swift). React to identity and import events. Recover automatically on reconnection and when access returns. Never let an old retry complete a new launch. Preserve local-only builds and demo isolation.
- Maintain the [device](../../Where/WhereCore/Sources/Devices/AGENTS.md) and [outbox](../../Where/WhereCore/Sources/Location/AGENTS.md) rules. Preserve installation consent, Always permission, removal and generation checks. Never replay across a reset or restart a retired recorder. On a true block, mask before teardown and stop recording before draining remaining work.
- Bind pending GPS and backup recovery to the verified account and store. [Recheck after a crash](02-protocol-evidence.md#what-survives-a-restart), including failed receipt writes. Report typed incompatibility to the process owner even if a caller such as [GPS replay](../../Where/WhereCore/Sources/Location/LocationIngestor.swift#L730-L759) catches the error for retry. A caller's retry policy cannot keep an incompatible session open.
- Revisit [share and widget checks](../../Where/WhereCore/Sources/Compatibility/AppGroupDataAccess.swift), app intents, Spotlight and notifications. No new extension grant follows merely from a cached success. Revalidate the captured origin before access and publication, reject stale attachments and retire old snapshots. Keep widgets store-free. Invalidate cached outputs on withdrawal and document limits on already delivered timelines.

## Refinement trigger and acceptance evidence

After 01 and 02, require a supported local opening and sync handoff from [Q-04](README.md#q-04) and resolve [Q-06](README.md#q-06). Require [disconnected edit and delete results](02-protocol-evidence.md#what-if-both-phones-edit-the-same-row) for the actual sync mechanism. If mirroring can overwrite a newer remote payload, expose data before authorization or purge unsynced edits, bring back the failed sequence before choosing a different storage design. Refine this page against the measured scan and the chosen account-wide decision from 02. Coordinate one release with [04](04-device-publication.md).

Acceptance must cover cold, warm, terminated, headless, onboarding and import recovery paths. Hold all CloudKit completions indefinitely and confirm usable local UI, saves and authorized GPS with zero foreground version fetches. Reopen after a missed import, revoked authority, repeated lockouts and a same-account recovery. Inspect both accounts on physical devices after reconnect. Include extension and late-publication tests. Update the launch contracts, documentation and architecture guards together. Repeat the 02 models against the implementation and run the affected lifecycle, store, extension, widget and intent tests plus `./test --architecture-only` and `./test --all` from root.

## Scope and resume point

[US-01, US-02, US-04](README.md#user-stories) · [R-01–05, R-08](README.md#requirements) · [X-01–04](README.md#not-required-and-explicitly-avoided). No alternate read-only screen or requirement to open the network to validate an ordinary local edit.

No implementation yet. On receipt of the two prerequisite reports, map each permitted operation to its access checks and review the restart and handoff cases before marking ready.
