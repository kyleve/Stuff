# Move a review between devices

[Phase 04f](04f-performance.md) changes when reads run. Serve prepared snapshots and show scoped saved content while revalidating. Use versioned invalidations and recover missed changes over REST. Retain the delivery, authorization and recovery rules below.

Start a reply on your laptop and let the draft sync. On the train, tap **Continue reviewing** on your phone and open that draft. If the connection drops when you send it, the phone keeps your words and checks whether the mini saved them. Retrying that send should show exactly one comment when you return to your desk. If you deliberately send two different versions, the second appears as a follow-up.

This is the shared v1 design for [R-28 through R-30](README.md#requirements). The [numbered phases](README.md#execution-order) own delivery. Endpoint names, storage choices and the example values below are proposals.

![Illustrative interruption. The phone sends a comment, loses the acknowledgement, then uses REST to catch up from its saved cursor and confirm the original save. A socket hint lets the desktop fetch the same comment.](illustrations/sync.svg)

## One API on the Mac mini

The mini owns the service, checkout and receipts. The laptop and phone are clients. A pending send can survive on the laptop without reaching the mini. Name the machine that saved the work so a local draft cannot be mistaken for a shared comment.

Both apps initiate their own authenticated connections. The laptop reaches the mini privately over Tailscale from [05](05-tailscale.md). The phone joins in [05a](05a-phone.md) with its own pairing. Loopback works only on the host itself. Neither app needs an inbound webhook. A foreground client can use Apple's [WebSocket task](https://developer.apple.com/documentation/foundation/urlsessionwebsockettask). All app reads and writes use REST. The original reader checks a shared build ID. From 06, [match the API version](06-api.md#match-the-api-version) for connected operations. Each app has its own release number. Check again on reconnect before sending pending work.

| Path | Responsibility |
| --- | --- |
| REST | Fetch a consistent starting view, catch up from a saved position, read exact content, submit an action and check its outcome. |
| WebSocket | Tell each connected, authorized client that something may have changed. Coalesce bursts. A hint carries no review content and cannot confirm a save or advance a cursor. |
| Device storage | Persist a bounded private cache, its last applied cursor, drafts and pending operations. Show what is cached, stale, missing or still only on this device. |
| Mac storage | Keep a durable, bounded history of observed changes, operation outcomes and shared personal state outside Git. Git holds plans, guidance and discussion. GitHub owns submitted code conversations. |

Use the [Mac service operations](01-reader.md#compose-the-mac-service) from both transports and local commands. Adapt Where’s [change broadcaster](../../Apple/Apps/Where/WhereCore/Sources/Persistence/StoreChangeBroadcaster.swift). Give each subscription its own stream with at most one pending wake-up. Signal only after a durable change visible to that subscription. Recheck access on delivery and retire the stream on revocation. A slow or disconnected reader cannot consume another reader’s signal. Test two subscribers, a disallowed third and a failed save. Keep REST catch-up independent of the stream.

Record app and worker changes after their source accepts them. Also detect edits made outside the API. Watch selected files and Git refs, reconcile on startup and periodically rescan for missed changes. Include agent edits, new commits, CLI writes while the service was stopped and changed figures at an unchanged path. Refresh selected PR metadata and discussions on the Mac, including edits without a push. Respect GitHub throttling and expose last successful checks. A live socket says nothing about upstream freshness.

A crash can separate a file write from recording the change. Reconcile durable source identities before reporting catch-up or retrying. Make new history available before sending hints. A periodic comparison must repair a missed hint or a missing history entry. If continuity cannot be established, require a fresh snapshot.

## What SwiftData stores

If the phone loses its connection while sending a comment, three records can disagree. The phone has a queued send. The working tree may already contain the comment, even before a commit. The Mac may still owe the phone a receipt. Keep the same operation ID across all three so a restart can reconcile them.

Use separate local [SwiftData containers](https://developer.apple.com/documentation/swiftdata/modelcontainer) on the service and in each app installation, including Catalyst on the same Mac. Disable CloudKit for these stores. REST and WebSocket hints remain the only device sync path. Keep pairing secrets and tokens in the Keychain.

| Owner | Durable state |
| --- | --- |
| Mac service pairing (phase 06) | Keep the installation identity, grants and revocations across review data resets. Only the matching installation may reuse them. |
| Mac service review data | Selected checkout identities, bounded changes and cursor generation. Add operation receipts, shared drafts, private review progress, reminders, snoozes and bookmarks as their phases arrive. Keep these outside the checkout. |
| Each app | Authorized cached content, last consistent inventory and cursor per service and scope. Preserve private drafts and queued operations across cache refresh, eviction and relaunch. |
| Git checkout | Plan prose, figures, revision history, guidance and thread events. A note or comment counts as saved on the Mac only after its file write succeeds. |
| GitHub | Submitted code discussions and review outcomes. A local receipt records what was confirmed there. |

**Store access.** Use an isolated Swift store owner such as a [model actor](https://developer.apple.com/documentation/swiftdata/modelactor). Keep contexts and model objects inside it. Return immutable values and domain IDs. No SwiftData object identifiers belong in Git, links or the wire format. Explicitly save before acknowledging durability. On failure roll back or discard the context and preserve the pending operation. Recheck preconditions after suspended work.

**One owner for the Mac store.** While the service runs, the CLI sends operations that need private state through authenticated local commands. Keep agent privileges unavailable to paired app clients. With the service stopped, the CLI can open that store after acquiring exclusive ownership. Service startup must acquire the same process lock. An actor alone cannot coordinate two processes. Report contention and let the caller retry.

**Checkout access.** A command such as recording a revision needs only the checkout. Keep it usable with the service running or stopped. Reuse the series lock, validation and stale checks in both processes. When an operation needs both locks, establish store ownership before taking the series lock. Never wait on the service while holding the series lock. Rescan after external edits and on startup.

**Recovery.** Save a page’s records and cursor together. For separately cached large assets, stage and verify immutable bytes before committing references. Recover or refetch missing assets without presenting a mixed view. Adapt the attempt and receipt pattern in [Where’s import recovery](../../Apple/Apps/Where/WhereCore/Sources/Backup/BackupImportRecovery.swift). A SwiftData save cannot atomically replace a thread file or submit a GitHub review. For the comment above, persist the intent, write the attributed event once, then save the receipt and change before notifying clients. If interrupted, inspect the authoritative event by ID and reconcile any pending intent before retrying. For ambiguous GitHub writes use the [submission recovery rules](04c-code-discussion.md). Never infer failure from an absent receipt.

**Pre-release resets.** The durability rules here cover normal use, including disconnection, crashes and cache replacement. A breaking private store change can instead use [an explicit reset](06-api.md#reset-private-state). Explain the loss of private work. In phase 06, retain valid pairings and revoked device records across review data resets. Give each replacement store a fresh generation identifier. Check the relevant service and device generations before accepting work or applying results. Discard stale replies, hints and cursors. Keep surviving queued text available for reconciliation and never stamp an old send with a new generation. The checkout and submitted GitHub reviews survive. A launch failure, connection error or version mismatch alone leaves the store intact.

**Repository reuse.** Follow [PeriscopeStore](../../Apple/Shared/Periscope/PeriscopeCore/Sources/Store/PeriscopeStore.swift) and [its tests](../../Apple/Shared/Periscope/PeriscopeCore/Tests/PeriscopeStoreTests.swift) for local configuration, one schema definition per store, isolated access and test containers. Give Mr Review its own models and storage roots. Use the same model definitions in [DEBUG Inspector](01-reader.md#persist-the-first-read). Limit service inspection to fixtures. Once the client holds pending work, inspect [a disposable copy](03-discussion.md#inspect-a-pending-send) and keep the original out of reach of erase and recovery actions. Keep SwiftData behind these operations so the CLI and clients share rules without sharing live database files.

## Catch up without a gap

1. **Start.** Fetch an authorized inventory and a cursor for that exact snapshot. A cursor identifies a point in the service’s change history. Keep it separate from the reader’s place in a file. Bind it to the service, access scope and history generation. A named plan revision or Git SHA alone cannot describe replies, reminders or progress.
2. **Listen and pull.** Establish the socket and pull immediately after subscribing, even if no hint arrives. For example, `GET /api/sync?since=142` might return changed references, removals and the next cursor. Fetch needed content by version. Bound pages to a consistent end point. Catch changes arriving during the pull on the next pass.
3. **Apply safely.** Serialize refreshes per scope. If signalled during a pull, run again. Commit each page and its cursor together in local storage. Stage related pages until the new inventory is coherent. Keep the last consistent view visible. If required bytes disappear during paging, restart from a fresh snapshot. Keep explicit placeholders for uncached assets. Never mix versions or advance past missing required records. Ignore late responses from a superseded request, pairing or access grant. Reapplying a page is harmless.
4. **Recover.** Pull on launch, foreground return, manual refresh, reconnect and periodically while active, even with a quiet socket. Retry with bounded backoff. REST alone must converge. After sleep, resume at the last applied cursor. On cursor expiry, a history gap or a forced refresh, replace the authorized cache from a fresh snapshot, preserving pending work separately for reconciliation.

Apply access checks to sockets, hints, history pages, removals and outcomes. From [05](05-tailscale.md) onward, each paired installation sees the whole configured library. Removing a checkout changes that library for everyone. Revoking one device ends its stream and invalidates its cache independently. Protect local data and exclude it from cloud backup. Revocation cannot erase a disconnected device immediately. On detection, stop replay, dismiss private content and clear revoked data under the [device policy](07-ios.md). Warn about pending work before voluntary removal. Never transfer it into another pairing.

## When a save is interrupted

Persist the exact intent before the first send. Keep a stable operation ID, destination, source version, dependencies and delivery state. Distinguish **On this device**, **Sending**, **Saved on Mac mini** and **Needs attention**. Publication and GitHub delivery have their own receipts. Let the reviewer inspect outstanding work and withdraw an unsent action. An uncertain send needs reconciliation before cancellation or replacement.

On reconnect, verify pairing, refresh and reconcile outcomes before retrying eligible work. Preserve order within dependent actions, such as a new thread and its first reply. Allow unrelated saves to progress. The Mac checks access and the original preconditions. For an identical retry return the recorded outcome even if the first save moved the version. Reject reuse with different input. If a receipt expired, verify the source or ask the reviewer to reconcile. Never issue a fresh ID just because the response was lost.

Two devices can submit the same shared draft with different operation IDs. Serialize that decision on the Mac and associate the send with its draft identity, version, destination and action. If already sent, show the original outcome. If still uncertain, reconcile before permitting another send. Two independent drafts can contain the same words, so matching text alone must never suppress a comment.

| Pending work | What happens on reconnect |
| --- | --- |
| Independent comments | Keep both when the original thread and target remain valid. Preserve the exact original revision. If placement, closure or authorship is uncertain, retain the text for inspection. |
| [Guidance](03-discussion.md#leave-guidance) | Sync note changes even at an unchanged plan revision. Recheck actor, scope, target and expected note or source message version. A lost receipt must never duplicate a promoted note. If an agent revises a proposal while the phone is offline, pause the queued acceptance and show both versions for a fresh owner decision. |
| Two sent versions of a shared plan comment | Follow [03’s shared draft rule](03-discussion.md#save-a-draft-or-queue-a-send). The first accepted send identifies the thread. Each distinct, explicitly sent version appends once there while the original destination and open lifetime remain valid. Recover retries by version. Keep incompatible sends pending. |
| Two edits to an unsent draft | Keep both versions and offer comparison and a choice. A send or deletion on one device must not silently discard or resend another device’s edits. Syncing draft text never posts it. |
| Reviewed or skipped | Bind the decision to one complete file or rendered page at the selected version. Include disclosed folds. A saved line position cannot finish a file. Keep changed files outstanding and surface conflicts. |
| Snooze or reminder | Apply only to the matching reason and version. Keep newer work visible and reconcile conflicting choices. Opening an item needs no shared read receipt. |
| Resolution | Recheck the latest thread state. If discussion changed, show it and require a fresh decision. Only the owner can resolve local plan threads. |
| Ask now or a requested batch | Keep unsent intent visible. Distinguish queued locally from accepted by a worker. Recheck scope and request identity. Require a fresh preview if the input changed. |
| Publish or submit to GitHub | Prepare privately offline. Require explicit online confirmation against current targets. If delivery was interrupted, reconcile actual receipts under [04c](04c-code-discussion.md) before another attempt. Reconnection alone never publishes. |

Use discussion and guidance durably recorded on the Mac for its [sign-off check](04-review.md#when-can-the-agent-declare-success). A disconnected phone can hold work the Mac cannot see. Show that limitation, flag pending sends locally and never claim clearance from a cache. A later comment or changed requirement needs a fresh check. Revisit affected evidence under [04](04-review.md#use-guidance-during-work), including earlier completion claims if necessary.

## Continue on another device

Suppose you have two Mac windows open on the same PR. You last stopped at line 184 in one window. On the phone, [Home](04e-inbox.md) offers that one Mac bookmark for the PR. Show its device, time, location and last sync alongside the review and current progress. You can return to the line, open a shared draft or [resume remaining work](04d-incremental-review.md). A direct link still opens its own target.

- Save one bookmark per device per review. Reuse the checked destination for a pinned comparison and a content location, such as a file, side and line, a section or a thread. Verify access and version when opening it. Reveal that target temporarily if folded. Explain missing context and offer a verified fallback.
- Keep windows independent. Filters, folds, layout and scroll offsets stay local. A new bookmark never moves a reader. Visiting a location never marks it reviewed. Keep the evidence that [04d](04d-incremental-review.md) needs for interrupted files separate from this replaceable shortcut.
- After navigation or a pause in reading, let the active window update the device bookmark. Order visits on the device before batching saves. Ignore older updates on the mini, including delayed saves from other windows. Offline positions and edits stay on the device until confirmed.
- Sync private unsent plan and code drafts through the Mac, including their destinations and versions. Keep them outside Git and GitHub until the appropriate send. Distinguish a shared draft from a locally edited copy. Preserve both on conflict. Keep cursor selection, keyboard focus and active scrolling local.
- Update work counts, conversations, progress and temporary file overrides promptly. Keep the active comparison pinned. Offer the newer version without moving either reader, collapsing the current passage or replacing typed text.

## What to prove

Start with [read-only recovery](01-reader.md#keep-the-local-reader-current). Add mutation tests as each operation arrives. Run the same interruption with hints enabled, blocked, duplicated and lost. After connectivity returns and edits stop, compare each authorized projection with a fresh REST read. Verify the original Git history, drafts, receipts and absence of duplicate side effects separately.

Use two devices in both directions. Interrupt a page, expire its cursor, restart the service after a durable save but before acknowledgement, and change access during recovery. Try a direct filesystem edit while stopped and a GitHub reply at the same head. Open a draft on the other device, edit both copies offline and reconnect in reverse order. Expect neither edit to post on sync. Under [Q-34](README.md#discussion-and-sign-off-decisions), explicitly send both edited plan versions and expect two messages in one thread, ordered by acceptance on the mini. Also send the same shared version from both devices while losing the first acknowledgement. Expect one post. Repeat with independent identical comments and expect two. Keep unsent text through a full refresh. Verify the reader stays put until handoff is chosen.

Open one PR in two laptop windows and another PR in a third. Deliver the first two bookmark updates out of order. On the phone expect one laptop bookmark for each PR. Follow the newer location through a fold. Check local filters and layout survive, neither laptop window moves, and the phone can offer its own position back. Repeat after losing access to the pinned version.

On disk, interrupt an app save before and after committing a page and cursor, fail the mini’s receipt save after writing the comment and relaunch both processes. Check the old or new complete page, one thread event and one recovered outcome. Race CLI ownership with service startup. Verify a second store writer cannot enter, interrupted ownership is recoverable and a direct checkout write appears on reconnect. Compare in-memory tests with on-disk reopen results.

The [phone trial](05a-phone.md), [API and reset checks](06-api.md) and [delivery](07-ios.md) cover the complete workflow. Native reminders and alerts on observed activity remain in v1. [APNs](ROADMAP.md#notify-a-closed-app) can be evaluated later. Correctness never depends on receiving an alert or keeping a background connection alive.
