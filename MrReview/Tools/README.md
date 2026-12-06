# Mr Review on the Mac

Follow the [app setup](../README.md) for the trusted installation, including the pinned Chromium renderer. Use the repository’s Swift toolchain on macOS. The first build downloads dependencies. After setup, reading and pairing need only loopback. Start one foreground process per checkout and choose a free port for each.

```sh
./mr-review serve
./mr-review serve --port 8790
```

Use one of those commands. If another process occupies the port, leave it running and select another port. Wait for the readiness message. In a second terminal run the following commands as the same macOS user.

```sh
./mr-review status
./mr-review list
./mr-review read 2026-12-06-plan-review
./mr-review pair --plan 2026-12-06-plan-review
./mr-review link Plans/2026-12-06-plan-review/README.md --section review-focus
```

- `read` prints the document map and input checksums. Use this local output to inspect what a grant will share.
- Paste the **secret** output of `pair` directly into Mr Review. Clear any shared clipboard. Never paste it in chat, Git or a log. Omitting `--plan` grants every plan including unpublished and future ones. Issue one credential per device. Use `grants` and `revoke ID` to withdraw one. Revocation takes effect on the host immediately. Offline copies remain on the device until it reconnects or clears its cache.
- Share the output of `link` with a [source fallback](../../Plans/README.md). The app resolves the opaque target only inside an authorized pairing. A stopped registration can still verify a link. An unregistered checkout, missing page or unknown anchor fails without guessing.
- Stop with Ctrl-C. Closing the app leaves the service running. Restart in the same checkout on the same port to reconnect. After changing ports issue a new pairing and revoke the old one. A port match alone never proves server identity.

## Trust boundaries

For untrusted content, stay in the trusted installation. Put `--checkout /absolute/path` **before** the command on every invocation. The launcher builds the trusted package and resolves the trusted renderer there. Never use tools, shell setup, PATH entries, dependency manifests or environment hooks from the input checkout. Use Git metadata you control. See the [document reader](../Portable/README.md) for inert Git inventory, ignore rules, path confinement and file limits. An unpublished working edit can become readable immediately. Do not put secrets in included files.

Only the logged-in operator and processes they trust should have access to that account. The launcher uses the kernel peer UID on a private Unix socket for local administration. The service checks both peers and exact build identity. No app route can create grants, reset storage or run commands. Removing access to that macOS account removes command authority. Revoke issued device grants separately.

The app connects to IPv4 loopback with HTTPS and WSS. It checks the full certificate fingerprint before sending the bearer credential. The one-year local certificate and private key live in the owner-only registration. The store retains only credential hashes. Recreate the registration and pair again to rotate the identity. This version serves the local Catalyst app and iOS simulator. It does not listen on the LAN.

## Continuity and recovery

Private state lives under Application Support in `Mr Review`, keyed by the canonical checkout path. Set `MR_REVIEW_HOME` to a separate trusted directory for disposable tests. Use the same value for every command. Keep it outside the checkout. A single process lock protects each registration. When the lock is held, local commands must reach that owner. A failed connection can mean startup or shutdown. Retry `status` without opening the database independently.

The service binds review IDs to the installation, checkout, branch and series identity. Replacing a series retires its previous ID and narrow grants cannot follow the replacement. After changing the checkout or branch restore the original or deliberately establish a fresh registration. Select and pair again when continuity is lost.

Install matching builds first on a version error. Never erase state just to recover from a dropped connection. For an incompatible private store or an intentional identity change stop the owner, preserve anything needed, then use `./mr-review reset --confirm`. This discards the identity, grants, review IDs and cursors. Old app links stop resolving. Checkout files remain intact. If reset was interrupted repeat the same command. Restart, pair and regenerate links.

## Service internals

Hummingbird serves authenticated reads with `X-Mr-Review-Build` and a bearer credential. Swift Service Lifecycle owns signal handling, the listener, control socket and checkout observation. A serial executor owns the SwiftData checkpoint and synchronous source operations. API reads recheck grants and physical source binding. A rendered response rechecks the selection and digest after conversion. The application inspects only an isolated synthetic service fixture in DEBUG using the same schema and factory.

| Endpoint | Behavior |
| --- | --- |
| `GET /api/sync?since=cursor` | Omit the cursor for an authorized snapshot. Follow `more` pages of at most 64 updates or removals. A reset replaces the inventory. Each grant retains its last 16 distinct inventories. |
| `GET /api/reviews/id?digest=value` | Return the exact draft map or a conflict when the draft changed. |
| `GET /api/reviews/id/assets/assetID?digest=value` | Serve an included image at the same digest. Convert SVG and Mermaid to PNG offline. Unsupported or failed previews leave the source available. |
| `WSS /api/events` | Send only a coalesced refresh signal, including one after registration. Pull over HTTPS after subscribing and reconnecting. Rejected upgrades return a transport error. Use HTTPS to diagnose authentication or build mismatch. |

