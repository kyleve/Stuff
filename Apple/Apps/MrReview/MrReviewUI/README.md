# MrReviewUI

Use one `ReviewLaunch` per app process, call `start()` at boot and report aggregate foreground activity with `setActive(_:)`. Each `ReviewWindow` hosts the LifecycleKit container, Broadway root and its own navigation. Cold links wait for local restoration and pairing. The library accepts pasted links through the same parser.

The first window creates the icon selection shared by that launch. UIKit owns the installed choice. The app can supply a Dock setting through `ReviewLaunch(icons:)` on Mac. The pairing screen, icon picker and iPhone App Updates page use [the same generated previews](../../../../Tools/README.md). An icon change stays local to this installation.

When SwiftUI reopens a window, its saved value can be missing. The reader and Settings use [ReviewSceneContent](Sources/ReviewSceneContent.swift) with optional window bindings. A new reader gets its own UUID. Settings uses one shared value. If a value disappears while the window is open, the scene restores its last identity so later links still reach the same window. Only the identity goes into window restoration. Review destinations stay in memory.

On Mac, opening a review from another app brings forward the most recently used window showing that destination. A PR number alone requires a fresh comparison check. If the mini cannot verify it, a separate window can offer a dated saved copy. A more specific link also checks the current location and any requested discussion. Closing a thread or scrolling to another file changes which links match.

On iPhone, an external link opens in the current window. Back returns to the previous review. Pasting a link and choosing an original position in Review progress also stay in the current window on Mac. A draft link with a digest opens only those bytes. If that copy is gone, choose **Open Latest Draft** explicitly.

Following a link to a different review keeps that review on its own card. Back returns to the previous card while it’s still open and available. If the mini removes the original checkout, you can keep working on the linked review as long as you still have access to it.

Each window has its own open reviews. Tap the stack in the header for **Open reviews**, or swipe up or down on the header to switch in opening order. Vertical swipes inside a review still scroll. Choose a review again from **Home** or **All reviews** to pick up where you left off, including an open discussion. A link or notification that names a particular passage or thread goes straight there.

The header starts at **Library** and stays in place when you open a review. An underline marks the current card. Tap **Library**, the review, **Discussion** or **Thread** to bring that card forward. Swipe horizontally on the header or from a visible card edge to move between them. The close button closes the rightmost card first. Switching and returning to the library leave cards open. The window keeps their state in memory, and saved drafts and reading progress survive closing a review.

Wide windows show the library, review and discussion together. Narrowing the window hides the library first. **Files** or **Pages and Sections** toggles the navigator when it fits and opens a searchable list when it doesn’t. Choose **Wider column** for long paths. New readers start with the last explicit navigator and diff layout choices on this device. Already open readers keep their own layout.

On Mac, use ⌃⌘1, ⌃⌘2 and ⌃⌘3 for the library, review and open discussion. Use ⌃⌘↑ and ⌃⌘↓ to switch reviews and ⌃⌘W to close the rightmost card.

Home keeps saved reviews available while the mini checks discussions. The **New reviews** section lists newly discovered PRs, newest opened on GitHub first. Opening the full reader on your phone or Mac clears that PR from New across your devices after sync. A failed open leaves it there. The remaining files and discussions determine where it appears next. When Home has no items, you can still open a plan there. The toolbar’s refresh arrow changes to two arrows during longer checks. Tap the warning if a check fails. To see the last check or retry at any time, touch and hold the refresh control or right-click it on Mac and choose **Review Sync…**. Press ⌘R to refresh.

Home shows each PR once. Select its title to open the review. Expand the chevron for individual threads, drafts, reminders and saved positions. Searching a file or excerpt can find the parent even while details are closed. A lone **Continue reviewing** bookmark opens its saved position directly. Plan work stays visible independently because a plan can span several PRs.

For reminders, open the specific item’s context menu or swipe on it. Expand a grouped PR first. Files show their names first and include the folder when names repeat. Search still matches the full path, including the old path of a rename.

On Mac, choose **Mr Review → Settings…** (⌘,) to open or return to the Settings window. On iPhone and iPad, tap the gear for **Settings**. Search by name or task, such as “font” or “unsent drafts”. Search opens the matching page and can highlight an individual control. Choose **Settings → Notifications** to change inbox alerts on this device. The recovered text shortcut opens **Saved Text** even when the Mac is offline.

