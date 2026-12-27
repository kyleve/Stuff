# MrReviewDocuments

This Swift package builds independently of the app and its Apple frameworks. It uses Swift Markdown for source locations and parsed links, with CryptoKit on macOS and system OpenSSL on Linux. Use Swift 6.2 or later. Install Git and, on Ubuntu, `libssl-dev`. Run `swift test --package-path Apple/Apps/MrReview/Portable` from the checkout root.

## Reading

Create a `PlanLibrary(root:)` for a Git checkout or linked worktree. `discover()` returns series directory names. `scan()` returns their local identities, parsed content or explicit failures. `read(series:)` provides the same content with source bytes and assets for that series. All three perform synchronous filesystem work. Run them away from the UI and request loops. The caller owns grants, pairing and service-bound public IDs.

On macOS the reader identifies each open directory by its volume UUID and inode. This keeps the checkout and plan identities stable when a restart changes the disk’s device number. A legacy installation can pin the original numeric prefix to one verified volume through [service recovery](../Tools/MacUpdates/Release.md). Use the same mapping for offline commands. Linux continues to use the device and inode.

Use `scan(inbox:)` to collect discussion and Git comparison inputs while building the inventory. The callback receives each readable discussion with the plan bytes from the same series lock. An unreadable discussion can leave a readable inventory entry without a callback. Check for that case before claiming the discussion is empty. `verifyCheckout()` checks the pinned checkout and branch before a cached read. Check the individual series identity and maintenance pause as well.

Start with each dated plan’s overview and numbered pages. Follow in-series Markdown links, embedded images and explicit [review inputs](../../../../Plans/README.md). Preserve the overview’s linked numbered page order, then append remaining numbered pages and linked supplements. Focus questions use parsed headings, optional quoted paragraph text or unique embedded figures. Ambiguous placements retain their original question and source line. A figure embedded in prose has its own block following that prose. Code, diagrams and raw HTML retain their source. Consumers must treat it as untrusted.

A digest covers sorted logical paths, media kinds and exact input bytes. Missing inputs appear as issues. A changed checkout registration requires a new selection. A scan can reuse parsing only after checking membership and actual bytes. A read rechecks its inputs, so edits racing a read can require a refresh. Editors outside the service can make later changes at any time.

For a PR, `PullPage` parses only the supplied Git blob. Its caller resolves links and figures against the selected comparison side. `PullRevision` checks the identity, recorded input map and change log of a named revision so the service can group its newly added files. Existing revisions may live outside the diff. Only the full history checks below establish publication readiness.

## Boundaries

Run tools from a trusted installation. The package invokes system Git only for `ls-files` with a fixed environment, explicit checkout, disabled monitor and hooks, and no external diff or filter operations. It uses repository ignore rules with global and system Git configuration disabled. Include unpublished working files that match the input rules. Keep private files outside the series or ignore them in the repository. Do not rely on a personal global excludes file. Supply local Git metadata from a checkout you control.

Open path components relative to directory descriptors. Refuse symlinks, multiply linked or special files. Never fetch remote content. Current bounds are 512 inputs, 32 path components, 2 MiB per page, 16 MiB per asset and 64 MiB per series. Limit review focus to 512 entries and 65,536 marked blocks across the series, counting overlapping placements separately. Optional inline asset source shares a 4 MiB JSON budget per map. A source omitted for size still contributes its original bytes and digest. An unavailable page or asset has no silent replacement. Inspect issues before sharing.

## Named history

Use the [Mac command](../Tools/README.md) to prepare and record. Keep the serialized `PreparedRevision` and exact explanation outside the checkout. Review the paths and content against every parent. Mention each changed logical path in the explanation, including removed files and the initial scope. The validator checks coverage. The author is responsible for explaining the reasons.

Each dated series owns its `review/versions/` tree. The immutable directory name starts with the full revision UUID. Its Markdown log links parents, changed files and the complete `inventory.json`. Each inventory input gives its logical path, owning revision ID and SHA-256 digest. To recover it, find that owner's directory and read `files/<logical path>.source`. Reused bytes can belong to an earlier ancestor. Resolve links against the logical paths. `archivedPath` returns the exact series-relative path after validation.

