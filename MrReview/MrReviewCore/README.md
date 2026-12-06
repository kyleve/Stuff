# MrReviewCore

The Apple client owns pairing, transport, the authorized plan library and a local SwiftData cache. [App setup](../README.md) covers the Mac command. [MrReviewUI](../MrReviewUI/README.md) owns reader state.

Call `ReviewSession.open()` once per process. Supply the trusted terminal’s JSON to `pair(_:)`. Use `setActive(_:)` with aggregate scene activity and `refresh()` for manual catch-up. Read a plan with `read(_:allowOlderCopy:)` and request figures with the returned digest. Keep each scene pinned until the reader accepts a newer draft.

Persistent pairing uses Keychain. The ephemeral HTTPS and WebSocket sessions check the received leaf against its paired SHA-256 fingerprint and validate it as the sole trust anchor. No redirects or remote service addresses are accepted. A mismatched build needs a matching installation.

Use `history(_:)` to list named revisions. The client follows the service’s continuation header with the same history digest and publishes the list after the last page arrives. A damaged archive can return only verified entries with a separate warning. Supply an entry to `read(_:allowOlderCopy:revision:)` and its ID to `image(reviewID:digest:assetID:revision:)` to request that capture. A missing historical body or figure stays unavailable. Only a draft can fall back to an older cached draft.

A displayed draft stays pinned when its inputs change. The service rejects requests for figures from a superseded draft. A previously cached figure can still display. Open the latest draft or a matching named revision to load an uncached figure.

REST owns inventory and cursor recovery. A WebSocket hint schedules another pull. One in-flight pull gathers a complete batch in memory, then commits its inventory and cursor atomically. Interruption replays from the last complete checkpoint. Foreground polling also catches missing hints. After a successful update, removed plans lose their cached bodies and figures. Revocation retires the pairing. An offline device can only learn about revocation on reconnect.

The private SwiftData store excludes cloud backup. It keeps a 128 MiB payload budget for history, recently saved reads and figures, favoring history and document bodies. Figures load on demand, so a never-opened or evicted figure may be unavailable offline. **Reset Local Data** discards this device’s pairing and cache at next launch.

Run `./test MrReviewCoreTests`. For a transport check, pair a disposable library, open a figure, edit the draft on the Mac and confirm a refresh offer. Stop and restart the service. A different certificate at the same address must fail until paired explicitly.