Choose **Settings → Appearance** to change the app or Dock icon and **Reading Size**. The same four reading sizes are available in a plan, comparison or the PR’s **Review options** menu. The page uses New York for prose and keeps code monospaced. At the default system text size, Standard uses 16-point prose and 12-point code. Smaller uses about 14-point prose and 10-point code. Reading Size also scales the filename above each diff, code blocks and line numbers in both diff layouts. Dynamic Type controls the font sizes of card titles, section headings, review subjects and thread previews. Reading Size leaves those fonts alone. Selecting a phrase still attaches to the original Markdown.

Use **Pages and Sections** to search across the plan or jump to a heading on the current page. Links to included pages, headings and text supplements open within the plan. In a comparison, each passage follows links using its own revision. HTTPS links open in the system browser. Missing targets and unsupported blocks offer an explanation or source fallback. Selectable prose retains Markdown run positions so a comment can point back to the original bytes. Agents still edit the plan in Markdown. Interface copy is currently English.

When the mini is unreachable, a notice floats above the bottom controls. The last line of a file or page can scroll above both. Tap the message to check the saved copy, pending progress and connection help. **Retry** refreshes the library and checks the comparison you opened. It can sync private work already in the queue. Submitting a GitHub review still needs your confirmation.

**Copy Review Link** briefly uses the same space. After a manual decision syncs, **Undo** appears there when the mini can verify that exact decision is still available to undo. Scrolling past files leaves that space clear. If the connection is still down after a confirmation disappears, the notice returns.

To pair, copy the address from the host Mac, check it against Terminal and edit the suggested device name if needed. Paste all six digits into the code field. The boxes become a single secure field while you edit. Choose **Pair as Owner** to connect. A pending review link opens after pairing succeeds. **Where do I find the code?** explains both connection routes and how to check an interrupted attempt.

Open **Settings → App Updates** on iPhone or iPad to check or browse builds inside Mr Review. On Mac, **Check for Updates…** opens Sparkle. During pairing, the **More options** menu offers updates, pairing help and About. Updates are also available during launch recovery.

**Settings → Storage** shows how much space review files occupy on this device. Change **Download limit** to keep more for offline reading or free up space. **Clear Downloads** removes cached reviews, patches and figures. Unsent drafts, pending actions, recovered text, Home, progress and pairing stay on this device. Reconnect to download synced drafts again. Open reviews can remain visible, and ongoing downloads can add files again. Use **Refresh Usage** to check the latest figures. The database can reuse cleared space without shrinking immediately.

Choose **Preview Storage Report…** to inspect the destination, app build, sizes and record counts. **Send Report** sends that sample once to your paired Mac. The mini keeps the latest report per device. It contains no review titles, paths or text.

**Settings → Data & Recovery → Reset Review Data** keeps pairing. After a reset, check **Settings → Saved Text → Recovered text** against each destination before sending anything again. If the mini is unavailable, copies remain readable while reconnection waits. **Settings → Connection → Forget Mac** removes this connection. Revoke the device separately on the mini.

The clock menu opens **Versions and Change Notes**. Step through named revisions with ⌥⌘← or ⌥⌘→, choose an earlier comparison base, toggle changes or return to **Latest Draft**. Tap a comparison title to read both explanations. Copying a review link preserves the page, section and selected endpoints. A newer draft offers an explicit refresh while the displayed comparison stays pinned. Included text supplements open in a source sheet when the service supplies their text.

Expand **Changed inputs** in a version’s notes to see which paths changed against each parent. **Jump to Change** moves between edits in the comparison. If two revisions share a parent, the version list marks them as siblings. You can compare them in either direction. Before reconciliation, stepping follows only unambiguous edges. A damaged history keeps verified revisions available by explicit selection and disables stepping.

Focus questions use the same type and spacing as the reader. In a PR’s **Review focus** list, choose the file and line to jump to the change. Links in the question open independently. In a plan, the question uses its original page for relative links. If the original paragraph no longer matches the saved question, the reader keeps the saved wording as plain text.

