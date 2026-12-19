# 03. Which CloudKit path can carry a commit safely?

**Status** `outline` · **Depends on** [01 · Replay cases](01-replay.md) for experiments · [Overview](README.md) · [STU-391](https://linear.app/kve/issue/STU-391)

A phone saves a correction underground and changes iCloud accounts before reconnecting. The correction must survive for the original account. It must never reach the new account. A new installation also needs to know the minimum data version required to interpret the history. Consider a fresh tablet in two illustrative accounts.

| What the tablet has received | Actual requirement | Can a v6 reader open it? |
| --- | --- | --- |
| A v6 publication | v6 is the only requirement | Yes, once completeness and ownership are verified |
| The same v6 publication | A v7 publication is delayed | No |

The visible records alone cannot distinguish these accounts. A successful download can still leave a reader without enough evidence to proceed.

## Compare the same outcomes

The owner reserved [Q-03](README.md#q-03) for a separate discussion. Begin there before committing to an adapter. Compare development and recovery costs as well as behavior.

| Candidate | What it might simplify | What needs demonstrating |
| --- | --- | --- |
| SwiftData automatic mirroring of immutable records | Continue using a managed mirror and the existing observation experience. | Can the app isolate unsent history, keep an account switch from redirecting work and detect incomplete commits? [Apple describes unordered relationship changes](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices). |
| Direct CloudKit integration, possibly [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5) | Control which records are offered for transfer and when received work becomes visible. | Who persists pending operations, recovery state and retries? What binds an in-flight effect to an account? An [atomic write within a zone](https://developer.apple.com/documentation/cloudkit/ckmodifyrecordsoperation/isatomic) alone cannot establish what a second installation has read. |

Run the same linked moves, split deliveries, repeated acknowledgements, missed notifications, incompatible writes and account changes against each viable candidate. Include a commit too large for a single request. Observe a tagged edit in both directions and read it back on a clean installation. Inspect the values, minimum requirements and identities independently of [sync activity](../2026-12-02-where-cloudkit-diagnostics/README.md#what-a-timeline-can-tell-us).

## What the local experiment cannot settle

- **While offline.** Preserve [the existing product decision](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/README.md#q-01). An established compatible installation with no evidence of a switch should allow ordinary local edits and authorized recording without expiry. An unseen switch can leave local history visible until detected. Local use grants no transfer rights.
- **Through transfer.** Test account A → B → A, stale completions, process death, failed receipt withdrawal, a replaced file and queued GPS or restore work. Verify actual account ownership through commit. Keep reset and removal barriers effective. A cached identity cannot prove who is signed in.
- **On first sync.** A fresh tablet seeing only v6 cannot distinguish a complete account from a delayed v7 publication. Demonstrate a trustworthy initial read, a monotonic account requirement independent of device names and check-ins, and eligibility to advance it. Keep each payload inseparable from its minimum. Preserve unknown compatible changes on older clients.
- **On reconnect.** Show that older edits and deletes cannot destroy unseen incompatible data. Delayed required dependencies need recovery or an explicit unavailable result. Empty history and an incomplete download must remain distinguishable.

## Refinement and resume point

December 18 · discussion pending. Review [#738's automated and live cases](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Plans/2026-12-18-where-offline-compatibility/02-protocol-evidence.md#automated-findings) before designing new experiments. Recheck the assumptions in [its compatibility models](https://github.com/kyleve/Stuff/blob/3a34c65259b6562a2db6f41a3998a8f2c1f2c722/Where/Specifications/README.md#compatibility-verification), especially handoff, checkpoints, publication evidence and local inspection.

After discussion and 01, bound the comparison and define rejection criteria before implementation. When live work resumes, use Development Simulator trials before arranging signed physical checks. The existing pause on live work stands. If neither design protects the same history, return the smallest failing sequence and leave [Q-04](README.md#q-04) unresolved.

[US-02, US-03 · R-03, R-04, R-06, R-07](README.md#requirements) · [X-01–04](README.md#exclusions)
