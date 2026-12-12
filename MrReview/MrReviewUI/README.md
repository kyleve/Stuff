# MrReviewUI

Use one `ReviewLaunch` per app process, call `start()` at boot and report aggregate foreground activity with `setActive(_:)`. Each `ReviewWindow` hosts the LifecycleKit container, Broadway root and its own navigation. Cold links wait for local restoration and pairing. The library accepts pasted links through the same parser.

On Mac, opening a review from another app brings forward the most recently used window showing that destination. A PR number alone requires a fresh comparison check. If the mini cannot verify it, a separate window can offer a dated saved copy. A more specific link also checks the current location and any requested discussion. Closing a thread or scrolling to another file changes which links match.

On iPhone, an external link opens in the current window. Back returns to the previous review. Pasting a link and choosing an original position in Review progress also stay in the current window on Mac. A draft link with a digest opens only those bytes. If that copy is gone, choose **Open Latest Draft** explicitly.

On a wide window, Inbox and the current review’s navigator sit beside the reader. Narrow the window and Inbox hides first. Use the system sidebar button to bring it back. **Files** or **Pages and Sections** toggles the navigator when it fits and opens a searchable list when it doesn’t. Choose **Wider column** in the navigator menu for long paths. New windows start with the last explicit column and diff layout choices on this device. Already open windows keep their own layout.

Home keeps saved reviews available while the mini checks discussions. The **New reviews** section lists newly discovered PRs, newest opened on GitHub first. Opening the full reader on your phone or Mac clears that PR from New across your devices after sync. A failed open leaves it there. The remaining files and discussions determine where it appears next. When Home has no items, you can still open a plan there. Select the status at the bottom of the sidebar to inspect refresh problems or retry.

Home shows each PR once. Select its title to open the review. Expand the chevron for individual threads, drafts, reminders and saved positions. Searching a file or excerpt can find the parent even while details are closed. A lone **Continue reviewing** bookmark opens its saved position directly. Plan work stays visible independently because a plan can span several PRs.

For reminders, open the specific item’s context menu or swipe on it. Expand a grouped PR first. Files show their names first and include the folder when names repeat. Search still matches the full path, including the old path of a rename.

Use **Reading Size** in a plan, comparison or the PR’s **Review options** menu to choose one of four sizes on this device. The page uses New York for prose and keeps code monospaced. At the default system text size, Standard uses 16-point prose and 12-point code. Smaller uses about 14-point prose and 10-point code. Reading Size applies to code blocks and both diff layouts, including line numbers. Dynamic Type also scales the surrounding lists and controls. Selecting a phrase still attaches to the original Markdown.

Use **Pages and Sections** to search across the plan or jump to a heading on the current page. Links to included pages, headings and text supplements open within the plan. In a comparison, each passage follows links using its own revision. HTTPS links open in the system browser. Missing targets and unsupported blocks offer an explanation or source fallback. Selectable prose retains Markdown run positions so a comment can point back to the original bytes. Agents still edit the plan in Markdown. Interface copy is currently English.

To pair, copy the address from the host Mac, check it against Terminal and edit the suggested device name if needed. Paste all six digits into the code field. The boxes become a single secure field while you edit. Choose **Pair as Owner** to connect. A pending review link opens after pairing succeeds. **Where do I find the code?** explains both connection routes and how to check an interrupted attempt.

Open **Connection → App Updates** on iPhone or iPad to check or browse builds inside Mr Review. On Mac, **Check for Updates…** opens Sparkle. During pairing, the **More options** menu offers updates, pairing help and About. Updates are also available during launch recovery.

**Reset Review Data** keeps pairing. After a reset, check **Recovered text** against each destination before sending anything again. If the mini is unavailable, copies remain readable while reconnection waits. **Forget Mac** removes this connection. Revoke the device separately on the mini.

The clock menu opens **Versions and Change Notes**. Step through named revisions with ⌥⌘← or ⌥⌘→, choose an earlier comparison base, toggle changes or return to **Latest Draft**. Tap a comparison title to read both explanations. Copying a review link preserves the page, section and selected endpoints. A newer draft offers an explicit refresh while the displayed comparison stays pinned. Included text supplements open in a source sheet when the service supplies their text.

