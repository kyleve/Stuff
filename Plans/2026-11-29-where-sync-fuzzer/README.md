# Where development sync readiness and fuzz testing

**Resolve [STU-356](https://linear.app/kve/issue/STU-356) before onboarding a fresh phone against personal iCloud history.** A second phone can replace the first phone’s tracked-region list during setup, even with Automatic Recording Off. For two already-configured phones the immediate question changes: can their independently created rows arrive in either order without losing history or changing the report? Use the same build on both phones and validate that case on synthetic data before combining personal stores.

## Planning checkpoint

November 29, 2026. The owner requested a readiness assessment and a plan for a unit-test fuzzer that turns discoveries into regression tests. Reviewed the live Stuff backlog and source at [443f03f0b](https://github.com/kyleve/Stuff/commit/443f03f0b833f0c9c4e33fedca8d7d83d35fb88e). The backlog assessment and independent design review are complete. Both numbered plans are ready in dependency order. The next action is an execution request for plan 01. The selected work is tracked in [STU-355](https://linear.app/kve/issue/STU-355/exercise-two-phone-where-sync-with-replayable-unit-test-scenarios). Implementation and device installation await a separate request.

## What to resolve before syncing

The live November 29 read covered all assignees and all pages of the Stuff team, with archives included for the history search. Of 352 issues at the start, 176 were open: 0 Urgent, 10 High, 63 Medium, 75 Low and 28 without priority. High is the repository’s former P0 (“Must do”). The recommendations below rank risk for this particular trial. The review added one High issue (STU-356) and one unprioritized fuzzer issue (STU-355). Existing priorities stand. [Backlog policy](../../BACKLOG.md)

| When | Recommendation and evidence |
| --- | --- |
| **Before fresh onboarding against existing shared settings** | Fix the full-set replacement. A chooses New York and Ontario and customizes their order and appearance. B starts with an empty draft, must pick a region in normal fresh setup, and selects New York. If both A rows have imported before B finishes, B upserts its New York appearance and deletes Ontario. The change can propagate to A. B’s recording choice affects GPS only. Add a test through onboarding with existing imported rows and another with import pending. Preserve the established account selection through both, and still allow the first installation to initialize it. Source inspection established the write path. Actual propagation awaits signed-device validation. [STU-356](https://linear.app/kve/issue/STU-356) · [Onboarding flow](../../Where/WhereUI/Sources/Onboarding/OnboardingFlowModel.swift) · [Draft commit](../../Where/WhereUI/Sources/Regions/PrimaryRegionDraft.swift) · [Store replacement](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) |
| **Before edits from both phones need attributable authors** | Preserve a dated backup from each phone that holds history before linking them. The existing attribution plan relies on a known single-phone archive to fill missing provenance. Live GPS already carries the recorder ID. Manual edits and GPS corrections still lack the editor ID. Even with a backup, later untagged edits from two phones cannot reliably be assigned to either one. If that history matters, keep those edits on A until the relevant parts of STU-337 ship. The editable device name can wait. [STU-337](https://linear.app/kve/issue/STU-337) · [Attribution plan](https://github.com/kyleve/Stuff/pull/547) · [Manual audit](../../Where/WhereCore/Sources/Journal/ManualEntryAudit.swift) · [Correction record](../../Where/WhereCore/Sources/DataResolution/SampleAttributionRevision.swift) |
| **Before relying on B’s initial device list or recording recommendation** | STU-183 accepts any successful import notification in the process. The regular runtime owns one mirrored Where store and Periscope disables mirroring, so merely adding a phone does not introduce another local store. A late event from a previous store or an unrelated store can nevertheless release discovery early. Scope readiness to the intended store and test a foreign completion, a timeout and a genuine completion. In a controlled trial, confirm A appears and explicitly choose B’s recording setting. This issue alone does not corrupt the underlying rows. [STU-183](https://linear.app/kve/issue/STU-183) · [Initial import observer](../../Where/WhereCore/Sources/Persistence/CloudKitImportReadiness.swift) · [Discovery call site](../../Where/WhereUI/Sources/Launch/WhereLaunch.swift) |
| **During the first signed, disposable trial** | The compatibility and lockout code is on main. STU-333 and STU-334 remain open for physical acceptance of propagation, account changes, system entry points and WidgetKit. Record what the devices actually did before trusting personal history. Use the same current catalog and data model on both. Before either device writes a newly supported region, install a tolerant reader on both under STU-349. The per-entity migration/read-repair proposals in STU-206–210 can wait for a use case the existing whole-store gate does not cover. [STU-333](https://linear.app/kve/issue/STU-333) · [STU-334](https://linear.app/kve/issue/STU-334) · [STU-349](https://linear.app/kve/issue/STU-349) · [STU-206](https://linear.app/kve/issue/STU-206) |
| **Before intentional untracking or depending on outage recovery** | STU-189 can change historical GPS attribution to Other on both phones when someone removes a tracked region. Raw observations survive. Preserve the prior tracked set during the trial. STU-190 concerns eviction at the local GPS retry queue’s capacity. STU-231 concerns the fallback when its durable outbox is unavailable. Exercise local write failure and restart separately from a network partition: a disconnected phone can still save to its local store. [STU-189](https://linear.app/kve/issue/STU-189) · [STU-190](https://linear.app/kve/issue/STU-190) · [STU-231](https://linear.app/kve/issue/STU-231) |

### The ten High-priority issues open at intake

| Issues | Effect on the two-phone decision |
| --- | --- |
| [STU-178](https://linear.app/kve/issue/STU-178), [STU-179](https://linear.app/kve/issue/STU-179) | Local day and GPS writes can leave the daily summary notification stale. The second issue is its missing regression. Remote imports already run the derived-data reconciler. Judge delivery by stored history and report contents. Track summary freshness separately, including the related Medium picker refresh gap in [STU-188](https://linear.app/kve/issue/STU-188). |
| [STU-180](https://linear.app/kve/issue/STU-180) | Measure GPS write and launch frequency on a real phone. Useful for battery and workload baselines. Enabling sync does not require a new movement threshold. |
| [STU-133](https://linear.app/kve/issue/STU-133) | Bumper misses some implicit calendar uses ([related display issue](https://linear.app/kve/issue/STU-187)). Fix calendar and time zone in replica comparisons and compare persisted logical days. A difference in local presentation merits separate investigation. |
| [STU-32](https://linear.app/kve/issue/STU-32), [33](https://linear.app/kve/issue/STU-33), [34](https://linear.app/kve/issue/STU-34), [35](https://linear.app/kve/issue/STU-35), [36](https://linear.app/kve/issue/STU-36), [37](https://linear.app/kve/issue/STU-37) | These cover Periscope’s span model, decomposition, scope/context ownership and startup/relaunch diagnostics. None controls Where’s data store or admission to it. |

### Two-phone acceptance

1. Record the existing data on each phone and retain its independent export before first opt-in. For the attribution backfill, keep the source installation identity with each single-phone export. With two populated stores, rehearse both contributing distinct records, overlapping days and different region settings. Reset and backup Replace rotate the shared generation. For those exercises, use a separate disposable iCloud account shared by the two test installations. The Development App Group and a synthetic test row do not isolate an account-wide rotation. Keep the later personal trial nondestructive.
2. Run a disposable trial before enabling either personal installation. An additional device signed into the same account and Development container can see that account’s existing history, so verify the trial account’s contents before using it. Use one signed revision, the same iCloud account and the **Development** CloudKit environment on both test devices. Development already supports a per-binary opt-in with `./Where/install --cloudkit --device <device>`. Validate the account, container, App Group and installed revision. A v2 recorder with local consent On and Always permission can publish a missing/older control version. A viewer can use an equal version. Check A’s original records survive the switch from local-only storage and confirm B sees them. [Build selection](../../Where/Where/Sources/WhereBuildEnvironment.swift) · [Device guide](../../Where/Where/README.md#cloudkit-rollout-and-device-validation)
3. Record a known change in each direction on disposable data. Take B offline, make independent edits on both, reconnect, relaunch and verify both original changes, the two profiles, primary-region order/appearance and each installation’s own consent. Try the same-day conflict described below. Note revision, starting state, action order and observations on each phone. A timed-out import is inconclusive. If data disappears, a cutoff is ignored or a blocked scope exposes history, pause writes on both phones, retain the original backups and capture the sequence before trying recovery.
4. For the remaining physical acceptance in STU-333/334, exercise incompatible versions, account transition, offline relaunch, headless/foreground entry and locked share/intent/widget reads using the existing guide. A same-version foreground success answers only the common-path question. Keep the signed trial distinct from the unit suite. Apple schedules import/export through system services after local commits. [Device acceptance](../../Where/Where/README.md#cloudkit-rollout-and-device-validation) · [Apple TN3163](https://developer.apple.com/documentation/technotes/tn3163-understanding-the-synchronization-of-nspersistentcloudkitcontainer)

## User stories and requirements

| Story | Requirement | Acceptance owner |
| --- | --- | --- |
| US-01 · Use Where on two phones without sacrificing existing history | R-01 · Evaluate every open P0 and lower-priority issues that affect this transition. Distinguish first setup, later writes and device-only evidence. | [Assessment above](#what-to-resolve-before-syncing) |
| US-02 · Find two-device failures in ordinary unit tests | R-02 · Two isolated stores execute Where writes and receive separately scheduled imports. R-03 · Common workflows preserve the expected contents on each phone during a partition and after delivery. | [01 · Two-store replay](01-two-store-replay.md) |
| US-02 | R-04 · Exercise rare schedules and faults with explicit witnesses, safety checks during interruption and recovery checks when delivery can finish. | [02 · Faults and regressions](02-faults-and-regressions.md) |
| US-03 · Reproduce and keep a test for each discovered defect | R-05 · A failure yields a concrete replay independent of future generator changes. Minimize it and prove the regression fails before the fix and passes after it. R-06 · A bounded corpus runs in normal unit tests, with larger deterministic exploration available on demand. | [01 · Trace](01-two-store-replay.md), [02 · Regression and runtime](02-faults-and-regressions.md) |

**Scope.** X-01 confines this change to planning and the proposed unit tests. Installing a build, changing Development defaults, fixing individual backlog items and deploying a schema are separate operations. X-02 confines the transport model to the receiving boundary Where can observe. Keep test hooks out of production and use the existing local history-observer tests for notification classification. X-03 confines fixtures and failure output to synthetic data. Personal archives, account identifiers and location traces stay outside the corpus.

## Design and execution order

SwiftData delegates CloudKit mirroring to the system. The code we can test locally starts on the sending side with a real Where write, then resumes on the receiving side once rows have been persisted. The harness controls the gap. The compatibility record is a separate protocol with explicit transport and receipt seams. [SwiftData sync](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices) · [Existing test boundaries](../../Where/Guidance/testing.md) · [Compatibility model](../../Where/Specifications/CompatibilityPublication/README.md)

1. **[Two-store replay](01-two-store-replay.md)** delivers the interpreter, independent expectations and a small working corpus. Both replicas agreeing on an empty report must fail when the trace committed a surviving sample. The design uses distinct physical row identities because the existing simulated day import upserts by logical key and can hide collisions.
2. **[Faults and regressions](02-faults-and-regressions.md)** adds the adversarial profiles, minimization, a permanent regression workflow and a measured budget. It consumes the first plan’s interpreter. Both plans are detailed now so replayability and ordinary unit-test cost constrain the first implementation. Recheck the second plan against the first delivered traces and measured runtime before execution.

Illustrative schedule using two independent edits:

```mermaid
sequenceDiagram
    participant A as Phone A test store
    participant Q as Test delivery queue
    participant B as Phone B test store
    A->>Q: Commit GPS sample S
    B->>Q: Commit manual entry M for another day
    Note over A,B: A sees S and B sees M
    Q->>B: Save row S then wake observers
    Q->>A: Save row M then wake observers
    Note over A,B: Both edits must contribute to the final reports
```

An early adversarial case is two offline phones creating different authoritative corrections for the same calendar day. The store sorts manual rows by day alone, and aggregation replaces that day’s regions for each authoritative row in turn. Feed the identical physical rows in opposite legal orders. Disagreement between reports is a failure even before a particular winner has been specified. This is a source-based hypothesis for the fuzzer. [Manual-day reads](../../Where/WhereCore/Sources/Persistence/SwiftDataStore.swift) · [Aggregation](../../Where/WhereCore/Sources/Days/DayAggregator.swift)

## Questions and decisions

| ID and status | Resolution and impact |
| --- | --- |
| Q-01 · Closed | The November 29 request asks for backlog assessment and planning. Existing Development opt-in and unit-test seams cover the requested delivery method. R-01–06 and X-01–03 reflect that scope. |
| Q-02 · Closed | The November 20 attribution plan records a single-phone history. The current contents of B are unconfirmed. Both starting states have acceptance steps, so determining B’s state is necessary only when choosing the personal trial path. |
| Q-03 · Deferred | If the same-day trace diverges, the expected product winner may require an owner decision. Both plans can detect and replay divergence without choosing a winner. On reproduction, preserve the trace, file the finding and resolve winner/audit semantics before asserting a specific result in a fix. A confirmed failure holds the dependent implementation step until its required witness passes. [Plan 02](02-faults-and-regressions.md) |

## Plan review and handoff

Reviewed November 29 against `443f03f0b`. Both executable plans map the owner’s stories to named checks and link to the current production and testing boundaries. Independent review added an ordinary create/edit/delete lifecycle, a tombstone check immediately after Replace, a stop condition for a reproducible divergence, and isolated-account instructions for destructive device trials. Local document links and anchors were checked and all three Mermaid diagrams rendered. The Swift sketches describe proposed interfaces. Simulator timing, real defect reproduction and physical CloudKit delivery remain unmeasured.

**Resume:** start [01](01-two-store-replay.md#resume-point-and-outcome) when implementation is requested. Review its actual trace and runtime before [02](02-faults-and-regressions.md#recovery-decisions-and-execution). [STU-355](https://linear.app/kve/issue/STU-355) tracks fuzzer delivery. [STU-356](https://linear.app/kve/issue/STU-356) tracks the fresh-onboarding fix independently.
