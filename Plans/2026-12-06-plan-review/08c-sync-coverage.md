# 08c — Cover the rest of review sync

- **Status** executing · [implemented and verified locally](#execution) on [#714](https://github.com/kyleve/Stuff/pull/714) · awaiting review
- **Depends on** [08b](08b-test-world.md#execution). Both examples passed on the [Mac runner](https://github.com/kyleve/Stuff/actions/runs/50368658518/job/155390673130). The owner authorized 08c on December 18. Formal acceptance remains separate.
- **Scope** [US-21 and US-22](README.md#user-stories) · [R-41 through R-45](README.md#requirements) · [X-08](README.md#not-required-and-explicitly-avoided) · [Q-59 through Q-63](README.md#questions-and-resolutions)
- **Tracking** [Plan review](https://linear.app/kve/issue/STU-368) and [PR review](https://linear.app/kve/issue/STU-369)

## Summary

A missing reply can leave one device unsure which comments reached GitHub or whether it is safe to try again.

1. **Check each sync operation against the paired readers and server.** Confirm each submitted comment by its recorded identity before deciding what remains uncertain.
2. **Inspect a failed test in the developer app.** The offline timeline preserves the first failure even if a later refresh repairs it.

## Following two comments through a lost reply

You tap Submit on your phone. The mini adds comments A and B to a pending GitHub review and saves their IDs. It asks GitHub to publish the review, but the reply never reaches the mini. When you open your laptop, can Mr Review confirm what was published without submitting again?

We’ll test the existing recovery behavior on one Mac. Two real reader sessions stand in for your phone and laptop. They talk to a temporary mini and a scripted GitHub. The new feature you’ll see in a developer build is an [offline timeline](#inspect-a-recording-in-mr-review) for inspecting failed tests.

Suppose B says “Use SwiftData” and has ID 42. After the first check, try each of the next two outcomes separately.

| What the laptop learns from GitHub through the mini | What the reviewer can trust | New submissions |
| --- | --- | ---: |
| First check proves only A | A was published. B is uncertain. | 0 |
| Next check proves only B, with ID 42 | The mini remembers A. Both were published. | 0 |
| Instead, the next check shows “Use SwiftData” with ID 99 | A still counts. Matching text cannot confirm B. | 0 |

## Review focus

- [Check a new operation](#what-counts-as-covered). Would a new command hidden behind an existing URL fail the coverage check?
- [Follow two comments at once](#extend-the-test-world). Can the report distinguish a retry from a second send with the same text?
- [Decide when to fix a defect](#when-a-test-finds-a-product-defect). Which failures can we fix immediately, and which choices still belong to the owner?
- [Find a duplicate that disappeared](#inspect-a-recording-in-mr-review). Does **First failure** still explain the mistake after the last refresh repairs it?

## What counts as covered

**1. Inventory the behavior.** Start with [R-01 through R-39](README.md#requirements), the [sync rules](SYNC.md) and the current [listener](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/Listener.swift). Walk from requirements to operations and back. For example, [R-17](04c-code-discussion.md) needs the submission case above and separate checks for replies, resolving a thread and reopening it.

Keep a machine-readable inventory beside the [two-device tests](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorldTests.swift). Use typed Swift cases that can drive the tests. For each behavior, record the requirement, method and path, action, expected result on each side, permitted writes, test and suite. Show ordinary use, failure or interruption, and recovery separately. An inapplicable outcome needs a reason. For example, a phone can observe an agent’s reply but must be refused if it tries to send one as the agent.

| Check | How to catch a gap |
| --- | --- |
| Registered paths | Compare method and normalized path in both directions with the running test router’s `routes`. At `4e879f9fe` there are 35 ordinary HTTP registrations plus `GET /api/events`. Test the rejected HTTP request and the successful WebSocket upgrade separately. |
| Actions behind one path | Use exhaustive switches over the request and action enums in tests. Split cases with different outcomes, such as resolving and reopening a thread with the same [command](../../Apple/Apps/MrReview/API/Sources/MrReviewAPI/CodeWorkspace.swift). [The client](../../Apple/Apps/MrReview/MrReviewCore/Sources/Transport.swift) sends commands and oversized reads through `POST /api/pulls`. Check the normal GET and the long URL fallback where supported. |
| Evidence | Link each applicable outcome to a runnable check. Verify the observed operation and effect. An unexecuted case, skipped test or empty event stream earns no coverage. Compare the inventory with actual results for the selected suites. |

Seed the inventory with existing checks and list known gaps explicitly. Fail CI on a missing or stale route, an unclassified action or a new gap. Prove the guard works by dropping one entry, adding a stale one and omitting reopen while keeping resolve in test copies. Reduce the initial gaps as each step lands. Planned integrations enter when implemented.

## Extend the test world

**2. Make overlapping operations distinguishable.** Start with [ReviewTestWorld.run](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorld.swift). Today the [recorder](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldRecording.swift) follows one comment or catalog change. The [GitHub fixture](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldRepository.swift) rejects all writes. Neither can yet explain which of two comments GitHub accepted.

X and Y are separate plan comment drafts with identical text. The mini saves version 1 of X, but the reply never reaches the phone. Start each row there.

| Next action | Saved comments after recovery | Visible on each device |
| --- | ---: | ---: |
| The phone retries the same operation twice | 1 | 1 |
| The laptop sends the same version of X under a new operation ID | 1 | 1 |
| The laptop sends an independent draft Y with identical words | 2 | 2 |

- Give each operation a local label and reuse it across retries. Link both devices’ operations for X to the [same draft and version](03-discussion.md#recognize-a-retry-before-appending). Record the attempt, device, action and order even if replies cross. Keep real IDs, text, credentials and raw traffic out of recordings.
- Script only the GitHub calls a scenario expects. Record attempts and accepted effects separately. Allow a write to land even when its reply is dropped. Fail on extra calls, wrong targets, unconsumed steps or any attempt to use a live provider.
- Hold and release specific deliveries. Stop and await a service or client before reopening its own temporary store. Preserve the other session and its pending work. Use the injected clocks and `settle()` for existing work. Keep a bounded timeout that identifies the last completed setup step and outstanding work.
- Version the [recording format](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/WorldRecordingReport.swift) before building the viewer. Share only a read-only data model and validator between the host tests and reader. Keep the current 1,024-step and 256 KiB limits. Reserve room for a short first-failure summary even if the failure occurs after the last captured step. Mark the gap and refuse exact replay of incomplete captures. Reject unsupported versions clearly. Replay the five original examples and two interleaved sends in fresh worlds. Swapping receipts or changing the scripted order must fail replay at the first difference.

### Check the exchange

For every shared HTTP operation, run the production client and router through [08b’s in-memory connection](08b-test-world.md#send-the-actual-http-messages). Record which test exercises the request, response and applicable failures. Keep the fakes outside the app and service targets. A test that calls a handler with Swift values can still protect a local rule. It cannot establish that the app and mini understand each other.

| Change at the connection | What to verify |
| --- | --- |
| Wrong route, method, query, credential, build or generation | The server rejects the request without disclosing private data, changing a review, queuing work or sending a write. Allow routine [device bookkeeping](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/DeviceGenerations.swift) for an authenticated device. Check which error the client receives. |
| Corrupt or truncate a JSON body | An invalid request cannot create work. An unreadable confirmation cannot retire a queued send. |
| Return a different status or omit a required header | The reader follows the actual failure, version and revocation rules. A transient error cannot masquerade as a confirmed revocation. |
| Reorder pages or change a cache validator | Preserve pagination and ordering metadata. Reuse a saved response only for its matching conditional read. |
| Interrupt a binary transfer | Keep the last verified asset usable where allowed. Never display unverified bytes as the requested revision. |

Check these risks where the operation supports them. Include both successful and rejected exchanges. Keep separate evidence for real TLS, WebSocket framing and cancellation during network transfer.

### Catch a failure that disappears

Consider a different failure. The phone retries a plan comment called A. The mini has one copy. For a moment the laptop lists A twice, then a refresh removes the duplicate. A check at the end would pass.

Give tests a way to declare rules that must hold **throughout** a scenario. Check each relevant observable change, including a committed write, a delivery, a published state or a GitHub call. Keep the first failing step and the evidence that exposed it, even if the final state recovers. A rule that saw no relevant event cannot count as evidence. These checks must observe without triggering a refresh.

| Rule | Evidence to check as the scenario runs |
| --- | --- |
| One logical send produces one comment | Group attempts by the shared draft version when present. Count durable posts and visible copies on each device, even if the devices chose different operation IDs. Check receipts against the exact input and target. |
| Private data stays protected | After revocation the service must refuse new reads. Once a device learns of revocation, even a delayed response cannot restore the data. |
| An acknowledged save survives a restart | Match the receipt to the durable event and reopen the same store. Allow subsequent authorized edits and removals. |
| Only approved GitHub actions leave the mini | Compare each external write with the selected action, target and version, including during recovery. |

Connect these rules to the [model cases](#replay-a-dangerous-order) where applicable. Exercise each with a deliberately bad sequence and a valid lookalike. Keep end checks for eventual recovery. Record what the test cannot see between observations.

## Replay a dangerous order

**3. Protect access and prevent duplicate writes first.** Pair, reset and revoke with requests in flight. Keep a save pending across restart. Release a private read after revocation. Check both the service refusal and the device’s state once it learns access is gone. Then test the cancellation boundary below and exercise the [two partial receipts](../../Apple/Apps/MrReview/Tools/Specifications/ReviewReceiptRecovery/README.md) from the opening example.

A local test can reject the lookalike with ID 99. The shared test must show the laptop recovering the phone’s submission and retiring only confirmed draft versions. Count one review creation, two comment additions and one final submission. Neither recovery check may write to GitHub.

Use the [seven existing protocol models](../../Apple/Apps/MrReview/Tools/Specifications/README.md) to select concrete orders.

| Existing model | Check in the software |
| --- | --- |
| InboxPublication | Change identity after saving the inbox locally. Release the delayed callback and verify it cannot republish the old inbox. |
| StoreReplacement | Deliver a queued write from the old store after reset. Reject it and recover with the current generation. |
| DiscussionAccess | Exercise repository denial, an account change and a temporary outage separately. Check what new and in-flight reads may return in each case. |
| DiscussionOrdering | Capture a read before a save finishes. Deliver it after the saved draft leaves the queue. The draft must remain visible. |
| ReviewDispatch | If the mini sees cancellation at its final check before recording that it will submit, leave the review unchanged and send nothing to GitHub. Once that record is saved, lose the reply or restart. Block resubmission until the outcome is verified. |
| ReviewReceiptRecovery | Combine proof from separate reads for the same review. Reject a matching comment with the wrong ID. |
| EditorDurability | Exercise navigation and late saves in the hosted editor suite. Use the world for the saved draft’s trip to another device. |

Link each ordering risk to a regression test and record the model assumptions and bounds it uses. Reproduce the failure order with a safe fixture, then check the production outcome. If the software and a model disagree, trace the mismatch to the contract, model or implementation. Recheck the mapping against current source. Rerun affected translations, checks and negative controls before relying on changed assumptions or ordering. A bounded model run alone cannot verify the app.

### When a test finds a product defect

First isolate the cause. Repair a broken fixture or observer and preserve the check. For a product defect, reproduce it with a failing test and cite the agreed behavior it violates. During authorized implementation, fix a clear violation in a focused commit with its regression test. For instance, a second GitHub submission while checking a lost reply violates the rule above.

Pause the affected fix if the expected behavior is ambiguous or the solution needs a significant architectural change. For example, choosing which of two conflicting edits to discard requires an owner decision if no existing rule covers it. Record the evidence, options and question here. Keep that outcome open, keep the normal suite green and continue independent cases. Rerun affected checks, including [model checks](#replay-a-dangerous-order) when ordering changes. [Q-63](README.md#cover-the-rest-of-review-sync) replaces the earlier instruction to ask about every product defect.

## Work through the risks

**4. Cover everyday handoffs.** Carry forward the critical checks from step 3. For each row, start with the ordinary action, then change the order or interrupt it. Check what the initiating device sees, what the other device learns and what the mini or external service actually retained. Reuse existing focused tests for local rules and hosted tests for editor state. A cross-device result needs both clients in the same world.

| Review action | Failure to introduce | Evidence of safe behavior |
| --- | --- | --- |
| Pair, open, reset or revoke | Mismatched version, old queued write or late response after revocation | The mini rejects retired writes and stops returning private data after revocation. A reader that learns of revocation cannot restore that data from a late reply. Valid pairing survives supported resets. |
| Read a plan or comparison | Outside edit, lost change hints, expired cursor or restart midway through a paged read | Catch-up finds the correct revision. Pinned content and current content stay distinct. |
| Comment, edit a draft or resolve a thread | Concurrent edits, lost acknowledgement, stale anchor or offline relaunch | Identical retries save once. Distinct sends stay in the right thread. The owner can find unresolved work. |
| Ask now, batch or add guidance | An agent answers after a transfer or the client reconnects during an edit | Only the current owner of the request can reply. Edits in flight remain visible. Private answers stay private. |
| Open a PR or follow a stack | Push, rebase, closure, changed permissions or a late catalog page | Home and the catalog agree on availability. Stale responses cannot restore hidden content or silently retarget a review. |
| Review files and figures | Changed rules, overrides, focus targets, assets or playback receipts | Each device uses the right comparison and permissions. Stale evidence cannot attach to a new head. |
| Stage, submit or resolve GitHub feedback | Cancel during dispatch, lose the response or see only part of the result | Only the selected actions go out. Count external writes. Preserve uncertainty until the result is verified. |
| Resume, mark, skip or snooze | Devices disagree, clocks advance or the service restarts mid-save | Progress, bookmarks, reminders and inbox entries recover under their own rules. Unchanged work stays reviewed. |

Script GitHub and agent interactions at their boundaries. Exercise polling and the authenticated change stream, including delayed, duplicate and missing signals. Add webhook delivery, replay and deduplication when a real receiver exists. Keep production network calls outside this suite.

## Reuse the same reviews

**5. Share versioned examples across suites.** Extract the inputs exercised in steps 3 and 4 into small descriptions of synthetic reviews. Keep the shared definitions in test support that both targets can read. Build each in the current world with fresh IDs, credentials, stores and Git objects. Host tests materialize a real local repository. Reader, snapshot and performance tests can use the same inputs without launching the service. Keep credentials and mutable sessions out of the fixture.

| Fixture | What to check |
| --- | --- |
| Large PR, shaped like #714 | Generate many files of different sizes and a few very large changes. Measure first open, switching files and a warm refresh separately. |
| Stack | Change the middle PR and keep the neighboring reviews’ progress separate. |
| Busy discussion | Include replies, outdated threads and repeated text under distinct IDs. Count visible threads and external writes. |
| Plans alongside code | Keep a plan comment in Git and a staged code comment private while moving between the two views. |

Use synthetic content throughout. Start from the [catalog fixtures](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/PullCatalogTests.swift) and [cached reader](../../Apple/Apps/MrReview/MrReviewUI/Tests/CachedPullReview.swift). Verify that a host test and a reader test agree on the same review’s shape and that changing one copy cannot affect another. Run at least one snapshot and one [work budget](08b-test-world.md#count-the-work-behind-a-refresh) against that shared example. Document the dimensions, revision and measured budgets. Keep the biggest runs separate from quick checks.

## Inspect a recording in Mr Review

**6. Build the viewer last.** In a developer build on Mac or iPhone, open **Settings → Test recordings** and pick a local JSON file from a failed test. The viewer shows the recorded events and counts in order. It works offline. Developer playback is separate from the [TLA+ viewer](08-visualizations.md) for a PR and from rerunning a test.

The example below is the [same deliberately broken run as the text report](08b-test-world.md#follow-one-operation). At step 6 there is one saved comment and two visible copies. Step 7 repairs the display. **First failure** still jumps back to step 6.

![Illustrative recording of an iPhone retry. One saved comment appears twice on the MacBook at step 6 and once at step 7.](illustrations/harness-timeline.svg)

Use the existing [trace controls](../../Apple/Apps/MrReview/MrReviewUI/Sources/TraceControls.swift) as a starting point. Play, pause, step in either direction, scrub and follow an operation across devices. Show the counts and changes at the selected step. On a narrow display, use an ordered list with device names. Keep the same evidence available through VoiceOver and keyboard navigation. Label recorded test events separately from model checker results.

Start with the [Settings catalog](../../Apple/Apps/MrReview/MrReviewUI/Sources/SettingsCatalog.swift) and a saved pairing while the mini is unreachable. Bound the file read before decoding. Validate the version, step references, aliases and first failure before display. Release the file on cancellation or completion. Keep playback in memory. Never run a test or script, contact a service or write to a review from the recording. [Rerunning a test](08b-test-world.md#reproduce-the-failure-on-a-mac) stays in the development checkout. This viewer can ship independently of [custom figures](09-custom-visualizations.md).

Compare the viewer and the text report using a real capture of the deliberately broken retry. Also try an interleaved recording and a setup timeout before the first action. Force a failure just beyond the step limit. The partial timeline must stop at the gap. **First failure** shows the saved summary and explains why the step itself is missing. Reject malformed, oversized or unknown formats. Check that closing releases the data and reopening another file starts clean. Check offline opening, controls, layout and accessibility in Catalyst and the iPhone simulator. Keep the recorder, fixtures and replay engine out of app targets.

## Finish the phase

**Resume point.** The [first Mac run](08b-test-world.md#failure-only-uploads) stalled in setup. The missed-update test failed after about 50 seconds. On the mini, the separate group of 29 tests took 5.49 seconds. The machines and workloads differ, so these measurements guide scheduling only.

On December 18 the owner asked to proceed on [revision 28](review/versions/228ea843-8209-4b34-9e51-6aaf944307b3-check-review-sync-and-inspect-the-first-failure/README.md). Both examples passed in the [Mac log](https://github.com/kyleve/Stuff/actions/runs/50368658518/job/155390673130). The 29-test group took 15.295 seconds. The subsequent push superseded the job before its remaining checks finished.

| When | Checks and evidence |
| --- | --- |
| Every applicable change | Keep the inventory guard, critical cases, ordinary recovery checks and a small parallel isolation test in `./test MrReviewHostTests`. Use [the host runner](../../Apple/Apps/MrReview/Tools/test.rb) to keep the two-device group separate from the Git-heavy tests. Retain the process checks for real transport. Upload bounded diagnostics [only on failure](08b-test-world.md#failure-only-uploads). |
| Fixture, format or viewer change | Use `./test --dry-run --base PARENT` with the actual parent to verify test selection. From step 5, exercise the host and reader on the same fixture. Run the affected iOS bundles with `./test`, including applicable snapshots, and check Catalyst using the [reader build guide](../../Apple/Apps/MrReview/README.md). In step 6, verify replay and playback against the same first failure. |
| Before closing, and after changing resource ownership | Run [the separate stress suite](../../Apple/Apps/MrReview/Tools/README.md#run-a-review-on-two-devices), crash recovery and large performance examples. Measure cold and warm work separately. Repeat the [08b disk and isolation checks](08b-test-world.md#prove-cleanup-works) with expanded fixtures. Every new resource needs an interrupted cleanup case. Residue fails the check. |

Close when all implemented shared behaviors have passing evidence for applicable outcomes, all seven models have explicit mappings and the inventory has no unexplained or outstanding gaps. Record the inventory revision, suite selection, CI timings and outcomes, exclusions and remaining device trials. Recheck the inventory after changes to routes, formats, dependencies or operations. Installed acceptance stays with the owning phases. [Q-62](README.md#diagnose-a-failing-test) leaves randomized exploration and automatic shortening of failing sequences for later.

## Execution

**December 18, 2026 · [Implementation on #714](https://github.com/kyleve/Stuff/compare/a0d019eb926b1b9b54674a90725c512cf62ad5b3...c75097c5674624264ca6099c3cd5e19dc1dcc051).** The two devices recovered the review from the opening example. With ID 42 they confirmed B. With ID 99 they kept B uncertain. The scripted provider counted one creation, two additions and one submission. Neither recovery read repeated a write.

### What the tests caught

The [figure test](https://github.com/kyleve/Stuff/commit/4a8ad348026da990371bc890e91fd889e8fe9c08) removed one byte from a 67-byte download. The reader accepted the 66 bytes and reused them twice. A successful GET now checks the downloaded content and continuation against the existing service validator before saving either. The next request has to retrieve all 67 bytes. Only then can a later 304 reuse the figure. The same fault on a progress image exposed a separate POST path. The reader checks the advertised length when the response is uncompressed. Neither check changes API 0013 or pairing.

### Evidence

| Check | Result on the mini |
| --- | --- |
| [Inventory](https://github.com/kyleve/Stuff/commit/4dfabb51b5026fcb76b6cc6f3498353c0e441a01) | 36 routes, 96 actions, 96 rejected exchanges and 91 successful exchanges. [Five refusals](../../Apple/Apps/MrReview/Tools/Tests/WorldCoverage.md#what-a-passing-row-establishes) are intentional. Missing and stale routes, an omitted reopen and a skipped inventory test all failed their controls. |
| [Recording](https://github.com/kyleve/Stuff/commit/7d30d91f678d326ee0b70f67ed622bdfbc140687) and [recovery](https://github.com/kyleve/Stuff/commit/1e95b7dc699730fd042344969fad0ba5633a5911) | Seven fresh-process replays matched. Swapping receipts failed at the first difference. A relaunch delivered one queued post. The normal poll recovered both devices after a reset and rejected a retired write. A revoked phone discarded a late private reply. |
| [Protocol models](../../Apple/Apps/MrReview/Tools/Tests/WorldCoverage.md#ordering-regressions) | Repeated the seven [translation and check runs](../../Apple/Apps/MrReview/Tools/Specifications/README.md) with `Tools/tla_check.py`. All 66 configurations matched expectations, including 46 deliberately broken cases. These bounded checks inform the software orderings. They cannot establish network progress. |
| [Examples](https://github.com/kyleve/Stuff/commit/92509ceffb92e141af262f5b2bea1f3596e885a2) | A push to the middle PR reopened the changed file. Both neighboring marks survived. The busy review kept four threads distinct. A Git-backed plan comment and a private code draft reached both devices without a GitHub write. The shared JSON selected the host and snapshot suites in isolation. |
| [Viewer](https://github.com/kyleve/Stuff/commit/c75097c5674624264ca6099c3cd5e19dc1dcc051) | Opened a real duplicate recording on the iPhone simulator and Catalyst. In the first capture, the MacBook displayed two copies at step 111 and one at 112. After adding observation points, the same transition is at 116 and 117. Use **First failure** in either file. Filtering an interleaved send did not hide First failure. Verified keyboard navigation, scrubbing, accessible labels and closing in Catalyst. An early setup timeout records the last completed step and blocked work. A failure at 1,025 retains its summary but the timeline ends at 1,024. |

**Cost and cleanup.** Running the [opt-in stress checks](../../Apple/Apps/MrReview/Tools/README.md#run-a-review-on-two-devices) returned the temporary parent to zero files and zero allocated bytes after 200 sequential worlds and eight overlapping worlds. With [fixture version 1](../../Apple/Apps/MrReview/Tools/Tests/ReviewShapes.json), 539 files and 96,288 added lines required three cold requests (145,359 response bytes), two patch requests (1,504,663 bytes) and three warm requests (zero bytes). The warm read made no GitHub call or checkpoint. The figures measure application payloads on one Mac.

**Checks.** `./test --skip-rule-tests --record never MrReviewHostTests MrReviewCoreTests MrReviewTests MrReviewUITests MrReviewUISnapshotTests` passed 337 Swift package tests, process checks with real HTTPS and WebSocket connections, 492 iPhone simulator tests and 12 snapshot tests. The two groups of 41 and 10 world tests took 11.83 and 15.64 seconds. Four deliberately triggered issues were expected. The recording directory stayed empty. Six focused tests passed after tightening alias validation. All 32 test selection checks, SwiftFormat and SF Symbol lint passed. `./test --dry-run --base a0d019eb9` selects all 34 iOS bundles because the test project now bundles a shared fixture. The local run covered the affected bundles. CI runs the wider selection.

**Review and next action.** Independent review caught a missing interruption check for POST images, a fixture tied to the build checkout, insufficient setup diagnostics and gaps in the stack, observer and skipped-test checks. The fixes ship with regression coverage. See [what the observers can see](../../Apple/Apps/MrReview/Tools/Tests/WorldCoverage.md#what-can-fail-between-two-reads). Check the published Mac job and remaining review threads before marking 08c complete. Physical device, full VoiceOver and installed upgrade trials remain with [05a](05a-phone.md) and [07](07-ios.md). Webhook delivery awaits a receiver. Randomized exploration remains deferred.