The focus list includes unplaced questions. **Focus Only** keeps marked blocks and their ancestor headings. Open an individual gap to restore context. The toolbar changes to **Show Full Plan** while filtering. Keyboard shortcuts include ⌘O for a pasted link, ⌘R to refresh the library, ⇧⌘F for the filter, ⇧⌘J for the focus list and ⌥⌘↑ or ⌥⌘↓ to step between marks.

## Watch a protocol

In a pull request, open **Files** and choose the model under **Folder views**, or choose **Visualize file** in the changed file’s header. The mini uses the viewer mappings in the PR’s base configuration. On an older PR such as #263, open **Review options → Preview head rules → Enable protocol views for this PR** to add a temporary mapping.

Choose **Before**, **Compare** or **After**, then select a map node or use the native protocol and case lists. **Inspect source** opens text at its pinned revision. A changed file also offers **Open in diff** for the ordinary review actions. **Back to diff** preserves the reading position. The **Watch a recorded run** menu appears when the mini has matched evidence. Play or step through a run, inspect its changed values, and share the selected state. Open the recorded results to see the case, checker and counts behind it.

The map runs the app’s packaged D3 Selection and Dagre scripts in a dedicated WebKit content world. The package copies `ProtocolAssets` into the MrReviewUI resource bundle. Its inventory pins each script digest and includes the D3 Selection, Dagre and Graphlib notices shown in About. The native lists and source remain available when the map cannot load.

## Review from the keyboard

On Mac, use **Review → Focus Reader** (⌃⌘L), then J or K to move between changes. ⇧⌘↓ and ⇧⌘↑ do the same thing. In a patch, each hunk is a stop and each image has one stop. In a plan, move by section, including when comparing revisions. Use ⌘J to search Files or Pages. Typing and selecting text keep their native keys.

The Review menu includes thread navigation, drafting a reply and closing the discussion. Use ⌃⌘M to mark, ⌃⌘S to skip, ⌃⌘N for the next remaining item and ⌃⌘Z to undo a review decision. Ordinary ⌘Z stays with the editor. The same actions are available through the reader, discussion and progress controls.

Open **Settings → About** or choose **About Mr Review** during pairing or from the Mac app menu. The app shows its build, required API, update action and bundled license notices even when the mini is offline.

## Read a pull request

Code appears immediately in the reader. When available, syntax colors follow in place in unified and side-by-side changes, previews and **Since my last decision**. Red and green still mean removed and added. Tag a fenced example with a language such as `swift` or `python` to get the same colors in a plan, PR description or discussion. The app sends the example to the paired mini for coloring. The app skips highlighting in draft previews. If an older saved Markdown patch starts in the middle of a code block, use **Source** or **More context** to see code that was previously treated as prose. Unsupported languages, including TLA+ and PlusCal, keep their existing presentation.

Selecting a file prepares its text before moving the reader. If the mini takes a while, the reader shows the destination and a Cancel button. Scrolling manually also cancels the jump. When a patch cannot load, the file offers Retry.

Choose a PR from an enabled repository or paste its GitHub or Mr Review link with ⌘O. The mini must already allow the repository. The window pins one comparison. Refresh deliberately to open newer work. Use **Stack** to visit another member and Back to return. Each member keeps its own card and reading position in **Open reviews**.

**Plans** opens verified references in the registered plan reader. An ordinary Markdown diff remains available without a registration. Shared links and private drafts from an embedded plan retain the PR and the original registration. The reader rechecks that registration on refresh. If the connection drops or the mini is temporarily busy, leave the card open and refresh when it’s available. Once the same registration is verified, you can retry any failed save. If the registration is retired, recover the last saved draft in **Settings → Saved Text** and choose a destination before sending it elsewhere.

On a first visit by number, the app can show the last listed title and branches while the mini prepares the comparison. On return, read the saved comparison while the app checks for changes. A verified push or base change adds **New version** to the header. Tap it to see which files changed, including the one you’re reading and files you previously reviewed. **Keep reading** leaves this version open. **Open latest** checks the PR again and returns to the same line when the file is unchanged. If the file changed, start at its header. If the file disappeared or the match is ambiguous, start at the PR description. On a first visit to a large PR, the preview shows the first page and an excerpt of the first or linked text patch if available. Wait for the complete file list before marking anything reviewed.

