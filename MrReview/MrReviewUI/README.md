# MrReviewUI

Use one `ReviewLaunch` per app process, call `start()` at boot and report aggregate foreground activity with `setActive(_:)`. Each `ReviewWindow` hosts the LifecycleKit container, Broadway root and its own navigation. Cold links wait for local restoration and pairing. The library accepts pasted links through the same parser.

Use the pages menu to jump to included pages or headings. Relative Markdown links stay inside the supplied series. External links, unsupported blocks and missing figures keep a local explanation or source fallback. Selectable prose retains Markdown run positions so a comment can point back to the original bytes. Agents still edit the plan in Markdown. Interface copy is currently English.

Use **Connection** to check for a Mac update or open InstallerKit on the phone. The same controls are available during pairing and launch recovery. **Reset Review Data** keeps pairing. After a reset, check **Recovered text** against each destination before sending anything again. If the mini is unavailable, copies remain readable while reconnection waits. **Forget Mac** removes this connection. Revoke the device separately on the mini.

The clock menu opens **Versions and Change Notes**. Step through named revisions with ⌥⌘← or ⌥⌘→, choose an earlier comparison base, toggle changes or return to **Latest Draft**. Tap a comparison title to read both explanations. Copying a review link preserves the page, section and selected endpoints. A newer draft offers an explicit refresh while the displayed comparison stays pinned. Included text supplements open in a source sheet when the service supplies their text.

Expand **Changed inputs** in a version’s notes to see which paths changed against each parent. **Jump to Change** moves between edits in the comparison. If two revisions share a parent, the version list marks them as siblings. You can compare them in either direction. Before reconciliation, stepping follows only unambiguous edges. A damaged history keeps verified revisions available by explicit selection and disables stepping.

The focus list includes unplaced questions. **Focus Only** keeps marked blocks and their ancestor headings. Open an individual gap to restore context. The toolbar changes to **Show Full Plan** while filtering. Keyboard shortcuts include ⌘O for a pasted link, ⌘R to refresh the library, ⇧⌘F for the filter, ⇧⌘J for the focus list and ⌥⌘↑ or ⌥⌘↓ to step between marks.

## Read a pull request

Choose a PR from an enabled repository or paste its GitHub or Mr Review link with ⌘O. The mini must already allow the repository. The window pins one comparison. Refresh deliberately to open newer work. Use **Stack** to visit another member and Back to return. **Plans** opens verified references in the registered plan reader. An ordinary Markdown diff remains available without a registration. Shared links and private drafts from an embedded plan retain the PR and the original registration. The reader rechecks that registration on refresh. If it is retired, recover the saved text in Connection and choose a destination before sending it elsewhere.

On a first visit by number, the app can show the last listed title and branches while the mini prepares the comparison. On return, read the saved comparison while the app checks for changes. If the head moved, choose **Open current comparison** when you are ready to switch. On a first visit to a large PR, the preview shows the first page and an excerpt of the first or linked text patch if available. Wait for the complete file list before marking anything reviewed.

Read straight down the unified patch. Text can appear before its fold rules arrive. The reader can fetch the next text patch as you read. Images load on demand. Open **Files** (⌘J) to search or jump. A wide window also offers **Side by side**. Share a file from its header or a source line from its number. A linked comparison can become unavailable when the mini no longer has its objects.

The strip follows the visible passage. Its width estimates changed lines per file or source length per plan section. Drag to preview and release to jump. Use the title menu or ⇧⌘↑ and ⇧⌘↓ for precise stops. This indicates location only. **Focus only** (⇧⌘F) keeps the author’s marked changes and allows you to reveal context. Unplaced questions remain in **Review focus**.

For a static snapshot, compare both images at the same scale, flip between them or move the overlay divider. Pinch or use the zoom buttons, then drag either enlarged image to pan both. **Fit** restores the original framing. In the overlay, ⌥− and ⌥= adjust the divider. **Pixel difference** compares 16-bit premultiplied sRGB pixels at native size. The reader flags matching translucent pixels because ImageIO can round their colors before comparison. Bright pixels changed, stripes mark areas present on only one side and unchanged pixels are dim. A missing side cannot establish equality. Rotated, animated or oversized images can be unavailable.

## Review criticality

