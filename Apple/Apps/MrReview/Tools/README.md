# Mr Review on the Mac

Use [Mr Review Server](ServerApp/README.md) to manage an existing installation from the menu bar. The native admin app and its signed helper run on the serving Mac.

Follow the [app setup](../README.md) for the trusted installation, including the pinned Chromium renderer. Use the repository’s Swift toolchain on macOS. The first build downloads dependencies. Local use needs only loopback. For a laptop and a separate Mac mini, follow [private setup](Tailscale.md). Start one foreground process for the library. You can [share additional standalone checkouts](#share-another-standalone-checkout) through the same pairing. After verifying a foreground review, you can [run the service at login](Supervision.md).

```sh
./mr-review serve
./mr-review serve --port 8790
```

Use one of those commands. If another process occupies the port, leave it running and select another port. Wait for the readiness message. In a second terminal run the following commands as the same macOS user.

```sh
./mr-review status
./mr-review list
./mr-review read 2026-12-06-plan-review
./mr-review pair
./mr-review link Plans/2026-12-06-plan-review/README.md --section review-focus
```

- `read` prints a plan’s document map and input checksums. Inspect the whole library before pairing. Every paired installation acts as the owner on all current and future plans, including private drafts. With [Ask now](Codex.md) enabled, a question can share tracked text across the checkout and the linked conversation with the provider.
- Copy the address and six-digit code from `pair` into the app. Enter a recognizable device name and choose **Pair as Owner**. Keep codes out of chat, Git and logs. Clear any shared clipboard. Use `pair --local` for a same-machine app when Serve is enabled.
- A new code replaces the previous code. Each works once on its selected route. Five failed guesses, five minutes or a service restart end the invitation. Once paired, the app reconnects with its own Keychain credential.
- Run `./mr-review devices` and `./mr-review revoke ID` to retire one installation. Names are labels. Use the ID to distinguish duplicates. Where available, the list includes platform, app build, API and the time of the last authenticated observation. Repeated observations of the same build can lag by a minute. A disconnected device may have changed since then. If pairing was interrupted after submission, inspect the list and revoke any stranded entry before trying a fresh code. Revoke and pair again to rotate. A disconnected device can retain earlier material until it reconnects.
- Share the output of `link` with a [source fallback](../../../../Plans/README.md). The app resolves the opaque target only inside an authorized pairing. A stopped registration can still verify a link. An unregistered checkout, missing page or unknown anchor fails without guessing.
- Stop with Ctrl-C. Closing the app leaves the service running. Restart in the same checkout on the same port to reconnect. After changing ports issue a new pairing and revoke the old one. A port match alone never proves server identity.

See [Home and reminders](Inbox.md) for how the service combines these sources and what can wait until the next refresh.

## Share another standalone checkout

An existing pairing can serve additional plans. On the mini, use the same primary checkout as `serve` for the commands below. If needed, put `--checkout /absolute/primary` before the command. Inspect paired devices first. Adding a folder shares **all its current and future plans** with each of those devices.

```sh
./mr-review devices
./mr-review worktree add release /absolute/path/to/release
./mr-review worktree list
./mr-review read SERIES --worktree UUID
./mr-review link Plans/SERIES/README.md --worktree UUID
```

Choose a short, unique label such as `release`. The app prefixes these plan titles with that label. The mini keeps the absolute path private. Use the selection UUID returned by `worktree list` for links, reads and maintenance. Omit it for the primary checkout. Existing links still open their original conversations. Even identical copies have separate links, drafts and progress.

For a copied batch, find the UUID in `worktree list` on the mini. Run file operations such as `batch`, `discussion`, `record` and `clearance` with `--checkout` pointing to that exact folder. PR associations and live Ask now connections belong to the primary checkout. Registering another folder grants neither. A manual refresh picks up external edits immediately. The service also rescans additional folders periodically.

If a registered folder disappears or changes branch, its reviews leave the inbox until the original checkout returns. Restore that checkout or retire the selection and register the intended folder. The same path on a different branch cannot inherit the old links.

```sh
./mr-review worktree retire UUID
./mr-review worktree retire UUID --confirm TOKEN
```

The first command previews the affected reviews, saved private drafts, open threads, pending requests and local differences it could check. Inspect Git for unpushed commits and other unpublished files. Check each device for unsent text. If needed, stop the service and use `export-drafts` in the primary registration to save a private copy. Use the preview token to confirm. Retirement immediately invalidates those review IDs on the service. It leaves checkout files and saved draft records intact. Adding the same folder again creates fresh IDs.

## Enable pull request review

On the mini, run these from the trusted installation. As with `serve`, put `--checkout /absolute/path` before the command when the shared checkout is elsewhere. Authenticate `gh` for github.com as the account you intend to use. Enabling a repository lets **every paired device** read its PRs, including private code. Inspect the current devices before adding a source.

```sh
./mr-review devices
./mr-review repository enable OWNER/REPO
./mr-review repository list
./mr-review pull read OWNER/REPO NUMBER
```

Replace the placeholders with the actual GitHub owner, repository and PR number. The app discovers open PRs, including drafts. You can also open an individual PR by link. The CLI prints JSON. Check each issue before relying on a result. A stack with missing members or changing references leaves the selected PR readable on its own. A failed inventory read leaves the number of open PRs unknown. Retry after the short backoff.

The running mini checks enabled repositories even when every reader is closed. About every 30 seconds it reads open PRs and their stack membership together. It prepares one comparison at a time in the background. This can fetch code for PRs you have never opened. When opening a PR starts discovery, that PR goes first. If another download is underway, one requested comparison can run alongside it. Readers asking for the same Git changes share the capture. A previous comparison stays readable while the new one loads.

The same inventory supplies Home and All reviews with a preview of **Review focus** and the **Change counts** table from each PR description. A valid table takes precedence because GitHub can count a binary file’s Git LFS pointer as text. If the table is absent or invalid, the mini uses GitHub’s file and line totals when available. Stack positions appear in the listing only when every member is open and reports the same complete chain in this repository. Opening the PR can verify a larger stack or one with merged members.

GitHub supplies the base and head commits. When both are already usable in the private Git store, even from another PR, the mini builds the comparison without fetching again. A new repository may need a large first download. Restarts, new pairings and description edits keep this history. No local checkout import is needed. A closed PR or incomplete stack may still need its own GitHub check.

Connected readers learn about changes without moving the comparison under review. A failed inventory reports an issue and retries after a minute. Eligible reads share a verified GitHub access check for up to 30 seconds. Local device and repository revocation still apply to each read. Actions that require current GitHub evidence still verify it separately.

Discovery also tries to prepare the first changed text file with three lines of context, including after a restart. Images stay on demand. If preparation fails, the summary remains available and opening the file tries again.

The trusted installation runs [Shiki](https://shiki.style/) locally with the locked Node dependencies. The worker loads bundled grammars only. It reads each pinned side from its first line to preserve multiline context. The mini returns foreground roles for displayed lines and shares a bounded memory cache by language and source digest. A snippet request contains just the fenced code and language. Keep snippets out of URLs, logs and persistent caches. Files over 256 KiB, snippets over 64 KiB, unsupported languages and timeouts fall back to plain text. A stuck worker is discarded after three seconds. Run `mise exec -- npm ci` in the trusted installation when the renderer dependencies change.

Paired readers share recent text patches in memory on the mini. Each read still checks access and the exact comparison on disk. Changing the file, comparison, registration or context line count requires a separate result. The service keeps at most 64 successful patches totaling 16 MiB of encoded content. Restarting clears them.

A network failure leaves the last authorized registration intact. If GitHub denies access or the account changes, the mini withdraws the registration. Connected readers discard its cached comparisons. To recover, restore access for the original account and run `./mr-review repository enable OWNER/REPO` again. Open the PR again to get a new comparison link. The fresh registration also invalidates pins on a device that missed the interruption. Existing plan bindings and review obligations survive.

Each source records the verified repository and account identities. Keep the mini signed into that account. To stop sharing a repository, run `./mr-review repository retire OWNER/REPO`. Retire the old registration before changing identities. Adding a repository again creates a fresh registration. A disconnected device may retain cached material until it learns of removal.

### Explain and preview review settings

The mini reads each ancestor’s `.mrreview/review.toml` from the pinned **base tip**. The merge base still supplies the old code. Settings edits remain visible. A preview compares the same patch using proposed rules and sets temporary overrides aside on both passes. See the [document reader](../Portable/README.md) for syntax and limits.

A temporary file choice belongs to the paired owner and the open PR. Both devices see it. Changing or resetting it advances the version, so a delayed save asks for a fresh choice. A changed file or newly critical edit can suspend an earlier choice. Check the inherited result before reapplying it. Closing the PR expires its choices, even if it reopens between checks. Turn rules off in the reader to inspect the original diff.

Use a quoted pinned Mr Review link from the app. For `explain`, include the file and optionally its side and lines. The JSON includes the original link, comparison, settings commit and decisions for the whole file. Look up the selected lines in the matching side’s ranges. Other lines inherit the file decision. Each side lists its matches in application order.

```sh
./mr-review rules explain "$FILE_LINK"
./mr-review rules preview "$PR_LINK" --base "$BASE_SHA" --head
./mr-review rules preview "$PR_LINK" --base "$BASE_SHA" <<'JSON'
[
  {"path":".mrreview/review.toml","content":"criticality = \"regular\"\n"},
  {"path":"Where/.mrreview/review.toml","remove":true}
]
JSON
```

Use the full pinned base commit. Without `--head`, supply a JSON array of up to 64 replacements or removals, at most 256 KiB in total. Each path must name a different repository-relative settings file. Send replacement text directly. The service accepts no local file paths and follows no symlinks. Other settings inherit from the base. The candidate identifier is the pinned head commit or the SHA-256 of the supplied JSON bytes.

Check incomplete counts and warnings before relying on totals. Compare representative changes and misses, then review the actual TOML diff before publishing it through the usual Git workflow. These commands leave repository files, review progress and GitHub untouched. If the PR has moved, reopen it and copy a current link.

### Connect a plan

A plan that appears in the standalone library can also receive comments from linked PRs. With the owner’s authorization, associate its existing conversation with one enabled repository. Use the primary checkout that the mini already serves. Repeating setup preserves the destination.

```sh
./mr-review plan lookup OWNER/REPO Plans/SERIES
./mr-review plan register OWNER/REPO Plans/SERIES
./mr-review plan lookup OWNER/REPO Plans/SERIES --revision REVISION_ID
```

Discovery remembers the PR and planning PR named by each valid Plan section, even before anyone opens the comparison. Registration carries those earlier observations into the plan’s clearance checks. A later description edit or closed PR cannot silently remove an obligation. Inspect the candidates in clearance inputs and explain any unrelated ones.

An unbound lookup sets `registered` to false. A successful lookup returns the registration and a verified standalone link. Without a revision the link targets the current draft. Use `pull read` to check the PR’s actual plan reference separately. Review the source and comparison before commenting.

Use `./mr-review plan retire OWNER/REPO Plans/SERIES` to remove the association. Retiring a repository removes its associations too. Both leave the standalone plan, its discussion and existing standalone access intact. Never switch a served checkout under queued work. A replacement series needs a deliberate new association.

### Pause a registered plan for repair

Before a multi-file reconciliation, inspect both copies and pending drafts. Pause **every affected series** in the served checkout before changing files. Keep the branch and series directory identities stable. Use the same installation and checkout for these local commands.

```sh
./mr-review maintenance pause Plans/SERIES
./mr-review maintenance status Plans/SERIES
./mr-review maintenance resume Plans/SERIES --pause PAUSE_ID
```

Substitute the returned pause ID in the last command **only after** inspecting the repaired draft and verifying that the intended changes are present. A pause keeps the existing registration and drafts available for recovery. Ordinary reader and CLI operations report the series unavailable. The pause survives a restart and a private reset in the worktree’s Git administration directory. A review reset preserves the pause and the registered series. If a response is lost, check status before retrying.

Resume checks the same registration and pause, validates the draft and history, and requires every earlier revision, discussion record, referenced evidence file and decision to remain intact. You can bring in a new verified revision. If another branch also changed discussion or decisions, preserve both copies, restore the registered records and handle new requests through the ordinary checked workflow. Never copy an apparent resolution into the registered conversation. A conflicting repair stays paused. After resuming, refresh both devices and reconcile any interrupted requests.

## Record a protocol execution

A reviewer can open the source comparison first. On the mini, run the checker explicitly to add observed states. For the TrackingReconciliation change in PR #263, this command reads the head commit's module, configs and manifest from Git. It also records a successful execution of the current protocol through late permission rejection and quiescence.

```sh
./tla-check --review-at 3f22b9e022e53678fb06e8b6d49039cf1c4cd27f \
  --witness current 'staleRejected /\ Quiescent /\ CorrectAtQuiescence' TrackingReconciliation
./mr-review evidence import "$PR_LINK" --side new --run "$RUN_ID"
```

Use the pinned review link copied from Mr Review and the run UUID printed by the checker. Choose `old` for the merge base or `new` for the PR head. Each import belongs to that comparison, repository registration, revision and model folder. A replacement checks every input before installing the complete capture. Open the viewer again to read it.

The optional witness adds the named observation to its own generated module and configuration. Its timeline ends when the condition holds. The ordinary `current` case separately reports the bounded check. Each receipt contains input and output hashes, tool versions, per-case results and the available states. The checker keeps raw logs in its ignored run directory and writes the bounded import under the owner's private Application Support directory. Gaps and limits stop playback at the preceding state.

For another model, pass a repository-relative folder instead of the short spec name. Add `--repository /absolute/checkout` when its Git objects are in a different local repository. The capture currently supports a flat model folder with regular TLA+, configuration and manifest files and Markdown documentation.

## Resume a review

The mini shares one owner’s whole-file decisions across paired devices. The app sends the same review decision for a completed scroll through a PR file as for the Reviewed button. Bookmarks and visits alone never complete a file. Marks, skips, bookmarks and one undo per review live in private service storage. They never change GitHub, plan comments or clearance. Reopening a file or editing a display rule leaves the decision intact.

For code, the service compares both original paths, modes and complete Git blob identities. An identical rebase carries a decision forward. A change outside the displayed context can conservatively return a file to Remaining. A personal comparison shows changes to the old and new sides separately. Use the actual PR patch when commenting. For a plan, each page includes its Markdown and referenced figures. A named page can share a decision with its live counterpart when the inputs match. The raw Markdown patch has separate progress.

After an interrupted read, inspect the full changed file. The last completed version remains available when its inputs are intact. An older visit arriving offline can reopen work only within that decision’s lifetime. Each device publishes one ordered bookmark per review. A newer location supersedes an older one independently of interruption evidence. Reopen the latest review if an earlier target is unavailable.

### Retention and recovery

The service deduplicates private evidence by SHA-256. Active decisions, undo and outstanding withdrawals keep their evidence. On startup it checks retained hashes, then rechecks changed files during use. Missing evidence returns work to Remaining. Inspect and mark the file again after restoring the necessary inputs. If storage is full, free space outside the service and retry. A failed save cannot establish a new decision.

When a new code mark is saved, its private record also keeps the PR comparison the reviewer read. In **Since my last decision**, a protocol viewer can compare the two head commits or the two base-side commits. A folder with several such marks offers their baselines separately. Source excerpts in a personal comparison are read-only. Choose **Open full current change** to comment on the PR. Earlier marks that retained only file bytes keep their text comparison.

A sweep runs on startup and periodically during progress requests. It waits at least 30 days from observing that a private evidence blob has no remaining reference before removing it. Existing Git pins and drafts have separate lifetimes. A [review reset](#reset-review-data-from-api-0013) clears decisions, undo, device positions and saved comparisons. Save anything you need from them first.

### Inspect and clean up storage

Open **Storage** in Mr Review Server. The manager asks the running helper for a fresh measurement over the local socket. The private store, checkout and distribution folders are separate. Update files include server backups. These are allocated file sizes, so shared APFS blocks can make the actual space recovered smaller.

The mini prepares comparisons before anyone opens them. Only an unpublished capture at least 30 days old can qualify for **Clean Up**. It must have been superseded, closed or belong to a retired registration. An incomplete catalog or damaged evidence can prevent cleanup. The helper recomputes eligibility and checks the preview before making changes. If the selection changes, refresh and review the new estimate.

A comparison becomes permanent before its identifier reaches a reader. Earlier versions could not distinguish shared links from speculative captures, so existing comparisons stay protected too. A cleanup releases Git references only after checking that no retained comparison uses them. Git can keep recently unreachable objects for its own grace period. The estimate covers the saved comparisons and matching indexes only.

In the reader, **Settings → Storage → Preview Storage Report** shows the counts and sizes to send. **Send Report** submits this sample once to the paired Mac. The service saves the newest report on each grant until replacement or revocation. Refresh the Server app’s Storage page to inspect one. Other readers cannot list reports or request cleanup.

## Discuss a plan

Adding a comment saves it to a readable file in the working checkout. Ask for an immediate answer or request a batch when you are ready. Neither posting nor answering commits, pushes or resolves the thread. To link to a thread or guidance note, append `--thread ID` or `--note ID` to `link`. Give a page that still exists, such as the overview, even for a detached discussion.

Local commands use the same verified records with the service running or stopped. Inspect the issues as well as the entries. A partial result cannot establish that review is complete.

```sh
series=Plans/YYYY-MM-DD-topic
./mr-review discussion list "$series"
./mr-review guidance list "$series" --revision REVISION_ID
```

Set `request` to the private batch ID from the confirmed handoff. Run `batch show` and compare `batch.registration` with `current.registration` and the checkout in the copied request. It binds the checkout, branch and series even when the service is stopped. Verify the selected request, assignment and opening IDs are still pending. For example, to answer one batch question, save this JSON privately. Replace all placeholders and give each new operation its own lowercase UUID. For replies and follow-ups, set `viewed.digest` to the exact content digest you read. Include `viewed.revision` when you read a named version. A thread can remain attached to a much older passage.

```json
{
  "id": "operation-uuid",
  "viewed": { "digest": "reviewed-content-digest" },
  "action": {
    "reply": {
      "threadID": "thread-uuid",
      "requestID": "request-uuid",
      "assignmentID": "assignment-uuid",
      "openingID": "opening-uuid",
      "body": "Retrying this version returns the saved event."
    }
  }
}
```

```sh
./mr-review batch show "$series" --request "$request"
./mr-review batch reply "$series" --request "$request" --agent "Planning agent" < "$private_dir/reply.json"
```

Standalone `guidance apply` and `discussion apply` accept `--series-identity ID` to pin local writes. Use the batch command for assigned replies, edit starts and requested evidence. Use the [shared action definitions](../API/Sources/MrReviewAPI/Discussion.swift) for the JSON shape. Both commands read at most 2 MiB of JSON on standard input. A successful response gives the record and event IDs. After interruption retry the exact input, including its operation ID. If the assignment or target changed, inspect it before doing more work. Use `--owner` instead of `--agent NAME` only for a human owner acting locally. The account is trusted to attribute command writes honestly. A paired device cannot select its role.

The verified checkout event is the durable receipt. A device may lose the response or the Mac may stop before updating its private checkpoint. Retry to recover the receipt. A changed version deliberately sent from the same draft becomes a separate follow-up. Private typing alone creates no discussion. If another editor races a write, inspect the conflicting files reported by the [portable writer](../Portable/README.md) and reconcile them before continuing.

## Ask for an immediate answer

Follow the [Codex and ACP guide](Codex.md) to link a conversation and enable read-only questions on a trusted checkout. Plain `serve` leaves this off. Only an authenticated owner action can request an answer or transfer a question. A copied conversation, pending batch or notification never starts a model request.

Permission lives in the private SwiftData checkpoint. Before installing the event, the host binds the granting device, checkout registration, opening, assignment and exact conversation prefix through that assignment. It checks these again before dispatch and append. One model call runs at a time outside the series lock. The host retains the prepared answer privately across an interrupted append. Restart may repeat a model call. Only a matching verified reply proves delivery.

Moving the assignment, resolving the thread or revoking the authorizing device suppresses a late answer. A missing permission, unavailable agent or failed request leaves the question visible. Review it before retrying or move it to a batch. A retry names the exact assignment and displayed discussion digest. A review reset pauses active answers. Check pending work before granting fresh permission. Device pairings, agent bindings and clearance watches survive.

## Review a batch and check a decision

Use the [batch commands](../Portable/README.md#request-and-verify-a-batch) for a requested pass, even while the service is stopped. The [clearance guide](Clearance.md) covers GitHub feedback, governing sources, automatic checks and proof of publication.

## Trust boundaries

For untrusted content, stay in the trusted installation. Put `--checkout /absolute/path` **before** the command on every invocation. The launcher builds the trusted package and resolves the trusted renderer there. Never use tools, shell setup, PATH entries, dependency manifests or environment hooks from the input checkout. Use Git metadata you control. See the [document reader](../Portable/README.md) for inert Git inventory, ignore rules, path confinement and file limits. An unpublished working edit can become readable immediately. Do not put secrets in included files.

Only the logged-in operator and processes they trust should have access to that account. The launcher uses the kernel peer UID on a private Unix socket for local administration. The service checks both peers and the exact API version. Only the local operator can issue a code, manage devices, configure agent access or reset storage. Removing access to that macOS account removes command authority. Revoke paired installations separately.

For same-machine pairing the app connects to IPv4 loopback with HTTPS and WSS. It checks the full certificate fingerprint before sending the bearer credential. The one-year local certificate and private key live in the owner-only registration. The store retains credential hashes, including retired ones across review resets. A compatible service confirms a retired token with `X-Mr-Review-Revoked: 1` on its 401 response. A plain 401 may come from another registration behind the same hostname. Preserve pending work in that case. Recreate the registration and pair again to rotate the identity. Remote clients use [Serve HTTPS](Tailscale.md). Neither mode opens a LAN listener.

## Continuity and recovery

**Leaving 0011 requires one final pairing.** Keep the old installation together until the [scheduled switch](../../../../Plans/2026-12-06-plan-review/06-api.md#upgrade-guidance). Save pending work on each device. Stop the service, use its original tools for the draft export below and back up its full home and checkout. Run the new `audit-0011` against that stopped backup with the original checkout. Resolve all blocked submissions using the original installation before proceeding. Preserve observed PRs, clearance evidence and private code work separately. Start a fresh protected home, register the intended sources and pair each device. Never copy credentials or change a stamp by hand. The [0011 procedure](Upgrade0011.md) documents the previous switch only.

Private state lives under Application Support in `Mr Review`, keyed by the canonical checkout path. Set `MR_REVIEW_HOME` to a separate trusted directory for disposable tests. Use the same value for every command. Keep it outside the checkout. A single process lock protects each registration. When the lock is held, local commands must reach that owner. A failed connection can mean startup or shutdown. Retry `status` without opening the database independently.

For a registration created before the switch to volume UUIDs, follow [volume recovery](MacUpdates/Release.md#recover-a-numeric-disk-registration) once. Use `./mr-review installed` for commands on the served checkout, including batch replies and clearance. This keeps the same volume mapping even when the service is stopped. Retain that setting when regenerating the login job.

The service binds review IDs to the installation, checkout, branch and series identity. Replacing a series retires its previous ID and every paired device can see the replacement. After changing the checkout or branch restore the original or deliberately establish a fresh registration. Select and pair again when continuity is lost.

### Choose the smallest recovery step

- **App update or connection failure.** Check the API in `status`. Different download numbers can speak the same API. Retry with the saved pairing after checking connectivity, the selected checkout, the original home and Keychain access. An unknown credential alone cannot confirm revocation.
- **API change after 0013.** For a signed Server app, use the [coordinated release](MacUpdates/Release.md#upgrade-the-signed-server-api). Leave the old service running until the release tool takes its backup. For a standalone CLI installation, stop the service and back up its home. With the new trusted tools run `./mr-review upgrade-api --from OLD_API --confirm`, substituting the exact installed API. The command checks exclusive ownership, stamp, identity, checkout and readability before advancing the stamp. It refuses legacy or unknown stamps and downgrades. If only disposable review storage is incompatible, use the original tools for a confirmed review reset first. Restart with compatible apps and verify a paired read.
- **Incompatible review data.** Follow the reset procedure below. A review reset keeps trust and GitHub delivery evidence. It cannot repair damaged registration data.
- **Trust has ended.** Revoke a device with `./mr-review revoke ID`. Forgetting a connection on a device cannot revoke its grant on the mini. To replace the whole identity, close the route and establish a separate private home. Pair again only after preserving work and checking outstanding deliveries and review obligations.
- **Rollback.** Keep the current registration, revocations and delivery records. Never put an earlier copy of the home back online. If recovering older data is necessary, keep access closed, reconcile outstanding effects and replace the review generation before admitting writes. If trust continuity is uncertain, use fresh trust.

### Reset review data from API 0013

Stop the [service](Supervision.md) and back up its private home. Save any unsynced device text and destinations. Export plan drafts privately if needed.

```sh
private_dir=$(mktemp -d)
./mr-review export-drafts > "$private_dir/drafts.json"
./mr-review reset --preview
```

The export includes active versions by review ID, even for retired registrations. The base64 payload is private composer data. The full home also holds code drafts, private conversations and receipts. Verify the backup before accepting loss.

Run `./mr-review reset --confirm` only when ready to lose review marks, reminders, inventory cursors and temporary rules. The service retains its certificate, grants, revocations, registration IDs, plan drafts, GitHub journals, observed PRs and publication evidence. Pending agent questions need fresh permission. The checkout, repository history cache and submitted GitHub feedback stay in place. Restart the service and reconnect each app. Compare any uncertain send with the recovered destination. [GitHub delivery holds](CodeDelivery.md#recovery) still apply.

The owner lock and API checks guard commands that open the registration. Local agent bindings and clearance watches use their own files and work on additional checkouts without opening that database. Back up those files too.

The file `identity.pin` beside the owner lock identifies the expected registration. A missing or mismatched registration in an established home stops startup. Preserve the full home and verify the original identity, revocations and outstanding deliveries before reopening access. Never delete or rewrite the pin to silence this check. A wholly absent home looks like a first installation. Verify the configured path before starting, especially after restoring a disk.

The protected SwiftData registration in `registration/trust.store` references one disposable snapshot. A reset atomically commits a fresh service generation and retires that pointer. An interruption before the commit leaves the previous state active. After the commit startup ignores and removes retired snapshots. If the protected registration itself cannot be read, preserve it and use compatible tools. Never delete individual records to bypass a hold.

## Service internals

Hummingbird checks the exact API version in the existing `X-Mr-Review-Build` header before reading review data. An incompatible request receives HTTP 426. Authenticated requests carry a bearer credential. Except for generation negotiation, they also send `X-Mr-Review-Service` and `X-Mr-Review-Device` UUIDs, including on socket upgrades. A stale pair returns HTTP 409 with `X-Mr-Review-Reset: 1`. Reconnect and refresh before deciding what still needs sending. Never stamp an old send with a replacement generation. Swift Service Lifecycle owns signal handling, the listener, control socket and checkout observation. A serial executor owns the SwiftData checkpoint and synchronous source operations. API reads recheck devices and physical source binding. A rendered response rechecks the selection and digest after conversion. The application inspects only an isolated synthetic service fixture in DEBUG using the same schema and factory.

| Endpoint | Behavior |
| --- | --- |
| `POST /api/pair` | Send the API header, code and device name over the verified connection. A successful exchange returns both generation IDs and the bearer token once. All other routes require that token. |
| `POST /api/generation` | Supply the current device ID to discover the service generation. To replace device storage, include its persisted replacement UUID. The exact last replacement is safe to retry after a lost acknowledgement. A busy grant can return 503 until its admitted requests finish. A successful replacement closes its old streams and rejects delayed uploads. |
| `GET /api/changes` | Opaque resource versions. Compare for equality after a wakeup or reconnect. |
| `GET /api/inbox`, `/api/repositories`, `/api/pulls` | Home pages, enabled sources and listings. Append owner, repository and PR number to open a PR. Append another `/current` to require a GitHub observation begun after this request, as when matching a chat link to a window. An older mini rejects this path. |
| `GET /api/comparisons` | Read the pinned target. Child paths select files, patch, image, rules, threads or a protocol visualization. `viewers` lists the file and folder views for the pinned comparison. `viewer` accepts one ID from that list. Both use base settings by default and accept an explicit preview of head settings. The shared ReadResource codec also handles progress and rule versions. Commands and oversized selectors stay in POST bodies. |
| `GET /api/comparisons/document` | Return a complete Markdown or SVG file on the selected side of a pinned comparison. A standalone SVG has one figure block for the file itself. The source, block ranges, local links and figure IDs refer to that version. For an archived `.md.source` or `.svg.source`, resolve paths through the named inventory. A missing figure or sibling never redirects to a live checkout. |
| `GET /api/comparisons/document-asset` | Use the same target and side with an asset ID from that page. Serve only a local figure referenced by the page. Check raster files and render SVG or Mermaid as PNG using the plan preview pipeline. |
| `GET /api/sync?since=cursor` | The first manual request reconciles disk. Use `refresh=0` for the prepared index on ordinary reads and continuation pages. A changed checkout identity still forces reconciliation. Omit the cursor for an authorized snapshot. Follow `more` pages of at most 64 updates or removals. A reset replaces the inventory. The service retains recent inventories for incremental reads. |
| `GET /api/reviews/id?digest=value` | Return the exact draft map or a conflict when the draft changed. |
| `GET /api/reviews/id/assets/assetID?digest=value` | Serve an included image at the same digest. Convert SVG and Mermaid to PNG offline. Unsupported or failed previews leave the source available. |
| `GET /api/reviews/id/discussion` | Return current conversations, guidance and damage reports. Optional `revision` places them on that version and supplies any captured guidance. |
| `POST /api/reviews/id/discussion` | Apply one owner action and return the verified receipt. Refresh after a conflict. Keep pending text. |
| `GET /api/reviews/id/discussion/evidence/digest` | Preview the original figure from a verified event using the same image checks and renderer as live assets. |
| `GET` or `POST /api/reviews/id/drafts` | Read the remaining private versions or apply a save or removal and return those versions. |
| `GET` or `POST /api/reviews/id/answers` | Owner only. Read availability and assignment status, or explicitly authorize a retry of one inspected question. |
| `POST /api/reviews/id/batch` | Owner only. Save a preview for the supplied array of request IDs and return the private request reference. This does not deliver it. |
| `GET /api/reviews/id/clearance` | Owner only. Read a dated local result. Configure GitHub checks through the trusted checkout command. |
| `WSS /api/events` | Send only a coalesced refresh signal, including one after registration. Pull over HTTPS after subscribing and reconnecting. Rejected upgrades return a transport error. Use HTTPS to diagnose authentication or API mismatch. |

After pairing, writes require a current device credential and `application/json` bodies of at most 2 MiB. A private payload can use up to 1 MiB, with at most 16 MiB of encoded active drafts per review. A save replaces only its parent. Sending or discarding retires just that version. Compact version receipts prevent delayed retries from restoring removed drafts. Concurrent siblings survive.

Private GET responses support conditional reads. The service checks the API, grant, generations and target before comparing validators. A matching page includes the same continuation. Clients can request gzip for large JSON and must bound decoded bytes. Never log complete selectors or credentials. Home includes the time of its check, so skip an unchanged Home using the version endpoint. A new check can legitimately return a new body even when the rows look identical.

FSEvents, periodic reconciliation and explicit pulls revisit disk. Notifications carry no authority. A scan commits registrations and cursors before notifying authorized subscribers. Missed notifications are harmless. If a source changes mid-read refresh and retry. File observation failure falls back to polling.

The service disables framework request logging and records only fixed operation names and timings via OSLog. A native PeriscopeCore build works on its own. Adding the root package to this standalone consumer fails SwiftPM graph validation because both the root and portable packages declare `MrReviewAPI`. Keep the small diagnostics boundary until the package graph has one owner for that module.

## Verification

The [protocol checks](Specifications/README.md) cover discussion access, delivery and recovery, overlapping reads, unsaved editors, inbox publication and store replacement. The mini advances its discussion launch counter in the existing startup checkpoint and numbers snapshots in memory. Ordinary reads require no extra checkpoint.

The [Home publication model](Specifications/InboxPublication/README.md) checks whether a late refresh can show retired content on a paired device.

For a local check of the standing demo PR, set `MR_REVIEW_DEMO_OBJECTS` to a private bare Git fixture containing the demo commits. `PullDocumentTests` checks the original chat link, the three named revisions, the archived figure, its standalone SVG preview and both clipped tables in the protocol README.

After renderer setup, run `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` from the trusted repository root. It includes all three standalone Swift packages. To isolate a failing service check, use the corresponding command below.

```sh
swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution
mise exec -- ruby Apple/Apps/MrReview/Tools/Tests/command_test.rb
mise exec -- node --test Apple/Apps/MrReview/Tools/Render/render.test.mjs
```

The process test uses a disposable Git checkout, ephemeral port, real TLS and WebSocket clients, restart and pairing-preserving reset of only its temporary installation. It also builds a disposable native client from the app’s actual pairing and transport sources. This checks URLSession certificate pinning, HTTPS content and image reads, live WebSocket refresh, private writes and stale digest rejection without an app signing dependency.

The service tests use a disposable ACP peer for protocol failures and a suspended worker for assignment races. See the [agent guide](Codex.md) for real setup.

### Run a review on two devices

[ReviewTestWorldTests](Tests/MrReviewServiceCoreTests/ReviewTestWorldTests.swift) runs a phone, a Mac and the mini on a single Mac. Each example gets two paired client sessions, a temporary Git checkout, SwiftData stores and a scripted upstream. A request reaches the real Hummingbird router in memory. For example, cutting a successful response in half exercises the reader’s JSON decoder after the mini has saved the post. Use the process test above for sockets, TLS, compression and WebSocket frames.

Run the examples and controls from the repository root. The second command also measures disk use across 200 sequential runs and eight overlapping runs.

```sh
mise exec -- swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution --filter ReviewTestWorldTests
MR_REVIEW_WORLD_STRESS=1 mise exec -- swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution --filter ReviewTestWorldTestsStress
```

Start a new scenario with [ReviewTestWorld.run](Tests/MrReviewServiceCoreTests/ReviewTestWorld.swift). Await the action and then call `settle()` to drain existing work. Only advance the clock of the device you expect to wake. A read inside an assertion could hide a missed notification, so inspect the device’s saved state. Set a [recording](Tests/MrReviewServiceCoreTests/WorldRecording.swift) mark after setup to measure requests, body bytes, provider calls, committed checkpoints and catalog publications from that point. To make a scenario replayable, register its fixed test name in both the recorder and the [replay command](Tests/world_recording.rb).

Each run owns a locked directory under `MrReviewTests` in the system temporary directory. The next run reclaims abandoned directories after checking their owner and lock. Unexpected entries stop the check. Inspect them before removing anything. An active helper may still be writing there.

The [coverage guide](Tests/WorldCoverage.md) maps the shared operations and the protocol models to the suites that check them. The [host runner](host_tests.rb) checks the actual Swift Testing results in temporary XML files. A disabled inventory or missing required recovery check fails the job. The large example stays in the opt-in stress suite.

### Replay a failed example

The test prints the first failing step and attaches a small JSON file. In CI look under `host-tests/mr-review` in the `test-diagnostics-macos` artifact, retained for seven days. To keep a passing example locally, choose a fresh output directory and opt in for that invocation.

```sh
out=$(mktemp -d)
MR_REVIEW_RECORDINGS="$out" MR_REVIEW_WORLD_CAPTURE=1 mise exec -- swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution --filter ReviewTestWorldTests/offlineCommentSyncsExactlyOnce
mise exec -- ruby Apple/Apps/MrReview/Tools/Tests/world_recording.rb replay "$out/lostReply.json"
```

Replay builds a fresh fixture. It checks controlled decisions and observations in order and reports the first difference. An expected failure must fail again at the recorded check to count as a match. The seven named examples cover a lost receipt, a lost request, a truncated receipt, a missed update, a conditional read, overlapping sends and a transient duplicate. Other controls are for inspection only. A report can contain up to 1,024 steps and 256 KiB. Incomplete or incompatible reports cannot drive a rerun. Keep the original source revision for a reliable match. Interleaving between unrelated callbacks can vary.

To inspect the file offline, open [Settings → Test recordings](../MrReviewUI/README.md#inspect-a-failed-test-offline) in a Debug build. The same local operation number follows a retry. Draft and version numbers identify a shared post across devices. Text and credentials stay out of the report. Format 2 preserves a summary of the first failure even if it occurred beyond the retained events.

The host runner checks deliberate failures in a child process and replays the exported files after that process exits. To exercise the same collection step locally on a passing run, build the tests above and use a fresh directory.

```sh
out=$(mktemp -d)
MR_REVIEW_CAPTURE_CONTROL=true MR_REVIEW_RECORDINGS="$out" mise exec -- ruby Apple/Apps/MrReview/Tools/Tests/world_recording.rb verify
mise exec -- ruby Apple/Apps/MrReview/Tools/Tests/world_recording.rb replay "$out/control/lostReply.json"
```

This keeps just the synthetic lost-reply failure. A successful check prints `Matched Mr Review recording: lostReply` even though the child deliberately fails. The regular Mac job uploads diagnostics only on failure.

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

## Code conversations

[Delivery and recovery](CodeDelivery.md) explains private drafts, selected GitHub submission and the journal on the mini. Opening a PR or syncing drafts never sends feedback. After an uncertain write, inspect the recorded review before continuing. A pending review created elsewhere must be finished on GitHub.

For private questions start the service with its trusted ACP adapter as described in [Codex setup](Codex.md). Use **code-origin OWNER/REPO NUMBER THREAD_UUID** on the mini to link a conversation, or replace the final argument with **remove**. A registered plan can also supply its own labeled conversation. The provider receives the selected excerpt and question in a read-only fork. The code worker has no checkout reader. Answers remain private until the owner deliberately copies text into a draft and submits it.