A title or description edit refreshes the text and focus areas in place. Mr Review waits for an open discussion, unsaved comment or viewer to finish before changing its version. A link to an exact comparison keeps its original description until you choose **Open latest**.

The byline above a PR title shows the type and scope from Home. **Review options** includes the time the comparison opened. PR descriptions and selectable private answers use the same serif type as plans. Discussion messages use the system sans serif for conversational text and keep Markdown links, emphasis and code. Headings inside a PR description sit below the PR title. The description opens in full, including while files load. Use **Show less** above a long description to keep just the opening excerpt, then **Full description** to expand it again. A new review starts expanded. **Markdown source** shows the original when formatting changes the text. Web links open in the system browser. Repository-relative links in a PR description or discussion open on GitHub at the reviewed commit. PR descriptions show image descriptions without downloading remote images.

New Markdown files open in **Read**. Use the same serif layout, tables, links and figures as in a plan, even when the PR also includes code. **Changes** opens first for edits, deletions, line-specific focus areas and direct line links. It keeps additions and removals visible. **Source** shows the literal patch so you can check the Markdown syntax. If the mini cannot render a document, choose **Show changes**. Plain text files retain their literal contents.

In **Read**, relative page links open other changed Markdown files at the same comparison. Ordinary links to unchanged files open the pinned GitHub revision. The reading column stays centered at up to 600 points. Prose wraps to fit, while intentional breaks and code keep their line endings.

In a unified Markdown diff, **Changes** joins wrapped lines within the same addition, removal or stretch of context. It preserves link destinations beside their labels so URL-only edits remain visible. Split view keeps the original lines aligned. Tap a line number or range to choose the exact source line for a comment, question or shared link. Shared context has a single number with **Before line** and **After line** actions. VoiceOver announces additions and removals. Differentiate Without Color adds visual markers.

When a Markdown change starts partway through a table, **Changes** recovers the column names from the same side of the pinned comparison. Wide tables show a label beside each value on a narrow screen. Edited alignment markers stay literal. If the reader cannot verify a clipped row, it keeps the source visible.

Added and edited SVGs open in **Preview**. The mini renders the selected file offline and sends a PNG. Choose **Source** to inspect the XML or comment on a line. Deletions, line-specific focus areas and direct links to source lines or threads open in **Source**.

**Plan history** groups newly added, verified revisions behind one disclosure. Expand a revision in the file list or in the diff. Search, direct links and the map still reach the original Git files. Incomplete or edited bundles stay in the ordinary list. A saved overview such as README.md.source opens as a rendered document. When a link points to a page stored in an earlier revision, the file header names that revision and its figures come from its own inventory. An unavailable archived link never falls back to the live draft.

A history disclosure does not count as a file visit. Review decisions remain per file. **Next remaining** prefers visible work before opening remaining history files. Hidden history loads its review rules on demand. Focused files and known critical items remain visible.

Read straight down the unified patch. Text can appear before its fold rules arrive. The reader can fetch the next text patch as you read. Images load on demand. Open **Files** (⌘J) to search or jump. A wide window also offers **Side by side**. Share a file from its header or a source line from its number. A linked comparison can become unavailable when the mini no longer has its objects.

**Files** follows the diff order. Expand a folder to see its files and line counts. In reviews with more than 100 files, only the first file’s path starts open. Search matches both sides of a rename and temporarily reveals matches inside closed folders. Clearing the search restores your folders.

Choose **Rail** at the top of **Files** to keep a 64-point navigator beside the diff, including on a phone when space permits. **Tree** restores the names. Both views share the selected file and open folders. In the rail, blue guides trace the current path. Longer bars mean more changed lines, with green for additions and red for deletions. The square root scale keeps small edits visible next to large rewrites. Hover or hold a row to see the full path, counts and review status. Tap a file to open it or a folder to expand or collapse it.

Purple targets or dots mark review focus. Amber diamonds indicate critical changes. The eye indicates **Skim** and the compressed lines indicate **Unimportant**. Closed folders summarize the focus and known critical changes inside them. The mini evaluates file rules on demand, so a file without a diamond may still turn out to be critical when opened.