The mini reads inherited \`.mrreview/review.toml\` settings from the comparison’s base. A critical edit has a label and highlight. Regular edits keep their context, skim previews trim context, and unimportant edits fold in place. Focus questions, unavailable inputs and settings changes stay discoverable. Open one fold locally or use **Show everything** to reveal the comparison. **Turn rules off** drops the classifications in this window.

Open a file’s level menu for a temporary change across paired devices. **Reset to repository rules** restores the inherited decisions. The app asks before removing critical highlights. Use **Why this rule?** on a file, fold or line number to inspect both sides, then describe a reusable change and copy a request to your agent. The request includes the pinned example. Copying sends nothing. **Preview head rules** compares the base and proposed settings without temporary overrides or changes to the reader.

## Discuss code

Open **Code discussion** (⇧⌘D) for GitHub threads, PR conversation, private drafts and delivery receipts. The file menu and original line numbers offer **Comment on GitHub**. For several lines, choose **Start range here**, then the end on the same side. The reader keeps the original source through folds. Replies and new comments autosave privately. A device-only draft must sync before submission.

Select exact draft versions, preview their targets and choose **Submit to GitHub** to publish a comment review. Finish an unrelated pending review on GitHub. After an interruption, inspect **GitHub delivery** and use **Check GitHub**. Continue only the recorded submission after checking its contents. Resolution and reopening are separate GitHub actions. Rendered plans keep their own Git-backed discussions.

**Ask privately** sends the selected excerpt and conversation context to the configured agent. Select words in a private answer to copy them into a new or existing draft. The editor keeps attribution. Only a later explicit GitHub submission shares the edited draft.

## Resume a review

Open **Review progress** to mark an entire file or plan page, skip it, reset it, or undo the last decision. The disclosure includes folded and offscreen material. Reading and following links move the blue location marker only. Check marks show completed items, slashes show skips and diamonds flag returned work. Discussions and sign-off stay separate.

**Resume review** uses the last reliable position on the same version or the first remaining item after a change. For a previously completed file, inspect the change since your decision or open the full current patch. An interrupted file reopens in full if it changes. **Progress and saved positions** lists remaining items, withdrawals, queued work and explicit handoffs from another device.

## Discuss a plan

Every [paired device](../App/README.md#connect-and-check-the-installation) has full owner access. **Connection** shows the server and sync status. Select words in a paragraph and choose **Comment** (⌥⌘M) or **Add guidance**, or use the conversation menu beside a whole block. In a comparison, a removed passage keeps its earlier version. When Markdown formatting prevents an exact match, inspect the highlighted paragraph and explicitly accept it or select again. The original quote stays with the thread.

Open **Discussion and guidance** (⇧⌘D) for the current conversation beside any version. A phone opens the same controls in a sheet. Follow markers or browse the entire series, including resolved threads and items that need placement. **Return to reading** restores folds after a temporary jump. Thread and note links open in the receiving window and require access to the plan.

**Drafts** shows private versions, pending sends and recent receipts. Drafts autosave. Two devices can keep independent edits of the same draft. Sending both deliberately adds a follow-up. A lost receipt can leave a send waiting even after the Mac has written it. Retry sync before creating another message. Copy anything unsent before forgetting a Mac or resetting the device. If the plan cannot open, choose **Connection → Saved text** under its title to recover draft and pending message text directly from this device.

**Add to batch** leaves work pending until you ask an agent. The owner decides when to resolve a thread and confirms cancellation of outstanding work. Replies keep the version you were reading when you opened the composer, even if you reopen that draft on another device.

**Ask now** requests one read-only Codex reply. [Connect the plan on the Mac](../Tools/Codex.md) and start the service with ACP enabled. The confirmation distinguishes a copy of the linked planning conversation from an explicitly configured fresh session. Check this before sending. Codex receives the passage and recent messages. It can inspect tracked text files, including edits saved in this checkout, and share context with its configured provider. A change to the connection requires fresh permission.

The thread shows the job separately from the save receipt. You can retry a failed answer, withdraw the request or move it between the immediate worker and the batch. Check edits already underway before clearing an interruption warning.

In **Review batch**, choose the requests to handle or select **Publication only**. Inspect the branch, plan, discussion, guidance and covered files. Send the approved batch to the linked Codex conversation from the Mac, or copy the request and paste it into an authorized planning chat. The app confirms copying. Check the conversation for delivery before sending the request again. If the checkout changes, inspect a fresh preview.

**Sign-off and completion** shows separate results from the designated Mac checkout, with the checked scope, time, GitHub links and publication evidence. Refresh reads the latest report from the service. Run the [checkout checks](../Tools/README.md) on the Mac when a fresh check is needed. The owner still grants approval. Offline, reconnect and sync outstanding sends before relying on a result.

**Guidance** holds advice and decisions separately from threads. Choose the scope independently of the marker. Promote a saved message or write a note directly. Compare recorded guidance with current notes when viewing a named revision. Only the owner can adopt a proposed obligation. Including an active note in the next edit pass is a separate action.

## Verification

Run `./test MrReviewUITests` and `./test --snapshots --only MrReviewUISnapshotTests`. The reader preview shares its fixtures with SnapshotKit. Check scrolling, selection, link handoff and real window behavior separately.

## Starting at Home

Each window starts in the inbox. A saved inbox shows when it was checked while the app refreshes it. Switch to **All reviews** to open quiet plans and pull requests. Home keeps distinct reasons separate, groups ready stack members in parent order and shows saved drafts and device positions. A ready review asks the reader to resume. A reply, draft or handoff opens its own target. Missing versions stay explicit. An embedded plan draft retains its registered checkout when opened from Home.

Set or cancel a reminder from the row menu. The mini checks the exact reason version and previous choice. Copying a batch records only that the request reached the clipboard. It cannot start work or establish delivery. If a checkout retires with unsent plan text on this device, open **Connection → Recovered text**. Copy or discard it there. The app never resends recovered prose. Notifications are optional on each device. New activity can wait until the app refreshes.
