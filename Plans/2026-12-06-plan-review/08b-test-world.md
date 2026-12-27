# 08b — Test a review on two devices and one mini

- **Status** executing · implementation delivered, owner acceptance open
- **Builds on** the delivered [plan discussion](03-discussion.md), [PR catalog](04a-pr-reader.md) and [sync](SYNC.md) paths. The installed device trials can continue in parallel.
- **Scope** [US-21 and US-22](README.md#user-stories) · [R-40, R-42 and R-43](README.md#requirements) · [X-08](README.md#not-required-and-explicitly-avoided) · [Q-59 through Q-62](README.md#questions-and-resolutions)
- **Tracking** [Plan review](https://linear.app/kve/issue/STU-368) and [PR review](https://linear.app/kve/issue/STU-369)

## Summary

When a save confirmation goes missing, a test of just one device can miss a duplicate comment.

1. **Reproduce a review with two readers and a temporary server on one Mac.** Exercise the real request and response formats.
2. **Verify recovery from a lost reply and a missed update.** Keep a trace on failure and isolate each test’s files from other runs.

## Losing the reply after a save

You leave a comment on your phone. The Mac mini running Mr Review Server saves it, but its confirmation never reaches the phone. When the phone tries again, the reader on your laptop should show **one comment** and the phone should clear its pending change. We want to reproduce that exact sequence in a Swift test on a developer’s Mac, even on an airplane.

## Review focus

- [Rerun the failure](#reproduce-the-failure-on-a-mac). Which parts of the run can a recording reproduce, and how would we notice if they changed?
- [Measure an unchanged read](#count-the-work-behind-a-refresh). Would skipping the check entirely look like a performance improvement?
- [Recover after a crash](#recover-after-a-crash). How can a fresh run tell which files it may remove while another test is still using its checkout?
- [Cut a receipt short](#send-the-actual-http-messages). If the mini sends HTTP 200 with incomplete JSON, does the phone still know it needs a receipt?
- [Lose the reply](#lose-the-reply). Can you tell whether the mini actually saved the comment before the connection failed? Dropping the request would miss the duplicate risk.
- [Miss a change notification](#miss-a-change-notification). Could a test pass because it quietly fetched fresh data inside an assertion? The phone must stay behind until its own poll runs.

## Lose the reply

The two opening examples sketch tests in the proposed `ReviewTestWorldTests` suite. `ReviewTestWorld.run` owns setup and cleanup. Each run creates a fresh checkout and starts the service in the test process. `createPlan()` opens the example on both devices and waits for both subscriptions before returning. `settle()` finishes work already in motion and leaves future timers alone. Reading a device’s state only inspects what it has already received.

```swift
@Test func offlineCommentSyncsExactlyOnce() async throws {
    try await ReviewTestWorld.run { world in
        let phone = try await world.addDevice("iPhone")
        let mac = try await world.addDevice("Mac")
        let plan = try await world.createPlan()

        await phone.goOffline()
        let send = try await phone.comment("Use SwiftData", on: plan)
        try await world.settle()
        #expect(phone.pendingChanges.count == 1)
        #expect(mac.comments(on: plan).isEmpty)

        await world.network.dropNextAcknowledgement(for: send)
        try await phone.reconnectThroughFirstSignal()
        try await world.settle()
        #expect(phone.pendingChanges.count == 1)
        #expect(world.mini.savedComments(on: plan).count == 1)
        #expect(mac.comments(on: plan).count == 1)

        try await world.advanceToNextPoll(on: phone)
        try await world.settle()
        await phone.resumeChangeHints()
        try await world.settle()

        #expect(world.mini.attempts(for: send) == 2)
        #expect(world.mini.savedComments(on: plan).count == 1)
        #expect(mac.comments(on: plan).count == 1)
        #expect(phone.receipt(for: send) != nil)
        #expect(phone.pendingChanges.isEmpty)
    }
}
```

`reconnectThroughFirstSignal()` restores the connection and advances only the phone’s clock through any reconnect delay. It lets the initial signal through and holds later signals until `resumeChangeHints()`. That gives us a chance to inspect the lost reply before another signal can trigger a retry.

Both failures below can end with one comment. The check **before** retrying tells them apart.

| What went missing | Phone still waiting | Comments saved before retry | Total attempts received by the mini, including the retry |
| --- | --- | --- | --- |
| The request | Yes | 0 | 1 |
| The confirmation | Yes | 1 | 2 |

In this illustrative sequence, A is the ID the phone reuses for the same comment. The Mac can learn about the comment before the phone knows it succeeded.

```mermaid
sequenceDiagram
    participant P as Phone
    participant S as Mini
    participant M as Mac
    P->>S: Send A
    Note over S: Save A once
    S--xP: Reply lost
    S-->>M: Discussion changed
    M->>S: Read discussion
    S-->>M: One comment
    P->>S: Retry A
    S-->>P: Already saved
```

1. Block only the phone’s transport. Its session keeps the pairing and saves the pending change to disk. Finish the offline attempt before reconnecting. Calling `ReviewSession.disconnect()` would remove the pairing.
2. Restore network access. Advance through the device’s reconnect delay if necessary and let the subscription’s first signal trigger one check. Lose the first successful response for this send by returning a connection error after the write. Hold later phone signals until the scheduled retry finishes, then restore normal delivery. The Mac stays online. As the open reader does, observe the updated plan summary and call `session.discussion` to read the change. Verify the Mac saw it before the next poll.
3. Let the phone’s next scheduled check retry the queued send. Count both attempts by operation ID. Check the saved post independently on disk, the phone’s matching receipt and the same comment ID and text on both devices. A discarded queue entry cannot count as delivery.

## Miss a change notification

A contributor pushes a second commit. GitHub’s copy changes first. The mini discovers it on its next check and tells both devices to refresh. Only the Mac hears that signal. The phone should catch up on its next scheduled check while the review stays open.

```swift
@Test func pollingRecoversAMissedUpdate() async throws {
    try await ReviewTestWorld.run { world in
        let phone = try await world.addDevice("iPhone")
        let mac = try await world.addDevice("Mac")
        let pr = try await world.createPullRequest()

        await phone.missChangeHints()
        let next = try await world.github.pushCommit(to: pr)
        try await world.mini.checkPullRequests()
        try await world.settle()

        #expect(mac.head(of: pr) == next)
        #expect(phone.head(of: pr) == pr.originalHead)

        try await world.advanceToNextPoll(on: phone)
        try await world.settle()
        #expect(phone.head(of: pr) == next)
    }
}
```

Start with both catalogs loaded, subscriptions established and initial notifications drained. Keep the phone connected for reads. Suppress its change signals and require at least one to have been dropped.

The mini normally checks GitHub on a schedule. Call `observePulls(now:)` once with a time past the service’s next check, without advancing either device clock. Require a scripted GitHub read. An early check could skip that read and a global clock jump could let the phone poll too soon. A future webhook can drive the same scenario when a receiver exists.

Each device helper observes `pullRefresh` and calls `pullListings()` only when that value changes, just as the window does. Trace the Mac’s version check back to the signal and the phone’s to its scheduled poll. Check the new **catalog** head without moving a pinned diff.

## Send the actual HTTP messages

Imagine the mini saves a comment and sends back half a receipt. A fake that hands the phone a Swift `DiscussionReceipt` can never reproduce that failure. The test should deliver the cut-off JSON and let the app decide what it can trust. The test still reads like the example above. Only the fault changes.

```swift
await world.network.truncateNextAcknowledgement(for: send)
```

The proposed connection carries HTTP methods, URLs, headers, status codes and body bytes in memory. The production client and server own all conversion between Swift values and those bytes. The same trip happens for pairing, reads and failures.

```mermaid
sequenceDiagram
    participant C as Real client
    participant T as Test connection
    participant S as Real server
    C->>T: POST with JSON
    T->>S: Route request
    Note over S: Decode and save
    S-->>T: 200 with JSON
    Note over T: Cut reply short
    T-->>C: Incomplete JSON
    Note over C: Keep pending
```

In this example the mini has one saved post. The client receives HTTP 200 but cannot decode the receipt. It must keep the send pending until a valid retry confirms that same post. Check that the original response had a complete body and the fault actually shortened it. Returning a prebuilt decoding error would skip the very code this test protects.

## Inject the connection

Use the same `ReviewSession`, `PairedTransport`, Hummingbird routes and `MrReviewServiceCore.Library` in both examples. Revision 24 proposed replacing `ReviewTransport` with a fake that passed typed operations. Move the injection point down to the network calls inside `PairedTransport` so the client’s request construction, response checks, cache and decoding all run.

| What we inject | App default | In `MrReviewServiceCoreTests` |
| --- | --- | --- |
| HTTP exchange, including pairing | `URLSession` with the existing trust delegate | Deliver the request to the production router in memory and return the resulting HTTP response and bytes. |
| Change notifications | Authenticated WebSocket | Connect to the mini’s authorized subscription and control signal delivery per device. |
| Time | Monotonic time and cancellable waits | A clock per device drives polling, retry delays and periodic reconciliation. The mini has its own schedule. |
| Device storage and credentials | Persistent app storage and Keychain | A real temporary SwiftData store and in-memory vault per device, with distinct pairing credentials. |
| Mini and external services | The registered checkout and configured integrations | A real service with disposable storage and Git. Inject scripted GitHub clients, local Git transfer and a disabled or scripted agent. |

Use the existing session initializer to inject the vault, pairing function and connection factory. Accept dependencies with live defaults and share the router and subscription authorization between callers. Put every fake, fault rule, manual clock and trace collector in the test target. No test flags, special routes, alternate business logic or process-wide overrides. Unexpected external calls fail the test. Two worlds must be able to run side by side without sharing files, credentials, tasks or clocks.

### Pass the request through unchanged

- **Client.** Inject an exchange taking the finished `URLRequest` and response size limit and returning `HTTPURLResponse` and `Data`. Use it for `redeem` and all paired traffic, including POST reads. Keep cancellation, response limits and build, reset, revocation and cache checks in force. Use the same per-pairing cache on retries.
- **Router.** Extract the route construction from `Listener.application` once. Use `HummingbirdTesting` with `.test(.router)` and the same registrations and handlers. Preserve the encoded path and query, method, headers and request bytes. Pass back the real status, headers and response bytes. Never regenerate a response from a model in the adapter.
- **Address.** The pinned test client supplies `localhost`. The local listener checks `127.0.0.1:port`. In a test-only adapter, rebuild the request head with the actual outgoing URL’s scheme and authority before calling the shared responder. Keep that information per request so two clients can run concurrently. Never substitute the expected address or weaken the listener. Prove that a request for the wrong port fails before a write.
- **Signals.** Reuse the authorization checks for opening the event stream and delivering each signal. Use the real initial signal and coalescing from `Library.subscribe`. Inject event delivery after the client builds the subscription request. A signal tells the reader to check for changes. The subsequent read still crosses the HTTP connection. Keep TLS, certificate pinning, compression, streaming limits, WebSocket upgrade and frame delivery in the real transport tests.

### Make time and failure explicit

- Going offline stops delivery on that device. To lose a reply, drop the encoded response **after** the service commits the write and throw `URLError(.networkConnectionLost)`. Give each fault a precise target, a count and a check at teardown.
- Inject a manually driven clock for polls and retry sleeps. Keep production defaults. Advancing to the next due poll runs all deadlines through that instant in order. Record which trigger led to each read.
- `settle()` waits for work already triggered, including writes, notifications and any reads they schedule. Track outstanding work across task creation and delivery. Ignore idle subscriptions and future timers. Never advance time, force a refresh or use a sleep to guess that the test is done.
- Stop a stalled run after a bounded number of steps, with a wall-clock watchdog as a backstop. Report device, operation ID, trigger, order, pending timers and held replies. Omit credentials and comment bodies.

## Explain a failure after teardown

A test fails in CI. The directories are already gone. You should still be able to see **what happened first**, hand an agent a small recording and rerun the same scenario on your Mac.

### Follow one operation

Make one recorder per world. Give each observed event a sequence number as it happens. Connect attempts, effects and notifications to their cause with local aliases such as A. Mark the device, trigger and that device’s clock reading. Order the display by sequence. The phone can advance five seconds while the mini’s clock stands still. Events from separate clocks need a recorded dependency before we can say that one caused another.

Here is an illustrative failure report for a deliberately broken variation of the [lost reply test](#lose-the-reply). The Mac briefly lists one plan comment twice. This is the same run shown in [the viewer sketch](08c-sync-coverage.md#inspect-a-recording-in-mr-review). A check of the last screen alone would miss step 6.

| Step | What happened | How we know |
| --- | --- | --- |
| 1 | Phone sent A | The mini received attempt 1. |
| 2 | Mini saved A | The checkout has one event for A. |
| 3 | Phone missed the reply | The connection discarded a successful response. |
| 4 | Mac read A | The Mac’s discussion contained A once. |
| 5 | Phone retried A | The poll caused attempt 2 with the same operation ID. |
| **6** | **Mac displayed A twice** | **Expected 1 visible copy, observed 2. The checkout still has one event.** |
| 7 | Mac showed A once again | A later refresh corrected the display. The test still fails at step 6. |

Print the first failed check with its expected and observed values and the events leading up to it. Attach the recording for the [interactive reader](08c-sync-coverage.md#inspect-a-recording-in-mr-review). Include the test, fixture revision, build and format version, controlled actions, observations and counts. Use structured fields with a fixed vocabulary. Omit payloads, paths, real identifiers, secrets, comment text, executable commands and raw error messages. Check both outputs with distinctive private sample values.

Keep the report independent of the world. Capture observations before releasing their sources and include the result of teardown. Hand bounded data to the test runner with a size limit, limited retention and no persistent local archive. Keep failures by default. Give the test runner an explicit way to capture a passing example too. Show where any record was cut short. Prove a thrown error and a nonthrowing `#expect` failure both produce usable reports after cleanup. A killed runner may leave no report. The [crash recovery checks](#recover-after-a-crash) still apply.

### Retrieve the recording from CI

**Upload recordings only when the Mac job fails.** The [host runner](../../Apple/Apps/MrReview/Tools/test.rb) puts bounded failure reports in `test-output-host/mr-review`, outside the temporary checkout. Download the [Mac job’s](../../.github/workflows/ci.yml) `test-diagnostics-macos` artifact within seven days. Look under `host-tests/mr-review` and [replay the affected example](../../Apple/Apps/MrReview/Tools/README.md#replay-a-failed-example). Never include raw traffic or the test checkout. If export fails, keep the original failure visible.

The replay check still runs on every host pass. A child process deliberately fails the examples, then exits. The parent checks the files and replays them in fresh processes. If those checks pass, the temporary copies go away. A developer can explicitly keep a sample locally.

### Reproduce the failure on a Mac

Give the developer a documented way to rerun a named, trusted test with a saved recording. The test constructs a fresh world from its own synthetic fixture. It verifies the recording’s identity and consumes only supported decisions such as advancing a specific clock, dropping a reply or releasing a held notification. Map new operation IDs to the original aliases. The clients and service must produce fresh responses and observations. Feeding recorded results back to the client could hide a fix.

Prove this with both opening examples. Reproduce a deliberately failing check from a clean process and match its first failure. Change one delivery and show the first difference. Report any unconsumed decisions or unexpected events. Refuse executable replay for incomplete recordings, unknown tests or incompatible versions. Replay covers the order the harness controls. Swift can still schedule unrelated tasks differently.

## Count the work behind a refresh

The catalog can look identical after one cheap check or a dozen downloads. Measure one operation from an idle world through the last callback it triggers. Leave setup traffic outside the measurement and keep unrelated activity visible separately. The test below sketches a second, unchanged catalog read with a warm cache and no scheduled poll due.

```swift
let work = try await world.measure {
    try await mac.refreshCatalog()
}

#expect(work.mac.catalogRequests == 1)
#expect(work.mac.catalogStatus == 304)
#expect(work.mac.responseBodyBytes == 0)
#expect(work.mac.catalogPublications == 0)
```

This example proposes a budget for that controlled read. Confirm it against the real handler. Hold the mini’s catalog within its refresh interval so a GitHub check cannot change the input. [Catalog reads and the next deadline](../../Apple/Apps/MrReview/Tools/Sources/MrReviewServiceCore/PullCatalog.swift) currently consult the live clock. Give both the same injected time source, retaining the existing default. Require the expected cached rows too. A client that skips the request entirely must fail. Use a changed head as a positive control, then add a redundant read to prove that the budget catches it.

| Count | Where to observe it |
| --- | --- |
| HTTP attempts and body bytes sent and received | At the injected exchange, by device and operation. Count delivered bytes before a 304 reuses the cached body. Track a dropped response separately. |
| GitHub reads and writes | At the scripted GitHub boundary. Classify by action. A POST can carry a read. |
| Successful storage saves | Wrap the mini’s real checkpoint persistence callback and count after success. Check saved comments independently in Git. |
| Visible state updates | Observe each publication of the reader’s catalog. Keep refresh signals separate. One signal may leave the rows unchanged. |

Keep the counters and assertions in tests. Use existing injection points first. If a caller hides an existing dependency, pass it through with its live default. Verify a known save, a failed save, a GitHub read and a changed publication against independent evidence. Run a control with two publications between calls to `settle()` to catch a counter that samples only the final value. Record actual counts before fixing other budgets in CI. Elapsed time can help diagnosis. These counts do not measure UI frame rate.

## Leave the next test a clean slate

Two tests use the same plan name. One saves a private draft and then fails halfway through. The other must never see that draft. A later run should find neither the draft nor a growing collection of abandoned stores. Individual tests only call `ReviewTestWorld.run`. They never need a matching `finish()`.

### Give each world a home

Use a private, stable temporary parent for this harness on the test host. A run groups one or more test worlds and owns a fresh directory. Each world gets a unique child, even when two tests run in parallel. Here is an illustrative layout.

```text
MrReviewTests/
  run-<id>.lock
  run-<id>/
    world-<id>/
      server/
      checkout/
      devices/phone/
      devices/mac/
      caches/
```

Keep all scratch files there, including Git objects, attachments and SwiftData side files. Give each device independent preferences and credentials, and each world fresh clocks, streams and fault rules. Inject storage paths and preferences where needed. Keep the app’s defaults, Keychain and live checkout untouched. A simulated relaunch can reopen the same device store **within** a world. A different world always starts empty.

### Finish before returning

Register cleanup before setup can throw. On success, failed setup, a thrown error, cancellation or timeout, stop accepting work. Release blocked operations, finish streams, cancel and await tasks, shut down sessions and the service, then release stores and file handles. Verify that cancelled work really stopped, including any Git and OpenSSL helpers. A cancellation request alone does not prove they have exited. Remove the whole world directory and verify it is gone. When the run closes and its last world finishes, remove its directory and then its lock file.

Report cleanup errors as test failures alongside any original failure. A task that will not stop is also a failure. Keep its files protected while it can still write. Record which resource remained, without saving private data or unbounded logs.

### Recover after a crash

A killed test runner cannot execute teardown. At the next startup inspect only the harness’s own private parent. The lock file beside each run is its ownership marker. Create it exclusively **before** creating the directory. Hold its lock while any writer is active and throughout cleanup. A helper that can outlive its parent must share the lock before it starts writing. If deletion fails, keep the marker, report a test failure and release the lock only once all writers have stopped. The next run can then retry the removal.

Take a short lock on the parent directory while creating or claiming a marker. This closes the gap between creating the file and locking it. Use a fresh ID and require both paths to be unused. Release the parent lock before running tests or deleting data. To reclaim an old run, take its marker lock without waiting and recheck the identity of the file and directory before deletion.

| What the next runner finds | What it does |
| --- | --- |
| Another run still holds its lock | Leave it alone, however old it looks. |
| A valid unlocked marker with no directory | Setup or removal stopped halfway. Remove just the marker while holding its lock. |
| A verified run whose lock is now available | Remove that run’s files and directory under the lock, then remove the marker. |
| An unknown entry, link, wrong owner or uncertain identity | Preserve it and report the problem. Never follow links or guess ownership from a name, age or process ID. |

Require a private parent, same-owner regular markers and real directories. Never traverse a symbolic link. Keep the marker until the data has been removed so interrupted cleanup can resume. Never search general temporary directories or the mini’s socket locations for old tests.

### Prove cleanup works

- **Isolation.** Run overlapping worlds with identical review IDs and different draft text. Cancel one during a blocked save. The other must still read its own data and finish. A new world must see neither draft.
- **Failure paths.** Interrupt setup after the first store opens, throw during a test, cancel a waiter and trigger the watchdog. Inject a removal failure. Verify the harness reports it, preserves the first error and can reclaim the residue on the next run.
- **Crash recovery.** Use a disposable child runner. Kill it with data on disk, keep a second runner active and start a third. Verify only the abandoned run is reclaimed. Check that an unknown entry, a link beside the runs and its outside target remain untouched. Also interrupt setup just after marker creation and interrupt cleanup after removing the directory. Verify both restarts reclaim the marker.
- **Surviving helper.** Repeat the crash with a helper still writing in the abandoned runner’s directory. The next sweep must skip it. After the helper exits, a fresh sweep must reclaim that directory.
- **Disk use.** Run hundreds of worlds sequentially and several in parallel in an isolated test parent. Record the baseline, high-water mark and final file count and allocated bytes under that parent. After teardown require a return to the empty baseline and zero remaining owned tasks, streams, stores, handles and helper processes. Record the measured counts and duration so the regular CI checks can stay small.

## Execution

### What the tests established

Codex implemented [revision 27](review/versions/05a93642-7e9f-40e2-ae44-e7421b5591f9-replay-review-tests-and-inspect-the-first-failur/README.md) for [#714](https://github.com/kyleve/Stuff/pull/714) on December 18, starting at `3988c5d82`. See the [client and service changes](https://github.com/kyleve/Stuff/commit/e20164d28cf826785eee53c95dac0be64ddcb286) and the [examples and replay checks](https://github.com/kyleve/Stuff/commit/607eb0cf67879d2c3d0ba8b2872fc5ff8d0566b3). The [running guide](../../Apple/Apps/MrReview/Tools/README.md#run-a-review-on-two-devices) gives the exact commands for a local recording and replay.

The [examples](../../Apple/Apps/MrReview/Tools/Tests/MrReviewServiceCoreTests/ReviewTestWorldTests.swift) start with a phone and Mac already paired. Both have opened the same plan. Each run starts a fresh mini, with its own synthetic Git checkout. The host builds the real reader against the same API as the service. A test connection carries complete HTTP requests and encoded replies through the real router. Each client has a private SwiftData store, vault and clock.

| What we interrupted | Saved before retry | What we saw after recovery |
| --- | ---: | --- |
| Request never reached the mini | 0 | One attempt reached the mini. Both devices saw the same post. |
| Mini saved the post but the reply was lost | 1 | The retry carried the same ID. The phone accepted the replayed receipt and cleared its queue. |
| HTTP 200 carried half the receipt | 1 | The client kept the send pending until a complete matching receipt arrived. |
| Only the phone missed a PR signal | — | The Mac saw the new commit without a poll. The phone made no requests until its own scheduled check. |

Wrong ports, a different build and malformed request bytes failed before a post could land. A build mismatch on a 304 response also prevented cache reuse.

**Work per refresh.** With a warm catalog, one Mac GET returned 304 with zero request and response body bytes. The cached rows remained visible. The phone made zero requests. No GitHub calls, successful checkpoint saves or catalog publications occurred. Changing the head produced a 200 response and one catalog publication per reader. The negative control actually fetched twice and failed the one-request budget. Two assignments returning to the original rows still counted twice.

**Failure evidence.** The child process deliberately fails each of five examples, exits and leaves only bounded, structured JSON. One passing lost-reply recording was 10,426 bytes across 116 steps. The mini received attempt one at step 64 and emitted the receipt at step 68. The connection dropped it at step 69. Steps 81–83 showed one pending send, one saved event and one visible post on the Mac. The phone’s poll ran at step 84. The retry reached the mini at step 90. Steps 110–111 still showed one saved event and one visible post. Replay checks the fixture, build, controlled order, clocks, selected delivery counts, teardown and the first failure. It recreates traffic in a fresh world. It tolerates unrelated callback ordering. Altered delivery, missing attempts, incompatible reports and truncated input fail verification.

**Cleanup on the mini.** The opt-in `ReviewTestWorldTestsStress` run took 120.52 seconds. We sampled the parent while each phone had a pending offline comment. The peak over 200 sequential worlds was 33 files and 1,515,520 allocated bytes. With eight worlds open together it was 264 files and 11,341,824 bytes. Baseline and final counts were both zero files and zero bytes. The test also checked the stores, mini and repository owners went away. Separate tests interrupted setup, killed a runner, kept a writer alive, injected failed cleanup and cancelled a blocked draft while another world used the same review ID. The next world opened empty.

**Review and verification.** Independent code review found a gap between scheduling a save and its first request. The harness now tracks the whole task. It also records attempts on arrival and keeps speculative Git writers out of catalog tests. The host checks include real sockets, TLS, WebSockets, Git preparation and the CLI. The [focused command](../../Apple/Apps/MrReview/Tools/README.md#run-a-review-on-two-devices) passed five consecutive parallel runs. Each reported 29 tests across six suites, including four expected issues that exercise failure reporting. The stress case is opt-in. With `MR_REVIEW_WORLD_CAPTURE=1` the five examples produced five files. Replaying `lostReply.json` from that directory matched the passing run.

- `./test MrReviewHostTests` passed 15 renderer tests and 21 API, 87 document and 207 Tools tests, including the syntax group. All five deliberate failures replayed after the child process exited. The process tests exercised the actual socket and the production client.
- `./test --skip-rule-tests MrReviewCoreTests MrReviewTests MrReviewUITests MrReviewUISnapshotTests` passed 484 tests and nine image checks on iPhone 17, iOS 27.2. The first run timed out opening Settings. Two subsequent runs passed that test without changing Settings.
- `./test --dry-run --base 3988c5d82` selected all four Mr Review iOS bundles and the host tests. We ran those suites, 43 workflow and history tests, `./attribution`, `./swiftformat --lint` and `git diff --check`. The attribution report stayed unchanged.
- The unsigned Mac Catalyst Debug build and `VerifyPlugin.swift` passed. `./mr-review server-app --trial` verified signed startup, pinned HTTPS, pairing across a restart, reading a plan and revoking access on a disposable installation.

**Limits and next step.** Simulated devices exercise session behavior and HTTP bytes. They do not measure rendering, real-time delivery, system notifications or device connectivity. The in-memory catalog has a scripted GitHub provider and skips speculative diff preparation. The real network tests remain separate. No API change or data migration was needed. Owner acceptance remains open. [08c](08c-sync-coverage.md#what-counts-as-covered) builds on these examples by checking coverage for each operation.

### Failure-only uploads

On December 18 the owner agreed in chat to drop the successful-run upload from acceptance. The local replay check already exercises the synthetic failure after teardown. The [failed Mac job at `796568cae`](https://github.com/kyleve/Stuff/actions/runs/50361563043/job/155365891223) also verified the ordinary CI handoff. Its diagnostics contained both `missedUpdate.json` and `unchangedCatalog.json`.

In both recordings, setup timed out at step 68 before the first scripted action. On a Mac running each example alone, replay reached that action and reported the difference. The timeout did not recur locally. The host runner now runs the two-device suite separately from the concurrent Git tests to reduce contention. The worlds still run in parallel with each other. The time limits remain unchanged.

The local `./test MrReviewHostTests` rerun passed. Swift reported the same 207 Tools tests across three groups (172 general, 29 two-device and 6 syntax). All five deliberate failures replayed successfully. The output directory contained no recordings when the run finished.

## Build and verify

Start at the repository root with the [client rules](../../Apple/Apps/MrReview/MrReviewCore/AGENTS.md), [service rules](../../Apple/Apps/MrReview/Tools/AGENTS.md) and [test guide](../../.agents/skills/running-tests/SKILL.md).

1. **Build a host test.** Import both cores with `@testable import`. Try a local package in `Apple/Apps/MrReview/MrReviewCore` using its existing sources and `../API`. Link it to the Tools test target with Hummingbird’s test support. Importing the entire root package would [duplicate the API](../../Apple/Apps/MrReview/Tools/README.md). Keep app credits and UIKit notification hooks in the app build while retaining `NoticeCenter` and `InboxDelivery`. Stop and revisit this boundary if it requires a second client implementation.
2. **Connect two real clients.** Adapt the [existing fixtures](README.md#test-a-review-across-devices) to use the world’s directory and register cleanup as each resource is acquired. Use an unpaired temporary library, start its local lifecycle without binding a port and pair both devices through the router. Override `GitHubPulls`, `GitHubDiscussion` and `PullGitTransfer` before startup. The default Git transfer can reach GitHub. Verify that a wrong authority and a mismatched build fail through the real handlers.
3. **Follow one write.** Run the offline example and the lost request control. Truncate a successful receipt in a separate run. Check the pending state before retry, the matching receipt afterward and one durable comment. Also send malformed request bytes and require a server refusal with no saved post. These controls exercise both decoders.
4. **Follow one update.** Run the PR example with a normal notification, then suppress the phone’s signals. Prove that only its scheduled check recovers the new head. Confirm that a valid conditional read can reuse its cached body and a changed build cannot authorize reuse.
5. **Diagnose a failed run.** Check the [recording and rerun](#explain-a-failure-after-teardown), including [retrieval after process exit](#retrieve-the-recording-from-ci), mismatched clocks, an incomplete file, a failed assertion and a deliberately changed order. Verify the [work counts](#count-the-work-behind-a-refresh) and document the observed baselines and the replay invocation.
6. **Check isolation and integration.** Run the [cleanup checks](#prove-cleanup-works), including the child-runner interruption and disk measurements. Document the runnable examples and verify the tests below. Inspect the app and service targets for leaked fakes and test switches. Run the live transport checks with the default dependencies. The [process test](../../Apple/Apps/MrReview/Tools/Tests/command_test.rb) copies only `Pairing.swift` and `Transport.swift` from the client. Include any new production dependency files it needs.

Run `mise exec -- swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution --filter ReviewTestWorldTests` repeatedly and in parallel. Confirm the filter ran both examples and their controls. Exercise an unused fault and a blocked delivery to verify diagnostics and cleanup.

Run `./test MrReviewHostTests MrReviewCoreTests` for the paired harness. For changes that also affect the reader, run `./test MrReviewHostTests MrReviewCoreTests MrReviewUITests MrReviewTests MrReviewUISnapshotTests --record never`. Check the iOS and Catalyst builds, `./attribution` if dependencies change and `./swiftformat --lint`. Keep the [process test](../../Apple/Apps/MrReview/Tools/README.md#verification) for the real network path.

Record the passing tests, failure controls, bounded example report, work counts, cleanup measurements, commands, source revision and limits here before expanding to [08c](08c-sync-coverage.md). If a helper changes shipping behavior, isolate and revert that change independently. Keep the existing suites running throughout. No service migration or installation is needed.
