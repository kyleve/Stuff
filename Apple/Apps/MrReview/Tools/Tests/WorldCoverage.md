# Shared review exchange checks

Run `mise exec -- ruby Apple/Apps/MrReview/Tools/host_tests.rb` for the host suite. For the HTTP matrix alone use
`mise exec -- swift test --package-path Apple/Apps/MrReview/Tools --disable-automatic-resolution --filter ReviewTestWorldTestsCoverage`.
The inventory lives in [WorldCoverage.swift](MrReviewServiceCoreTests/WorldCoverage.swift).
Each row identifies a fixture in [exchanges](MrReviewServiceCoreTests/WorldCoverageTests.swift), the related [requirements](../../../../../Plans/2026-12-06-plan-review/README.md#requirements), route, result and permitted effect.

The fixture sends each operation without a credential, then repeats it with the device's pairing. Pairing itself gets a missing build header first. The checks compare the rejected response and client error, inspect private service state and require a matching request and response on retry. Every fixture compares its observed actions against its inventory. One test runs all fixtures and checks the union of the results, so skipping a fixture also fails the inventory. Counts exclude setup traffic, polling and the other reader's refreshes. The test checks command bodies even when several actions use the same POST. A client that sends an oversized inbox cursor must use POST and receive a stale-cursor refusal. This deliberately invalid cursor cannot demonstrate successful pagination.

## What a passing row establishes

| Fixture | What it checks |
| --- | --- |
| [Access](MrReviewServiceCoreTests/WorldCoveragePlan.swift) | Pairing, an explicit device storage report, generation replacement, current and indexed sync, a live edit after recording a revision, a figure in the old revision and evidence retained by a comment. |
| [Discussion](MrReviewServiceCoreTests/WorldCoverageDiscussion.swift) | A private draft read on the second device, batch selection and reminders, owner and agent permissions, interrupted edits, thread lifetime and guidance decisions. Local fixture writes supply agent proposals and an interrupted edit. |
| [Progress](MrReviewServiceCoreTests/WorldCoveragePlan.swift) | The mini accepts decisions for the selected page. The other device sees the bookmark, changed page and acknowledgement of the removed page. Comparison reads retain the prior figure. |
| [Comparison](MrReviewServiceCoreTests/WorldCoveragePull.swift) | Two Git heads, comparison files, Markdown and binary assets, private drafts, a private code question and rejection of stale or unknown GitHub commands. The phone inspects the protocol manifest against the exact revision marked on the Mac. |
| [Agent](MrReviewServiceCoreTests/WorldCoverageAgent.swift) | A scripted timeout, retry and transfer to a batch while the answer is in flight. Both readers see the reply to the latest assignment. |
| [Delivery and discard](MrReviewServiceCoreTests/WorldCoverageDelivery.swift) | Preview a private draft, submit it, inspect its receipt and resolve and reopen a separate thread. A lost response to an add leaves a draft held until the service verifies that the review was discarded. |

[The refusal list](MrReviewServiceCoreTests/WorldCoverageTests.swift) keeps outstanding successful exchanges explicit. A paired owner cannot impersonate an agent to reply, begin editing or add evidence. An HTTP GET on the event route is deliberately invalid. [The process suite](command_test.rb) separately checks TLS, a real WebSocket upgrade, notification frames and revocation. [The existing connection tests](MrReviewServiceCoreTests/WorldConnectionTests.swift) cover wrong authority, build mismatch, truncated request bytes and cache revalidation against a different build.

The comparison fixture checks refusal of an invalid preview, submission, recovery, discard verification, resolve and reopen. The delivery and discard fixtures check these six operations against a scripted provider. The separate [dispatch scenarios](MrReviewServiceCoreTests/WorldDispatchTests.swift) exercise interruptions across both reader sessions. Run `--filter ReviewTestWorldTestsDispatch` for that evidence. In particular, `macCombinesOnlyExactReceiptsAfterPhoneLosesSubmitReply` previews, submits and reconciles, `heldWritesDoNotReplayAndOnlyVerifiedDiscardReleasesDraft` verifies discard and `replyAndThreadActionsStayOnTheInspectedConversation` posts a reply, resolves and reopens a thread.

An authenticated retry in the matrix establishes recovery from a missing credential. The [original examples](MrReviewServiceCoreTests/ReviewTestWorldTests.swift) check disruption before and after a durable post, an unreadable confirmation, missed signals and conditional reads. [Recovery tests](MrReviewServiceCoreTests/WorldRecoveryTests.swift) separately check a stale generation, restart and revocation with a private reply in flight. The HTTP fixtures use a local model and a scripted upstream. They cannot establish live provider or socket behavior.

The mapping covers the shared exchanges in R-01 through R-39. R-23, R-24 and R-37 concern architecture or reader presentation and have no additional wire action. Custom bundles (R-33 and R-34) do not have an implemented exchange. Authoring, local CLI execution, publication, editor navigation and rendering require their own checks. Revisit this scope when those capabilities change.

## What can fail between two reads?

[Handoff](MrReviewServiceCoreTests/WorldHandoffTests.swift) begins with a phone comment that was saved before the reply disappeared. One laptop send shares the draft and version. Another has identical text but a new draft. [The observer](MrReviewServiceCoreTests/WorldPosts.swift) reads the Git record at each successful receipt and checks every assignment to the simulated reader’s discussion, including consecutive assignments without yielding. The deliberately broken example publishes a duplicate and immediately corrects it. A last-state assertion alone misses that failure.

These checks observe receipt, delivery, publication and provider boundaries. They cannot see private state between callbacks or establish what the real screen drew. The [recovery checks](MrReviewServiceCoreTests/WorldRecoveryTests.swift) reopen stores and release a private read after revocation. The [wire checks](MrReviewServiceCoreTests/WorldWireTests.swift) change conditional response headers, refuse a changed continuation and interrupt a progress image. A [separate regression](MrReviewServiceCoreTests/WorldAssetTests.swift) cuts one byte from a figure. The client must fetch the complete figure before a later 304 can reuse it.

[The runner](world_checks.rb) reads the temporary Swift Testing results. If the inventory or a required regression is skipped, the command fails even when the other tests pass. For the 96 actions in this inventory, seven fixtures check 96 denials and 91 successful exchanges across 36 routes. The five expected refusals are explained above. Real TLS and authenticated WebSocket behavior still run in [the process suite](command_test.rb).

## Shared reviews, version 1

[ReviewShapes.json](ReviewShapes.json) is the only input shared by [the host](MrReviewServiceCoreTests/WorldReviewShapeTests.swift) and [the bundled reader tests](../../MrReviewUI/SnapshotTests/SharedReviewTests.swift). Each host run creates new Git objects, stores, registrations and pairings. The reader builds separate in-memory comparisons. Its snapshot shows the six files in the middle PR.

| Example | Size and change | What to expect |
| --- | --- | --- |
| Large | 512 files of 24 lines, 24 of 500 and three of 24,000 | Three manifest pages. Two reads for the first and last patches. Three conditional requests when reopening, with no response body, checkpoint or GitHub call. |
| Stack | Six files between two single-file PRs | Push to the middle PR. Only the changed file reopens. Both neighboring marks survive. |
| Busy | Eight files and eight messages in four threads | One outdated thread. Repeated text retains distinct IDs. No external write. |
| Plan | Three files and a separate plan in the same library | A Git-backed post and private code feedback remain separate on both devices. The comparison fixture checks the PR association. |

For the smaller examples the manifest fits in one request. File switching takes two patch reads. The reader requests each patch once across a cold open, switch and revisit. Timing varies by runner. Request, write and byte counts decide whether a regression occurred.

## Ordering regressions

The model links give full assumptions, negative controls and run instructions. Each row identifies the bounded order the software test samples. None guarantees eventual network progress.

| Model | Assumption and bound | Software regression |
| --- | --- | --- |
| [InboxPublication](../Specifications/InboxPublication/README.md) | Two or three reads, at most one replacement of each identity or removal of the plan. The device has learned of the change. | [SessionRecoveryTests](../../MrReviewCore/Tests/SessionRecoveryTests.swift) exercises the late callback in `aRetiredInboxReadCannotReplaceItsSuccessor` and store replacement in `sameGrantResetRetiresSuspendedHomeAndQuarantinesQueuedWork`. |
| [StoreReplacement](../Specifications/StoreReplacement/README.md) | One grant, one upload, one service and up to two device replacements. The identity commit is atomic. | [GenerationTests](MrReviewServiceCoreTests/GenerationTests.swift) blocks replacement during dispatch. [resetRejectsRetiredWritesAndKeepsPairings](MrReviewServiceCoreTests/WorldRecoveryTests.swift) checks a stale write and a fresh send after reset. |
| [DiscussionAccess](../Specifications/DiscussionAccess/README.md) | Two registrations and up to three calls, one valid device. Upstream outcomes are classified before return. | [discussionAccessChangesWhileAPrivateReplyIsInFlight](MrReviewServiceCoreTests/WorldDispatchTests.swift) distinguishes repository denial, account change and outage. |
| [DiscussionOrdering](../Specifications/DiscussionOrdering/README.md) | Two or three requests for one stable key, up to one save, one active mini. | [staleReadAfterSaveRetainsTheAcknowledgedDraft](MrReviewServiceCoreTests/WorldDispatchTests.swift) releases a superseded reply after the save. [SessionRecoveryTests](../../MrReviewCore/Tests/SessionRecoveryTests.swift) also varies which request starts first. |
| [ReviewDispatch](../Specifications/ReviewDispatch/README.md) | One authorized operation, one to three calls, one attempt per worker, atomic journal writes. | [cancellationDuringFeedbackKeepsThePriorStage](MrReviewServiceCoreTests/WorldDispatchTests.swift) cancels before handoff. [GitHubDiscussionTests](MrReviewServiceCoreTests/GitHubDiscussionTests.swift) checks interrupted dispatch across restart. |
| [ReviewReceiptRecovery](../Specifications/ReviewReceiptRecovery/README.md) | One finished review with known comment IDs. The split-read witness uses two versions and at most three reads. | [macCombinesOnlyExactReceiptsAfterPhoneLosesSubmitReply](MrReviewServiceCoreTests/WorldDispatchTests.swift) keeps earlier proof and rejects a lookalike ID. |
| [EditorDurability](../Specifications/EditorDurability/README.md) | Up to two windows with two edits each or one window with three. Pairing and access stay valid. | [ReviewShelfTests](../../MrReviewUI/Tests/ReviewShelfTests.swift) covers repeated Back before editor registration. [DiscussionDraftTests](../../MrReviewUI/Tests/DiscussionDraftTests.swift) supersedes a save and retries a failed version. The discussion fixture checks the second device's private copy. |
| [DiscussionWithdrawal](../Specifications/DiscussionWithdrawal/README.md) | Up to three operations and two passes, with a stable pairing and plan. | [SessionRecoveryTests](../../MrReviewCore/Tests/SessionRecoveryTests.swift) pauses a delivery and checks that a withdrawn action never reaches the transport. |

Run `./test MrReviewCoreTests MrReviewUITests` for the reader and editor tests linked here. These are separate suites from the host matrix.
