# MrReviewUI

Use one `ReviewLaunch` per app process, call `start()` at boot and report aggregate foreground activity with `setActive(_:)`. Each `ReviewWindow` hosts the LifecycleKit container, Broadway root and its own navigation. Cold links wait for local restoration and pairing. The library accepts pasted links through the same parser.

Use the pages menu to jump to included pages or headings. Relative Markdown links stay inside the supplied series. External links, unsupported blocks and missing figures keep a local explanation or source fallback. Selectable prose retains Markdown run positions so a comment can point back to the original bytes. Agents still edit the plan in Markdown. Interface copy is currently English.

The clock menu opens **Versions and Change Notes**. Step through named revisions with ⌥⌘← or ⌥⌘→, choose an earlier comparison base, toggle changes or return to **Latest Draft**. Tap a comparison title to read both explanations. Copying a review link preserves the page, section and selected endpoints. A newer draft offers an explicit refresh while the displayed comparison stays pinned. Included text supplements open in a source sheet when the service supplies their text.

Expand **Changed inputs** in a version’s notes to see which paths changed against each parent. **Jump to Change** moves between edits in the comparison. If two revisions share a parent, the version list marks them as siblings. You can compare them in either direction. Before reconciliation, stepping follows only unambiguous edges. A damaged history keeps verified revisions available by explicit selection and disables stepping.

The focus list includes unplaced questions. **Focus Only** keeps marked blocks and their ancestor headings. Open an individual gap to restore context. The toolbar changes to **Show Full Plan** while filtering. Keyboard shortcuts include ⌘O for a pasted link, ⌘R to refresh the library, ⇧⌘F for the filter, ⇧⌘J for the focus list and ⌥⌘↑ or ⌥⌘↓ to step between marks.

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