Expand **Changed inputs** in a version’s notes to see which paths changed against each parent. **Jump to Change** moves between edits in the comparison. If two revisions share a parent, the version list marks them as siblings. You can compare them in either direction. Before reconciliation, stepping follows only unambiguous edges. A damaged history keeps verified revisions available by explicit selection and disables stepping.

Focus questions use the same type and spacing as the reader. In a PR’s **Review focus** list, choose the file and line to jump to the change. Links in the question open independently. In a plan, the question uses its original page for relative links. If the original paragraph no longer matches the saved question, the reader keeps the saved wording as plain text.

The focus list includes unplaced questions. **Focus Only** keeps marked blocks and their ancestor headings. Open an individual gap to restore context. The toolbar changes to **Show Full Plan** while filtering. Keyboard shortcuts include ⌘O for a pasted link, ⌘R to refresh the library, ⇧⌘F for the filter, ⇧⌘J for the focus list and ⌥⌘↑ or ⌥⌘↓ to step between marks.

## Watch a protocol

In a pull request, open **Files** and choose the model under **Folder views**, or choose **Visualize file** in the changed file’s header. The mini uses the viewer mappings in the PR’s base configuration. On an older PR such as #263, open **Review options → Preview head rules → Enable protocol views for this PR** to add a temporary mapping.

Choose **Before**, **Compare** or **After**, then select a map node or use the native protocol and case lists. **Inspect source** opens text at its pinned revision. A changed file also offers **Open in diff** for the ordinary review actions. **Back to diff** preserves the reading position. The **Watch a recorded run** menu appears when the mini has matched evidence. Play or step through a run, inspect its changed values, and share the selected state. Open the recorded results to see the case, checker and counts behind it.

The map runs the app’s packaged D3 Selection and Dagre scripts in a dedicated WebKit content world. The package copies `ProtocolAssets` into the MrReviewUI resource bundle. Its inventory pins each script digest and includes the D3 Selection, Dagre and Graphlib notices shown in About. The native lists and source remain available when the map cannot load.

## Review from the keyboard

On Mac, use **Review → Focus Reader** (⌃⌘L), then J or K to move between changes. ⇧⌘↓ and ⇧⌘↑ do the same thing. In a patch, each hunk is a stop and each image has one stop. The strip still has one segment per file. In a plan, move by section, including when comparing revisions. Use ⌘J to search Files or Pages. Typing and selecting text keep their native keys.

The Review menu includes thread navigation, drafting a reply and closing the discussion. Use ⌃⌘M to mark, ⌃⌘S to skip, ⌃⌘N for the next remaining item and ⌃⌘Z to undo a review decision. Ordinary ⌘Z stays with the editor. The same actions are available through the reader, discussion and progress controls.

Open **About Mr Review** from Connection, pairing or the Mac app menu. The app shows its build, required API, update action and bundled license notices even when the mini is offline.

## Read a pull request

Selecting a file prepares its text before moving the reader. If the mini takes a while, the reader shows the destination and a Cancel button. Scrolling manually also cancels the jump. When a patch cannot load, the file offers Retry.

Choose a PR from an enabled repository or paste its GitHub or Mr Review link with ⌘O. The mini must already allow the repository. The window pins one comparison. Refresh deliberately to open newer work. Use **Stack** to visit another member and Back to return. **Plans** opens verified references in the registered plan reader. An ordinary Markdown diff remains available without a registration. Shared links and private drafts from an embedded plan retain the PR and the original registration. The reader rechecks that registration on refresh. If it is retired, recover the saved text in Connection and choose a destination before sending it elsewhere.

On a first visit by number, the app can show the last listed title and branches while the mini prepares the comparison. On return, read the saved comparison while the app checks for changes. If the head moved, choose **Open current comparison** when you are ready to switch. On a first visit to a large PR, the preview shows the first page and an excerpt of the first or linked text patch if available. Wait for the complete file list before marking anything reviewed.