FSEvents, periodic reconciliation and explicit pulls revisit disk. Notifications carry no authority. A scan commits registrations and grant cursors before notifying authorized subscribers. Missed notifications are harmless. If a source changes mid-read refresh and retry. File observation failure falls back to polling.

The service disables framework request logging and records only fixed operation names and timings via OSLog. A native PeriscopeCore build works on its own. Adding the root package to this standalone consumer fails SwiftPM graph validation because both the root and portable packages declare `MrReviewAPI`. Keep the small diagnostics boundary until the package graph has one owner for that module.

## Verification

After renderer setup, run `./test MrReviewHostTests` from the trusted repository root. It includes all three standalone Swift packages. To isolate a failing service check, use the corresponding command below.

```sh
swift test --package-path MrReview/Tools --disable-automatic-resolution
mise exec -- ruby MrReview/Tools/Tests/command_test.rb
mise exec -- node --test MrReview/Tools/Render/render.test.mjs
```

The process test uses a disposable Git checkout, ephemeral port, real TLS and WebSocket clients, restart and destructive reset of only its temporary installation. It also builds a disposable native client from the app’s actual pairing and transport sources. This checks URLSession certificate pinning, HTTPS content and image reads, live WebSocket refresh and stale digest rejection without an app signing dependency.

## Name a review revision

These commands work with the listener running, stopped or never registered. Use the same trusted installation and checkout throughout. Keep the private request until publication is verified. A typical capture starts like this.

```sh
series=Plans/YYYY-MM-DD-topic
private_dir=$(mktemp -d)
./mr-review prepare "$series" --out "$private_dir/request.json"
```

Read the comparison and check each changed input. The command prints a unified diff on stderr and the prepared request on stdout. Numbered directories beside the request retain exact before and after bytes under an inert `.source` suffix. These include unpublished content. Inspect images with a safe viewer. Treat active markup as source. Each directory corresponds to the numbered entry in the comparison. The first capture compares against an empty series.

Write a UTF-8 explanation in `$private_dir/reasons.md`. Mention every changed logical path and explain why each material edit matters. Several paths can share a reason. Include figures and supplemental data. Replace the example title and author.

```sh
./mr-review record "$series" --request "$private_dir/request.json" \
  --name "Safer updates" --author "Reviewer" < "$private_dir/reasons.md"
./mr-review check "$series"
./mr-review history "$series"
```

`record` installs one immutable entry under the series’ `review/versions` directory. It never stages, commits or pushes. Verify that publication includes all referenced bytes, including previously untracked files. `check` validates the local timeline with the portable validator. Follow the [publication checks](../Portable/README.md) to verify the actual Git tree.

- On interruption retry the **same** request, arguments and explanation. An installed operation returns its original receipt even when the draft has moved on.
- If a new capture went stale, prepare again in a fresh directory and revisit the reasons. Preserve the old request while investigating an uncertain result.
- After divergent captures, inspect all branches with `history`. Settle the live draft, append `--reconcile` to `prepare`, then review against every tip. Append `--order ID,ID,... --base ID` to `record`. List every prior ID exactly once with parents before children. Select one current tip as the comparison base. Keep earlier entries intact.
- For an immutable app destination append `--revision ID` to `link`. Add `--from ID` to compare a named baseline with that revision or the live draft. Supply full IDs. Use `source Plans/SERIES/PAGE.md --revision ID` to locate the exact archived source for a Git fallback. Unchanged inputs can belong to an earlier entry.

The library advertises a separate history digest. Fetch the timeline from `GET /api/reviews/id/history?digest=historyDigest`. When the response includes `X-Mr-Review-Next`, pass that ID as `after` and keep the same digest. On a conflict refresh the inventory and start over. Each page keeps complete explanations. Add `revision=ID` alongside the expected digest on review and asset requests to read captured inputs. The host never substitutes a live file for a missing archived one.

History catch-up includes the logical paths and before and after hashes of changed inputs against each parent. Fetch the selected revision and its assets when opening a comparison. A history warning means the app can show only independently verified entries. Open an intact revision by its explicit ID. Repair the archive and run `check` before relying on a complete timeline. A repaired archive is rediscovered on refresh.
