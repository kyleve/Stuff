# MrReviewAPI

The app, command and Mac service compile the same value types. The root package includes the sources for Apple clients. The standalone package also builds on Linux so document validation stays independent of the app.

`ReviewBuild.id` identifies the API contract. Require exact equality on every connection, including reconnects. Advance it when either peer would misinterpret an operation. Independent app releases can share it. Read it from the trusted installation. Each store checks its own format separately.

[TestRecording](Sources/MrReviewAPI/TestRecording.swift) describes an offline test file. Format 2 contains a sequence of typed events, local numbers for related operations and an optional first failure. Use its bounded reader to validate a file before display. The host tests own recording, scripted failures and reruns. No endpoint accepts these files. A recording format change does not alter the pairing or service contract.

The mini stamps `ReviewDiscussion` and `CodeWorkspace` with an optional `captureOrder`. For plan reads, `X-Mr-Review-Discussion-Order` carries it on both 200 and 304 responses so unchanged content can reuse its ETag. Code responses include the order in the workspace. Compare launch and sequence only for overlapping responses to the same discussion on one installation. `originComparison` identifies the PR description whose linked conversations are available. Peers without the fields can still read and save the same drafts. This adds no operation and keeps API 0013.

`PullListing.details` carries optional display information by PR number within one repository. A missing entry or an older service leaves the ordinary summary available. Show stack members in the supplied order. The focus count includes reasons beyond the preview, and a missing binary count means the source did not report one. Keep these hints separate from `PullSummary` so they cannot affect a pinned comparison or its identity.

`ReviewSummary.details` describes the current plan. The service can omit the revision or open-thread count when it cannot verify that part of the plan. A missing count is unknown. The focus count covers authored areas, including those beyond the preview.

`PullReview.archives` is absent on older services. An empty list means the service supports reading complete Markdown files but found no groups to show. The first inventory page carries the groups. Keep all file IDs in the comparison, including those grouped under a named revision, so existing links and review marks keep their meaning. Use `PullQuery.document` and `PullQuery.documentAsset` with the same pinned file and side. A client can always fall back to its patch.

Pairing returns the service and device store identifiers. Preserve both with the credential. Send them in `X-Mr-Review-Service` and `X-Mr-Review-Device` on ordinary authenticated requests and socket upgrades. After a reset use authenticated `POST /api/generation` to check the service identifier or acknowledge a device replacement. An unanswered replacement must retry with the original two device identifiers. Hold work from a retired store for reconciliation. A fresh authorized read is required before writing again.

`ReviewDestination` parses navigation only. Check the paired service, current device, exact review and page before opening content. Report drift for a live digest. Reject unsupported options until their feature exists. `ReviewPairing` contains a secret and belongs in protected local storage.

`ReviewSummary.historyDigest` identifies the verified timeline available to that device. Keep `historyIssue` visible alongside any intact entries. A revision’s `changes` names the changed logical inputs and hashes against each parent. Use them to identify affected comparisons without downloading every figure.

An inbox page from a mini that accepts first-open receipts advertises `supportsOpenReceipts`. An unopened PR carries its GitHub creation time in `newReviewCreatedAt`. Send `InboxRequest.opened` as a private command once the foreground reader has displayed the PR. The receipt belongs to the repository registration and PR number across changes to its head. Fetching a listing, preview or comparison is a read and preserves that state.

Exchange a short-lived code with `POST /api/pair` on the verified `ReviewServer`. Every paired installation has owner access. The server rechecks the device and selected source on each operation. Discussion and guidance digests change independently of plan content. Request the current conversation against either comparison side for placement. Private draft tips have their own digest and stay outside Git.

Keep a mutation ID through retries. A comment also names its draft and exact edited version so the checkout can recognize the same send from another device. The receipt names the durable record and event. A refusal needs inspection. A transport interruption may mean the event already exists.

For Ask now, require an available `ImmediateAnswers.agent`. Show whether Codex will fork the linked conversation or start fresh. Pin its opaque ID in posts, transfers and retries alongside the reviewed discussion digest. A changed binding needs a new confirmation, even if the replacement uses the same mode. Keep the binding out of Git events. The Mac chooses the actual agent and session.

Owner requests pin the assignment and conversation the reviewer saw. A batch reference identifies an exact private preview. Clearance is a dated report that can expire while the app is open. Only the trusted command configures GitHub reads. See the [service routes](../Tools/README.md).

A pull request opens with `PullReviewStart`. Its first page pins the repository registration, PR and comparison. Follow `PullInventory.next` with the files query until it returns nil. A changed comparison, repeated file, missing page or lost authorization leaves the review incomplete. Only expose the assembled inventory after the final page. Request text and images separately by file handle. Git paths can contain arbitrary bytes or differ only in Unicode normalization.

`PullQuery.syntax` is an optional authenticated POST. Request the pinned patch with the displayed context size, a specific part of a retained comparison, or a language and code snippet. For each side the response identifies one-based original lines and zero-based UTF-8 byte ranges within a line. Apply only valid ranges to the exact source. Older peers can continue using plain patches. Optional per-side code line sets on `PullPatch` identify Markdown code even when the hunk starts after the opening fence.

Run `swift test --package-path Apple/Apps/MrReview/API` for route checks.

## Review rules

Paired devices read a versioned classification for one pinned file and can set or clear a temporary override with its expected version. An independent head preview ignores overrides. The mini reads only bounded Git blobs. See [the supported settings and matcher](../Portable/ReviewRules.md). The service broadcasts changes and the app compares the aggregate rule version on refresh.

Code review uses the same paired endpoint. A private save, a preview and a submission are separate requests. Keep the exact preview for confirmation, including the target comparison, selected versions and published wording. An interrupted submission needs [reconciliation](../Tools/CodeDelivery.md) before any further write.

A progress write binds a whole file or plan page to its observed contents and decision generation. Preserve its operation ID on retry. An unchanged visit or a superseded device bookmark can return `applied == false` without needing the owner's attention. A review decision needs a confirmed receipt.

A built-in file or folder viewer opens from the comparison’s target index. Format 1 of `PullViewerManifest` identifies the comparison, both revisions, the selected renderer, input digests and source excerpts. Use source IDs from that response for navigation. A source without a changed file handle can still be read at its pinned revision. The TLA+ payload includes structural differences, configured cases and any separately imported `ProtocolEvidence` for those inputs.

## Device storage diagnostics

A paired reader can send one explicit `POST /api/storage-report` with a `ClientStorageReport` and its usual generation. The response is JSON `true` after the registration saves the report. An older server can refuse the optional route without affecting sync. The report contains counts, byte totals and the numeric build. An omitted disk allocation means the reader could not measure it. The mini associates the receipt with the authenticated grant and keeps only the latest one. Only the local admin socket can read reports.