PR descriptions, discussion messages and private answers render Markdown with the same serif type as plans. The PR description opens in full, including while files load. Use **Show less** above a long description to keep just the opening excerpt, then **Full description** to expand it again. A new review starts expanded. **Markdown source** shows the original when formatting changes the text. Web links open in the system browser. Repository-relative links in a PR description or discussion open on GitHub at the reviewed commit. The app shows image descriptions without downloading remote images.

New Markdown files open in **Read**. Use the same serif layout, tables, links and figures as in a plan, even when the PR also includes code. **Changes** opens first for edits, deletions, line-specific focus areas and direct line links. It keeps additions and removals visible. **Source** shows the literal patch so you can check the Markdown syntax. If the mini cannot render a document, choose **Show changes**. Plain text files retain their literal contents.

In **Read**, relative page links open other changed Markdown files at the same comparison. Ordinary links to unchanged files open the pinned GitHub revision. **Changes** formats one line at a time. It preserves link destinations beside their labels so URL-only edits remain visible. Tap a line number for comments, questions or sharing. Shared context has a single number with **Before line** and **After line** actions. VoiceOver announces additions and removals. Differentiate Without Color adds visual markers.

When a Markdown change starts partway through a table, **Changes** recovers the column names from the same side of the pinned comparison. Wide tables show a label beside each value on a narrow screen. Edited alignment markers stay literal. If the reader cannot verify a clipped row, it keeps the source visible.

Added and edited SVGs open in **Preview**. The mini renders the selected file offline and sends a PNG. Choose **Source** to inspect the XML or comment on a line. Deletions, line-specific focus areas and direct links to source lines or threads open in **Source**.

**Plan history** groups newly added, verified revisions behind one disclosure. Expand a revision in the file list or in the diff. Search, direct links and the map still reach the original Git files. Incomplete or edited bundles stay in the ordinary list. A saved overview such as README.md.source opens as a rendered document. When a link points to a page stored in an earlier revision, the file header names that revision and its figures come from its own inventory. An unavailable archived link never falls back to the live draft.

A history disclosure does not count as a file visit. Review decisions remain per file. **Next remaining** prefers visible work before opening remaining history files. Hidden history loads its review rules on demand. Focused files and known critical items remain visible.

Read straight down the unified patch. Text can appear before its fold rules arrive. The reader can fetch the next text patch as you read. Images load on demand. Open **Files** (⌘J) to search or jump. A wide window also offers **Side by side**. Share a file from its header or a source line from its number. A linked comparison can become unavailable when the mini no longer has its objects.

The percentage and blue line under the title show your position in the current file or plan page. Small breaks mark changes in a diff and sections in **Read** or a plan. Moving through a file leaves its review decision untouched.

The segmented map covers the whole review. It sits beside the title or below it in a narrow window. Wider segments mean more changed lines or more plan text. The thicker segment is open and the blue pin follows your place within it. The arrows step between changes or sections, skipping collapsed history. Choose a specific file on the map to open it even inside collapsed history.

Hover or drag to preview a destination. Release to jump to the change or section. Drag away before releasing to cancel. If several destinations share a point, choose one from the list. A patch that hasn’t loaded yet can only preview the file. The reader finds the change when the patch arrives. The title menu lists every file or section and its status.

**Focus only** (⇧⌘F) keeps the author’s marked changes and allows you to reveal context. Unplaced questions remain in **Review focus**.

For a static snapshot, compare both images at the same scale, flip between them or move the overlay divider. Pinch or use the zoom buttons, then drag either enlarged image to pan both. **Fit** restores the original framing. In the overlay, ⌥− and ⌥= adjust the divider. **Pixel difference** compares 16-bit premultiplied sRGB pixels at native size. The reader flags matching translucent pixels because ImageIO can round their colors before comparison. Bright pixels changed, stripes mark areas present on only one side and unchanged pixels are dim. A missing side cannot establish equality. Rotated, animated or oversized images can be unavailable.

## Review criticality