`history(series:)` verifies entries, including the original map and explanations. Derive additions, removals and changed byte digests against each parent from the verified inventories. Each log, inventory or expanded parent comparison list can occupy up to 2 MiB. Together they can occupy up to 64 MiB per validation. A single tip owns reading order. Multiple tips remain inspectable in deterministic branch-list order. Use explicit IDs for comparisons until reconciliation. `check(series:)` rejects divergent tips. A pinned `read(series:revision:)` validates its ancestors independently of later or unrelated damage. `historyDigest` returns nil before adoption and checks all archived bytes on each poll. A matching previous verification saves parsing. The reader can call `reviewHistory(series:)` for surviving entries plus an issue when damage prevents full validation. Its digest distinguishes an incomplete view even when the same entries previously formed a complete timeline. Use explicit IDs until repaired. Strict publication checks still fail.

A background refresh can briefly hold the series lock. Operations wait about half a second for a busy lock before asking you to retry the same request. This wait happens before any transaction writes.

A recorder locks the series directory, checks the original registration and request, writes into a fresh `mr-review-stage-*` directory in that worktree's Git administration directory, verifies the result, rechecks the live inputs and history, then installs by exclusive rename. The two directories must share a filesystem. Other editors and Git can still change the draft. After interruption inspect history and retry the same request. A matching installed ID returns the prior result. Never promote a leftover stage manually. Remove abandoned stages only after ensuring no recorder is using them.

## Discussion and guidance

Use the [checkout command or paired service](../Tools/README.md) to write. Both use `PlanLibrary.apply` with a caller-verified actor. The service must recheck revocable access in the authorization callback. A saved owner or agent label records local attribution. Anyone who can edit the checkout can fabricate a history. Treat imported content as untrusted and keep dispatch permission outside Git.

Each thread or note has one lowercase UUID file in `review/threads/` or `review/guidance/`. Every append contains readable quoted Markdown, the complete versioned JSON event and a checksum. JSON preserves original line endings, byte counts, the exact operation, earlier checksum and actor. The reader regenerates every byte and replays the same transitions as the writer. Keep events in order and publish related files together. A promotion refers to its source message ID in the original thread. The note keeps its own author and scope. A cited rule still needs independent verification. An agent's proposed requirement never becomes an owner decision just because it includes a citation.

`discussion(series:revision:)` reads all threads and notes, including detached targets. Show any issues and withhold clearance until repaired. `discussionSummary` skips remapping and returns the two digests, issues and unreferenced evidence. An existing-thread post or answer must identify the revision or live draft digest the author read in `viewed`. This can differ from the thread target. Earlier records without this field have no independent evidence of the version read. A source selection uses half-open UTF-8 byte spans in the returned block. An empty span list means the whole block, even with a quote. Ambiguity can leave a placement empty. Reattachment appends an event and retains the original. The first event ID names its record. Opening, request and assignment IDs refer to the events that created them. In particular, moving a request back to its previous handler creates a new assignment.

Use the same operation UUID after interruption. A shared draft also needs a stable draft UUID and a fresh version UUID for each edit. A second operation for exactly the same sent version recovers the first receipt. Its alias in the worktree's Git administration directory cannot prove success without the original event. A deliberately sent new version follows the earlier message in that thread. A transfer, resolution or changed destination can invalidate outstanding work. Reload and inspect the retained input on conflict.

Bound individual messages to 64 KiB. The reader accepts up to 4,096 discussion and guidance files totaling 64 MiB, each at most 16 MiB. The writer can stop sooner. It reserves room under the 24 MiB response limit for escaped JSON, placements, pending requests and both current and earlier guidance before acknowledging a new event. Original figure bytes live once per digest in `review/evidence/<sha256>.source`, including for named targets. Render them with the same isolation as other untrusted assets. An interrupted save can leave an intact but unreferenced copy. Inspect these separately before publication.

New revision inventories use format 2. They capture the exact length, digest and last event of each guidance file. The recorder rechecks them before installing. A later append leaves that prefix intact. An exact retry can recover the installed revision even after advice changes. The reader revalidates those prefixes and their figures on every history check. When opening an older entry, distinguish an empty captured list from format 1's missing record.

## Pause a multi-file repair

