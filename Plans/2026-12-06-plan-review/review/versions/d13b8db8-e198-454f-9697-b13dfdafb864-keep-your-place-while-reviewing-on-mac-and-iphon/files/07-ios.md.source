# 07 — Keep your place while reviewing on Mac and iPhone

- **Status** draft · The owner chose the interactions. Implementation awaits the [phone trial](05a-phone.md) and a separate request.
- **Before this** [06](06-api.md) upgrades the installed apps. [05a](05a-phone.md) tests the installed reader as you switch devices away from home.
- **After this** [08](08-visualizations.md) builds specialized viewers on the finished review surfaces.

Imagine working through #714. You have a reply half written beside a change in `ReviewSession.swift`. A chat link arrives for another file. Open it, check the change and close that window. Your original line and reply are still together. Finish the file and the reader takes you straight to the next one.

Today the Mac keeps the inbox in the sidebar, opens Files in a sheet and sends a link to the window that receives it. This phase changes those interactions in the existing Catalyst and iOS app. Git, agent work and publication stay on the mini.

The owner chose the [devices](README.md#later-decisions) and [review interactions](README.md#moving-through-a-review). The same rule applies to a file and a plan page. Save the mark on this device, move immediately and let the upload finish independently.

## Review focus

- [Moving offline](#when-to-move). Can you tell which decisions the mini has confirmed and find a rejected one without losing a new reply?
- [Reaching the end](#move-after-a-decision). Is it clear where you will land if the remaining work is folded, offline or earlier in the review?
- [Matching a window](#open-a-review-from-chat). Can you open a general PR link and then a specific thread link without displacing a draft?

## Keep the diff in view

![Two illustrative Mac windows at the same scale. The wide one shows Inbox, this review’s files and plans, the diff and a thread. The narrower one hides Inbox and keeps the same line and unfinished reply.](illustrations/mac-navigation.svg)

On a wide Mac, keep the inbox visible. Selecting a review fills a second column with that review’s destinations. In a PR, show its associated plans and searchable files in patch order, with progress and a clear current file. In a standalone plan, show its pages and headings. A registered plan still opens in the shared reader. Keep the raw patch available separately. The compact progress strip stays with the reader.

Open a discussion alongside the selected passage or line. Let the owner close either navigation column or the discussion independently. Keep the diff legible as the available width changes, including side by side, larger text and long paths.

1. Hide the inbox first. Keep a toolbar route back to the same inbox row, search and scroll position.
2. If the file list no longer fits, offer the same destinations through **Files** or the plan navigator. Keep the discussion beside the source while possible.
3. At compact widths use native push navigation and a discussion sheet. On iPhone start here. Dismiss the sheet to return to the exact passage. Preserve the draft, selection and keyboard focus through a resize or rotation.

Restore automatically hidden columns when there is room. Respect a column the reviewer explicitly closed. Proposed defaults keep preferred widths, visibility and diff layout on this device. Each open window keeps its own presentation. Reusable content rules remain in [`.mrreview`](README.md#where-settings-live).

Use native split navigation, toolbars and the system inspector with [Liquid Glass](README.md#native-navigation-and-liquid-glass). The drawing illustrates space allocation. Let the platform place and style controls. Use Broadway for content. Keep the full continuous diff and file order as the navigator follows scrolling. Changing the highlighted row must never jump the reader.

## Open a review from chat

On Mac, an external link brings forward a window already showing the exact target. Otherwise open a new review window. If two windows match, prefer the most recently used one. Opening the app cold for a link needs just one destination window. An ordinary fresh launch still starts at Home.

| Link and current window | Expected result |
| --- | --- |
| The requested comparison, line and thread, with an unfinished reply | Bring that window forward. Keep the draft, selection and insertion point. |
| A link naming only the PR, with the verified current comparison already open halfway down | Bring that window forward at its current position. |
| A link naming only the PR, with only an older comparison open or no way to verify the current version | Open a new window. If offline, offer a dated cached copy when available. Keep the original window untouched. |
| A specific link to another file, another side of the patch or a different head | Open a separate window at the requested target. Leave the original where it is. |
| A specific link whose original window has since moved away from the target | Use its current location when matching. Opening the old link must leave that window alone. |
| No authorized copy of the linked version | Explain the missing target. Offer an explicit way to open available work. Never quietly substitute the latest version. |

Resolve the link under the active pairing. Compare the registration and review, the requested revision or comparison, and every location specified by the link. A thread must actually be visible to match a thread link. Recheck a moving latest draft before reuse. An exact pinned target can still match offline when the saved authorized copy verifies it.

Combine repeated opens for the same pending target. If resolution finishes after the user has moved, leave their new selection alone. Test a general PR link with a fresh match, a stale head and a disconnected mini. Then open a specific thread in that PR and verify its placement.

On iPhone, navigate in the current scene and preserve the route back. Keep deliberate in-app jumps, pasted links and notification routing in their existing flows. Some in-app actions, such as opening an original position from Review progress, currently follow the same URL scheme as chat. Route them directly within their scene so their origin is unambiguous. A shared bookmark only moves a reader when selected. Preserve unsent text on every path.

Complete the [handoff](README.md#open-the-change-from-chat) on both platforms. Test the scheme registered in 01 through the actual installed app and chat client. These illustrative links open a plan comparison with a thread and a GitHub pull request respectively.

```text
mrreview://plan/r7/p2?revision=002&from=001&thread=t7
mrreview://pr/kyleve/Stuff/665
```

The plan route works before any PR exists. Here `r7` abbreviates a service-bound review ID and `p2` identifies a page. The PR route names a GitHub repository and number. Resolve it only within the paired service’s authorized reviews. For a pinned comparison or private PR context include a service binding such as `?review=r7` alongside the exact target. Reject a binding from a different service, even for the same repository and PR.

Treat [custom scheme](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app) input as untrusted. Other apps can claim a scheme. Exclude secrets, private text, filesystem paths and arbitrary server addresses. Opening a link can only navigate. Restore its destination after pairing or reconnection, verify the expected digest for a draft and explain unavailable targets.

When chat suppresses the scheme, use **Paste review link** in Mr Review with the same validation. Keep the commit-pinned Git link for published material or the labeled originating-Mac file fallback for unpublished work. Give startup instructions for the service on the mini and reconnection steps for the laptop or phone. Before registration, give the source fallback and setup steps. After reset, explain an unavailable binding and let the owner reopen the review from the library. A mini-only file path cannot open an unpublished draft on the laptop or phone. Never publish to make a link work.

Test cold launch, an active scene with unsent text, two rapid taps, malformed input, an absent app and a retired checkout. Verify the actual destination and fallback in each environment. A late load must never replace the current selection.

On both platforms, also follow a `mrreview://` link into a code-only PR. Pin the comparison and original path, side, line range and optional thread. Fold the range, push a newer head and open the old link. Reveal the precise original target or explain why it is unavailable. Preserve drafts and check authorization independently of any associated plan.

## Review from the keyboard

Use the Mac menu bar to expose the same commands as the visible controls. Keep shortcuts discoverable alongside the actions. Route them to the focused window.

| Intent | Behavior |
| --- | --- |
| Read the next or previous change | J moves forward and K moves back when the reading surface has focus. Step by changed hunk in a diff, by standalone item for an image and by section in a plan. Keep ⇧⌘↓ and ⇧⌘↑. Neither direction marks work. |
| Choose a file or page | Focus the navigator or show its compact equivalent. Keep ⌘J for Files in a PR. Return focus to the selected content after a jump. |
| Inspect and reply | Reach the discussion, move between threads, compose and return to the source with the keyboard. Keep explicit confirmation for GitHub submission. |
| Decide a whole file or page | Expose Mark reviewed, Skip, Next remaining and Undo through native commands. Show the scope and folded count before a decision. Disable unavailable actions consistently. |

Plain keys belong to the focused reader only. Leave search, text selection commands, editable controls, sheets, accessibility navigation and input composition alone. Typing “jk” into a reply must insert both letters and leave the diff still. In an editor, Undo edits text. Test the modified arrow keys there too. Give every shortcut a visible alternative.

The [current PR map](../../MrReview/MrReviewUI/Sources/PullReader.swift) has one stop per file. Add the [change stops from 04a](04a-pr-reader.md#find-your-place) for keyboard and visible Previous and Next actions. In a file with two hunks, J at the first reaches the second. K returns. Both share one file segment and one decision. Use the pinned patch already loaded. If a jump needs more data, load that destination on demand and preserve the current position on failure or cancellation.

## Move after a decision

**Mark reviewed** and **Skip** advance automatically on Mac and iPhone. A decision covers one whole file or one rendered Markdown page, including its figures. Preserve the [folded count and eligibility checks](04d-incremental-review.md#finish-a-file). Keep precise navigation independent of decisions.

Before leaving, preserve any unfinished reply beside its original target. If saving the draft fails, stay and explain. Never submit a reply as part of moving. In a plan, marking a page from the middle of a section opens the next remaining page. Back returns to that section.

Suppose A remains unread, B is current, C is reviewed and D remains unread. Mark B and open D. Skip D and offer to wrap to A, following the existing **Next remaining** rule. Declining leaves D visible. When nothing remains, stay on the last item and show the counts, skipped work and unresolved discussions. The owner still controls sign-off.

Use the order of the open review, starting from the item just decided, even when the action came from a list or comparison. Include folded and out-of-focus items. Reveal a hidden target temporarily and preserve the filter for return. Use the existing comparison for returned work and show a withdrawal when it comes next. Never cross into another PR, change the pinned revision, acknowledge a withdrawal or resolve a thread as a side effect.

### When to move

Return to the [illustration](#keep-the-diff-in-view). Lose the connection and mark `ReviewSession.swift`. Open the cached `Transport.swift` immediately. Show **1 reviewed · 1 pending · 1 left to read**. The pending file still needs confirmation. Start a reply in Transport.

Suppose a push changed the marked file and the mini rejects the mark. Keep the new reply under your cursor. Flag **ReviewSession.swift · Check decision** in the file list and **Review progress**. Selecting the issue opens the reason and a route to the current file. Preserve the old comparison for return. Never apply the old mark to new bytes.

Queue the upload and advance **as soon as the local save succeeds**, online or offline. A slow network must never delay the jump. The queue survives relaunch. The mini still checks whether the decision applies to this version. Retry the same operation when connectivity returns. The upload can run hours later without moving any window. The same outcomes apply to plan pages. Use the page navigator in place of the file list.

| Event | What the reviewer sees |
| --- | --- |
| Local save fails or the action is already known to be invalid | Stay on the file. Explain what needs attention. |
| Saved here, awaiting the mini | Move once. Label the decision pending. When finding the next item, pass over other locally pending marks and skips for these exact versions. Keep them visible and separate from confirmed totals. |
| Only pending work remains | Stay put and show what is waiting. Never claim that all files are confirmed. |
| The next file is unavailable offline | Stay put and name the missing file. Offer the file list to choose a cached destination. Keep the missing file outstanding. |
| The connection drops before a receipt arrives | Keep the action pending and retry its original ID. A lost response cannot prove rejection. |
| The mini accepts the mark but the updated file list fails to load | Remember the accepted decision for this version across restart. Label totals as awaiting refresh. A stale list cannot send you back to the same file. |
| The mini rejects a queued mark after a push | Put the affected item back among outstanding work when still undecided. Link to the issue and current version. Leave the reader where they are. |
| The owner moves, starts typing, leaves the window or follows another link while the save is in flight | Keep the saved decision. Cancel that jump. An acknowledgement, retry or relaunch never performs a second jump. |

Keep the decision visible through the gap between saving and refreshing. Today the queue can remove an accepted write before the new progress snapshot is stored. Persist enough evidence of acceptance when retiring the write to bridge that gap. Clear it when an authoritative read started after acceptance replaces the local view. Honor newer decisions, changed versions, revocation and store replacement. Never transfer a mark to a different version. Test losing connectivity immediately after acceptance, then reopening and marking the next file before refresh. Also finish an older read after the new snapshot is saved. Reopen and verify that the old read did not overwrite it.

Only the initiating window can advance. Keep a return path to the previous location. Undo, Mark unreviewed, scrolling, sync from another device and opening a link never trigger this movement.

## Continue reviewing on either device

Verify [R-28–30](README.md#requirements) through the [sync design](SYNC.md). In the inbox, show the originating device, last activity, review and saved location beside **Continue reviewing**. Test a plan from phone to Mac and a PR in the opposite direction. Offer one bookmark per review from each device. Open its comparison and reveal the target passage or line. Offer the synced private draft separately. Keep filters and expanded context local. Use a content anchor so different screen sizes still lead to the same material. Explain unavailable targets. An explicit chat link wins. Activity elsewhere must never scroll an active window or replace text under the cursor.

Read cached content offline, including after terminating the app. Identify missing assets, stale results and operations awaiting the Mac. Restore connectivity with the socket unavailable and verify REST catch-up. Compare concurrent draft edits and recover both texts. Confirm that syncing a draft alone cannot post a message. Check that background return and reconnect also restore live updates without a manual refresh.

Exercise [R-35 and R-36](README.md#carry-guidance-into-implementation). Promote a comment to guidance on the phone, resolve the thread and reopen the note on the Mac. Remove its passage and return to the phone. Reach the original context with VoiceOver and reattach the note. Check that both devices distinguish the author, scope and current decision even when the thread stays closed.

## Finish the native experience

Carry [R-23 and R-24](README.md#requirements) through delivery. Use the native navigation, toolbars and Liquid Glass chrome introduced in 01. Let system controls adapt to the platform and window size. Keep dense review text and diff marks legible as they scroll beneath the controls. The sketches explain content and behavior. They do not prescribe custom bars or materials.

- Preserve reading position, selection and unsent text while resizing, navigating between plans and diffs, switching revisions and returning from background. Support keyboard and pointer use on Mac, touch on iOS and VoiceOver on both. Test long native documents, zoomable figures, tables, code and source fallbacks.
- With [review focus](README.md#read-just-the-focus-areas) highlighted, identify reasons, unplaced notes, additions and threads independently of color. Exercise **Focus only** at enlarged text sizes. Hear folded counts, follow a hidden discussion, then restore the full view.
- Test [R-25](README.md#requirements) on both sides of [the lockfile example](04b-diff-rules.md). Highlight **Critical** changes in place. Show **Regular** changes normally, **Skim** as a compact preview with less context and **Unimportant** collapsed by default. Expand a preview and a fold without changing diff order. Check that focus and explicit reveals remain visible. With VoiceOver, distinguish importance from focus, inspect the base rule and temporary PR override, then enter and leave the labeled proposal preview.
- Verify [the inbox as home](04e-inbox.md) on both installations. Start fresh, follow a chat link, bring an active review forward and return to the same inbox row. Use a keyboard on Mac, touch on iPhone and VoiceOver for group names, outstanding actions and snooze times. Reach quiet reviews and recover from a partial refresh.
- Exercise notification permission granted, denied and later withdrawn. Check a scheduled reminder, an alert after refresh, a stale tap after revocation and sync after a device was offline. Inspect lock-screen privacy and record delivery limits with the app open, backgrounded and closed. V1 catches up on foreground return without relying on background socket delivery. Apple Push Notification service remains on the [roadmap](ROADMAP.md).
- Start [incremental review](04d-incremental-review.md) on the Mac and resume on iPhone after a push. Reverse devices for a live plan edit. Verify reading position, per-item comparisons, unchanged marks and changed skips. Check labels and counts with VoiceOver, undo a mark and open a pinned chat link without moving the saved review forward.
- Show where each message will live. Keep **Add to batch** as the plan default. Rejoin interrupted **Ask now** requests. Reach detached threads, reattach, resolve and reopen. Show pending batch work and publication evidence separately. A private code answer stays private through **Copy to draft**. Keep attribution and review the account, target and exact text before explicit submission.
- Preserve unsent text and target through recoverable interruptions. Protect credentials on each device. Scope retained private data to the owner, service and checkout or PR. Sync through the paired Mac and exclude this data from cloud backup and cloud sync. Warn about pending work before voluntary sign-out, clear protected caches on sign-out or detected revocation and prevent replay under another session. Document offline limits.

Follow [UI conventions](../../.agents/skills/building-ui/SKILL.md) and [Liquid Glass guidance](../../.agents/skills/building-ui/references/glass.md). Exercise each transition twice on supported runtimes. Check toolbar overflow, edge taps, keyboard focus, VoiceOver order, Reduce Motion and Reduce Transparency. Inspect settled captures with real chrome and verify navigation and return paths live.

Rehearse a changed PR head while backgrounded, a reply on a removed line, a code-only PR and cancellation before submission. Confirm the resulting Git diff, drafts and delivery status. Use [04c’s authorization rules](04c-code-discussion.md) for any actual post.

Rehearse the [app structure](README.md#app-structure) on the installed iOS and Catalyst builds. Cold-open a chat link during startup, return from background offline and reconnect. Open two Catalyst windows on different reviews. Close one during refresh and verify the other retains its destination and draft. Change text size, appearance and contrast while a discussion is visible. Check Broadway styling through the sheet and native selection surface, including distinct focus, guidance and criticality markers. Exercise Liquid Glass toolbar overflow in the same session.

## About and credits

Use [CreditKit](../../Shared/CreditKit/README.md) for the About screen on iOS and Catalyst. Follow Where’s [bundle loader](../../Where/WhereCore/Sources/About/AppAttribution.swift) and [About view](../../Where/WhereUI/Sources/Settings/AboutSettingsView.swift). Load the app’s own `AttributionManifest` in MrReviewCore. In MrReviewUI show the installed version and build, group shipped libraries separately from development tools and let the reviewer open each full license notice offline.

Check the actual bundled resource in an [app-hosted test](../../Where/Where/Tests/AppAttributionTests.swift). Surface a missing or unreadable report. Let `./attribution --check` verify freshness. Use a small SnapshotKit fixture with a long credit to check wrapping. Verify navigation to a notice on both installed builds and confirm release builds offer no Inspector launch option.

## Build in this order

After [05a](05a-phone.md), add any failures from the trial to the checks below. Keep the shared API and file decision format unless the trial exposes a missing capability. Keep the [v1 scope boundaries](README.md#not-required-and-explicitly-avoided). This phase finishes [US-06](README.md#user-stories), including R-11, R-12, R-18 through R-22, R-24, R-26 and R-30. Work in [#714](https://github.com/kyleve/Stuff/pull/714). Update the reader guide with each change.

1. **Route external links before changing a window.** Start at [MrReviewApp](../../MrReview/App/Sources/MrReviewApp.swift), [ReviewLaunch](../../MrReview/MrReviewUI/Sources/ReviewLaunch.swift) and [LibraryWindow](../../MrReview/MrReviewUI/Sources/LibraryWindow.swift). Share the session, track each scene’s actual target and discard closed or retired destinations. Verify that Catalyst can activate a matching scene without first replacing the receiving scene. Test two rapid identical links, two different ones, closure during loading, lost access and an active editor in the other window. Compare an original-position jump with an external link to the same destination.
2. **Adapt the columns.** Reuse the inbox, existing file and page destinations, and reader selection. Adapt the code discussion sheet in [CodeMarkers](../../MrReview/MrReviewUI/Sources/CodeMarkers.swift) alongside the existing plan inspector. Test a long mixed PR, a standalone plan and a PR without a plan. Shrink and widen during a reply. Verify selection, Back, focus, scroll and manual hiding. Capture both widths with the same data.
3. **Connect commands and decisions.** Reuse [ReviewMap](../../MrReview/MrReviewUI/Sources/ReviewMap.swift), [ProgressControls](../../MrReview/MrReviewUI/Sources/ProgressControls.swift) and the [saved progress queue](../../MrReview/MrReviewCore/Sources/ProgressSession.swift). Report a successful local save to the initiating view by operation ID before awaiting any network flush. Today a missing immediate receipt can simply mean another write is flushing. Keep the jump local and short lived. Bind it to the window, exact review, decision and unchanged user position. Run the decision cases for both files and pages. Include two quick decisions offline, a bookmark already sending, a late rejection, a replacement store and another window on the same file. Use deterministic pauses around local saves, receipts and refreshes. The [existing reset model](../../MrReview/Tools/Specifications/StoreReplacement/README.md) covers stale uploads. The new jump and pending counts are local. Revisit protocol verification if shared ordering changes or the tests leave an unresolved race.
4. **Finish About and verify delivery.** Use the bundled credits and existing update paths. Keep version, build, API and the relevant update action reachable. Exercise failure, cancellation and return to the reader. If a step fails, retain drafts and the existing way to open files, jump and inspect pending work while repairing the affected interaction.

## Verify installation and updates

| Required for v1 | Evidence |
| --- | --- |
| Physical Mac running Catalyst | Two windows, exact links from chat, keyboard and pointer, resize during editing, VoiceOver and a Sparkle update. |
| Physical iPhone | Touch, compact navigation, rotation, enlarged text, VoiceOver, links from chat, return to an unfinished reply and InstallerKit. Reuse applicable off-LAN results from 05a. |
| iPad simulator | Check wide and narrow layouts, rotation, toolbar overflow, discussion presentation and return position. A physical iPad is optional. |

Use [the repository checks](README.md#how-to-build-and-check-each-pr-phase). Regenerate with `./ide --no-open`. Run `./test MrReviewTests MrReviewCoreTests MrReviewUITests MrReviewUISnapshotTests` and `./attribution --check` from the root. Include focused routing, command and progress tests. Use SnapshotKit for settled views and record live transitions separately. Check both directions of the handoff. Record versions, device, connection, outcome and any missing evidence. Repeat affected checks on the final builds.

Keep the [single app target](../../Apps/Project.swift), signing, entitlements and custom scheme. Use the [release guide](../../MrReview/Tools/MacUpdates/Release.md) and [distribution guidance](../../.agents/references/targets.md). Verify the installed Mac can also use a local service without Tailscale. Document mismatch, reconnect and removal. Reuse verified 06 results where applicable. On disposable installations reset review data without re-pairing, then revoke just one device and check the sibling still works. Keep experiments away from live grants, drafts and real GitHub submissions unless separately authorized. No public store release is required.

## Resume point

December 9, 2026 · The owner settled device coverage and the main review interactions before the phone trial. This supersedes the earlier deferral of Q-09. Keep Q-47’s shared work and device bookmarks with independent window presentation. The owner confirmed immediate movement after local queueing, the same behavior for plan pages and reuse of a verified current window for a general PR link. No design question from this pass remains unanswered. After 06 and 05a, update the checks with actual device results and revisit readiness. This draft authorizes no implementation or release.