The mini reads inherited \`.mrreview/review.toml\` settings from the comparison’s base. A critical edit has a label and highlight. Regular edits keep their context, skim previews trim context, and unimportant edits fold in place. Focus questions, unavailable inputs and settings changes stay discoverable. Use the filename chevron to close or reopen a file. Its discussion count and any critical warning stay visible. A link to a line opens the file and reveals that line. **Show lines** and **Hide lines** change just the indicated span. **More context** asks the mini for additional unchanged lines. **Show everything** temporarily reveals the comparison. **Turn rules off** drops the classifications in this window.

Open **File options → Change for this PR** for a temporary change across paired devices. **Reset to repository rules** restores the inherited decisions. The app asks before removing critical highlights. Use **Why this rule?** in File options, the information button beside a fold, or the line number’s actions to inspect both sides, then describe a reusable change and copy a request to your agent. The request includes the pinned example. Copying sends nothing. **Preview head rules** compares the base and proposed settings without temporary overrides or changes to the reader.

## Discuss code

Opening an ordinary review leaves the discussion closed. Opening a specific thread or draft brings it into view. Open **Code discussion** (⇧⌘D) for GitHub threads, PR conversation, private drafts and delivery receipts. The discussion opens beside the patch when space permits and in a sheet on the phone. The file menu and original line numbers offer **Comment on GitHub**. For several lines, choose **Start range here**, then the end on the same side. The reader keeps the original source through folds. Replies and new comments autosave privately. A device-only draft must sync before submission.

The discussion keeps the reply editor below the conversation. **Preview this draft** takes a single saved reply to confirmation when no other selection conflicts. Use **All drafts** to manage a group. Opening a preview leaves the reply private.

Select exact draft versions, preview their targets and choose **Submit to GitHub** to publish a comment review. Finish an unrelated pending review on GitHub. After an interruption, inspect **GitHub delivery** and use **Check GitHub**. Continue only the recorded submission after checking its contents. Resolution and reopening are separate GitHub actions. Rendered plans keep their own Git-backed discussions.

**Ask privately** sends the selected excerpt and conversation context to the configured agent. Select words in a private answer to copy them into a new or existing draft. The editor keeps attribution. Only a later explicit GitHub submission shares the edited draft.

## Resume a review

Use **Skip** or **Reviewed** at the bottom of the reader. Both cover the whole current file or page, including hidden material. The bar gives the folded count when known. At accessibility text sizes, open **Review** for the same actions and their full scope. At a PR summary, look for the name of the first file before deciding. Its header must be visible.

Open **Review progress** to mark an entire file or plan page, skip it, reset it, or undo the last decision. The disclosure includes folded and offscreen material. Reading and following links move the blue location marker only. Green shows completed items, diagonal stripes show skips and an orange dot flags returned work. With Differentiate Without Color, a line also runs through completed segments. Vertical stripes mean a decision is waiting for confirmation. A red square flags a decision to check. Discussions and sign-off stay separate.

Mark or skip saves on this device and opens the next remaining item. If only earlier items remain, choose whether to wrap. Use Back to return. Offline, stay where you are if the next item is missing. Decisions waiting for the mini stay separate from confirmed totals. If the mini rejects one, open **Review progress** and choose **Find in current review**. A matching path helps you locate the change. Inspect it before deciding again.

**Resume review** uses the last reliable position on the same version or the first remaining item after a change. For a previously completed file, inspect the change since your decision or open the full current patch. An interrupted file reopens in full if it changes. **Progress and saved positions** lists remaining items, withdrawals, queued work and explicit handoffs from another device.

## Discuss a plan

Every [paired device](../App/README.md#connect-and-check-the-installation) has full owner access. **Connection** shows the server and sync status. Select words in a paragraph and choose **Comment** (⌥⌘M) or **Add guidance**, or use the conversation menu beside a whole block. In a comparison, a removed passage keeps its earlier version. When Markdown formatting prevents an exact match, inspect the highlighted paragraph and explicitly accept it or select again. The original quote stays with the thread.

Open **Discussion and guidance** (⇧⌘D) for the current conversation beside any version. A phone opens the same controls in a sheet. Follow markers or browse the entire series, including resolved threads and items that need placement. **Return to reading** restores folds after a temporary jump. Thread and note links require access to the plan.

Choose **Reply** to start a private draft under the conversation. Opening a thread alone creates no draft. The discussion menu can show the original passage or share a link. Use a message’s menu to promote it to guidance.

**Drafts** shows private versions, pending sends and recent receipts. Drafts autosave. Two devices can keep independent edits of the same draft. Sending both deliberately adds a follow-up. A lost receipt can leave a send waiting even after the Mac has written it. Retry sync before creating another message. Copy anything unsent before forgetting a Mac or resetting the device. If the plan cannot open, choose **Connection → Saved text** under its title to recover draft and pending message text directly from this device.

**Add to batch** leaves work pending until you ask an agent. The owner decides when to resolve a thread and confirms cancellation of outstanding work. Replies keep the version you were reading when you opened the composer, even if you reopen that draft on another device.

**Ask now** requests one read-only Codex reply. [Connect the plan on the Mac](../Tools/Codex.md) and start the service with ACP enabled. The confirmation distinguishes a copy of the linked planning conversation from an explicitly configured fresh session. Check this before sending. Codex receives the passage and recent messages. It can inspect tracked text files, including edits saved in this checkout, and share context with its configured provider. A change to the connection requires fresh permission.

The thread shows the job separately from the save receipt. You can retry a failed answer, withdraw the request or move it between the immediate worker and the batch. Check edits already underway before clearing an interruption warning.

In **Review batch**, choose the requests to handle or select **Publication only**. Inspect the branch, plan, discussion, guidance and covered files. Send the approved batch to the linked Codex conversation from the Mac, or copy the request and paste it into an authorized planning chat. The app confirms copying. Check the conversation for delivery before sending the request again. If the checkout changes, inspect a fresh preview.

**Sign-off and completion** shows separate results from the designated Mac checkout, with the checked scope, time, GitHub links and publication evidence. Refresh reads the latest report from the service. Run the [checkout checks](../Tools/README.md) on the Mac when a fresh check is needed. The owner still grants approval. Offline, reconnect and sync outstanding sends before relying on a result.

**Guidance** holds advice and decisions separately from threads. Choose the scope independently of the marker. Promote a saved message or write a note directly. Compare recorded guidance with current notes when viewing a named revision. Only the owner can adopt a proposed obligation. Including an active note in the next edit pass is a separate action.

## Verification

The continuous PR diff uses one collection section per file. A patch or fold updates the rows for that file. Keep the leading row and its offset within the viewport across self-sizing changes. Manual movement retires pending automatic jumps. Rendered paragraphs and figures have separate block IDs even if they share a source line. UIKit reuses the cells as you scroll, and each line creates its source actions when you open its line number. You can jump to a distant source line without laying out every intervening line.

Run `./test --only MrReviewUITests/PullNavigationPerformanceTests` to measure navigation with the file list pinned. The 240-file case loads patches on demand. The 750-file case starts with patches around the destinations already displayed. Both check that the requested file stays visible across a display refresh. Compare the printed open, scroll and jump times on the same simulator with the same test order. The tests exclude network time. On a Mac, run the [Catalyst navigation probe](../Tools/NavigationProbe/README.md) to catch sustained main-thread stalls with the native menus and sidebar mounted.

Run `./test MrReviewUITests` and `./test --snapshots --only MrReviewUISnapshotTests`. The reader preview shares its fixtures with SnapshotKit. Check scrolling, selection, link handoff and real window behavior separately.

## Starting at Home

Each window starts in the inbox. A saved inbox shows when it was checked while the app refreshes it. Switch to **All reviews** to open quiet plans and pull requests. Home keeps distinct reasons separate, groups ready stack members in parent order and shows saved drafts and device positions. A ready review asks the reader to resume. A reply, draft or handoff opens its own target. Missing versions stay explicit. An embedded plan draft retains its registered checkout when opened from Home.

Set or cancel a reminder from the row menu. The mini checks the exact reason version and previous choice. Copying a batch records only that the request reached the clipboard. It cannot start work or establish delivery. If a checkout retires with unsent plan text on this device, open **Connection → Recovered text**. Copy or discard it there. The app never resends recovered prose. Notifications are optional on each device. New activity can wait until the app refreshes.
