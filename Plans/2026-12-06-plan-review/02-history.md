# 02 — Name a revision and explain the difference

- **Status** ready
- **Depends on** [01 — Reader](01-reader.md)
- **Shared context** [Overview and sample diff](README.md#what-goes-into-git)

A reviewer who last read “First draft” should be able to return after a squash merge, select “Safer updates” and see the new failure branch beside the original. Opening yesterday's page must never swap files under today's editor.

## Contract

[US-01, US-03, US-10 and US-15](README.md#user-stories) need [R-03, R-04, named links for R-12, historical focus for R-21 and sync for R-28](README.md#requirements). The owner chose named review moments plus a live draft on December 6 ([Q-03 and Q-05](README.md#questions-and-resolutions)). Respect [X-01 through X-03](README.md#not-required-and-explicitly-avoided). No checkout switching, automatic version per save or fabricated history for old plans.

## Steps

### 1. Define the change log people will read in Git

Extend [Plans usage](../README.md), [its contract](../AGENTS.md) and the [planning templates](../../.agents/skills/planning/assets/). Link the series overview to `review/versions/`. Each ordered directory contributes a Markdown entry. Show the same entries together as a timeline in the reader. A person browsing Git can follow the same order. Existing series open on the draft and opt in at their first named review.

During edits keep dated reasons beside the decisions they affect, using the existing revision records. When presenting the first proposal or a changed proposal for review, the agent names the coherent result. Collect every change since the last named revision, including changes unrelated to comments. Explain what changed, why, where and the source (request, thread, question or evidence). Group related edits with one reason. Link detailed decisions instead of copying whole discussions. The first entry explains the starting scope. Expose unrecorded differences as draft changes. Never infer intent from a textual diff.

Update [creation](../../.agents/skills/planning/references/develop-plan.md), [revision](../../.agents/skills/planning/references/revise-plan.md) and resume/publication instructions. Before handoff compare the entry against the actual changed paths and hunks, figures included. Require coverage for each changed path and human-readable reasons. The skill checks meaning. Mr Review can reject missing entries. Keep execution bookkeeping visible as draft changes until the next handoff. Thread and guidance events in [03](03-discussion.md#leave-guidance) have their own history. Changes to those records alone leave version navigation alone.

### 2. Capture a series without depending on branch history

Extend the Mr Review command and its importable modules. Run the proposed commands from the root. Replace the example series path and supply a prepared Markdown explanation on standard input. Generate a unique operation ID once and reuse it on retries.

```sh
request_id=$(uuidgen)
./mr-review record Plans/YYYY-MM-DD-topic --request "$request_id" --name "Safer updates" < /path/to/reasons.md
./mr-review check Plans/YYYY-MM-DD-topic
```

Use one stable revision ID independent of display name and commit SHA. Record parent ID, order, title, UTC date, author, per-change explanations and source links in the entry. Keep a small versioned inventory mapping every logical page and local figure to an immutable stored path and byte digest. Limit capture to the reader's declared inputs. Include underlying local chart data used to render a figure. Ordinary external references stay links. Exclude discussion, guidance files, the archive itself, caches and unrelated files. Allow 03 to reference the guidance in force at capture separately. Resolve historical relative links against the logical paths.

Copy changed inputs verbatim under the new directory. Reuse prior immutable bytes for identical inputs. A missing path in the new complete inventory means removal. Show renames as removal and addition when identity is uncertain. Use a single consistent renderer for both sides and expose sources. Promise the historical content, with no guarantee of pixel-identical rendering after a renderer update.

Keep only the live files editable. Never treat archive copies as new plans, instructions or test inputs discovered by recursion. Use inert storage names where a tool would otherwise discover them. Keep inventory and copies subordinate to the visible prose and thread diff. Inspect a real PR-sized diff and collapse only mechanical copies if needed. Measure added lines and bytes before accepting the trade-off. Storing only Git hashes would fail the [squash case](README.md#research-and-evidence).

### 3. Make recording retryable

Implement recording as a checkout operation in [the Mac service library](01-reader.md#compose-the-mac-service). The CLI uses it directly. Run the same fixture while the listener holds the private store lock and with the listener stopped. Neither path needs the store or starts background workers. Verify that the running service discovers the revision, including after a missed file notification.

Serialize cooperating mutations per checkout and series. Read the input map, validate the explanation and stage one complete new directory outside discovery on the same filesystem. Recheck parent and input digests before installing it with a single rename into a fresh destination under the lock. Abort on changed inputs or collisions. If a source changes immediately afterwards the draft differs. Editing the draft or using Git stays outside this lock.

Store the request ID with the entry. Look it up under the lock before allocating a revision. Return the existing ID and captured digest for the same title and explanation, even if the draft advanced. Flag any newer draft separately. Reject conflicting reuse. The check detects broken ancestry, duplicate order, missing or unsafe paths, malformed entries and digest mismatch. Validate the whole referenced set before success. Surface divergent histories after branch merges and require explicit reconciliation preserving IDs and links. Never silently pick by timestamp. Digests alone cannot detect a rewrite that also updates the inventory. At publication compare prior entries byte for byte with the last published tree and the PR base. In CI fetch the comparison tree explicitly and reject removals or rewrites of previously recorded history, including changes to the inventory itself. Check successive available PR revisions as well as the net diff. Treat missing required evidence as unknown. For initial adoption explicitly establish the first baseline. This detects regressions relative to known history, without claiming protection against a rewritten repository.

Exercise `record` while the API is running and again with it stopped. Follow [the checkout and store ownership rules](SYNC.md#what-swiftdata-stores). Confirm the app observes the new revision and a paired client cannot invoke the agent command.

Keep the log inside the new directory so recording has one installation point. Follow [Tools mutation rules](../../Tools/AGENTS.md#mutations) and use its FileTransaction if a later design stages replacements across multiple paths.

### 4. Make time and comparison explicit

Extend the Mac API with ordered revision summaries, immutable reads and comparisons between explicit endpoints. Resolve inventories, changed assets and source locations on the Mac. Send the app labeled blocks and stable IDs for both sides. Keep recording and validation available to the CLI with the API stopped. In the shared app, use the [native toolbar](README.md#native-navigation-and-liquid-glass) for revision navigation. Keep the same selection when actions move into overflow or the sidebar collapses.

Default to **Latest draft**. List named revisions in order with explanations. Provide previous, next, a picker, a direct route back to latest and a changes toggle. Label the two endpoints and direction. Default comparison to the preceding version, offer any earlier base and allow the draft as the newer endpoint. Disable impossible moves at the ends. Label a draft identical to the last named version. Pin one draft read for a comparison and announce later edits.

Have the agent use the shared app-link generator in [chat](README.md#open-the-change-from-chat). Pin the new named revision and comparison base when available. For a first revision open the clean page. For unpublished draft-only work link the live draft and warn on later content drift using the digest. For a published named revision, point the source fallback to the captured page identified by its inventory, even if the live page has moved. Git publication and naming are separate events.

Preserve document, section and selection of endpoints in navigation and reloadable links using relative identities. If a page is absent, show when it was added or removed and a path back. Show added and removed passages with words and marks as well as color. Link each change to its explanation where available. Offer source comparison for tables, code and ambiguous moves. Compare diagrams and images at matched scale with labels, captions and source changes, including asset-only edits at unchanged paths. Stack the same views on narrow screens. Never substitute current bytes for missing historical content.

Extend [incremental sync](SYNC.md) to named history. Advertise a new revision only after its complete entry validates. Include the revision inventory and changed asset references in catch-up. Keep live draft identity separate. An archived comparison stays pinned while a new version arrives. A local cache can be evicted without losing Git history.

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
| R-03, R-04 | Interrupt staging, retry after a lost acknowledgement, race two captures, omit a reason, corrupt an archived asset, replace it with a matching edited inventory, delete an entry and fork a parent. | No duplicate success, partial version, guessed ordering or substitution. An actionable error identifies each fault. Intact views remain usable. |

Inspect the new log and Git diff without running the reader. Ask whether a maintainer can find each reason and original source. Keep unadopted series readable and validator fixtures outside `Plans/`.

Run the same Swift validation rules in the CLI and a lightweight history check. Build the validator separately from the Apple app graph with a pinned Linux toolchain. Measure a cold run against the [classification job](../../.github/workflows/ci.yml) budget before choosing its placement. Use a separate required lightweight job if it cannot fit. If classification owns the check, repeat it with the necessary history in required fallback lint so classification failure cannot hide an invalid revision. Exercise rewritten history on documentation-only and mixed diffs. Both must fail a required check. A valid plan-only change still skips full builds.

## Recovery

After interruption inspect the destination with `check` before retrying. Quarantine incomplete staging and keep the last valid revision intact. Recover damaged tracked bytes from a known good copy. Preserve both sides of a conflicting merge until ordering and references are reconciled. Publish a correction as a new revision. Never rewrite a reviewed version to match the draft.

## Progress and evidence

- [ ] Define and document recording, history and validation.
- [ ] Exercise comparison, historical focus, squash recovery and failure cases.
- [ ] Review real diff size and readability, record evidence and publish.

No execution yet. The December 6 design uses a series-wide capture because an overview can link to a numbered page and a changed figure in the same review.

December 6, 2026 · [Q-16](README.md#focus-decision) adds historical placement. Use the proposed archive of whole pages so the questions and the text they reference travel together.

December 6, 2026 · Q-17 and Q-18 move comparison reads into the API and revision controls into the shared native toolbar. Check rapid navigation and stale responses on both layouts.

December 6, 2026 · Q-22 adds incremental discovery of complete revisions and recovery without disturbing pinned comparisons.

## Resume point

After 01 and execution authorization, confirm the input map and test the two-version fixture first. Bring the actual ID, inventory, draft digest and comparison behavior to 03 and 04.
