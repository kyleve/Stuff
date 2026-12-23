# MrReviewCore

The Apple client owns pairing, transport, the authorized plan library and a local SwiftData cache. [App setup](../README.md) covers the Mac command. [MrReviewUI](../MrReviewUI/README.md) owns reader state.

Call `ReviewSession.open()` once per process. Use the address from the trusted terminal to construct `ReviewServer`. Pass it and the one-time code and device name to `pair(server:request:)`. Use `setActive(_:)` with aggregate scene activity and `refresh()` for manual catch-up. Read a plan with `read(_:allowOlderCopy:)` and request figures with the returned digest. Keep each scene pinned until the reader accepts a newer draft.

A successful exchange grants full owner access. The app stores the returned bearer and validated server together in this device’s Keychain before the first sync. A failed first pull can then resume normally. If the exchange reply is lost or Keychain rejects the save, follow [device recovery](../App/README.md#recovery-and-inspection).

Ephemeral HTTPS and WebSocket sessions refuse redirects. For the exact Tailscale name they use system trust and hostname checks, allowing normal certificate renewal. For loopback they check the leaf against the terminal’s SHA-256 fingerprint and validate it as the sole anchor. Both paths require exact API equality before accepting a REST result. Download versions are diagnostic. An API mismatch, denied route or unknown credential preserves queued work. Only a matching service that explicitly confirms revocation retires the pairing. If another checkout took over the same address, restore the original service registration to resume, or copy unsent work before forgetting this pairing.

The paired service supplies an ETag on successful GETs. Validate the SHA-256 of the decoded response and continuation before caching either. A later 304 must match the cached tag and continuation. For uncompressed POST responses such as a progress image, reject a short transfer when the service supplies the length. This protects against accidentally reusing a partial transfer. HTTPS and pairing still authenticate the service.

Use `history(_:)` to list named revisions. The client follows the service’s continuation header with the same history digest and publishes the list after the last page arrives. A damaged archive can return only verified entries with a separate warning. Supply an entry to `read(_:allowOlderCopy:revision:)` and its ID to `image(reviewID:digest:assetID:revision:)` to request that capture. A missing historical body or figure stays unavailable. Only a draft can fall back to an older cached draft.

For a link with a draft digest, use `linkedDraft(_:digest:)`. It checks the authorized cache for the exact copy and fails if the requested draft is unavailable. A displayed draft stays pinned when its inputs change. The service rejects requests for figures from a superseded draft. A previously cached figure can still display. Open the latest draft or a matching named revision to load an uncached figure.

REST owns inventory and cursor recovery. A WebSocket hint schedules another pull. One in-flight pull gathers a complete batch in memory, then commits its inventory and cursor atomically. Interruption replays from the last complete checkpoint. Foreground polling also catches missing hints. After a successful update, removed plans lose their cached bodies and figures. Revocation retires the pairing. An offline device can only learn about revocation on reconnect.

## Device storage

The private SwiftData store excludes cloud backup. **Settings → Storage** starts with a 128 MiB download limit. Plan bodies, history, figures, discussions and repository reads share that budget. Each cache write and limit change removes the least recently used rows until the payloads fit. Opening an older draft updates its access date separately from its save date. Repeated reads of a row within a minute share one timestamp. Earlier format 3 rows start with their save date. A response larger than the entire budget can display once without displacing other downloads.

**Clear Downloads** uses that same inventory. The catalog, repository registrations, Home, progress, queued work and recovered text stay outside eviction. Open windows can still hold content in memory, and active reads can populate the cache again. Figures load on demand, so a never-opened or evicted figure may be unavailable offline. **Reset Review Data** keeps the pairing. Copy important unsynced work first. Forgetting or confirmed revocation removes pairing and private copies.

Use `measureStorage()` to read local totals. Reader files count allocated storage, including SQLite sidecars and external blobs. Database space can remain allocated after a deletion. If a measurement fails, the report omits that total. The separate counts and payload sizes come from the store. Only an explicit **Send Report** posts the previewed sample to the paired Mac. Replacing the pairing invalidates the sample.

Use `queueDecision(_:)` to advance the initiating window once a mark or skip is durable. A reply to an upload can arrive after that window closes. Retire an accepted write and store its receipt together. Keep the exact target out of remaining work until a read begun after acceptance saves fresh rows. Concurrent readers share those rows. An older response cannot replace them. Uncertain uploads keep their original IDs for retry. A rejected action retains its path for navigation only.

## Store replacement

Every authenticated request carries the API version and both store identities. A queue belongs to the credential, service store and device store that created it. Changing a download number leaves that scope intact. A successful pairing stores the starting identities with the credential.

At cold reset, save the proposed replacement device ID in Keychain before clearing anything. Reuse the same predecessor and replacement across interruptions, even a second offline reset. While this change is pending the transport can only ask the mini to acknowledge it. When the mini reports its own reset, use the same exchange without requesting a new device ID.

Invalidate suspended readers and persist the retired scope before contacting the service. A restart can still show copyable text for this credential in **Settings → Saved Text** while the handshake is pending. Fetch an authorized inventory through a fresh transport and replace the local snapshot. Keep recoverable text separately. Only then advance Keychain and make the new transport available to writers. If a crash separates the store save from Keychain, repeat the handshake and retain text already recovered under the same credential. A reset cannot settle an uncertain GitHub send. Check the original review and delivery status first.

## Editing offline

All windows observe the same outbox for a review. Each save updates SwiftData before the editor reports local success. A pull fetches the authorized inventory before draining pending sends and syncing private draft tips. The device overlays outstanding edits on each response. Editing a shared parent on two devices preserves both children. An accepted send retires only its own version.

Each pass takes one snapshot of eligible sends. Returning a refused send to drafts during a different delivery cannot put it back in that pass. An explicit retry belongs to the next pass. The [withdrawal model](../Tools/Specifications/DiscussionWithdrawal/README.md) checks this ordering.

The queue has no cache eviction policy. A transport failure keeps the exact operation for retry. A definitive refusal leaves the input available for inspection and allows unrelated sends through. If the Mac refuses an oversized draft, shorten it in the same editor. Once the Mac accepts the correction, the device clears the superseded edits and preserves any sibling drafts.

The device stores a receipt and the corresponding draft removal together. If the reply was lost, the checkout can recover the original result while the plan remains authorized. Replaying the same action and operation ID through a different PR link only returns the saved receipt. It neither appends an event nor sends a new request to the agent. A new post from the linked reader still needs its original binding. Removing plan access purges the affected queue. An offline copy reflects the last known permission until reconnect.

Refresh before confirming a batch or sharing a question with Codex. Replay the saved permission and agent ID unchanged after interruption. If the Mac rejects a changed binding, review the question and authorize a new request. Check the linked conversation before resending a copied batch. Treat a stale or offline clearance report as historical.

The reader uses private store format 3. Before changing from an older format, save unsynced work with the old app. Use the [device recovery instructions](../App/README.md#recovery-and-inspection) in the new app.

On the service branch, `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` exercises the client through two-device tests. The [reader PR](https://github.com/kyleve/Stuff/pull/714) adds the `./test MrReviewCoreTests` bundle. For a transport check, pair a disposable library, open a figure, edit the draft on the Mac and confirm a refresh offer. Stop and restart the service. A different loopback certificate at the same address must fail until paired explicitly.

## Pull requests

The app restores Home and listings for the last authorized pairing before contacting the mini. Windows share Home and concurrent reads of the same listing, file or rule version. Closing the last interested window cancels that file request. SwiftData keeps complete comparisons, patches, Markdown pages and requested images under the pairing and repository registration. Large payloads can use external storage within the same cache budget. An exact patch or image can be read again without a network round trip. A protocol viewer revalidates its manifest when online, since the owner can attach a checker run to an existing comparison. Offline it can reopen a saved manifest for that pairing, repository, comparison, target and choice of base or proposed settings. Retiring the repository removes those saved reads with the rest of its diff cache.

A saved PR listing includes the service’s category totals, ordered stack numbers and focus previews. They share the listing’s registration and survive a transport failure. An access denial removes the listing. Changing the display details alone does not change the pinned comparison.

The app requests syntax colors separately from text. `pullSyntax(_:context:)` shares reads and caches the result for that registration, comparison, file, context and color format. `snippetSyntax(_:language:generation:)` sends the exact code from a displayed fence only to the same paired service. Its bounded, in-memory cache uses the source digest and normalized grammar and clears on retirement. Failed color reads leave the original text available.

Use `pullDocument(_:fileID:side:)` for the whole Markdown page at the merge base or head. Figure handles from that page go to `pullDocumentAsset(_:fileID:side:assetID:)`. Both reads share in-flight work and reuse cached bytes for the exact comparison, file and side. An older mini that omits archive metadata supports the patch view only. A current mini sends an empty list when there are no verified plan revisions.

Use `currentComparison(_:)` to check a general PR link against a window. It asks the mini for a fresh GitHub observation and leaves the saved latest pointer alone. A new window opened from that general link also requests fresh metadata. Ordinary inbox opens can use the recent listing. The store orders overlapping writes separately for each cache entry. Opening an older link preserves its exact comparison. Only opens by PR number update the saved latest pointer.

The saved comparison carries its timestamp separately from GitHub metadata and omits plan shortcuts until the mini verifies them. Use `readDiscussion(_:)` to tell a cached discussion after a network failure from a live response. A failed read alone says nothing about delivery. Keep submission receipts and GitHub issues visible independently. The first page of a large comparison can be previewed while the rest loads. Only a complete, validated inventory supports review actions. Source retirement removes its cache. An embedded plan carries its binding through queued discussion operations, so a replacement cannot receive an old send.

Rule results apply only to the requested comparison and settings tree. A shared version change prompts visible files to reload. Changing an override requires an online response. If classification is unavailable, the reader keeps the underlying patch accessible.

The code editor journals private changes on the device before waiting for the mini. A reply pins the file and GitHub thread ID. GitHub supplies a patch with context for display, while a new line comment must quote the selected source exactly.

Use `ReviewSession.refusal(for:)` to distinguish rejected private versions from pending ones. A lost acknowledgement holds later edits behind the exact version being retried. A rejected version stays on the device until the user discards it or saves a correction. Before sending a correction, the app redirects pending edits to the last accepted parent and removes the rejected text in one local transaction. Retries then use the same saved version, even after relaunch. The app checks queued versions again after launch. Only an explicit user action may submit a preview, resolve a thread or reopen it. After an interruption, read the [delivery journal](../Tools/CodeDelivery.md) on the mini before offering another action.

Queue file decisions, visits and device bookmarks before sending. The session keeps the latest acknowledged decision receipt so a brief Undo action can verify the exact write, review and target against the current ledger. A failed mark stays available for retry with its original ID while unrelated files continue syncing. The mini owns the confirmed count and saved comparisons. The device caches the last 16 inventories for offline reading. Dismissing an uncertain request only forgets the local copy.


## Refresh while reading

A slower window can receive an older discussion after another window has saved a reply. The [device cache](Sources/ReviewOutbox.swift) keeps the newest snapshot captured by the mini while requests overlap. A late callback returns that snapshot too. PR drafts are shared across comparisons, but the available Ask destinations belong to one comparison. Device-only edits and the saved workspace are read together before returning to the reader. See the [ordering checks](../Tools/Specifications/DiscussionOrdering/README.md).

A socket hint and the 15-second foreground poll share one refresh task. It samples the service versions before reading. A change during a read survives for the next pass. Each service start creates new versions. A manual refresh also asks the mini to scan disk. A minute between full reconciliations bounds the delay for time-based Home changes while active. Pending device work still gets delivery attempts when the versions match.

A private HTTP validator saves bytes only after the service confirms a read. The pairing owns a separate in-memory cache of up to 64 responses and 8 MiB. Only the device store supplies offline reads. A Home response carries its check time, so an unchanged version usually saves the entire Home request.

## Testing a paired session on a Mac

The [local package](Package.swift) compiles these same sources for [two-device service tests](../Tools/README.md#run-a-review-on-two-devices). It shares the service’s local API package and leaves app credits and UIKit scene handling to the app. The root package still owns the reader build.

The tests inject a connection below `PairedTransport`, a vault and a clock per device. Encoding, cached reads, status checks, decoding and outbox reconciliation all use the client code. A normal app launch uses the pinned URL session and real waits for polling and reconnection.

## Bundled credits

`ReviewCredits.bundled` decodes the app’s CreditKit report once on first access. The result retains failures so About can distinguish missing or unreadable credits from a populated report.
