# 02 — Name a revision and explain the difference

- **Status** complete
- **Depends on** [01 — Reader](01-reader.md)
- **Shared context** [Overview and sample diff](README.md#what-goes-into-git)

## Summary

A squash merge can obscure which version of a proposal someone reviewed and why it changed.

1. **Compare named revisions and the live draft, including diagrams and explanations.** Ordinary saves do not create revisions.
2. **Read older versions without switching the editor’s checkout.**

## Comparing two drafts after a squash merge

A reviewer who last read “First draft” should be able to return after a squash merge, select “Safer updates” and see the new failure branch beside the original. Opening yesterday's page must never swap files under today's editor.

## Contract

[US-01, US-03, US-10 and US-15](README.md#user-stories) need [R-03, R-04, named links for R-12, historical focus for R-21 and sync for R-28](README.md#requirements). The owner chose named review moments plus a live draft on December 6 ([Q-03 and Q-05](README.md#questions-and-resolutions)). Respect [X-01 through X-03](README.md#not-required-and-explicitly-avoided). No checkout switching, automatic version per save or fabricated history for old plans.

## Steps

### 1. Define the change log people will read in Git

Extend [Plans usage](../README.md), [its contract](../AGENTS.md) and the [planning templates](../../.agents/skills/planning/assets/). Link the series overview to `review/versions/`. Each revision directory contributes a Markdown entry with links to its predecessors. Show the same entries together as a timeline in the reader. Existing series open on the draft and opt in at their first named review.

During edits keep dated reasons beside the decisions they affect, using the existing revision records. When presenting the first proposal or a changed proposal for review, the agent names the coherent result. Collect every change since the last named revision, including changes unrelated to comments. Explain what changed, why, where and the source (request, thread, question or evidence). Group related edits with one reason. Link detailed decisions instead of copying whole discussions. The first entry explains the starting scope. Expose unrecorded differences as draft changes. Never infer intent from a textual diff.

Update [creation](../../.agents/skills/planning/references/develop-plan.md), [revision](../../.agents/skills/planning/references/revise-plan.md) and resume/publication instructions. Before handoff compare the entry against the actual changed paths and hunks, figures included. Require coverage for each changed path and human-readable reasons. The skill checks meaning. Mr Review can reject missing entries. Keep execution bookkeeping visible as draft changes until the next handoff. Thread and guidance events in [03](03-discussion.md#leave-guidance) have their own history. Changes to those records alone leave version navigation alone.

### 2. Capture a series without depending on branch history

Extend the Mr Review command and its importable modules. A draft can change while the agent writes an explanation. First show the actual differences and save the expected parent and full draft digest together in a private request file outside the checkout. Review that exact comparison and write the explanation. Reuse the original request file and explanation on retry. Run this sequence from the trusted checkout root. Supply your actual author label.

```sh
series=Plans/YYYY-MM-DD-topic
request_dir=$(mktemp -d)
./mr-review prepare "$series" --out "$request_dir/request.json"
# Review the proposed changes and write reasons.md in the private directory.
./mr-review record "$series" --request "$request_dir/request.json" \
  --name "Safer updates" --author "Reviewer" < "$request_dir/reasons.md"
./mr-review check "$series"
```

Have `prepare` generate a UUID once. Use it as both the operation ID and immutable revision ID, including in the directory name (`<UUID>-<slug>/`). Store the parent ID (explicitly none on first capture), title, UTC date, author, explanations and source links in the entry. Display numbers are positions in the current timeline. Use full IDs for inventory references, thread anchors and URLs. The short IDs in the [example](README.md#what-goes-into-git) are illustrative.

Use the same [authorized series map and digest](01-reader.md#define-the-series-inputs) as the reader. Cover logical paths, kinds and bytes for every included page, supplementary Markdown file, figure and declared data input, even for an unpublished draft. Show exactly what would be included before recording and report any unavailable input. Ordinary external references stay links. Exclude discussion, guidance files, the archive itself, caches and unrelated files. Allow 03 to reference the guidance in force at capture separately.

Keep a small inventory mapping each logical path to an immutable stored path and byte digest. Resolve historical relative links against the logical paths. Ensure publication includes every referenced byte, including copies of previously untracked inputs. Verify the staged or published tree independently of loose files.

Copy changed inputs verbatim under the new directory. Reuse prior immutable bytes for identical inputs. A missing path in the new complete inventory means removal. Show renames as removal and addition when identity is uncertain. Use a single consistent renderer for both sides and expose sources. Promise the historical content, with no guarantee of pixel-identical rendering after a renderer update.

Keep only the live files editable. Never treat archive copies as new plans, instructions or test inputs discovered by recursion. Use inert storage names where a tool would otherwise discover them. Keep inventory and copies subordinate to the visible prose and thread diff. Inspect a real PR-sized diff and collapse only mechanical copies if needed. Measure added lines and bytes before accepting the trade-off. Storing only Git hashes would fail the [squash case](README.md#research-and-evidence).

### 3. Make recording retryable

Implement recording as a checkout operation in [the Mac service library](01-reader.md#compose-the-mac-service). The CLI uses it directly. Run the same fixture while the listener holds the private store lock and with the listener stopped. Neither path needs the store or starts background workers. Verify that the running service discovers the revision, including after a missed file notification.

Serialize cooperating mutations per checkout and series. Bind the private request to the originating checkout, branch and series. Keep machine paths out of the Git entry. Verify the caller and target before using a request. Under the lock, handle retries in this order.

1. Look for the installed ID first. The entry binds it to the series, actor, expected parents, full draft digest, title, exact explanation and any reconciliation choices. Reject different input for that ID. For a match, verify the stored inventory and return the original success even if the draft or latest revision has advanced. Report later changes separately.
2. For a new ID, require the prepared parents to match the current tips exactly and recompute the entire input map. Reject any change from the prepared digest, including a new file or removal. Ask for a fresh comparison, explanation review and request. Never silently refresh expectations on retry.
3. Validate the explanation and stage the whole entry on the same filesystem outside discovery. Verify the staged bytes against the prepared digest. Recheck parents and live inputs before installing with a single rename into a fresh destination. Abort on collision or drift. Other editors and Git do not take this lock. An edit after the last check appears as a draft difference against the verified capture.

Follow [the checkout and store ownership rules](SYNC.md#what-swiftdata-stores) and 01’s restrictions on Git helpers for every read and comparison, including validation. Confirm the app observes the new revision and a paired client cannot invoke the agent command.

Keep the log inside the new directory so recording has one installation point. Follow [Tools mutation rules](../../Tools/AGENTS.md#mutations) and use its FileTransaction if a later design stages replacements across multiple paths.

#### Reconcile divergent revisions

Two worktrees can both publish a second revision. Their UUID directories can coexist. If merging leaves several tips, show the branches and allow intact reads and explicit comparisons. Pause ordinary recording, publication and any ambiguous previous or next action. Never choose a winner from timestamps or directory order.

Propose an explicit reconciliation through the same prepare and record path. First settle the live prose and assets. Prepare against **all** current tips and review the result against each parent. Append one named capture with those parents, the merged draft, an explanation of what survived from each branch, a default comparison parent and an explicit reading order. List each ancestor ID once, parents before children, followed by the new capture. Keep earlier orders available in their own entries. A normal child extends its parent’s order.

For example, both B and C follow A. A reviewer can order the timeline A, B, C, D and choose B as the comparison base for the merged D. Link both parents in D. Mark B and C as siblings when stepping between them. Preserve A → B and A → C links. A later E can now follow D normally. Retry reconciliation with the same checks as an ordinary capture, including detection of a newly arrived tip.

#### Verify published history

Validate ancestry, IDs, reading order, comparison parents, path safety, inventory coverage and digests. Reject cycles, dangling references, duplicate IDs and unresolved forks for publication. Allow ordinary differences between today's draft and archived versions.

Digests alone cannot detect a rewrite that also updates the inventory. Compare prior entries byte for byte with the last published tree and the PR base. In CI fetch those trees explicitly. Reject removals and rewrites, including changed inventories. Check successive available PR revisions as well as the net diff. Treat missing required evidence as unknown. Explicitly establish the first baseline on adoption. This detects regressions relative to known history, without claiming protection against a rewritten repository.

### 4. Make time and comparison explicit

Extend the Mac API with ordered revision summaries, immutable reads and comparisons between explicit endpoints. Resolve inventories, changed assets and source locations on the Mac. Send the app labeled blocks and stable IDs for both sides. Keep recording and validation available to the CLI with the API stopped. In the shared app, use the [native toolbar](README.md#native-navigation-and-liquid-glass) for revision navigation. Keep the same selection when actions move into overflow or the sidebar collapses.

Default to **Latest draft**. List named revisions in reading order with explanations. Provide previous, next, a picker, a direct route back to latest and a changes toggle. Label the two endpoints and direction. Default comparison to the recorded parent, using the chosen parent for a reconciliation and the sole latest tip for a draft. Offer any earlier base and allow the draft as the newer endpoint. Disable impossible moves at the ends. Label a draft identical to the last named version. Pin one draft read for a comparison and announce later edits.

Have the agent use the shared app-link generator in [chat](README.md#open-the-change-from-chat). Pin the new named revision and comparison base when available. For a first revision open the clean page. For unpublished draft-only work link the live draft and warn on later content drift using the digest. For a published named revision, point the source fallback to the captured page identified by its inventory, even if the live page has moved. Git publication and naming are separate events.

Preserve document, section and selection of endpoints in navigation and reloadable links using relative identities. If a page is absent, show when it was added or removed and a path back. Show added and removed passages with words and marks as well as color. Link each change to its explanation where available. Offer source comparison for tables, code and ambiguous moves. Compare diagrams and images at matched scale with labels, captions and source changes, including asset-only edits at unchanged paths. Stack the same views on narrow screens. Never substitute current bytes for missing historical content.

Extend [incremental sync](SYNC.md) to named history. Advertise a new revision only after its complete entry validates. Include the revision inventory and changed asset references in catch-up. Keep live draft identity separate. An archived comparison stays pinned while a new version arrives. A local cache can be evicted without losing Git history.

Apply [the pre-release build and reset rules](06-api.md). Require matching builds. After a deliberate private reset, rebuild the timeline from the checkout. An invalidated service binding may require reauthorization and fresh links. Preserve the original revision IDs and Git sources through a reset. Never redirect a retired link to a different checkout.

### 5. Preserve the author’s review questions

The [focus list](01-reader.md#place-a-focus-area) is part of the versioned Markdown. Include a changed question or target in the normal capture and explanation, even when the underlying decision is unchanged. A reader changing the view creates no revision. Never backfill an older revision from the latest list.

Resolve each endpoint against its own captured pages and assets. In a comparison label which side supplied each reason. **Focus only** keeps the union of both sets, including retired targets, unchanged marked passages and the corresponding other side of an edit where known. Show a missing side explicitly. Keep unplaced notes and the full comparison reachable. Preserve version, selection and position when toggling focus independently of change display.

## Acceptance and verification

From the root, extend and rerun the [01 checks](01-reader.md#acceptance-and-verification), including guidance sync, direct tests, public command tests, API fixtures and native app checks on Catalyst and the iOS simulator. Add the following reproducible scenarios. Use disposable repositories.

| Covers | Exercise | Required observation |
| --- | --- | --- |
| R-28 | Disconnect at v1, record v2 through the CLI with the listener stopped and edit the draft. Restart, catch up, then repeat with expired history. | Both clients discover v2 once, preserve the pinned v1 comparison and distinguish the newer draft. An uncached historical figure offline shows its actual availability. |
| R-03 | Begin with a legacy series, record two named revisions across several edits, then modify the draft. Change one figure in place, delete a page and leave another unchanged. | Two explanations cover every change. Git shows ordinary prose. No copy of the unchanged page is added in v2. Record diff size. |
| R-03, X-03 | Squash into a fresh branch and clone only that tip without local object sharing. Remove access to the source. Run `check` and serve the clone offline. | Both versions reconstruct exactly from tracked bytes. The old figure and deleted page open. |
| R-12 | Follow an agent’s comparison link after recording v3 and a draft link after changing the passage. | The comparison still opens the requested v1 → v2 page. The live view identifies drift. A missing endpoint is explicit. |
| R-04 | Step backward and forward, compare nonadjacent endpoints, toggle clean reading, reload a link and return to a changing draft. Repeat with keyboard and narrow layout. | Correct names, reasons, markers, figures and absent-page explanations. Navigation leaves HEAD, index and live files untouched. Retain matched captures. |
| R-21 | In v1 flag a paragraph and a figure. Move one, remove the other, revise the reason in v2 and change only the focus list in the draft. Compare each pair after a squash. | The v1 question and image still open. Both sides label their own marks. Removed and unchanged targets survive filtering. The draft-only change is visible and no view toggle alters history. |
| R-03 | Change only a supplement, then only declared chart data. Include an eligible unpublished page and an unrelated private neighbor. Omit a required archived copy from the staged tree. | Each included change updates the digest. The neighbor stays out. Publication fails until a clean clone can reconstruct the captured inputs. |
| R-03 | Interrupt before installation, edit the same path and retry. Separately advance only the parent. Lose an acknowledgement after installation and retry after both have advanced. | Both stale new requests fail. The already installed request returns the same success. Changing its explanation or expected input fails. Racing captures cannot both advance one tip under the same lock. |
| R-03, R-04 | Publish siblings in two worktrees. Merge, reconcile, retry, append another revision and squash. Open both original comparisons in the same authorized selection. Rebuild from the fresh clone after resetting private state. | The fork blocks publication until reconciled. Both entries survive byte for byte. Order, ancestry, chosen comparison and both original captures remain recoverable. |
| R-03, R-04 | Omit a reason, corrupt an archived asset, replace it with a matching edited inventory, delete an entry or omit a sibling from the reconciliation order. | An actionable error identifies each fault. Intact views remain usable. |

Inspect the new log and Git diff without running the reader. Ask whether a maintainer can find each reason and original source. Keep unadopted series readable and validator fixtures outside `Plans/`.

Run the same Swift validation rules in the CLI and a lightweight history check. Build the validator separately from the Apple app graph with a pinned Linux toolchain. Measure a cold run against the [classification job](../../.github/workflows/ci.yml) budget. Prefer classification if it fits. Repeat validation with the necessary history in required fallback lint so classification failure cannot hide an invalid revision.

If a separate required job is necessary, update the [job catalog](../../Tools/CI/ci-validation-jobs.json), [Actions evidence matcher](../../Tools/CI/ci_actions_evidence.py) and [merge validation](../../Tools/CI/ci_merge_validation.py) together. The matcher currently requires the exact job set and uniform worker results. Track the new always-required success separately from workers that skip documentation. Require it on the matching run and attempt. A missing, skipped or failed validation cannot justify reuse on main.

Extend the [CI guards](../../Tools/AGENTS.md#ci-selection). Rewritten history must fail a required check on documentation-only and mixed diffs. Exercise a valid documentation PR and its matching squash onto main. Both retain the full-build shortcut. Test failed, missing and stale evidence as well as mixed changes that require full builds.

## Recovery

After interruption inspect the destination with `check` before retrying the original request. If the request file is gone, inspect installed entries and confirm the outcome before preparing anything new. Quarantine incomplete staging and keep the last valid revision intact. Recover damaged tracked bytes from a known good copy. [Reconcile divergent revisions](#reconcile-divergent-revisions) before publishing a merge. Publish corrections as new revisions. Never rewrite a reviewed version to match the draft.

## Progress and evidence

- [x] Define and document recording, history and validation.
- [x] Exercise comparison, historical focus, squash recovery and failure cases.
- [x] Inspect a real plan diff and measure the cost of capturing source.
- [x] Finish review, record outstanding verification and [publish above the reader](https://github.com/kyleve/Stuff/pull/669).

December 6, 2026 · Started on `codex/mr-review-history` after checking [the published reader](https://github.com/kyleve/Stuff/pull/667). The input map covers linked supplements, embedded figures and declared data. Store their original bytes. The December 6 design uses a series-wide capture because an overview can link to a numbered page and a changed figure in the same review.

December 6, 2026 · [Q-16](README.md#focus-decision) adds historical placement. Use the proposed archive of whole pages so the questions and the text they reference travel together.

December 6, 2026 · Q-17 and Q-18 move comparison reads into the API and revision controls into the shared native toolbar. Check rapid navigation and stale responses on both layouts.

December 6, 2026 · Q-22 adds incremental discovery of complete revisions and recovery without disturbing pinned comparisons.

December 6, 2026 · Following the owner’s review, bind explanations to the prepared inputs, keep both histories after a fork and verify the documentation shortcut on main. Private pre-release data can reset independently of the Git record. The resulting command contract is in [the Mac guide](../../Apple/Apps/MrReview/Tools/README.md#name-a-review-revision).

### How history works now

December 6 · The [first named review](review/versions/86c2b46a-5c94-46c5-affe-e33b0873b121-local-reader-verified/README.md) starts at the verified local reader. The authenticated service returned 17 pages, 15 assets and 32 changed inputs. Earlier revisions were never backfilled.

- [Portable](../../Apple/Apps/MrReview/Portable/README.md#named-history) owns recording, replay and validation so the command can run without registration or a private store. Each inventory gives an owner UUID and logical path. The stored file is `files/<path>.source` inside that owner’s directory. The Markdown entry links parents and changed sources. The tool checks path coverage. The author still checks meaning.
- The [service](../../Apple/Apps/MrReview/Tools/README.md#name-a-review-revision) verifies ancestry, inventories and asset bytes. It pages the timeline separately from the draft and returns per-parent input changes. The [native reader](../../Apple/Apps/MrReview/MrReviewUI/README.md) aligns the two pinned page maps locally. This keeps a cached comparison usable offline. Corruption disables ordinary stepping while individually verified history stays readable.
- The [publication guard](../../Tools/CI/ci_review_history.py) compares Git tree IDs at each revision directory, including intermediate commits, merge parents and displaced PR heads available from the GitHub timeline. Missing required evidence fails validation. It exports exact blobs for Swift validation. The check runs in classification and again in required fallback lint. This preserves the documentation shortcut without adding a new required job.

### What the extra files cost

In a disposable repository we captured the actual plan trees at `9318c27b5` and `f98e67910` with illustrative explanations. The second change touched 11 inputs and reused the other 21. Its 37-line log keeps the reason, parent and changed-source links together.

| Added to Git | Bytes | Lines |
| --- | ---: | ---: |
| First capture, 32 inputs | 435,867 | 3,565 |
| Next capture, total | 284,987 | 1,996 |
| Of that total, source copies | 276,379 | 1,779 |
| Markdown log | 1,829 | 37 |
| Inventory | 6,779 | 180 |

Most of the extra diff is verbatim source. [Git attributes](../../.gitattributes) mark only those copies as generated so reviewers can read the explanation and inventory first. Keep the copies for reconstruction after a squash.

### Verification and limits

- All 24 tests in the [portable reader](../../Apple/Apps/MrReview/Portable/README.md) passed. A depth-one clone of a single combined commit reconstructed both versions after deleting the source checkout. The tests compare exact bytes, historical focus, the removed page and changed figure. Other cases race writers, lose an acknowledgement, change only the parent, merge siblings, reject an invalid order and repair damage. The strict executable also verified both measured archives and this series’ first capture.
- The shared API and Mac packages passed two and eight tests respectively. The [public process test](../../Apple/Apps/MrReview/Tools/Tests/command_test.rb) drove the command, service and a fresh native transport through live and stopped recording, restart catch-up, retry and comparisons in both sibling directions. After damaging a later copy, strict checks and that destination failed. The original link, source and diagram still worked. Repair restored the timeline.
- On the iPhone 17 Pro simulator with iOS 27.2, 29 hosted tests passed, including overlapping focus and retired link failures. Seven checked images include the same review in clean and comparison views on compact and wide layouts. The Catalyst product passed strict signature verification. On the signed Mac app we opened the first named review, followed a comparison link to the changing 03 draft, jumped to the requested section and folded the view with **Focus Only**. That exposed a repeated question. The fix shows a spanning question once per marked run on each side and preserves overlapping questions.
- `python3 -m unittest Tools.Tests.test_ci_review_history Tools.Tests.test_ci_workflows` passed 37 tests, including rewritten intermediate history, missing evidence and a matching squash. A disposable `python3 -m Tools.ci_review_history --staged --test` verified both measured captures in 17.17 seconds on macOS with a clean package build and an existing dependency cache. A push replay also verified both. This timing predates the final guards. On implementation commit `71780b11a`, the [cold Linux history check](https://github.com/kyleve/Stuff/actions/runs/47718431156/job/146300126876) took 66 seconds in the pinned image. The whole classifier passed in 79 seconds against its 15-minute budget. The [manual run](https://github.com/kyleve/Stuff/actions/runs/47718440006/job/146300154817) also passed classification. Keep this check in classification. The matching squash and fallback failure checks used fixtures. No live merge was performed.
- Rechecked the complete implementation diff above `88f58ea1b`. The repository Python suite passed 621 tests. Renderer, architecture, formatting, catalog, symbol, attribution and agent guidance checks passed. Both the signed Mac and the simulator connected to the same plan with separate read grants. See the PR for checks on subsequent documentation commits.
- Figures load on demand. A draft-only figure that was never cached can become unavailable after an edit. Report this and keep the comparison pinned. Large optional inline sources can exceed the shared 4 MiB budget. Use the Git source. Named inputs retain all captured bytes.

**Ordering assessment.** A lost acknowledgement after installation and an edit before installation need opposite responses. Under the shared series lock, look up the installed ID first. Only a new ID must still match current tips and draft. One exclusive rename installs the verified entry. These orderings and the competing-writer tests settle the choice without a new model. No model was run. Other editors can race the final check. A later edit remains a draft change. Recovery assumes the Git administration directory and the series share a filesystem.

## Resume point

Published [#669](https://github.com/kyleve/Stuff/pull/669) above [#667](https://github.com/kyleve/Stuff/pull/667). The owner can compare the named handoff with the first reader and return to the live draft. [03](03-discussion.md) and [04](04-review.md) now use the real endpoints and series lock. Their implementation awaits a separate request.