The blue fill in the expanded segment shows your position in the current file or plan page. Select the title above it to see the percentage and jump to another file or section. Small breaks mark changes in a diff and sections in **Read** or a plan.

In a pull request, scroll down from the start of a loaded file. When the last row passes above the top of the screen, Mr Review marks the file reviewed and keeps your place. To turn this off on this device, open **Review progress** and clear **Mark files reviewed as I scroll**.

Jumping to a file, scrolling to the top, dragging the scrollbar and fast flings leave decisions alone. The reader also leaves files with folded changes, missing content or failed loads alone, and pauses automatic marks in **Focus only**. Open the latest comparison to make decisions on a historical file. Use **Reviewed** when there isn’t room to scroll past the end, including at the bottom of the review. Standalone plan pages still use manual decisions.

When a PR has a description, the first segment tracks your scroll through the introduction. Choose **PR description** in the title menu to return to the top, or drag within that segment to jump partway through. The first file still starts at **File 1**. Reading the description leaves file decisions unchanged.

The current segment expands to at least 50 points when space permits. Other files have at least 5 points of visible width with a 1-point gap. The map divides extra space by lines added and deleted, including when you zoom. Drag along the full height of the strip to preview a narrow file and release to open it. When a file has several markers, they stack above it if they won’t fit side by side. The PR description has its own segment and does not count toward changed lines. The arrows step between changes or sections, skipping collapsed history. Choose a specific file on the map to open it even inside collapsed history.

On a crowded **Review map**, adjacent files share a segment. Its green fill shows how much of the group you have reviewed. Focus and critical markers on the map point to remaining work. Tap the group to see a smaller range in place, or choose **Zoom here** to see files around your current position. Zooming leaves the document still. Repeat until you can select an individual file. **All files** restores the overview. The description and current file each keep a separate segment in the overview.

Hover or drag to preview a destination. Release to jump to the change or section. Drag away before releasing to cancel. The map aligns its segments, change ticks and position marker with display pixels. If several destinations share a pixel, choose one from the list. A patch that hasn’t loaded yet can only preview the file. The reader finds the change when the patch arrives. The title menu lists every file or section and its status.

**Focus only** (⇧⌘F) keeps the author’s marked changes and allows you to reveal context. Unplaced questions remain in **Review focus**.

For a static snapshot, compare both images at the same scale, flip between them or move the overlay divider. Pinch or use the zoom buttons, then drag either enlarged image to pan both. **Fit** restores the original framing. In the overlay, ⌥− and ⌥= adjust the divider. **Pixel difference** compares 16-bit premultiplied sRGB pixels at native size. The reader flags matching translucent pixels because ImageIO can round their colors before comparison. Bright pixels changed, stripes mark areas present on only one side and unchanged pixels are dim. A missing side cannot establish equality. Rotated, animated or oversized images can be unavailable.

## Review criticality

The mini reads inherited `.mrreview/review.toml` settings from the comparison’s base. A critical edit has a label and highlight. Regular edits keep their context, skim previews trim context, and unimportant edits fold in place. Focus questions, unavailable inputs and settings changes stay discoverable. Use the filename chevron to close or reopen a file. Its discussion count and any critical warning stay visible. A link to a line opens the file and reveals that line. **Show lines** and **Hide lines** change just the indicated span. **More context** asks the mini for additional unchanged lines. **Show everything** temporarily reveals the comparison. **Turn rules off** drops the classifications in this window.

Open **File options → Change for this PR** for a temporary change across paired devices. **Reset to repository rules** restores the inherited decisions. The app asks before removing critical highlights. Use **Why this rule?** in File options, the information button beside a fold, or the line number’s actions to inspect both sides, then describe a reusable change and copy a request to your agent. The request includes the pinned example. Copying sends nothing. **Preview head rules** compares the base and proposed settings without temporary overrides or changes to the reader.

## Discuss code

Opening a new review leaves the discussion closed. Returning to an open review restores its last card. Opening a specific thread or draft brings it into view. Open **Code discussion** (⇧⌘D) for GitHub threads, PR conversation, private drafts and delivery receipts. The discussion card opens beside the patch when space permits and in front on the phone.