The [local maintenance commands](../Tools/README.md#pause-a-registered-plan-for-repair) share the series lock with discussion, history and decision writes. A durable pause in the worktree’s Git administration directory protects the checked record set even if the service restarts. Only an explicit resume for that pause and registration can clear it. Repair the draft and preserve existing records before resuming. Pausing never takes a Git action or grants permission to publish.

## Recover an interrupted discussion write

The checkout command and service lock the series directory. They stage and sync validated bytes under the worktree's Git administration directory. An exclusive rename installs a new file. An exchange keeps the previous file available until both sides are verified. A durable `mr-review-intent-*` records the expected digests, directory identity, registration and staging ID before either operation. Normal reads and writes reconcile an intact pair under the same lock. Keep Git administration storage across private resets.

If recovery reports uncertainty, stop writers. Back up the checkout file, the intent and its `mr-review-write-<stageID>` sibling if present. Verify the original checkout, branch and directory. Compare both files and the expected previous and replacement digests against Git and unsent inputs. Restore the verified pair in the original directory when possible and retry the original operation. If a direct edit conflicts, retain both histories separately and reconcile with the owner before moving the intent aside and validating the repaired tree. Never assume an abandoned stage was acknowledged. A text editor or Git can ignore the lock, change files after verification or continue writing an older open descriptor. Pause direct edits during review writes and compare against published history.

## Request and verify a batch

A preview saves a private request in this checkout's Git administration directory. Keep its opaque ID. Copying the request gives the planning agent a way to find the exact work after the listener stops. Send it only when you want a pass. Nothing polls for work or publishes automatically.

```sh
./mr-review batch preview Plans/SERIES
./mr-review batch preview Plans/SERIES --items REQUEST_UUID,REQUEST_UUID
./mr-review batch preview Plans/SERIES --publication-only
./mr-review batch show Plans/SERIES --request BATCH_UUID
./mr-review batch start-edit Plans/SERIES --request BATCH_UUID --agent NAME < start.json
./mr-review batch reply Plans/SERIES --request BATCH_UUID --agent NAME < reply.json
./mr-review batch publish-check Plans/SERIES --request BATCH_UUID
```

Use a trusted installation. Keep request bodies outside the checkout. The first preview form selects every pending batch item, including explicitly queued guidance edits. Publication alone selects none. Inspect `batch.issues`, the selected assignments, the versions in the preview and the live discussion in `current`. A preview can cover multiple replies in one thread. The series registration prevents a copied request from silently switching branches or checkouts.

Before editing, send a fresh lowercase operation UUID and the exact assignment from the preview. Keep a copy for retries. For example, a start and an answer can look like these two separate files.

```json
{"id":"OPERATION_UUID","action":{"startEdit":{"recordID":"THREAD_UUID","requestID":"MESSAGE_UUID","assignmentID":"ASSIGNMENT_UUID"}}}
```

```json
{"id":"ANOTHER_OPERATION_UUID","viewed":{"digest":"DRAFT_SHA256"},"action":{"reply":{"threadID":"THREAD_UUID","requestID":"MESSAGE_UUID","assignmentID":"ASSIGNMENT_UUID","openingID":"OPENING_UUID","body":"I checked the retry path. The saved message survives restart."}}}
```

For a named version include its `revision` UUID in `viewed`. A reply leaves resolution with the owner.

For a queued guidance edit, run `batch show` again after `start-edit`. Inspect the latest note and use `current.latestEvents[NOTE_UUID]` for `expected`. Send the following shape through `batch reply`. Omit `viewed` because only messages carry a viewed version.

```json
{"id":"NEW_OPERATION_UUID","action":{"evidence":{"noteID":"NOTE_UUID","expected":"LATEST_EVENT_UUID","body":"The restart test covers the adopted requirement.","requestID":"REQUEST_UUID"}}}
```

The private request keeps exact file prefixes. Only this pass's own authenticated appends can extend them without another preview. After editing the draft, recording a revision or receiving an unrelated event, inspect the new state and reconfirm a fresh request before continuing. Include only still-authorized pending work. Keep unrelated arrivals local. Pause if that requires splitting a file or staging around a message. An interrupted edit needs an owner decision before publication.

A preview also identifies previously mapped pages and figures now missing from the working copy. Inspect each removal. Unlinking a figure while keeping the file does not authorize deleting it. A changed or newly removed input needs another preview.

Stage only the reviewed series. Run `publish-check` before committing. Batch publication and clearance both rebuild the staged plan using the reader’s page and figure discovery rules. Both reject extra or missing inputs and verify that published events remain an exact prefix. The batch check also rejects unrelated staged changes and compares removals with the preview. Verify the commit has the returned parent and tree. Inspect the entire outgoing range before pushing. Refresh after publication. The command itself never commits, pushes or proves remote delivery.

## Check a decision

`withReviewScope` supplies the live draft, validated records, named history and source hashes under the series lock. Do remote work outside this callback and compare the fingerprint again when returning. Use `PlanLibrary.reviewSource(path:)` for descriptor-relative reads of governing sources up to 16 MiB. Visit validated historical claims one at a time with `inspectClaims(series:visit:)`.

A clear local result requires closed discussions, reconciled interruptions, mapped requirements and complete source and GitHub checks. Reviewers must independently establish attribution, scope, actual wording, applicability and evidence. A hint or proposal needs no approval. Each criterion can identify a numbered page in `scope`. Without a scope, it applies across the series. Completion additionally needs evidence for applicable delivery criteria.

`installClaim` verifies the exact inputs and invokes the caller's staged-tree check under that lock. It writes a proposed decision to `review/checks/<uuid>.json`. Claims are outside their own fingerprint. They describe one check at one time. A subsequent reopening can block live clearance while leaving historical evidence intact. Use the service's clearance and publication checks before relying on a claim.

## Independent publication check

Build `swift build --package-path Apple/Apps/MrReview/Portable --product mr-review-check` from the trusted installation. Run `mr-review-check check-all CHECKOUT` on an export of the exact Git tree to publish. Include every series overview and everything under `review/versions/`, `review/threads/`, `review/guidance/`, `review/evidence/` and `review/checks/`, including series without a named revision. No Git metadata, private store, live assets or running service is needed. The validator allows an unadopted repository. For each newly introduced claim, also export the live series pages, figures and supplemental inputs and run `mr-review-check check-claim CHECKOUT SERIES ID`. This checks the claim against that tree. Current GitHub feedback, human evidence review and confirmation of publication remain live checks. Separately compare immutable entries with prior published trees to detect whole-entry deletion or a coordinated rewrite.

## Pull request descriptions

`PullDescription` reads top-level Plan and Review focus sections. Phase IDs follow numbered filenames, with two digits and any lowercase letter suffix, such as `04aa`. The service supplies a pinned comparison and bounded source reads. Exact Git paths retain their byte spelling. A GitHub file permalink at the merge base or head can select the whole file, a line range or a Markdown heading on that side. An invalid fragment stays unresolved. At most 64 targets are inspected and long reasons are abbreviated. The reader keeps the full description. `PlanLibrary.proposal` verifies local named content and returns the inventory digest for separate publication verification.

A PR listing can preview up to eight distinct review reasons, each at most 160 UTF-8 bytes. The count covers all distinct reasons. The preview takes plain text from paragraphs and the first paragraph of each list item, independently of how many file targets resolve. For category totals the reader accepts a single top-level Change counts section with exactly one table from [the repository command](../../../../pr-change-counts). The section can also include explanatory prose. It accepts earlier tables without net lines and checks each supplied net value against additions minus deletions. Indented module and tool rows must add up to their parent. Only top-level categories count toward the total. The reader checks for duplicate categories and invalid binary file counts, with a limit of 24 categories. A missing or inconsistent table leaves the service free to use GitHub totals.

See [Review rules](ReviewRules.md) for the supported settings, limits and examples.

## Built-in file and folder viewers

`ProtocolViewers.discover` evaluates the pinned base settings on both sides of every changed path. Folders include their own settings. A closer declaration replaces an inherited visualization by name, and `enabled = false` disables it. Repeated matches for one target and viewer produce one entry. Temporary protocol mappings allow an explicit preview of older PRs. The [repository settings](../../../../.mrreview/review.toml) show both supported target kinds.

The host passes an installed registry and a bounded reader for regular Git blobs. The TLA+ reader follows a model manifest’s module and configurations, reads its explanation, and recognizes local EXTENDS dependencies. Its outline links declarations, PlusCal labels and actions to the original lines. Parameterized imports and unsupported syntax remain available in source. A similarly named raw action and PlusCal step are a candidate correspondence marked uncertain. The case settings describe what to check. Only a separately recorded run supplies an execution.

The outline follows comma-separated PlusCal variables across multiline initializers. It ignores commas inside calls, tuples, records and sets. Unfinished declarations or mismatched delimiters mark the outline as partial.

A target may inspect up to 128 input paths per side, with a 256 KiB per-file limit and 2 MiB of text per side. Excerpts retain their actual line range. The host must bound reads before returning bytes and distinguish an absent path from a prohibited or failed read.