**Open threads** shows the latest activity first. Search by file, author or text to include replies and resolved conversations. **On the PR** keeps general comments, review summaries and decisions together. Inline messages appear once in their thread. Expand **Resolved** to browse closed conversations.

Select a conversation to open its **Thread** card. Wide windows keep the list beside the thread. Swipe back to bring the list forward or choose **Back** to close the thread. Your search, reading position and draft selection stay with this review. Expand **Private drafts** to resume edits or select drafts for submission. Open **Discussion options → Delivery history** for receipts and GitHub actions.

Discussion and Thread render common HTML formatting inside GitHub Markdown. Tap a screenshot to zoom or its caption to open the link. Visible cards can fetch static PNG, JPEG and WebP images from supported GitHub media and attachment URLs without credentials. Other images stay as links or descriptions, including in the diff. **Show source** reveals the original markup.

Read GitHub threads under the first line of their range or below the file header. The label identifies the side and range, including in a side-by-side diff. In formatted Markdown the conversation follows its paragraph or block. Open threads show all replies. Select a heading to expand a resolved thread or collapse a long conversation. Expand a fold to see its comments. Threads without a reliable position stay in **Code discussion**.

Choose **Reply** under a thread or **Comment on GitHub** from a file menu or line number. For several lines, choose **Start range here**, then the end on the same side. **Save draft** keeps the text privately and shows it in the diff. **Cancel** drops only the edits since the last save. A device-only draft must sync before submission.

If the Mac declines a draft, open **All drafts**. For a reply saved with an old location, choose **Edit reply** and check the thread. When Mr Review can verify the same thread and file, **Save draft** lets you keep the text unchanged. If the location is unavailable, copy your text before choosing **Discard draft**. For a renamed file, start a new comment on the file or the new side.

Unsaved text stays in memory while you switch cards. Return through **Code discussion** to continue editing. Save or cancel before closing a review or switching comparisons. Save before quitting the app or closing its window. If saving fails, **Retry save** repeats the same version. Save any newer edits separately.

Select the file link to jump to the code. Tap the info button beside the source to inspect the original code. The discussion keeps the reply editor below the conversation. **Preview this draft** takes a single saved reply to confirmation when no other selection conflicts. Use **All drafts** to manage a group. Tap the circle by a draft’s source to include it, then choose **Preview selected**. The draft menu holds **Discard draft**. Opening a preview leaves the reply private.

Select exact draft versions, preview their targets and choose **Submit to GitHub** to publish a comment review. Finish an unrelated pending review on GitHub. After an interruption, inspect **GitHub delivery** and use **Check GitHub**. Continue only the recorded submission after checking its contents. Use the thread’s menu to resolve or reopen it on GitHub. Both actions ask for confirmation. Rendered plans keep their own Git-backed discussions.

**Ask privately** sends the selected excerpt and conversation context to the configured agent. If the linked conversation changes while you type, choose the destination again before sending. Follow-ups stay with the original conversation. If you edit a question or leave it while sending, the answer stays in the discussion history.

Select words in a private answer to copy them into a new or existing draft. The editor keeps attribution. Only a later explicit GitHub submission shares the edited draft.

## Resume a review

Use **Skip** or **Reviewed** in the floating bar at the bottom of the reader. Both cover the whole current file or page, including hidden material. The bar gives the folded count when known. In narrow windows or at accessibility text sizes, open **Review** for the same actions and their full scope. At a PR summary, look for the name of the first file before deciding. Its header must be visible.

Open **Review progress** to mark an entire file or plan page, skip it, reset it, or undo the last decision. The disclosure includes folded and offscreen material. Use **Undo last decision** after a mark syncs, or **Mark unreviewed** to put a file back in the queue. Green shows completed items, diagonal stripes show skips and an orange dot flags returned work. With Differentiate Without Color, a line also runs through completed segments. Vertical stripes mean a decision is waiting for confirmation. A red square flags a decision to check. Discussions and sign-off stay separate.

Choosing **Reviewed** or **Skip** saves on this device and opens the next remaining item. If only earlier items remain, choose whether to wrap. Use Back to return. Offline, stay where you are if the next item is missing. Decisions waiting for the mini stay separate from confirmed totals. If the mini rejects one, open **Review progress** and choose **Find in current review**. A matching path helps you locate the change. Inspect it before deciding again.

**Resume review** uses the last reliable position on the same version or the first remaining item after a change. Scrolling or choosing another location while the PR refreshes cancels the pending jump. For a previously completed file, inspect the change since your decision or open the full current patch. An interrupted file reopens in full if it changes. **Progress and saved positions** lists remaining items, withdrawals, queued work and explicit handoffs from another device.

## Discuss a plan

Every [paired device](../App/README.md#connect-and-check-the-installation) has full owner access. **Settings → Connection** shows the server and sync status. Select words in a paragraph and choose **Comment** (⌥⌘M) or **Add guidance**, or use the conversation menu beside a whole block. In a comparison, a removed passage keeps its earlier version. When Markdown formatting prevents an exact match, inspect the highlighted paragraph and explicitly accept it or select again. The original quote stays with the thread.

Open **Discussion and guidance** (⇧⌘D) for the current conversation beside any version. On a phone, choose **Show passage** to bring the source in front and keep the discussion open. Follow markers or browse the entire series, including resolved threads and items that need placement. **Return to reading** restores folds after a temporary jump. Thread and note links require access to the plan.

Choose **Write a reply** to start a private draft under the conversation. Opening a thread alone creates no draft. The discussion menu can show the original passage or share a link. Use a message’s menu to promote it to guidance.

**Drafts** shows private versions and pending sends. Recent receipts appear newest first. Only a send the mini definitively refused can be returned to drafts or discarded. Drafts autosave. Two devices can keep independent edits of the same draft. Sending both deliberately adds a follow-up. A lost receipt can leave a send waiting even after the Mac has written it. Retry sync before creating another message. Copy anything unsent before forgetting a Mac or resetting the device. If the plan cannot open, open **Settings → Saved Text** and expand the draft under its plan title to recover draft and pending message text directly from this device.

A pending or failed save stays with its review when you switch cards. Back and Close return you to the editor before removing its review. If saving fails, **Retry save** keeps your text. **Discard unsaved changes** drops only the failed edit and leaves any earlier saved copy in Drafts. Once a draft is saved on this device, you can close the review without waiting for the mini.

**Add to batch** leaves work pending until you ask an agent. The owner decides when to resolve a thread and confirms cancellation of outstanding work. Replies keep the version you were reading when you opened the composer, even if you reopen that draft on another device.

**Ask now** requests one read-only Codex reply. [Connect the plan on the Mac](../Tools/Codex.md) and start the service with ACP enabled. The confirmation distinguishes a copy of the linked planning conversation from an explicitly configured fresh session. Check this before sending. Codex receives the passage and recent messages. It can inspect tracked text files, including edits saved in this checkout, and share context with its configured provider. A change to the connection requires fresh permission.

The thread shows the job separately from the save receipt. You can retry a failed answer, withdraw the request or move it between the immediate worker and the batch. Check edits already underway before clearing an interruption warning.

In **Review batch**, choose the requests to handle or select **Publication only**. Inspect the branch, plan, discussion, guidance and covered files. Send the approved batch to the linked Codex conversation from the Mac, or copy the request and paste it into an authorized planning chat. The app confirms copying. Check the conversation for delivery before sending the request again. If the checkout changes, inspect a fresh preview.

**Sign-off and completion** shows separate results from the designated Mac checkout, with the checked scope, time, GitHub links and publication evidence. Refresh reads the latest report from the service. Run the [checkout checks](../Tools/README.md) on the Mac when a fresh check is needed. The owner still grants approval. Offline, reconnect and sync outstanding sends before relying on a result.

**Guidance** holds advice and decisions separately from threads. Choose the scope independently of the marker. Promote a saved message or write a note directly. Compare recorded guidance with current notes when viewing a named revision. Only the owner can adopt a proposed obligation. Including an active note in the next edit pass is a separate action.

## Inspect a failed test offline

In a Debug build, open **Settings → Test recordings** and choose **Open recording…** (⌘O). Select a local JSON recording from the [two-device tests](../Tools/README.md#replay-a-failed-example). A saved pairing works while the mini is unreachable. This developer page uses literal English labels for the test vocabulary. It reads at most 256 KiB plus one byte to detect an oversized file. It releases file access after validation and keeps the timeline in memory until you close it.

Use Space to play or pause, ⌥← and ⌥→ to step, or drag the slider. The operation menu follows a single send across devices. Two sends can share a draft and version. Step numbers always match the text report, even when filtered. Clock readings belong to individual devices.

**First failure** (⌥⌘F) shows the earliest failure, even if a later refresh repaired the visible state. Playback stops at the recording limit. If the failure occurred later, only its saved summary is available. **Close recording** (⇧⌘W) clears the selection and lets you open another file.

The viewer only displays recorded observations. It cannot run a test, write to a review or contact the service. For model checker results, open the protocol viewer in the pull request.

## Verification

The continuous PR diff uses one collection section per file. A patch or fold updates the rows for that file. Keep the leading row and its offset within the viewport across self-sizing changes. Manual movement retires pending automatic jumps. Rendered paragraphs and figures have separate block IDs even if they share a source line. UIKit reuses the cells as you scroll, and each line creates its source actions when you open its line number. You can jump to a distant source line without laying out every intervening line.

Run `./test --only MrReviewUITests/PullNavigationPerformanceTests` to measure navigation with the file list pinned. The 240-file case loads patches on demand. The 750-file case starts with patches around the destinations already displayed. Both check that the requested file stays visible across a display refresh. Compare the printed open, scroll and jump times on the same simulator with the same test order. The tests exclude network time. On a Mac, run the [Catalyst navigation probe](../Tools/NavigationProbe/README.md) to catch sustained main-thread stalls with the native menus and sidebar mounted.

Run `./test MrReviewUITests` and `./test --snapshots --only MrReviewUISnapshotTests`. The reader preview shares its fixtures with SnapshotKit. Check scrolling, selection, link handoff and real window behavior separately.

On the open iPhone Duo in portrait, the Library path and review controls share the row with the clock when every breadcrumb and action can fit. The review card keeps its full width. Open a discussion and a thread, then rotate or fold the device. Check that the path stays clear of system indicators and the editor keeps its draft.

On the iPhone Duo outer screen, check both orientations in the native simulator. Home should put its actions and tabs along the system toolbar edge. Open a PR and a discussion, then return to the file. Check that the toolbar stays clear of the camera and the draft controls stay inside the safe area. A narrow snapshot covers the text and counts, but only the system places the vertical toolbar.

## Starting at Home

Each window starts on **Home**. The library is centered until you open a review. Use the **All reviews** tab to find quiet plans and pull requests. In wide windows the library moves beside the reader and keeps both tabs available. The lists share a search. The Library card remembers the list you opened the review from. Home keeps distinct reasons separate, groups ready stack members in parent order and shows saved drafts and device positions. A ready review asks the reader to resume. A reply, draft or handoff opens its own target. Missing versions stay explicit. An embedded plan draft retains its registered checkout when opened from Home.

The title opens the review. A conventional prefix such as `fix(Network):` moves to the byline. Search also matches the original title, type, scope, displayed category and focus previews. The change count follows the PR details and moves below them in a narrow column. Select it for a breakdown by category. The signed counts without a category label show app code. If there is no app code, the row names the category with the most added and deleted lines, using file count to break ties. Saved plan history comes last. When the row shows **Total**, only the overall GitHub counts are available. In the breakdown, plus and minus signs distinguish added and deleted lines. A dash marks a binary-only category. The **Snapshots** row groups the images, and the note underneath separates changed, added and removed snapshots.

**Stack 2 of 3** opens the ordered list of related PRs. Select a member to switch reviews. **Review focus** previews up to eight authored reasons, with the full count even if the preview is shorter. Open the review to follow the highlighted files or passages. Inspecting a sheet preserves your current selection. A plan in **All reviews** also shows its page count and any known revisions and open threads.

Set or cancel a reminder from the row menu. The mini checks the exact reason version and previous choice. Copying a batch records only that the request reached the clipboard. It cannot start work or establish delivery. If a checkout retires with unsent plan text on this device, open **Settings → Saved Text → Recovered text**. Copy or discard it there. The app never resends recovered prose. Notifications are optional on each device. New activity can wait until the app refreshes.
